class_name PondLife
extends Node3D
## The Lily Pond in motion: leaves that sink under a loiterer, a leaf boat that
## sails toward whichever side the beetle stands on, water that washes the
## beetle back to dry land, and a frog that only sees what moves.

signal splashed
signal sailed(distance: float)
signal frog_woke
signal frog_struck(from: Vector3)
signal frog_fooled

const BOAT_RADIUS: float = 5.6
const BOAT_SPEED: float = 15.0
const DECK_EDGE: float = 4.3
const SINK_AFTER: float = 1.1
const WATER_LINE: float = 0.7
const FROG_SIGHT: float = 26.0
const EYES_SHUT: float = 3.4
const EYES_OPEN: float = 2.6
const FROG_PATIENCE: float = 0.38

var peaceful: bool = false

var _player: BugController
var _center: Vector3 = Vector3.ZERO
var _pads: Array[StaticBody3D] = []
var _pad_time: PackedFloat32Array = PackedFloat32Array()
var _boat: StaticBody3D
var _sail: Node3D
var _boat_velocity: Vector3 = Vector3.ZERO
var _dry: Vector3 = Vector3.ZERO
var _time: float = 0.0
var _lids: Node3D
var _tongue: MeshInstance3D
var _tongue_left: float = 0.0
var _mouth: Vector3 = Vector3.ZERO
var _eye_clock: float = 0.0
var _seen: float = 0.0
var _watched: bool = false


func setup(player: BugController) -> void:
	_player = player
	_center = Vector3(LandmarkData.POND.x, LandmarkData.POND_LEVEL, LandmarkData.POND.y)
	_dry = _center + Vector3(-LandmarkData.POND_RADIUS * 1.2, 4.0, 0.0)
	for spec: Vector3 in LawnLayout.PADS:
		var leaf: MeshUtils.Soup = MeshUtils.Soup.new()
		OutlandsBuilder.add_pad(leaf, spec.z)
		var sinks: bool = _pads.size() in LawnLayout.SINKERS
		if sinks:
			# Thin old leaves are paler, so they can be told apart.
			for i: int in leaf.colors.size():
				leaf.colors[i] = leaf.colors[i].lerp(Color("d9c25a"), 0.62)
		_pads.append(MeshUtils.add_solid(self, leaf.to_mesh(), CreatureMeshes.body_material(), "Pad%d" % _pads.size(), GameConfig.SurfaceType.WET_GRASS,
			Transform3D(Basis.IDENTITY, _center + Vector3(spec.x, OutlandsBuilder.PAD_LIFT, spec.y))))
		_pad_time.append(0.0)
	_build_boat()
	_tongue = MeshInstance3D.new()
	var tube: CylinderMesh = CylinderMesh.new()
	tube.top_radius = 0.55
	tube.bottom_radius = 0.4
	tube.height = 1.0
	tube.radial_segments = 8
	_tongue.mesh = tube
	var pink: StandardMaterial3D = StandardMaterial3D.new()
	pink.albedo_color = Color("e0768a")
	pink.roughness = 0.3
	_tongue.material_override = pink
	_tongue.visible = false
	add_child(_tongue)


## The frog itself is a field guide critter. This node moves its eyelids.
func attach_frog(frog: Critter) -> void:
	_lids = frog.get_node_or_null(^"Model/Lids") as Node3D
	_mouth = frog.global_transform * Vector3(0.0, 8.0, -11.5)


func get_pad_top(index: int) -> Vector3:
	return _center + Vector3(LawnLayout.PADS[index].x, 0.6, LawnLayout.PADS[index].y)


func get_boat() -> StaticBody3D:
	return _boat


func is_on_boat() -> bool:
	return _player.ground_body == _boat


func are_eyes_open() -> bool:
	return _eye_clock >= EYES_SHUT


func _physics_process(delta: float) -> void:
	var gap: float = Vector2(_player.global_position.x - _center.x, _player.global_position.z - _center.z).length()
	if gap > LandmarkData.POND_RADIUS + 60.0 or _player.area_bounds.has_volume():
		return
	_time += delta
	_tick_pads(delta)
	_tick_boat(delta, gap)
	_tick_water(gap)
	_tick_frog(delta)


func _tick_pads(delta: float) -> void:
	for index: int in LawnLayout.SINKERS:
		var loaded: bool = _player.ground_body == _pads[index]
		_pad_time[index] = clampf(_pad_time[index] + (delta if loaded else -delta * 0.8), 0.0, 3.0)
		var goal: float = _center.y + OutlandsBuilder.PAD_LIFT - 3.2 * smoothstep(SINK_AFTER, SINK_AFTER + 1.5, _pad_time[index])
		var step: float = goal - _pads[index].position.y
		if absf(step) < 0.0005:
			continue
		_pads[index].position.y = goal
		if loaded:
			_player.ride(Vector3.UP * step)


# The boat drifts toward the side the beetle stands on. Left alone, it comes to
# the shore nearest the beetle and waits.
func _tick_boat(delta: float, gap: float) -> void:
	var aboard: bool = is_on_boat()
	var at: Vector3 = _boat.position
	var goal: Vector3 = Vector3.ZERO
	if aboard:
		var lean: Vector3 = (_player.global_position - at) * Vector3(1.0, 0.0, 1.0)
		goal = lean / DECK_EDGE * BOAT_SPEED if lean.length() > 0.9 else Vector3.ZERO
	else:
		var toward: Vector3 = (_player.global_position - _center) * Vector3(1.0, 0.0, 1.0)
		if gap < LandmarkData.POND_RADIUS * 1.02:
			goal = Vector3.ZERO
		else:
			var berth: Vector3 = _center + toward.normalized() * (LandmarkData.POND_RADIUS - BOAT_RADIUS - 1.0) - at
			goal = (berth * Vector3(1.0, 0.0, 1.0) * 0.6).limit_length(9.0)
	_boat_velocity = _boat_velocity.lerp(goal, MathNoise.damp(1.6, delta))
	var next: Vector3 = at + _boat_velocity * delta
	next = _keep_afloat(next)
	next.y = _center.y + 0.25 + 0.07 * sin(_time * 1.7)
	var moved: Vector3 = next - at
	_boat.position = next
	var pace: float = Vector2(moved.x, moved.z).length()
	if pace > 0.02:
		_sail.rotation.y = lerp_angle(_sail.rotation.y, atan2(-moved.x, -moved.z), MathNoise.damp(2.0, delta))
	if not aboard:
		return
	_player.ride(moved)
	if pace > 0.02:
		sailed.emit(pace)
	# A low rail: walking cannot tip the beetle off, jumping can.
	var deck: Vector3 = (_player.global_position - next) * Vector3(1.0, 0.0, 1.0)
	if deck.length() > DECK_EDGE:
		_player.ride(deck.normalized() * DECK_EDGE - deck)


func _keep_afloat(at: Vector3) -> Vector3:
	var flat: Vector2 = Vector2(at.x - _center.x, at.z - _center.z)
	var blocks: Array[Vector3] = LawnLayout.PADS.duplicate()
	blocks.append(Vector3(0.0, 0.0, 12.0))
	blocks.append(Vector3(LawnLayout.FROG_ROCK.x, LawnLayout.FROG_ROCK.y, 9.5))
	for block: Vector3 in blocks:
		var away: Vector2 = flat - Vector2(block.x, block.y)
		var room: float = block.z + BOAT_RADIUS
		if away.length() < room:
			flat = Vector2(block.x, block.y) + away.normalized() * room
	flat = flat.limit_length(LandmarkData.POND_RADIUS - BOAT_RADIUS - 0.5)
	return Vector3(_center.x + flat.x, at.y, _center.z + flat.y)


func _tick_water(gap: float) -> void:
	var at: Vector3 = _player.global_position
	var state: int = _player.move_state
	if gap < LandmarkData.POND_RADIUS * 1.05 and at.y < _center.y + WATER_LINE and state != BugController.MoveState.RAPPEL and state != BugController.MoveState.SILK_WALK:
		_player.wetness = 1.0
		ProceduralAudio.play_sfx("dew_splash", 0.7, -2.0)
		_player.teleport(_dry)
		splashed.emit()
		return
	if state != BugController.MoveState.SURFACE or at.y < _center.y + WATER_LINE + 0.5 or _player.current_up.y < 0.8:
		return
	var body: Object = _player.ground_body
	if body != _boat and not (body is StaticBody3D and _pads.find(body as StaticBody3D) in LawnLayout.SINKERS):
		_dry = at


# --- The frog --------------------------------------------------------------

func _tick_frog(delta: float) -> void:
	if _lids == null:
		return
	_tongue_left = maxf(_tongue_left - delta, 0.0)
	_tongue.visible = _tongue_left > 0.0
	var before: float = _eye_clock
	_eye_clock += delta
	if _eye_clock >= EYES_SHUT + EYES_OPEN:
		_eye_clock = 0.0
		if _watched and _seen < FROG_PATIENCE:
			frog_fooled.emit()
		_watched = false
	_lids.visible = _eye_clock < EYES_SHUT
	var near: bool = _player.global_position.distance_to(_mouth) < FROG_SIGHT
	if peaceful or not near:
		_watched = false
		return
	if before < EYES_SHUT and _eye_clock >= EYES_SHUT:
		_seen = 0.0
		_watched = true
		frog_woke.emit()
	# A short grace, so a beetle in mid step can stop.
	if not _watched or _eye_clock < EYES_SHUT + 0.6:
		return
	var pace: float = _player.velocity.length() + (_boat_velocity.length() * 0.6 if is_on_boat() else 0.0)
	if pace > 4.0:
		_seen += delta
		if _seen >= FROG_PATIENCE:
			_strike()


func _strike() -> void:
	var to: Vector3 = _player.global_position - _mouth
	_tongue.global_transform = Transform3D(Basis(MathNoise.any_tangent(to.normalized()), to, MathNoise.any_tangent(to.normalized()).cross(to.normalized())), _mouth + to * 0.5)
	_tongue_left = 0.22
	_eye_clock = 0.0
	_watched = false
	ProceduralAudio.play_sfx("grass_flick", 0.6, 2.0)
	frog_struck.emit(_mouth)


func _build_boat() -> void:
	var hull: MeshUtils.Soup = MeshUtils.Soup.new()
	MeshUtils.add_lathe(hull, PackedVector2Array([Vector2(0.0, -1.0), Vector2(3.6, -0.8), Vector2(5.3, 0.1), Vector2(5.6, 1.0), Vector2(5.2, 1.0), Vector2(4.7, 0.4), Vector2(0.0, 0.3)]), 26, Color("7a3f22"), Color("d98a3a"))
	for i: int in 7:
		var out: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, TAU * float(i) / 7.0)
		MeshUtils.add_tube(hull, PackedVector3Array([out * 0.5 + Vector3.UP * 0.28, out * 4.4 + Vector3.UP * 0.36]), PackedFloat32Array([0.14, 0.06]), 4, Color("f0c274"), Color("e8a852"))
	_boat = MeshUtils.add_solid(self, hull.to_mesh(), CreatureMeshes.body_material(), "LeafBoat", GameConfig.SurfaceType.DRY_WOOD, Transform3D(Basis.IDENTITY, _center + Vector3(LawnLayout.BOAT_START.x, 0.25, LawnLayout.BOAT_START.y)))
	_sail = Node3D.new()
	_boat.add_child(_sail)
	var rig: MeshUtils.Soup = MeshUtils.Soup.new()
	MeshUtils.add_tube(rig, PackedVector3Array([Vector3(0.0, 0.2, 0.0), Vector3(0.0, 9.6, 0.0)]), PackedFloat32Array([0.2, 0.12]), 6, Color("6d5139"), Color("93724e"))
	MeshUtils.add_leaf(rig, Vector3(0.0, 2.2, -0.2), Vector3(0.0, 9.8, -0.2), Vector3.FORWARD, 3.0, 1.3, Color("f2e4c4"), Color("e7664c"), 8)
	MeshUtils.add_mesh_instance(_sail, rig.to_mesh(), CreatureMeshes.body_material(), "Sail")

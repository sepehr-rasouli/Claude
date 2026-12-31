class_name OpenWorld
extends Node3D
## What makes the wide garden worth wandering: rest camps to pitch, pencils to
## climb and survey from, acorn chests, wisps that want to be chased, dandelion
## clocks that throw you into the air, and the antlion pits.

signal picked(kind: String, index: int)
signal camp_pitched(index: int)
signal surveyed(index: int)
signal wisp_started
signal wisp_caught(index: int)
signal wisp_lost
signal clock_blown
signal pit_bite(from: Vector3)
signal bathed

const WAKE: float = 120.0
const SIGHT: float = 210.0
const PICK_REACH: float = 4.8
const CHEST_REACH: float = 6.5
const WISP_REACH: float = 5.2
const WISP_SECONDS: float = 7.0
const CLOCK_REACH: float = 4.6
const CLOCK_SPEED: float = 165.0
const CLOCK_REGROW: float = 30.0
const BITE_RADIUS: float = 3.4
const BATH_SECONDS: float = 2.0

var peaceful: bool = false
## Seconds left to reach the wisp, or -1 when none is being chased.
var wisp_left: float = -1.0

var _world: DioramaBuilder
var _player: BugController
var _points: Dictionary[String, Vector3] = {}
var _time: float = 0.0
var _camps: Array[Vector3] = []
var _pennants: Array[MeshInstance3D] = []
var _pitched: Array[bool] = []
var _lookouts: Array[Lookout] = []
var _chests: Array[Node3D] = []
var _opened: Array[bool] = []
var _wisps: Array[Node3D] = []
var _wisp_home: PackedVector3Array = PackedVector3Array()
var _wisp_done: Array[bool] = []
var _chased: int = -1
# The one that just got away. It runs again once the beetle has stepped back.
var _lost: int = -1
var _hops: PackedVector3Array = PackedVector3Array()
var _hop: int = 0
var _clocks: Array[Node3D] = []
var _clock_wait: PackedFloat32Array = PackedFloat32Array()
var _pickups: Dictionary[String, Array] = {}
var _jaws: Array[Node3D] = []
var _bath: float = 0.0
var _clearings: Array[Vector3] = []


## The view from the top of a pencil.
class Lookout:
	extends Sketchable
	signal charted
	var done: bool = false

	func is_discovered() -> bool:
		return done

	func complete_discovery() -> void:
		done = true
		charted.emit()


func setup(world: DioramaBuilder, clearings: Array[Vector3]) -> void:
	_world = world
	_player = world.player
	_points = world.farlands.points
	_clearings = clearings
	for i: int in GardenData.CAMPS.size():
		_build_camp(i)
	for i: int in GardenData.LOOKOUTS.size():
		_build_lookout(i)
	for i: int in GardenData.CHESTS.size():
		_build_chest(i)
	for i: int in GardenData.WISPS.size():
		_build_wisp(i)
	for i: int in GardenData.CLOCKS.size():
		_build_clock(i)
	for i: int in range(1, LandmarkData.PITS.size()):
		var jaws: Node3D = Node3D.new()
		jaws.position = _points["pit_%d" % i]
		add_child(jaws)
		CreatureMeshes.build("antlion", jaws)
		GameDirector._limit_sight(jaws, 130.0)
		_jaws.append(jaws)
	var bells: Array[Node3D] = []
	for spot: Vector2 in GardenData.BELLS:
		bells.append(_pickup(_at(spot, 1.8), _bell_mesh(), CreatureMeshes.body_material()))
	var honey: Array[Node3D] = []
	for i: int in 6:
		honey.append(_pickup(_points["honey_%d" % i], _drop_mesh(), CreatureMeshes.glow_material()))
	var shells: Array[Node3D] = []
	for i: int in LandmarkData.PITS.size():
		var pit: Vector2 = LandmarkData.SAND + LandmarkData.PITS[i]
		var out: Vector2 = Vector2.from_angle(1.1 + 1.7 * float(i)) * 8.0
		shells.append(_pickup(_at(pit + out, 1.6), _shell_mesh(), CreatureMeshes.body_material()))
	_pickups = {"bell": bells, "honey": honey, "shell": shells}


## Shows what flags and quests still leave to find.
func sync(quests: Dictionary, flags: Array) -> void:
	for i: int in _camps.size():
		_pitched[i] = flags.has("camp_%d" % i)
		_pennants[i].visible = _pitched[i]
	for i: int in _lookouts.size():
		_lookouts[i].done = flags.has("lookout_%d" % i)
	for i: int in _chests.size():
		_set_open(i, flags.has("chest_%d" % i))
	for i: int in _wisps.size():
		_wisp_done[i] = flags.has("wisp_%d" % i)
		if i != _chased:
			_wisps[i].visible = not _wisp_done[i]
	for kind: String in _pickups:
		var open: bool = int(quests.get({"bell": "bells", "honey": "honey", "shell": "shells"}[kind], 0)) == 1
		for i: int in _pickups[kind].size():
			(_pickups[kind][i] as Node3D).visible = open and not flags.has("%s_%d" % [kind, i])


## Nearest open thing of a kind, or Vector3.INF.
func nearest(kind: String, from: Vector3) -> Vector3:
	var spots: PackedVector3Array = PackedVector3Array()
	match kind:
		"lookout":
			for lookout: Lookout in _lookouts:
				if not lookout.done:
					spots.append(lookout.position)
		"wisp":
			if _chased >= 0:
				return _wisps[_chased].position
			for i: int in _wisps.size():
				if not _wisp_done[i]:
					spots.append(_wisps[i].position + Vector3.UP * 2.0)
		"chest":
			for i: int in _chests.size():
				if not _opened[i]:
					spots.append(_chests[i].position + Vector3.UP * 3.0)
		_:
			for item: Node3D in _pickups.get(kind, []):
				if item.visible:
					spots.append(item.position)
	var best: Vector3 = Vector3.INF
	for spot: Vector3 in spots:
		if from.distance_squared_to(spot) < from.distance_squared_to(best):
			best = spot
	return best


## The pitched camp the beetle stands in, or -1.
func camp_here(at: Vector3) -> int:
	for i: int in _camps.size():
		if _pitched[i] and at.distance_to(_camps[i]) < GardenData.CAMP_RADIUS:
			return i
	return -1


func get_camp(index: int) -> Vector3:
	return _camps[index]


func is_pitched(index: int) -> bool:
	return _pitched[index]


## The closest pitched camp to a point, or -1 when none is pitched.
func nearest_camp(at: Vector3) -> int:
	var best: int = -1
	for i: int in _camps.size():
		if _pitched[i] and (best < 0 or at.distance_squared_to(_camps[i]) < at.distance_squared_to(_camps[best])):
			best = i
	return best


## A closed chest within reach, or -1.
func chest_here(at: Vector3) -> int:
	for i: int in _chests.size():
		if not _opened[i] and at.distance_to(_chests[i].position) < CHEST_REACH:
			return i
	return -1


func get_chest(index: int) -> Vector3:
	return _chests[index].position


func is_open(index: int) -> bool:
	return _opened[index]


func open_chest(index: int) -> void:
	_set_open(index, true)


## Is this chest in sight of a pencil that has been surveyed from?
func is_noticed(index: int) -> bool:
	for lookout: Lookout in _lookouts:
		if lookout.done and lookout.position.distance_to(_chests[index].position) < GardenData.LOOKOUT_SIGHT:
			return true
	return false


func get_lookout(index: int) -> Lookout:
	return _lookouts[index]


func get_wisp(index: int) -> Node3D:
	return _wisps[index]


func get_clock(index: int) -> Vector3:
	return _clocks[index].position


func get_pickup(kind: String, index: int) -> Node3D:
	return _pickups[kind][index]


func _physics_process(delta: float) -> void:
	_time = fposmod(_time + delta, 1000.0)
	var at: Vector3 = _player.global_position
	_tick_camps(at)
	_tick_wisps(at, delta)
	_tick_clocks(at, delta)
	_tick_pits(at, delta)
	_tick_bath(at, delta)
	for kind: String in _pickups:
		for i: int in _pickups[kind].size():
			var item: Node3D = _pickups[kind][i]
			if not item.visible or at.distance_squared_to(item.position) > WAKE * WAKE:
				continue
			item.rotation.y = _time * 1.6
			if at.distance_to(item.position) < PICK_REACH:
				item.visible = false
				picked.emit(kind, i)


func _at(spot: Vector2, lift: float) -> Vector3:
	return Vector3(spot.x, _world.sample_height(spot.x, spot.y) + lift, spot.y)


# --- Rest camps ------------------------------------------------------------

func _tick_camps(at: Vector3) -> void:
	for i: int in _camps.size():
		if not _pitched[i] and at.distance_to(_camps[i]) < GardenData.CAMP_RADIUS and _player.move_state == BugController.MoveState.SURFACE:
			_pitched[i] = true
			_pennants[i].visible = true
			camp_pitched.emit(i)


func _build_camp(index: int) -> void:
	var spot: Vector2 = GardenData.CAMPS[index]["pos"]
	var at: Vector3 = _at(spot, 0.0)
	_camps.append(at)
	_pitched.append(false)
	var wood: MeshUtils.Soup = MeshUtils.Soup.new()
	MeshUtils.add_tube(wood, PackedVector3Array([at + Vector3(-5.0, 7.4, 0.0), at + Vector3(5.6, 7.8, 0.0)]), PackedFloat32Array([0.36, 0.3]), 6, Color("5d4632"), Color("8b6d4e"))
	for end: float in [-4.6, 4.6]:
		for wing: float in [-1.0, 1.0]:
			MeshUtils.add_tube(wood, PackedVector3Array([at + Vector3(end, -0.6, wing * 4.6), at + Vector3(end, 8.2, -wing * 0.5)]), PackedFloat32Array([0.34, 0.28]), 6, Color("5d4632"), Color("8b6d4e"))
	for i: int in 5:
		var angle: float = TAU * float(i) / 5.0
		MeshUtils.add_rock(wood, at + Vector3(9.5 + cos(angle) * 1.5, 0.2, sin(angle) * 1.5), Vector3(0.7, 0.5, 0.7), 700 + i, Color("9b978a"), 7, 5)
	MeshUtils.add_solid(self, wood.to_mesh(), CreatureMeshes.body_material(), "CampFrame%d" % index, GameConfig.SurfaceType.DRY_WOOD)
	var leaf: MeshUtils.Soup = MeshUtils.Soup.new()
	var tint: Color = [Color("c9742f"), Color("8a9a3e"), Color("b8503a"), Color("d0a03a")][index % 4]
	for wing: float in [-1.0, 1.0]:
		for i: int in 4:
			var x: float = -4.2 + 2.8 * float(i)
			MeshUtils.add_leaf(leaf, at + Vector3(x, 8.0, 0.0), at + Vector3(x, 0.4, wing * 6.2), Vector3(0.0, 0.6, wing), 2.6, 0.5, tint.darkened(0.15), tint.lightened(0.1 * float(i % 2)), 6)
	MeshUtils.add_mesh_instance(self, leaf.to_mesh(), CreatureMeshes.body_material(), "CampLeaves%d" % index)
	var ember: MeshUtils.Soup = MeshUtils.Soup.new()
	CreatureMeshes.ball(ember, at + Vector3(9.5, 0.7, 0.0), Vector3(0.9, 0.7, 0.9), Color("ff9a3a"), 8, 5, Color("e0501e"))
	MeshUtils.add_tube(ember, PackedVector3Array([at + Vector3(5.6, 7.6, 0.0), at + Vector3(5.6, 14.0, 0.0)]), PackedFloat32Array([0.16, 0.12]), 5, Color("e8d9b0"), Color("e8d9b0"))
	MeshUtils.add_leaf(ember, at + Vector3(5.6, 13.0, 0.0), at + Vector3(10.4, 12.2, 0.8), Vector3.BACK, 1.5, 0.3, Color("ffd257"), Color("f08a3a"), 5)
	_pennants.append(MeshUtils.add_mesh_instance(self, ember.to_mesh(), CreatureMeshes.glow_material(), "CampPennant%d" % index))
	for part: String in ["CampLeaves%d" % index, "CampPennant%d" % index]:
		(get_node(NodePath(part)) as GeometryInstance3D).visibility_range_end = SIGHT


# --- Lookout pencils -------------------------------------------------------

func _build_lookout(index: int) -> void:
	var spot: Vector2 = GardenData.LOOKOUTS[index]
	var foot: Vector3 = _at(spot, -3.0)
	var paint: Color = [Color("e0b030"), Color("c8433a"), Color("3f7fb8"), Color("4f9a5a")][index % 4]
	var lean: Vector3 = Vector3(0.10 * sin(float(index) * 2.3), 1.0, 0.10 * cos(float(index) * 1.7)).normalized()
	var top: Vector3 = foot + lean * (GardenData.PENCIL_HEIGHT + 3.0)
	var wood: MeshUtils.Soup = MeshUtils.Soup.new()
	MeshUtils.add_tube(wood, PackedVector3Array([foot, foot + lean * 9.0]), PackedFloat32Array([0.8, 4.0]), 6, Color("3a3a3e"), Color("dcb98a"))
	MeshUtils.add_tube(wood, PackedVector3Array([foot + lean * 9.0, top - lean * 11.0]), PackedFloat32Array([4.1, 4.1]), 6, paint, paint.lightened(0.08))
	MeshUtils.add_tube(wood, PackedVector3Array([top - lean * 11.0, top - lean * 5.0]), PackedFloat32Array([4.5, 4.5]), 14, Color("b9bdc2"), Color("d6d9dc"))
	MeshUtils.add_tube(wood, PackedVector3Array([top - lean * 5.0, top - lean * 0.8, top]), PackedFloat32Array([4.4, 4.4, 3.8]), 14, Color("d9828c"), Color("eba0a6"))
	var body: StaticBody3D = MeshUtils.add_solid(self, wood.to_mesh(), CreatureMeshes.body_material(), "Pencil%d" % index, GameConfig.SurfaceType.DRY_WOOD)
	(body.get_node(^"Mesh") as MeshInstance3D).visibility_range_end = 420.0
	var mark: MeshUtils.Soup = MeshUtils.Soup.new()
	CreatureMeshes.ring(mark, Vector3.ZERO, 1.7, 0.16, Color("8fd8ff"))
	CreatureMeshes.ball(mark, Vector3.ZERO, Vector3.ONE * 0.6, Color("d6f2ff"), 10, 6, Color("8fd8ff"))
	var lookout: Lookout = Lookout.new()
	lookout.name = "Lookout%d" % index
	lookout.title = "the view"
	lookout.survey_radius = 7.0
	lookout.hold_seconds = 1.6
	lookout.position = top + Vector3.UP * 4.6
	add_child(lookout)
	MeshUtils.add_mesh_instance(lookout, mark.to_mesh(), CreatureMeshes.glow_material(), "Mark").visibility_range_end = 420.0
	lookout.charted.connect(func() -> void: surveyed.emit(index))
	_lookouts.append(lookout)
	_player.add_sketchable(lookout)


# --- Acorn chests ----------------------------------------------------------

func _build_chest(index: int) -> void:
	var data: Dictionary = GardenData.CHESTS[index]
	var root: Node3D = Node3D.new()
	root.name = "Chest%d" % index
	root.position = _points[data["on"]] if data.has("on") else _at(data["pos"], 0.0)
	if data.has("on") and data["on"] != "root_hall":
		root.position += Vector3.DOWN * 0.4
	root.rotation.y = MathNoise.hash01(index, 1, 71) * TAU
	add_child(root)
	var bowl: MeshUtils.Soup = MeshUtils.Soup.new()
	MeshUtils.add_lathe(bowl, PackedVector2Array([Vector2(0.0, -0.4), Vector2(1.6, 0.1), Vector2(2.5, 1.7), Vector2(2.3, 1.7), Vector2(1.5, 0.5), Vector2(0.0, 0.3)]), 16, Color("9a6a34"), Color("c08a48"))
	MeshUtils.add_box(bowl, Transform3D(Basis.IDENTITY, Vector3(0.0, 1.5, -2.45)), Vector3(0.8, 0.9, 0.3), Color("e0b84a"))
	MeshUtils.add_mesh_instance(root, bowl.to_mesh(), CreatureMeshes.body_material(), "Bowl")
	var cap: MeshUtils.Soup = MeshUtils.Soup.new()
	MeshUtils.add_lathe(cap, PackedVector2Array([Vector2(2.4, 0.0), Vector2(2.9, 0.1), Vector2(2.7, 1.0), Vector2(1.5, 2.0), Vector2(0.35, 2.3), Vector2(0.28, 3.3), Vector2(0.0, 3.4)]), 16, Color("6d4c30"), Color("8f6a44"))
	var lid: MeshInstance3D = MeshUtils.add_mesh_instance(root, cap.to_mesh(), CreatureMeshes.body_material(), "Lid")
	lid.position = Vector3(0.0, 1.7, 0.0)
	var glint: MeshUtils.Soup = MeshUtils.Soup.new()
	CreatureMeshes.ball(glint, Vector3(0.0, 6.2, 0.0), Vector3(0.3, 0.75, 0.3), Color("fff0a8"), 4, 2, Color("ffd257"))
	MeshUtils.add_mesh_instance(root, glint.to_mesh(), CreatureMeshes.glow_material(), "Glint")
	GameDirector._limit_sight(root, 150.0)
	_chests.append(root)
	_opened.append(false)


func _set_open(index: int, open: bool) -> void:
	_opened[index] = open
	var lid: Node3D = _chests[index].get_node(^"Lid") as Node3D
	lid.position = Vector3(0.0, 1.0, 3.0) if open else Vector3(0.0, 1.7, 0.0)
	lid.rotation.x = 1.2 if open else 0.0
	(_chests[index].get_node(^"Glint") as Node3D).visible = not open


# --- Wisps -----------------------------------------------------------------

func _tick_wisps(at: Vector3, delta: float) -> void:
	for i: int in _wisps.size():
		var wisp: Node3D = _wisps[i]
		if not wisp.visible or (i != _chased and at.distance_squared_to(wisp.position) > WAKE * WAKE):
			continue
		if i == _lost and at.distance_to(_wisp_home[i]) > 16.0:
			_lost = -1
		var goal: Vector3 = _hops[_hop] if i == _chased else _wisp_home[i]
		var bob: Vector3 = Vector3(sin(_time * 1.7 + float(i)), 0.6 * sin(_time * 2.9), cos(_time * 1.3)) * 0.8
		wisp.position = wisp.position.lerp(goal + bob, MathNoise.damp(5.0, delta))
		if at.distance_to(wisp.position) > WISP_REACH:
			continue
		if i != _chased:
			if _chased < 0 and i != _lost and at.distance_to(_wisp_home[i]) < WISP_REACH + 2.0:
				_start_chase(i)
		elif wisp.position.distance_to(goal) < 4.0:
			_hop += 1
			wisp_left = WISP_SECONDS
			ProceduralAudio.play_sfx("coin", 0.8 + 0.12 * float(_hop), -7.0)
			if _hop >= _hops.size():
				_wisp_done[i] = true
				wisp.visible = false
				_chased = -1
				wisp_left = -1.0
				wisp_caught.emit(i)
				return
	if _chased < 0:
		return
	wisp_left -= delta
	if wisp_left <= 0.0:
		_lost = _chased
		stop_chase()
		wisp_lost.emit()


## The wisp drifts home, to try again.
func stop_chase() -> void:
	_chased = -1
	wisp_left = -1.0


func _start_chase(index: int) -> void:
	_chased = index
	_hop = 0
	wisp_left = WISP_SECONDS
	_hops = _plan_hops(index)
	wisp_started.emit()


# Steps in a loose curve over open ground, turning away from anything built.
func _plan_hops(index: int) -> PackedVector3Array:
	var out: PackedVector3Array = PackedVector3Array()
	var spot: Vector2 = GardenData.WISPS[index]
	var heading: float = MathNoise.hash01(index, 3, 72) * TAU
	for i: int in GardenData.WISP_HOPS:
		for turn: int in 16:
			var angle: float = heading + 0.4 * float((turn + 1) / 2) * (1.0 if turn % 2 == 0 else -1.0)
			var next: Vector2 = spot + Vector2.from_angle(angle) * GardenData.WISP_STEP
			if _is_open_ground(next) or turn == 15:
				heading = angle + 0.35 * (MathNoise.hash01(index, i, 73) - 0.5)
				spot = next
				break
		out.append(_at(spot, 3.6))
	return out


func _is_open_ground(spot: Vector2) -> bool:
	if maxf(absf(spot.x), absf(spot.y)) > LandmarkData.WORLD_HALF - 30.0:
		return false
	for circle: Vector3 in _clearings:
		if circle.z > 9.5 and spot.distance_to(Vector2(circle.x, circle.y)) < circle.z + 5.0:
			return false
	return true


func _build_wisp(index: int) -> void:
	var glow: MeshUtils.Soup = MeshUtils.Soup.new()
	CreatureMeshes.ball(glow, Vector3.ZERO, Vector3.ONE * 0.95, Color("f2fff0"), 12, 8, Color("9ff5d8"))
	for i: int in 3:
		var angle: float = TAU * float(i) / 3.0
		MeshUtils.add_leaf(glow, Vector3.ZERO, Vector3(cos(angle) * 2.2, 1.5, sin(angle) * 2.2), Vector3.UP, 0.42, 0.4, Color("c8fff0"), Color("7fe8d8"), 5)
	var wisp: Node3D = Node3D.new()
	wisp.name = "Wisp%d" % index
	wisp.position = _at(GardenData.WISPS[index], 3.6)
	add_child(wisp)
	MeshUtils.add_mesh_instance(wisp, glow.to_mesh(), CreatureMeshes.glow_material(), "Glow").visibility_range_end = 190.0
	var light: OmniLight3D = OmniLight3D.new()
	light.light_color = Color("a8ffe4")
	light.omni_range = 15.0
	light.light_energy = 1.2
	light.distance_fade_enabled = true
	light.distance_fade_begin = 60.0
	light.distance_fade_length = 20.0
	wisp.add_child(light)
	_wisps.append(wisp)
	_wisp_home.append(wisp.position)
	_wisp_done.append(false)


# --- Dandelion clocks ------------------------------------------------------

func _tick_clocks(at: Vector3, delta: float) -> void:
	for i: int in _clocks.size():
		if _clock_wait[i] > 0.0:
			_clock_wait[i] -= delta
			var grown: float = 1.0 - clampf(_clock_wait[i] / CLOCK_REGROW, 0.0, 1.0)
			(_clocks[i].get_node(^"Head") as Node3D).scale = Vector3.ONE * maxf(smoothstep(0.7, 1.0, grown), 0.02)
			continue
		var gap: Vector3 = at - _clocks[i].position
		if absf(gap.y) > 26.0 or Vector2(gap.x, gap.z).length() > CLOCK_REACH:
			continue
		_clock_wait[i] = CLOCK_REGROW
		_player.launch(Vector3.UP * CLOCK_SPEED + _player.current_fwd * 6.0, 0.3)
		clock_blown.emit()


func _build_clock(index: int) -> void:
	var root: Node3D = Node3D.new()
	root.name = "Clock%d" % index
	root.position = _at(GardenData.CLOCKS[index], 0.0)
	add_child(root)
	var stem: MeshUtils.Soup = MeshUtils.Soup.new()
	MeshUtils.add_tube(stem, PackedVector3Array([Vector3(0.0, -0.5, 0.0), Vector3(0.9, 9.0, 0.3), Vector3(0.0, 20.0, 0.0)]), PackedFloat32Array([0.75, 0.6, 0.5]), 8, Color("6f8a45"), Color("b39a72"))
	for i: int in 6:
		var angle: float = TAU * float(i) / 6.0
		MeshUtils.add_leaf(stem, Vector3.UP * 0.4, Vector3(cos(angle) * 8.5, 1.8, sin(angle) * 8.5), Vector3.UP, 1.3, 1.2, Color("4f7a34"), Color("7fa548"), 6)
	MeshUtils.add_mesh_instance(root, stem.to_mesh(), CreatureMeshes.body_material(), "Stem")
	var fluff: MeshUtils.Soup = MeshUtils.Soup.new()
	CreatureMeshes.ball(fluff, Vector3.ZERO, Vector3.ONE * 0.9, Color("a88a5a"), 8, 5)
	for i: int in 54:
		var y: float = 1.0 - 2.0 * (float(i) + 0.5) / 54.0
		var out: Vector3 = Vector3(cos(float(i) * 2.399) * sqrt(1.0 - y * y), y, sin(float(i) * 2.399) * sqrt(1.0 - y * y))
		var side: Vector3 = MathNoise.any_tangent(out)
		var tip: Vector3 = out * 5.0
		fluff.tri(out * 0.8 - side * 0.05, tip, out * 0.8 + side * 0.05, Color("e9e4d4"))
		for k: int in 5:
			var ray: Vector3 = side.rotated(out, TAU * float(k) / 5.0)
			var edge: Vector3 = ray.cross(out) * 0.09
			fluff.tri(tip - edge, tip + ray * 1.25 + out * 0.5, tip + edge, Color.WHITE)
	var head: MeshInstance3D = MeshUtils.add_mesh_instance(root, fluff.to_mesh(), CreatureMeshes.body_material(), "Head")
	head.position.y = 20.0
	GameDirector._limit_sight(root, SIGHT)
	_clocks.append(root)
	_clock_wait.append(0.0)


# --- Antlion pits ----------------------------------------------------------

func _tick_pits(at: Vector3, delta: float) -> void:
	if at.distance_to(_points["sandpit"]) > LandmarkData.SAND_RADIUS + 40.0:
		return
	for i: int in _jaws.size():
		_jaws[i].rotation.y = sin(_time * 1.3 + float(i)) * 0.5
	if _player.move_state != BugController.MoveState.SURFACE:
		return
	for i: int in LandmarkData.PITS.size():
		var pit: Vector3 = _points["pit_%d" % i]
		var gap: Vector3 = (pit - at) * Vector3(1.0, 0.0, 1.0)
		var far: float = gap.length() / LandmarkData.PIT_RADIUS
		if far > 1.0 or absf(at.y - pit.y) > LandmarkData.PIT_DEPTH + 4.0:
			continue
		if gap.length() < BITE_RADIUS:
			if not peaceful:
				pit_bite.emit(pit)
			return
		# Sand runs down faster the deeper you are. Walking straight out wins.
		var step: Vector3 = gap.normalized() * lerpf(14.0, 3.0, far) * delta
		var next: Vector3 = at + step
		step.y = _world.sample_height(next.x, next.z) - _world.sample_height(at.x, at.z)
		_player.ride(step)
		return


# --- The bath --------------------------------------------------------------

func _tick_bath(at: Vector3, delta: float) -> void:
	var tea: Vector3 = _points["tea"]
	if absf(at.y - tea.y) > 2.4 or Vector2(at.x - tea.x, at.z - tea.z).length() > FarlandsBuilder.CUP_RADIUS:
		_bath = 0.0
		return
	_bath += delta
	if _bath >= BATH_SECONDS:
		_bath = 0.0
		bathed.emit()


# --- Meshes ----------------------------------------------------------------

func _pickup(at: Vector3, mesh: Mesh, material: Material) -> Node3D:
	var root: Node3D = Node3D.new()
	root.position = at
	root.visible = false
	add_child(root)
	MeshUtils.add_mesh_instance(root, mesh, material, "Body")
	GameDirector._limit_sight(root, 150.0)
	return root


static func _bell_mesh() -> ArrayMesh:
	var soup: MeshUtils.Soup = MeshUtils.Soup.new()
	MeshUtils.add_lathe(soup, PackedVector2Array([Vector2(1.5, -1.2), Vector2(1.7, -1.0), Vector2(1.1, 0.2), Vector2(0.8, 1.2), Vector2(0.0, 1.5)]), 14, Color("d8a82e"), Color("f4d468"))
	CreatureMeshes.ball(soup, Vector3(0.0, -1.2, 0.0), Vector3.ONE * 0.42, Color("8a5a24"), 8, 5)
	CreatureMeshes.ring(soup, Vector3(0.0, 1.9, 0.0), 0.5, 0.12, Color("f4d468"))
	return soup.to_mesh()


static func _drop_mesh() -> ArrayMesh:
	var soup: MeshUtils.Soup = MeshUtils.Soup.new()
	MeshUtils.add_lathe(soup, PackedVector2Array([Vector2(0.0, -1.3), Vector2(0.9, -0.9), Vector2(1.2, -0.2), Vector2(0.7, 0.9), Vector2(0.0, 2.0)]), 14, Color("e88a10"), Color("ffd45e"))
	return soup.to_mesh()


static func _shell_mesh() -> ArrayMesh:
	var soup: MeshUtils.Soup = MeshUtils.Soup.new()
	for i: int in 9:
		var angle: float = lerpf(-1.1, 1.1, float(i) / 8.0)
		var out: Vector3 = Vector3(sin(angle), cos(angle), 0.0)
		MeshUtils.add_tube(soup, PackedVector3Array([Vector3(0.0, -1.2, 0.0), Vector3(0.0, -1.2, 0.35) + out * 1.6, Vector3(0.0, -1.2, 0.0) + out * 3.0]), PackedFloat32Array([0.15, 0.42, 0.34]), 6, Color("f2a88e"), Color("fff0e4"))
	return soup.to_mesh()

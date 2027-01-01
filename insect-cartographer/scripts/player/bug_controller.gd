class_name BugController
extends CharacterBody3D
## The beetle. Walks on any surface by probing with reused ray queries, carries
## its heading across edges, and changes state for silk, air, thread and survey.

signal state_changed(state: MoveState)
signal landed(impact: float)
signal dew_splashed(amount: float)
signal rescued
signal jumped
signal puffed
signal dismounted
signal rolled(distance: float)

enum MoveState { SURFACE, SILK_WALK, AIRBORNE, RAPPEL, SURVEY, TUCK }

const STEP_LENGTH: float = 0.55
const WALL_PROBE: float = 1.25
const PROBE_LIFT: float = 0.6
const PROBE_DROP: float = 1.55
const SILK_LATCH_AIR: float = 1.7
const SILK_LATCH_SURFACE: float = 2.3
const EDGE_MARGIN: float = 4.0
const GLIDE_BRAKE: float = 900.0
const RAPPEL_SPEED: float = 18.0
const RAPPEL_MAX: float = 90.0
const DEW_SPOOL_REFILL: float = 25.0
const PUFF_SPEED: float = 62.0
const PUFF_LIFT: float = 50.0
## How much faster silk runs when it slopes down.
const ZIP_BOOST: float = 2.4
# The cricket's share.
const RIDE_SPEED: float = 2.5
const RIDE_JUMP: float = 1.35
## Pip refuses anything steeper than this.
const RIDE_SLOPE: float = 0.5
const LEVEL_SETTLE: float = 0.2
# Rolling: gravity does the work, the stick only nudges.
const ROLL_PUSH: float = 64.0
const ROLL_KEEP: float = 34.0
const ROLL_TOP: float = 92.0
const ROLL_PULL: float = 1.0
const ROLL_RADIUS: float = 1.9
## Fast enough to fly off an edge, and to bowl things over.
const ROLL_FAST: float = 34.0
const SHADOW_REACH: float = 130.0

var move_state: MoveState = MoveState.AIRBORNE
var current_up: Vector3 = Vector3.UP
var current_fwd: Vector3 = Vector3.FORWARD
var wetness: float = 0.0
var surface_type: int = GameConfig.SurfaceType.DAMP_MOSS
var world_half: float = LandmarkData.WORLD_HALF
var spawn_point: Vector3 = Vector3(0.0, 2.0, 0.0)
var reduced_motion: bool = false
## Set by settings and upgrades.
var speed_scale: float = 1.0
var glide_fall: float = GameConfig.GLIDE_FALL_CAP
var grip_bonus: float = 0.0
var sneaking: bool = false
## Seconds of thistledown lift left, and upward air speed at this spot.
var float_time: float = 0.0
var updraft: float = 0.0
## When set, replaces the lawn's edges, and falling below `floor_y` rescues.
var area_bounds: AABB = AABB()
var floor_y: float = GameConfig.RESCUE_Y
var tuck_time: float = 0.0
var still_time: float = 0.0
## How quickly a roll dies down on level ground. Less is further.
var roll_drag: float = 0.55
## The bombardier trick: one burst per jump, learned from Cinder.
var puff_known: bool = false
## Riding a cricket: faster and higher, but only on open ground.
var mounted: bool = false
## How far the rider sits above the ground, set by the cricket's gait.
var saddle_lift: float = 3.1
## Set by charms.
var jump_scale: float = 1.0
var quiet: bool = false
## Millimetres slid down sloping silk since the last read.
var zip_distance: float = 0.0
## What the feet are on, or null. Moving ground uses it to carry the beetle.
var ground_body: Object = null

var _cam: MacroCamera
var _silk: SilkManager
var _router: InputRouter
var _sketchables: Array[Sketchable] = []
var _rig: BugRigIK
var _rig_basis: Basis = Basis.IDENTITY
var _rig_pos: Vector3 = Vector3.ZERO
var _thread: SilkLine

var _query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.new()
var _hit: PhysicsIntersectRayResult3D = PhysicsIntersectRayResult3D.new()

var _normal: Vector3 = Vector3.UP
# "Stick up" on the current surface. Carried over edges while the stick is held.
var _ref_fwd: Vector3 = Vector3.FORWARD
var _move_dir: Vector3 = Vector3.ZERO
# Seconds spent on level ground.
var _level_time: float = 0.0
var _move_amount: float = 0.0
var _coyote: float = 0.0
var _jump_buffer: float = 0.0
var _latch_lock: float = 0.0
var _silk_lock: float = 0.0
var _air_time: float = 0.0
var _safe_point: Vector3 = Vector3(0.0, 2.0, 0.0)
var _line: SilkLine
var _line_t: float = 0.0
var _rappel_anchor: Vector3 = Vector3.ZERO
var _rappel_normal: Vector3 = Vector3.DOWN
var _rappel_len: float = 0.0
var _swing: Vector2 = Vector2.ZERO
var _swing_vel: Vector2 = Vector2.ZERO
var _survey_beacon: Sketchable
var _survey_progress: float = 0.0
var _survey_from: MoveState = MoveState.SURFACE
var _puff_ready: bool = true
var _rolling: bool = false
var _roll_angle: float = 0.0
var _shadow: MeshInstance3D
var _shadow_material: StandardMaterial3D


func _init() -> void:
	collision_layer = GameConfig.LAYER_PLAYER
	collision_mask = GameConfig.PROBE_MASK
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	_query.collision_mask = GameConfig.PROBE_MASK
	_query.hit_back_faces = false


func _ready() -> void:
	var sphere: SphereShape3D = SphereShape3D.new()
	sphere.radius = 0.75
	var collider: CollisionShape3D = CollisionShape3D.new()
	collider.shape = sphere
	add_child(collider)
	_rig = BugRigIK.new()
	_rig.name = "Rig"
	_rig.top_level = true
	add_child(_rig)
	_rig_pos = global_position
	_thread = SilkLine.new()
	_thread.name = "RappelThread"
	_thread.top_level = true
	_thread.visible = false
	var thread_material: StandardMaterial3D = StandardMaterial3D.new()
	thread_material.shading_mode = StandardMaterial3D.SHADING_MODE_UNSHADED
	thread_material.albedo_color = Color("eef2fb")
	thread_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_thread.material_override = thread_material
	add_child(_thread)
	_build_shadow()


## `silk` may be null: the beetle then simply has no lines to walk on.
func attach_dependencies(cam: MacroCamera, silk: SilkManager, router: InputRouter, beacons: Array[LandmarkBeacon]) -> void:
	_cam = cam
	_silk = silk
	_router = router
	_sketchables.clear()
	for beacon: LandmarkBeacon in beacons:
		_sketchables.append(beacon)


func is_gliding() -> bool:
	return move_state == MoveState.AIRBORNE and _router != null and _router.is_jump_pressed() and (velocity.y < 0.0 or (updraft > 0.0 and velocity.y < updraft + 2.0)) and _air_time > 0.12


func get_survey_progress() -> float:
	return _survey_progress


## Nearest thing within reach that is not in the atlas yet, or null.
func get_survey_target() -> Sketchable:
	var best: Sketchable = null
	var best_d: float = INF
	for beacon: Sketchable in _sketchables:
		if not is_instance_valid(beacon) or beacon.is_discovered() or not beacon.is_sketchable():
			continue
		var d: float = global_position.distance_to(beacon.global_position)
		if d < beacon.survey_radius and d < best_d:
			best_d = d
			best = beacon
	return best


func can_rappel() -> bool:
	return move_state == MoveState.SILK_WALK or (move_state == MoveState.SURFACE and _normal.y < 0.25)


func can_puff() -> bool:
	return puff_known and _puff_ready and move_state == MoveState.AIRBORNE and _air_time > 0.08


## Moves the beetle with the ground under it.
func ride(step: Vector3) -> void:
	global_position += step
	_rig_pos += step


## Whether the stick or the jump button is asking for a step right now.
func wants_to_move() -> bool:
	return _router != null and (_router.move_vec.length() > 0.15 or _router.is_jump_pressed())


func is_rolling() -> bool:
	return _rolling


func wear(id: String) -> void:
	_rig.wear(id)


func set_paint(colors: Array) -> void:
	_rig.set_paint(colors)


func mount() -> void:
	mounted = true


func dismount() -> void:
	if not mounted:
		return
	mounted = false
	_rig_pos = global_position
	dismounted.emit()


## Where the cricket stands under its rider.
func get_saddle() -> Transform3D:
	return Transform3D(_rig_basis, _rig_pos - current_up * GameConfig.GROUND_CLEARANCE)


func walk_speed() -> float:
	if mounted:
		return GameConfig.PLAYER_WALK_SPEED * speed_scale * RIDE_SPEED
	return GameConfig.PLAYER_WALK_SPEED * speed_scale * (0.45 if sneaking else 1.0)


## Legs in, playing dead. Hunters lose interest.
func is_hidden() -> bool:
	return tuck_time > 0.5 and not _rolling


## Is there a roof within `reach` overhead?
func is_sheltered(reach: float = 70.0) -> bool:
	return _ray(global_position + Vector3.UP * 0.2, global_position + Vector3.UP * reach)


## Throws the beetle into the air: bounces, knocks and gusts.
func launch(new_velocity: Vector3, lock: float = 0.18) -> void:
	dismount()
	_thread.visible = false
	_line = null
	_silk_lock = 0.5
	_coyote = 0.0
	velocity = new_velocity
	_set_state(MoveState.AIRBORNE)
	_latch_lock = lock


func add_sketchable(item: Sketchable) -> void:
	_sketchables.append(item)


func get_silk_anchor_fallback() -> Vector3:
	return global_position - current_up * GameConfig.GROUND_CLEARANCE


func apply_dew_splash(wetness_amount: float) -> void:
	wetness = clampf(wetness + wetness_amount, 0.0, 1.0)
	if _silk != null:
		_silk.refill_spool(DEW_SPOOL_REFILL)
	dew_splashed.emit(wetness_amount)


## Returns to the last level ground the beetle stood on.
func force_rescue() -> void:
	if area_bounds.has_volume():
		teleport(spawn_point)
		rescued.emit()
		return
	velocity = Vector3.ZERO
	_line = null
	_thread.visible = false
	if not _place_on_ground(_safe_point) and not _place_on_ground(spawn_point):
		global_position = spawn_point
		_set_state(MoveState.AIRBORNE)
	_rig_pos = global_position
	rescued.emit()


func teleport(pos: Vector3) -> void:
	dismount()
	_silk_lock = 0.0
	velocity = Vector3.ZERO
	_line = null
	_thread.visible = false
	if not _place_on_ground(pos):
		global_position = pos
		_set_state(MoveState.AIRBORNE)
	_rig_pos = global_position


func _place_on_ground(pos: Vector3) -> bool:
	if not _ray(pos + Vector3.UP * 4.0, pos + Vector3.DOWN * 220.0):
		return false
	_normal = _hit.normal
	current_up = _normal
	surface_type = SurfaceMeta.read(_hit.collider)
	ground_body = _hit.collider
	global_position = _hit.position + _normal * GameConfig.GROUND_CLEARANCE
	_ref_fwd = MathNoise.tangent(_ref_fwd, _normal, MathNoise.any_tangent(_normal))
	current_fwd = MathNoise.tangent(current_fwd, _normal, _ref_fwd)
	# Forget the carried heading: the next stick input is read fresh.
	_ref_fwd = Vector3.ZERO
	_latch_lock = 0.0
	_set_state(MoveState.SURFACE)
	return true


func _physics_process(delta: float) -> void:
	_latch_lock = maxf(_latch_lock - delta, 0.0)
	_silk_lock = maxf(_silk_lock - delta, 0.0)
	_coyote = maxf(_coyote - delta, 0.0)
	_jump_buffer = maxf(_jump_buffer - delta, 0.0)
	wetness = maxf(wetness - GameConfig.WETNESS_DECAY_RATE * delta, 0.0)
	if _router != null and _router.consume_jump_pressed():
		_jump_buffer = GameConfig.JUMP_BUFFER_TIME
	_update_move_dir(delta)
	match move_state:
		MoveState.SURFACE:
			_tick_surface(delta)
		MoveState.SILK_WALK:
			_tick_silk(delta)
		MoveState.AIRBORNE:
			_tick_air(delta)
		MoveState.RAPPEL:
			_tick_rappel(delta)
		MoveState.SURVEY:
			_tick_survey(delta)
		MoveState.TUCK:
			_tick_tuck(delta)
	still_time = still_time + delta if velocity.length() < 1.5 else 0.0
	float_time = maxf(float_time - delta, 0.0)
	_clamp_to_world()
	if global_position.y < floor_y:
		force_rescue()
	_update_presentation(delta)


# --- Heading ---------------------------------------------------------------

func _update_move_dir(delta: float) -> void:
	var stick: Vector2 = _router.move_vec if _router != null else Vector2.ZERO
	_move_amount = minf(stick.length(), 1.0)
	var up: Vector3 = _normal if move_state == MoveState.SURFACE or move_state == MoveState.SURVEY or move_state == MoveState.TUCK else Vector3.UP
	var cam_fwd: Vector3 = Vector3.FORWARD
	var cam_right: Vector3 = Vector3.RIGHT
	if _cam != null:
		cam_fwd = Quaternion(Vector3.UP, _cam.get_yaw()) * Vector3.FORWARD
		cam_right = Quaternion(Vector3.UP, _cam.get_yaw()) * Vector3.RIGHT
	# On floors and ceilings "up" on the stick is away from the camera; on
	# walls it is up the wall.
	var steep: float = smoothstep(0.35, 0.75, 1.0 - absf(up.y))
	_level_time = _level_time + delta if up.y > 0.85 else 0.0
	var ideal: Vector3 = MathNoise.tangent(cam_fwd.lerp(Vector3.UP, steep), up, MathNoise.any_tangent(up))
	_ref_fwd = MathNoise.tangent(_ref_fwd, up, ideal)
	if _move_amount < 0.05:
		_ref_fwd = ideal
		_move_dir = Vector3.ZERO
		return
	# While the stick is held, keep walking straight over a crest instead of
	# flipping to the new surface's own idea of "up".
	if _ref_fwd.dot(ideal) > -0.35:
		_ref_fwd = MathNoise.tangent(_ref_fwd.lerp(ideal, MathNoise.damp(12.0, delta)), up, ideal)
	elif _level_time > LEVEL_SETTLE:
		# Back on level ground the camera decides again, or the stick would stay
		# reversed until it is let go.
		_ref_fwd = _turn_toward(_ref_fwd, ideal, 9.0, delta)
	var right: Vector3 = _ref_fwd.cross(up)
	if right.dot(cam_right) < -0.2:
		right = -right
	_move_dir = MathNoise.tangent(right * stick.x - _ref_fwd * stick.y, up, _ref_fwd)


# --- Surface ---------------------------------------------------------------

func _tick_surface(delta: float) -> void:
	if _try_begin_survey() or _try_begin_rappel() or _try_tuck():
		return
	if _jump_buffer > 0.0:
		_jump()
		return
	if _try_enter_silk(SILK_LATCH_SURFACE, true):
		return
	var params: Dictionary = GameConfig.get_surface_params(surface_type)
	var grip: float = float(params["grip"]) * (1.0 - float(params["wet_loss"]) * wetness * (1.0 - grip_bonus))
	var slick: float = float(params["slick"]) * (1.0 - grip_bonus)
	grip = lerpf(grip, 1.0, grip_bonus)
	var goal: Vector3 = _move_dir * (_move_amount * walk_speed() * float(params["speed_mult"]))
	velocity = velocity - _normal * velocity.dot(_normal)
	velocity = velocity.lerp(goal, MathNoise.damp(14.0 * grip, delta))
	if slick > 0.0:
		var downhill: Vector3 = Vector3.DOWN + _normal * _normal.y
		velocity += downhill * (GameConfig.GRAVITY_ACCEL * slick * (1.0 + wetness) * delta)
		if _normal.y < -0.1:
			_detach(GameConfig.DETACH_RELATCH_LOCK)
			return
	var distance: float = velocity.length() * delta
	if distance < 0.0005:
		distance = 0.0
	var steps: int = maxi(ceili(distance / STEP_LENGTH), 1)
	for i: int in steps:
		if not _advance(distance / float(steps)):
			_detach(0.0)
			return
	if _move_amount > 0.05:
		current_fwd = _turn_toward(current_fwd, _move_dir, 13.0, delta)
	if mounted and _normal.y < RIDE_SLOPE:
		dismount()
	if _normal.y > 0.82 and slick <= 0.0:
		_safe_point = global_position


## Moves one short step along the surface. Returns false when nothing is left
## to stand on.
func _advance(distance: float) -> bool:
	var pos: Vector3 = global_position
	var dir: Vector3 = velocity.normalized()
	if distance > 0.0:
		# A wall or slope ahead: climb onto it.
		if _ray(pos, pos + dir * (WALL_PROBE + distance)) and _hit.normal.dot(_normal) < 0.96:
			_stand_on_hit()
			return true
	var next: Vector3 = pos + dir * distance
	var drop: float = GameConfig.GROUND_CLEARANCE + PROBE_DROP + GameConfig.DETACH_HYSTERESIS
	if _ray(next + _normal * PROBE_LIFT, next - _normal * drop):
		_stand_on_hit()
		return true
	if distance <= 0.0:
		return false
	# Past an edge: look back at the side face, shallow first for thin blades.
	for depth: float in [0.25, 0.8, 1.6]:
		var below: Vector3 = next - _normal * (GameConfig.GROUND_CLEARANCE + depth)
		if _ray(below, below - dir * 2.6) and _hit.normal.dot(dir) > 0.2:
			_stand_on_hit()
			return true
	return false


func _stand_on_hit() -> void:
	var new_normal: Vector3 = _hit.normal
	if new_normal.length_squared() < 0.5:
		return
	var turn: Quaternion = MathNoise.arc(_normal, new_normal, _ref_fwd.cross(_normal))
	velocity = turn * velocity
	current_fwd = MathNoise.tangent(turn * current_fwd, new_normal, MathNoise.any_tangent(new_normal))
	_ref_fwd = MathNoise.tangent(turn * _ref_fwd, new_normal, current_fwd)
	_normal = new_normal
	surface_type = SurfaceMeta.read(_hit.collider)
	ground_body = _hit.collider
	global_position = _hit.position + new_normal * GameConfig.GROUND_CLEARANCE


func _detach(lock: float) -> void:
	_coyote = GameConfig.COYOTE_TIME
	_latch_lock = lock
	_set_state(MoveState.AIRBORNE)


func _jump() -> void:
	_jump_buffer = 0.0
	_coyote = 0.0
	var push: Vector3 = Vector3.UP
	if move_state == MoveState.SURFACE and _normal.y < 0.7:
		push = (_normal + Vector3.UP * 0.7).normalized() if _normal.y > -0.3 else _normal * 0.35
	velocity = push * (GameConfig.JUMP_UP_IMPULSE * jump_scale * (RIDE_JUMP if mounted else 1.0)) + _move_dir * (_move_amount * GameConfig.JUMP_FWD_IMPULSE) + velocity * 0.25
	_latch_lock = GameConfig.JUMP_RELATCH_LOCK
	_silk_lock = GameConfig.DETACH_RELATCH_LOCK
	if _line != null and is_instance_valid(_line) and _silk != null:
		_silk.pluck_line(_line, 0.9)
	_line = null
	ProceduralAudio.play_sfx("jump", randf_range(0.95, 1.06), -9.0)
	jumped.emit()
	_set_state(MoveState.AIRBORNE)


# --- Air -------------------------------------------------------------------

func _tick_air(delta: float) -> void:
	_air_time += delta
	if _coyote > 0.0 and _jump_buffer > 0.0:
		_jump()
	if can_puff() and _router.consume_pressed(&"rappel"):
		_puff()
	var gliding: bool = is_gliding()
	velocity.y -= GameConfig.GRAVITY_ACCEL * delta
	var cap: float = glide_fall if gliding else GameConfig.TERMINAL_FALL_SPEED
	if float_time > 0.0:
		cap = 5.0
	if velocity.y < -cap:
		# Opening the wings brakes hard but not instantly.
		velocity.y = minf(velocity.y + GLIDE_BRAKE * delta, -cap)
	if gliding and updraft > 0.0:
		velocity.y = move_toward(velocity.y, updraft, (GameConfig.GRAVITY_ACCEL + 160.0) * delta)
	var air_speed: float = (GameConfig.GLIDE_SPEED if gliding or float_time > 0.0 else GameConfig.PLAYER_WALK_SPEED) * speed_scale
	if mounted:
		air_speed = walk_speed()
	var steer: Vector3 = _move_dir * (_move_amount * air_speed)
	var flat: Vector3 = Vector3(velocity.x, 0.0, velocity.z).lerp(steer, MathNoise.damp(4.0 if gliding else 3.0, delta))
	if gliding:
		flat += WindSystem.sample_wind(global_position) * (26.0 * delta)
	velocity = Vector3(flat.x, velocity.y, flat.z)
	if _move_amount > 0.05:
		current_fwd = _turn_toward(current_fwd, _move_dir, 7.0, delta)
	if velocity.y < 0.0 and _try_enter_silk(SILK_LATCH_AIR, false):
		return
	var collision: KinematicCollision3D = move_and_collide(velocity * delta)
	if collision == null:
		return
	if _latch_lock > 0.0:
		velocity = velocity.slide(collision.get_normal())
		return
	_land(collision)


func _puff() -> void:
	_puff_ready = false
	_coyote = 0.0
	var dir: Vector3 = _move_dir if _move_amount > 0.2 else MathNoise.tangent(current_fwd, Vector3.UP, Vector3.FORWARD)
	velocity = dir * PUFF_SPEED + Vector3.UP * PUFF_LIFT
	current_fwd = dir
	if _cam != null:
		_cam.add_trauma(0.3)
	puffed.emit()


func _land(collision: KinematicCollision3D) -> void:
	var impact: float = maxf(-velocity.dot(collision.get_normal()), 0.0)
	# Trimesh edges can report a blended normal, so confirm the face with a ray.
	var contact: Vector3 = collision.get_position()
	var inward: Vector3 = (contact - global_position).normalized()
	if _ray(global_position, contact + inward * 0.6):
		_normal = _hit.normal
		surface_type = SurfaceMeta.read(_hit.collider)
		global_position = _hit.position + _normal * GameConfig.GROUND_CLEARANCE
	else:
		_normal = collision.get_normal()
		surface_type = SurfaceMeta.read(collision.get_collider())
		global_position = contact + _normal * GameConfig.GROUND_CLEARANCE
	ground_body = collision.get_collider()
	velocity = (velocity - _normal * velocity.dot(_normal)) * 0.45
	velocity = velocity.limit_length(walk_speed())
	current_fwd = MathNoise.tangent(current_fwd, _normal, MathNoise.any_tangent(_normal))
	_ref_fwd = MathNoise.tangent(_ref_fwd, _normal, current_fwd)
	_set_state(MoveState.SURFACE)
	var weight: float = clampf(impact / GameConfig.TERMINAL_FALL_SPEED, 0.0, 1.0)
	if weight > 0.2:
		ProceduralAudio.play_sfx("land", 1.15 - weight * 0.3, linear_to_db(weight) - 4.0)
		if _cam != null:
			_cam.add_trauma(weight * 0.4)
	else:
		ProceduralAudio.play_footstep(surface_type, 0.8)
	if collision.get_collider() is CollisionObject3D and (collision.get_collider() as CollisionObject3D).collision_layer == GameConfig.LAYER_GRASS:
		ProceduralAudio.play_sfx("grass_flick", 1.0, -8.0)
	landed.emit(impact)


# --- Silk ------------------------------------------------------------------

func _try_enter_silk(radius: float, needs_heading: bool) -> bool:
	if _silk == null or _silk_lock > 0.0:
		return false
	if needs_heading and _move_amount < 0.3:
		return false
	var found: Dictionary = _silk.find_walkable_line(global_position, radius)
	if found.is_empty():
		return false
	var line: SilkLine = found["line"]
	var t: float = found["t"]
	if needs_heading:
		# Step on only when walking inward along the strand, not across it.
		var inward: Vector3 = line.tangent_at(t) * (1.0 if t < 0.5 else -1.0)
		var flat: Vector3 = Vector3(inward.x, 0.0, inward.z).normalized()
		if _move_dir.dot(flat) < 0.72 or t > 0.2 and t < 0.8:
			return false
	_line = line
	_line_t = clampf(t, 0.02, 0.98)
	_silk.pluck_line(line, 0.5)
	velocity = Vector3.ZERO
	_set_state(MoveState.SILK_WALK)
	return true


func _tick_silk(delta: float) -> void:
	if not is_instance_valid(_line) or _line.is_queued_for_deletion():
		_line = null
		_detach(0.0)
		return
	if _try_begin_survey() or _try_begin_rappel():
		return
	if _jump_buffer > 0.0:
		_jump()
		return
	var tangent: Vector3 = _line.tangent_at(_line_t)
	var flat: Vector3 = Vector3(tangent.x, 0.0, tangent.z)
	# On a near-vertical strand the stick climbs instead of matching a heading.
	var along: float = _move_dir.dot(flat.normalized()) if flat.length() > 0.35 else signf(tangent.y) * -_router.move_vec.y
	along = 0.0 if absf(along) < 0.2 else along
	var speed: float = walk_speed() * float(GameConfig.get_surface_params(GameConfig.SurfaceType.SILK_LINE)["speed_mult"])
	var advance: float = along * _move_amount * speed
	var descent: float = -tangent.y * signf(advance)
	var boost: float = 1.0 + ZIP_BOOST * smoothstep(0.10, 0.45, descent) if absf(advance) > 0.5 else 1.0
	advance *= boost
	if boost > 1.25:
		zip_distance += absf(velocity.dot(tangent)) * delta
	velocity = velocity.lerp(tangent * advance, MathNoise.damp(12.0, delta))
	_line_t += velocity.dot(tangent) * delta / maxf(_line.span_length, 1.0)
	if (_line_t <= 0.0 and advance < 0.0) or (_line_t >= 1.0 and advance > 0.0):
		_leave_silk_end(tangent * signf(advance))
		return
	_line_t = clampf(_line_t, 0.0, 1.0)
	_follow_line()
	surface_type = GameConfig.SurfaceType.SILK_LINE
	if absf(advance) > 0.5:
		current_fwd = _turn_toward(current_fwd, MathNoise.tangent(tangent * signf(advance), Vector3.UP, current_fwd), 10.0, delta)


func _follow_line() -> void:
	global_position = _line.point_at(_line_t) + Vector3.UP * GameConfig.GROUND_CLEARANCE
	_normal = Vector3.UP


func _leave_silk_end(outward: Vector3) -> void:
	var anchor: Vector3 = _line.anchor_a if _line_t < 0.5 else _line.anchor_b
	_line = null
	_silk_lock = GameConfig.DETACH_RELATCH_LOCK
	_normal = Vector3.UP
	var chest: Vector3 = anchor + Vector3.UP * GameConfig.GROUND_CLEARANCE
	if _ray(chest - outward * 0.5, chest + outward * 2.5) or _ray(chest, chest + Vector3.DOWN * 3.0):
		_stand_on_hit()
		_set_state(MoveState.SURFACE)
		return
	_detach(0.0)


# --- Rappel ----------------------------------------------------------------

func _try_begin_rappel() -> bool:
	if _router == null or not _router.consume_pressed(&"rappel") or not can_rappel():
		return false
	_rappel_normal = _normal
	_rappel_anchor = global_position - _normal * GameConfig.GROUND_CLEARANCE
	if move_state == MoveState.SILK_WALK:
		_rappel_normal = Vector3.UP
	# Step off a wall far enough that the thread hangs clear of it.
	var clear: Vector3 = global_position + _normal * 0.8 + Vector3.DOWN * 1.5
	_rappel_len = 3.0
	var offset: Vector3 = clear - _rappel_anchor
	_swing = Vector2(offset.x, offset.z)
	_swing_vel = Vector2.ZERO
	_line = null
	velocity = Vector3.ZERO
	_normal = Vector3.UP
	_thread.visible = true
	ProceduralAudio.play_sfx("silk_zip", 0.8, -10.0)
	_set_state(MoveState.RAPPEL)
	return true


func _tick_rappel(delta: float) -> void:
	if _jump_buffer > 0.0 or _router.consume_pressed(&"rappel"):
		_end_rappel()
		_jump_buffer = 0.0
		velocity = _move_dir * (_move_amount * GameConfig.JUMP_FWD_IMPULSE) + Vector3(_swing_vel.x, 0.0, _swing_vel.y)
		_detach(GameConfig.JUMP_RELATCH_LOCK)
		_coyote = 0.0
		return
	_rappel_len = clampf(_rappel_len + _router.move_vec.y * RAPPEL_SPEED * delta, 1.0, RAPPEL_MAX)
	var wind: Vector3 = WindSystem.sample_wind(global_position)
	var push: Vector2 = Vector2(wind.x, wind.z) * (3.0 if reduced_motion else 9.0)
	_swing_vel += (push - _swing * (GameConfig.GRAVITY_ACCEL * 0.35 / maxf(_rappel_len, 4.0))) * delta
	_swing_vel *= exp(-1.3 * delta)
	_swing += _swing_vel * delta
	var goal: Vector3 = _rappel_anchor + Vector3(_swing.x, -_rappel_len, _swing.y)
	var motion: Vector3 = goal - global_position
	if _router.move_vec.y < -0.2 and _rappel_len <= 1.6:
		# Climbed back to the anchor: grab the surface it hangs from.
		if _rappel_normal.y < 0.25 and _ray(_rappel_anchor + _rappel_normal * 1.5, _rappel_anchor - _rappel_normal):
			_end_rappel()
			_normal = _rappel_normal
			_stand_on_hit()
			_set_state(MoveState.SURFACE)
			return
	var collision: KinematicCollision3D = move_and_collide(motion)
	velocity = motion / maxf(delta, 0.0001)
	if collision != null:
		if collision.get_normal().y > 0.4 and _router.move_vec.y >= 0.0:
			_end_rappel()
			_land(collision)
			return
		# Bounce softly off side walls.
		_swing_vel = -_swing_vel * 0.3
		var offset: Vector3 = global_position - _rappel_anchor
		_swing = Vector2(offset.x, offset.z)
		_rappel_len = clampf(-offset.y, 1.0, RAPPEL_MAX)
	_thread.configure(_rappel_anchor, global_position + current_up * 0.3, 0.0)
	_thread.rebuild_ribbon(0.05)


func _end_rappel() -> void:
	_thread.visible = false
	velocity = velocity.limit_length(40.0)


# --- Survey ----------------------------------------------------------------

func _try_begin_survey() -> bool:
	if _router == null or not _router.is_held(&"survey"):
		return false
	var target: Sketchable = get_survey_target()
	if target == null:
		return false
	_survey_beacon = target
	_survey_progress = 0.0
	_survey_from = move_state
	velocity = Vector3.ZERO
	_set_state(MoveState.SURVEY)
	ProceduralAudio.set_pen_scratch_active(true)
	return true


func _tick_survey(delta: float) -> void:
	var line_lost: bool = _survey_from == MoveState.SILK_WALK and not is_instance_valid(_line)
	if line_lost or not _router.is_held(&"survey") or not is_instance_valid(_survey_beacon) or not _survey_beacon.is_sketchable():
		_end_survey()
		return
	if _survey_from == MoveState.SILK_WALK:
		_follow_line()
	var look: Vector3 = MathNoise.tangent(_survey_beacon.global_position - global_position, _normal, current_fwd)
	current_fwd = _turn_toward(current_fwd, look, 6.0, delta)
	_survey_progress += delta / maxf(_survey_beacon.hold_seconds, 0.05)
	if _survey_progress >= 1.0:
		var beacon: Sketchable = _survey_beacon
		_end_survey()
		beacon.complete_discovery()


func _end_survey() -> void:
	_survey_beacon = null
	_survey_progress = 0.0
	ProceduralAudio.set_pen_scratch_active(false)
	if _survey_from == MoveState.SILK_WALK and not is_instance_valid(_line):
		_line = null
		_set_state(MoveState.AIRBORNE)
	else:
		_set_state(_survey_from)


# --- Tuck -----------------------------------------------------------------

func _try_tuck() -> bool:
	if _router == null or not _router.is_held(&"rappel") or _normal.y < 0.25:
		return false
	tuck_time = 0.0
	_rolling = _move_amount > 0.3 and not mounted
	if _rolling:
		velocity = velocity.limit_length(ROLL_TOP)
	else:
		velocity = Vector3.ZERO
	ProceduralAudio.play_footstep(surface_type, 1.0)
	_set_state(MoveState.TUCK)
	return true


func _tick_tuck(delta: float) -> void:
	tuck_time += delta
	if _jump_buffer > 0.0 and _rolling:
		# Out of a roll a jump keeps what the slope gave.
		var carry: Vector3 = velocity
		_jump()
		velocity += carry * 0.75
		return
	if not _router.is_held(&"rappel") or _jump_buffer > 0.0:
		_jump_buffer = 0.0
		velocity = velocity.limit_length(walk_speed())
		_set_state(MoveState.SURFACE)
		return
	if not _rolling:
		velocity = Vector3.ZERO
		_rolling = _move_amount > 0.5 and tuck_time > 0.15
		if not _rolling:
			return
	_tick_roll(delta)


func _tick_roll(delta: float) -> void:
	velocity -= _normal * velocity.dot(_normal)
	var downhill: Vector3 = Vector3.DOWN + _normal * _normal.y
	velocity += downhill * (GameConfig.GRAVITY_ACCEL * ROLL_PULL * delta)
	var speed: float = velocity.length()
	if _move_amount > 0.1:
		# A push gets a roll going, and after that it only steers.
		if speed < ROLL_KEEP:
			velocity += _move_dir * (_move_amount * ROLL_PUSH * delta)
		if speed > 4.0 and velocity.normalized().dot(_move_dir) > -0.5:
			velocity = _turn_toward(velocity.normalized(), _move_dir, 3.2, delta) * velocity.length()
	velocity *= exp(-(roll_drag if _move_amount > 0.1 else 2.6) * delta)
	velocity = velocity.limit_length(ROLL_TOP)
	speed = velocity.length()
	if speed < 2.0 and _move_amount < 0.1:
		_rolling = false
		tuck_time = 0.0
		velocity = Vector3.ZERO
		return
	current_fwd = MathNoise.tangent(velocity, _normal, current_fwd)
	var distance: float = speed * delta
	var steps: int = maxi(ceili(distance / STEP_LENGTH), 1)
	for i: int in steps:
		var was: Vector3 = _normal
		if not _advance(distance / float(steps)):
			_detach(0.0)
			return
		if was.dot(_normal) < 0.6:
			# A wall, or a sharp edge.
			ProceduralAudio.play_sfx("land", 1.2, -5.0)
			if _cam != null:
				_cam.add_trauma(clampf(speed / ROLL_TOP, 0.1, 0.5))
			velocity = Vector3.ZERO
			_set_state(MoveState.SURFACE)
			return
		if speed > ROLL_FAST and velocity.dot(_normal - was) > 0.05 * speed and velocity.y > 2.0:
			# Over a crest at speed: let go of the ground.
			_detach(0.12)
			velocity += Vector3.UP * speed * 0.25
			return
	var turn: float = _roll_angle
	_roll_angle = fposmod(_roll_angle + distance / ROLL_RADIUS, TAU)
	if _roll_angle < turn:
		ProceduralAudio.play_footstep(surface_type, 0.5 + speed / ROLL_TOP)
	rolled.emit(distance)


# --- Shared ----------------------------------------------------------------

func _set_state(next: MoveState) -> void:
	if next == move_state:
		return
	if move_state == MoveState.SURVEY:
		_survey_progress = 0.0
		ProceduralAudio.set_pen_scratch_active(false)
	move_state = next
	if mounted and next in [MoveState.SILK_WALK, MoveState.RAPPEL, MoveState.TUCK]:
		dismount()
	if next != MoveState.TUCK:
		tuck_time = 0.0
		_rolling = false
	if next == MoveState.SURFACE:
		float_time = 0.0
	if next == MoveState.SURFACE or next == MoveState.SILK_WALK:
		_puff_ready = true
	if next == MoveState.AIRBORNE or next == MoveState.SILK_WALK or next == MoveState.RAPPEL:
		ground_body = null
	if next == MoveState.AIRBORNE:
		_air_time = 0.0
		_normal = Vector3.UP
	state_changed.emit(next)


func _ray(from: Vector3, to: Vector3) -> bool:
	_query.from = from
	_query.to = to
	return get_world_3d().direct_space_state.intersect_ray_into(_query, _hit)


func _turn_toward(from: Vector3, to: Vector3, rate: float, delta: float) -> Vector3:
	var axis: Vector3 = _normal if move_state != MoveState.AIRBORNE else Vector3.UP
	var angle: float = from.signed_angle_to(to, axis)
	return (Quaternion(axis, angle * MathNoise.damp(rate, delta)) * from).normalized()


func _clamp_to_world() -> void:
	if area_bounds.has_volume():
		global_position = global_position.clamp(area_bounds.position, area_bounds.end)
		return
	var limit: float = world_half - EDGE_MARGIN
	var pos: Vector3 = global_position
	if absf(pos.x) <= limit and absf(pos.z) <= limit:
		return
	global_position = Vector3(clampf(pos.x, -limit, limit), pos.y, clampf(pos.z, -limit, limit))


func _update_presentation(delta: float) -> void:
	var goal_up: Vector3 = _normal if move_state != MoveState.AIRBORNE and move_state != MoveState.RAPPEL else Vector3.UP
	var weight: float = MathNoise.damp(14.0 if move_state == MoveState.SURFACE else 8.0, delta)
	current_up = (Quaternion.IDENTITY.slerp(MathNoise.arc(current_up, goal_up, current_fwd.cross(current_up)), weight) * current_up).normalized()
	var fwd: Vector3 = MathNoise.tangent(current_fwd, current_up, MathNoise.any_tangent(current_up))
	if move_state == MoveState.AIRBORNE:
		current_fwd = MathNoise.tangent(current_fwd, Vector3.UP, fwd)
	var goal_basis: Basis = Basis(fwd.cross(current_up), current_up, -fwd).orthonormalized()
	_rig_basis = Basis(_rig_basis.get_rotation_quaternion().slerp(goal_basis.get_rotation_quaternion(), MathNoise.damp(24.0, delta)))
	# Probing snaps between faces; the visible body eases across instead.
	_rig_pos = _rig_pos.lerp(global_position, MathNoise.damp(32.0, delta))
	if _rig_pos.distance_squared_to(global_position) > 16.0:
		_rig_pos = global_position
	_rig.global_transform = Transform3D(_rig_basis, _rig_pos + (_rig_basis.y * saddle_lift if mounted else Vector3.ZERO))
	if _rolling:
		# End over end, around the middle of the body.
		var heart: Vector3 = _rig.global_position + _rig_basis.y * 0.1
		_rig.global_transform = Transform3D(Basis(_rig_basis.x, -_roll_angle), heart - Basis(_rig_basis.x, -_roll_angle) * (heart)) * _rig.global_transform
	elif _roll_angle != 0.0:
		_roll_angle = 0.0
	_rig.rolling = _rolling
	_rig.reduced_motion = reduced_motion
	_rig.on_line = move_state == MoveState.SILK_WALK or (move_state == MoveState.SURVEY and _survey_from == MoveState.SILK_WALK)
	var on_feet: bool = move_state == MoveState.SURFACE or move_state == MoveState.SILK_WALK or move_state == MoveState.SURVEY
	_rig.tucked = move_state == MoveState.TUCK
	if _rig.update_rig(delta, 0.0 if mounted else velocity.length(), on_feet or move_state == MoveState.TUCK, is_gliding() or float_time > 0.0, wetness):
		ProceduralAudio.play_footstep(surface_type, 0.45)
	_place_shadow()
	var sheltered: float = clampf(-_normal.y, 0.0, 1.0) * 0.8
	WindSystem.set_occlusion(lerpf(WindSystem.current_occlusion, sheltered, MathNoise.damp(3.0, delta)), sheltered)
	WindSystem.update_player_pos(global_position)
	ProceduralAudio.update_wind_bed(WindSystem.get_exposed_factor(global_position), WindSystem.current_muffle)


# A soft spot straight below. On foot it grounds the beetle, and in the air it
# shows where a jump will land.
func _build_shadow() -> void:
	_shadow = MeshInstance3D.new()
	_shadow.name = "LandingShadow"
	_shadow.top_level = true
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2.ONE * 5.2
	quad.orientation = PlaneMesh.FACE_Y
	_shadow.mesh = quad
	_shadow_material = StandardMaterial3D.new()
	_shadow_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shadow_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_shadow_material.albedo_texture = SkyHazards._soft_disc()
	_shadow.material_override = _shadow_material
	_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_shadow)


func _place_shadow() -> void:
	var airborne: bool = move_state == MoveState.AIRBORNE or move_state == MoveState.RAPPEL or move_state == MoveState.SILK_WALK
	var at: Vector3 = global_position - current_up * (GameConfig.GROUND_CLEARANCE - 0.12)
	var up: Vector3 = current_up
	var dark: float = 0.42
	var size: float = 0.85
	if airborne:
		_shadow.visible = _ray(global_position, global_position + Vector3.DOWN * SHADOW_REACH)
		if not _shadow.visible:
			return
		up = _hit.normal
		at = _hit.position + up * 0.14
		var fall: float = clampf(global_position.distance_to(at) / SHADOW_REACH, 0.0, 1.0)
		dark = lerpf(0.62, 0.30, fall)
		size = lerpf(0.8, 1.5, fall)
	_shadow.visible = true
	var side: Vector3 = MathNoise.any_tangent(up)
	_shadow.global_transform = Transform3D(Basis(side, up, side.cross(up)).scaled(Vector3.ONE * size), at)
	_shadow_material.albedo_color = Color(0.04, 0.05, 0.03, dark)

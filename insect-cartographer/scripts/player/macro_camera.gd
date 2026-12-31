class_name MacroCamera
extends Camera3D
## Third-person macro camera on a virtual spring arm. It leans partway toward
## the beetle's surface so climbs read clearly without rolling the horizon.

const MIN_DIST: float = 3.2
const COLLISION_PAD: float = 0.9
const PROBE_MASK: int = 3
const UP_BLEND: float = 0.34
const UP_BLEND_REDUCED: float = 0.14
const PITCH_MIN: float = -0.55
const PITCH_MAX: float = 1.30
const DEFAULT_PITCH: float = 0.34
const FOLLOW_IDLE: float = 1.35
const FOLLOW_SPEED: float = 8.0

const DIST_SURFACE: float = 10.6
const DIST_SILK: float = 11.4
const DIST_AIRBORNE: float = 12.8
const DIST_GLIDE: float = 14.6
const DIST_RAPPEL: float = 13.0
const DIST_SURVEY: float = 6.2
const FOV_SURFACE: float = 56.0
const FOV_SILK: float = 54.0
const FOV_GLIDE: float = 62.0
const FOV_SURVEY: float = 42.0

var _target: BugController
var _router: InputRouter
var _yaw: float = 0.0
var _pitch: float = DEFAULT_PITCH
var _dist: float = DIST_SURFACE
var _goal_dist: float = DIST_SURFACE
var _view_up: Vector3 = Vector3.UP
var _focus: Vector3 = Vector3.ZERO
var _shoulder: float = 0.0
var _underside: float = 0.0
var _trauma: float = 0.0
var _shake_time: float = 0.0
var _idle: float = 0.0
var _reduced_motion: bool = false
var _paused_orbit: bool = false
var _query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.new()
var _hit: PhysicsIntersectRayResult3D = PhysicsIntersectRayResult3D.new()


func _init() -> void:
	fov = FOV_SURFACE
	near = 0.15
	far = 2600.0
	_query.collision_mask = PROBE_MASK
	_query.hit_back_faces = false


func attach_dependencies(target: BugController, router: InputRouter) -> void:
	_target = target
	_router = router
	snap_to_target()


func set_orbit_angles(yaw: float, pitch: float) -> void:
	_yaw = wrapf(yaw, -PI, PI)
	_pitch = clampf(pitch, PITCH_MIN, PITCH_MAX)


func get_yaw() -> float:
	return _yaw


func get_pitch() -> float:
	return _pitch


func apply_settings(reduced_motion: bool, graphics_quality: int) -> void:
	_reduced_motion = reduced_motion
	if graphics_quality <= 0 or not bool(GameConfig.get_quality_params(graphics_quality)["dof"]):
		attributes = null
		return
	var practical: CameraAttributesPractical = CameraAttributesPractical.new()
	practical.dof_blur_far_enabled = true
	practical.dof_blur_far_distance = 150.0
	practical.dof_blur_far_transition = 160.0
	practical.dof_blur_amount = 0.05
	attributes = practical


func add_trauma(amount: float) -> void:
	_trauma = clampf(_trauma + amount, 0.0, 1.0)


## Slow turntable while a menu is open.
func set_paused_orbit(enabled: bool) -> void:
	_paused_orbit = enabled
	process_mode = Node.PROCESS_MODE_ALWAYS if enabled else Node.PROCESS_MODE_INHERIT


func reset_view_behind_target() -> void:
	if _target == null:
		return
	var fwd: Vector3 = _target.current_fwd
	if Vector2(fwd.x, fwd.z).length_squared() > 0.01:
		_yaw = atan2(-fwd.x, -fwd.z)
	_pitch = DEFAULT_PITCH
	snap_to_target()


func snap_to_target() -> void:
	if _target == null or not _target.is_inside_tree() or not is_inside_tree():
		return
	_view_up = _goal_up()
	_focus = _target.global_position + _target.current_up * 1.2
	_goal_dist = DIST_SURFACE
	_dist = DIST_SURFACE
	_apply_transform(0.0)


func _physics_process(delta: float) -> void:
	if _target == null:
		return
	if _paused_orbit:
		_yaw = wrapf(_yaw + (0.0 if _reduced_motion else 0.05) * delta, -PI, PI)
	else:
		_read_orbit(delta)
	_frame_state(delta)
	var blend: float = MathNoise.damp(5.0, delta)
	_view_up = (Quaternion.IDENTITY.slerp(MathNoise.arc(_view_up, _goal_up()), blend) * _view_up).normalized()
	var goal_focus: Vector3 = _target.global_position + _target.current_up * (3.6 if _target.mounted else 1.2)
	_focus = _focus.lerp(goal_focus, MathNoise.damp(16.0, delta))
	_apply_transform(delta)


func _read_orbit(delta: float) -> void:
	var look: Vector2 = _router.consume_cam_delta() if _router != null else Vector2.ZERO
	if look.length_squared() > 0.0000001:
		_idle = 0.0
		_yaw = wrapf(_yaw - look.x, -PI, PI)
		_pitch = clampf(_pitch + look.y, PITCH_MIN, PITCH_MAX)
		return
	_idle += delta
	var flat: Vector2 = Vector2(_target.velocity.x, _target.velocity.z)
	if _idle > FOLLOW_IDLE and flat.length() > FOLLOW_SPEED and _target.current_up.y > 0.5:
		var turn: float = wrapf(atan2(-flat.x, -flat.y) - _yaw, -PI, PI)
		# Walking toward the lens should not swing the view around.
		if absf(turn) < 2.3:
			_yaw = wrapf(_yaw + turn * MathNoise.damp(0.5 if _reduced_motion else 0.9, delta), -PI, PI)


func _goal_up() -> Vector3:
	match _target.move_state:
		BugController.MoveState.SILK_WALK, BugController.MoveState.AIRBORNE, BugController.MoveState.RAPPEL:
			return Vector3.UP
	var weight: float = UP_BLEND_REDUCED if _reduced_motion else UP_BLEND
	return Vector3.UP.lerp(_target.current_up, weight).normalized()


func _frame_state(delta: float) -> void:
	var goal_fov: float = FOV_SURFACE
	var goal_shoulder: float = 0.0
	_goal_dist = DIST_SURFACE
	match _target.move_state:
		BugController.MoveState.SILK_WALK:
			_goal_dist = DIST_SILK
			goal_fov = FOV_SILK
		BugController.MoveState.AIRBORNE:
			_goal_dist = DIST_AIRBORNE
			if _target.is_gliding():
				_goal_dist = DIST_GLIDE
				goal_fov = FOV_GLIDE
		BugController.MoveState.RAPPEL:
			_goal_dist = DIST_RAPPEL
		BugController.MoveState.SURVEY:
			_goal_dist = DIST_SURVEY
			goal_fov = FOV_SURVEY
			goal_shoulder = 1.5
	if _target.mounted:
		_goal_dist += 5.0
	fov = lerpf(fov, goal_fov, MathNoise.damp(3.5, delta))
	_shoulder = lerpf(_shoulder, goal_shoulder, MathNoise.damp(5.0, delta))
	_underside = lerpf(_underside, clampf(-_target.current_up.y, 0.0, 1.0), MathNoise.damp(4.0, delta))


func _apply_transform(delta: float) -> void:
	# Under an overhang the lens drops below the beetle, out of the roof.
	var pitch: float = lerpf(_pitch, -absf(_pitch) * 0.6 - 0.1, _underside)
	var tilt: Quaternion = MathNoise.arc(Vector3.UP, _view_up)
	var arm: Vector3 = tilt * Vector3(sin(_yaw) * cos(pitch), sin(pitch), cos(_yaw) * cos(pitch))
	var right: Vector3 = tilt * Vector3(cos(_yaw), 0.0, -sin(_yaw))
	var focus: Vector3 = _focus + right * _shoulder
	var allowed: float = _goal_dist
	_query.from = focus
	_query.to = focus + arm * (_goal_dist + COLLISION_PAD)
	if get_world_3d().direct_space_state.intersect_ray_into(_query, _hit):
		var hit_dist: float = focus.distance_to(_hit.position)
		allowed = maxf(hit_dist - COLLISION_PAD, minf(MIN_DIST, hit_dist * 0.8))
	# Pull in at once so the lens never sits inside a wall; ease back out.
	if allowed < _dist:
		_dist = lerpf(_dist, allowed, 1.0 if delta <= 0.0 else MathNoise.damp(22.0, delta))
	else:
		_dist = lerpf(_dist, allowed, MathNoise.damp(3.2, delta))
	var pos: Vector3 = focus + arm * minf(_dist, allowed + 0.6)
	var view: Basis = Basis.looking_at(focus - pos, _view_up)
	_trauma = maxf(_trauma - delta * 1.8, 0.0)
	if _trauma > 0.0 and not _reduced_motion:
		_shake_time += delta
		var power: float = _trauma * _trauma * 0.05
		view = view * Basis.from_euler(Vector3(sin(_shake_time * 61.0), sin(_shake_time * 53.0 + 1.3), sin(_shake_time * 47.0 + 2.1)) * power)
	global_transform = Transform3D(view, pos)

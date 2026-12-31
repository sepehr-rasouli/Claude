class_name Critter
extends Sketchable
## A field guide specimen. Each keeps to its home patch and moves in its own
## way. Shy ones leave when the beetle rushes at them.

signal sketched(entry_id: String)

const SHY_RADIUS: float = 15.0
const SHY_SPEED: float = 12.0
const FAR: float = 100.0
const SHY: Array[String] = ["butterfly", "dragonfly", "grasshopper", "moth", "woodlouse", "springtail", "masonbee", "lacewing", "earwig", "honeybee", "hawkmoth", "cranefly"]
const WALK_SPEED: Dictionary[String, float] = {"ant": 7.0, "ladybird": 3.2, "snail": 1.1, "woodlouse": 3.0, "stagbeetle": 2.6, "caterpillar": 1.4, "earwig": 5.0, "shieldbug": 2.2, "weevil": 2.4, "sexton": 3.4}

var entry_id: String = ""
var home: Vector3 = Vector3.ZERO

var _move: String = "still"
var _moods: Array = []
var _height_fn: Callable
var _player: BugController
var _known: bool = false
var _present: bool = true
var _shown: float = 1.0
var _time: float = 0.0
var _timer: float = 0.0
var _goal: Vector3 = Vector3.ZERO
var _from: Vector3 = Vector3.ZERO
var _hop: float = -1.0
var _curl: float = 0.0
var _resting: bool = false
var _speed: float = 0.0
var _heading: Vector3 = Vector3.FORWARD
var _wing_l: Node3D
var _wing_r: Node3D
var _legs: Array[Node3D] = []
var _bloom: Node3D
var _light: OmniLight3D
var _model: Node3D


func setup(entry: Dictionary, at: Vector3, height_fn: Callable, player: BugController) -> void:
	entry_id = entry["id"]
	name = entry_id.to_pascal_case()
	title = entry["name"]
	note = entry["note"]
	_move = entry["move"]
	_moods = entry["moods"]
	home = at
	position = at
	_goal = at
	_height_fn = height_fn
	_player = player
	hold_seconds = 1.6
	survey_radius = {"fly": 10.0, "still": 12.0, "skate": 13.0}.get(_move, 9.0)
	survey_radius = float(entry.get("reach", survey_radius))
	_time = MathNoise.hash01(int(at.x), int(at.z), 3) * 40.0
	_model = Node3D.new()
	_model.name = "Model"
	add_child(_model)
	CreatureMeshes.build(entry_id, _model)
	if entry_id in CreatureMeshes.SOLID_FINDS:
		CreatureMeshes.add_find_collider(entry_id, _model)
	_wing_l = _model.get_node_or_null(^"WingL") as Node3D
	_wing_r = _model.get_node_or_null(^"WingR") as Node3D
	_bloom = _model.get_node_or_null(^"Bloom") as Node3D
	for child: Node in _model.get_children():
		if str(child.name).begins_with("Leg"):
			_legs.append(child as Node3D)
	if entry_id == "firefly":
		_light = OmniLight3D.new()
		_light.light_color = Color("d8ff7a")
		_light.omni_range = 16.0
		_light.light_energy = 1.6
		_light.position.y = 1.5
		add_child(_light)
	if _move == "still":
		rotation.y = float(entry.get("yaw", MathNoise.hash01(int(at.x), int(at.z), 8) * TAU))


func is_discovered() -> bool:
	return _known


func restore(known: bool) -> void:
	_known = known


func is_sketchable() -> bool:
	return _present and _shown > 0.8 and _curl < 0.3


## Can it be found at this hour?
func is_present() -> bool:
	return _present


func complete_discovery() -> void:
	if _known:
		return
	_known = true
	sketched.emit(entry_id)


func on_mood(mood: int, instant: bool = false) -> void:
	_present = _moods.is_empty() or _moods.has(mood)
	if instant or not is_physics_processing():
		_shown = 1.0 if _present else 0.0
		_apply_presence()


## Far from the beetle a critter sleeps: no steps, no drawing, and changes of
## hour apply at once.
func set_awake(awake: bool) -> void:
	if is_physics_processing() == awake:
		return
	set_physics_process(awake)
	if not awake:
		_shown = 1.0 if _present else 0.0
		_apply_presence()


func _physics_process(delta: float) -> void:
	var goal_shown: float = 1.0 if _present else 0.0
	if _shown != goal_shown:
		_shown = move_toward(_shown, goal_shown, delta * 0.5)
		_apply_presence()
	if not visible or _player == null or _move == "still":
		return
	var gap: float = global_position.distance_to(_player.global_position)
	if gap > FAR:
		return
	_time += delta
	_timer -= delta
	var startled: bool = gap < SHY_RADIUS and entry_id in SHY and _player.velocity.length() > SHY_SPEED and not _player.quiet
	match _move:
		"walk":
			_tick_walk(delta, startled)
		"fly":
			_tick_fly(delta, startled)
		"hop":
			_tick_hop(delta, startled)
		"skate":
			_tick_skate(delta)
		"perch":
			_tick_perch()
	_pose(delta)


func _apply_presence() -> void:
	if _bloom != null:
		_bloom.scale = Vector3(lerpf(0.22, 1.0, _shown), 1.0, lerpf(0.22, 1.0, _shown))
		return
	visible = _shown > 0.01
	_model.scale = Vector3.ONE * maxf(_shown, 0.01)


func _tick_walk(delta: float, startled: bool) -> void:
	if entry_id == "woodlouse":
		_curl = move_toward(_curl, 1.0 if startled or (_curl > 0.0 and _timer > 0.0) else 0.0, delta * 4.0)
		if startled:
			_timer = 3.0
		if _curl > 0.05:
			_speed = 0.0
			return
	var flat: Vector3 = (_goal - position) * Vector3(1.0, 0.0, 1.0)
	if flat.length() < 0.6 or _timer < -14.0:
		if _timer > 0.0:
			_speed = 0.0
			return
		_timer = 1.5 + 2.0 * MathNoise.hash01(int(_time * 10.0), 1, 4)
		_goal = _spot_near_home(11.0)
		return
	_speed = WALK_SPEED.get(entry_id, 3.0)
	_step_ground(flat.normalized(), _speed, delta)


func _step_ground(dir: Vector3, speed: float, delta: float) -> void:
	_heading = _heading.slerp(dir, MathNoise.damp(3.0, delta)).normalized() if _heading.dot(dir) > -0.98 else dir
	position += _heading * speed * delta
	position.y = _height_fn.call(position.x, position.z)
	_face(ground_normal(_height_fn, position))


static func ground_normal(height_fn: Callable, at: Vector3) -> Vector3:
	var e: float = 1.6
	return Vector3(float(height_fn.call(at.x - e, at.z)) - float(height_fn.call(at.x + e, at.z)), 2.0 * e,
		float(height_fn.call(at.x, at.z - e)) - float(height_fn.call(at.x, at.z + e))).normalized()


func _face(up: Vector3) -> void:
	basis = Basis.looking_at(MathNoise.tangent(_heading, up, MathNoise.any_tangent(up)), up)


# Alternates between a wandering flight low over the grass and a rest.
func _tick_fly(delta: float, startled: bool) -> void:
	if _resting:
		_speed = 0.0
		if startled or _timer <= 0.0:
			_resting = false
			_timer = 7.0 + 4.0 * MathNoise.hash01(int(_time * 7.0), 2, 4)
			_goal = _spot_near_home(18.0)
			if startled:
				_goal = position + (position - _player.global_position) * Vector3(1.6, 0.0, 1.6)
		return
	var floor_here: float = _height_fn.call(position.x, position.z)
	var landing: bool = _timer <= 0.0
	var to_goal: Vector3 = (_goal - position) * Vector3(1.0, 0.0, 1.0)
	if to_goal.length() < 2.0 and not landing:
		_goal = _spot_near_home(18.0)
	var height: float = 0.0 if landing else 5.0 + 3.0 * sin(_time * 1.3)
	if entry_id == "firefly" and landing:
		height = 2.5
	_speed = 4.0 if landing else 11.0
	var sway: Vector3 = Vector3(sin(_time * 2.7), 0.0, cos(_time * 2.1)) * 0.5
	var dir: Vector3 = (to_goal.normalized() + sway).normalized()
	_heading = _heading.slerp(dir, MathNoise.damp(2.5, delta)).normalized() if _heading.dot(dir) > -0.98 else dir
	position += _heading * _speed * delta
	position.y = lerpf(position.y, floor_here + height, MathNoise.damp(1.6, delta))
	_face(Vector3.UP)
	if landing and position.y - floor_here < height + 0.35:
		_resting = true
		_timer = 9.0


func _tick_hop(delta: float, startled: bool) -> void:
	if _hop >= 0.0:
		_hop += delta / 0.7
		if _hop >= 1.0:
			_hop = -1.0
			position = _goal
			_timer = 5.0
			return
		position = _from.lerp(_goal, _hop) + Vector3.UP * sin(_hop * PI) * 11.0
		return
	if not startled and _timer > 0.0:
		return
	_from = position
	_goal = _spot_near_home(26.0)
	if startled:
		var away: Vector3 = ((position - _player.global_position) * Vector3(1.0, 0.0, 1.0)).normalized()
		_goal = position + away * 22.0
		if _goal.distance_to(home) > 45.0:
			_goal = _spot_near_home(10.0)
	_goal.y = _height_fn.call(_goal.x, _goal.z)
	_heading = MathNoise.tangent(_goal - _from, Vector3.UP, _heading)
	_face(Vector3.UP)
	_hop = 0.0
	if _player != null and global_position.distance_to(_player.global_position) < 45.0:
		ProceduralAudio.play_sfx("grass_flick", 1.3, -14.0)


# Glides across the water in short pushes.
func _tick_skate(delta: float) -> void:
	if _timer <= 0.0:
		_timer = 1.4
		var angle: float = MathNoise.hash01(int(_time * 9.0), 5, 4) * TAU
		_goal = home + Vector3(cos(angle), 0.0, sin(angle)) * 6.5
		_heading = MathNoise.tangent(_goal - position, Vector3.UP, _heading)
		_face(Vector3.UP)
	position = position.lerp(_goal, MathNoise.damp(2.2, delta))
	_speed = 1.5


# Clings to the tall blade nearest its home, found with one ray.
func _tick_perch() -> void:
	if _hop < 0.0:
		_hop = 0.0
		var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.new()
		query.collision_mask = GameConfig.LAYER_GRASS
		for i: int in 16:
			var out: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, TAU * float(i) / 16.0)
			query.from = home + Vector3.UP * 13.0 + out * 12.0
			query.to = home + Vector3.UP * 13.0
			var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
			if hit.is_empty():
				continue
			position = hit["position"]
			_heading = Vector3.UP
			_face(hit["normal"])
			return
	_model.rotation.y = sin(_time * 0.8) * 0.15


func _pose(delta: float) -> void:
	var gait: float = _time * _speed * 2.6
	for i: int in _legs.size():
		var swing: float = sin(gait + (PI if (i / 2 + i) % 2 == 0 else 0.0)) * 0.35 * minf(_speed, 1.0)
		_legs[i].rotation.y = float(_legs[i].get_meta(&"splay")) + swing
	if _wing_l != null:
		var flying: bool = _move == "fly" and not _resting
		var rate: float = 13.0 if entry_id in ["butterfly", "moth", "lacewing", "cranefly"] else 46.0
		var flap: float = sin(_time * rate) * 0.85 + 0.3 if flying else 0.25 + 0.5 * (0.5 + 0.5 * sin(_time * 1.2))
		_wing_r.rotation.z = flap
		_wing_l.rotation.z = -flap
	if _curl > 0.0:
		_model.scale = Vector3(1.0, 1.0 + 0.35 * _curl, 1.0 - 0.45 * _curl)
	if _light != null:
		_light.light_energy = lerpf(_light.light_energy, 2.2 if fposmod(_time, 2.4) < 1.0 else 0.25, MathNoise.damp(6.0, delta))


func _spot_near_home(reach: float) -> Vector3:
	var seed_val: int = int(_time * 60.0)
	var angle: float = MathNoise.hash01(seed_val, 7, 2) * TAU
	var r: float = reach * sqrt(MathNoise.hash01(seed_val, 9, 2))
	return home + Vector3(cos(angle), 0.0, sin(angle)) * r

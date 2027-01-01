class_name CricketMount
extends Node3D
## Pip, a field cricket. Comes when whistled for, carries the beetle fast over
## open ground and jumps high, but does not climb walls.

signal refused(why: String)
signal mounted_up
signal hopped_off

enum Mood { AWAY, COMING, WAITING, RIDDEN, LEAVING }

const COME_SECONDS: float = 1.5
const WAIT_SECONDS: float = 14.0
const REACH: float = 7.0
const HOPS: float = 3.0

var unlocked: bool = false
var mood: Mood = Mood.AWAY

var _player: BugController
var _height_fn: Callable
var _model: Node3D
var _legs: Array[Node3D] = []
var _from: Vector3 = Vector3.ZERO
var _to: Vector3 = Vector3.ZERO
var _t: float = 0.0
var _gait: float = 0.0


func setup(player: BugController, height_fn: Callable) -> void:
	_player = player
	_height_fn = height_fn
	_model = Node3D.new()
	add_child(_model)
	CreatureMeshes.build("cricket", _model)
	for child: Node in _model.get_children():
		if str(child.name).begins_with("Leg"):
			_legs.append(child as Node3D)
	visible = false
	_player.dismounted.connect(_on_dismounted)


## The ride button: whistle, climb on or hop off.
func press() -> void:
	if not unlocked:
		return
	if _player.mounted:
		_player.dismount()
		return
	var problem: String = get_problem()
	if not problem.is_empty():
		refused.emit(problem)
		return
	if mood == Mood.WAITING and position.distance_to(_player.global_position) < REACH:
		_mount()
		return
	if mood == Mood.AWAY or mood == Mood.LEAVING:
		var back: Vector3 = -_player.current_fwd * Vector3(1.0, 0.0, 1.0)
		position = _on_ground(_player.global_position + back.normalized().rotated(Vector3.UP, 0.7) * 46.0)
	_from = position
	_t = 0.0
	mood = Mood.COMING
	visible = true
	ProceduralAudio.play_sfx("chirp", 0.75, -4.0)


func get_problem() -> String:
	if _player.area_bounds.has_volume():
		return "Pip cannot get up here"
	if _player.move_state != BugController.MoveState.SURFACE or _player.current_up.y < 0.7:
		return "Pip needs open, level ground"
	if absf(_player.global_position.y - float(_height_fn.call(_player.global_position.x, _player.global_position.z))) > 4.0:
		return "Pip waits down on the lawn"
	return ""


func send_away() -> void:
	if _player.mounted:
		_player.dismount()
	mood = Mood.AWAY
	visible = false


func _on_ground(at: Vector3) -> Vector3:
	return Vector3(at.x, float(_height_fn.call(at.x, at.z)), at.z)


func _mount() -> void:
	mood = Mood.RIDDEN
	_player.mount()
	ProceduralAudio.play_sfx("jump", 0.8, -7.0)
	mounted_up.emit()


func _on_dismounted() -> void:
	mood = Mood.WAITING
	_t = 0.0
	hopped_off.emit()


func _physics_process(delta: float) -> void:
	if mood == Mood.AWAY:
		return
	_t += delta
	match mood:
		Mood.COMING:
			_hop_to(_player.global_position - Vector3.UP * GameConfig.GROUND_CLEARANCE, delta)
			if _t >= COME_SECONDS:
				if get_problem().is_empty():
					_mount()
				else:
					position = _on_ground(position)
					mood = Mood.WAITING
					_t = 0.0
		Mood.WAITING:
			position = position.lerp(_on_ground(position), MathNoise.damp(8.0, delta))
			_model.position.y = 0.12 * sin(_t * 3.0)
			_model.rotation.x = 0.0
			if _t > WAIT_SECONDS or position.distance_to(_player.global_position) > 90.0:
				mood = Mood.LEAVING
				_t = 0.0
				_from = position
				_to = _on_ground(position + (position - _player.global_position).normalized() * 50.0)
		Mood.LEAVING:
			_hop_to(_to, delta)
			if _t >= COME_SECONDS:
				mood = Mood.AWAY
				visible = false
		Mood.RIDDEN:
			_carry(delta)


func _hop_to(goal: Vector3, delta: float) -> void:
	var u: float = clampf(_t / COME_SECONDS, 0.0, 1.0)
	var next: Vector3 = _from.lerp(goal, u)
	var ahead: Vector3 = MathNoise.tangent(goal - _from, Vector3.UP, Vector3.FORWARD)
	next.y = maxf(next.y, float(_height_fn.call(next.x, next.z))) + absf(sin(u * PI * HOPS)) * 9.0
	position = next
	basis = Basis(basis.get_rotation_quaternion().slerp(Basis.looking_at(ahead, Vector3.UP).get_rotation_quaternion(), MathNoise.damp(12.0, delta)))
	_swing(1.0, delta)


# Gallops in low bounds under the rider.
func _carry(delta: float) -> void:
	global_transform = _player.get_saddle()
	var speed: float = clampf(_player.velocity.length() / _player.walk_speed(), 0.0, 1.0)
	var airborne: bool = _player.move_state == BugController.MoveState.AIRBORNE
	_gait += delta * 11.0 * speed
	var lift: float = absf(sin(_gait)) * 1.1 * speed if not airborne else 0.0
	_model.position.y = lift
	_model.rotation.x = 0.16 * cos(_gait * 2.0) * speed if not airborne else 0.2
	_player.saddle_lift = 3.1 + lift
	_swing(speed, delta)


func _swing(amount: float, _delta: float) -> void:
	for i: int in _legs.size():
		_legs[i].rotation.y = float(_legs[i].get_meta(&"splay")) + sin(_gait * 2.0 + float(i) * 2.1) * 0.4 * amount

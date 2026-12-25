class_name JumpingSpider
extends Sketchable
## Hunts a corner of the lawn on foot. It stalks, crouches as a warning, then
## pounces where the beetle was. A silk line strung low across its path holds
## it for a while, and a tucked beetle bores it.

signal sketched(entry_id: String)
signal snared
signal struck(from: Vector3)
signal fooled

enum Hunt { WANDER, STALK, CROUCH, POUNCE, RECOVER, SNARED }

const SIGHT: float = 34.0
const TERRITORY: float = 42.0
const STALK_SPEED: float = 16.0
const POUNCE_RANGE: float = 15.0
const CROUCH_SECONDS: float = 0.85
const POUNCE_SECONDS: float = 0.42
const SNARE_SECONDS: float = 14.0
const STRIKE_RADIUS: float = 3.4

var hunt: Hunt = Hunt.WANDER
var home: Vector3 = Vector3.ZERO
var peaceful: bool = false

var _known: bool = false
var _height_fn: Callable
var _player: BugController
var _silk: SilkManager
var _timer: float = 0.0
var _immune: float = 0.0
var _goal: Vector3 = Vector3.ZERO
var _from: Vector3 = Vector3.ZERO
var _heading: Vector3 = Vector3.FORWARD
var _speed: float = 0.0
var _gait: float = 0.0
var _legs: Array[Node3D] = []
var _model: Node3D
var _alert: Label3D


func setup(at: Vector3, height_fn: Callable, player: BugController, silk: SilkManager) -> void:
	var entry: Dictionary = GuideData.get_entry("spider")
	title = entry["name"]
	note = entry["note"]
	survey_radius = 13.0
	hold_seconds = 1.6
	home = at
	position = at
	_goal = at
	_height_fn = height_fn
	_player = player
	_silk = silk
	_model = Node3D.new()
	_model.name = "Model"
	add_child(_model)
	CreatureMeshes.build("spider", _model)
	for child: Node in _model.get_children():
		if str(child.name).begins_with("Leg"):
			_legs.append(child as Node3D)
	_alert = Label3D.new()
	_alert.text = "!"
	_alert.font_size = 200
	_alert.outline_size = 40
	_alert.pixel_size = 0.02
	_alert.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_alert.modulate = Color("ff6a4a")
	_alert.position.y = 7.5
	_alert.visible = false
	add_child(_alert)


func is_discovered() -> bool:
	return _known


func restore(known: bool) -> void:
	_known = known


func is_sketchable() -> bool:
	return hunt == Hunt.SNARED or hunt == Hunt.WANDER


func complete_discovery() -> void:
	if not _known:
		_known = true
		sketched.emit("spider")


## Sits down for a while: a puff in the face.
func stun() -> void:
	if hunt == Hunt.SNARED:
		return
	position.y = _height_fn.call(position.x, position.z)
	_set_hunt(Hunt.RECOVER, 6.0)


func is_hunting() -> bool:
	return hunt == Hunt.STALK or hunt == Hunt.CROUCH or hunt == Hunt.POUNCE


func _physics_process(delta: float) -> void:
	var gap: Vector3 = (_player.global_position - position) * Vector3(1.0, 0.0, 1.0)
	if gap.length() > 130.0:
		return
	_timer -= delta
	_immune = maxf(_immune - delta, 0.0)
	_speed = 0.0
	match hunt:
		Hunt.WANDER:
			_tick_wander(delta, gap)
		Hunt.STALK:
			_tick_stalk(delta, gap)
		Hunt.CROUCH:
			_turn(gap.normalized(), 9.0, delta)
			if not _can_hunt(gap):
				_give_up()
			elif _timer <= 0.0:
				_from = position
				_goal = position + gap.limit_length(POUNCE_RANGE + 5.0)
				_goal.y = _height_fn.call(_goal.x, _goal.z)
				_set_hunt(Hunt.POUNCE, POUNCE_SECONDS)
				ProceduralAudio.play_sfx("jump", 0.6, -4.0)
		Hunt.POUNCE:
			_tick_pounce()
		Hunt.RECOVER:
			if _timer <= 0.0:
				_set_hunt(Hunt.WANDER, 1.5)
		Hunt.SNARED:
			if _timer <= 0.0:
				_immune = 10.0
				_goal = home
				_set_hunt(Hunt.WANDER, 4.0)
	_pose(delta)


func _tick_wander(delta: float, gap: Vector3) -> void:
	if _timer <= 0.0 and _can_hunt(gap):
		_set_hunt(Hunt.STALK, 12.0)
		ProceduralAudio.play_sfx("hiss", 1.0, -6.0)
		return
	var flat: Vector3 = (_goal - position) * Vector3(1.0, 0.0, 1.0)
	if flat.length() < 1.0:
		if fposmod(_timer, 3.0) < delta:
			var seed_val: int = Time.get_ticks_msec()
			_goal = home + Vector3.FORWARD.rotated(Vector3.UP, MathNoise.hash01(seed_val, 1) * TAU) * 24.0 * MathNoise.hash01(seed_val, 2)
		return
	_advance(flat.normalized(), 5.0, delta)


func _tick_stalk(delta: float, gap: Vector3) -> void:
	if not _can_hunt(gap) or _timer <= 0.0:
		_give_up()
		return
	if gap.length() < POUNCE_RANGE:
		_set_hunt(Hunt.CROUCH, CROUCH_SECONDS)
		ProceduralAudio.play_sfx("hiss", 1.35, -3.0)
		return
	_advance(gap.normalized(), STALK_SPEED, delta)


func _tick_pounce() -> void:
	var u: float = clampf(1.0 - _timer / POUNCE_SECONDS, 0.0, 1.0)
	position = _from.lerp(_goal, u) + Vector3.UP * sin(u * PI) * 4.5
	if _check_snare():
		return
	if u > 0.4 and position.distance_to(_player.global_position) < STRIKE_RADIUS + 1.0 and not _player.is_hidden():
		struck.emit(position)
		position = _goal
		_set_hunt(Hunt.RECOVER, 3.2)
	elif u >= 1.0:
		_set_hunt(Hunt.RECOVER, 1.8)


## Only things on the ground interest it, inside its own patch.
func _can_hunt(gap: Vector3) -> bool:
	if peaceful or _player.is_hidden() or gap.length() > SIGHT or not _player.is_inside_tree():
		return false
	var at: Vector3 = _player.global_position
	if _player.area_bounds.has_volume() or at.y - float(_height_fn.call(at.x, at.z)) > 6.0:
		return false
	return Vector2(at.x - home.x, at.z - home.z).length() < TERRITORY


func _give_up() -> void:
	if _player.is_hidden():
		fooled.emit()
	_goal = home
	_set_hunt(Hunt.WANDER, 5.0)


func _advance(dir: Vector3, speed: float, delta: float) -> void:
	_turn(dir, 5.0, delta)
	_speed = speed
	position += _heading * speed * delta
	position.y = _height_fn.call(position.x, position.z)
	_check_snare()


func _turn(dir: Vector3, rate: float, delta: float) -> void:
	if dir.length_squared() < 0.5:
		return
	_heading = _heading.slerp(dir, MathNoise.damp(rate, delta)).normalized() if _heading.dot(dir) > -0.98 else dir
	var up: Vector3 = Critter.ground_normal(_height_fn, position)
	basis = Basis.looking_at(MathNoise.tangent(_heading, up, _heading), up)


# Caught when a player line passes low through the body.
func _check_snare() -> bool:
	if _immune > 0.0 or _silk == null:
		return false
	var found: Dictionary = _silk.find_walkable_line(position + Vector3.UP * 2.0, 3.4)
	if found.is_empty() or (found["line"] as SilkLine).is_starter:
		return false
	_silk.pluck_line(found["line"], 1.4)
	position.y = _height_fn.call(position.x, position.z)
	_set_hunt(Hunt.SNARED, SNARE_SECONDS)
	snared.emit()
	return true


func _set_hunt(next: Hunt, seconds: float) -> void:
	hunt = next
	_timer = seconds
	_alert.visible = next == Hunt.CROUCH


func _pose(delta: float) -> void:
	_gait += _speed * delta * 1.1
	var struggle: float = sin(_timer * 21.0) * 0.4 if hunt == Hunt.SNARED else 0.0
	for i: int in _legs.size():
		var phase: float = PI if (i / 2 + i) % 2 == 0 else 0.0
		_legs[i].rotation.y = float(_legs[i].get_meta(&"splay")) + sin(_gait + phase) * 0.4 * minf(_speed, 1.0) + struggle * (1.0 if i % 2 == 0 else -1.0)
	var squat: float = 0.55 if hunt == Hunt.CROUCH else (0.3 if hunt == Hunt.SNARED else 0.0)
	_model.position.y = lerpf(_model.position.y, -squat, MathNoise.damp(12.0, delta))
	_model.rotation.z = struggle * 0.35

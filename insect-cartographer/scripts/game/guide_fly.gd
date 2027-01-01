class_name GuideFly
extends Node3D
## A small light that flies ahead for a few seconds to show the way.

const SECONDS: float = 7.0
const AHEAD: float = 17.0

var _player: BugController
var _goal: Callable
var _left: float = 0.0
var _time: float = 0.0


func setup(player: BugController) -> void:
	_player = player
	var soup: MeshUtils.Soup = MeshUtils.Soup.new()
	CreatureMeshes.ball(soup, Vector3.ZERO, Vector3.ONE * 0.55, Color("fff6c8"), 8, 6, Color("ffd257"))
	for side: float in [-1.0, 1.0]:
		MeshUtils.add_leaf(soup, Vector3.ZERO, Vector3(1.3 * side, 0.9, 0.5), Vector3.UP, 0.45, 0.1, Color("ffe9a8"), Color("ffffff"), 4)
	MeshUtils.add_mesh_instance(self, soup.to_mesh(), CreatureMeshes.glow_material(), "Light").cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible = false
	set_process(false)


## `goal` is asked each frame, because some goals walk.
func lead(goal: Callable) -> void:
	_goal = goal
	_left = SECONDS
	visible = true
	set_process(true)
	global_position = _player.global_position + Vector3.UP * 3.0


func is_leading() -> bool:
	return _left > 0.0


func _process(delta: float) -> void:
	_left -= delta
	_time += delta
	var goal: Vector3 = _goal.call()
	if _left <= 0.0 or not goal.is_finite():
		visible = false
		_left = 0.0
		set_process(false)
		return
	var way: Vector3 = goal - _player.global_position
	var spot: Vector3 = _player.global_position + way.limit_length(AHEAD) + Vector3.UP * (4.0 + 1.2 * sin(_time * 4.0)) + Vector3(cos(_time * 5.0), 0.0, sin(_time * 5.0)) * 1.3
	global_position = global_position.lerp(spot, MathNoise.damp(3.0, delta))
	scale = Vector3.ONE * clampf(_left * 2.0, 0.01, 1.0)

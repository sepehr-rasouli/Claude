class_name LawnNpc
extends Node3D
## A character to talk to. Looks at the player when they come near and wears a
## floating mark: "!" for a new favour, "?" to hand one in.

const TALK_RADIUS: float = 9.0
const SIZE: float = 1.25

var npc_id: String = ""
var display_name: String = ""
var accent: Color = Color.WHITE

var _mark: Label3D
var _model: Node3D
var _player: BugController
var _time: float = 0.0
var _up: Vector3 = Vector3.UP
var _talking: float = 0.0


func setup(data: Dictionary, at: Vector3, up: Vector3, player: BugController) -> void:
	npc_id = data["id"]
	name = npc_id.to_pascal_case()
	display_name = data["name"]
	accent = data["accent"]
	position = at
	_up = up
	_player = player
	_model = Node3D.new()
	_model.name = "Model"
	_model.scale = Vector3.ONE * SIZE
	add_child(_model)
	CreatureMeshes.build(data["kind"], _model)
	CreatureMeshes.add_accessory(npc_id, _model, accent)
	_mark = Label3D.new()
	_mark.font = UiKit.serif()
	_mark.font_size = 160
	_mark.outline_size = 36
	_mark.pixel_size = 0.02
	_mark.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_mark.modulate = Color("ffd766")
	_mark.outline_modulate = UiKit.INK
	_mark.position.y = 7.4
	_mark.visible = false
	add_child(_mark)
	basis = Basis.looking_at(MathNoise.tangent(Vector3(-at.x, 0.0, -at.z) + Vector3(0.0, 0.0, 0.1), up, MathNoise.any_tangent(up)), up)


func set_mark(text: String) -> void:
	_mark.text = text
	_mark.visible = not text.is_empty()


## A little hop while speaking.
func speak() -> void:
	_talking = 1.0


func _process(delta: float) -> void:
	_time += delta
	var gap: Vector3 = _player.global_position - global_position
	if gap.length() > 90.0:
		return
	if gap.length() < 22.0:
		var goal: Basis = Basis.looking_at(MathNoise.tangent(gap, _up, -basis.z), _up)
		basis = Basis(basis.get_rotation_quaternion().slerp(goal.get_rotation_quaternion(), MathNoise.damp(3.0, delta)))
	_talking = maxf(_talking - delta * 1.6, 0.0)
	_model.position.y = 0.12 * sin(_time * 2.2) * 0.5 + absf(sin(_talking * PI * 2.0)) * 0.9
	_model.scale.y = SIZE * (1.0 + 0.02 * sin(_time * 2.2))
	_mark.position.y = 7.4 + 0.35 * sin(_time * 2.6)

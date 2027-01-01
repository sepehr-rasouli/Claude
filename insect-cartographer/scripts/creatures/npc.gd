class_name LawnNpc
extends Node3D
## A character to talk to. Looks at the player when they come near and wears a
## floating mark: "!" for a new favour, "?" to hand one in.

## The beetle has just come close.
signal greeted(id: String)

const TALK_RADIUS: float = 9.0
const SIZE: float = 1.25
const GREET_RADIUS: float = 15.0

var npc_id: String = ""
var display_name: String = ""
var accent: Color = Color.WHITE

var _mark: Label3D
var _model: Node3D
var _player: BugController
var _time: float = 0.0
var _up: Vector3 = Vector3.UP
var _talking: float = 0.0
var _pulse: float = 0.0
var _bubble: Label3D
var _bubble_left: float = 0.0
var _near: bool = false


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
	_bubble = _mark.duplicate() as Label3D
	_bubble.font = UiKit.serif()
	_bubble.visible = false
	add_child(_bubble)
	basis = Basis.looking_at(MathNoise.tangent(Vector3(-at.x, 0.0, -at.z) + Vector3(0.0, 0.0, 0.1), up, MathNoise.any_tangent(up)), up)


## Moves the character, turned toward `facing`.
func place(at: Vector3, facing: Vector3) -> void:
	position = at
	basis = Basis.looking_at(MathNoise.tangent(facing - at + Vector3(0.0, 0.0, 0.1), Vector3.UP, Vector3.FORWARD), Vector3.UP)


func set_mark(text: String) -> void:
	_mark.text = text
	_mark.visible = not text.is_empty()


## A little hop to begin with. Speaking goes on while the game waits.
func speak() -> void:
	_talking = 1.0
	process_mode = Node.PROCESS_MODE_ALWAYS


## Hops on the spot, for joy.
func cheer() -> void:
	_talking = 1.0


## One syllable: a nod and a stretch.
func pulse(strength: float) -> void:
	_pulse = clampf(strength, 0.4, 1.4)


func fall_silent() -> void:
	process_mode = Node.PROCESS_MODE_INHERIT


## Shows a sign over the head for a moment, such as a heart.
func emote(sign: String, color: Color, seconds: float = 2.0) -> void:
	_bubble.text = sign
	_bubble.modulate = color
	_bubble_left = seconds
	_bubble.visible = true
	_talking = 1.0


func _process(delta: float) -> void:
	_time += delta
	var gap: Vector3 = _player.global_position - global_position
	if gap.length() > 80.0:
		return
	if gap.length() < 22.0:
		var goal: Basis = Basis.looking_at(MathNoise.tangent(gap, _up, -basis.z), _up)
		basis = Basis(basis.get_rotation_quaternion().slerp(goal.get_rotation_quaternion(), MathNoise.damp(3.0, delta)))
	# Say hello once when the beetle comes close, and again after a while away.
	if not _near and gap.length() < GREET_RADIUS:
		_near = true
		greeted.emit(npc_id)
	elif _near and gap.length() > GREET_RADIUS * 2.2:
		_near = false
	_pulse = maxf(_pulse - delta * 7.0, 0.0)
	_bubble_left -= delta
	if _bubble.visible:
		_bubble.visible = _bubble_left > 0.0
		_bubble.position.y = 7.6 + 1.6 * (1.0 - exp(-2.0 * maxf(2.0 - _bubble_left, 0.0)))
	_talking = maxf(_talking - delta * 1.6, 0.0)
	_model.position.y = 0.12 * sin(_time * 2.2) * 0.5 + absf(sin(_talking * PI * 2.0)) * 0.9 + 0.22 * _pulse
	_model.scale.y = SIZE * (1.0 + 0.02 * sin(_time * 2.2) + 0.075 * _pulse)
	_model.rotation.x = -0.05 * _pulse
	_mark.position.y = 7.4 + 0.35 * sin(_time * 2.6)

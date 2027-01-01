class_name Portrait
extends SubViewportContainer
## A small window with the speaker in it, bobbing along to every syllable. It
## has a world of its own, so walls in the garden never hide a face.

var _view: SubViewport
var _stand: Node3D
var _lens: Camera3D
var _frame: Panel
var _pulse: float = 0.0
var _time: float = 0.0
var _legs: Array[Node3D] = []


func _ready() -> void:
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_view = SubViewport.new()
	_view.own_world_3d = true
	_view.msaa_3d = Viewport.MSAA_2X
	_view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	add_child(_view)
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("cfe0b4")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("fff3dc")
	env.ambient_light_energy = 0.55
	var holder: WorldEnvironment = WorldEnvironment.new()
	holder.environment = env
	_view.add_child(holder)
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.rotation = Vector3(-0.75, 3.7, 0.0)
	sun.light_energy = 1.1
	_view.add_child(sun)
	_lens = Camera3D.new()
	_lens.fov = 30.0
	_view.add_child(_lens)
	_stand = Node3D.new()
	_view.add_child(_stand)
	_frame = Panel.new()
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	var edge: StyleBoxFlat = StyleBoxFlat.new()
	edge.draw_center = false
	edge.set_border_width_all(5)
	edge.set_corner_radius_all(10)
	edge.border_color = UiKit.PAPER
	_frame.add_theme_stylebox_override(&"panel", edge)
	add_child(_frame)


## Puts a character in the window, or empties it.
func show_speaker(id: String, accent: Color) -> void:
	for child: Node in _stand.get_children():
		_stand.remove_child(child)
		child.queue_free()
	_legs.clear()
	var data: Dictionary = QuestData.get_npc(id)
	visible = not data.is_empty()
	if not visible:
		return
	(_view.get_child(0) as WorldEnvironment).environment.background_color = accent.lerp(Color("f3ead0"), 0.62)
	var model: Node3D = Node3D.new()
	_stand.add_child(model)
	CreatureMeshes.build(data["kind"], model)
	CreatureMeshes.add_accessory(id, model, data["accent"])
	for child: Node in model.get_children():
		if str(child.name).begins_with("Leg"):
			_legs.append(child as Node3D)
	var body: AABB = _bounds(model)
	# Aim at the front of the body, where the face is. Everyone faces -Z.
	var face: Vector3 = Vector3(0.0, lerpf(body.position.y, body.end.y, 0.55), lerpf(body.position.z, 0.0, 0.62))
	var reach: float = maxf(body.size.y * 0.62, 2.0) / tan(deg_to_rad(_lens.fov * 0.5))
	_lens.position = face + Vector3(0.50, 0.24, -0.84).normalized() * (reach + 1.2)
	_lens.look_at(face, Vector3.UP)
	_time = 0.0


func pulse(strength: float) -> void:
	_pulse = clampf(strength, 0.4, 1.4)


# Only the body counts. Wings and legs would push the face out of the middle.
static func _bounds(model: Node3D) -> AABB:
	var out: AABB = AABB()
	var first: bool = true
	for node: Node in model.find_children("*", "MeshInstance3D", true, false):
		if str(node.name).begins_with("Leg") or str(node.name).begins_with("Wing"):
			continue
		var part: MeshInstance3D = node as MeshInstance3D
		var box: AABB = part.transform * part.get_aabb()
		out = box if first else out.merge(box)
		first = false
	return out


func _process(delta: float) -> void:
	if not visible:
		return
	_time += delta
	_pulse = maxf(_pulse - delta * 7.0, 0.0)
	_stand.scale = Vector3(1.0 - 0.03 * _pulse, 1.0 + 0.07 * _pulse, 1.0 - 0.03 * _pulse)
	_stand.position.y = 0.10 * _pulse + 0.03 * sin(_time * 2.2)
	_stand.rotation = Vector3(-0.05 * _pulse, 0.10 * sin(_time * 0.9), 0.035 * sin(_time * 1.7))

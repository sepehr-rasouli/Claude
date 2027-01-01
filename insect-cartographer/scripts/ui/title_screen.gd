class_name TitleScreen
extends CanvasLayer
## The cover page, shown over the living lawn.

signal continue_requested
signal new_game_requested
signal settings_requested
signal quit_requested

var _root: Control
var _column: VBoxContainer
var _continue: Button
var _fresh: Button
var _status: Label
var _has_save: bool = false
var _armed: bool = false


func _ready() -> void:
	layer = 28
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	visible = false


func is_open() -> bool:
	return visible


func open(has_save: bool, status: String) -> void:
	_has_save = has_save
	_armed = false
	_continue.visible = has_save
	_fresh.text = "New game" if has_save else "Begin"
	_status.text = status
	visible = true
	_layout()
	(_continue if has_save else _fresh).grab_focus()


func close() -> void:
	visible = false


func _on_new() -> void:
	if _has_save and not _armed:
		_armed = true
		_fresh.text = "Tap again to erase the old map"
		return
	ProceduralAudio.play_sfx("quest", 1.0, -6.0)
	new_game_requested.emit()


func _build_ui() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = UiKit.theme()
	add_child(_root)
	var shade: TextureRect = TextureRect.new()
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	var gradient: Gradient = Gradient.new()
	gradient.set_color(0, Color(0.94, 0.89, 0.77, 0.94))
	gradient.set_color(1, Color(0.94, 0.89, 0.77, 0.0))
	gradient.set_offset(0, 0.18)
	gradient.set_offset(1, 0.72)
	var texture: GradientTexture2D = GradientTexture2D.new()
	texture.gradient = gradient
	shade.texture = texture
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_root.add_child(shade)
	_column = VBoxContainer.new()
	_column.alignment = BoxContainer.ALIGNMENT_CENTER
	_column.add_theme_constant_override(&"separation", 12)
	_root.add_child(_column)
	var title: Label = UiKit.heading("Insect\nCartographer", 66)
	title.add_theme_constant_override(&"line_spacing", -14)
	_column.add_child(title)
	var line: Label = Label.new()
	line.text = "A very small person maps a very large lawn"
	line.add_theme_color_override(&"font_color", UiKit.INK_SOFT)
	_column.add_child(line)
	var gap: Control = Control.new()
	gap.custom_minimum_size.y = 14.0
	_column.add_child(gap)
	_continue = _button("Continue", func() -> void:
		ProceduralAudio.play_sfx("quest", 1.0, -6.0)
		continue_requested.emit())
	_fresh = _button("Begin", _on_new)
	_button("Settings", func() -> void: settings_requested.emit())
	_button("Quit", func() -> void: quit_requested.emit())
	_status = Label.new()
	_status.add_theme_font_size_override(&"font_size", 17)
	_status.add_theme_color_override(&"font_color", UiKit.INK_SOFT)
	_column.add_child(_status)
	_root.resized.connect(_layout)


func _button(text: String, action: Callable) -> Button:
	var button: Button = Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(330.0, 56.0)
	button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	button.pressed.connect(action)
	_column.add_child(button)
	return button


func _layout() -> void:
	var margins: Vector4 = UiKit.safe_margins(get_viewport())
	_column.position = Vector2(margins.x + 70.0, 0.0)
	_column.size = Vector2(520.0, _root.size.y)

class_name DialogueBox
extends CanvasLayer
## Conversations at the bottom of the screen, and full-page cards for story
## moments. Tap, Space or E moves on; the last line may offer choices.

signal closed
## The speaker said one more syllable.
signal spoke(strength: float)

const LETTERS_PER_SECOND: float = 55.0
# Breath taken at punctuation, in seconds.
const PAUSES: Dictionary[String, float] = {",": 0.10, ";": 0.12, ":": 0.12, ".": 0.20, "!": 0.18, "?": 0.22}
const PORTRAIT: float = 190.0
const TALL: float = 190.0

var _root: Control
var _shade: ColorRect
var _panel: PanelContainer
var _name: Label
var _text: Label
var _hint: Label
var _choice_box: HFlowContainer
var _card: PanelContainer
var _card_title: Label
var _card_body: Label
var _card_button: Button
var _lines: Array[String] = []
var _choices: Array[String] = []
var _picked: Callable
var _index: int = 0
var _shown: float = 0.0
var _opened_ms: int = 0
var _portrait: Portrait
var _voice: String = ""
var _pace: float = LETTERS_PER_SECOND
var _lilt: float = 2.0
var _syllables: Array[Dictionary] = []
var _said: int = 0
var _hold: float = 0.0


func _ready() -> void:
	layer = 24
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	visible = false


func is_open() -> bool:
	return visible


func say(speaker: String, accent: Color, lines: Array[String], choices: Array[String], picked: Callable) -> void:
	_lines = lines
	_choices = choices
	_picked = picked
	_index = 0
	_name.text = speaker
	_voice = VoiceData.id_for(speaker)
	_pace = LETTERS_PER_SECOND
	if not _voice.is_empty():
		var voice: Dictionary = VoiceData.get_voice(_voice)
		_pace = voice["pace"]
		_lilt = voice["lilt"]
		ProceduralAudio.voices.begin(_voice, false)
	_portrait.show_speaker(_voice, accent)
	_name.add_theme_color_override(&"font_color", accent.darkened(0.45))
	_card.visible = false
	_panel.visible = true
	_shade.color.a = 0.12
	_open()
	_show_line()


func show_card(title: String, body: String, button: String, done: Callable) -> void:
	_picked = func(_i: int) -> void: done.call()
	_portrait.show_speaker("", Color.WHITE)
	_voice = ""
	_card_title.text = title
	_card_body.text = body
	_card_button.text = button
	_card.visible = true
	_panel.visible = false
	_shade.color.a = 0.45
	_open()
	_card_button.grab_focus()


func _open() -> void:
	visible = true
	_opened_ms = Time.get_ticks_msec()
	_layout()


## Skips typing, then moves to the next line. Ends the talk after the last.
func advance() -> void:
	if not visible or _card.visible:
		return
	if _text.visible_ratio < 1.0:
		_shown = 10000.0
		_text.visible_ratio = 1.0
		_said = _syllables.size()
		return
	if _index < _lines.size() - 1:
		_index += 1
		_show_line()
	elif _choices.is_empty():
		_finish(-1)


func _finish(index: int) -> void:
	visible = false
	_portrait.show_speaker("", Color.WHITE)
	if index >= 0 and index < _choices.size() and not _voice.is_empty():
		# The beetle answers, in its own small way.
		ProceduralAudio.voices.babble("beetle", 2 + _choices[index].length() / 14, 3.0, -4.0)
	var call: Callable = _picked
	_picked = Callable()
	closed.emit()
	if call.is_valid():
		call.call(index)


func _show_line() -> void:
	_text.text = _lines[_index]
	_text.visible_ratio = 0.0
	_shown = 0.0
	_hold = 0.0
	_said = 0
	_syllables.clear()
	if _voice.is_empty():
		ProceduralAudio.play_sfx("ui_tick", 0.8, -14.0)
	else:
		_syllables = VoiceData.read(_lines[_index], _lilt)
	for child: Node in _choice_box.get_children():
		_choice_box.remove_child(child)
		child.queue_free()
	var last: bool = _index == _lines.size() - 1 and not _choices.is_empty()
	_hint.visible = not last
	_choice_box.visible = last
	if not last:
		return
	for i: int in _choices.size():
		var button: Button = Button.new()
		button.text = _choices[i]
		button.custom_minimum_size.y = 54.0
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(_finish.bind(i))
		_choice_box.add_child(button)
	(_choice_box.get_child(0) as Button).grab_focus()


func _process(delta: float) -> void:
	if not visible or not _panel.visible:
		return
	if _text.visible_ratio >= 1.0:
		return
	_hold -= delta
	if _hold > 0.0:
		return
	var before: int = int(_shown)
	_shown += delta * _pace
	# Stop at the first full stop or comma on the way, never past it.
	if not _voice.is_empty():
		for i: int in range(before, mini(int(_shown), _text.text.length() - 1)):
			var pause: float = PAUSES.get(_text.text[i], 0.0)
			if pause > 0.0 and _text.text[i + 1] == " ":
				_shown = float(i + 1)
				_hold = pause
				break
	_text.visible_ratio = clampf(_shown / maxf(float(_text.text.length()), 1.0), 0.0, 1.0)
	while _said < _syllables.size() and float(_syllables[_said]["at"]) <= _shown:
		# A slow frame can cover two syllables. Only the last is heard.
		if _said + 1 == _syllables.size() or float(_syllables[_said + 1]["at"]) > _shown:
			ProceduralAudio.voices.say(_voice, _syllables[_said])
			_portrait.pulse(float(_syllables[_said]["gain"]))
			spoke.emit(float(_syllables[_said]["gain"]))
		_said += 1


func _input(event: InputEvent) -> void:
	if not visible or _card.visible or Time.get_ticks_msec() - _opened_ms < 200:
		return
	var tapped: bool = event is InputEventScreenTouch and event.is_pressed()
	tapped = tapped or (event is InputEventMouseButton and event.is_pressed() and event.device != InputEvent.DEVICE_ID_EMULATION and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT)
	var keyed: bool = event.is_action_pressed(&"ic_survey") or event.is_action_pressed(&"ic_jump")
	if not tapped and not keyed:
		return
	if _choice_box.visible and _text.visible_ratio >= 1.0:
		if keyed and event.is_action_pressed(&"ic_survey"):
			var focused: Control = get_viewport().gui_get_focus_owner()
			if focused is Button:
				get_viewport().set_input_as_handled()
				(focused as Button).pressed.emit()
		return
	get_viewport().set_input_as_handled()
	advance()


func _build_ui() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = UiKit.theme()
	add_child(_root)
	_shade = ColorRect.new()
	_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_shade.color = Color(0.13, 0.10, 0.06, 0.12)
	_root.add_child(_shade)
	_panel = PanelContainer.new()
	_root.add_child(_panel)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 6)
	_panel.add_child(column)
	_name = UiKit.heading("", 25)
	column.add_child(_name)
	_text = Label.new()
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.add_theme_font_size_override(&"font_size", 23)
	_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(_text)
	_hint = Label.new()
	_hint.text = "tap to go on"
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hint.add_theme_font_size_override(&"font_size", 16)
	_hint.add_theme_color_override(&"font_color", UiKit.INK_SOFT)
	column.add_child(_hint)
	_choice_box = HFlowContainer.new()
	_choice_box.add_theme_constant_override(&"h_separation", 10)
	_choice_box.add_theme_constant_override(&"v_separation", 8)
	column.add_child(_choice_box)

	_portrait = Portrait.new()
	_root.add_child(_portrait)

	_card = PanelContainer.new()
	_root.add_child(_card)
	var page: VBoxContainer = VBoxContainer.new()
	page.add_theme_constant_override(&"separation", 16)
	_card.add_child(page)
	_card_title = UiKit.heading("", 42)
	_card_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	page.add_child(_card_title)
	_card_body = Label.new()
	_card_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_card_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_card_body.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_card_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_card_body.add_theme_font_size_override(&"font_size", 22)
	page.add_child(_card_body)
	_card_button = Button.new()
	_card_button.custom_minimum_size = Vector2(260.0, 58.0)
	_card_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_card_button.pressed.connect(func() -> void: _finish(0))
	page.add_child(_card_button)
	_root.resized.connect(_layout)
	# Two rows of choices make the panel taller, and it has to grow upwards.
	_panel.resized.connect(_settle)
	_panel.minimum_size_changed.connect(_settle)


func _layout() -> void:
	var margins: Vector4 = UiKit.safe_margins(get_viewport())
	var width: float = minf(_root.size.x - margins.x - margins.z - 60.0, 920.0)
	var left: float = (_root.size.x - width) * 0.5
	var top: float = _root.size.y - margins.w - TALL - 22.0
	var inset: float = PORTRAIT + 14.0 if _portrait.visible else 0.0
	_portrait.position = Vector2(left, top)
	_portrait.size = Vector2.ONE * PORTRAIT
	_panel.size = Vector2(width - inset, TALL)
	_panel.position = Vector2(left + inset, top)
	var card: Vector2 = Vector2(minf(width, 860.0), minf(_root.size.y - 80.0, 520.0))
	_card.size = card
	_card.position = (_root.size - card) * 0.5


func _settle() -> void:
	var margins: Vector4 = UiKit.safe_margins(get_viewport())
	var tall: float = maxf(TALL, _panel.get_combined_minimum_size().y)
	if not is_equal_approx(_panel.size.y, tall):
		_panel.size.y = tall
	_panel.position.y = _root.size.y - margins.w - 22.0 - tall

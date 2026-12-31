class_name SettingsDrawer
extends CanvasLayer
## Pause drawer: resume, map, rescue, and every saved setting.

signal closed
signal open_map_requested
signal rescue_requested
signal quit_requested
signal settings_changed(settings: Dictionary)

var _router: InputRouter
var _hud: HudOverlay
var _root: Control
var _panel: PanelContainer
var _first_button: Button
var _sliders: Dictionary[String, HSlider] = {}
var _toggles: Dictionary[String, CheckButton] = {}
var _quality: OptionButton
var _fps: OptionButton
var _syncing: bool = false


func _ready() -> void:
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	visible = false


func attach_dependencies(router: InputRouter, hud: HudOverlay) -> void:
	_router = router
	_hud = hud


func open_drawer() -> void:
	if visible:
		return
	_sync_from_save()
	visible = true
	_layout()
	_first_button.grab_focus()
	ProceduralAudio.play_sfx("ui_tick", 1.0, -8.0)


func close_drawer() -> void:
	if not visible:
		return
	visible = false
	ProceduralAudio.play_sfx("ui_tick", 0.85, -8.0)
	closed.emit()


func is_drawer_open() -> bool:
	return visible


func reset_defaults() -> void:
	for key: String in SaveManager.DEFAULT_SETTINGS:
		SaveManager.set_setting(key, SaveManager.DEFAULT_SETTINGS[key])
	_sync_from_save()
	settings_changed.emit(SaveManager.get_settings())
	if _hud != null:
		_hud.show_toast("Settings reset", "Everything is back to how it shipped", 2.0)


func _change(key: String, value: Variant) -> void:
	if _syncing:
		return
	SaveManager.set_setting(key, value)
	settings_changed.emit(SaveManager.get_settings())


func _sync_from_save() -> void:
	_syncing = true
	for key: String in _sliders:
		_sliders[key].value = float(SaveManager.get_setting(key, 1.0))
	for key: String in _toggles:
		_toggles[key].button_pressed = bool(SaveManager.get_setting(key, false))
	_quality.select(clampi(int(SaveManager.get_setting("graphics_quality", 1)), 0, 2))
	_fps.select(1 if int(SaveManager.get_setting("fps_cap", 60)) == 30 else 0)
	_syncing = false


func _build_ui() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = UiKit.theme()
	add_child(_root)
	var shade: ColorRect = ColorRect.new()
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.13, 0.10, 0.06, 0.5)
	_root.add_child(shade)
	_panel = PanelContainer.new()
	_root.add_child(_panel)
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	_panel.add_child(scroll)
	var column: VBoxContainer = VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override(&"separation", 10)
	scroll.add_child(column)
	column.add_child(UiKit.heading("Field notes", 30))
	_first_button = _add_button(column, "Back to the lawn", close_drawer)
	_add_button(column, "Open the map", func() -> void: open_map_requested.emit())
	_add_button(column, "Return to safe ground", func() -> void: rescue_requested.emit())
	_add_slider(column, "Look speed", "camera_sensitivity", InputRouter.MIN_SENSITIVITY, InputRouter.MAX_SENSITIVITY)
	_add_slider(column, "Walking speed", "walk_speed", 0.6, 1.5)
	_add_toggle(column, "Peaceful lawn (no hunters)", "peaceful")
	_add_toggle(column, "Invert vertical look", "invert_y")
	_add_toggle(column, "Reduced motion", "reduced_motion")
	var quality_row: HBoxContainer = _add_row(column, "Graphics")
	_quality = OptionButton.new()
	_quality.custom_minimum_size = Vector2(190.0, 48.0)
	for tier: int in 3:
		_quality.add_item(str(GameConfig.get_quality_params(tier)["name"]), tier)
	_quality.item_selected.connect(func(index: int) -> void: _change("graphics_quality", index))
	quality_row.add_child(_quality)
	var fps_row: HBoxContainer = _add_row(column, "Frame rate")
	_fps = OptionButton.new()
	_fps.custom_minimum_size = Vector2(190.0, 48.0)
	_fps.add_item("60, smoother", 60)
	_fps.add_item("30, cooler", 30)
	_fps.item_selected.connect(func(index: int) -> void: _change("fps_cap", 30 if index == 1 else 60))
	fps_row.add_child(_fps)
	_add_toggle(column, "Lower sharpness to stay smooth", "auto_resolution")
	_add_toggle(column, "Show frames per second", "show_fps")
	_add_slider(column, "Master volume", "vol_master", 0.0, 1.0)
	_add_slider(column, "Music volume", "vol_music", 0.0, 1.0)
	_add_slider(column, "Wind volume", "vol_ambience", 0.0, 1.0)
	_add_slider(column, "Effects volume", "vol_sfx", 0.0, 1.0)
	_add_slider(column, "Voices volume", "vol_voices", 0.0, 1.0)
	_add_button(column, "Reset settings", reset_defaults)
	_add_button(column, "Save and quit", func() -> void: quit_requested.emit())
	_root.resized.connect(_layout)


func _layout() -> void:
	var margins: Vector4 = UiKit.safe_margins(get_viewport())
	var width: float = 470.0
	_panel.position = Vector2(_root.size.x - width - 18.0 - margins.z, 18.0 + margins.y)
	_panel.size = Vector2(width, _root.size.y - 36.0 - margins.y - margins.w)


static func _add_row(column: VBoxContainer, text: String) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	var label: Label = Label.new()
	label.text = text
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	column.add_child(row)
	return row


static func _add_button(column: VBoxContainer, text: String, action: Callable) -> Button:
	var button: Button = Button.new()
	button.text = text
	button.custom_minimum_size.y = 50.0
	button.pressed.connect(action)
	column.add_child(button)
	return button


func _add_slider(column: VBoxContainer, text: String, key: String, low: float, high: float) -> void:
	var row: HBoxContainer = _add_row(column, text)
	var slider: HSlider = HSlider.new()
	slider.min_value = low
	slider.max_value = high
	slider.step = 0.05
	slider.custom_minimum_size = Vector2(190.0, 44.0)
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.value_changed.connect(func(value: float) -> void: _change(key, value))
	row.add_child(slider)
	_sliders[key] = slider


func _add_toggle(column: VBoxContainer, text: String, key: String) -> void:
	var toggle: CheckButton = CheckButton.new()
	toggle.text = text
	toggle.custom_minimum_size.y = 48.0
	toggle.toggled.connect(func(on: bool) -> void: _change(key, on))
	column.add_child(toggle)
	_toggles[key] = toggle

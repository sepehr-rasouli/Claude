class_name InputRouter
extends Node
## Merges touch, gamepad, keyboard and mouse into one set of values.
## `move_vec` follows screen axes: x is right, y is down, so forward is -y.

signal toggle_map_requested
signal pause_requested
signal journal_requested

const STICK_RADIUS: float = 92.0
const STICK_DEADZONE: float = 0.14
## Part of the screen width, from the left, where a touch starts the thumbstick.
const STICK_ZONE: float = 0.42
const MIN_SENSITIVITY: float = 0.2
const MAX_SENSITIVITY: float = 2.5
const DRAG_RADIANS_PER_PIXEL: float = 0.0052
const PAD_LOOK_SPEED: float = 2.6
const HOLD_ACTIONS: Array[StringName] = [&"jump", &"survey", &"silk", &"reel", &"rappel", &"ride", &"task"]

var camera_sensitivity: float = 1.0
var invert_y: bool = false
var stick_active: bool = false
var stick_origin: Vector2 = Vector2.ZERO
var stick_pos: Vector2 = Vector2.ZERO
var move_vec: Vector2 = Vector2.ZERO
var cam_delta: Vector2 = Vector2.ZERO
## True after a touch, so the HUD can show thumb controls.
var touch_mode: bool = false
## Keyboard sneak. Touch and pads sneak by tilting the stick halfway.
var sneak_held: bool = false

var _held: Dictionary[StringName, bool] = {}
var _latched: Dictionary[StringName, bool] = {}
var _stick_finger: int = -1
var _cam_finger: int = -1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	touch_mode = DisplayServer.is_touchscreen_available()
	_register_actions()


func _process(delta: float) -> void:
	var paused: bool = is_inside_tree() and get_tree().paused
	if paused:
		move_vec = Vector2.ZERO
		return
	var keys: Vector2 = Input.get_vector(&"ic_left", &"ic_right", &"ic_forward", &"ic_back", 0.18)
	sneak_held = Input.is_action_pressed(&"ic_sneak")
	move_vec = (keys + _stick_vector()).limit_length(1.0)
	var look: Vector2 = Input.get_vector(&"ic_look_left", &"ic_look_right", &"ic_look_up", &"ic_look_down", 0.15)
	if look != Vector2.ZERO:
		_add_cam_delta(look * look.length() * PAD_LOOK_SPEED * delta)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ic_map"):
		toggle_map_requested.emit()
		return
	if event.is_action_pressed(&"ic_pause"):
		pause_requested.emit()
		return
	if event.is_action_pressed(&"ic_journal"):
		journal_requested.emit()
		return
	if get_tree().paused:
		return
	for action: StringName in HOLD_ACTIONS:
		var mapped: StringName = StringName("ic_" + action)
		if event.is_action_pressed(mapped):
			set_virtual_action(action, true)
		elif event.is_action_released(mapped):
			set_virtual_action(action, false)
	if event is InputEventScreenTouch:
		_on_touch(event as InputEventScreenTouch)
	elif event is InputEventScreenDrag:
		_on_drag(event as InputEventScreenDrag)
	elif event is InputEventMouseMotion and event.device != InputEvent.DEVICE_ID_EMULATION:
		var motion: InputEventMouseMotion = event as InputEventMouseMotion
		if motion.button_mask & (MOUSE_BUTTON_MASK_LEFT | MOUSE_BUTTON_MASK_RIGHT) != 0:
			_add_cam_delta(motion.relative * DRAG_RADIANS_PER_PIXEL)


func apply_settings(sens: float, invert: bool) -> void:
	camera_sensitivity = clampf(sens, MIN_SENSITIVITY, MAX_SENSITIVITY)
	invert_y = invert


## Actions: jump, survey, silk, reel, rappel, ride, and the one-shots map and pause.
func set_virtual_action(action_name: StringName, pressed: bool) -> void:
	if action_name == &"map" or action_name == &"pause" or action_name == &"journal":
		if pressed:
			match action_name:
				&"map":
					toggle_map_requested.emit()
				&"pause":
					pause_requested.emit()
				_:
					journal_requested.emit()
		return
	if pressed and not is_held(action_name):
		_latched[action_name] = true
	_held[action_name] = pressed


func is_held(action_name: StringName) -> bool:
	return _held.get(action_name, false)


## True once per press.
func consume_pressed(action_name: StringName) -> bool:
	var was: bool = _latched.get(action_name, false)
	_latched[action_name] = false
	return was


func consume_jump_pressed() -> bool:
	return consume_pressed(&"jump")


func is_jump_pressed() -> bool:
	return is_held(&"jump")


## Radians to orbit since the last call, sensitivity and inversion applied.
func consume_cam_delta() -> Vector2:
	var out: Vector2 = cam_delta
	cam_delta = Vector2.ZERO
	return out


func clear_runtime_input() -> void:
	stick_active = false
	stick_origin = Vector2.ZERO
	stick_pos = Vector2.ZERO
	move_vec = Vector2.ZERO
	cam_delta = Vector2.ZERO
	_stick_finger = -1
	_cam_finger = -1
	_held.clear()
	_latched.clear()


func _stick_vector() -> Vector2:
	if not stick_active:
		return Vector2.ZERO
	var raw: Vector2 = ((stick_pos - stick_origin) / STICK_RADIUS).limit_length(1.0)
	var amount: float = raw.length()
	if amount < STICK_DEADZONE:
		return Vector2.ZERO
	return raw / amount * ((amount - STICK_DEADZONE) / (1.0 - STICK_DEADZONE))


func _add_cam_delta(amount: Vector2) -> void:
	var scaled: Vector2 = amount * camera_sensitivity
	cam_delta += Vector2(scaled.x, -scaled.y if invert_y else scaled.y)


func _on_touch(event: InputEventScreenTouch) -> void:
	touch_mode = true
	if event.pressed:
		var width: float = get_viewport().get_visible_rect().size.x
		if event.position.x < width * STICK_ZONE and _stick_finger == -1:
			_stick_finger = event.index
			stick_active = true
			stick_origin = event.position
			stick_pos = event.position
		elif _cam_finger == -1:
			_cam_finger = event.index
		return
	if event.index == _stick_finger:
		_stick_finger = -1
		stick_active = false
	elif event.index == _cam_finger:
		_cam_finger = -1


func _on_drag(event: InputEventScreenDrag) -> void:
	if event.index == _stick_finger:
		stick_pos = event.position
		# The base trails the thumb, so reversing direction is always quick.
		var pull: Vector2 = stick_pos - stick_origin
		if pull.length() > STICK_RADIUS:
			stick_origin = stick_pos - pull.normalized() * STICK_RADIUS
	elif event.index == _cam_finger:
		_add_cam_delta(event.relative * DRAG_RADIANS_PER_PIXEL)


static func _register_actions() -> void:
	_bind(&"ic_forward", [KEY_W, KEY_UP], [], JOY_AXIS_LEFT_Y, -1.0)
	_bind(&"ic_back", [KEY_S, KEY_DOWN], [], JOY_AXIS_LEFT_Y, 1.0)
	_bind(&"ic_left", [KEY_A, KEY_LEFT], [], JOY_AXIS_LEFT_X, -1.0)
	_bind(&"ic_right", [KEY_D, KEY_RIGHT], [], JOY_AXIS_LEFT_X, 1.0)
	_bind(&"ic_look_left", [KEY_J], [], JOY_AXIS_RIGHT_X, -1.0)
	_bind(&"ic_look_right", [KEY_L], [], JOY_AXIS_RIGHT_X, 1.0)
	_bind(&"ic_look_up", [KEY_I], [], JOY_AXIS_RIGHT_Y, -1.0)
	_bind(&"ic_look_down", [KEY_K], [], JOY_AXIS_RIGHT_Y, 1.0)
	_bind(&"ic_jump", [KEY_SPACE], [JOY_BUTTON_A])
	_bind(&"ic_survey", [KEY_E], [JOY_BUTTON_X])
	_bind(&"ic_silk", [KEY_F], [JOY_BUTTON_RIGHT_SHOULDER])
	_bind(&"ic_reel", [KEY_R], [JOY_BUTTON_LEFT_SHOULDER])
	_bind(&"ic_rappel", [KEY_C], [JOY_BUTTON_B])
	_bind(&"ic_ride", [KEY_Q], [JOY_BUTTON_DPAD_UP])
	_bind(&"ic_task", [KEY_T], [JOY_BUTTON_DPAD_DOWN])
	_bind(&"ic_map", [KEY_M, KEY_TAB], [JOY_BUTTON_Y])
	_bind(&"ic_journal", [KEY_B, KEY_N], [JOY_BUTTON_BACK])
	_bind(&"ic_sneak", [KEY_SHIFT], [])
	_bind(&"ic_pause", [KEY_ESCAPE], [JOY_BUTTON_START])


static func _bind(action: StringName, keys: Array[Key], buttons: Array[JoyButton], axis: JoyAxis = JOY_AXIS_INVALID, axis_value: float = 0.0) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action, 0.2)
	for key: Key in keys:
		var key_event: InputEventKey = InputEventKey.new()
		key_event.physical_keycode = key
		InputMap.action_add_event(action, key_event)
	for button: JoyButton in buttons:
		var pad_event: InputEventJoypadButton = InputEventJoypadButton.new()
		pad_event.device = -1
		pad_event.button_index = button
		InputMap.action_add_event(action, pad_event)
	if axis != JOY_AXIS_INVALID:
		var axis_event: InputEventJoypadMotion = InputEventJoypadMotion.new()
		axis_event.device = -1
		axis_event.axis = axis
		axis_event.axis_value = axis_value
		InputMap.action_add_event(action, axis_event)

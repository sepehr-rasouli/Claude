class_name HudOverlay
extends CanvasLayer
## Heads-up display and thumb buttons. Buttons track raw touches by finger, so
## jumping works while the other thumb holds the stick (GUI buttons only follow
## the first finger).

const JUMP: StringName = &"jump"
const SILK: StringName = &"silk"
const SURVEY: StringName = &"survey"
const REEL: StringName = &"reel"
const RAPPEL: StringName = &"rappel"
const MAP: StringName = &"map"
const PAUSE: StringName = &"pause"
const ORDER: Array[StringName] = [JUMP, SILK, SURVEY, REEL, RAPPEL, MAP, PAUSE]
const MOUSE_FINGER: int = -10
const HINT_SECONDS: float = 26.0

var _router: InputRouter
var _player: BugController
var _silk: SilkManager
var _canvas: Control
var _found: int = 0
var _total: int = 7
var _toast_title: String = ""
var _toast_subtitle: String = ""
var _toast_left: float = 0.0
var _toast_age: float = 0.0
var _feedback: String = ""
var _feedback_left: float = 0.0
var _hint_left: float = HINT_SECONDS
var _fingers: Dictionary[int, StringName] = {}
var _font: Font
var _margins: Vector4 = Vector4.ZERO
var _chip_box: StyleBoxFlat


func _ready() -> void:
	layer = 5
	_font = ThemeDB.fallback_font
	_canvas = Control.new()
	_canvas.name = "Canvas"
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_canvas)
	_canvas.draw.connect(_draw_hud)
	get_viewport().size_changed.connect(_refresh_margins)
	_refresh_margins()


func attach_dependencies(router: InputRouter, player: BugController, silk: SilkManager) -> void:
	_router = router
	_player = player
	_silk = silk
	if _silk != null:
		_silk.anchor_feedback.connect(_on_anchor_feedback)


func set_discovered_count(found: int, total: int) -> void:
	_found = found
	_total = total


func show_toast(title: String, subtitle: String, duration: float = 3.0) -> void:
	_toast_title = title
	_toast_subtitle = subtitle
	_toast_left = duration
	_toast_age = 0.0


func get_toast_title() -> String:
	return _toast_title if _toast_left > 0.0 else ""


func _refresh_margins() -> void:
	_margins = UiKit.safe_margins(get_viewport())


func _process(delta: float) -> void:
	_toast_left = maxf(_toast_left - delta, 0.0)
	_toast_age += delta
	_feedback_left = maxf(_feedback_left - delta, 0.0)
	_hint_left = maxf(_hint_left - delta, 0.0)
	_canvas.queue_redraw()


func _input(event: InputEvent) -> void:
	if _router == null or not visible or get_tree().paused:
		return
	if event is InputEventScreenTouch:
		var touch: InputEventScreenTouch = event as InputEventScreenTouch
		_router.touch_mode = true
		_handle_press(touch.index, touch.position, touch.pressed)
	elif event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION:
		var click: InputEventMouseButton = event as InputEventMouseButton
		if click.button_index == MOUSE_BUTTON_LEFT:
			_handle_press(MOUSE_FINGER, click.position, click.pressed)


func _handle_press(finger: int, pos: Vector2, pressed: bool) -> void:
	if not pressed:
		if _fingers.has(finger):
			_router.set_virtual_action(_fingers[finger], false)
			_fingers.erase(finger)
			get_viewport().set_input_as_handled()
		return
	for action: StringName in ORDER:
		if _is_shown(action) and pos.distance_to(_center(action)) <= _radius(action) * 1.18:
			_fingers[finger] = action
			_router.set_virtual_action(action, true)
			get_viewport().set_input_as_handled()
			return


## Call when the game pauses, so no finger stays stuck on a button.
func release_all() -> void:
	_fingers.clear()


func _is_shown(action: StringName) -> bool:
	if action == MAP or action == PAUSE:
		return true
	if _router == null or not _router.touch_mode or _player == null:
		return false
	match action:
		SURVEY:
			return _player.move_state == BugController.MoveState.SURVEY or _player.get_survey_target() != null
		REEL:
			return _silk != null and (_silk.get_line_count() > 0 or _silk.has_pending_anchor())
		RAPPEL:
			return _player.can_rappel() or _player.move_state == BugController.MoveState.RAPPEL
		SILK:
			return _silk != null
	return true


func _radius(action: StringName) -> float:
	match action:
		JUMP:
			return 60.0
		SILK, SURVEY:
			return 47.0
		REEL, RAPPEL:
			return 38.0
	return 30.0


func _center(action: StringName) -> Vector2:
	var size: Vector2 = _canvas.size
	var right: float = size.x - _margins.z
	var bottom: float = size.y - _margins.w
	match action:
		JUMP:
			return Vector2(right - 104.0, bottom - 104.0)
		SILK:
			return Vector2(right - 232.0, bottom - 82.0)
		SURVEY:
			return Vector2(right - 88.0, bottom - 238.0)
		REEL:
			return Vector2(right - 206.0, bottom - 186.0)
		RAPPEL:
			return Vector2(right - 336.0, bottom - 72.0)
		MAP:
			return Vector2(right - 126.0, _margins.y + 50.0)
	return Vector2(right - 50.0, _margins.y + 50.0)


func _on_anchor_feedback(message: String) -> void:
	_feedback = message
	_feedback_left = 2.4


# --- Drawing ---------------------------------------------------------------

func _draw_hud() -> void:
	if _router == null or _player == null:
		return
	_draw_status()
	_draw_reticle()
	_draw_survey()
	if _router.stick_active:
		_draw_stick()
	elif _router.touch_mode:
		_draw_stick_rest()
	for action: StringName in ORDER:
		if _is_shown(action):
			_draw_button(action)
	_draw_prompt()
	_draw_toast()


func _draw_status() -> void:
	var at: Vector2 = Vector2(_margins.x + 24.0, _margins.y + 20.0)
	_canvas.draw_style_box(_chip(), Rect2(at, Vector2(206.0, 78.0)))
	_canvas.draw_string(UiKit.serif(), at + Vector2(18.0, 31.0), "%d of %d charted" % [_found, _total], HORIZONTAL_ALIGNMENT_LEFT, -1, 21, UiKit.INK)
	if _silk == null:
		return
	var bar: Rect2 = Rect2(at + Vector2(18.0, 48.0), Vector2(170.0, 10.0))
	var fill: float = clampf(_silk.spool / GameConfig.MAX_SPOOL, 0.0, 1.0)
	_canvas.draw_rect(bar, Color(UiKit.INK, 0.18))
	_canvas.draw_rect(Rect2(bar.position, Vector2(bar.size.x * fill, bar.size.y)), UiKit.BRASS if fill > 0.15 else UiKit.RUST)
	# Tick marks the price of the shortest possible line.
	var tick: float = bar.position.x + bar.size.x * SilkManager.span_cost(GameConfig.MIN_SILK_SPAN) / GameConfig.MAX_SPOOL
	_canvas.draw_line(Vector2(tick, bar.position.y - 2.0), Vector2(tick, bar.end.y + 2.0), UiKit.INK, 1.5)


func _draw_reticle() -> void:
	if _silk == null or _player.move_state == BugController.MoveState.SURVEY:
		return
	var at: Vector2 = _canvas.size * SilkManager.AIM_SCREEN
	var pending: bool = _silk.has_pending_anchor()
	var color: Color = Color(UiKit.CREAM, 0.95 if pending else 0.6)
	_canvas.draw_arc(at, 11.0 if pending else 7.0, 0.0, TAU, 24, Color(UiKit.INK, 0.35), 4.0, true)
	_canvas.draw_arc(at, 11.0 if pending else 7.0, 0.0, TAU, 24, color, 2.0, true)
	_canvas.draw_circle(at, 2.0, color)


func _draw_survey() -> void:
	var progress: float = _player.get_survey_progress()
	if _player.move_state != BugController.MoveState.SURVEY:
		return
	var at: Vector2 = _canvas.size * Vector2(0.5, 0.40)
	_canvas.draw_arc(at, 46.0, 0.0, TAU, 48, Color(UiKit.INK, 0.35), 9.0, true)
	_canvas.draw_arc(at, 46.0, -PI * 0.5, -PI * 0.5 + TAU * progress, 48, UiKit.CREAM, 6.0, true)


func _draw_stick() -> void:
	_canvas.draw_circle(_router.stick_origin, InputRouter.STICK_RADIUS, Color(UiKit.INK, 0.16))
	_canvas.draw_arc(_router.stick_origin, InputRouter.STICK_RADIUS, 0.0, TAU, 48, Color(UiKit.CREAM, 0.6), 2.5, true)
	_canvas.draw_circle(_router.stick_pos, 36.0, Color(UiKit.CREAM, 0.75))


func _draw_stick_rest() -> void:
	var at: Vector2 = Vector2(_margins.x + 150.0, _canvas.size.y - _margins.w - 140.0)
	_canvas.draw_arc(at, 66.0, 0.0, TAU, 48, Color(UiKit.CREAM, 0.35), 2.5, true)
	_canvas.draw_circle(at, 26.0, Color(UiKit.CREAM, 0.25))


func _draw_button(action: StringName) -> void:
	var at: Vector2 = _center(action)
	var r: float = _radius(action)
	var pressed: bool = _router.is_held(action)
	_canvas.draw_circle(at, r, Color(UiKit.PAPER, 0.95 if pressed else 0.74))
	_canvas.draw_arc(at, r, 0.0, TAU, 48, UiKit.BRASS, 2.5, true)
	var s: float = r * 0.42
	var ink: Color = UiKit.INK
	match action:
		JUMP:
			_canvas.draw_polyline(PackedVector2Array([at + Vector2(-s, s * 0.1), at + Vector2(0.0, -s * 0.8), at + Vector2(s, s * 0.1)]), ink, 5.0, true)
			_canvas.draw_polyline(PackedVector2Array([at + Vector2(-s, s * 0.9), at + Vector2(0.0, 0.0), at + Vector2(s, s * 0.9)]), Color(ink, 0.45), 5.0, true)
		SILK:
			_canvas.draw_arc(at + Vector2(0.0, -s * 0.9), s * 1.25, PI * 0.15, PI * 0.85, 20, ink, 3.0, true)
			_canvas.draw_circle(at + Vector2(-s * 1.12, -s * 0.32), 4.5, ink)
			_canvas.draw_circle(at + Vector2(s * 1.12, -s * 0.32), 4.5, ink)
			if _silk != null and _silk.has_pending_anchor():
				_canvas.draw_arc(at, r + 6.0, 0.0, TAU, 48, UiKit.CREAM, 3.0, true)
		SURVEY:
			_canvas.draw_line(at + Vector2(-s * 0.8, s * 0.8), at + Vector2(s * 0.7, -s * 0.7), ink, 5.0, true)
			_canvas.draw_line(at + Vector2(-s * 1.0, s * 1.0), at + Vector2(-s * 0.6, s * 0.6), UiKit.RUST, 3.0, true)
			_canvas.draw_line(at + Vector2(0.0, s * 1.0), at + Vector2(s * 1.0, s * 1.0), ink, 2.5, true)
		REEL:
			_canvas.draw_arc(at, s * 0.9, -PI * 0.4, PI * 1.3, 24, ink, 3.5, true)
			_canvas.draw_colored_polygon(PackedVector2Array([at + Vector2(s * 0.85, -s * 1.15), at + Vector2(s * 0.65, -s * 0.30), at + Vector2(-s * 0.15, -s * 0.95)]), ink)
		RAPPEL:
			_canvas.draw_line(at + Vector2(0.0, -s * 1.1), at + Vector2(0.0, s * 0.5), ink, 3.0, true)
			_canvas.draw_polyline(PackedVector2Array([at + Vector2(-s * 0.6, s * 0.3), at + Vector2(0.0, s * 1.0), at + Vector2(s * 0.6, s * 0.3)]), ink, 4.0, true)
		MAP:
			for i: int in 3:
				var x: float = at.x - s * 1.05 + s * 0.7 * float(i)
				var skew: float = s * 0.25 * (1.0 if i % 2 == 0 else -1.0)
				_canvas.draw_polyline(PackedVector2Array([Vector2(x, at.y - s * 0.7 - skew), Vector2(x + s * 0.7, at.y - s * 0.7 + skew), Vector2(x + s * 0.7, at.y + s * 0.7 + skew), Vector2(x, at.y + s * 0.7 - skew), Vector2(x, at.y - s * 0.7 - skew)]), ink, 2.0, true)
		PAUSE:
			_canvas.draw_rect(Rect2(at + Vector2(-s * 0.7, -s * 0.8), Vector2(s * 0.45, s * 1.6)), ink)
			_canvas.draw_rect(Rect2(at + Vector2(s * 0.25, -s * 0.8), Vector2(s * 0.45, s * 1.6)), ink)


func _draw_prompt() -> void:
	var text: String = ""
	var touch: bool = _router.touch_mode
	var target: LandmarkBeacon = _player.get_survey_target()
	if _feedback_left > 0.0:
		text = _feedback
	elif _silk != null and _silk.has_pending_anchor():
		text = "Aim and tap silk again to string the line" if touch else "Aim, then F to string the line. R cancels"
	elif target != null and _player.move_state != BugController.MoveState.SURVEY:
		text = ("Hold the pen to chart %s" if touch else "Hold E to chart %s") % target.title
	elif _player.move_state == BugController.MoveState.RAPPEL:
		text = "Stick down to descend, up to climb, jump to let go" if touch else "S descend, W climb, Space let go"
	elif _player.can_rappel() and not touch:
		text = "C to hang from a thread"
	elif _hint_left > 0.0 and not touch:
		text = "WASD walk   Space jump, hold to glide   F silk   E chart   M map   drag to look"
	elif _hint_left > 0.0:
		text = "Left thumb walks, right thumb looks. Hold jump to glide"
	if text.is_empty():
		return
	var size: Vector2 = _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 19)
	var at: Vector2 = Vector2((_canvas.size.x - size.x) * 0.5, _canvas.size.y - _margins.w - 34.0)
	_canvas.draw_style_box(_chip(), Rect2(at + Vector2(-18.0, -27.0), Vector2(size.x + 36.0, 40.0)))
	_canvas.draw_string(_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, UiKit.INK)


func _draw_toast() -> void:
	if _toast_left <= 0.0:
		return
	var fade: float = minf(minf(_toast_left / 0.5, _toast_age / 0.25), 1.0)
	var title_size: Vector2 = UiKit.serif().get_string_size(_toast_title, HORIZONTAL_ALIGNMENT_LEFT, -1, 30)
	var note_size: Vector2 = _font.get_string_size(_toast_subtitle, HORIZONTAL_ALIGNMENT_LEFT, -1, 19)
	var width: float = maxf(title_size.x, note_size.x) + 64.0
	var rect: Rect2 = Rect2(Vector2((_canvas.size.x - width) * 0.5, _margins.y + 26.0), Vector2(width, 92.0))
	var box: StyleBoxFlat = _chip()
	box.bg_color = Color(UiKit.PAPER, 0.94 * fade)
	box.border_color = Color(UiKit.BRASS, fade)
	_canvas.draw_style_box(box, rect)
	_canvas.draw_string(UiKit.serif(), rect.position + Vector2((width - title_size.x) * 0.5, 42.0), _toast_title, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color(UiKit.INK, fade))
	_canvas.draw_string(_font, rect.position + Vector2((width - note_size.x) * 0.5, 72.0), _toast_subtitle, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color(UiKit.INK_SOFT, fade))


func _chip() -> StyleBoxFlat:
	if _chip_box == null:
		_chip_box = StyleBoxFlat.new()
		_chip_box.set_corner_radius_all(12)
		_chip_box.set_border_width_all(1)
	_chip_box.bg_color = Color(UiKit.PAPER, 0.84)
	_chip_box.border_color = Color(UiKit.BRASS, 0.8)
	return _chip_box

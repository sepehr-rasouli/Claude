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
const JOURNAL: StringName = &"journal"
const RIDE: StringName = &"ride"
const TASK: StringName = &"task"
const ORDER: Array[StringName] = [JUMP, SILK, SURVEY, REEL, RAPPEL, MAP, PAUSE, JOURNAL, RIDE]
## Half the width of the compass strip, and the angle it shows to each side.
const STRIP_HALF: float = 190.0
const STRIP_ANGLE: float = 1.25
const MOUSE_FINGER: int = -10
const HINT_SECONDS: float = 26.0
const FEED_SECONDS: float = 4.2
const FEED_SHOWN: int = 3

## 0 is clear, 1 is black.
var fade: float = 0.0
var journal_enabled: bool = false
var show_fps: bool = false

var _router: InputRouter
var _player: BugController
var _silk: SilkManager
# Marks that follow the world are drawn every frame, cards and buttons only
# every third. `_canvas` is the layer being drawn.
var _canvas: Control
var _live: Control
var _calm: Control
var _calm_wait: int = 0
var _calm_key: int = 0
var _found: int = 0
var _total: int = 13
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
# Filled every tick by GameDirector. Empty on the greybox.
var _game: Dictionary = {}
var _feed: Array[Dictionary] = []
var _warning: String = ""
var _warning_left: float = 0.0
var _hurt: float = 0.0
var _ink_pop: float = 0.0
var _ink_gain: int = 0
var _combo_seen: int = 0
var _combo_pop: float = 0.0
var _fade_out: float = 0.0
var _fade_span: float = 1.0
var _time: float = 0.0


var _task_rect: Rect2 = Rect2()
var _toast_bottom: float = 0.0


func _ready() -> void:
	layer = 5
	_font = ThemeDB.fallback_font
	_calm = _layer("Calm", _draw_calm)
	_live = _layer("Live", _draw_live)
	_canvas = _live
	get_viewport().size_changed.connect(_refresh_margins)
	_refresh_margins()


func _layer(node_name: String, painter: Callable) -> Control:
	var layer: Control = Control.new()
	layer.name = node_name
	layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(layer)
	layer.draw.connect(painter)
	return layer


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


## Small notes stacked under the status card, for news that can wait its turn.
func queue_toast(title: String, subtitle: String) -> void:
	for note: Dictionary in _feed:
		if note["title"] == title:
			note["sub"] = subtitle
			note["left"] = FEED_SECONDS
			return
	_feed.append({"title": title, "sub": subtitle, "left": FEED_SECONDS, "age": 0.0})


func show_warning(text: String, seconds: float) -> void:
	_warning = text
	_warning_left = seconds


func set_game_state(state: Dictionary) -> void:
	_game = state


func flash_hurt() -> void:
	_hurt = 1.0


func pop_ink(amount: int) -> void:
	_ink_gain = amount + (_ink_gain if _ink_pop > 0.0 else 0)
	_ink_pop = 2.0


## Starts black and clears, to cover a jump in place or time.
func fade_through(seconds: float) -> void:
	_fade_span = maxf(seconds, 0.05)
	_fade_out = _fade_span


func get_toast_title() -> String:
	return _toast_title if _toast_left > 0.0 else ""


func _refresh_margins() -> void:
	_margins = UiKit.safe_margins(get_viewport())


func _process(delta: float) -> void:
	_toast_left = maxf(_toast_left - delta, 0.0)
	_toast_age += delta
	_feedback_left = maxf(_feedback_left - delta, 0.0)
	_hint_left = maxf(_hint_left - delta, 0.0)
	_time += delta
	_warning_left = maxf(_warning_left - delta, 0.0)
	_hurt = maxf(_hurt - delta * 1.4, 0.0)
	_combo_pop = maxf(_combo_pop - delta * 5.0, 0.0)
	_ink_pop = maxf(_ink_pop - delta, 0.0)
	_fade_out = maxf(_fade_out - delta, 0.0)
	for i: int in mini(_feed.size(), FEED_SHOWN):
		_feed[i]["left"] = float(_feed[i]["left"]) - delta
		_feed[i]["age"] = float(_feed[i]["age"]) + delta
	while not _feed.is_empty() and float(_feed[0]["left"]) <= 0.0:
		_feed.pop_front()
	_live.queue_redraw()
	# A pressed button or a new move shows at once.
	var key: int = hash([_fingers.values(), _toast_title, _player.move_state if _player != null else 0, _game.get("talk", "")])
	_calm_wait -= 1
	if _calm_wait <= 0 or key != _calm_key:
		_calm_wait = 3
		_calm_key = key
		_calm.queue_redraw()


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
	if _task_rect.has_point(pos):
		_fingers[finger] = TASK
		_router.set_virtual_action(TASK, true)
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
	if action == JOURNAL:
		return journal_enabled
	if _router == null or not _router.touch_mode or _player == null:
		return false
	match action:
		RIDE:
			return bool(_game.get("ride", false))
		SURVEY:
			return _player.move_state == BugController.MoveState.SURVEY or _player.get_survey_target() != null or not _talk().is_empty()
		REEL:
			return _silk != null and (_silk.get_line_count() > 0 or _silk.has_pending_anchor())
		RAPPEL:
			return _player.can_rappel() or _can_tuck() or _player.can_puff() or _player.move_state == BugController.MoveState.RAPPEL
		SILK:
			return _silk != null
	return true


func _talk() -> String:
	return str(_game.get("talk", ""))


func _can_tuck() -> bool:
	return not _game.is_empty() and (_player.move_state == BugController.MoveState.TUCK or (_player.move_state == BugController.MoveState.SURFACE and _player.current_up.y > 0.3))


func _radius(action: StringName) -> float:
	match action:
		JUMP:
			return 60.0
		SILK, SURVEY:
			return 47.0
		REEL, RAPPEL, RIDE:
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
		RIDE:
			return Vector2(right - 312.0, bottom - 172.0)
		MAP:
			return Vector2(right - 126.0, _margins.y + 50.0)
		JOURNAL:
			return Vector2(right - 202.0, _margins.y + 50.0)
	return Vector2(right - 50.0, _margins.y + 50.0)


func _on_anchor_feedback(message: String) -> void:
	_feedback = message
	_feedback_left = 2.4


# --- Drawing ---------------------------------------------------------------

func _draw_live() -> void:
	if _router == null or _player == null:
		return
	_canvas = _live
	if _hurt > 0.0:
		_draw_edges(Color(0.75, 0.12, 0.05, 0.55 * _hurt))
	if not _game.is_empty():
		_draw_eye()
		_draw_event()
		_draw_goal_mark()
		_draw_compass()
	_draw_reticle()
	_draw_survey()
	if _router.stick_active:
		_draw_stick()
	var dark: float = maxf(fade, _fade_out / _fade_span)
	if dark > 0.0:
		_canvas.draw_rect(Rect2(Vector2.ZERO, _canvas.size), Color(0.07, 0.05, 0.03, dark))


func _draw_calm() -> void:
	if _router == null or _player == null:
		return
	_canvas = _calm
	if not _game.is_empty():
		_draw_objective()
	_draw_status()
	if _router.touch_mode and not _router.stick_active:
		_draw_stick_rest()
	for action: StringName in ORDER:
		if _is_shown(action):
			_draw_button(action)
	_draw_prompt()
	_draw_feed()
	if not _game.is_empty() and int(_game["combo"]) >= 2:
		_draw_combo()
	_draw_toast()
	_draw_warning()
	_draw_trial()
	if show_fps:
		_outlined("%d fps" % Engine.get_frames_per_second(), Vector2(_canvas.size.x * 0.5, _canvas.size.y - _margins.w - 74.0), 16)


func _draw_status() -> void:
	var at: Vector2 = Vector2(_margins.x + 24.0, _margins.y + 20.0)
	var full: bool = not _game.is_empty()
	var tall: float = 112.0 if full else 78.0
	_canvas.draw_style_box(_chip(), Rect2(at, Vector2(236.0, tall)))
	if full:
		var most: int = _game["max_hearts"]
		for i: int in most:
			_draw_heart(at + Vector2(27.0 + 24.0 * float(i), 25.0), i < int(_game["hearts"]))
		var ink: String = str(_game["ink"])
		var width: float = UiKit.serif().get_string_size(ink, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x
		var drop: Vector2 = at + Vector2(206.0 - width, 26.0)
		_canvas.draw_circle(drop + Vector2(0.0, 1.0), 6.0, Color("3a4f8a"))
		_canvas.draw_colored_polygon(PackedVector2Array([drop + Vector2(-5.2, -2.0), drop + Vector2(0.0, -11.0), drop + Vector2(5.2, -2.0)]), Color("3a4f8a"))
		_canvas.draw_string(UiKit.serif(), drop + Vector2(12.0, 6.0), ink, HORIZONTAL_ALIGNMENT_LEFT, -1, 21, UiKit.INK)
		if _ink_pop > 0.0:
			_canvas.draw_string_outline(UiKit.serif(), at + Vector2(246.0, 32.0 - (2.0 - _ink_pop) * 7.0), "+%d ink" % _ink_gain, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, 6, Color(UiKit.INK, minf(_ink_pop, 1.0) * 0.8))
			_canvas.draw_string(UiKit.serif(), at + Vector2(246.0, 32.0 - (2.0 - _ink_pop) * 7.0), "+%d ink" % _ink_gain, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(UiKit.CREAM, minf(_ink_pop, 1.0)))
		at.y += 34.0
	_canvas.draw_string(UiKit.serif(), at + Vector2(18.0, 31.0), "%d of %d places" % [_found, _total] if full else "%d of %d charted" % [_found, _total], HORIZONTAL_ALIGNMENT_LEFT, -1, 19, UiKit.INK)
	if full:
		# Rank: a number, and how far the next one is.
		var mark: String = "Rank %d" % int(_game["rank"])
		var wide: float = _font.get_string_size(mark, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		_canvas.draw_string(_font, at + Vector2(218.0 - wide, 30.0), mark, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, UiKit.INK_SOFT)
		_canvas.draw_rect(Rect2(at + Vector2(18.0, 63.0), Vector2(200.0, 4.0)), Color(UiKit.INK, 0.14))
		_canvas.draw_rect(Rect2(at + Vector2(18.0, 63.0), Vector2(200.0 * float(_game["rank_share"]), 4.0)), UiKit.MOSS)
	if _silk == null:
		return
	var bar: Rect2 = Rect2(at + Vector2(18.0, 48.0), Vector2(200.0, 10.0))
	var fill: float = clampf(_silk.spool / _silk.max_spool, 0.0, 1.0)
	_canvas.draw_rect(bar, Color(UiKit.INK, 0.18))
	_canvas.draw_rect(Rect2(bar.position, Vector2(bar.size.x * fill, bar.size.y)), UiKit.BRASS if fill > 0.15 else UiKit.RUST)
	# Tick marks the price of the shortest possible line.
	var tick: float = bar.position.x + bar.size.x * SilkManager.span_cost(GameConfig.MIN_SILK_SPAN) / _silk.max_spool
	_canvas.draw_line(Vector2(tick, bar.position.y - 2.0), Vector2(tick, bar.end.y + 2.0), UiKit.INK, 1.5)


func _draw_heart(at: Vector2, full: bool) -> void:
	var points: PackedVector2Array = PackedVector2Array()
	for i: int in 24:
		var t: float = TAU * float(i) / 24.0
		points.append(at + Vector2(16.0 * pow(sin(t), 3.0), -(13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t))) * 0.58)
	if full:
		_canvas.draw_colored_polygon(points, Color("c8402f"))
	points.append(points[0])
	_canvas.draw_polyline(points, Color(UiKit.INK, 0.8 if full else 0.4), 1.8, true)


func _draw_edges(color: Color) -> void:
	var clear: Color = Color(color, 0.0)
	var size: Vector2 = _canvas.size
	var deep: float = size.y * 0.28
	for side: int in 4:
		var a: Vector2 = [Vector2.ZERO, Vector2(size.x, 0.0), size, Vector2(0.0, size.y)][side]
		var b: Vector2 = [Vector2(size.x, 0.0), size, Vector2(0.0, size.y), Vector2.ZERO][side]
		var inward: Vector2 = [Vector2.DOWN, Vector2.LEFT, Vector2.UP, Vector2.RIGHT][side] * deep
		_canvas.draw_polygon(PackedVector2Array([a, b, b + inward, a + inward]), PackedColorArray([color, color, clear, clear]))


# The current task, with a marker over its place or an arrow at the edge.
func _draw_objective() -> void:
	var goal: Dictionary = _game["objective"]
	var text: String = goal["text"]
	_task_rect = Rect2()
	if not text.is_empty():
		var at: Vector2 = Vector2(_margins.x + 24.0, _margins.y + 142.0)
		var size: Vector2 = _font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, 280.0, 17)
		_task_rect = Rect2(at, size + Vector2(54.0, 16.0))
		_canvas.draw_style_box(_chip(), _task_rect)
		# A chevron: this can be pressed.
		var tip: Vector2 = Vector2(_task_rect.end.x - 15.0, _task_rect.get_center().y)
		_canvas.draw_polyline(PackedVector2Array([tip + Vector2(-6.0, -6.0), tip, tip + Vector2(-6.0, 6.0)]), UiKit.RUST, 2.5, true)
		_canvas.draw_multiline_string(_font, at + Vector2(15.0, 24.0), text, HORIZONTAL_ALIGNMENT_LEFT, 280.0, 17, -1, UiKit.INK)


# An arrow at the edge of the screen, or a diamond over the goal.
func _draw_goal_mark() -> void:
	var pos: Vector3 = _game["objective"]["pos"]
	var lens: Camera3D = get_viewport().get_camera_3d()
	if not pos.is_finite() or lens == null:
		return
	var away: float = _player.global_position.distance_to(pos)
	var middle: Vector2 = _canvas.size * 0.5
	var local: Vector3 = lens.global_transform.affine_inverse() * pos
	var spot: Vector2 = lens.unproject_position(pos) if local.z < -0.1 else middle + Vector2(local.x, -local.y).normalized() * 4000.0
	var limit: Vector2 = middle - Vector2(340.0, 130.0)
	var off: Vector2 = spot - middle
	var reach: float = maxf(absf(off.x) / limit.x, absf(off.y) / limit.y)
	if reach > 1.0:
		spot = middle + off / reach
		var dir: Vector2 = off.normalized()
		var side: Vector2 = Vector2(-dir.y, dir.x)
		_canvas.draw_colored_polygon(PackedVector2Array([spot + dir * 24.0, spot + side * 13.0 - dir * 2.0, spot - side * 13.0 - dir * 2.0]), Color("ffd766"))
		_canvas.draw_polyline(PackedVector2Array([spot + dir * 24.0, spot + side * 13.0 - dir * 2.0, spot - side * 13.0 - dir * 2.0, spot + dir * 24.0]), UiKit.INK, 2.0, true)
	elif away > 9.0:
		var bob: Vector2 = Vector2(0.0, 3.0 * sin(_time * 3.0))
		var diamond: PackedVector2Array = PackedVector2Array([spot + bob + Vector2(0.0, -12.0), spot + bob + Vector2(9.0, 0.0), spot + bob + Vector2(0.0, 12.0), spot + bob + Vector2(-9.0, 0.0)])
		_canvas.draw_colored_polygon(diamond, Color(1.0, 0.84, 0.4, 0.9))
		diamond.append(diamond[0])
		_canvas.draw_polyline(diamond, UiKit.INK, 2.0, true)
	if away > 15.0:
		_outlined("%d mm" % int(away), spot + Vector2(0.0, 34.0), 16)


# Where a place lies around the beetle, from -PI to PI with 0 straight ahead.
func _bearing(pos: Vector3) -> float:
	var gap: Vector3 = pos - _player.global_position
	return wrapf(atan2(-gap.x, -gap.z) - _player._cam.get_yaw(), -PI, PI)


# A strip of sky: north, east and so on, with marks for what lies around.
func _draw_compass() -> void:
	if _game["compass"] == null or _player._cam == null:
		return
	var middle: Vector2 = Vector2(_canvas.size.x * 0.5, _margins.y + 33.0)
	var box: StyleBoxFlat = _chip()
	box.bg_color.a = 0.66
	_canvas.draw_style_box(box, Rect2(middle - Vector2(STRIP_HALF + 12.0, 17.0), Vector2(STRIP_HALF * 2.0 + 24.0, 34.0)))
	var yaw: float = _player._cam.get_yaw()
	for i: int in 16:
		var turn: float = wrapf(-TAU * float(i) / 16.0 - yaw, -PI, PI)
		if absf(turn) > STRIP_ANGLE:
			continue
		var x: float = middle.x - turn / STRIP_ANGLE * STRIP_HALF
		if i % 4 == 0:
			var letter: String = ["N", "E", "S", "W"][i / 4]
			var width: float = UiKit.serif().get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x
			_canvas.draw_string(UiKit.serif(), Vector2(x - width * 0.5, middle.y + 7.0), letter, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, UiKit.RUST if i == 0 else UiKit.INK)
		else:
			_canvas.draw_line(Vector2(x, middle.y - (5.0 if i % 2 == 0 else 3.0)), Vector2(x, middle.y + (5.0 if i % 2 == 0 else 3.0)), Color(UiKit.INK, 0.45), 1.5)
	for mark: Dictionary in _game["compass"] as Array:
		_strip_mark(middle, mark["pos"], mark["kind"])
	var stray: Dictionary = _game["event"]
	if not stray.is_empty() and (stray["pos"] as Vector3).is_finite():
		_strip_mark(middle, stray["pos"], "event")
	var goal: Vector3 = _game["objective"]["pos"]
	if goal.is_finite():
		_strip_mark(middle, goal, "goal")


func _strip_mark(middle: Vector2, pos: Vector3, kind: String) -> void:
	var turn: float = _bearing(pos)
	var outside: bool = absf(turn) > STRIP_ANGLE
	if outside and kind in ["place", "camp"]:
		return
	var at: Vector2 = middle + Vector2(-clampf(turn / STRIP_ANGLE, -1.0, 1.0) * STRIP_HALF, 0.0)
	match kind:
		"goal":
			_diamond(at, 8.0, Color("ffd257"))
		"event":
			_diamond(at, 8.0, Color("6fd0ff"))
		"pin":
			_canvas.draw_circle(at + Vector2(0.0, -3.0), 7.0, UiKit.INK)
			_canvas.draw_circle(at + Vector2(0.0, -3.0), 5.4, Color("d8402e"))
		"chest":
			_canvas.draw_circle(at + Vector2(0.0, 2.0), 6.0, UiKit.INK)
			_canvas.draw_circle(at + Vector2(0.0, 2.0), 4.4, Color("c08a48"))
			_canvas.draw_line(at + Vector2(-6.0, -3.0), at + Vector2(6.0, -3.0), UiKit.INK, 4.0)
		"camp":
			_canvas.draw_colored_polygon(PackedVector2Array([at + Vector2(-7.0, 7.0), at + Vector2(0.0, -7.0), at + Vector2(7.0, 7.0)]), Color("b8642a"))
		"place":
			var near: float = 1.0 - clampf(_player.global_position.distance_to(pos) / 260.0, 0.0, 0.7)
			_canvas.draw_arc(at, 7.0, 0.0, TAU, 18, Color(UiKit.RUST, near), 2.2, true)


func _diamond(at: Vector2, r: float, color: Color) -> void:
	var points: PackedVector2Array = PackedVector2Array([at + Vector2(0.0, -r), at + Vector2(r * 0.78, 0.0), at + Vector2(0.0, r), at + Vector2(-r * 0.78, 0.0)])
	# Far off the screen the corners fall together, and there is nothing to fill.
	if absf(at.x) > 20000.0 or absf(at.y) > 20000.0:
		return
	_canvas.draw_colored_polygon(points, color)
	points.append(points[0])
	_canvas.draw_polyline(points, UiKit.INK, 1.8, true)


# A stray event: its clock under the strip and a blue mark over its place.
func _draw_event() -> void:
	var stray: Dictionary = _game["event"]
	if stray.is_empty():
		return
	if _toast_left <= 0.0 and float(_game["clock"]) < 0.0:
		_outlined("%s   %d s" % [stray["text"], ceili(float(stray["left"]))], Vector2(_canvas.size.x * 0.5, _margins.y + 76.0), 21)
	var pos: Vector3 = stray["pos"]
	var lens: Camera3D = get_viewport().get_camera_3d()
	if not pos.is_finite() or lens == null or lens.is_position_behind(pos):
		return
	var spot: Vector2 = lens.unproject_position(pos) + Vector2(0.0, 3.0 * sin(_time * 3.4))
	_diamond(spot, 11.0, Color("6fd0ff"))
	_outlined("%d mm" % int(_player.global_position.distance_to(pos)), spot + Vector2(0.0, 32.0), 16)


func _draw_eye() -> void:
	var lens: Camera3D = get_viewport().get_camera_3d()
	for pos: Vector3 in _game["eye"] as PackedVector3Array:
		if lens == null or lens.is_position_behind(pos):
			continue
		var at: Vector2 = lens.unproject_position(pos)
		_canvas.draw_arc(at, 9.0, 0.0, TAU, 20, Color(UiKit.INK, 0.5), 4.0, true)
		_canvas.draw_arc(at, 9.0, 0.0, TAU, 20, Color("9fe0ff"), 2.0, true)
		_canvas.draw_circle(at, 3.0, Color("9fe0ff"))


func _draw_feed() -> void:
	var at: Vector2 = Vector2(_margins.x + 24.0, _margins.y + 232.0)
	for i: int in mini(_feed.size(), FEED_SHOWN):
		var note: Dictionary = _feed[i]
		var show: float = minf(minf(float(note["left"]) / 0.4, float(note["age"]) / 0.2), 1.0)
		var sub: String = note["sub"]
		var width: float = maxf(UiKit.serif().get_string_size(note["title"], HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x, _font.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x)
		var tall: float = 40.0 if sub.is_empty() else 60.0
		var box: StyleBoxFlat = _chip()
		box.bg_color.a = 0.9 * show
		box.border_color.a = 0.8 * show
		_canvas.draw_style_box(box, Rect2(at, Vector2(width + 30.0, tall)))
		_canvas.draw_string(UiKit.serif(), at + Vector2(15.0, 27.0), note["title"], HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(UiKit.INK, show))
		_canvas.draw_string(_font, at + Vector2(15.0, 48.0), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(UiKit.INK_SOFT, show))
		at.y += tall + 8.0


# A bead streak: its count, what it is worth, and the time left in a ring.
func _draw_combo() -> void:
	var count: int = _game["combo"]
	var worth: int = _game["worth"]
	if count != _combo_seen:
		_combo_seen = count
		_combo_pop = 1.0
	var at: Vector2 = Vector2(_canvas.size.x - _margins.z - 86.0, _margins.y + 146.0)
	var tint: Color = [Color("ffd257"), Color("9fe07a"), Color("6fd0ff"), Color("ff8ac0")][worth - 1]
	var r: float = 34.0 + 7.0 * _combo_pop
	_canvas.draw_circle(at, r, Color(UiKit.INK, 0.55))
	_canvas.draw_arc(at, r, -PI * 0.5, -PI * 0.5 + TAU * clampf(float(_game["combo_left"]), 0.0, 1.0), 40, tint, 5.0, true)
	_outlined(str(count), at + Vector2(0.0, 11.0), 30 + int(8.0 * _combo_pop))
	if worth > 1:
		_outlined("ink x%d" % worth, at + Vector2(0.0, r + 22.0), 20)


func _draw_warning() -> void:
	if _warning_left <= 0.0:
		return
	var width: float = UiKit.serif().get_string_size(_warning, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
	var rect: Rect2 = Rect2(Vector2((_canvas.size.x - width) * 0.5 - 24.0, _margins.y + 170.0), Vector2(width + 48.0, 54.0))
	var box: StyleBoxFlat = _chip()
	box.bg_color = Color(UiKit.RUST, 0.82 + 0.12 * sin(_time * 9.0))
	box.border_color = UiKit.CREAM
	_canvas.draw_style_box(box, rect)
	_canvas.draw_string(UiKit.serif(), rect.position + Vector2(24.0, 36.0), _warning, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, UiKit.CREAM)


# Trial clock, and what the beetle is carrying.
func _draw_trial() -> void:
	if _game.is_empty():
		return
	var middle: float = _canvas.size.x * 0.5
	if float(_game["clock"]) >= 0.0:
		# Below a message, never on top of it.
		var top: float = maxf(_margins.y + 104.0, _toast_bottom + 46.0 if _toast_left > 0.0 else 0.0)
		_outlined("%.1f" % float(_game["clock"]), Vector2(middle, top), 44)
		_outlined("%s   ring %s" % [_game["course"], _game["rings"]], Vector2(middle, top + 28.0), 19)
		return
	var carried: PackedStringArray = PackedStringArray()
	if float(_game["glow"]) > 0.0:
		carried.append("glow %d s" % ceili(float(_game["glow"])))
	if int(_game["larvae"]) > 0:
		carried.append("%d larvae in tow" % int(_game["larvae"]) if int(_game["larvae"]) > 1 else "a larva in tow")
	if bool(_game["pollen"]):
		carried.append("dusted with pollen")
	if not carried.is_empty() and _toast_left <= 0.0:
		_outlined("   ".join(carried), Vector2(middle, _margins.y + (104.0 if not (_game["event"] as Dictionary).is_empty() else 78.0)), 21)


func _outlined(text: String, at: Vector2, size: int) -> void:
	var from: Vector2 = at - Vector2(UiKit.serif().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x * 0.5, 0.0)
	_canvas.draw_string_outline(UiKit.serif(), from, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 7, Color(UiKit.INK, 0.8))
	_canvas.draw_string(UiKit.serif(), from, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, UiKit.CREAM)


func _draw_reticle() -> void:
	if _silk == null or _player.move_state == BugController.MoveState.SURVEY:
		return
	var at: Vector2 = _canvas.size * SilkManager.AIM_SCREEN
	var pending: bool = _silk.has_pending_anchor()
	var color: Color = Color(UiKit.CREAM, 0.95 if pending else 0.6)
	_canvas.draw_arc(at, 11.0 if pending else 7.0, 0.0, TAU, 24, Color(UiKit.INK, 0.35), 4.0, true)
	_canvas.draw_arc(at, 11.0 if pending else 7.0, 0.0, TAU, 24, color, 2.0, true)
	_canvas.draw_circle(at, 2.0, color)
	var span: float = _silk.get_preview_span()
	if span > 0.0:
		var fits: bool = _silk._span_problem(Vector3.ZERO, Vector3.RIGHT * span).is_empty()
		_outlined("%d mm" % int(span) if fits else "%d mm, out of reach" % int(span), at + Vector2(0.0, -24.0), 19)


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
		SURVEY when _player.move_state != BugController.MoveState.SURVEY and not _talk().is_empty() and _player.get_survey_target() == null:
			_canvas.draw_arc(at + Vector2(0.0, -s * 0.15), s * 0.95, 0.0, TAU, 28, ink, 3.0, true)
			_canvas.draw_colored_polygon(PackedVector2Array([at + Vector2(-s * 0.55, s * 0.5), at + Vector2(-s * 0.05, s * 0.75), at + Vector2(-s * 0.75, s * 1.25)]), ink)
			for i: int in 3:
				_canvas.draw_circle(at + Vector2(s * 0.42 * float(i - 1), -s * 0.15), 3.2, ink)
		SURVEY:
			_canvas.draw_line(at + Vector2(-s * 0.8, s * 0.8), at + Vector2(s * 0.7, -s * 0.7), ink, 5.0, true)
			_canvas.draw_line(at + Vector2(-s * 1.0, s * 1.0), at + Vector2(-s * 0.6, s * 0.6), UiKit.RUST, 3.0, true)
			_canvas.draw_line(at + Vector2(0.0, s * 1.0), at + Vector2(s * 1.0, s * 1.0), ink, 2.5, true)
		REEL:
			_canvas.draw_arc(at, s * 0.9, -PI * 0.4, PI * 1.3, 24, ink, 3.5, true)
			_canvas.draw_colored_polygon(PackedVector2Array([at + Vector2(s * 0.85, -s * 1.15), at + Vector2(s * 0.65, -s * 0.30), at + Vector2(-s * 0.15, -s * 0.95)]), ink)
		RAPPEL when _player.can_puff():
			for i: int in 3:
				var out: Vector2 = Vector2.from_angle(PI + 0.55 * (float(i) - 1.0))
				_canvas.draw_line(at + out * s * 0.2, at + out * s * 1.15, UiKit.RUST, 3.5, true)
			_canvas.draw_circle(at + Vector2(s * 0.55, 0.0), s * 0.5, ink)
		RAPPEL when _can_tuck():
			_canvas.draw_arc(at + Vector2(0.0, s * 0.45), s * 1.05, PI, TAU, 24, ink, 3.5, true)
			_canvas.draw_line(at + Vector2(-s * 1.2, s * 0.5), at + Vector2(s * 1.2, s * 0.5), ink, 3.5, true)
			_canvas.draw_line(at + Vector2(0.0, -s * 0.55), at + Vector2(0.0, s * 0.45), ink, 2.0, true)
		RAPPEL:
			_canvas.draw_line(at + Vector2(0.0, -s * 1.1), at + Vector2(0.0, s * 0.5), ink, 3.0, true)
			_canvas.draw_polyline(PackedVector2Array([at + Vector2(-s * 0.6, s * 0.3), at + Vector2(0.0, s * 1.0), at + Vector2(s * 0.6, s * 0.3)]), ink, 4.0, true)
		RIDE:
			# A cricket, mid-leap. Lit up while riding.
			if bool(_game.get("riding", false)):
				_canvas.draw_arc(at, r + 5.0, 0.0, TAU, 48, UiKit.CREAM, 3.0, true)
			_canvas.draw_line(at + Vector2(-s * 0.9, s * 0.1), at + Vector2(s * 0.7, -s * 0.25), ink, 8.0, true)
			_canvas.draw_circle(at + Vector2(s * 0.85, -s * 0.35), s * 0.32, ink)
			_canvas.draw_polyline(PackedVector2Array([at + Vector2(-s * 0.1, 0.0), at + Vector2(-s * 0.9, -s * 0.95), at + Vector2(-s * 1.15, s * 0.95)]), ink, 3.0, true)
			_canvas.draw_line(at + Vector2(s * 0.4, 0.0), at + Vector2(s * 0.75, s * 0.8), ink, 2.5, true)
			_canvas.draw_polyline(PackedVector2Array([at + Vector2(s * 0.95, -s * 0.55), at + Vector2(s * 1.15, -s * 1.0), at + Vector2(s * 0.7, -s * 1.3)]), ink, 1.8, true)
		MAP:
			for i: int in 3:
				var x: float = at.x - s * 1.05 + s * 0.7 * float(i)
				var skew: float = s * 0.25 * (1.0 if i % 2 == 0 else -1.0)
				_canvas.draw_polyline(PackedVector2Array([Vector2(x, at.y - s * 0.7 - skew), Vector2(x + s * 0.7, at.y - s * 0.7 + skew), Vector2(x + s * 0.7, at.y + s * 0.7 + skew), Vector2(x, at.y + s * 0.7 - skew), Vector2(x, at.y - s * 0.7 - skew)]), ink, 2.0, true)
		JOURNAL:
			_canvas.draw_rect(Rect2(at + Vector2(-s * 0.75, -s * 0.95), Vector2(s * 1.5, s * 1.9)), ink, false, 2.5)
			_canvas.draw_line(at + Vector2(-s * 0.4, -s * 0.95), at + Vector2(-s * 0.4, s * 0.95), ink, 2.0)
			for i: int in 3:
				_canvas.draw_line(at + Vector2(-s * 0.1, s * (-0.4 + 0.4 * float(i))), at + Vector2(s * 0.5, s * (-0.4 + 0.4 * float(i))), ink, 1.8)
		PAUSE:
			_canvas.draw_rect(Rect2(at + Vector2(-s * 0.7, -s * 0.8), Vector2(s * 0.45, s * 1.6)), ink)
			_canvas.draw_rect(Rect2(at + Vector2(s * 0.25, -s * 0.8), Vector2(s * 0.45, s * 1.6)), ink)


func _draw_prompt() -> void:
	var text: String = ""
	var touch: bool = _router.touch_mode
	var target: Sketchable = _player.get_survey_target()
	if _feedback_left > 0.0:
		text = _feedback
	elif _silk != null and _silk.has_pending_anchor():
		text = "Aim and tap silk again to string the line" if touch else "Aim, then F to string the line. R cancels"
	elif not _talk().is_empty() and _player.move_state != BugController.MoveState.SURVEY:
		text = ("Tap the pen to %s" if touch else "Tap E to %s") % _talk()
		if target != null:
			text += ", hold it to %s %s" % ["sketch" if target is Critter else "chart", target.title]
	elif target != null and _player.move_state != BugController.MoveState.SURVEY:
		text = "Hold %s to %s %s" % ["the pen" if touch else "E", "sketch" if target is Critter or target is JumpingSpider else "chart", target.title]
	elif _player.move_state == BugController.MoveState.RAPPEL:
		text = "Stick down to descend, up to climb, jump to let go" if touch else "S descend, W climb, Space let go"
	elif _player.can_puff() and not touch:
		text = "C to puff"
	elif _player.can_rappel() and not touch:
		text = "C to hang from a thread"
	elif bool(_game.get("riding", false)) and not touch:
		text = "Space to leap   Q to hop off"
	elif _hint_left > 0.0 and not touch:
		text = "WASD walk   Shift creep   Space jump, hold to glide   F silk   E pen   C tuck and roll   T show the way   B journal   M map"
	elif _hint_left > 0.0:
		text = "Left thumb walks, right thumb looks. Hold jump to glide"
	if text.is_empty():
		return
	var size: Vector2 = _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 19)
	var at: Vector2 = Vector2((_canvas.size.x - size.x) * 0.5, _canvas.size.y - _margins.w - 34.0)
	if touch:
		# Stay clear of the thumb buttons.
		at.x = minf(at.x, _canvas.size.x - _margins.z - 410.0 - size.x)
	_canvas.draw_style_box(_chip(), Rect2(at + Vector2(-18.0, -27.0), Vector2(size.x + 36.0, 40.0)))
	_canvas.draw_string(_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, UiKit.INK)


func _draw_toast() -> void:
	if _toast_left <= 0.0:
		return
	var fade: float = minf(minf(_toast_left / 0.5, _toast_age / 0.25), 1.0)
	var title_size: Vector2 = UiKit.serif().get_string_size(_toast_title, HORIZONTAL_ALIGNMENT_LEFT, -1, 30)
	var most: float = minf(_canvas.size.x * 0.5, 660.0)
	var note_size: Vector2 = _font.get_string_size(_toast_subtitle, HORIZONTAL_ALIGNMENT_LEFT, -1, 19)
	if note_size.x > most:
		note_size = _font.get_multiline_string_size(_toast_subtitle, HORIZONTAL_ALIGNMENT_CENTER, most, 19)
	var width: float = maxf(title_size.x, note_size.x) + 64.0
	var rect: Rect2 = Rect2(Vector2((_canvas.size.x - width) * 0.5, _margins.y + (66.0 if not _game.is_empty() else 26.0)), Vector2(width, 66.0 + maxf(note_size.y, 26.0)))
	_toast_bottom = rect.end.y
	var box: StyleBoxFlat = _chip()
	box.bg_color = Color(UiKit.PAPER, 0.94 * fade)
	box.border_color = Color(UiKit.BRASS, fade)
	_canvas.draw_style_box(box, rect)
	_canvas.draw_string(UiKit.serif(), rect.position + Vector2((width - title_size.x) * 0.5, 42.0), _toast_title, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color(UiKit.INK, fade))
	_canvas.draw_multiline_string(_font, rect.position + Vector2(20.0, 72.0), _toast_subtitle, HORIZONTAL_ALIGNMENT_CENTER, width - 40.0, 19, -1, Color(UiKit.INK_SOFT, fade))


func _chip() -> StyleBoxFlat:
	if _chip_box == null:
		_chip_box = StyleBoxFlat.new()
		_chip_box.set_corner_radius_all(12)
		_chip_box.set_border_width_all(1)
	_chip_box.bg_color = Color(UiKit.PAPER, 0.84)
	_chip_box.border_color = Color(UiKit.BRASS, 0.8)
	return _chip_box

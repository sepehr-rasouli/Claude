class_name Hud extends Control
## Touch controls, instruments, minimap and guidance. All drawn in one pass; multi-touch is tracked by finger index.
signal action(n: String)
var car: Car
var net: RoadNet
var main: Node
var F: Font = load("res://fonts/Vazirmatn-Bold.ttf")
var F2: Font = load("res://fonts/Vazirmatn-Medium.ttf")
var touch := {}
var zones := {}
var steer := 0.0
var gas := 0.0
var brk := 0.0
var hand := false
var horn := false
var mode := 0
var lefty := false
var sens := 1.0
var tilt0 := 0.0
var look := Vector2.ZERO
var looking := false
var route: PackedVector3Array = []
var goal := Vector3.INF
var street := {}
var turn_txt := ""
var turn_d := 0.0
var turn_k := 0
var eta := 0.0
var toast := ""
var toast_t := 0.0
var fps_on := false
var photo := false
var redraw_t := 0.0
var alpha := 0.85
var north_up := false
const W := Color(1, 1, 1)
const INK := Color(0.03, 0.045, 0.06)
const TEAL := Color(0.18, 0.72, 0.74)
const AMB := Color(1.0, 0.70, 0.22)
static func fa(n: Variant) -> String:
	var s := str(n)
	for i in 10:
		s = s.replace(str(i), "۰۱۲۳۴۵۶۷۸۹"[i])
	return s
func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_LINEAR
func say(t: String, d := 3.0) -> void:
	toast = t
	toast_t = d
func layout() -> void:
	var s := size
	var m := 34.0
	var L := 1.0 if not lefty else -1.0
	var X := func(x: float) -> float: return x if L > 0 else s.x - x
	zones = {"steer": [Vector2(X.call(m + 135), s.y - 165), 135.0], "gas": [Vector2(X.call(s.x - m - 62), s.y - 150), 82.0], "brake": [Vector2(X.call(s.x - m - 215), s.y - 125), 74.0], "hand": [Vector2(X.call(s.x - m - 345), s.y - 80), 44.0], "gear": [Vector2(X.call(s.x - m - 60), s.y - 300), 46.0], "horn": [Vector2(X.call(s.x - m - 215), s.y - 262), 42.0]}
	if mode == 1:
		zones.erase("steer")
		zones["left"] = [Vector2(X.call(m + 80) if L > 0 else X.call(m + 245), s.y - 125), 80.0]
		zones["right"] = [Vector2(X.call(m + 245) if L > 0 else X.call(m + 80), s.y - 125), 80.0]
	if mode == 2:
		zones.erase("steer")
	var k := ["cam", "light", "indl", "indr", "wiper", "window", "radio", "reset", "map", "menu"]
	var i := 0
	for n in k:
		zones[n] = [Vector2(s.x - m - 28 - (k.size() - 1 - i) * 72, 46), 32.0]
		i += 1
	if car and car.manual:
		zones["up"] = [Vector2(X.call(s.x - m - 345), s.y - 290), 42.0]
		zones["down"] = [Vector2(X.call(s.x - m - 345), s.y - 188), 42.0]
	zones["mini"] = [Vector2(m + 118, 150), 118.0]
func hit(p: Vector2) -> String:
	for n in zones:
		if p.distance_to(zones[n][0]) < zones[n][1] * 1.18:
			return n
	return "look"
func _input(e: InputEvent) -> void:
	if not visible or get_tree().paused:
		return
	if e is InputEventScreenTouch:
		var p := (get_canvas_transform().affine_inverse() * e.position) as Vector2
		if e.pressed:
			var n := hit(p)
			touch[e.index] = [n, p, p]
			if not n in ["steer", "gas", "brake", "look", "left", "right", "horn"]:
				action.emit(n)
				Input.vibrate_handheld(12)
		else:
			if touch.has(e.index) and touch[e.index][0] == "look" and touch[e.index][1].distance_to(p) < 4.0 and photo:
				action.emit("photo_off")
			touch.erase(e.index)
	elif e is InputEventScreenDrag and touch.has(e.index):
		var p := (get_canvas_transform().affine_inverse() * e.position) as Vector2
		if touch[e.index][0] == "look":
			look += (p - touch[e.index][2]) * 0.0042
		touch[e.index][2] = p
func read(dt: float) -> void:
	gas = 0.0
	brk = 0.0
	horn = false
	looking = false
	var st := 0.0
	var had := false
	for i in touch:
		var n: String = touch[i][0]
		var p: Vector2 = touch[i][2]
		match n:
			"gas": gas = clampf(0.35 + (zones.gas[0].y + 70.0 - p.y) / 140.0, 0.12, 1.0)
			"brake": brk = clampf(0.30 + (zones.brake[0].y + 60.0 - p.y) / 130.0, 0.12, 1.0)
			"steer":
				st = clampf((p.x - touch[i][1].x) / (150.0 / sens), -1, 1)
				had = true
			"left": st -= 1.0
			"right": st += 1.0
			"horn": horn = true
			"look": looking = true
	if mode == 2:
		var g := Input.get_gravity()
		if g.length() > 1.0:
			st = clampf((atan2(g.x if absf(g.x) > 0.01 else 0.0, maxf(absf(g.y), 0.01)) - tilt0) * 2.2 * sens, -1, 1)
			had = true
	var kx := Input.get_axis("ui_left", "ui_right") if false else (float(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT)) - float(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT)))
	if kx != 0.0:
		st = kx
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
		gas = 1.0
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
		brk = 1.0
	horn = horn or Input.is_physical_key_pressed(KEY_H)
	if Input.get_connected_joypads().size() > 0:
		var x := Input.get_joy_axis(0, JOY_AXIS_LEFT_X)
		if absf(x) > 0.08:
			st = signf(x) * pow((absf(x) - 0.08) / 0.92, 1.6)
			had = true
		gas = maxf(gas, Input.get_joy_axis(0, JOY_AXIS_TRIGGER_RIGHT))
		brk = maxf(brk, Input.get_joy_axis(0, JOY_AXIS_TRIGGER_LEFT))
		var lk := Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))
		if lk.length() > 0.2:
			look += lk * dt * 3.0
			looking = true
	steer = st if had and mode != 1 else move_toward(steer, st, dt * (3.4 if st != 0.0 else 5.0) * sens)
func _process(dt: float) -> void:
	toast_t -= dt
	layout()
	redraw_t -= dt
	if redraw_t <= 0.0:
		redraw_t = 1.0 / 30.0
		queue_redraw()
func txt(p: Vector2, s: String, sz: int, c := W, f: Font = null, w := 400.0, al := HORIZONTAL_ALIGNMENT_CENTER) -> void:
	draw_string(f if f else F, p - Vector2(w * 0.5, 0), s, al, w, sz, c)
func ring(z: Array, on := false, c := W) -> void:
	draw_circle(z[0], z[1], Color(INK, 0.42 * alpha) if not on else Color(c, 0.42))
	draw_arc(z[0], z[1], 0, TAU, 40, Color(c, 0.55 * alpha), 2.0, true)
func icon(n: String, p: Vector2, r: float, on: bool) -> void:
	var c := Color(W, 0.92) if not on else INK
	var a := r * 0.42
	match n:
		"cam":
			draw_rect(Rect2(p - Vector2(a, a * 0.6), Vector2(a * 2, a * 1.35)), c, false, 2.5)
			draw_arc(p + Vector2(0, a * 0.08), a * 0.42, 0, TAU, 20, c, 2.5, true)
		"light":
			draw_arc(p + Vector2(-a * 0.3, 0), a * 0.8, PI / 2, PI * 1.5, 16, c, 2.5, true)
			draw_line(p + Vector2(-a * 0.3, -a * 0.8), p + Vector2(-a * 0.3, a * 0.8), c, 2.5)
			for k in [-0.55, 0.0, 0.55]:
				draw_line(p + Vector2(a * 0.1, a * k), p + Vector2(a, a * k + a * 0.2), c, 2.5)
		"indl": draw_colored_polygon([p + Vector2(-a, 0), p + Vector2(0, -a * 0.8), p + Vector2(0, -a * 0.35), p + Vector2(a, -a * 0.35), p + Vector2(a, a * 0.35), p + Vector2(0, a * 0.35), p + Vector2(0, a * 0.8)], c)
		"indr": draw_colored_polygon([p + Vector2(a, 0), p + Vector2(0, -a * 0.8), p + Vector2(0, -a * 0.35), p + Vector2(-a, -a * 0.35), p + Vector2(-a, a * 0.35), p + Vector2(0, a * 0.35), p + Vector2(0, a * 0.8)], c)
		"wiper":
			draw_arc(p + Vector2(0, a), a * 1.7, -PI * 0.78, -PI * 0.22, 16, c, 2.5, true)
			draw_line(p + Vector2(0, a), p + Vector2(a * 0.8, -a * 0.6), c, 2.5)
		"window":
			draw_polyline([p + Vector2(-a, a * 0.7), p + Vector2(-a * 0.5, -a * 0.7), p + Vector2(a, -a * 0.7), p + Vector2(a, a * 0.7), p + Vector2(-a, a * 0.7)], c, 2.5)
			draw_line(p + Vector2(0.2 * a, -a * 0.3), p + Vector2(0.2 * a, a * 0.4), c, 2.5)
		"radio":
			draw_line(p + Vector2(a * 0.35, -a), p + Vector2(a * 0.35, a * 0.5), c, 2.5)
			draw_circle(p + Vector2(0, a * 0.55), a * 0.38, c)
			draw_line(p + Vector2(a * 0.35, -a), p + Vector2(a, -a * 0.6), c, 2.5)
		"reset":
			draw_arc(p, a * 0.85, -PI * 0.35, PI * 1.35, 20, c, 2.5, true)
			draw_colored_polygon([p + Vector2(a * 0.05, -a * 1.05), p + Vector2(a * 0.95, -a * 0.85), p + Vector2(a * 0.35, -a * 0.2)], c)
		"map":
			draw_polyline([p + Vector2(-a, -a * 0.7), p + Vector2(-a * 0.33, -a), p + Vector2(a * 0.33, -a * 0.7), p + Vector2(a, -a), p + Vector2(a, a * 0.7), p + Vector2(a * 0.33, a), p + Vector2(-a * 0.33, a * 0.7), p + Vector2(-a, a), p + Vector2(-a, -a * 0.7)], c, 2.5)
			draw_line(p + Vector2(-a * 0.33, -a), p + Vector2(-a * 0.33, a * 0.7), c, 2.0)
			draw_line(p + Vector2(a * 0.33, -a * 0.7), p + Vector2(a * 0.33, a), c, 2.0)
		"menu": for k in [-0.6, 0.0, 0.6]: draw_line(p + Vector2(-a, a * k), p + Vector2(a, a * k), c, 3.0)
		"horn": draw_colored_polygon([p + Vector2(-a, -a * 0.3), p + Vector2(-a * 0.2, -a * 0.3), p + Vector2(a * 0.6, -a * 0.9), p + Vector2(a * 0.6, a * 0.9), p + Vector2(-a * 0.2, a * 0.3), p + Vector2(-a, a * 0.3)], c)
func _draw() -> void:
	if car == null or photo:
		return
	for n in ["cam", "light", "indl", "indr", "wiper", "window", "radio", "reset", "map", "menu"]:
		var on: bool = {"light": car.lights > 0, "indl": car.ind & 1 > 0, "indr": car.ind & 2 > 0, "wiper": car.wiper, "window": car.window_open, "radio": main.audio.radio}.get(n, false)
		ring(zones[n], on, AMB if n.begins_with("ind") else TEAL)
		icon(n, zones[n][0], zones[n][1], false)
	ring(zones.horn, car.horn, AMB)
	icon("horn", zones.horn[0], zones.horn[1], false)
	if zones.has("steer"):
		var z: Array = zones.steer
		draw_circle(z[0], z[1], Color(INK, 0.25 * alpha))
		draw_arc(z[0], z[1] - 10, 0, TAU, 64, Color(W, 0.6 * alpha), 15.0, true)
		var a := steer * 2.1
		for q in [0.0, PI, PI / 2]:
			var d := Vector2(cos(q + a), sin(q + a))
			draw_line(z[0] + d * 26, z[0] + d * (z[1] - 17), Color(W, 0.6 * alpha), 14.0, true)
		draw_circle(z[0], 32, Color(W, 0.55 * alpha))
		var t := Vector2(cos(-PI / 2 + a), sin(-PI / 2 + a))
		draw_line(z[0] + t * (z[1] - 18), z[0] + t * (z[1] - 2), TEAL, 9.0)
	for n in ["left", "right"]:
		if zones.has(n):
			ring(zones[n], (steer < -0.1) if n == "left" else (steer > 0.1), TEAL)
			icon("indl" if n == "left" else "indr", zones[n][0], zones[n][1], false)
	for n in ["gas", "brake"]:
		var z: Array = zones[n]
		var w := Vector2(74, 150) if n == "gas" else Vector2(112, 92)
		var v := gas if n == "gas" else brk
		var c := TEAL if n == "gas" else Color(0.95, 0.35, 0.28)
		var r := Rect2(z[0] - w * 0.5, w)
		draw_style_box(sb(Color(INK, 0.45 * alpha), Color(W, 0.6 * alpha)), r)
		if v > 0.0:
			draw_style_box(sb(Color(c, 0.55), Color(c, 0.9)), Rect2(r.position + Vector2(0, w.y * (1.0 - v)), Vector2(w.x, w.y * v)))
		for k in 4:
			draw_line(r.position + Vector2(14, w.y * (k + 1) / 5.0), r.position + Vector2(w.x - 14, w.y * (k + 1) / 5.0), Color(W, 0.5 * alpha), 3.0)
	ring(zones.hand, car.hand, Color(1, 0.3, 0.25))
	txt(zones.hand[0] + Vector2(0, 10), "P", 28, W)
	ring(zones.gear, false)
	var gl := "R" if car.gear < 0 else ("N" if car.gear == 0 else ("D" if not car.manual else str(car.gear)))
	txt(zones.gear[0] + Vector2(0, 13), gl, 36, AMB if car.gear < 0 else W)
	for n in ["up", "down"]:
		if zones.has(n):
			ring(zones[n])
			txt(zones[n][0] + Vector2(0, 14), "+" if n == "up" else "−", 40)
	if main.cmode != 1:      # in the cockpit the real gauges are the instruments
		var c := Vector2(size.x * 0.5, size.y - 34)
		draw_style_box(sb(Color(INK, 0.55), Color(W, 0.14)), Rect2(c - Vector2(120, 66), Vector2(240, 88)))
		txt(c + Vector2(-32, 4), fa(int(absf(car.speed) * 3.6 + 0.4)), 56)
		txt(c + Vector2(66, -14), "km/h", 16, Color(W, 0.7), F2)
		txt(c + Vector2(66, 8), ("D" if car.gear > 0 else gl) + fa(maxi(car.gear, 0)) if car.gear > 0 else gl, 18, AMB)
		var rr := clampf(car.rpm / car.sp.red, 0, 1)
		draw_rect(Rect2(c + Vector2(-104, 13), Vector2(208, 4)), Color(W, 0.15))
		draw_rect(Rect2(c + Vector2(-104, 13), Vector2(208 * rr, 4)), TEAL if rr < 0.86 else Color(1, 0.3, 0.2))
	minimap()
	var nm: String = street.get("n", "")
	if nm != "":
		var x := zones.mini[0].x as float
		txt(Vector2(x, 300), nm, 24, W, F, 300)
		txt(Vector2(x, 322), street.get("en", ""), 15, Color(W, 0.75), F2, 300)
	var clk := "%02d:%02d" % [int(main.env.time_h), int(fmod(main.env.time_h, 1.0) * 60)]
	txt(Vector2(zones.mini[0].x, 352), fa(clk), 17, Color(W, 0.8), F2)
	if goal != Vector3.INF and turn_txt != "":
		var b := Rect2(Vector2(size.x * 0.5 - 210, 16), Vector2(290, 74))
		b.position.x = zones.mini[0].x + 150
		draw_style_box(sb(Color(0.02, 0.30, 0.32, 0.85), Color(TEAL, 0.6)), b)
		arrow(b.position + Vector2(40, 37), turn_k)
		txt(b.position + Vector2(178, 33), turn_txt, 21, W, F, 210)
		txt(b.position + Vector2(178, 60), fa(int(turn_d / 10.0) * 10) + " متر", 19, AMB, F, 210)
	if toast_t > 0.0:
		var tw := F.get_string_size(toast, HORIZONTAL_ALIGNMENT_CENTER, -1, 24).x + 50
		draw_style_box(sb(Color(INK, 0.8), Color(TEAL, 0.5)), Rect2(Vector2(size.x * 0.5 - tw * 0.5, 112), Vector2(tw, 48)))
		txt(Vector2(size.x * 0.5, 145), toast, 24, W, F, tw)
	if fps_on:
		draw_string(F2, Vector2(20, size.y - 12), "%d fps  draws %d  prims %dk  scale %.2f  mem %d MB  cars %d" % [Engine.get_frames_per_second(), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000, get_viewport().scaling_3d_scale, OS.get_static_memory_usage() / 1048576, main.traffic.veh.size()], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.7, 1, 0.7))
var _sb := {}
func sb(bg: Color, br: Color) -> StyleBoxFlat:
	var k := [bg, br]
	if _sb.has(k):
		return _sb[k]
	if _sb.size() > 60:
		_sb.clear()
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = br
	s.set_border_width_all(2)
	s.set_corner_radius_all(14)
	s.anti_aliasing = true
	_sb[k] = s
	return s
func arrow(p: Vector2, k: int) -> void:
	if k == 0:
		draw_line(p + Vector2(0, 24), p + Vector2(0, -10), W, 7.0)
		draw_colored_polygon([p + Vector2(0, -28), p + Vector2(16, -8), p + Vector2(-16, -8)], W)
	elif k == 9:
		draw_circle(p, 13, AMB)
	else:
		var s := float(k)
		draw_polyline([p + Vector2(-10 * s, 24), p + Vector2(-10 * s, -6), p + Vector2(8 * s, -6)], W, 7.0)
		draw_colored_polygon([p + Vector2(26 * s, -6), p + Vector2(6 * s, -22), p + Vector2(6 * s, 10)], W)
const RC := [Color(0.98, 0.70, 0.30), Color(0.98, 0.78, 0.42), Color(0.96, 0.72, 0.36), Color(0.95, 0.90, 0.66), Color(0.96, 0.80, 0.45), Color(0.92, 0.92, 0.90), Color(0.95, 0.90, 0.66), Color(0.9, 0.9, 0.9), Color(0.70, 0.72, 0.75), Color(0.70, 0.72, 0.75), Color(0.60, 0.62, 0.65), Color(0.46, 0.48, 0.52)]
func minimap() -> void:
	var z: Array = zones.mini
	var c: Vector2 = z[0]
	var R: float = z[1]
	var sc := R / lerpf(130.0, 300.0, clampf(absf(car.speed) / 25.0, 0, 1))
	var p := car.global_position
	var h := car.global_basis.x
	var an := 0.0 if north_up else -atan2(h.z, h.x) - PI / 2
	draw_circle(c, R + 4, Color(W, 0.6))
	draw_circle(c, R, Color(0.10, 0.13, 0.17, 0.92))
	var g := Vector2i(floori(p.x / 50.0), floori(p.z / 50.0))
	var seen := {}
	var n := ceili(R / sc / 50.0)
	var ca := cos(an)
	var sa := sin(an)
	for i in range(-n, n + 1):
		for j in range(-n, n + 1):
			for w in net.wgrid.get(g + Vector2i(i, j), {}):
				if seen.has(w):
					continue
				seen[w] = true
				var W_: Dictionary = net.g.ways[w]
				poly(W_.p, p, sc, ca, sa, c, R, Color(RC[W_.c], 0.45 if W_.tun else 0.95), maxf(1.5, W_.w * sc * 0.8))
	if route.size() > 1:
		poly(route, p, sc, ca, sa, c, R, Color(0.25, 0.85, 1.0), 5.0)
	if goal != Vector3.INF:
		var d := Vector2(goal.x - p.x, goal.z - p.z) * sc
		d = Vector2(d.x * ca - d.y * sa, d.x * sa + d.y * ca).limit_length(R - 9)
		draw_circle(c + d, 8, AMB)
		draw_circle(c + d, 3.5, INK)
	var ha := an + atan2(h.z, h.x)
	var f := Vector2(cos(ha), sin(ha))
	var r := Vector2(-f.y, f.x)
	draw_colored_polygon([c + f * 13, c - f * 9 + r * 9, c - f * 4, c - f * 9 - r * 9], Color(1, 0.33, 0.2))
	var nn := Vector2(sa, -ca) * (R - 11)
	draw_circle(c + nn, 10, INK)
	draw_string(F, c + nn + Vector2(-9, 5), "ش", HORIZONTAL_ALIGNMENT_CENTER, 18, 14, W)
func poly(P: PackedVector3Array, o: Vector3, sc: float, ca: float, sa: float, c: Vector2, R: float, col: Color, w: float) -> void:
	var run := PackedVector2Array()
	var pr := Vector2.ZERO
	var pin := false
	for k in P.size():
		var d := Vector2(P[k].x - o.x, P[k].z - o.z) * sc
		d = Vector2(d.x * ca - d.y * sa, d.x * sa + d.y * ca)
		var ins := d.length() < R - 1
		if k > 0 and ins != pin:
			var e := d - pr
			var A := e.length_squared()
			var B := 2.0 * pr.dot(e)
			var C := pr.length_squared() - (R - 1) * (R - 1)
			var D := B * B - 4 * A * C
			if D > 0 and A > 0:
				var t := (-B + (sqrt(D) if pin else -sqrt(D))) / (2 * A)
				run.append(c + pr + e * clampf(t, 0, 1))
		if ins:
			run.append(c + d)
		elif run.size() > 1:
			draw_polyline(run, col, w)
			run = PackedVector2Array()
		else:
			run = PackedVector2Array()
		pr = d
		pin = ins
	if run.size() > 1:
		draw_polyline(run, col, w)

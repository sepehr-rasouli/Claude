extends Control
var car: Car
var f: Font = load("res://fonts/Vazirmatn-Bold.ttf")
static func fa(n: Variant) -> String:
	var s := str(n)
	for i in 10:
		s = s.replace(str(i), "۰۱۲۳۴۵۶۷۸۹"[i])
	return s
func dial(c: Vector2, r: float, v: float, mx: float, step: float, lab: String, red := 1e9) -> void:
	draw_circle(c, r, Color(0.02, 0.022, 0.026))
	draw_arc(c, r - 2, 0, TAU, 48, Color(0.35, 0.36, 0.38), 3.0, true)
	var a0 := deg_to_rad(140.0)
	var sw := deg_to_rad(260.0)
	var x := 0.0
	while x <= mx + 0.01:
		var a: float = a0 + sw * x / mx
		var d := Vector2(cos(a), sin(a))
		var c1 := Color(1, 0.25, 0.2) if x >= red else Color(0.92, 0.93, 0.95)
		draw_line(c + d * (r - 6), c + d * (r - 15), c1, 2.5, true)
		draw_string(f, c + d * (r - 27) + Vector2(-14, 5), str(int(x)), HORIZONTAL_ALIGNMENT_CENTER, 28, 13, c1)
		x += step
	draw_string(f, c + Vector2(-30, r * 0.52), lab, HORIZONTAL_ALIGNMENT_CENTER, 60, 12, Color(0.65, 0.67, 0.7))
	var q := a0 + sw * clampf(v / mx, 0, 1.03)
	draw_line(c - Vector2(cos(q), sin(q)) * 10, c + Vector2(cos(q), sin(q)) * (r - 14), Color(1.0, 0.36, 0.12), 4.0, true)
	draw_circle(c, 8, Color(0.1, 0.1, 0.11))
func _draw() -> void:
	if car == null:
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.008, 0.009, 0.011))
	dial(Vector2(356, 98), 90, absf(car.speed) * 3.6, 220, 20, "km/h")
	dial(Vector2(150, 98), 90, car.rpm / 1000.0, 8, 1, "x1000", car.sp.red / 1000.0)
	var c := Vector2(252, 0)
	draw_string(f, Vector2(234, 60), "R" if car.gear < 0 else ("N" if car.gear == 0 else (str(car.gear) if not car.sp.auto or car.manual else "D")), HORIZONTAL_ALIGNMENT_CENTER, 38, 28, Color(0.95, 0.75, 0.3))
	draw_string(f, Vector2(212, 120), "%06d" % int(car.odo / 1000.0 + 84213), HORIZONTAL_ALIGNMENT_CENTER, 82, 14, Color(0.7, 0.85, 0.75))
	for k in [[Vector2(470, 60), car.fuel / 50.0, "F"], [Vector2(36, 60), (car.temp - 40.0) / 80.0, "H"]]:
		draw_rect(Rect2(k[0] - Vector2(5, 26), Vector2(10, 70)), Color(0.12, 0.12, 0.13))
		draw_rect(Rect2(k[0] + Vector2(-5, 44 - 70 * clampf(k[1], 0, 1)), Vector2(10, 70 * clampf(k[1], 0, 1))), Color(0.5, 0.8, 0.6) if k[2] == "F" else Color(0.85, 0.5, 0.3))
		draw_string(f, k[0] + Vector2(-8, 64), k[2], HORIZONTAL_ALIGNMENT_CENTER, 16, 14, Color(0.8, 0.8, 0.8))
	var bl := fmod(Time.get_ticks_msec() / 690.0, 1.0) < 0.5
	for s in [1, 2]:
		if car.ind & s and bl:
			var x := 210.0 if s == 1 else 296.0
			var d := -1.0 if s == 1 else 1.0
			draw_colored_polygon(PackedVector2Array([Vector2(x + 12 * d, 20), Vector2(x - 6 * d, 8), Vector2(x - 6 * d, 32)]), Color(0.2, 0.95, 0.35))
	if car.lights > 0:
		draw_circle(Vector2(252, 84), 6, Color(0.2, 0.9, 0.4) if car.lights == 1 else Color(0.2, 0.5, 1.0))
	if car.hand:
		draw_circle(Vector2(230, 84), 6, Color(1, 0.15, 0.1))
	if car.abs_active:
		draw_circle(Vector2(274, 84), 6, Color(1, 0.7, 0.1))

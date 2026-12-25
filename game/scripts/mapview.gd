class_name MapView extends Control
## Full-screen vector map drawn from our own OSM-derived data. Tap = waypoint, drag/pinch = move/zoom, bilingual search.
signal picked(p: Vector3, n: String)
signal closed
var net: RoadNet
var car: Car
var places: Array
var win: Array
var c := Vector2.ZERO
var z := 0.55
var f: Font = load("res://fonts/Vazirmatn-Bold.ttf")
var t := {}
var moved := 0.0
var edit := LineEdit.new()
var list := ItemList.new()
var route: PackedVector3Array = []
var goal := Vector3.INF
var pinch := 0.0
func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	edit.placeholder_text = "جستجوی خیابان یا مکان  /  Search"
	edit.position = Vector2(24, 20)
	edit.size = Vector2(440, 54)
	edit.add_theme_font_override("font", f)
	edit.add_theme_font_size_override("font_size", 22)
	add_child(edit)
	list.position = Vector2(24, 80)
	list.size = Vector2(440, 330)
	list.visible = false
	list.add_theme_font_override("font", f)
	list.add_theme_font_size_override("font_size", 21)
	add_child(list)
	edit.text_changed.connect(search)
	list.item_selected.connect(func(i): var p: Dictionary = list.get_item_metadata(i); choose(Vector3(p.x, 0, p.z), p.n))
	var b := Button.new()
	b.text = "بازگشت"
	b.add_theme_font_override("font", f)
	b.add_theme_font_size_override("font_size", 22)
	b.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT)
	b.position = Vector2(-150, 20)
	b.size = Vector2(126, 54)
	b.pressed.connect(func(): closed.emit())
	add_child(b)
static func norm(s: String) -> String:
	return s.to_lower().replace("ي", "ی").replace("ك", "ک").replace("\u200c", " ").replace("آ", "ا").replace("خیابان ", "")
func search(q: String) -> void:
	list.clear()
	var k := norm(q.strip_edges())
	if k.length() > 0:
		for p in places:
			if k in norm(p.n) or k in p.en.to_lower():
				var i := list.add_item(p.n + ("   " + p.en if p.en != "" else ""))
				list.set_item_metadata(i, p)
				if i > 24:
					break
	list.visible = list.item_count > 0
func open() -> void:
	visible = true
	c = Vector2(car.global_position.x, car.global_position.z)
	queue_redraw()
func choose(p: Vector3, n: String) -> void:
	goal = p
	list.visible = false
	edit.release_focus()
	picked.emit(p, n)
	c = Vector2(p.x, p.z)
	queue_redraw()
func w2s(p: Vector3) -> Vector2:
	return (Vector2(p.x, p.z) - c) * z + size * 0.5
func _gui_input(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		if e.pressed:
			t[e.index] = e.position
			moved = 0.0 if t.size() == 1 else 99.0
		else:
			if moved < 10.0 and t.size() == 1:
				var w: Vector2 = (e.position - size * 0.5) / z + c
				choose(Vector3(w.x, 0, w.y), "")
			t.erase(e.index)
			pinch = 0.0
	elif e is InputEventScreenDrag:
		t[e.index] = e.position
		moved += e.relative.length()
		if t.size() == 1:
			c -= e.relative / z
		elif t.size() == 2:
			var k := t.keys()
			var d: float = t[k[0]].distance_to(t[k[1]])
			if pinch > 0:
				z = clampf(z * d / pinch, 0.13, 4.0)
		if t.size() == 2:
			var k := t.keys()
			pinch = t[k[0]].distance_to(t[k[1]])
		queue_redraw()
	elif e is InputEventMouseButton and e.pressed and e.button_index in [4, 5]:
		z = clampf(z * (1.15 if e.button_index == 4 else 0.87), 0.13, 4.0)
		queue_redraw()
func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.075, 0.095, 0.125))
	var a := w2s(Vector3(win[0], 0, win[1]))
	var b := w2s(Vector3(win[2], 0, win[3]))
	draw_rect(Rect2(a, b - a), Color(0.115, 0.145, 0.185))
	var lab := {}
	for pass_ in 2:
		for w_ in net.g.ways:
			var w: Dictionary = w_
			if (w.c >= 8) != (pass_ == 0) or (w.c >= 9 and z < 0.32):
				continue
			var P := PackedVector2Array()
			var vis := false
			for q in w.p:
				var s := w2s(q)
				P.append(s)
				vis = vis or (s.x > -50 and s.y > -50 and s.x < size.x + 50 and s.y < size.y + 50)
			if vis and P.size() > 1:
				draw_polyline(P, Color(Hud.RC[w.c], 0.4 if w.tun else 0.95), maxf(1.0, w.w * z * 0.9), z > 1.0)
			if vis and w.n != "" and (w.c < 6 or z > 1.1) and P[0].distance_to(P[-1]) > 60:
				if not lab.has(w.n) or lab[w.n][0] < P[0].distance_to(P[-1]):
					lab[w.n] = [P[0].distance_to(P[-1]), (P[0] + P[-1]) * 0.5]
	if route.size() > 1:
		var R := PackedVector2Array()
		for q in route:
			R.append(w2s(q))
			draw_polyline(R, Color(0.2, 0.8, 1.0), 6.0, true)
	var names := lab.keys()
	names.sort_custom(func(x, y): return lab[x][0] > lab[y][0])      # longest street first; a label never covers another
	var used: Array[Rect2] = [Rect2(w2s(Vector3.ZERO) - Vector2(60, 40), Vector2(120, 55))]
	for n in names:
		var tw: float = f.get_string_size(n, HORIZONTAL_ALIGNMENT_CENTER, -1, 16).x + 10
		var r := Rect2(lab[n][1] - Vector2(tw * 0.5, 18), Vector2(tw, 26))
		if used.any(func(u): return u.intersects(r)):
			continue
		used.append(r)
		draw_string_outline(f, lab[n][1] - Vector2(100, 0), n, HORIZONTAL_ALIGNMENT_CENTER, 200, 16, 6, Color(0.05, 0.07, 0.1))
		draw_string(f, lab[n][1] - Vector2(100, 0), n, HORIZONTAL_ALIGNMENT_CENTER, 200, 16, Color(1, 1, 1, 0.95))
	draw_rect(Rect2(a, b - a), Color(1, 0.55, 0.2), false, 3.0)
	draw_string(f, Vector2(maxf(a.x, 0) + 14, b.y - 12), "پایان محدوده فعلی — مرز نقشه‌ی قابل رانندگی", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(1, 0.65, 0.3))
	var twr := w2s(Vector3.ZERO)
	draw_circle(twr, 9, Color(0.18, 0.72, 0.74))
	draw_string(f, twr + Vector2(-70, -14), "برج آزادی", HORIZONTAL_ALIGNMENT_CENTER, 140, 18, Color(0.5, 0.95, 0.95))
	if goal != Vector3.INF:
		draw_circle(w2s(goal), 11, Color(1, 0.7, 0.22))
		draw_circle(w2s(goal), 5, Color(0.05, 0.05, 0.05))
	var p := w2s(car.global_position)
	var h := car.global_basis.x
	var d := Vector2(h.x, h.z).normalized()
	var r := Vector2(-d.y, d.x)
	draw_colored_polygon([p + d * 18, p - d * 12 + r * 12, p - d * 5, p - d * 12 - r * 12], Color(1, 0.33, 0.2))
	draw_string(f, Vector2(size.x - 330, size.y - 16), "© OpenStreetMap contributors (ODbL)", HORIZONTAL_ALIGNMENT_RIGHT, 310, 14, Color(1, 1, 1, 0.75))

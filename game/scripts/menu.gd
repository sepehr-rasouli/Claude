extends Control
## Pause menu: vehicle, time/weather, graphics, controls, credits.
var main: Node
var f: Font = load("res://fonts/Vazirmatn-Medium.ttf")
var box: VBoxContainer
func close() -> void:
	main.menu = null
	main.apply_settings()
	main.hud.visible = true
	get_tree().paused = false
	main.save()
	queue_free()
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	var th := Theme.new()
	th.default_font = f
	th.default_font_size = 22
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.13, 0.17, 0.21)
	s.set_corner_radius_all(10)
	s.set_content_margin_all(12)
	th.set_stylebox("normal", "Button", s)
	var s2 := s.duplicate()
	s2.bg_color = Color(0.10, 0.45, 0.47)
	th.set_stylebox("pressed", "Button", s2)
	th.set_stylebox("hover", "Button", s)
	th.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	theme = th
	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.045, 0.06, 0.93)
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(bg)
	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	for k in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + k, 30)
	add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	m.add_child(v)
	var top := HBoxContainer.new()
	v.add_child(top)
	var bk := btn("ادامه رانندگی", close)
	bk.custom_minimum_size = Vector2(230, 62)
	top.add_child(bk)
	var t := Label.new()
	t.text = "تهران‌گردی"
	t.add_theme_font_size_override("font_size", 38)
	t.size_flags_horizontal = SIZE_EXPAND_FILL
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	top.add_child(t)
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	box = VBoxContainer.new()
	box.size_flags_horizontal = SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 16)
	sc.add_child(box)
	var S: Dictionary = main.S
	var cars := []
	for k in Car.SPEC:
		cars.append([Car.SPEC[k].fa, k])
	row("خودرو", cars, func(): return main.garage, func(x): main.swap(x))
	var sp := []
	for q in main.idx.spots:
		sp.append([q[0], q])
	row("شروع از", sp, func(): return null, func(q): main.travel(Vector3(q[1], 0, q[2]), Vector3(q[3], 0, q[4])); close())
	row("رنگ", [["سفید", Color(0.80, 0.80, 0.78)], ["نقره‌ای", Color(0.46, 0.47, 0.49)], ["مشکی", Color(0.03, 0.03, 0.035)], ["آلبالویی", Color(0.30, 0.03, 0.04)], ["سرمه‌ای", Color(0.05, 0.10, 0.24)], ["تاکسی زرد", Color(0.86, 0.60, 0.04)]], func(): return main.car.paint, func(x): main.car.paint = x; main.car.refresh_paint())
	row("ساعت", [["سپیده", 6.2], ["صبح", 8.5], ["ظهر", 12.5], ["عصر", 16.7], ["غروب", 17.6], ["شب", 20.5]], func(): return null, func(x): main.env.time_h = x)
	row("گذر زمان", [["ایستا", 0.0], ["واقعی", 1.0], ["۶۰ برابر", 60.0], ["۲۰۰ برابر", 200.0]], func(): return S.ts, func(x): S.ts = x)
	row("هوا", [["صاف", 0], ["آلودگی", 1], ["ابری", 2], ["باران", 3], ["برف", 4]], func(): return main.env.weather, func(x): main.env.weather = x)
	row("فصل", [["بهار", 110], ["تابستان", 200], ["پاییز", 310], ["زمستان", 20]], func(): return null, func(x): main.env.day = x)
	var qs := []
	for i in main.Q.size():
		qs.append([main.Q[i].n, i])
	row("کیفیت تصویر", qs, func(): return S.q, func(x): main.preset(x))
	row("فرمان", [["فرمان لمسی", 0], ["دکمه‌ها", 1], ["شیب گوشی", 2]], func(): return S.mode, func(x): S.mode = x; calibrate())
	row("حساسیت فرمان", [["کم", 0.7], ["عادی", 1.0], ["زیاد", 1.35]], func(): return S.sens, func(x): S.sens = x)
	row("چیدمان", [["راست‌دست", false], ["چپ‌دست", true]], func(): return S.lefty, func(x): S.lefty = x)
	row("گیربکس", [["خودکار", false], ["دستی", true]], func(): return S.manual, func(x): S.manual = x)
	for k in [["ABS", "abs"], ["کنترل کشش", "tcs"], ["کمک فرمان در سرعت", "assist"], ["آینه", "mirror"], ["نمایش کارایی", "fps"], ["نقشه رو به شمال", "north"]]:
		row(k[0], [["روشن", true], ["خاموش", false]], func(): return S[k[1]], func(x): S[k[1]] = x)
	row("ترافیک", [["خلوت", 0.4], ["عادی", 1.0], ["سنگین", 1.6]], func(): return S.traffic, func(x): S.traffic = x)
	row("صدا", [["قطع", 0.0], ["نیم", 0.45], ["کامل", 0.9]], func(): return S.vol, func(x): S.vol = x)
	var h := HBoxContainer.new()
	box.add_child(h)
	h.add_child(btn("حالت عکاسی", func(): close(); main.toggle_photo()))
	h.add_child(btn("کالیبره شیب", calibrate))
	var c := Label.new()
	c.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	c.add_theme_font_size_override("font_size", 15)
	c.text = FileAccess.get_file_as_string("res://CREDITS.txt")
	box.add_child(c)
func calibrate() -> void:
	var g := Input.get_gravity()
	main.hud.tilt0 = atan2(g.x, maxf(absf(g.y), 0.01)) if g.length() > 1.0 else 0.0
func btn(t: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = t
	b.custom_minimum_size = Vector2(120, 54)
	b.pressed.connect(cb)
	return b
func row(n: String, opts: Array, get_: Callable, set_: Callable) -> void:
	var h := HFlowContainer.new()
	h.layout_direction = Control.LAYOUT_DIRECTION_RTL
	h.add_theme_constant_override("h_separation", 10)
	var l := Label.new()
	l.text = n
	l.custom_minimum_size = Vector2(220, 50)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(l)
	var bs := []
	var cur: Variant = get_.call()
	for o in opts:
		var b := btn(o[0], func(): pass)
		b.toggle_mode = true
		b.button_pressed = cur != null and typeof(cur) == typeof(o[1]) and cur == o[1] or (cur is float and o[1] is int and int(cur) == o[1])
		h.add_child(b)
		bs.append(b)
		b.pressed.connect(func(): set_.call(o[1]); for q in bs: q.set_pressed_no_signal(q == b))
	box.add_child(h)

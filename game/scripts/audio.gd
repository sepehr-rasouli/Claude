class_name GameAudio extends Node
## Mixes synthesised loops. "World" bus is low-passed by the closed cabin and opened by the window; tunnels add reverb.
var car: Car
var P := {}
var traffic: Traffic
var env: Env
var inside := false
var radio := false
var tick_t := 0.0
var eng := []
var tv := []
var lpf := AudioEffectLowPassFilter.new()
var rev := AudioEffectReverb.new()
var vol := 1.0
var last_ind := false
var crash_cd := 0.0
var wc := 0.0
func mk(n: String, bus: String, auto := true) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = load("res://audio/" + n)
	p.bus = bus
	p.volume_db = -80.0
	add_child(p)
	if auto:
		p.play()
	return p
func _ready() -> void:
	name = "Audio"
	for b in ["World", "Cabin"]:
		AudioServer.add_bus()
		var i := AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, b)
		AudioServer.set_bus_send(i, "Master")
	rev.room_size = 0.75
	rev.wet = 0.0
	rev.dry = 1.0
	rev.damping = 0.35
	lpf.cutoff_hz = 20000
	var w := AudioServer.get_bus_index("World")
	AudioServer.add_bus_effect(w, rev)
	AudioServer.add_bus_effect(w, lpf)
	for k in ["tyre", "wind", "rain", "skid", "city"]:
		P[k] = mk(k + ".wav", "World")
	for k in ["tick", "crash", "wiper"]:
		P[k] = mk(k + ".wav", "Cabin", false)
	P.horn = mk("horn0.wav", "World", false)
	P.radio = mk("radio.ogg", "Cabin", false)
	for i in 5:
		var a := AudioStreamPlayer3D.new()
		a.stream = load("res://audio/eng%d_1.wav" % (i % 3))
		a.bus = "World"
		a.unit_size = 5.0
		a.max_distance = 90.0
		a.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_IDLE_STEP
		add_child(a)
		a.play()
		tv.append(a)
	var h := AudioStreamPlayer3D.new()
	h.stream = load("res://audio/horn1.wav")
	h.bus = "World"
	h.unit_size = 9.0
	add_child(h)
	P.th = h
func set_car(c: Car) -> void:
	car = c
	for e in eng:
		e.queue_free()
	eng.clear()
	for i in 4:
		eng.append(mk("eng%d_%d.wav" % [c.sp.snd, i], "World"))
static func db(x: float) -> float:
	return linear_to_db(maxf(x, 0.0001))
func _process(dt: float) -> void:
	if car == null:
		return
	AudioServer.set_bus_volume_db(0, db(vol))
	var v := absf(car.speed)
	var closed := inside and not car.window_open
	var tun := 1.0 if car.in_tunnel else 0.0
	lpf.cutoff_hz = lerpf(lpf.cutoff_hz, 950.0 if closed else (7500.0 if inside else 19000.0), 1.0 - exp(-dt * 7.0))
	rev.wet = lerpf(rev.wet, 0.42 * tun * (0.5 if closed else 1.0), dt * 3.0)
	var base := [900.0, 2000.0, 3500.0, 5200.0]
	var on := 1.0 if car.engine_on else 0.0
	for i in 4:
		var g := 0.0
		var r := car.rpm
		if i == 0:
			g = 1.0 - smoothstep(base[0], base[1], r)
		elif i == 3:
			g = smoothstep(base[2], base[3], r)
		else:
			g = smoothstep(base[i - 1], base[i], r) * (1.0 - smoothstep(base[i], base[i + 1], r))
		eng[i].pitch_scale = clampf(r / base[i], 0.4, 2.4)
		eng[i].volume_db = db(sqrt(g) * on * (0.20 + 0.42 * car.load_f + 0.16 * r / 6000.0) * (0.75 if closed else 0.85))
	P.tyre.volume_db = db(clampf(v / 30.0, 0, 1) * 0.55 * (1.3 if car.surf_wet > 0.4 else 1.0))
	P.tyre.pitch_scale = 0.65 + v / 40.0
	P.wind.volume_db = db(pow(clampf(v / 45.0, 0, 1), 2.0) * (0.95 if car.window_open or not inside else 0.6))
	P.wind.pitch_scale = 0.8 + v / 80.0
	P.rain.volume_db = db(env.rain * (0.55 if env.weather == 3 else 0.0) * (1.0 - tun))
	P.skid.volume_db = db(clampf(car.slip_max * 0.9, 0, 1) * 0.6 * (0.35 if car.surf_wet > 0.4 else 1.0))
	P.skid.pitch_scale = 0.9 + minf(car.slip_max, 1.0) * 0.2
	P.city.volume_db = db(0.30 * traffic.density * (1.0 - tun))
	if car.horn and not P.horn.playing:
		P.horn.play()
	P.horn.volume_db = -6.0
	if not car.horn and P.horn.playing:
		P.horn.stop()
	var bl := car.ind > 0 and fmod(Time.get_ticks_msec() / 690.0, 1.0) < 0.5
	if bl != last_ind:
		last_ind = bl
		P.tick.volume_db = -10.0
		P.tick.pitch_scale = 1.0 if bl else 0.86
		P.tick.play()
	crash_cd -= dt
	if car.impact > 2.5 and crash_cd < 0:
		P.crash.volume_db = db(clampf(car.impact / 14.0, 0.15, 1.0))
		P.crash.pitch_scale = randf_range(0.85, 1.1)
		P.crash.play()
		crash_cd = 0.5
	if car.wiper:
		wc -= dt
		if wc <= 0.0:
			wc = 0.95
			P.wiper.volume_db = -14.0
			P.wiper.play()
	if radio != P.radio.playing:
		_radio()
		P.radio.volume_db = -9.0
	for i in tv.size():
		if i < traffic.near.size():
			var q: Traffic.V = traffic.near[i]
			tv[i].global_position = q.pos.origin
			tv[i].pitch_scale = 0.5 + q.v / 15.0 * 0.6 + q.seed * 0.15
			tv[i].volume_db = db(0.16 + q.v * 0.02)
		else:
			tv[i].volume_db = -80.0
	if traffic.horn_req != Vector3.INF and not P.th.playing:
		P.th.global_position = traffic.horn_req
		P.th.pitch_scale = randf_range(0.9, 1.15)
		P.th.play()
		get_tree().create_timer(randf_range(0.15, 0.6)).timeout.connect(P.th.stop)
func _radio() -> void:
	if radio:
		P.radio.play()
	else:
		P.radio.stop()

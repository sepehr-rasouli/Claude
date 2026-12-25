extends Node3D
## Boots the district, owns cameras, guidance, pedestrians, quality presets and saving.
var env := Env.new()
var world: World
var net: RoadNet
var traffic := Traffic.new()
var car: Car
var audio := GameAudio.new()
var hud := Hud.new()
var map: MapView
var ui := CanvasLayer.new()
var cam := Camera3D.new()
var cmode := 0
var cpos := Vector3.ZERO
var cyaw := 0.0
var idx: Dictionary
var menu: Control
var loading: Control
var started := false
var S := {"q": 1, "mode": 0, "lefty": false, "sens": 1.0, "abs": true, "tcs": true, "assist": true, "manual": false, "ts": 60.0, "traffic": 1.0, "vol": 0.9, "fps": false, "north": false, "mirror": true}
var garage := "sedan_l"
var route_e := PackedInt32Array()
var route_p := PackedVector3Array()
var nav_t := 0.0
var goal := Vector3.INF
var lampl := []
var ped := []
var pedm := []
var mirror: SubViewport
var mcam := Camera3D.new()
var mq: MeshInstance3D
var ad_t := 0.0
var ad_scale := 1.0
var sv_t := 0.0
var frame_i := 0
var headless_opts := {}
var pcam_v := Vector2.ZERO
var bench := []
var streets := 0
var turning := false
var warned := -1
var returns := 0
var auto_l := false
const Q := [{"n": "پایین", "s": 0.60, "sh": 0, "aa": 0, "r": 300.0, "lod": 0.6, "cars": 22, "ped": 10, "glow": false}, {"n": "متوسط", "s": 0.75, "sh": 2048, "aa": 1, "r": 360.0, "lod": 0.85, "cars": 34, "ped": 22, "glow": true}, {"n": "بالا", "s": 0.90, "sh": 3072, "aa": 1, "r": 420.0, "lod": 1.0, "cars": 44, "ped": 34, "glow": true}, {"n": "فوق‌العاده", "s": 1.0, "sh": 4096, "aa": 2, "r": 480.0, "lod": 1.25, "cars": 56, "ped": 44, "glow": true}, {"n": "آزمایشی", "s": 1.0, "sh": 6144, "aa": 2, "r": 640.0, "lod": 1.8, "cars": 70, "ped": 60, "glow": true}]
const START := Vector3(431.0, 0.0, 20.0)
func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=")
		headless_opts[kv[0].trim_prefix("--")] = kv[1] if kv.size() > 1 else "1"
	get_tree().set_auto_accept_quit(false)
	get_tree().set_quit_on_go_back(false)
	add_child(ui)
	loading = preload("res://scripts/loading.gd").new()
	ui.add_child(loading)
	await get_tree().process_frame
	await get_tree().process_frame
	var t := Time.get_ticks_msec()
	var d := load_save()
	env.skyline = load("res://materials/skyline.tres")
	add_child(env)
	world = World.new()
	idx = world.idx
	add_child(world)
	loading.p = 0.35
	await get_tree().process_frame
	net = RoadNet.new()
	add_child(traffic)
	traffic.setup(net, idx.vehicles)
	loading.p = 0.6
	await get_tree().process_frame
	add_child(cam)
	cam.near = 0.08
	cam.far = 62000.0
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cam.current = true
	car = Car.new()
	add_child(car)
	car.setup(garage, idx.vehicles)
	traffic.player = car
	audio.traffic = traffic
	audio.env = env
	add_child(audio)
	audio.set_car(car)
	hud.car = car
	hud.net = net
	hud.main = self
	ui.add_child(hud)
	hud.action.connect(act)
	map = MapView.new()
	map.net = net
	map.car = car
	map.places = idx.places
	map.win = idx.win
	map.visible = false
	ui.add_child(map)
	map.picked.connect(func(p: Vector3, n: String): set_goal(p, n))
	map.closed.connect(close_map)
	map.process_mode = Node.PROCESS_MODE_ALWAYS
	loading.process_mode = Node.PROCESS_MODE_ALWAYS
	hud.visible = false
	for i in 6:
		var l := SpotLight3D.new()
		l.spot_range = 24.0
		l.spot_angle = 66.0
		l.light_energy = 2.0
		l.light_color = Color(1.0, 0.76, 0.48)
		l.rotation.x = -PI / 2
		l.spot_attenuation = 1.1
		l.visible = false
		add_child(l)
		lampl.append(l)
	mirror = SubViewport.new()
	mirror.size = Vector2i(384, 116)
	mirror.render_target_update_mode = SubViewport.UPDATE_DISABLED
	mirror.scaling_3d_scale = 0.9
	add_child(mirror)
	mirror.add_child(mcam)
	mcam.fov = 24.0
	mcam.near = 0.3
	mcam.far = 400.0
	mk_mirror()
	walls()
	peds()
	var at := Vector3(d.get("x", START.x), d.get("y", 0.0), d.get("z", START.z))
	var yaw: float = d.get("yaw", 0.0)
	if not d.has("x"):
		var q := net.nearest(START, 80.0, Vector3.LEFT)
		at = q.p
		yaw = atan2(-q.dir.z, q.dir.x)
	world.update(at, Vector3.ZERO, true)
	while world.pending.size() > 0:
		world.update(at, Vector3.ZERO, true)
		loading.p = minf(0.98, loading.p + 0.02)
		await get_tree().process_frame
	world.refresh(at, true)
	await get_tree().physics_frame
	await get_tree().physics_frame
	at.y = d.y if d.has("x") else ground(at)
	car.place(at, yaw)
	cyaw = yaw
	cpos = at + Vector3.UP * 3
	preset(int(S.q))
	apply_settings()
	if d.has("goal"):
		set_goal(Vector3(d.goal[0], 0, d.goal[1]), "")
	for i in int(traffic.cap * 6):
		if traffic.veh.size() >= traffic.cap:
			break
	for i in 700:
		if traffic.veh.size() < int(traffic.cap * 0.8):
			traffic.spawn(null, at, true)
	print("LOAD_MS ", Time.get_ticks_msec() - t)
	loading.queue_free()
	hud.visible = true
	started = true
	hud.say("به تهران‌گردی خوش آمدید", 4.0)
func ground(p: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 5.0, p + Vector3.DOWN * 30.0, 1)
	q.hit_back_faces = true
	var h := get_world_3d().direct_space_state.intersect_ray(q)
	return h.position.y if h else p.y
func walls() -> void:
	var b := StaticBody3D.new()
	b.collision_layer = 1
	add_child(b)
	var w: Array = idx.win
	for k in [[Vector3(w[0], 0, 0), Vector3(2, 80, 4000)], [Vector3(w[2], 0, 0), Vector3(2, 80, 4000)], [Vector3((w[0] + w[2]) * 0.5, 0, w[1]), Vector3(w[2] - w[0] + 40.0, 80, 2)], [Vector3((w[0] + w[2]) * 0.5, 0, w[3]), Vector3(w[2] - w[0] + 40.0, 80, 2)]]:
		var c := CollisionShape3D.new()
		var s := BoxShape3D.new()
		s.size = k[1]
		c.shape = s
		c.position = k[0]
		b.add_child(c)
func mk_mirror() -> void:
	if mq:
		mq.queue_free()
	mq = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.215, 0.056)
	mq.mesh = q
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture = mirror.get_texture()
	m.uv1_scale = Vector3(-1, 1, 1)
	m.uv1_offset = Vector3(1, 0, 0)
	m.albedo_color = Color(0.86, 0.88, 0.9)
	mq.material_override = m
	mq.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var a := Car.v3(car.geo.anchors.mirror)
	mq.position = a + Vector3(-0.016, 0, 0)
	mq.rotation = Vector3(0, -PI / 2 - 0.22, 0)
	car.add_child(mq)
	mq.visible = false
func preset(i: int) -> void:
	S.q = i
	var q: Dictionary = Q[i]
	var v := get_viewport()
	ad_scale = q.s
	v.scaling_3d_scale = q.s
	v.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][q.aa]
	v.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if q.aa == 0 else Viewport.SCREEN_SPACE_AA_DISABLED
	env.sun.shadow_enabled = q.sh > 0
	if q.sh > 0:
		RenderingServer.directional_shadow_atlas_set_size(q.sh, true)
	env.e.glow_enabled = q.glow
	world.radius = q.r
	world.lod = q.lod
	world.apply_lod()
	traffic.cap = q.cars
	world.refresh(car.global_position, true)
func apply_settings() -> void:
	hud.mode = S.mode
	hud.lefty = S.lefty
	hud.sens = S.sens
	hud.fps_on = S.fps
	hud.north_up = S.north
	car.abs_on = S.abs
	car.tcs_on = S.tcs
	car.assist = S.assist
	car.manual = S.manual
	env.time_scale = S.ts
	audio.vol = S.vol
func set_goal(p: Vector3, n: String) -> void:
	goal = p
	hud.goal = p
	reroute()
	hud.say("مقصد تعیین شد" + (": " + n if n != "" else ""))
func reroute() -> bool:
	route_e = PackedInt32Array()
	route_p = PackedVector3Array()
	if goal != Vector3.INF:
		var q := net.nearest(car.global_position, 40.0, car.global_basis.x)
		if not q.is_empty():
			var to: Array = net.edges_near(goal)
			if to.has(q.edge) and net.along(q.edge, goal) > net.along(q.edge, q.p) + 5.0:      # already on the right street, destination ahead
				route_e = PackedInt32Array([q.edge])
			else:
				route_e = net.route(q.edge, to)
			for e in route_e:
				route_p.append_array(net.edge_points(e))
	hud.route = route_p
	map.route = route_p
	map.goal = goal
	return route_e.size() > 0
func guide() -> void:
	if goal == Vector3.INF:
		hud.turn_txt = ""
		return
	var p := car.global_position
	if Vector2(p.x - goal.x, p.z - goal.z).length() < 28.0:
		hud.say("به مقصد رسیدید")
		goal = Vector3.INF
		hud.goal = goal
		route_p = []
		hud.route = route_p
		hud.turn_txt = ""
		return
	var q := net.nearest(p, 30.0, car.global_basis.x)
	if q.is_empty():
		return
	var k := route_e.find(q.edge)
	if k < 0:
		if reroute():
			hud.say("مسیر جدید محاسبه شد", 2.0)
		else:
			hud.turn_txt = "مسیری یافت نشد"
			return
	k = maxi(k, 0)
	hud.turn_d = net.length[q.lane] - q.s
	hud.turn_k = 9
	hud.turn_txt = "مقصد"
	for i in range(k, route_e.size() - 1):
		var a := net.edge_points(route_e[i])
		var b := net.edge_points(route_e[i + 1])
		var u := (a[-1] - a[-2]).normalized()
		var w := (b[1] - b[0]).normalized()
		var an := atan2(u.x * w.z - u.z * w.x, u.dot(w))
		var n: String = net.g.ways[net.g.way[route_e[i + 1]]].n
		if absf(an) > 0.5:
			hud.turn_k = 1 if an > 0 else -1
			hud.turn_txt = n if n != "" else ("به راست" if an > 0 else "به چپ")
			break
		if i < route_e.size() - 2:
			hud.turn_d += net.g.elen[route_e[i + 1]]
	hud.route = route_p
	map.route = route_p
## The finished area ends mid-street in places. Warn early, then hand the driver to the matching inbound carriageway.
func edge_guard() -> void:
	if turning:
		return
	var p := car.global_position
	if not net.border_near(p, 150.0):
		warned = -1
		return
	var q := net.nearest(p, 14.0, car.global_basis.x)
	if q.is_empty() or not net.ret.has(q.edge):
		return
	var left: float = net.length[q.lane] - q.s
	if left < 130.0 and warned != q.edge:
		warned = q.edge
		hud.say("پایان محدوده در " + Hud.fa(int(left / 10.0) * 10) + " متر — دور زدن خودکار", 4.0)
	if left < maxf(14.0, 9.0 + car.speed * 0.9) and car.speed > 0.3:
		turning = true
		var f: int = net.ret[q.edge][0][1]
		var at := route_e.find(q.edge)      # re-enter where the guidance wants us, otherwise at the closest way back
		if at >= 0 and at < route_e.size() - 1:
			for r in net.ret[q.edge]:
				if r[1] == route_e[at + 1]:
					f = r[1]
		var l: int = net.g.first[f] + net.g.nl[f] - 1
		var along := 11.0      # clear of the barriers that stand 4 m inside the border, even where the first edge is short
		while along > net.length[l] and net.nx(l).size() > 0:
			along -= net.length[l]
			l = net.nx(l)[0]
		var t := net.at(l, along)
		world.update(t.origin, Vector3.ZERO, true)
		var v := minf(car.speed, 8.0)
		await get_tree().physics_frame
		car.place(t.origin, atan2(-t.basis.x.z, t.basis.x.x))
		car.linear_velocity = t.basis.x * v
		cyaw = atan2(-t.basis.x.z, t.basis.x.x)
		returns += 1
		turning = false
		hud.say("به داخل محدوده بازگشتید", 2.0)
func act(n: String) -> void:
	match n:
		"cam":
			cmode = (cmode + 1) % 4
			hud.look = Vector2.ZERO
		"light": car.lights = (car.lights + 1) % 3
		"indl": car.ind = 0 if car.ind == 1 else 1
		"indr": car.ind = 0 if car.ind == 2 else 2
		"wiper": car.wiper = not car.wiper
		"window":
			car.window_open = not car.window_open
			hud.say("شیشه پایین" if car.window_open else "شیشه بالا", 1.2)
		"radio": audio.radio = not audio.radio
		"hand": car.hand = not car.hand
		"gear":
			if absf(car.speed) < 2.5:
				car.gear = -1 if car.gear > 0 else 1
			else:
				hud.say("ابتدا توقف کنید", 1.2)
		"up": car.shift(1)
		"down": car.shift(-1)
		"reset": reset()
		"map", "mini":
			map.open()
			hud.visible = false
			get_tree().paused = true
		"menu": open_menu()
		"photo_off":
			hud.photo = false
			cmode = 0
			get_tree().paused = false
func close_map() -> void:
	map.visible = false
	hud.visible = true
	get_tree().paused = false
func reset() -> void:
	var q := net.nearest(car.global_position, 120.0, car.global_basis.x)
	if q.is_empty():
		q = net.nearest(START, 80.0)
	var p: Vector3 = q.p
	world.update(p, Vector3.ZERO, true)
	await get_tree().physics_frame
	car.place(p, atan2(-q.dir.z, q.dir.x))
	car.damage = 0.0
	car.engine_on = true
	if car.fuel < 5.0:
		car.fuel = 40.0
	hud.say("خودرو به خیابان بازگشت", 1.6)
## Start again at a well-known place. The world loads around it before the car is put down.
func travel(p: Vector3, dir: Vector3) -> void:
	var q := net.nearest(p, 120.0, dir)
	if q.is_empty():
		return
	world.update(q.p, Vector3.ZERO, true)
	world.refresh(q.p, true)
	traffic.veh.clear()
	car.place(q.p, atan2(-q.dir.z, q.dir.x))
	cyaw = atan2(-q.dir.z, q.dir.x)
	if goal != Vector3.INF:
		reroute()
func swap(k: String) -> void:
	var t := car.global_transform
	garage = k
	car.setup(k, idx.vehicles)
	car.place(t.origin, t.basis.get_euler().y)
	audio.set_car(car)
	mk_mirror()
	apply_settings()
func open_menu() -> void:
	if menu:
		return
	menu = preload("res://scripts/menu.gd").new()
	menu.main = self
	ui.add_child(menu)
	hud.visible = false
	get_tree().paused = true
func toggle_photo() -> void:
	hud.photo = true
	cmode = 4
	hud.say("")
func peds() -> void:
	for i in 6:
		var m := MultiMesh.new()
		m.transform_format = MultiMesh.TRANSFORM_3D
		m.use_custom_data = true
		m.use_colors = true
		m.mesh = load("res://world/lib/person_%d.res" % i)
		m.instance_count = 14
		m.visible_instance_count = 0
		var n := MultiMeshInstance3D.new()
		n.multimesh = m
		n.custom_aabb = AABB(Vector3(-9000, -200, -9000), Vector3(18000, 500, 18000))
		n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		var mt: ShaderMaterial = load("res://materials/vehicle.tres").duplicate()
		mt.set_shader_parameter("walk", 1.0)
		n.material_override = mt
		add_child(n)
		pedm.append(m)
func step_peds(dt: float) -> void:
	var p := car.global_position
	var want: int = int(Q[S.q].ped * clampf(traffic.density + 0.15, 0.15, 1.0))
	var cnt := [0, 0, 0, 0, 0, 0]
	for t in 4:
		if ped.size() >= want:
			break
		var c := Vector2i(floori(p.x / 50.0) + randi_range(-3, 3), floori(p.z / 50.0) + randi_range(-3, 3))
		var ws: Dictionary = net.wgrid.get(c, {})
		if ws.is_empty():
			continue
		var w: Dictionary = net.g.ways[ws.keys()[randi() % ws.size()]]
		if w.tun or w.c in [0, 2, 11] or w.p.size() < 3:
			continue
		var s: float = randf() * (w.p.size() - 1)
		var q: Vector3 = w.p[int(s)]
		if q.distance_to(p) < 45.0 and cam.is_position_in_frustum(q):
			continue
		ped.append({"w": w, "s": s, "d": 1 if randf() < 0.5 else -1, "side": 1 if randf() < 0.5 else -1, "v": randf_range(0.95, 1.55), "k": randi() % 6, "o": randf_range(1.2, 2.2), "r": randf(), "p": q})
	for i in range(ped.size() - 1, -1, -1):
		var a: Dictionary = ped[i]
		var P: PackedVector3Array = a.w.p
		var j := clampi(int(a.s), 0, P.size() - 2)
		var seg := P[j + 1] - P[j]
		a.s += a.d * a.v * dt / maxf(seg.length(), 0.5)
		if a.s < 0.0 or a.s >= P.size() - 1:
			a.d = -a.d
			a.s = clampf(a.s, 0.0, P.size() - 1.001)
		var f := seg.normalized()
		var r := f.cross(Vector3.UP).normalized()
		a.p = P[j] + seg * (a.s - j) + r * a.side * (a.w.w * 0.5 + a.o) + Vector3.UP * 0.16
		if a.p.distance_to(p) > 190.0:
			ped.remove_at(i)
			continue
		var h: Vector3 = f * a.d
		var n: int = cnt[a.k]
		if n < 14:
			var sd := h.cross(Vector3.UP).normalized()
			pedm[a.k].set_instance_transform(n, Transform3D(Basis(h, sd.cross(h), sd), a.p))
			pedm[a.k].set_instance_color(n, Color.WHITE)
			pedm[a.k].set_instance_custom_data(n, Color(a.v, 0, 0, a.r))
			cnt[a.k] = n + 1
	for i in 6:
		pedm[i].visible_instance_count = cnt[i]
func _process(dt: float) -> void:
	if not started:
		return
	frame_i += 1
	hud.read(dt)
	var autop: bool = headless_opts.has("auto")
	if not autop:
		car.throttle = hud.gas
		car.brake = hud.brk
		car.steer_in = hud.steer
		car.horn = hud.horn
	if not autop and hud.gas > 0.1 and car.hand and car.speed < 1.0:
		car.hand = false
	var p := car.global_position
	world.update(p, car.linear_velocity)
	world.refresh(cam.global_position)
	autosave_t += dt
	if autosave_t > 10.0 and car.W.all(func(w): return w.on):      # Android may end the app without a pause event
		autosave_t = 0.0
		save()
	traffic.density = traffic.hour_density(env.time_h, env.day) * S.traffic
	traffic.lights_on = env.night > 0.3 or env.weather >= 3
	car.surf_wet = maxf(env.wet, env.snow * 1.25)
	traffic.step(minf(dt, 0.1), cam)
	step_peds(minf(dt, 0.1))
	if not world.ready_near and car.linear_velocity.length() > 1.0:
		car.linear_velocity *= 0.9
	if p.y < -40.0 or p.x < net.win[0] - 60.0 or p.x > net.win[2] + 60.0 or p.z < net.win[1] - 60.0 or p.z > net.win[3] + 60.0:
		reset()
	var dark: bool = env.night > 0.3 or car.in_tunnel or env.weather >= 3
	if dark != auto_l:      # automatic headlights; the button still overrides
		auto_l = dark
		car.lights = 1 if dark else 0
	car.glare = lerpf(0.12, 1.0, 1.0 if car.in_tunnel else env.night)
	nav_t -= dt
	if warned >= 0:
		edge_guard()
	if nav_t <= 0.0:
		nav_t = 0.4
		guide()
		edge_guard()
		hud.street = net.way_near(p)
		car.in_tunnel = hud.street.get("tun", false)
		lamps()
	camera(dt)
	car.gmat.set_shader_parameter("inside", 1.0 if cmode == 1 else 0.0)
	car.gmat.set_shader_parameter("rain", env.rain if not car.in_tunnel else 0.0)
	car.gmat.set_shader_parameter("wiper", 1.0 if car.wiper else -1.0)
	car.gmat.set_shader_parameter("fog_g", 0.35 * env.snow if not car.window_open else 0.0)
	audio.inside = cmode == 1
	car.cabin.visible = cmode in [0, 1, 4]
	car.gauges.render_target_update_mode = SubViewport.UPDATE_ONCE if cmode == 1 and frame_i % 2 == 0 else SubViewport.UPDATE_DISABLED
	if cmode == 1:
		car.gauges.get_child(0).queue_redraw()
	var mir: bool = cmode == 1 and S.mirror and S.q > 0
	mq.visible = mir
	if mir:
		var x := car.get_global_transform_interpolated()
		mcam.global_transform = x * Transform3D(Basis(Vector3.UP, PI / 2), Vector3(-car.geo.L * 0.36, car.geo.H - 0.2, 0))
		mirror.render_target_update_mode = SubViewport.UPDATE_ONCE if frame_i % 2 == 1 else SubViewport.UPDATE_DISABLED
	adapt(dt)
	sv_t += dt
	if sv_t > 20.0:
		sv_t = 0.0
		save()
func adapt(dt: float) -> void:      # adaptive resolution / thermal guard: only the 3D scale moves, never the physics rate
	ad_t += dt
	if ad_t < 1.0:
		return
	ad_t = 0.0
	var f := Engine.get_frames_per_second()
	var q: float = Q[S.q].s
	var tgt := 30.0
	if f < tgt - 2.0:
		ad_scale = maxf(0.5, ad_scale - 0.05)
	elif f > tgt * 1.6:
		ad_scale = minf(q, ad_scale + 0.025)
	if not headless_opts.has("noadapt"):
		get_viewport().scaling_3d_scale = ad_scale
func lamps() -> void:
	var on := env.night > 0.35
	var L := []
	var p := car.global_position + car.linear_velocity * 0.6
	if on:
		for k in world.loaded:
			if world.dist(k, p) > 45.0:
				continue
			var d: Dictionary = world.loaded[k].get_meta("inst")
			if not d.has("lamp"):
				continue
			var b: PackedFloat32Array = d.lamp[1]
			for i in range(0, b.size(), 20):
				var t := Transform3D(Basis(Vector3(b[i], b[i+4], b[i+8]), Vector3(b[i+1], b[i+5], b[i+9]), Vector3(b[i+2], b[i+6], b[i+10])), Vector3(b[i+3], b[i+7], b[i+11])) * Vector3(2.25, 9.5, 0)
				L.append([t.distance_squared_to(p), t])
		L.sort_custom(func(a, b): return a[0] < b[0])
	for i in lampl.size():
		lampl[i].visible = i < L.size()
		if i < L.size():
			lampl[i].global_position = L[i][1]
func camera(dt: float) -> void:
	var x := car.get_global_transform_interpolated()
	var f := x.basis.x
	var sp := car.speed
	if not hud.looking and cmode < 4 and absf(sp) > 1.5:
		hud.look = hud.look.lerp(Vector2.ZERO, 1.0 - exp(-dt * 2.2))
	hud.look.y = clampf(hud.look.y, -0.9, 0.7)
	var yaw := atan2(-f.z, f.x)
	if cmode == 1:
		var e := x * (Car.v3(car.geo.anchors.eye))
		cam.global_transform = Transform3D(x.basis * Basis(Vector3.UP, -PI / 2 - clampf(hud.look.x, -2.4, 2.4) - car.steer * 0.12) * Basis(Vector3.RIGHT, -0.045 - hud.look.y * 0.7), e)
		cam.fov = 66.0 + clampf(absf(sp) * 0.12, 0, 5)
	elif cmode == 2:
		cam.global_transform = Transform3D(x.basis * Basis(Vector3.UP, -PI / 2 - hud.look.x) * Basis(Vector3.RIGHT, -0.02 - hud.look.y * 0.5), x * Vector3(car.geo.L * 0.22, car.geo.H * 0.86, 0))
		cam.fov = 70.0
	else:
		if cmode != 4:
			cyaw = lerp_angle(cyaw, yaw + (PI if sp < -1.5 else 0.0), 1.0 - exp(-dt * clampf(1.2 + absf(sp) * 0.35, 1.2, 5.0)))
		var dist: float = car.geo.L * 0.5 + (3.3 if cmode != 3 else 7.0) + absf(sp) * 0.030
		var pitch := 0.17 + hud.look.y * 0.8 if cmode != 3 else 0.50 + hud.look.y * 0.5
		var a := cyaw - hud.look.x
		var tgt: Vector3 = x.origin + Vector3.UP * (car.geo.H * 0.78)
		var dir := Vector3(-cos(a) * cos(pitch), sin(pitch), sin(a) * cos(pitch))
		var want: Vector3 = tgt + dir * dist
		var q := PhysicsRayQueryParameters3D.create(tgt, want + dir * 0.35, 1 | 2)
		q.hit_back_faces = true
		var h := get_world_3d().direct_space_state.intersect_ray(q)
		if h:
			want = tgt + dir * maxf(1.6, tgt.distance_to(h.position) - 0.35)
		cam.global_position = want
		cam.look_at(tgt + Vector3.UP * 0.35)
		cam.fov = 58.0 + clampf(absf(sp) * 0.28, 0, 12)
func load_save() -> Dictionary:
	var d := {}
	if FileAccess.file_exists("user://save.json") and not headless_opts.has("fresh"):
		var j: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://save.json"))
		if j is Dictionary:
			d = j
	for k in d.get("S", {}):
		if S.has(k):
			S[k] = d.S[k]
	if Car.SPEC.has(d.get("car", "")):
		garage = d.car
	env.time_h = d.get("time", 16.7)
	env.day = int(d.get("day", 285))
	env.weather = int(d.get("weather", 0))
	if headless_opts.has("q"):
		S.q = int(headless_opts.q)
	return d
var autosave_t := 0.0
func save() -> void:
	if not started or headless_opts.has("nosave"):
		return
	var t := car.global_transform
	var d := {"v": 1, "x": t.origin.x, "y": t.origin.y - 0.05, "z": t.origin.z, "yaw": t.basis.get_euler().y, "car": garage, "time": env.time_h, "day": env.day, "weather": env.weather, "S": S}
	if goal != Vector3.INF:
		d.goal = [goal.x, goal.z]
	var f := FileAccess.open("user://save.tmp", FileAccess.WRITE)
	if f == null:      # storage full
		return
	f.store_string(JSON.stringify(d))
	f.close()
	DirAccess.rename_absolute("user://save.tmp", "user://save.json")
func _notification(w: int) -> void:
	if w in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT]:
		save()
		hud.touch.clear()
	elif w == NOTIFICATION_WM_CLOSE_REQUEST:
		save()
		get_tree().quit()
	elif w == NOTIFICATION_WM_GO_BACK_REQUEST:
		if map and map.visible:
			close_map()
		elif menu:
			menu.close()
		elif started:
			open_menu()

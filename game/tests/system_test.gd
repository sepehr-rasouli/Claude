extends SceneTree
## Save/resume, interruption, input, reroute, tunnel/surface and chunk-streaming checks in the real main scene (simulated, headless).
## --part=save|input|stream|levels|overlap
var m: Node3D
var part := ""
var n := 0
var fails := 0
var saved := {}
var stage := 0
var x0 := -1e9
var x1 := 1e9
func check(ok: bool, t: String) -> void:
	print("ok   " if ok else "FAIL ", t)
	if not ok:
		fails += 1
func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--part="):
			part = a.trim_prefix("--part=")
		if a.begins_with("--x="):      # levels: only lanes between two eastings, so that parts can run side by side
			var v := a.trim_prefix("--x=").split(",")
			x0 = float(v[0])
			x1 = float(v[1])
	if part == "save":
		DirAccess.remove_absolute("user://save.json")
	boot()
func boot() -> void:
	m = load("res://main.tscn").instantiate()
	root.add_child(m)
func finish() -> void:
	print("RESULT system part=%s fails=%d" % [part, fails])
	quit(fails)
func touch(i: int, p: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = i
	e.position = p
	e.pressed = down
	m.hud._input(e)
func drag(i: int, p: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = i
	e.position = p
	m.hud._input(e)
func ground_y(p: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.8, p + Vector3.DOWN * 3.0, 1)
	q.hit_back_faces = true
	var h: Dictionary = m.get_world_3d().direct_space_state.intersect_ray(q)
	return h.position.y if h else -INF
func _process(_d: float) -> bool:
	if not m.started:
		return false
	n += 1
	call("p_" + part)
	return false
func p_save() -> void:
	if stage == 0 and n == 40:
		m.car.place(Vector3(620, 1.6, -20), 0.3)
		m.env.time_h = 21.25
		m.env.weather = 3
		m.S.q = 0
		m.S.lefty = true
		m.set_goal(Vector3(1050, 0, -12), "x")
	elif stage == 0 and n == 160:
		m.notification(Node.NOTIFICATION_APPLICATION_PAUSED)      # what Android sends when the app is backgrounded
		saved = {"p": m.car.global_position, "yaw": m.car.global_rotation.y, "t": m.env.time_h}
		check(FileAccess.file_exists("user://save.json"), "save file written on pause")
		m.free()
		stage = 1
		n = 0
		boot()
	elif stage == 1 and n == 60:
		check(m.car.global_position.distance_to(saved.p) < 0.6, "position restored (%.2f m off)" % m.car.global_position.distance_to(saved.p))
		check(absf(angle_difference(m.car.global_rotation.y, saved.yaw)) < 0.03, "heading restored")
		check(absf(m.env.time_h - saved.t) < 0.1, "time of day restored")
		check(m.env.weather == 3 and m.S.lefty and int(m.S.q) == 0, "weather, layout and quality restored")
		check(m.goal != Vector3.INF and m.route_e.size() > 0, "destination and route restored")
		var f := FileAccess.open("user://save.json", FileAccess.WRITE)
		f.store_string("{broken")
		f.close()
		m.free()
		stage = 2
		n = 0
		boot()
	elif stage == 2 and n == 20:
		check(m.started, "corrupt save falls back to a fresh start")
		DirAccess.remove_absolute("user://save.json")
		finish()
func p_input() -> void:
	var z: Dictionary = m.hud.zones
	if n == 30:
		touch(0, z.steer[0], true)
		touch(1, z.gas[0], true)
	elif n > 30 and n < 90:
		drag(0, z.steer[0] + Vector2(90, 0))
	elif n == 90:
		check(m.car.throttle > 0.2 and m.car.steer_in > 0.4, "steer and accelerate at the same time (%.2f, %.2f)" % [m.car.steer_in, m.car.throttle])
		check(m.car.speed > 1.0, "car moved %.1f m/s" % m.car.speed)
		touch(1, z.gas[0], false)
		touch(2, z.brake[0], true)
	elif n == 95:
		check(m.car.brake > 0.1 and m.car.throttle == 0.0 and m.car.steer_in > 0.4, "brake while still steering")
	elif n == 200:
		check(absf(m.car.speed) < 0.4, "stopped")
		touch(0, z.steer[0], false)
		touch(2, z.brake[0], false)
		m.act("gear")
		check(m.car.gear == -1, "reverse selected when stopped")
		touch(3, z.gas[0], true)
	elif n == 270:
		check(m.car.speed < -0.8, "reversing %.1f m/s" % m.car.speed)
		m.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	elif n == 275:
		check(m.car.throttle == 0.0, "pedals released when the app loses focus")
		m.S.lefty = true
		m.apply_settings()
	elif n == 280:
		check(m.hud.zones.gas[0].x < m.hud.size.x * 0.5 and m.hud.zones.steer[0].x > m.hud.size.x * 0.5, "left-handed layout mirrors the controls")
		var overlaps := 0
		var k: Array = m.hud.zones.keys()
		for a in k.size():
			for b in range(a + 1, k.size()):
				if m.hud.zones[k[a]][0].distance_to(m.hud.zones[k[b]][0]) < (m.hud.zones[k[a]][1] + m.hud.zones[k[b]][1]) * 0.86:
					overlaps += 1
					print("     overlap ", k[a], " ", k[b])
		check(overlaps == 0, "no overlapping touch targets")
		m.map.search("Azadi")
		check(m.map.list.item_count > 0, "English search finds %d places" % m.map.list.item_count)
		m.map.search("ازادی")
		check(m.map.list.item_count > 0, "Persian search (without madda) finds %d places" % m.map.list.item_count)
		m.set_goal(Vector3(1050, 0, -12), "")
		var first: PackedInt32Array = m.route_e
		m.car.place(Vector3(739, 11.5, -400), 0.0)
		m.nav_t = 0.0
		saved = {"r": first}
	elif n == 310:
		check(m.route_e.size() > 0 and m.route_e != saved.r, "missed turn: a new route is calculated")
		finish()
func p_stream() -> void:      # fast shuttles across the district; the ground must always be there first
	var t := (n - 20) / 30.0
	if t < 0:
		if n == 2:
			m.car.freeze = true
			m.car.global_position = Vector3(520, 3, -30)
			m.world.update(m.car.global_position, Vector3.ZERO, true)
		return
	var w: float = 22.0      # 79 km/h, faster than the streets allow
	var L := [Vector2(520, -30), Vector2(1280, -45)]
	var s := pingpong(t * w, 760.0)
	var p := Vector3(L[0].x + s, 0, lerpf(L[0].y, L[1].y, s / 760.0))
	m.world.update(Vector3(p.x, 1, p.z), Vector3(w if fmod(t * w, 1520.0) < 760 else -w, 0, 0))
	m.car.freeze = true
	m.car.global_position = Vector3(p.x, 3, p.z)
	var q := PhysicsRayQueryParameters3D.create(Vector3(p.x + 0.013, 40, p.z + 0.017), Vector3(p.x + 0.013, -30, p.z + 0.017), 1)      # off the exact chunk seam
	q.hit_back_faces = true
	if m.get_world_3d().direct_space_state.intersect_ray(q).is_empty():
		print("no ground at ", p, " t ", t, " ready ", m.world.ready_near, " loaded ", m.world.loaded.keys())
		stage += 1
	if t > 150.0:
		check(stage == 0, "3.3 km of repeated chunk crossings at 79 km/h, frames without ground: %d" % stage)
		check(m.world.peak_loaded < 60, "loaded chunks stay bounded, peak %d, worst chunk attach %d ms (this computer)" % [m.world.peak_loaded, m.world.load_ms])
		finish()
func p_levels() -> void:      # every lane must have drivable ground within a few cm of its stored height, on its own level
	if n < 5:
		return
	var net: RoadNet = m.net
	var worst := 0.0
	var miss := 0
	var tot := 0
	var step := 11
	var pc := 0
	if not saved.has("chunks"):
		saved.chunks = {}
		for l in net.n:
			for i in range(net.ptr[l], net.ptr[l + 1], 3):
				var p := net.pts[i]
				if p.x > maxf(net.win[0] + 10, x0) and p.x < minf(net.win[2] - 10, x1) and p.z > net.win[1] + 10 and p.z < net.win[3] - 10:
					saved.chunks.get_or_add(Vector2i(floori(p.x / 100.0), floori(p.z / 100.0)), []).append(p)
		saved.keys = saved.chunks.keys()
		saved.bad = []
		saved.tot = 0
		saved.worst = 0.0
	if stage < saved.keys.size():
		var k: Vector2i = saved.keys[stage]
		if n % 4 == 1:
			m.car.freeze = true
			m.car.global_position = Vector3(k.x * 100 + 50, 60, k.y * 100 + 50)
			m.world.update(m.car.global_position, Vector3.ZERO, true)
		elif n % 4 == 0:
			for p in saved.chunks[k]:
				var y := ground_y(p)
				saved.tot += 1
				if y == -INF or absf(y - p.y) > 0.25:
					saved.bad.append([p, y])
				else:
					saved.worst = maxf(saved.worst, absf(y - p.y))
			stage += 1
		return
	print("lane samples %d, without matching ground %d, worst accepted gap %.2f m" % [saved.tot, saved.bad.size(), saved.worst])
	var by := {}
	for b in saved.bad:
		var c := Vector2i(floori(b[0].x / 100.0), floori(b[0].z / 100.0))
		by[c] = by.get(c, 0) + 1
	print("     by chunk ", by)
	for b in saved.bad.slice(0, 12):
		print("     ", b)
	check(saved.bad.size() < saved.tot * 0.005, "lane heights match drivable ground on their own level")
	finish()
## A traffic car that ends up inside the player's car must never throw it into the air.
var ov_v = null
var ov_y := 0.0
var ov_up := 1.0
var ov_n := 0
var ov_i := 0
func p_overlap() -> void:
	if n < 200:
		return
	if n == 200:      # nothing drawn from a shared buffer may be limited to an area smaller than the map
		var bad := 0
		for x in m.find_children("*", "MultiMeshInstance3D", true, false):
			var a: AABB = x.custom_aabb
			if a.size != Vector3.ZERO and not (a.has_point(Vector3(m.net.win[0], 0, m.net.win[1])) and a.has_point(Vector3(m.net.win[2], 0, m.net.win[3]))):
				bad += 1
		check(bad == 0, "traffic and people can be drawn on the whole map")
	if ov_i >= 12:
		check(ov_n >= 8, "forced overlap tried %d times" % ov_n)
		check(ov_y < 0.45, "largest rise %.2f m" % ov_y)
		check(ov_up > 0.85, "smallest upright value %.2f" % ov_up)
		finish()
		return
	var k := (n - 200) % 90
	if k == 0:
		var L: Array = m.traffic.veh.filter(func(q): return not q.moto and q.pos.origin.distance_to(m.car.global_position) < 250.0)
		ov_v = L[ov_i % L.size()] if L.size() > 0 else null
		if ov_v:
			ov_n += 1
			var a: float = [0.0, 0.3, 1.57, 2.6][ov_i % 4]
			m.world.update(ov_v.pos.origin, Vector3.ZERO, true)
			m.car.place(ov_v.pos * Vector3([0.4, -1.5, 2.2][ov_i % 3], 0, [0.2, -0.6, 0.9][ov_i % 3]), atan2(-ov_v.pos.basis.x.z, ov_v.pos.basis.x.x) + a)
	elif k > 1 and ov_v:
		var g := ground_y(m.car.global_position)
		if g > -INF:
			ov_y = maxf(ov_y, m.car.global_position.y - g)
		ov_up = minf(ov_up, m.car.global_basis.y.y)
	if k == 89:
		ov_i += 1

extends SceneTree
## Runs the real main scene and saves frames. Args: --out=prefix --frames=N --every=K --cam=0..4 --hour= --weather= --day= --car= --x= --z= --yaw= --drive=throttle --steer= --lookx= --looky= --ui=map|menu|none --goal=x,z
var m: Node3D
var o := {}
var n := 0
func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=")
		o[kv[0].trim_prefix("--")] = kv[1] if kv.size() > 1 else "1"
	m = load("res://main.tscn").instantiate()
	root.add_child(m)
func f(k: String, d: float) -> float:
	return float(o.get(k, d))
func _process(_d: float) -> bool:
	if not m.started:
		return false
	n += 1
	if n == 1:
		m.env.time_h = f("hour", 16.7)
		m.env.weather = int(f("weather", 0))
		m.env.day = int(f("day", 285))
		m.env.time_scale = 0.0
		m.env.snap()
		if o.has("car"):
			m.swap(o.car)
		if o.has("x"):
			var p := Vector3(f("x", 0), 0, f("z", 0))
			var q: Dictionary = m.net.nearest(p, 80.0, Vector3(cos(deg_to_rad(f("yaw", 0))), 0, -sin(deg_to_rad(f("yaw", 0)))))
			m.world.update(q.p, Vector3.ZERO, true)
			m.car.place(q.p, atan2(-q.dir.z, q.dir.x))
			m.cyaw = atan2(-q.dir.z, q.dir.x)
		m.cmode = int(f("cam", 0))
		if m.env.night > 0.3 or m.env.weather == 3:
			m.car.lights = 1
		if o.has("goal"):
			var g: PackedStringArray = o.goal.split(",")
			m.set_goal(Vector3(float(g[0]), 0, float(g[1])), "")
	if n == 2 or n == 7:
		m.world.refresh(m.car.global_position, true)
	m.headless_opts["auto"] = "1"
	m.car.throttle = f("drive", 0)
	m.car.steer_in = f("steer", 0)
	m.hud.look = Vector2(f("lookx", 0), f("looky", 0))
	if o.get("ui", "") == "none":
		m.hud.photo = true
	if n == 20 and o.get("ui", "") == "map":
		m.act("map")
	if n == 20 and o.get("ui", "") == "menu":
		m.open_menu()
	var k := int(f("every", 100000))
	var N := int(f("frames", 60))
	if n % k == 0 or n >= N:
		root.get_texture().get_image().save_png("%s_%04d.png" % [o.get("out", "/tmp/play"), n])
	if n >= N:
		print("DONE draws ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " prims ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), " cars ", m.traffic.veh.size(), " peds ", m.ped.size(), " speed ", m.car.speed, " y ", m.car.global_position)
		return true
	return false

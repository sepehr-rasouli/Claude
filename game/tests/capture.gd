extends SceneTree
## Records real gameplay: the test driver drives the player's car through the unmodified game, frames are saved as JPG.
## --out=dir --frames=N --x --z --yaw --goal=x,z --hour --weather --day --cam --car --skip=N --paint
var m: Node3D
var o := {}
var n := 0
var pl: Pilot
func f(k: String, d: float) -> float:
	return float(o.get(k, d))
func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=")
		o[kv[0].trim_prefix("--")] = kv[1] if kv.size() > 1 else "1"
	m = load("res://main.tscn").instantiate()
	root.add_child(m)
func _process(_d: float) -> bool:
	if not m.started:
		return false
	n += 1
	if n == 1:
		m.env.time_h = f("hour", 16.4)
		m.env.weather = int(f("weather", 0))
		m.env.day = int(f("day", 285))
		m.env.time_scale = f("ts", 0.0)
		m.env.snap()
		if o.has("car"):
			m.swap(o.car)
		if o.has("paint"):
			m.car.paint = Color(o.paint)
			m.car.refresh_paint()
		var dir := Vector3(cos(deg_to_rad(f("yaw", 0))), 0, -sin(deg_to_rad(f("yaw", 0))))
		var q: Dictionary = m.net.nearest(Vector3(f("x", 431), 0, f("z", 20)), 80.0, dir)
		m.world.update(q.p, Vector3.ZERO, true)
		m.car.place(q.p, atan2(-q.dir.z, q.dir.x))
		m.cyaw = atan2(-q.dir.z, q.dir.x)
		m.cmode = int(f("cam", 0))
		m.headless_opts["auto"] = "1"
		m.hud.toast_t = 0.0
		pl = Pilot.new(m.net, m.car)
		var g: PackedStringArray = o.goal.split(",")
		m.set_goal(Vector3(float(g[0]), 0, float(g[1])), "")
		m.hud.toast_t = 0.0
		pl.follow(m.route_e, m.net.nearest_on(m.route_e[-1], m.goal))
		m.car.linear_velocity = m.car.global_basis.x * f("v0", 8)
	var gp: Array = m.traffic.ahead_of(m.car)
	pl.step(gp[0], gp[1])
	m.hud.gas = m.car.throttle
	m.hud.brk = m.car.brake
	m.hud.steer = m.car.steer_in
	if n > int(f("skip", 20)):
		root.get_texture().get_image().save_jpg("%s/%05d.jpg" % [o.out, n - int(f("skip", 20))], 0.92)
	return n >= int(f("skip", 20)) + int(f("frames", 60))

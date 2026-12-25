extends SceneTree
## Scripted test drives through the real main scene. Simulation only: proves logic and streaming, not device performance.
## godot --headless --path . --fixed-fps 30 -s tests/drive_test.gd -- --loop=1|2 [--traffic=0|1] [--car=sedan_l]
var m: Node3D
var o := {}
var pl: Pilot
var leg := 0
var T := 0.0
var legt := 0.0
var fails := []
var km := 0.0
var last := Vector3.ZERO
var cross := 0
var chunk := Vector2i.ZERO
var maxoff := 0.0
var stuck := 0.0
var air := 0.0
var legs := []
var retries := 0
var names := {}
var offs := 0
var notready := 0
var log_t := 0.0
var hist := []
var roll := 0
# Named stops; both loops start and finish in the side street south of the square.
const LOOPS := {"1": [["Azadi Street, eastbound", Vector3(1050, 0, -12)], ["north to Javad Akbari", Vector3(880, 0, -420)], ["start side street", Vector3(431, 0, 20)]], "2": [["north of the square (Jenah)", Vector3(-20, 0, -560)], ["residential streets, north-east", Vector3(760, 0, -420)], ["start side street", Vector3(431, 0, 20)]], "3": [["west (Lashgari)", Vector3(-560, 0, 0)], ["south (Saidi)", Vector3(120, 0, 420)], ["Ostad Moein", Vector3(733, 0, 420)], ["start side street", Vector3(431, 0, 20)]],
	"4": [["Azadi Street to Enghelab Square", Vector3(4640, 0, -137)], ["University of Tehran gate", Vector3(5262, 0, -160)]],
	"5": [["back west, past Enghelab Square", Vector3(3650, 0, -110)], ["Azadi Square", Vector3(431, 0, 20)]],
	"6": [["Kargar Street, north", Vector3(4780, 0, -480)], ["south of the square", Vector3(4850, 0, 380)], ["Jamalzadeh and Tohid area", Vector3(3700, 0, -420)], ["south-west streets", Vector3(3000, 0, 300)], ["University of Tehran gate", Vector3(5262, 0, -160)]],
	"8": [["Enghelab Square", Vector3(4640, 0, -137)]],
	"7": [["Yadegar underpass", Vector3(1960, 0, -520)], ["Azadi Street middle", Vector3(2500, 0, -60)], ["southern streets", Vector3(1900, 0, 480)], ["Enghelab Square", Vector3(4640, 0, -137)]]}
const FROM := {"8": [Vector3(1900, 0, 480), Vector3.RIGHT], "5": [Vector3(5262, 0, -160), Vector3.LEFT], "6": [Vector3(5262, 0, -160), Vector3.LEFT], "7": [Vector3(2300, 0, -80), Vector3.LEFT]}
func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=")
		o[kv[0].trim_prefix("--")] = kv[1] if kv.size() > 1 else "1"
	m = load("res://main.tscn").instantiate()
	root.add_child(m)
func bad(t: String) -> void:
	if fails.size() < 12 and not fails.has(t):
		fails.append(t)
		print("FAIL ", t)
func next_leg() -> void:
	legt = 0.0
	stuck = 0.0
	var L: Array = LOOPS[o.get("loop", "1")]
	if leg >= L.size():
		finish()
		return
	m.set_goal(L[leg][1], L[leg][0])
	if m.route_e.is_empty():
		bad("no route to " + L[leg][0])
		leg += 1
		next_leg()
		return
	plan()
func plan() -> void:
	pl.follow(m.route_e, m.net.nearest_on(m.route_e[-1], m.goal))
func finish() -> void:
	print("RESULT loop=%s traffic=%s car=%s fails=%d km=%.2f sim_min=%.1f chunk_crossings=%d max_lane_offset_m=%.2f off_route_replans=%d edge_returns=%d reversing_manoeuvres=%d overlaps_m=%.2f illegal=%d traffic_stuck=%d frames_without_ground_ready=%d peak_chunks=%d streets=%s" % [o.get("loop", "1"), o.get("traffic", "0"), m.garage, fails.size(), km / 1000.0, T / 60.0, cross, maxoff, retries, m.returns, pl.backs, m.traffic.max_overlap, m.traffic.illegal, m.traffic.stuck_total, notready, m.world.peak_loaded, ", ".join(names.keys())])
	quit(1 if fails.size() > 0 else 0)
func _process(_d: float) -> bool:
	if not m.started:
		return false
	var dt := _d
	if pl == null:
		if o.has("car"):
			m.swap(o.car)
		if o.get("traffic", "0") == "0":
			m.S.traffic = 0.0
			m.traffic.cap = 0
			m.traffic.veh.clear()
		m.headless_opts["auto"] = "1"
		m.env.time_scale = 0.0
		if FROM.has(o.get("loop", "1")):
			m.travel(FROM[o.loop][0], FROM[o.loop][1])
		pl = Pilot.new(m.net, m.car)
		last = m.car.global_position
		next_leg()
		return false
	T += dt
	legt += dt
	var p: Vector3 = m.car.global_position
	var st := p.distance_to(last)
	if st < 5.0:
		km += st
	last = p
	hist.append([snappedf(T, 0.1), p.snapped(Vector3.ONE * 0.1), snappedf(m.car.speed, 0.1), m.car.global_basis.y.y])
	if hist.size() > 40:
		hist.pop_front()
	var c := Vector2i(floori(p.x / 100.0), floori(p.z / 100.0))
	if c != chunk:
		chunk = c
		cross += 1
	if m.hud.street.get("n", "") != "":
		names[m.hud.street.get("en", m.hud.street.n)] = true
	if not m.world.ready_near:
		notready += 1
	var g := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 1.0, p + Vector3.DOWN * 4.0, 1)
	g.hit_back_faces = true
	air = 0.0 if m.get_world_3d().direct_space_state.intersect_ray(g) else air + dt
	if air > 0.4:
		bad("no ground under the car at %s" % p)
	if m.car.global_basis.y.y < 0.6:
		if roll == 0:
			print("ROLL v %s lane %s near %s" % [hist, m.net.nearest(p, 30.0, m.car.global_basis.x).get("lane", -1), m.traffic.veh.filter(func(q): return q.pos.origin.distance_to(p) < 14.0).map(func(q): return [q.get("k", q.get("type", "")), q.pos.origin - p, q.v])])
		roll = 1
		bad("car rolled at %s" % p)
	maxoff = maxf(maxoff, pl.off if legt > 2.0 else 0.0)
	if not m.turning:
		if m.returns > offs:
			offs = m.returns
			if m.goal == Vector3.INF:      # the game already announced arrival (within 28 m, other carriageway)
				print("LEG end: %s  arrived, %.2f km so far" % [LOOPS[o.get("loop", "1")][leg][0], km / 1000.0])
				leg += 1
				next_leg()
				return false
			m.reroute()
			if m.route_e.is_empty():
				bad("no route after edge return at %s" % p)
			else:
				plan()
		var gp: Array = m.traffic.ahead_of(m.car) if o.get("traffic", "0") == "1" else [1e9, 0.0]
		pl.step(gp[0], gp[1])
	stuck = stuck + dt if absf(m.car.speed) < 0.4 and not pl.done else 0.0
	if stuck > (20.0 if o.get("traffic", "0") == "0" else 90.0):
		bad("stuck at %s leg %d off %.1f path %d/%d gear %d dmg %.2f" % [p, leg, pl.off, pl.i, pl.path.size(), m.car.gear, m.car.damage])
		leg += 1
		m.reset()
		stuck = 0.0
		next_leg()
	if pl.off > 9.0 and legt > 3.0:
		retries += 1
		print("replan at ", p, " leg ", leg, " off ", pl.off, " i ", pl.i, "/", pl.path.size(), " v ", m.car.speed, " heading ", m.car.global_basis.x, " seg ", pl.path[pl.i], pl.path[mini(pl.i + 1, pl.path.size() - 1)])
		legt = 0.0
		m.reroute()
		if m.route_e.size() > 0:
			plan()
		if retries > 6:
			bad("lost the route at %s" % p)
			finish()
	log_t += dt
	if o.has("log") and log_t > float(o.log):
		log_t = 0.0
		print("t %.0f leg %d pos %s v %.1f off %.1f thr %.2f brk %.2f st %.2f gap %s" % [T, leg, Vector3i(p), m.car.speed, pl.off, m.car.throttle, m.car.brake, m.car.steer_in, m.hud.street.get("en", "")])
	if pl.done and absf(m.car.speed) < 0.3:
		var L: Array = LOOPS[o.get("loop", "1")]
		if p.distance_to(L[leg][1]) > 90.0:
			bad("stopped %.0f m from %s at %s" % [p.distance_to(L[leg][1]), L[leg][0], p])
		print("LEG end: %s  %.0f s, %.2f km so far, at %s" % [L[leg][0], legt, km / 1000.0, Vector3i(p)])
		leg += 1
		m.car.hand = false
		next_leg()
	if T > float(o.get("max", 1500)):
		bad("timeout")
		finish()
	return false

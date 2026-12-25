class_name Traffic extends Node3D
## Lane-following agents: IDM car following, signals, priority and conflict checks at junctions, box-junction occupancy,
## lane changes, filtering motorcycles, stopping taxis. Spawned and recycled only outside the player's view.
class V:
	var type := 0
	var lane := 0
	var s := 0.0
	var v := 0.0
	var a := 0.0
	var L := 4.3
	var hw := 0.85
	var v0 := 1.0
	var T := 1.2
	var lat := 0.0
	var latg := 0.0
	var path := []
	var wait := 0.0
	var stop_t := 0.0
	var cool := 20.0
	var col := Color.WHITE
	var seed := 0.0
	var pos := Transform3D()
	var rot := 0.0
	var braking := false
	var ind := 0
	var moto := false
	var wob := 0.0
	var fx := 0.0
	var hid := 0.0
	var yaw := 0.0
	var honk := 0.0
	var crash := 0.0
	var travelled := 0.0
const TYPES := [["sedan_s", 0.26], ["sedan_m", 0.20], ["sedan_l", 0.13], ["hatch", 0.17], ["suv", 0.07], ["pickup", 0.05], ["van", 0.035], ["bus", 0.015], ["moto", 0.07]]
const COLS := [Color(0.80, 0.80, 0.78), Color(0.80, 0.80, 0.78), Color(0.78, 0.78, 0.77), Color(0.34, 0.35, 0.37), Color(0.46, 0.47, 0.49), Color(0.05, 0.05, 0.055), Color(0.06, 0.06, 0.065), Color(0.34, 0.05, 0.05), Color(0.07, 0.12, 0.24), Color(0.52, 0.49, 0.42)]
var net: RoadNet
var meta: Dictionary
var veh: Array[V] = []
var mms := {}
var player: Car
var occ := {}
var cap := 44
var density := 1.0
var clock := 0.0
var bodies: Array[StaticBody3D] = []
var owner_: Array = []
var near: Array = []
var rng := RandomNumberGenerator.new()
var prop: ShaderMaterial
var stuck_total := 0
var pl := {}
var lights_on := false
var max_overlap := 0.0
var illegal := 0
var horn_req := Vector3.INF
var tr_len := PackedFloat32Array()
var ents: Array = []
var spawns := 0
var spawn_ok := true
var recycled := 0
func _init() -> void:
	name = "Traffic"
func setup(n: RoadNet, m: Dictionary) -> void:
	net = n
	meta = m
	rng.seed = 7
	prop = load("res://materials/prop.tres")
	for t in TYPES:
		var k: String = t[0]
		var parts := [["v_moto", true]] if k == "moto" else [["v_%s" % k, true], ["v_%s_low" % k, true], ["v_%s_wheel" % k, false]]
		mms[k] = []
		for p in parts:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = true
			mm.use_custom_data = true
			mm.mesh = load("res://world/lib/%s.res" % p[0])
			mm.instance_count = 160 if "wheel" in p[0] else 40
			mm.visible_instance_count = 0
			var i := MultiMeshInstance3D.new()
			i.multimesh = mm
			i.custom_aabb = AABB(Vector3(-9000, -200, -9000), Vector3(18000, 500, 18000))
			i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if p[1] else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			i.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
			add_child(i)
			mms[k].append(mm)
	for i in 14:
		var b := StaticBody3D.new()
		b.collision_layer = 8
		b.collision_mask = 0
		var c := CollisionShape3D.new()
		c.shape = BoxShape3D.new()
		b.add_child(c)
		b.position = Vector3(0, -500 - i * 10, 0)
		add_child(b)
		bodies.append(b)
		owner_.append(null)
	for l in net.n:          # window entries: lanes with no predecessor
		if not net.g.con[l] and net.length[l] > 25:
			ents.append(l)
## 0 red, 1 amber, 2 green for signal phase ph
func signal_state(ph: int) -> int:
	var t := fmod(clock, 64.0)
	var k := t if ph == 0 else fmod(t + 32.0, 64.0)
	return 2 if k < 26.0 else (1 if k < 29.0 else 0)
func hour_density(h: float, day: int) -> float:
	# Friday is quiet
	var d := 0.10 + 0.55 * smoothstep(5.5, 7.5, h) * (1.0 - smoothstep(21.5, 24.0, h)) + 0.42 * exp(-pow((h - 8.0) / 1.2, 2)) + 0.45 * exp(-pow((h - 18.0) / 2.0, 2))
	return clampf(d * (0.6 if day % 7 == 5 else 1.0), 0.08, 1.15)
func pick() -> int:
	var r := rng.randf()
	for i in TYPES.size():
		r -= TYPES[i][1]
		if r <= 0:
			return i
	return 0
func visible_to(p: Vector3, cam: Camera3D) -> bool:
	return cam != null and cam.is_position_in_frustum(p + Vector3.UP) and p.distance_to(cam.global_position) < 240.0
func spawn(cam: Camera3D, centre: Vector3, init := false) -> bool:
	var l: int = ents[rng.randi() % ents.size()]
	var rk: int = net.g.rank[l]
	if rk >= 11 or rng.randf() > [1.0, 1.0, 0.7, 0.9, 0.7, 0.6, 0.5, 0.3, 0.2, 0.16, 0.05][rk]:
		return false
	var s := rng.randf_range(4.0, net.length[l] - 8.0)
	var x := net.at(l, s)
	var d := x.origin.distance_to(centre)
	if d > 270.0 or d < (22.0 if init else 60.0) or (not init and visible_to(x.origin, cam)):
		return false
	var ty := pick()
	if net.g.bus[l]:
		ty = 7
	elif ty == 7 and rk > 3:
		ty = 0
	var k: String = TYPES[ty][0]
	var L: float = 2.1 if k == "moto" else meta[k].L
	for o in occ.get(l, []):
		if absf(o.s - s) < (o.L + L) * 0.5 + 7.0:
			return false
	var q := V.new()
	q.type = ty
	q.lane = l
	q.s = s
	q.L = L
	q.hw = 0.36 if k == "moto" else meta[k].W * 0.5
	q.moto = k == "moto"
	q.v0 = rng.randf_range(0.82, 1.22) * (0.8 if k == "bus" else 1.0)
	q.T = rng.randf_range(0.75, 1.7)
	q.v = net.g.speed[l] * 0.5
	q.seed = rng.randf()
	q.col = COLS[rng.randi() % COLS.size()]
	q.pos = x
	q.wob = rng.randf() * TAU
	q.cool = rng.randf_range(10, 60)
	# yellow taxi
	if k in ["sedan_m", "sedan_l", "sedan_s"] and q.seed > 0.80:
		q.col = Color(0.86, 0.60, 0.04)
		q.seed = 0.80 + 0.2 * rng.randf()
	elif k == "bus":
		q.col = Color(0.62, 0.07, 0.06) if net.g.bus[l] else Color(0.15, 0.32, 0.55)
	elif k == "pickup":
		q.col = Color(0.12, 0.28, 0.52)
	if q.moto:
		q.latg = rng.randf_range(-1.5, 1.5)
		q.v0 *= 1.15
	extend(q)
	veh.append(q)
	add_occ(q)
	spawns += 1
	return true
func add_occ(q: V) -> void:
	if not occ.has(q.lane):
		occ[q.lane] = []
	occ[q.lane].append(q)
func extend(q: V) -> void:
	while q.path.size() < 5:
		var l: int = q.lane if q.path.is_empty() else q.path[-1]
		var o := net.nx(l)
		var ok := []
		for c in o:
			if q.type == 7 or not net.g.bus[c]:
				ok.append(c)
		if ok.is_empty():
			break
		var w := []
		var tot := 0.0
		for c in ok:
			var x: float = 1.0 / (1.0 + net.g.rank[net.nx(c)[0] if net.g.con[c] and net.nx(c).size() > 0 else c] * 0.55)
			w.append(x)
			tot += x
		var r := rng.randf() * tot
		var k := 0
		while k < ok.size() - 1 and r > w[k]:
			r -= w[k]
			k += 1
		q.path.append(ok[k])
func gap_ahead(q: V) -> Array:     # [gap, leader speed]
	var best := 1e9
	var bv := 0.0
	for o in occ.get(q.lane, []):
		if o != q and o.s > q.s and (not q.moto or o.moto or absf(o.lat - q.lat) < o.hw + 0.35):
			var gp: float = o.s - q.s - (o.L + q.L) * 0.5
			if gp < best:
				best = gp
				bv = o.v
	var d := net.length[q.lane] - q.s
	for l in q.path:
		if best < 1e8 or d > 65.0:
			break
		for o in occ.get(l, []):
			if not q.moto or o.moto or absf(o.lat - q.lat) < o.hw + 0.35:
				var gp: float = d + o.s - (o.L + q.L) * 0.5
				if gp < best:
					best = gp
					bv = o.v
		d += net.length[l]
	return [best, bv]
func may_enter(q: V, c: int) -> bool:
	var l := q.lane
	var sg: int = net.g.sig[l]
	if sg >= 0 and signal_state(net.g.ph[l]) != 2:
		return false
	if not q.path.is_empty() and q.path.size() > 1:       # keep the junction box clear
		for o in occ.get(q.path[1], []):
			if o.s - o.L * 0.5 < q.L + 1.2 and o.v < 1.0 and not q.moto:
				return false
	for x in net.cf(c):
		var oc: Array = occ.get(x, [])
		for o in oc:
			if o.s < net.length[x] + 2.0 and not (o.moto and o.v > 2.0) and q.wait < 14.0:
				return false
		# assertive creep after a long wait
		if q.wait > 9.0:
			continue
		if pl.has("lane") and pl.lane == x:
			return false
		var src: int = from.get(x, -1)
		if src >= 0 and src != l and (net.g.rank[src] < net.g.rank[l] or (net.g.rank[src] == net.g.rank[l] and net.g.turn[c] != 0 and net.g.turn[x] == 0)):
			if sg >= 0 and net.g.sig[src] >= 0 and signal_state(net.g.ph[src]) == 0:
				continue
			for o in occ.get(src, []):
				if not o.path.is_empty() and o.path[0] == x and (net.length[src] - o.s) / maxf(o.v, 0.8) < 2.6 and o.v > 0.7:
					return false
	return true
var from := {}
func build_from() -> void:
	for l in net.n:
		if not net.g.con[l]:
			for c in net.nx(l):
				from[c] = l
func step(dt: float, cam: Camera3D) -> void:
	clock += dt
	if from.is_empty():
		build_from()
	prop.set_shader_parameter("phase_ew", float(signal_state(0)))
	prop.set_shader_parameter("phase_ns", float(signal_state(1)))
	var pp := player.global_position
	var pf := player.global_basis.x
	pl = net.nearest(pp, 6.0, pf)
	var pv := absf(player.speed)
	var ps: V = null
	if not pl.is_empty() and pl.d < 2.2:
		ps = V.new()
		ps.lane = pl.lane
		ps.s = pl.s
		ps.v = maxf(0, player.linear_velocity.dot(pl.dir))
		ps.L = player.geo.L
		ps.hw = 0.9
		add_occ(ps)
	horn_req = Vector3.INF
	for q in veh:
		var vm: float = net.g.speed[q.lane] * q.v0 * (0.8 if player.surf_wet > 0.5 else 1.0)
		var end := net.length[q.lane] - q.s
		if not q.path.is_empty() and end < 28.0 and not net.g.con[q.lane]:
			vm = minf(vm, sqrt(pow(net.g.speed[q.path[0]] * minf(q.v0, 1.05), 2) + 2.0 * 1.7 * end))
		var g := gap_ahead(q)
		var gp: float = g[0]
		var lv: float = g[1]
		if not net.g.con[q.lane] and not q.path.is_empty() and end - q.L * 0.5 < maxf(22.0, q.v * 2.6):
			if not may_enter(q, q.path[0]):
				var e := end - q.L * 0.5 - 0.6
				if e > -1.0 and e < gp:
					gp = e
					lv = 0.0
		if q.path.is_empty():
			vm = maxf(vm * 0.6, 3.0)
		# the player's car as a physical obstacle, whatever lane it is in
		var rel := q.pos.affine_inverse() * pp
		var look := q.L * 0.5 + 3.0 + q.v * 1.9
		if rel.x > 0.0 and rel.x < look + 2.0 and absf(rel.z) < q.hw + 1.05 and absf(rel.y) < 2.5:
			var pg: float = rel.x - q.L * 0.5 - 2.2
			if pg < gp:
				gp = pg
				lv = maxf(0.0, player.linear_velocity.dot(q.pos.basis.x))
				if q.v < 0.5 and pv < 0.5:
					q.honk += dt
		if q.honk > 5.0 + q.seed * 9.0:
			q.honk = -8.0
			horn_req = q.pos.origin
		if player.horn and rel.length() < 14.0 and rel.x < 0.0:
			vm *= 1.25
		if q.stop_t > 0.0:
			q.stop_t -= dt
			vm = 0.0 if absf(q.lat - q.latg) < 0.5 else 3.5
			if q.stop_t <= 0.0:
				q.latg = 0.0
				q.cool = rng.randf_range(30, 90)
		elif q.cool < 0.0 and (q.seed > 0.8 or q.type == 7) and end > 40.0 and net.g.lane[q.lane] == 0 and net.g.rank[q.lane] in [1, 3, 5] and q.s > 15.0:
			q.stop_t = rng.randf_range(4, 9)
			q.latg = 1.0
		q.cool -= dt
		var s_star := 1.9 + maxf(0.0, q.v * q.T + q.v * (q.v - lv) / (2.0 * sqrt(1.7 * 2.4)))
		var acc := (1.7 if not q.moto else 2.6) * (1.0 - pow(q.v / maxf(vm, 0.1), 4.0) - pow(s_star / maxf(gp, 0.3), 2.0))
		acc = clampf(acc, -7.5, 2.6)
		if vm <= 0.01:
			acc = -2.5
		q.a = lerpf(q.a, acc, minf(1.0, dt * 8.0))
		if gp < 1.0 and q.v < 1.0:
			q.v = 0.0
			q.a = minf(q.a, 0.0)
		q.v = maxf(0.0, q.v + q.a * dt)
		q.braking = q.a < -0.7 or q.v < 0.15
		q.s += q.v * dt
		q.travelled += q.v * dt
		q.wait = q.wait + dt if q.v < 0.3 else maxf(0.0, q.wait - dt * 4.0)
		# lane change towards the faster neighbour
		if gp < 26.0 and lv < vm * 0.6 and q.cool < 25.0 and q.stop_t <= 0.0 and q.v > 2.5 and end > 35.0 and not q.moto and absf(q.lat) < 0.2 and rng.randf() < dt * 0.8:
			change(q, rng.randi() % 2 * 2 - 1)
		if q.moto and rng.randf() < dt * 0.4:
			q.latg = rng.randf_range(-1.55, 1.55)
		var wander := sin(clock * 0.5 + q.wob) * 0.14
		q.lat = move_toward(q.lat, q.latg + wander, dt * clampf(q.v * 0.22, 0.05, 1.3))
		while q.s >= net.length[q.lane]:
			if q.path.is_empty():
				q.hid = 99.0
				break
			var c: int = q.path[0]
			if not (c in net.nx(q.lane)):
				illegal += 1
			q.s -= net.length[q.lane]
			occ[q.lane].erase(q)
			q.lane = c
			q.path.pop_front()
			extend(q)
			add_occ(q)
		q.ind = 0
		if q.stop_t > 0.0:
			q.ind = 2
		elif not q.path.is_empty() and end < 40.0:
			var tn: int = net.g.turn[q.path[0]] if not net.g.con[q.lane] else net.g.turn[q.lane]
			q.ind = 2 if tn > 0 else (1 if tn < 0 else 0)
		var x := net.at(q.lane, q.s)
		var ax := net.at(q.lane, q.s + q.L * 0.32) if q.s + q.L * 0.32 < net.length[q.lane] or q.path.is_empty() else net.at(q.path[0], q.s + q.L * 0.32 - net.length[q.lane])
		var bx := net.at(q.lane, q.s - q.L * 0.32) if q.s > q.L * 0.32 else x
		var f := (ax.origin - bx.origin)
		f = f.normalized() if f.length_squared() > 0.04 else x.basis.x
		f = (f + x.basis.z * clampf((q.latg + wander - q.lat) * 0.10, -0.10, 0.10) * minf(q.v, 1.0)).normalized()
		var r := f.cross(Vector3.UP).normalized()
		q.pos = Transform3D(Basis(f, r.cross(f), r), x.origin + r * q.lat)
		q.rot = fmod(q.rot + q.v * dt / 0.3, TAU)
	if ps:
		occ[ps.lane].erase(ps)
	# recycle outside the view; anything stuck too long is removed unseen
	for i in range(veh.size() - 1, -1, -1):
		var q := veh[i]
		var d := q.pos.origin.distance_to(pp)
		var gone := d > 300.0 or q.hid > 50.0
		if (gone and (not visible_to(q.pos.origin, cam) or d > 235.0)) or (q.wait > 40.0 and not visible_to(q.pos.origin, cam) and d > 45.0):
			stuck_total += int(q.wait > 40.0)
			recycled += 1
			occ[q.lane].erase(q)
			veh.remove_at(i)
		elif q.hid > 50.0:
			q.v = 0.0
			q.s = net.length[q.lane] - 0.1
	if veh.size() < int(cap * density):
		for i in 10:
			if spawn(cam, pp):
				break
	draw(cam)
func change(q: V, dir: int) -> void:
	var j: int = net.g.lane[q.lane] + dir
	var e: int = net.g.edge[q.lane]
	if net.g.con[q.lane] or j < 0 or j >= net.g.nl[e]:
		return
	var l: int = net.g.first[e] + j
	var s := q.s * net.length[l] / net.length[q.lane]
	for o in occ.get(l, []):
		var d: float = o.s - s
		if d < 14.0 and d > -(9.0 + maxf(0, o.v - q.v) * 3.0):
			return
	var a := net.at(q.lane, q.s)
	var b := net.at(l, s)
	var off := (a.origin - b.origin).dot(b.basis.z)
	occ[q.lane].erase(q)
	q.lane = l
	q.s = s
	q.lat += off
	q.path.clear()
	extend(q)
	add_occ(q)
	q.cool = maxf(q.cool, 26.0) + 5.0
	q.ind = 1 if dir > 0 else 2
func draw(cam: Camera3D) -> void:
	var cnt := {}
	var cp := cam.global_position if cam else Vector3.ZERO
	for q in veh:
		var k: String = TYPES[q.type][0]
		var d := q.pos.origin.distance_to(cp)
		var m: Array = mms[k]
		var cu := Color(1.0 if lights_on else 0.0, 1.0 if q.braking else 0.0, q.ind, q.seed)
		var hi := 0 if q.moto or d < 38.0 else 1
		var key := k + str(hi)
		var i: int = cnt.get(key, 0)
		if i >= 40:
			continue
		var x := q.pos
		if q.moto:
			x.basis = x.basis * Basis(Vector3.RIGHT, clampf((q.latg - q.lat) * 0.14, -0.25, 0.25) * minf(q.v * 0.3, 1.0))
		else:
			x.basis = x.basis * Basis(Vector3(0, 0, 1), clampf(-q.a * -0.0045, -0.03, 0.02))
		m[hi].set_instance_transform(i, x)
		m[hi].set_instance_color(i, q.col)
		m[hi].set_instance_custom_data(i, cu)
		cnt[key] = i + 1
		if hi == 0 and not q.moto:
			var g: Dictionary = meta[k]
			var w: int = cnt.get(k + "w", 0)
			var st := 0.0
			for fx in [g.fx, g.rx]:
				for s in [-1.0, 1.0]:
					m[2].set_instance_transform(w, q.pos * Transform3D(Basis(Vector3(0, 0, 1), -q.rot), Vector3(fx, g.wr, s * (g.W * 0.5 - 0.11))))
					m[2].set_instance_color(w, Color.WHITE)
					m[2].set_instance_custom_data(w, cu)
					w += 1
			cnt[k + "w"] = w
	for k in mms:
		for h in mms[k].size():
			mms[k][h].visible_instance_count = cnt.get(k + (str(h) if h < 2 else "w"), 0)
func _physics_process(_dt: float) -> void:
	if player == null:
		return
	var p := player.global_position
	near = veh.duplicate()
	near.sort_custom(func(a, b): return a.pos.origin.distance_squared_to(p) < b.pos.origin.distance_squared_to(p))
	# A vehicle keeps its collision body while it stays close: swapping bodies between vehicles would sweep them through
	# the player. Bodies are static with a surface velocity, so contact is firm but can never launch the player's car.
	var want := {}
	for i in mini(near.size(), bodies.size()):
		if near[i].pos.origin.distance_to(p) < 60.0:
			want[near[i]] = true
	for i in bodies.size():
		if owner_[i] != null and not want.has(owner_[i]):
			owner_[i] = null
			bodies[i].global_position = Vector3(0, -500 - i * 10, 0)
		elif owner_[i] != null:
			want.erase(owner_[i])
	for i in bodies.size():
		var b := bodies[i]
		if owner_[i] == null:
			for q in want:
				owner_[i] = q
				break
			want.erase(owner_[i])
		if owner_[i] == null:
			continue
		var q: V = owner_[i]
		# Already inside the player's car (tight merge, spawn, teleport): no solid body until they are apart, or the solver would throw the player up.
		var rel: Vector3 = q.pos.affine_inverse() * p
		var ax: Vector3 = q.pos.basis.inverse() * player.global_basis.x
		var hl: float = player.geo.L * 0.5
		var hw: float = player.geo.W * 0.5
		if q.L * 0.5 + hl * absf(ax.x) + hw * absf(ax.z) - absf(rel.x) > 0.4 and q.hw + hl * absf(ax.z) + hw * absf(ax.x) - absf(rel.z) > 0.4 and absf(rel.y) < 2.5:
			b.global_position = Vector3(0, -500 - i * 10, 0)
			continue
		var h: float = 1.6 if q.moto else meta[TYPES[q.type][0]].H - 0.35
		var sh: BoxShape3D = b.get_child(0).shape
		var sz := Vector3(q.L - 0.1, h, q.hw * 2.0 - 0.06)
		if sh.size != sz:
			sh.size = sz
		b.global_transform = Transform3D(q.pos.basis, q.pos.origin + q.pos.basis.y * (h * 0.5 + 0.22))
		b.constant_linear_velocity = q.pos.basis.x * q.v

## Nearest vehicle in a corridor in front of a car: [gap, its speed along our heading]. Used by the scripted test driver.
func ahead_of(c: Car) -> Array:
	var best := 1e9
	var bv := 0.0
	var inv := c.global_transform.affine_inverse()
	for q in veh:
		var l := inv * q.pos.origin
		if l.x < 0.5 or l.x > 45.0 or absf(l.y) > 2.5:
			continue
		var bend: float = c.steer * l.x * l.x / (2.0 * c.geo.wb)
		if absf(l.z - bend) > c.geo.W * 0.5 + q.hw + 0.25:
			continue
		var gp: float = l.x - q.L * 0.5 - c.geo.L * 0.5
		if gp < best:
			best = gp
			bv = maxf(0.0, q.v * q.pos.basis.x.dot(c.global_basis.x))
	return [best, bv]

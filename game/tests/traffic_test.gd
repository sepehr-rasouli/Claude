extends SceneTree
## Traffic soak in the real main scene: legality, overlaps, stuck vehicles, spawning in view, mean speed. Simulated.
## --at=x,z --min=20 --hour=8
var m: Node3D
var o := {}
var T := 0.0
var next := 1.0
var pairs := 0
var over := 0
var worst := 0.0
var vsum := 0.0
var vn := 0
var known := {}
var popped := 0
var ov := {}
var stuck_max := 0.0
var redrun := 0
func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=")
		o[kv[0].trim_prefix("--")] = kv[1] if kv.size() > 1 else "1"
	m = load("res://main.tscn").instantiate()
	root.add_child(m)
func _process(d: float) -> bool:
	if not m.started:
		return false
	if T == 0.0:
		var a: PackedStringArray = o.get("at", "431,20").split(",")
		var q: Dictionary = m.net.nearest(Vector3(float(a[0]), 0, float(a[1])), 60.0)
		var side := Vector3(-q.dir.z, 0, q.dir.x) * float(o.get("side", 7))
		m.car.freeze = true
		m.car.place(q.p + side, 0.0)
		m.env.time_h = float(o.get("hour", 8))
		m.env.time_scale = 0.0
		m.headless_opts["auto"] = "1"
	T += d
	var tr: Traffic = m.traffic
	for q in tr.veh:
		if not known.has(q):
			known[q] = true
			if T > 5.0 and m.cam.is_position_in_frustum(q.pos.origin + Vector3.UP) and q.pos.origin.distance_to(m.cam.global_position) < 110.0:
				popped += 1
	if T > next:
		next += 1.0
		for i in tr.veh.size():
			var q = tr.veh[i]
			vsum += q.v
			vn += 1
			stuck_max = maxf(stuck_max, q.wait)
			if o.has("where") and q.wait > 45.0 and fmod(T, 60.0) < 1.05:
				var a: Array = tr.veh.filter(func(x): return x != q and x.pos.origin.distance_to(q.pos.origin) < 12.0).map(func(x): return [Vector3i(q.pos.affine_inverse() * x.pos.origin), x.v])
				print("WAIT %.0f at %s lane %d con %d sig %s player %s near %s" % [q.wait, Vector3i(q.pos.origin), q.lane, m.net.g.con[q.lane], m.net.g.sig[q.lane] if m.net.g.has("sig") else "", Vector3i(q.pos.affine_inverse() * m.car.global_position), a])
			for j in range(i + 1, tr.veh.size()):
				var r = tr.veh[j]
				var l: Vector3 = q.pos.affine_inverse() * r.pos.origin
				if absf(l.y) > 1.5 or Vector2(l.x, l.z).length() > 14.0:
					continue
				pairs += 1
				var c: float = absf(q.pos.basis.x.dot(r.pos.basis.x))
				var s := sqrt(1.0 - minf(c * c, 1.0))
				var px: float = (q.L + r.L * c) * 0.5 + r.hw * s - absf(l.x)
				var pz: float = q.hw + r.hw * c + r.L * 0.5 * s - absf(l.z)
				var p := minf(px, pz)
				if p > 0.25:
					over += 1
					if not ov.has([q, r]) and o.has("where"):
						print("OVER %.1f at %s lanes %d/%d con %d/%d v %.1f/%.1f angle %.2f moto %s/%s" % [p, Vector3i(q.pos.origin), q.lane, r.lane, m.net.g.con[q.lane], m.net.g.con[r.lane], q.v, r.v, c, q.moto, r.moto])
					ov[[q, r]] = ov.get([q, r], 0) + 1
					worst = maxf(worst, p)
	if T > float(o.get("min", 10)) * 60.0:
		var bad: bool = tr.illegal > 0 or popped > 0 or float(ov.size()) > known.size() * 0.03
		print("RESULT traffic at=%s hour=%s sim_min=%.0f vehicles_seen=%d now=%d mean_kmh=%.0f illegal_turns=%d spawned_in_view=%d overlapping_pairs=%d (%d of %d close checks, worst %.2f m) longest_wait_s=%.0f removed_unseen_after_40s=%d fails=%d" % [o.get("at", ""), o.get("hour", "8"), T / 60.0, known.size(), tr.veh.size(), vsum / maxf(vn, 1) * 3.6, tr.illegal, popped, ov.size(), over, pairs, worst, stuck_max, tr.stuck_total, int(bad)])
		quit(int(bad))
	return false

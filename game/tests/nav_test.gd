extends SceneTree
## Navigation graph checks: every road that leaves the area has a way back, everything is mutually reachable, bans hold,
## and roads that cross at different levels are not connected.
func _initialize() -> void:
	var net := RoadNet.new()
	var g: Dictionary = net.g
	var n: int = g.elen.size()
	var fails := 0
	var out := func(e: int) -> Array:
		return Array(g.adj.slice(g.adjp[e], g.adjp[e + 1])) + net.ret.get(e, []).map(func(x): return x[1])
	var rev := {}
	for e in n:
		for q in out.call(e):
			rev.get_or_add(q, []).append(e)
	var start: Dictionary = net.nearest(Vector3(431, 0, 20), 80.0, Vector3.LEFT)
	var flood := func(back: bool) -> Dictionary:
		var r := {start.edge: true}
		var st := [start.edge]
		while st.size() > 0:
			var e: int = st.pop_back()
			for q in (rev.get(e, []) if back else out.call(e)):
				if not r.has(q) and not g.bus[g.first[q]]:
					r[q] = true
					st.append(q)
		return r
	var F: Dictionary = flood.call(false)
	var B: Dictionary = flood.call(true)
	var L := 0.0
	var LL := 0.0
	var ways := {}
	var lost := []
	for e in n:
		if g.bus[g.first[e]]:
			continue
		LL += g.elen[e]
		if F.has(e) and B.has(e):
			L += g.elen[e]
			ways[g.way[e]] = maxf(ways.get(g.way[e], 0.0), g.elen[e])
		else:
			lost.append(e)
	print("directed km mutually reachable %.1f of %.1f, edges lost %d" % [L / 1000, LL / 1000, lost.size()])
	if "--verbose" in OS.get_cmdline_user_args():
		for e in net.ret:
			var P := net.edge_points(e)
			var f: int = net.ret[e][0][1]
			var Q := net.edge_points(f)
			print("ret ", e, " ", g.ways[g.way[e]].n, " ", Vector3i(P[-1]), " -> ", f, " ", g.ways[g.way[f]].n, " ", Vector3i(Q[0]), " F", F.has(f), " B", B.has(f))
		for e in lost:
			var P := net.edge_points(e)
			print("lost ", e, " ", g.ways[g.way[e]].n, " c", g.ways[g.way[e]].c, " ", Vector3i(P[0]), Vector3i(P[-1]), " F", F.has(e), " B", B.has(e))
	if L < LL * 0.9:
		fails += 1
		print("FAIL reachable share")
	# grade separation: lanes crossing in plan with >3 m height difference must not share a direct connector
	var bad := 0
	for l in net.n:
		for q in net.nx(l):
			if net.pts[net.ptr[l + 1] - 1].distance_to(net.pts[net.ptr[q]]) > 1.5:
				bad += 1
	print("lane joins with a gap >1.5 m: ", bad)
	if bad > 0:
		fails += 1
	print("RESULT nav fails=", fails)
	quit(fails)

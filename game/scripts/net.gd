class_name RoadNet extends RefCounted
## Lane graph (traffic) and directed edge graph (navigation), loaded from the pipeline output.
var g: Dictionary
var pts: PackedVector3Array
var ptr: PackedInt32Array
var cum := PackedFloat32Array()
var length := PackedFloat32Array()
var grid := {}
var n := 0
const C := 20.0
var wgrid := {}
var rev := {}
var win: Array
var ret := {}      # edge that leaves the finished area -> [edge that comes back in]
func _init() -> void:
	g = bytes_to_var(FileAccess.get_file_as_bytes("res://world/graph.var"))
	win = g.win
	pts = g.pts
	ptr = g.ptr
	n = ptr.size() - 1
	cum.resize(pts.size())
	length.resize(n)
	for l in n:
		var s := 0.0
		for i in range(ptr[l], ptr[l + 1]):
			if i > ptr[l]:
				s += pts[i].distance_to(pts[i - 1])
			cum[i] = s
			if g.con[l] == 0:
				var c := Vector2i(floori(pts[i].x / C), floori(pts[i].z / C))
				if not grid.has(c):
					grid[c] = PackedInt32Array()
				grid[c].append(l)
		length[l] = s
	for w in g.ways.size():
		var p: PackedVector3Array = g.ways[w].p
		for q in p:
			var c := Vector2i(floori(q.x / 50.0), floori(q.z / 50.0))
			if not wgrid.has(c):
				wgrid[c] = {}
			wgrid[c][w] = true
	_edges_of_area()
## The finished area cuts real streets. Every cut exit is paired with nearby cut entrances, nearest first, so a driver
## who leaves always comes back in, and every street remains reachable.
func _edges_of_area() -> void:
	var ne: int = g.adjp.size() - 1
	var pred := {}
	for e in ne:
		for k in range(g.adjp[e], g.adjp[e + 1]):
			if g.way[g.adj[k]] != g.way[e]:
				pred[g.adj[k]] = true
	var inn := []
	for f in ne:
		if not g.bus[g.first[f]] and border(edge_points(f)[0]) and not pred.has(f):
			inn.append(f)
	for e in ne:
		if g.bus[g.first[e]]:
			continue
		var q := edge_points(e)[-1]
		var through := false
		for k in range(g.adjp[e], g.adjp[e + 1]):
			through = through or g.way[g.adj[k]] != g.way[e] or not border(q)
		if through:
			continue
		var c := []
		var at_edge := border(q)
		for f in (inn if at_edge else range(ne)):
			if f == e or g.bus[g.first[f]]:
				continue
			var d := edge_points(f)[0].distance_to(q)
			if d < (1500.0 if at_edge else 260.0):
				c.append([d + (0.0 if g.ways[g.way[f]].n == g.ways[g.way[e]].n else 60.0), f])
		c.sort_custom(func(x, y): return x[0] < y[0])
		if c.size() > 0:
			ret[e] = c.slice(0, 40 if at_edge else 8)
func border_near(p: Vector3, d: float) -> bool:
	return p.x < win[0] + d or p.x > win[2] - d or p.z < win[1] + d or p.z > win[3] - d
func border(p: Vector3) -> bool:
	return absf(p.x - win[0]) < 12.0 or absf(p.x - win[2]) < 12.0 or absf(p.z - win[1]) < 12.0 or absf(p.z - win[3]) < 12.0
func at(l: int, s: float) -> Transform3D:
	var a := ptr[l]
	var b := ptr[l + 1] - 1
	s = clampf(s, 0.0, length[l])
	var lo := a
	var hi := b
	while hi - lo > 1:
		var m := (lo + hi) >> 1
		if cum[m] <= s:
			lo = m
		else:
			hi = m
	var d := pts[hi] - pts[lo]
	var k := (s - cum[lo]) / maxf(cum[hi] - cum[lo], 1e-4)
	var f := d.normalized() if d.length_squared() > 1e-6 else Vector3.RIGHT
	var r := f.cross(Vector3.UP).normalized()
	return Transform3D(Basis(f, r.cross(f), r), pts[lo] + d * k)
func nx(l: int) -> PackedInt32Array:
	return g.nx.slice(g.nxp[l], g.nxp[l + 1])
func cf(l: int) -> PackedInt32Array:
	return g.cf.slice(g.cfp[l], g.cfp[l + 1])
func nearest(p: Vector3, maxd := 25.0, heading := Vector3.ZERO, nobus := true) -> Dictionary:
	var best := {}
	var bd := maxd
	var c := Vector2i(floori(p.x / C), floori(p.z / C))
	var seen := {}
	var r := ceili(maxd / C)
	for i in range(-r, r + 1):
		for j in range(-r, r + 1):
			for l in grid.get(c + Vector2i(i, j), PackedInt32Array()):
				if seen.has(l) or (nobus and g.bus[l]):
					continue
				seen[l] = true
				for q in range(ptr[l], ptr[l + 1] - 1):
					var a := pts[q]
					var d := pts[q + 1] - a
					var t := clampf((p - a).dot(d) / maxf(d.length_squared(), 1e-5), 0, 1)
					var h := a + d * t
					var dd := Vector2(p.x - h.x, p.z - h.z).length() + absf(p.y - h.y) * 0.8
					if heading != Vector3.ZERO:
						dd += (1.0 - d.normalized().dot(heading)) * 6.0
					if dd < bd:
						bd = dd
						best = {"lane": l, "s": cum[q] + d.length() * t, "d": Vector2(p.x - h.x, p.z - h.z).length(), "p": h, "edge": g.edge[l], "dir": d.normalized()}
	return best
func way_near(p: Vector3) -> Dictionary:
	var c := Vector2i(floori(p.x / 50.0), floori(p.z / 50.0))
	var bd := 60.0
	var best := {}
	for i in range(-1, 2):
		for j in range(-1, 2):
			for w in wgrid.get(c + Vector2i(i, j), {}):
				var W: Dictionary = g.ways[w]
				var P: PackedVector3Array = W.p
				for q in P.size() - 1:
					var h := Geometry3D.get_closest_point_to_segment(p, P[q], P[q + 1])
					var d := h.distance_to(p) + (0.0 if W.n != "" else 6.0)
					if d < bd:
						bd = d
						best = W
	return best
## Dijkstra over directed edges honouring one-way streets and OSM turn restrictions.
func route(from_edge: int, to_edges: Array) -> PackedInt32Array:
	var dist := {from_edge: 0.0}
	var prev := {}
	var heap := [[0.0, from_edge]]
	var goal := {}
	for e in to_edges:
		goal[e] = true
	var first := true
	while not heap.is_empty():
		var top: Array = heap[0]
		var last: Array = heap.pop_back()
		if not heap.is_empty():
			heap[0] = last
			var i := 0
			while true:
				var a := i * 2 + 1
				if a >= heap.size():
					break
				if a + 1 < heap.size() and heap[a + 1][0] < heap[a][0]:
					a += 1
				if heap[a][0] >= heap[i][0]:
					break
				var t: Array = heap[a]
				heap[a] = heap[i]
				heap[i] = t
				i = a
		var e: int = top[1]
		if top[0] > dist[e]:
			continue
		if goal.has(e) and not first:
			var out := PackedInt32Array([e])
			while prev.has(e) and e != from_edge:
				e = prev[e]
				out.append(e)
			out.reverse()
			return out
		first = false
		var out_e := []
		for k in range(g.adjp[e], g.adjp[e + 1]):
			out_e.append([240.0 if ret.has(e) else 0.0, g.adj[k]])
		for r in ret.get(e, []):
			out_e.append([240.0 + r[0] / 8.0, r[1]])
		for x in out_e:
			var q: int = x[1]
			var pen: float = x[0]
			if g.bus[g.first[q]]:
				continue
			var nd: float = top[0] + g.elen[q] / maxf(g.espd[q], 10.0) + 0.6 + pen + (1.5 if g.rank[g.first[q]] >= 11 else 0.0)
			if nd < dist.get(q, 1e18):
				dist[q] = nd
				prev[q] = e
				heap.append([nd, q])
				var i := heap.size() - 1
				while i > 0 and heap[(i - 1) >> 1][0] > heap[i][0]:
					var t: Array = heap[i]
					heap[i] = heap[(i - 1) >> 1]
					heap[(i - 1) >> 1] = t
					i = (i - 1) >> 1
	return PackedInt32Array()
func edge_points(e: int) -> PackedVector3Array:
	var l: int = g.first[e] + (g.nl[e] - 1) / 2
	return pts.slice(ptr[l], ptr[l + 1])
func edges_near(p: Vector3) -> Array:
	var r := []
	for h in [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]:
		var q := nearest(p, 60.0, h)
		if not q.is_empty() and not r.has(q.edge):
			r.append(q.edge)
	return r

## Distance along an edge of the point closest to p.
func along(e: int, p: Vector3) -> float:
	var P := edge_points(e)
	var bd := 1e18
	var s := 0.0
	var r := 0.0
	for i in P.size() - 1:
		var c := Geometry3D.get_closest_point_to_segment(p, P[i], P[i + 1])
		var d := c.distance_squared_to(p)
		if d < bd:
			bd = d
			r = s + c.distance_to(P[i])
		s += P[i].distance_to(P[i + 1])
	return r
func nearest_on(e: int, p: Vector3) -> Vector3:
	var P := edge_points(e)
	var b := P[0]
	for q in P:
		if q.distance_to(p) < b.distance_to(p):
			b = q
	return b

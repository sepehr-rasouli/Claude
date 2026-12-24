class_name Pilot extends RefCounted
## Test driver: follows a navigation route using only the pedal and steering inputs a player has.
var net: RoadNet
var car: Car
var path := PackedVector3Array()
var i := 0
var vmax := 14.0
var done := false
var cut := false
var off := 0.0
var still := 0.0
var back := 0.0
var backs := 0
func _init(n: RoadNet, c: Car) -> void:
	net = n
	car = c
func follow(edges: PackedInt32Array, stop_at := Vector3.INF) -> void:
	path = PackedVector3Array()
	i = 0
	done = false
	cut = false
	for k in edges.size():
		if k > 0 and net.ret.has(edges[k - 1]):
			cut = true
			break
		var q := net.edge_points(edges[k])
		if path.size() > 0:      # curve through the junction instead of cutting its corner
			var a := path[-1]
			var u := (a - path[-2]).normalized() if path.size() > 1 else (q[0] - a).normalized()
			var w := (q[1] - q[0]).normalized()
			var h := a.distance_to(q[0]) * 0.42
			for s in range(1, 6):
				path.append(a.bezier_interpolate(a + u * h, q[0] - w * h, q[0], s / 6.0))
		path.append_array(q)
	if stop_at != Vector3.INF and not cut:
		var b := 0
		var last_start := maxi(0, path.size() - net.edge_points(edges[-1]).size())
		var bd := 1e9
		for k in range(last_start, path.size()):
			if path[k].distance_to(stop_at) < bd:
				bd = path[k].distance_to(stop_at)
				b = k
		path = path.slice(0, maxi(b + 1, 3))
func step(gap := 1e9, gv := 0.0) -> void:
	if done or path.size() < 2:
		car.throttle = 0.0
		car.brake = 1.0
		car.steer_in = 0.0
		return
	var dt := car.get_process_delta_time()
	if back > 0.0:      # three-point manoeuvre, like any driver who ran out of room
		back -= dt
		car.gear = -1
		car.throttle = 0.35 if car.speed > -2.0 else 0.0
		car.brake = 0.0
		car.steer_in = -car.steer_in if back > 2.95 else car.steer_in
		if back <= 0.0:
			car.gear = 1
		return
	still = still + dt if absf(car.speed) < 0.3 and gap > 3.0 else 0.0
	if still > 3.0:
		still = 0.0
		back = 3.0
		backs += 1
	var p := car.global_position
	var bd := 1e9      # closest segment within the next few metres; tolerant of tight, folded joins
	var run := 0.0
	var j := i
	while j < path.size() - 1 and run < 14.0:
		var c := Geometry3D.get_closest_point_to_segment(p, path[j], path[j + 1])
		var dd := c.distance_to(p)
		if dd < bd - 0.02 or (dd < bd + 0.02 and dd < 1.0):
			bd = dd
			i = j
		run += path[j].distance_to(path[j + 1])
		j += 1
	var h := Geometry3D.get_closest_point_to_segment(p, path[i], path[i + 1])
	off = Vector2(p.x - h.x, p.z - h.z).length()
	var look := 4.5 + absf(car.speed) * 0.55
	var k := i
	var rem := look
	var t := h
	while k < path.size() - 1:
		var d := t.distance_to(path[k + 1])
		if d >= rem:
			t = t.move_toward(path[k + 1], rem)
			break
		rem -= d
		t = path[k + 1]
		k += 1
	var loc := car.global_transform.affine_inverse() * (t + Vector3.UP * 0.3)
	var ld := maxf(Vector2(loc.x, loc.z).length(), 2.0)
	var curv := 2.0 * loc.z / (ld * ld)
	car.steer_in = clampf(car.want_input(atan(curv * car.geo.wb)), -1, 1)
	# speed from curvature ahead and remaining distance
	var v := vmax
	var s := 0.0
	var a := h
	k = i
	while k < path.size() - 2 and s < 60.0:
		s += a.distance_to(path[k + 1])
		a = path[k + 1]
		var u := (path[k + 1] - path[k])
		var w := (path[k + 2] - path[k + 1])
		var an := absf(Vector2(u.x, u.z).angle_to(Vector2(w.x, w.z)))
		var R := (u.length() + w.length()) * 0.5 / maxf(an, 0.001)
		v = minf(v, sqrt(pow(sqrt(2.0 * maxf(R, 3.5)), 2) + 2.0 * 2.2 * maxf(0.0, s - 3.0)))
		k += 1
	if k >= path.size() - 2:
		s += a.distance_to(path[-1])
		v = minf(v, maxf(sqrt(maxf(0.0, 2.0 * 1.6 * (s - 1.0))), 4.0 if cut else 0.0))
		if s < 2.5 or (i >= path.size() - 2 and h.distance_to(path[-1]) < 2.0):
			done = true
	if gap < 1e8:
		v = minf(v, sqrt(maxf(0.0, 2.0 * 2.0 * (gap - 4.0))) + gv * 0.8)
	var e := v - car.speed
	car.throttle = clampf(e * 0.45 + 0.12, 0.0, 0.9) if e > -0.3 else 0.0
	car.brake = clampf(-e * 0.28, 0.0, 1.0) if e < -0.6 else 0.0
	if v < 0.3:
		car.brake = 0.6

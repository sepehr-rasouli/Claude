extends SceneTree
## Lists solid shapes that cut into any lane's swept car width. --box=x0,x1 (metres east) limits the area; reports body, shape type and place.
var m: Node3D
var n := 0
var L := []
var i := 0
var hits := {}
var bad := 0
var o := {}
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
		m.traffic.cap = 0
		m.traffic.veh.clear()
		m.set_physics_process(false)
		m.set_process(false)
		var b: PackedStringArray = o.get("box", "-700,5400").split(",")
		var net: RoadNet = m.net
		var cells := {}
		for l in net.n:
			if net.g.con[l] != 0:
				continue
			for k in range(net.ptr[l], net.ptr[l + 1] - 1):
				var p: Vector3 = net.pts[k]
				var q: Vector3 = net.pts[k + 1]
				if p.x < float(b[0]) or p.x >= float(b[1]) or p.distance_to(q) < 0.3 or net.border(p):
					continue
				var steps := maxi(1, int(p.distance_to(q) / 2.0))
				for s in steps:
					cells.get_or_add(Vector2i(floori(p.x / 200.0), floori(p.z / 200.0)), []).append([p.lerp(q, float(s) / steps), q - p, l])
		for c in cells:
			L.append(cells[c])
		m.car.global_position.y += 500.0
		m.car.freeze = true
	if n < 3:
		return false
	if i >= L.size():
		for h in hits:
			print("HIT ", h, " x", hits[h][0], " at ", hits[h][1])
		print("RESULT lane-clearance blocked samples=", bad, " distinct=", hits.size())
		quit(mini(hits.size(), 1))
		return true
	if n % 3 == 0:
		m.world.update(L[i][0][0], Vector3.ZERO, true)
	elif n % 3 == 2:
		var sh := BoxShape3D.new()
		sh.size = Vector3(1.5, 0.9, 1.7)
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = sh
		q.collision_mask = 0xFFFFFFFF
		for e in L[i]:
			var d: Vector3 = (e[1] as Vector3).normalized()
			q.transform = Transform3D(Basis.looking_at(d, Vector3.UP) * Basis(Vector3.UP, PI / 2), e[0] + Vector3.UP * 0.80)
			var r: Array = m.get_world_3d().direct_space_state.intersect_shape(q, 4)
			for h in r:
				if h.collider == m.car or h.collider is RigidBody3D:
					continue
				bad += 1
				var t := "%s/%s" % [h.collider.name, PhysicsServer3D.shape_get_type(PhysicsServer3D.body_get_shape(h.rid, h.shape))]
				var key := "%s %d,%d" % [t, roundi(e[0].x / 6.0) * 6, roundi(e[0].z / 6.0) * 6]
				hits[key] = [hits.get(key, [0])[0] + 1, e[0]]
		i += 1
	return false

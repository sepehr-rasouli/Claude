extends SceneTree
## Offline baker: turns pipeline/*.bin into compressed Godot resources under res://world.
## godot --headless --path game -s tools/bake.gd [-- chunks=i/n | shared]
const VTYPES := ["sedan_s", "hatch", "sedan_m", "sedan_l", "suv", "pickup", "van", "bus"]
const RANGE := {"plane": 420.0, "pine": 480.0, "shrub": 130.0, "lamp": 420.0, "pole": 240.0, "signal": 260.0, "bin": 120.0, "kiosk": 260.0, "shelter": 260.0, "barrier": 260.0, "slab": 80.0, "manhole": 60.0, "ac": 130.0, "cooler": 280.0, "dish": 220.0, "tank": 280.0}
var props := {}
func rd(p: String) -> Variant:
	return bytes_to_var(FileAccess.get_file_as_bytes(p))
func mat(n: String) -> Material:
	return load("res://materials/%s.tres" % n)
func surf(m: ArrayMesh, a: Variant, mt: Material, comp := true, lods := false) -> void:
	if a == null:
		return
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = a.p
	arr[Mesh.ARRAY_NORMAL] = a.n
	arr[Mesh.ARRAY_TEX_UV] = a.uv
	arr[Mesh.ARRAY_TEX_UV2] = a.uv2
	arr[Mesh.ARRAY_INDEX] = a.i
	arr[Mesh.ARRAY_COLOR] = a.c
	var fl := Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES if comp else 0
	if lods:
		var im := ImporterMesh.new()
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, mt, "", fl)
		im.generate_lods(40.0, 0.0, [])
		im.get_mesh(m)
	else:
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, fl)
		m.surface_set_material(m.get_surface_count() - 1, mt)
func one(a: Variant, mt: Material, comp := true, lods := false) -> ArrayMesh:
	var m := ArrayMesh.new()
	surf(m, a, mt, comp, lods)
	return m
func make_mats() -> void:
	DirAccess.make_dir_recursive_absolute("res://materials")
	var t := func(n: String) -> Resource: return load("res://textures/%s.png" % n)
	var defs := {"ground": {"alb": "ground_a", "nrm": "ground_n", "noise_tex": "noise"}, "marks": {"alb": "ground_a", "nrm": "ground_n", "noise_tex": "noise"}, "facade": {"alb": "facade_a", "nrm": "facade_n", "gnd": "ground_a", "noise_tex": "noise"}, "detail": {"signs": "signs", "noise_tex": "noise"}, "sign": {"dirs": "roadsigns", "plates": "plates"}, "prop": {"noise_tex": "noise"}, "tile": {"art": "art", "noise_tex": "noise"}, "leaf": {"tex": "leaves"}, "tower": {"alb": "marble_a", "nrm": "marble_n", "noise_tex": "noise"}, "vehicle": {"noise_tex": "noise", "plates": "carplates"}, "skyline": {"noise_tex": "noise"}}
	for k in defs:
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/%s.gdshader" % k)
		for u in defs[k]:
			m.set_shader_parameter(u, t.call(defs[k][u]))
		if k == "marks":
			m.render_priority = 1
		ResourceSaver.save(m, "res://materials/%s.tres" % k)
	var p: ShaderMaterial = load("res://materials/leaf.tres").duplicate()
	p.set_shader_parameter("evergreen", 1.0)
	ResourceSaver.save(p, "res://materials/pine.tres")
	var g: ShaderMaterial = load("res://materials/vehicle.tres").duplicate()
	g.shader = load("res://shaders/car_glass.gdshader")
	ResourceSaver.save(g, "res://materials/car_glass.tres")
func shared() -> void:
	make_mats()
	DirAccess.make_dir_recursive_absolute("res://world/near")
	DirAccess.make_dir_recursive_absolute("res://world/shell")
	DirAccess.make_dir_recursive_absolute("res://world/lib")
	var sv := func(r: Resource, n: String) -> void: ResourceSaver.save(r, "res://world/lib/%s.res" % n, ResourceSaver.FLAG_COMPRESS)
	var tw: Dictionary = rd("res://data/tower.bin")
	var tm := ArrayMesh.new()
	surf(tm, tw.marble, mat("tower"), false, true)
	sv.call(tm, "tower")
	sv.call(one(tw.tile, mat("prop"), false), "tower_tile")
	var shp := one(tw.marble, null, false).create_trimesh_shape()
	sv.call(shp, "tower_shape")
	var pr: Dictionary = rd("res://data/props.bin")
	for k in pr:
		var m := one(pr[k].s, mat("prop"))
		if pr[k].has("leaf"):
			surf(m, pr[k].leaf, mat("pine" if k.begins_with("pine") else "leaf"))
		if pr[k].has("art"):
			surf(m, pr[k].art, mat("tile"), false)
		sv.call(m, "p_" + k)
		if k in ["utgate", "sqdome", "metro", "brt"]:
			sv.call(m.create_trimesh_shape(), "p_%s_shape" % k)
	var v: Dictionary = rd("res://data/vehicles.bin")
	var meta := {}
	for k in v:
		if k == "people":
			for i in v[k].size():
				sv.call(one(v[k][i], mat("vehicle")), "person_%d" % i)
		elif k == "moto":
			sv.call(one(v[k].body, mat("vehicle"), false), "v_moto")
			sv.call(one(v[k].park, mat("vehicle"), false), "v_moto_park")
		else:
			var d: Dictionary = v[k]
			var b := one(d.body, mat("vehicle"), false)
			var full := b.duplicate()
			surf(full, d.glass, mat("vehicle"), false)
			sv.call(b, "v_%s_body" % k)
			sv.call(one(d.glass, mat("car_glass"), false), "v_%s_glass" % k)
			sv.call(one(d.wheel, mat("vehicle"), false), "v_%s_wheel" % k)
			sv.call(full, "v_%s" % k)
			var st := SurfaceTool.new()
			var pk := ArrayMesh.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			st.append_from(b, 0, Transform3D())
			st.append_from(one(d.glass, null, false), 0, Transform3D())
			var wm := one(d.wheel, null, false)
			for x in [d.fx, d.rx]:
				for s in [1.0, -1.0]:
					st.append_from(wm, 0, Transform3D(Basis(), Vector3(x, d.wr, s * (d.W * 0.5 - 0.11))))
			st.commit(pk)
			pk.surface_set_material(0, mat("vehicle"))
			sv.call(pk, "v_%s_parked" % k)
			sv.call(one(d.low, mat("vehicle"), false), "v_%s_low" % k)
			if d.has("cabin"):
				sv.call(one(d.cabin, mat("vehicle"), false), "v_%s_cabin" % k)
				sv.call(one(d.steer, mat("vehicle"), false), "v_%s_steer" % k)
			meta[k] = {"L": d.L, "W": d.W, "H": d.H, "wb": d.wb, "fx": d.fx, "rx": d.rx, "wr": d.wr, "anchors": d.get("anchors", {})}
	var w: Dictionary = rd("res://data/world.bin")
	sv.call(one(w.sky, mat("skyline"), false), "skyline")
	sv.call(one(rd("res://data/outer.bin"), mat("ground"), false), "outer")
	for i in w.far:
		sv.call(one(rd("res://data/farground_%d.bin" % i), mat("ground"), false), "farground_%d" % i)
	w.erase("sky")
	w["vehicles"] = meta
	w["places"] = rd("res://data/places.bin")
	var f := FileAccess.open("res://world/index.var", FileAccess.WRITE)
	f.store_var(w)
	f.close()
	f = FileAccess.open("res://world/graph.var", FileAccess.WRITE)
	f.store_buffer(FileAccess.get_file_as_bytes("res://data/graph.bin"))
	f.close()
func inst(d: Dictionary, key: String, xf: Array, cols: Array, custom: Array, org: Vector3) -> void:
	# Instances are grouped by 25 m cell in one buffer: 12 transform + 4 colour + 4 custom floats each (world space).
	var cells := {}
	for i in xf.size():
		var p: Vector3 = xf[i].origin + org
		var c := Vector2i(floori(p.x / 25.0), floori(p.z / 25.0))
		if not cells.has(c):
			cells[c] = PackedInt32Array()
		cells[c].append(i)
	var bf := PackedFloat32Array()
	bf.resize(20 * xf.size())
	var o := 0
	var tab := {}
	for c in cells:
		tab[c] = Vector2i(o, cells[c].size() * 20)
		for i in cells[c]:
			var t: Transform3D = xf[i]
			t.origin += org
			for r in 3:
				bf[o] = t.basis.x[r]
				bf[o+1] = t.basis.y[r]
				bf[o+2] = t.basis.z[r]
				bf[o+3] = t.origin[r]
				o += 4
			var q: Color = cols[i]
			bf[o] = q.r
			bf[o+1] = q.g
			bf[o+2] = q.b
			bf[o+3] = 1.0
			o += 4
			q = custom[i]
			bf[o] = q.r
			bf[o+1] = q.g
			bf[o+2] = q.b
			bf[o+3] = q.a
			o += 4
	d[key] = [tab, bf]
func shape(body: StaticBody3D, sh: Shape3D, xf: Transform3D, root: Node) -> void:
	var c := CollisionShape3D.new()
	c.shape = sh
	c.transform = xf
	body.add_child(c)
	c.owner = root
const PAL := [Color(0.80, 0.80, 0.78), Color(0.80, 0.80, 0.78), Color(0.78, 0.78, 0.77), Color(0.30, 0.31, 0.33), Color(0.46, 0.47, 0.49), Color(0.05, 0.05, 0.055), Color(0.05, 0.05, 0.055), Color(0.34, 0.05, 0.05), Color(0.07, 0.12, 0.24), Color(0.36, 0.31, 0.24), Color(0.52, 0.49, 0.42), Color(0.10, 0.20, 0.17)]
func chunk(f: String) -> void:
	var d: Dictionary = rd("res://data/chunks/" + f)
	var id := f.get_basename()
	if d.shell != null:
		ResourceSaver.save(one(d.shell, mat("facade")), "res://world/shell/%s.res" % id, ResourceSaver.FLAG_COMPRESS)
	if d.ground == null:
		return
	var root := Node3D.new()
	root.name = "C" + id
	var add := func(a: Variant, m: String, n: String, rng: float, sh: bool) -> void:
		if a == null:
			return
		var i := MeshInstance3D.new()
		i.mesh = one(a, mat(m))
		i.name = n
		i.visibility_range_end = rng
		i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if sh else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(i)
		i.owner = root
	add.call(d.ground, "ground", "Ground", 0.0, false)
	add.call(d.marks, "marks", "Marks", 330.0, false)
	add.call(d.detail, "detail", "Detail", 330.0, false)
	add.call(d.signs, "sign", "Signs", 330.0, false)
	add.call(d.art, "tile", "Art", 520.0, true)
	var body := StaticBody3D.new()
	body.name = "Body"
	body.collision_layer = 1
	root.add_child(body)
	body.owner = root
	var cs := ConcavePolygonShape3D.new()
	cs.backface_collision = true
	cs.set_faces(d.col)
	shape(body, cs, Transform3D(), root)
	var ob := StaticBody3D.new()
	ob.name = "Objects"
	ob.collision_layer = 2
	root.add_child(ob)
	ob.owner = root
	var meta: Dictionary = props.vehicles
	var sh := {}
	for t in {"plane": 0.17, "pine": 0.17, "lamp": 0.11, "pole": 0.15, "signal": 0.09}.keys():
		var c := CylinderShape3D.new()
		c.radius = {"plane": 0.17, "pine": 0.17, "lamp": 0.11, "pole": 0.15, "signal": 0.09}[t]
		c.height = 3.0
		sh[t] = [c, 1.5]
	const BOX := {"bin": Vector3(1.3, 1.15, 0.85), "kiosk": Vector3(3.0, 2.6, 1.9), "barrier": Vector3(2.0, 0.82, 0.55), "shelter": Vector3(3.8, 2.4, 0.2), "saqqa": Vector3(1.7, 2.6, 0.7), "bench": Vector3(2.2, 0.9, 0.7), "planter": Vector3(1.3, 0.8, 0.8), "charity": Vector3(0.45, 1.4, 0.35), "postbox": Vector3(0.55, 1.5, 0.5), "phone": Vector3(1.0, 2.2, 0.8), "bollard": Vector3(0.28, 0.9, 0.28), "cart": Vector3(1.7, 1.1, 0.9), "bookstall": Vector3(3.0, 1.2, 0.9), "atm": Vector3(0.9, 1.9, 0.7), "speedcam": Vector3(0.3, 3.4, 0.3), "hydrant": Vector3(0.3, 0.8, 0.3), "poster0": Vector3(1.3, 2.5, 0.25), "poster1": Vector3(1.3, 2.5, 0.25), "poster2": Vector3(1.3, 2.5, 0.25), "poster3": Vector3(1.3, 2.5, 0.25), "fbpier": Vector3(0.62, 5.4, 0.62)}
	for t in BOX:
		var c := BoxShape3D.new()
		c.size = BOX[t]
		sh[t] = [c, c.size.y * 0.5]
	for t in ["utgate", "sqdome", "metro", "brt"]:
		sh[t] = [load("res://world/lib/p_%s_shape.res" % t), 0.0]
	var field := {}
	for t in d.props:
		var a: PackedFloat32Array = d.props[t]
		var by := {}
		var n := a.size() / 6
		for i in n:
			var p := Vector3(a[i*6], a[i*6+1], a[i*6+2])
			var b := Basis(Vector3.UP, a[i*6+3]).scaled(Vector3.ONE * a[i*6+4])
			var v := a[i*6+5]
			var key: String = t
			var c := Color(v, 0, 0, 0)
			if t == "parked":
				key = ["sedan_s", "sedan_s", "sedan_s", "sedan_m", "sedan_m", "sedan_l", "sedan_l", "hatch", "hatch", "suv", "pickup", "hatch"][int(v * 11.99)]
			if not by.has(key):
				by[key] = [[], [], []]
			by[key][0].append(Transform3D(b, p))
			by[key][1].append(PAL[int(fmod(v * 97.0, 1.0) * 11.99)] if t in ["parked", "motopark"] else Color.WHITE)
			by[key][2].append(Color(0, 0, 0, fmod(v * 53.0, 1.0)) if t in ["parked", "motopark"] else c)
			if t == "parked":
				var bx := BoxShape3D.new()
				var q: Dictionary = meta[key]
				bx.size = Vector3(q.L - 0.1, q.H - 0.3, q.W)
				shape(ob, bx, Transform3D(b, p + Vector3(0, q.H * 0.5 + 0.12, 0)), root)
			elif sh.has(t):
				shape(ob, sh[t][0], Transform3D(Basis(Vector3.UP, a[i*6+3]), p + Vector3(0, sh[t][1], 0)), root)
		for key in by:
			inst(field, ("parked_" + key) if t == "parked" else t, by[key][0], by[key][1], by[key][2], Vector3(d.org[0], 0, d.org[2]))
	root.set_meta("inst", field)
	var ps := PackedScene.new()
	ps.pack(root)
	ResourceSaver.save(ps, "res://world/near/%s.scn" % id, ResourceSaver.FLAG_COMPRESS)
	root.free()
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var t := Time.get_ticks_msec()
	if a.is_empty() or a[0] == "shared":
		shared()
	var f := FileAccess.open("res://world/index.var", FileAccess.READ)
	props = f.get_var()
	f.close()
	var fs := DirAccess.get_files_at("res://data/chunks")
	var k := 0
	var n := 1
	if not a.is_empty() and a[0].begins_with("chunks="):
		var s := a[0].trim_prefix("chunks=").split("/")
		k = int(s[0])
		n = int(s[1])
	if a.is_empty() or a[0] != "shared":
		for i in fs.size():
			if i % n == k:
				chunk(fs[i])
	print("bake done ", a, " ", Time.get_ticks_msec() - t, " ms")
	quit()

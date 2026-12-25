extends SceneTree
## Lines up street furniture from data/props.bin for a look. --out=file.png --items=a,b,c --gap=4 --h=2.2 --d=9 --night
var o := {}
var n := 0
func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=")
		o[kv[0].trim_prefix("--")] = kv[1] if kv.size() > 1 else "1"
	var baker = load("res://tools/bake.gd")
	var P: Dictionary = bytes_to_var(FileAccess.get_file_as_bytes("res://data/props.bin"))
	var x := 0.0
	var L: PackedStringArray = o.items.split(",")
	var gap := float(o.get("gap", 4.0))
	for k in L:
		var m := ArrayMesh.new()
		for q in ["s", "art", "leaf"]:
			if P[k].has(q) and P[k][q] != null:
				var a: Dictionary = P[k][q]
				var arr := []
				arr.resize(Mesh.ARRAY_MAX)
				arr[Mesh.ARRAY_VERTEX] = a.p
				arr[Mesh.ARRAY_NORMAL] = a.n
				arr[Mesh.ARRAY_TEX_UV] = a.uv
				arr[Mesh.ARRAY_TEX_UV2] = a.uv2
				arr[Mesh.ARRAY_INDEX] = a.i
				arr[Mesh.ARRAY_COLOR] = a.c
				m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
				var mt := ShaderMaterial.new()
				mt.shader = load("res://shaders/%s.gdshader" % {"s": "prop", "art": "tile", "leaf": "leaf"}[q])
				mt.set_shader_parameter("noise_tex", load("res://textures/noise.png"))
				mt.set_shader_parameter("art", load("res://textures/art.png"))
				mt.set_shader_parameter("tex", load("res://textures/leaves.png"))
				m.surface_set_material(m.get_surface_count() - 1, mt)
		var i := MeshInstance3D.new()
		i.mesh = m
		i.position.x = x
		i.rotation.y = float(o.get("rot", 0.0))
		root.add_child(i)
		x += gap
	var w := WorldEnvironment.new()
	w.environment = Environment.new()
	w.environment.background_mode = Environment.BG_COLOR
	w.environment.background_color = Color(0.62, 0.72, 0.82)
	w.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	w.environment.ambient_light_color = Color(0.7, 0.75, 0.85)
	w.environment.ambient_light_energy = 0.7
	root.add_child(w)
	var s := DirectionalLight3D.new()
	s.rotation = Vector3(-0.8, 0.5, 0)
	s.light_energy = 1.5
	root.add_child(s)
	var g := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(200, 200)
	g.mesh = pm
	g.position.y = -0.01
	root.add_child(g)
	var c := Camera3D.new()
	c.fov = float(o.get("fov", 45.0))
	root.add_child(c)
	c.look_at_from_position(Vector3((x - gap) * 0.5 + float(o.get("cx", 1.5)), float(o.get("h", 2.2)), float(o.get("d", 9.0))), Vector3((x - gap) * 0.5, float(o.get("ty", 1.2)), 0))
func _process(_d: float) -> bool:
	n += 1
	if n == 6:
		root.get_texture().get_image().save_png(o.out)
		return true
	return false

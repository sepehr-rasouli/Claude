extends SceneTree
## Dev viewer for one vehicle without the world: out.png kind cam(cockpit|x,y,z) [hide]
var c: Car
var cam := Camera3D.new()
var n := 0
var a: PackedStringArray
func _initialize() -> void:
	a = OS.get_cmdline_user_args()
	var env := Env.new()
	env.time_h = 10.0
	env.time_scale = 0.0
	root.add_child(env)
	var b := StaticBody3D.new()
	var s := CollisionShape3D.new()
	s.shape = WorldBoundaryShape3D.new()
	b.add_child(s)
	var g := MeshInstance3D.new()
	var p := PlaneMesh.new()
	p.size = Vector2(300, 300)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.16, 0.16, 0.165)
	p.material = m
	g.mesh = p
	b.add_child(g)
	root.add_child(b)
	for i in 8:
		var w := MeshInstance3D.new()
		var bx := BoxMesh.new()
		bx.size = Vector3(3, 6, 3)
		w.mesh = bx
		w.position = Vector3(40, 3, -28 + i * 8)
		root.add_child(w)
	c = Car.new()
	root.add_child(c)
	root.add_child(cam)
	cam.near = 0.05
func _process(_d: float) -> bool:
	n += 1
	if n == 1:
		c.setup(a[1], load("res://world/index.var").vehicles if ResourceLoader.exists("res://world/index.var") else World.new().idx.vehicles)
		c.place(Vector3.ZERO, 0.0)
		cam.current = true
	if a.size() > 3:
		for h in a[3].split(","):
			if c.get(h):
				c.get(h).visible = false
	if a[2] == "cockpit":
		cam.global_transform = c.global_transform * Transform3D(Basis(Vector3.UP, -PI / 2) * Basis(Vector3.RIGHT, -0.045), Car.v3(c.geo.anchors.eye))
		cam.fov = 66
		c.gmat.set_shader_parameter("inside", 1.0)
		c.gauges.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		c.gauges.get_child(0).queue_redraw()
	else:
		var q := a[2].split(",")
		cam.position = Vector3(float(q[0]), float(q[1]), float(q[2]))
		cam.look_at(Vector3(0, 0.65, 0))
		cam.fov = 40
	if n > 30:
		root.get_texture().get_image().save_png(a[0])
		return true
	return false

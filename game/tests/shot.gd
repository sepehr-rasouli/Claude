extends SceneTree
## Dev viewer: godot --path game -s tests/shot.gd -- out.png hour weather day x y z yaw pitch [fov]
var n := 0
var w: World
var a: PackedStringArray
var cam := Camera3D.new()
var env: Env
func _initialize() -> void:
	a = OS.get_cmdline_user_args()
	env = Env.new()
	env.time_h = float(a[1])
	env.weather = int(a[2])
	env.day = int(a[3])
	env.time_scale = 0.0
	env.skyline = load("res://materials/skyline.tres")
	root.add_child(env)
	w = World.new()
	w.radius = 330.0
	root.add_child(w)
	root.add_child(cam)
	cam.current = true
	cam.near = 0.1
	cam.far = 60000.0
	cam.fov = float(a[9]) if a.size() > 9 else 62.0
	cam.position = Vector3(float(a[4]), float(a[5]), float(a[6]))
	cam.rotation = Vector3(deg_to_rad(float(a[8])), deg_to_rad(float(a[7])), 0)
func _process(_d: float) -> bool:
	n += 1
	w.update(cam.position, Vector3.ZERO, n == 1)
	w.refresh(cam.position, true)
	if n > 6 and w.pending.is_empty() and w.loaded.size() > 0:
		n += 1000
	if n > 7030:
		root.get_texture().get_image().save_png(a[0])
		print("saved ", a[0], " chunks ", w.loaded.size(), " draws ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " prims ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
		return true
	return false

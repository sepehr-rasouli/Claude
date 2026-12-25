class_name World extends Node3D
## Streams 200 m chunks around the focus with threaded loads. Building shells stream in a wider ring (SHELL_R), the ground skirt is resident.
var idx: Dictionary
var loaded := {}
var pending := {}
var shells := Node3D.new()
var radius := 420.0
var ch := 200.0
var win: Array
var ready_near := false
var near_keys := {}
var shell_keys := {}
var shell_on := {}
var shell_wait := {}
var shell_t := 0
var load_ms := 0
var lod := 1.0
var fields := []
var fi := 0
var peak_loaded := 0
func _init() -> void:
	name = "World"
	idx = FileAccess.open("res://world/index.var", FileAccess.READ).get_var()
	ch = idx.ch
	win = idx.win
func lib(n: String) -> Resource:
	return load("res://world/lib/%s.res" % n)
func org(k: Vector2i) -> Vector3:
	return Vector3((k.x + 0.5) * ch, 0, -(k.y + 0.5) * ch)
func _ready() -> void:
	_fields()
	add_child(shells)
	var add := func(m: Mesh, n: String, sh: bool) -> MeshInstance3D:
		var i := MeshInstance3D.new()
		i.mesh = m
		i.name = n
		i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if sh else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(i)
		return i
	add.call(lib("skyline"), "Skyline", false)
	add.call(lib("outer"), "Outer", false)
	for i in idx.far:
		add.call(lib("farground_%d" % i), "FarGround%d" % i, false)
	add.call(lib("tower"), "Tower", true)
	add.call(lib("tower_tile"), "TowerTile", false)
	var b := StaticBody3D.new()
	b.collision_layer = 2
	var c := CollisionShape3D.new()
	c.shape = lib("tower_shape")
	b.add_child(c)
	add_child(b)
	for n in ["Tower", "TowerTile"]:
		(get_node(n) as Node3D).position.y = 0.15
	b.position.y = 0.15
	for k in idx.chunks:
		var v := Vector2i(k[0], k[1])
		if ResourceLoader.exists("res://world/shell/%d_%d.res" % [v.x, v.y]):
			shell_keys[v] = true
		if ResourceLoader.exists("res://world/near/%d_%d.scn" % [v.x, v.y]):
			near_keys[v] = true
func in_win(v: Vector2i) -> bool:
	var o := org(v)
	return o.x > win[0] - ch and o.x < win[2] + ch and o.z > win[1] - ch and o.z < win[3] + ch
const SHELL_R := 1500.0
func shells_update(p: Vector3, block: bool) -> void:
	shell_t += 1
	for k in shell_wait.keys():
		var path := "res://world/shell/%d_%d.res" % [k.x, k.y]
		if block and dist(k, p) < 700.0 or ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_LOADED:
			_shell(k, ResourceLoader.load_threaded_get(path))
			shell_wait.erase(k)
			if not block:
				break
	if not block and shell_t % 15 != 0:
		return
	for k in shell_keys:
		var d := dist(k, p)
		if d < SHELL_R and not shell_on.has(k) and not shell_wait.has(k):
			var path := "res://world/shell/%d_%d.res" % [k.x, k.y]
			if block and d < 700.0:
				_shell(k, load(path))
			elif shell_wait.size() < 6 or block:
				ResourceLoader.load_threaded_request(path)
				shell_wait[k] = true
		elif d > SHELL_R + 200.0 and shell_on.has(k):
			(shell_on[k] as Node).queue_free()
			shell_on.erase(k)
func _shell(k: Vector2i, m: Mesh) -> void:
	var i := MeshInstance3D.new()
	i.mesh = m
	i.position = org(k)
	i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if in_win(k) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shells.add_child(i)
	shell_on[k] = i
func dist(k: Vector2i, p: Vector3) -> float:
	var o := org(k)
	return Vector2(maxf(absf(p.x - o.x) - ch * 0.5, 0), maxf(absf(p.z - o.z) - ch * 0.5, 0)).length()
func update(p: Vector3, vel: Vector3, block := false) -> void:
	shells_update(p, block)
	var ahead := p + vel * 4.0                    # prefetch in the direction of travel
	if block:      # a teleport must not outrun chunks that are still loading in the background
		for k in pending.keys():
			if dist(k, p) < 60.0:
				var path: String = pending[k]
				pending.erase(k)
				_put(k, ResourceLoader.load_threaded_get(path))
	var want := []
	for k in near_keys:
		var d := minf(dist(k, p), dist(k, ahead))
		if d < radius and not loaded.has(k) and not pending.has(k):
			want.append([d, k])
		elif loaded.has(k) and dist(k, p) > radius + 90.0 and dist(k, ahead) > radius + 90.0:
			(loaded[k] as Node).queue_free()
			loaded.erase(k)
	want.sort_custom(func(a, b): return a[0] < b[0])
	for w in want:
		if pending.size() >= 4 and not block:
			break
		var path := "res://world/near/%d_%d.scn" % [w[1].x, w[1].y]
		if block and w[0] < 60.0:
			_put(w[1], load(path))
		else:
			ResourceLoader.load_threaded_request(path, "PackedScene", false, ResourceLoader.CACHE_MODE_IGNORE)
			pending[w[1]] = path
	for k in pending.keys():
		# at most one instantiation per frame
		if ResourceLoader.load_threaded_get_status(pending[k]) == ResourceLoader.THREAD_LOAD_LOADED:
			var s: PackedScene = ResourceLoader.load_threaded_get(pending[k])
			pending.erase(k)
			_put(k, s)
			break
	peak_loaded = maxi(peak_loaded, loaded.size())
	ready_near = true
	for k in near_keys:
		if dist(k, p) < 30.0 and not loaded.has(k):
			ready_near = false
func _put(k: Vector2i, s: PackedScene) -> void:
	var t := Time.get_ticks_usec()
	var n: Node3D = s.instantiate()
	n.position = org(k)
	add_child(n)
	loaded[k] = n
	_ranges(n)
	load_ms = maxi(load_ms, int((Time.get_ticks_usec() - t) / 1000.0))

func _ranges(n: Node3D) -> void:      # signs, balconies and markings only where they are more than a few pixels
	for q in [["Detail", 215.0], ["Marks", 300.0], ["Art", 480.0]]:
		var c := n.get_node_or_null(NodePath(q[0])) as GeometryInstance3D
		if c:
			c.visibility_range_end = q[1] * lod
			c.visibility_range_end_margin = 12.0
func apply_lod() -> void:
	for k in loaded:
		_ranges(loaded[k])

## Camera-centred instance fields: [source key, mesh, near, far, shadow]. One field is refreshed per frame.
func _fields() -> void:
	var F := [["plane", "p_plane", 0.0, 42.0, true], ["plane", "p_plane_far", 42.0, 420.0, true], ["pine", "p_pine", 0.0, 42.0, true], ["pine", "p_pine_far", 42.0, 460.0, true], ["shrub", "p_shrub", 0.0, 110.0, false], ["lamp", "p_lamp", 0.0, 330.0, false], ["pole", "p_pole", 0.0, 200.0, false], ["signal", "p_signal", 0.0, 260.0, false], ["bin", "p_bin", 0.0, 90.0, true], ["kiosk", "p_kiosk", 0.0, 200.0, true], ["shelter", "p_shelter", 0.0, 200.0, true], ["barrier", "p_barrier", 0.0, 200.0, true], ["slab", "p_slab", 0.0, 70.0, false], ["manhole", "p_manhole", 0.0, 50.0, false], ["ac", "p_ac", 0.0, 80.0, false], ["cooler", "p_cooler", 0.0, 130.0, false], ["dish", "p_dish", 0.0, 100.0, false], ["tank", "p_tank", 0.0, 130.0, false], ["motopark", "v_moto_park", 0.0, 90.0, true]]
	for q in [["saqqa", 170.0], ["bench", 95.0], ["planter", 95.0], ["grate", 55.0], ["charity", 90.0], ["postbox", 90.0], ["phone", 120.0], ["bollard", 80.0], ["litter", 80.0], ["cart", 130.0], ["bookstall", 130.0], ["speedcam", 170.0], ["atm", 90.0], ["hydrant", 60.0], ["poster0", 170.0], ["poster1", 170.0], ["poster2", 170.0], ["poster3", 170.0], ["metro", 330.0], ["brt", 330.0], ["fbpier", 330.0], ["mdome", 420.0], ["minaret", 420.0], ["sqdome", 420.0], ["utgate", 420.0]]:
		F.append([q[0], "p_" + q[0], 0.0, q[1], q[1] > 100.0])
	for k in ["sedan_s", "hatch", "sedan_m", "sedan_l", "suv", "pickup"]:
		F.append(["parked_" + k, "v_%s_parked" % k, 0.0, 26.0, true])
		F.append(["parked_" + k, "v_%s_low" % k, 26.0, 210.0, true])
	var pool := PlaneMesh.new()
	pool.size = Vector2(30, 22)
	pool.center_offset = Vector3(2.2, 0.10, 0)
	var pm := ShaderMaterial.new()
	pm.shader = load("res://shaders/pool.gdshader")
	pool.material = pm
	F.append(["lamp", pool, 0.0, 330.0, false])
	for f in F:
		var m := MultiMesh.new()
		m.transform_format = MultiMesh.TRANSFORM_3D
		m.use_colors = true
		m.use_custom_data = true
		m.mesh = f[1] if f[1] is Mesh else lib(f[1])
		var i := MultiMeshInstance3D.new()
		i.multimesh = m
		i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if f[4] else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(i)
		fields.append([f, m, i])
func refresh(p: Vector3, all := false) -> void:
	for q in (fields.size() if all else 2):
		fi = (fi + 1) % fields.size()
		var f: Array = fields[fi][0]
		var m: MultiMesh = fields[fi][1]
		var far: float = f[3] * lod
		var out := PackedFloat32Array()
		var c0 := Vector2i(floori(p.x / 25.0), floori(p.z / 25.0))
		for k in loaded:
			if dist(k, p) > far:
				continue
			var d: Dictionary = loaded[k].get_meta("inst")
			if not d.has(f[0]):
				continue
			var tab: Dictionary = d[f[0]][0]
			var bf: PackedFloat32Array = d[f[0]][1]
			for c in tab:
				var dd := Vector2(maxf(absf(p.x - (c.x + 0.5) * 25.0) - 12.5, 0), maxf(absf(p.z - (c.y + 0.5) * 25.0) - 12.5, 0)).length()
				if dd >= f[2] and dd < far:
					out.append_array(bf.slice(tab[c].x, tab[c].x + tab[c].y))
		var cnt := out.size() / 20
		var cap := maxi(16, ceili(cnt / 64.0) * 64) if cnt > 0 else 0      # capacity moves in steps, so the GPU buffer is rarely reallocated
		if cnt > m.instance_count or cap + 128 < m.instance_count:
			m.instance_count = cap
		if cnt > 0:
			out.resize(m.instance_count * 20)
			m.buffer = out
		m.visible_instance_count = cnt
		(fields[fi][2] as Node3D).visible = out.size() > 0

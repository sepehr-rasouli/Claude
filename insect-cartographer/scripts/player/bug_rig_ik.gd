class_name BugRigIK
extends Node3D
## Builds the beetle from primitives and drives six two-bone legs in a tripod
## gait. The rig faces -Z and its feet rest GROUND_CLEARANCE below the origin.

const UPPER_LEN: float = 1.25
const LOWER_LEN: float = 1.60
const LEG_COUNT: int = 6
const STRIDE: float = 0.72
const LIFT: float = 0.55
const MAX_CADENCE: float = 7.5

var reduced_motion: bool = false
## On a strand the feet pinch in to grip it instead of resting apart.
var on_line: bool = false
var tucked: bool = false
var rolling: bool = false

var _hips: PackedVector3Array = PackedVector3Array()
var _rest_feet: PackedVector3Array = PackedVector3Array()
var _feet: PackedVector3Array = PackedVector3Array()
var _uppers: MultiMesh
var _lowers: MultiMesh
var _body: Node3D
var _shell_l: Node3D
var _shell_r: Node3D
var _wing_l: Node3D
var _wing_r: Node3D
var _antennae: Array[Node3D] = []
var _shell_material: Material
var _phase: float = 0.0
var _gait: float = 0.0
var _wing_open: float = 0.0
var _time: float = 0.0
var _tuck: float = 0.0
var _last_half: int = 0
var _query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.new()
var _hit: PhysicsIntersectRayResult3D = PhysicsIntersectRayResult3D.new()


func _ready() -> void:
	_query.collision_mask = GameConfig.PROBE_MASK
	_query.hit_back_faces = false
	_build_body()
	_build_legs()


## Knee position for a hip-knee-foot chain. Always finite: the reach is clamped
## and zero-length targets or poles fall back to stable axes.
static func solve_two_bone_ik(hip: Vector3, target: Vector3, pole: Vector3, l1: float, l2: float) -> Vector3:
	var to_target: Vector3 = target - hip
	var dist: float = to_target.length()
	var dir: Vector3 = to_target / dist if dist > 0.0001 else Vector3.DOWN
	var reach: float = clampf(dist, absf(l1 - l2) + 0.001, maxf(l1 + l2 - 0.001, 0.002))
	var along: float = (l1 * l1 - l2 * l2 + reach * reach) / (2.0 * reach)
	var height: float = sqrt(maxf(l1 * l1 - along * along, 0.0))
	var bend: Vector3 = pole - dir * pole.dot(dir)
	bend = bend.normalized() if bend.length_squared() > 0.000001 else MathNoise.any_tangent(dir)
	return hip + dir * along + bend * height


## Poses the rig. Returns true on frames where a set of feet touches down.
func update_rig(delta: float, speed: float, grounded: bool, gliding: bool, wetness: float) -> bool:
	_time += delta
	var target_gait: float = clampf(speed / 14.0, 0.0, 1.0) if grounded else 0.0
	_gait = lerpf(_gait, target_gait, MathNoise.damp(16.0, delta))
	_phase = fposmod(_phase + minf(speed * 0.30, MAX_CADENCE) * delta, 1.0)
	_wing_open = lerpf(_wing_open, 1.0 if gliding else 0.0, MathNoise.damp(14.0, delta))
	_tuck = lerpf(_tuck, 1.0 if tucked else 0.0, MathNoise.damp(12.0, delta))
	_pose_body()
	_pose_legs(delta, grounded)
	if _shell_material is ShaderMaterial:
		(_shell_material as ShaderMaterial).set_shader_parameter(&"wetness", wetness)
	var half: int = int(_phase * 2.0)
	var stepped: bool = grounded and _gait > 0.25 and half != _last_half
	_last_half = half
	return stepped


## Base, sheen and rim colour of the wing cases.
func set_paint(colors: Array) -> void:
	if _shell_material is ShaderMaterial:
		for i: int in 3:
			(_shell_material as ShaderMaterial).set_shader_parameter([&"color_a", &"color_b", &"color_c"][i], colors[i])
	elif _shell_material is StandardMaterial3D:
		(_shell_material as StandardMaterial3D).albedo_color = colors[0]


## Puts on a hat, or takes it off when `id` is empty.
func wear(id: String) -> void:
	var old: Node = _body.get_node_or_null(^"Wearable")
	if old != null:
		_body.remove_child(old)
		old.queue_free()
	CreatureMeshes.add_wearable(id, _body)


func _pose_body() -> void:
	var calm: float = 0.35 if reduced_motion else 1.0
	_body.position.y = 0.05 + (sin(_phase * TAU * 2.0) * 0.06 * _gait + sin(_time * 2.1) * 0.025) * calm
	_body.position.y -= 0.42 * _tuck
	_body.rotation.z = sin(_phase * TAU) * 0.035 * _gait * calm
	for i: int in _antennae.size():
		var side: float = -1.0 if i == 0 else 1.0
		_antennae[i].rotation = Vector3(sin(_time * 3.3 + float(i) * 1.9) * 0.12 * calm - 0.15 * _gait, side * (0.42 + sin(_time * 1.7 + float(i)) * 0.08 * calm), 0.0)
	_shell_l.rotation = Vector3(0.45 * _wing_open, -0.95 * _wing_open, -0.55 * _wing_open)
	_shell_r.rotation = Vector3(0.45 * _wing_open, 0.95 * _wing_open, 0.55 * _wing_open)
	var flap: float = sin(_time * 70.0) * 0.5 * _wing_open * calm
	_wing_l.visible = _wing_open > 0.08
	_wing_r.visible = _wing_l.visible
	_wing_l.scale = Vector3.ONE * maxf(_wing_open, 0.01)
	_wing_r.scale = _wing_l.scale
	_wing_l.rotation.z = -0.15 + flap
	_wing_r.rotation.z = 0.15 - flap


func _pose_legs(delta: float, grounded: bool) -> void:
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var xf: Transform3D = global_transform
	var follow: float = MathNoise.damp(38.0, delta)
	for i: int in LEG_COUNT:
		var tripod: float = 0.0 if (i % 2) == ((i >> 1) % 2) else 0.5
		var phase: float = (_phase + tripod) * TAU
		var goal: Vector3 = _rest_feet[i]
		if rolling:
			goal = Vector3(goal.x * 0.42, -0.62, goal.z * 0.42)
		elif grounded:
			goal.z += cos(phase) * STRIDE * _gait
			var lift: float = maxf(sin(phase), 0.0) * LIFT * _gait
			if on_line:
				goal.x *= 0.10
			_query.from = xf * (goal + Vector3(0.0, 1.5, 0.0))
			_query.to = xf * (goal + Vector3(0.0, -1.2, 0.0))
			if not on_line and space.intersect_ray_into(_query, _hit):
				goal.y = (xf.affine_inverse() * _hit.position).y
			goal.y += lift
			goal = goal.lerp(Vector3(goal.x * 0.42, -0.80, goal.z * 0.42), _tuck)
		else:
			goal = Vector3(goal.x * 0.72, -0.75 + sin(_time * 9.0 + float(i)) * 0.06, goal.z * 0.85 + 0.25)
		_feet[i] = _feet[i].lerp(goal, follow)
		var hip: Vector3 = _hips[i] + Vector3(0.0, _body.position.y, 0.0)
		var side: float = signf(hip.x)
		var knee: Vector3 = solve_two_bone_ik(hip, _feet[i], Vector3(side * 0.55, 1.0, 0.0), UPPER_LEN, LOWER_LEN)
		_uppers.set_instance_transform(i, _segment(hip, knee))
		_lowers.set_instance_transform(i, _segment(knee, _feet[i]))


static func _segment(from: Vector3, to: Vector3) -> Transform3D:
	var along: Vector3 = to - from
	var length: float = maxf(along.length(), 0.001)
	var y: Vector3 = along / length
	var x: Vector3 = MathNoise.any_tangent(y)
	return Transform3D(Basis(x, y * length, x.cross(y)), from)


func _build_legs() -> void:
	var dark: StandardMaterial3D = _flat(Color("22302b"), 0.45)
	_uppers = _leg_pool(_segment_mesh(0.15, 0.10), dark, "Uppers")
	_lowers = _leg_pool(_segment_mesh(0.10, 0.035), dark, "Lowers")
	for i: int in LEG_COUNT:
		var side: float = -1.0 if i % 2 == 0 else 1.0
		var row: int = i >> 1
		_hips.append(Vector3(side * 0.52, -0.12, [-0.78, -0.10, 0.62][row]))
		_rest_feet.append(Vector3(side * [1.62, 1.95, 1.70][row], -GameConfig.GROUND_CLEARANCE, [-1.75, 0.10, 1.80][row]))
		_feet.append(_rest_feet[i])


# Six of the same are one draw call.
func _leg_pool(mesh: ArrayMesh, material: Material, node_name: String) -> MultiMesh:
	var multi: MultiMesh = MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = mesh
	multi.instance_count = LEG_COUNT
	multi.custom_aabb = AABB(Vector3.ONE * -3.5, Vector3.ONE * 7.0)
	var pool: MultiMeshInstance3D = MultiMeshInstance3D.new()
	pool.name = node_name
	pool.multimesh = multi
	pool.material_override = material
	add_child(pool)
	return multi


static func _segment_mesh(r0: float, r1: float) -> ArrayMesh:
	var soup: MeshUtils.Soup = MeshUtils.Soup.new()
	MeshUtils.add_tube(soup, PackedVector3Array([Vector3.ZERO, Vector3(0.0, 0.5, 0.0), Vector3.UP]), PackedFloat32Array([r0, lerpf(r0, r1, 0.4), r1]), 6, Color.WHITE, Color.WHITE)
	return soup.to_mesh()


func _build_body() -> void:
	_body = Node3D.new()
	_body.name = "Body"
	add_child(_body)
	var dark: StandardMaterial3D = _flat(Color("26352f"), 0.4)
	var belly: StandardMaterial3D = _flat(Color("5a4630"), 0.7)
	var brass: StandardMaterial3D = _flat(Color("d9a94e"), 0.35)
	brass.metallic = 0.6
	var fallback: StandardMaterial3D = _flat(Color("1f8a6c"), 0.25)
	fallback.metallic = 0.4
	_shell_material = MeshUtils.shader_material("res://shaders/beetle_shell.gdshader", fallback)

	_ellipsoid(_body, Vector3(0.0, -0.02, 0.62), Vector3(0.82, 0.50, 1.28), belly, "Abdomen")
	_ellipsoid(_body, Vector3(0.0, 0.14, -0.72), Vector3(0.74, 0.52, 0.52), _shell_material, "Pronotum")
	_ellipsoid(_body, Vector3(0.0, 0.04, -1.32), Vector3(0.44, 0.36, 0.40), dark, "Head")
	for side: float in [-1.0, 1.0]:
		var eye: MeshInstance3D = _ellipsoid(_body, Vector3(side * 0.34, 0.16, -1.48), Vector3(0.15, 0.17, 0.15), _flat(Color("0f1414"), 0.05), "Eye")
		_ellipsoid(eye, Vector3(side * 0.35, 0.45, -0.72), Vector3(0.26, 0.26, 0.26), _glow(Color("fff6dc")), "Glint")
		var hinge: Node3D = Node3D.new()
		hinge.name = "ShellL" if side < 0.0 else "ShellR"
		hinge.position = Vector3(side * 0.12, 0.38, -0.34)
		_body.add_child(hinge)
		MeshUtils.add_mesh_instance(hinge, _elytron_mesh(side), _shell_material, "Shell")
		var wing: Node3D = Node3D.new()
		wing.name = "WingL" if side < 0.0 else "WingR"
		wing.position = Vector3(side * 0.25, 0.42, -0.20)
		_body.add_child(wing)
		var soup: MeshUtils.Soup = MeshUtils.Soup.new()
		MeshUtils.add_leaf(soup, Vector3.ZERO, Vector3(side * 3.3, 0.35, 1.5), Vector3.UP, 0.62, 0.15, Color(0.95, 0.97, 0.88, 0.55), Color(0.85, 0.94, 1.0, 0.38))
		var membrane: StandardMaterial3D = MeshUtils.vertex_color_material(0.15, 0.0, true)
		membrane.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		membrane.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		MeshUtils.add_mesh_instance(wing, soup.to_mesh(), membrane, "Membrane").cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if side < 0.0:
			_shell_l = hinge
			_wing_l = wing
		else:
			_shell_r = hinge
			_wing_r = wing
		_antennae.append(_build_antenna(side, dark))
	_build_satchel(brass)
	_merge_still_parts()


# Belly, head, eyes and map roll never move against each other, so they become
# one mesh, and the glints in the eyes another.
func _merge_still_parts() -> void:
	var dull: Array[MeshInstance3D] = []
	var bright: Array[MeshInstance3D] = []
	for node: Node in _body.find_children("*", "MeshInstance3D", true, false):
		var part: MeshInstance3D = node as MeshInstance3D
		if part.name.begins_with("Glint"):
			bright.append(part)
		elif part.get_parent() == _body and part.material_override != _shell_material or part.get_parent().name.begins_with("Eye"):
			dull.append(part)
	var solid: StandardMaterial3D = MeshUtils.vertex_color_material(0.4)
	MeshUtils.add_mesh_instance(_body, MeshUtils.merge(_body, dull), solid, "Torso")
	var glow: StandardMaterial3D = MeshUtils.vertex_color_material(1.0)
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	MeshUtils.add_mesh_instance(_body, MeshUtils.merge(_body, bright), glow, "Glints")
	for part: MeshInstance3D in bright + dull:
		part.get_parent().remove_child(part)
		part.free()


# Half a dome, split along the spine, so the two cases can swing open.
func _elytron_mesh(side: float) -> ArrayMesh:
	var soup: MeshUtils.Soup = MeshUtils.Soup.new()
	var rows: int = 10
	var cols: int = 7
	var origin: Vector3 = Vector3(side * 0.12, 0.38, -0.34)
	var center: Vector3 = Vector3(0.0, -0.04, 0.70)
	var radii: Vector3 = Vector3(0.96, 0.78, 1.44)
	var points: Array[PackedVector3Array] = []
	var normals: Array[PackedVector3Array] = []
	for r: int in rows + 1:
		var v: float = PI * float(r) / float(rows)
		var line: PackedVector3Array = PackedVector3Array()
		var line_n: PackedVector3Array = PackedVector3Array()
		for c: int in cols + 1:
			var u: float = PI * 0.5 * float(c) / float(cols) * 1.08
			var d: Vector3 = Vector3(sin(v) * sin(u) * side, sin(v) * cos(u), -cos(v))
			line.append(center + d * radii + Vector3(side * 0.018, 0.0, 0.0) - origin)
			line_n.append((d / radii).normalized())
		points.append(line)
		normals.append(line_n)
	for r: int in rows:
		for c: int in cols:
			var a: int = c if side > 0.0 else c + 1
			var b: int = c + 1 if side > 0.0 else c
			soup.tri_smooth(points[r][a], points[r][b], points[r + 1][b], normals[r][a], normals[r][b], normals[r + 1][b], Color.WHITE, Color.WHITE, Color.WHITE)
			soup.tri_smooth(points[r][a], points[r + 1][b], points[r + 1][a], normals[r][a], normals[r + 1][b], normals[r + 1][a], Color.WHITE, Color.WHITE, Color.WHITE)
	return soup.to_mesh()


func _build_antenna(side: float, material: Material) -> Node3D:
	var pivot: Node3D = Node3D.new()
	pivot.name = "Antenna"
	pivot.position = Vector3(side * 0.20, 0.24, -1.58)
	_body.add_child(pivot)
	var soup: MeshUtils.Soup = MeshUtils.Soup.new()
	MeshUtils.add_tube(soup, PackedVector3Array([Vector3.ZERO, Vector3(-side * 0.02, 0.30, -0.42), Vector3(-side * 0.10, 0.36, -0.95), Vector3(-side * 0.22, 0.22, -1.40)]), PackedFloat32Array([0.05, 0.035, 0.03, 0.06]), 5, Color.WHITE, Color.WHITE)
	MeshUtils.add_mesh_instance(pivot, soup.to_mesh(), material, "Stalk")
	return pivot


# A rolled map strapped across the pronotum: this beetle has a job.
func _build_satchel(brass: Material) -> void:
	var paper: StandardMaterial3D = _flat(Color("eadcb6"), 0.9)
	var soup: MeshUtils.Soup = MeshUtils.Soup.new()
	MeshUtils.add_tube(soup, PackedVector3Array([Vector3(-0.62, 0.0, 0.0), Vector3(0.62, 0.0, 0.0)]), PackedFloat32Array([0.14, 0.14]), 9, Color.WHITE, Color.WHITE)
	MeshUtils.add_mesh_instance(_body, soup.to_mesh(), paper, "MapRoll", Transform3D(Basis.IDENTITY, Vector3(0.0, 0.76, -0.66)))
	for side: float in [-1.0, 1.0]:
		var cap: MeshUtils.Soup = MeshUtils.Soup.new()
		MeshUtils.add_tube(cap, PackedVector3Array([Vector3(side * 0.40, 0.0, 0.0), Vector3(side * 0.50, 0.0, 0.0)]), PackedFloat32Array([0.165, 0.165]), 9, Color.WHITE, Color.WHITE)
		MeshUtils.add_mesh_instance(_body, cap.to_mesh(), brass, "Strap", Transform3D(Basis.IDENTITY, Vector3(0.0, 0.76, -0.66)))


static func _ellipsoid(parent: Node3D, pos: Vector3, radii: Vector3, material: Material, node_name: String) -> MeshInstance3D:
	var sphere: SphereMesh = SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 16
	sphere.rings = 9
	return MeshUtils.add_mesh_instance(parent, sphere, material, node_name, Transform3D(Basis.from_scale(radii), pos))


static func _flat(color: Color, roughness: float) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	return material


static func _glow(color: Color) -> StandardMaterial3D:
	var material: StandardMaterial3D = _flat(color, 1.0)
	material.shading_mode = StandardMaterial3D.SHADING_MODE_UNSHADED
	return material

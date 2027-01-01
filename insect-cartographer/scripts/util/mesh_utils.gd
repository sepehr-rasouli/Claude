class_name MeshUtils
extends RefCounted
## Procedural mesh and collider builders. Triangles wind clockwise when seen
## from outside, which Godot treats as front-facing for rendering and physics.


## Mutable triangle soup used while assembling a mesh.
class Soup:
	extends RefCounted
	var verts: PackedVector3Array = PackedVector3Array()
	var normals: PackedVector3Array = PackedVector3Array()
	var colors: PackedColorArray = PackedColorArray()
	var uvs: PackedVector2Array = PackedVector2Array()

	func tri(a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
		var n: Vector3 = (a - c).cross(a - b).normalized()
		tri_smooth(a, b, c, n, n, n, color, color, color)

	func tri_smooth(a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3, ca: Color, cb: Color, cc: Color) -> void:
		if (a - c).cross(a - b).length_squared() < 0.0000001:
			return
		verts.append_array([a, b, c])
		normals.append_array([na, nb, nc])
		colors.append_array([ca, cb, cc])
		uvs.append_array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])

	## a, b, c, d in clockwise order seen from outside.
	func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
		tri(a, b, c, color)
		tri(a, c, d, color)

	func to_mesh() -> ArrayMesh:
		return MeshUtils.mesh_from_arrays(verts, normals, colors, uvs)


static func mesh_from_arrays(verts: PackedVector3Array, normals: PackedVector3Array, colors: PackedColorArray, uvs: PackedVector2Array = PackedVector2Array()) -> ArrayMesh:
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	if colors.size() == verts.size():
		arrays[Mesh.ARRAY_COLOR] = colors
	if uvs.size() == verts.size():
		arrays[Mesh.ARRAY_TEX_UV] = uvs
	# Smooth corners are shared by up to six triangles. An index lets the
	# graphics chip work each of them out once.
	var tool: SurfaceTool = SurfaceTool.new()
	tool.create_from_arrays(arrays, Mesh.PRIMITIVE_TRIANGLES)
	tool.index()
	tool.optimize_indices_for_cache()
	return tool.commit()


## Tube swept along `points` with one radius per point and rounded-off caps.
static func add_tube(soup: Soup, points: PackedVector3Array, radii: PackedFloat32Array, sides: int, color_a: Color, color_b: Color, squash: float = 1.0, side_hint: Vector3 = Vector3.ZERO) -> void:
	var count: int = points.size()
	if count < 2:
		return
	var rings: Array[PackedVector3Array] = []
	var ring_normals: Array[PackedVector3Array] = []
	var forward: Vector3 = (points[1] - points[0]).normalized()
	var side: Vector3 = MathNoise.tangent(side_hint, forward, MathNoise.any_tangent(forward))
	for i: int in count:
		var next: Vector3 = points[mini(i + 1, count - 1)] - points[maxi(i - 1, 0)]
		forward = next.normalized() if next.length_squared() > 0.000001 else forward
		side = MathNoise.tangent(side, forward, MathNoise.any_tangent(forward))
		var other: Vector3 = forward.cross(side)
		var ring: PackedVector3Array = PackedVector3Array()
		var ring_n: PackedVector3Array = PackedVector3Array()
		for s: int in sides:
			var angle: float = TAU * float(s) / float(sides)
			ring.append(points[i] + (side * cos(angle) + other * sin(angle) * squash) * radii[i])
			ring_n.append((side * cos(angle) * squash + other * sin(angle)).normalized())
		rings.append(ring)
		ring_normals.append(ring_n)
	for i: int in count - 1:
		var c0: Color = color_a.lerp(color_b, float(i) / float(count - 1))
		var c1: Color = color_a.lerp(color_b, float(i + 1) / float(count - 1))
		for s: int in sides:
			var e: int = (s + 1) % sides
			var a: Vector3 = rings[i][s]
			var b: Vector3 = rings[i][e]
			var c: Vector3 = rings[i + 1][e]
			var d: Vector3 = rings[i + 1][s]
			soup.tri_smooth(a, d, c, ring_normals[i][s], ring_normals[i + 1][s], ring_normals[i + 1][e], c0, c1, c1)
			soup.tri_smooth(a, c, b, ring_normals[i][s], ring_normals[i + 1][e], ring_normals[i][e], c0, c1, c0)
	for s: int in sides:
		var e: int = (s + 1) % sides
		soup.tri(points[0], rings[0][s], rings[0][e], color_a)
		soup.tri(points[count - 1], rings[count - 1][e], rings[count - 1][s], color_b)


## Surface of revolution. `profile` is (radius, height) from bottom to top.
static func add_lathe(soup: Soup, profile: PackedVector2Array, segments: int, color_a: Color, color_b: Color, center: Vector3 = Vector3.ZERO) -> void:
	var rows: int = profile.size()
	for i: int in rows - 1:
		var p0: Vector2 = profile[i]
		var p1: Vector2 = profile[i + 1]
		var c0: Color = color_a.lerp(color_b, float(i) / float(rows - 1))
		var c1: Color = color_a.lerp(color_b, float(i + 1) / float(rows - 1))
		var slope: Vector2 = Vector2(p1.y - p0.y, p0.x - p1.x).normalized()
		for s: int in segments:
			var a0: float = TAU * float(s) / float(segments)
			var a1: float = TAU * float(s + 1) / float(segments)
			var d0: Vector3 = Vector3(cos(a0), 0.0, sin(a0))
			var d1: Vector3 = Vector3(cos(a1), 0.0, sin(a1))
			var n0: Vector3 = d0 * slope.x + Vector3.UP * slope.y
			var n1: Vector3 = d1 * slope.x + Vector3.UP * slope.y
			var a: Vector3 = center + d0 * p0.x + Vector3.UP * p0.y
			var b: Vector3 = center + d1 * p0.x + Vector3.UP * p0.y
			var c: Vector3 = center + d1 * p1.x + Vector3.UP * p1.y
			var d: Vector3 = center + d0 * p1.x + Vector3.UP * p1.y
			soup.tri_smooth(a, c, d, n0, n1, n0, c0, c1, c1)
			soup.tri_smooth(a, b, c, n0, n1, n1, c0, c0, c1)


static func add_box(soup: Soup, xf: Transform3D, size: Vector3, color: Color) -> void:
	var h: Vector3 = size * 0.5
	for axis: int in 3:
		for dir: float in [-1.0, 1.0]:
			var n: Vector3 = Vector3.ZERO
			n[axis] = dir
			var u: Vector3 = Vector3.ZERO
			u[(axis + 1) % 3] = 1.0
			var v: Vector3 = n.cross(u)
			var center: Vector3 = n * h
			var hu: Vector3 = u * h
			var hv: Vector3 = v * h
			soup.quad(xf * (center - hu - hv), xf * (center - hu + hv), xf * (center + hu + hv), xf * (center + hu - hv), color)


## Lumpy boulder: a UV sphere pushed in and out by value noise.
static func add_rock(soup: Soup, center: Vector3, radii: Vector3, seed_val: int, color: Color, segments: int = 12, rows: int = 7) -> void:
	var grid: Array[PackedVector3Array] = []
	for r: int in rows + 1:
		var row: PackedVector3Array = PackedVector3Array()
		var polar: float = PI * float(r) / float(rows)
		for s: int in segments:
			var angle: float = TAU * float(s) / float(segments)
			var d: Vector3 = Vector3(sin(polar) * cos(angle), cos(polar), sin(polar) * sin(angle))
			var lump: float = 0.82 + 0.36 * MathNoise.value2(d.x * 1.7 + d.y * 2.1 + 9.0, d.z * 1.7 - d.y * 1.3 + 5.0, seed_val)
			row.append(center + d * lump * radii)
		grid.append(row)
	for r: int in rows:
		for s: int in segments:
			var e: int = (s + 1) % segments
			var shade: Color = color.lerp(Color.BLACK, 0.10 * MathNoise.hash01(r, s, seed_val))
			soup.tri(grid[r][s], grid[r + 1][e], grid[r][e], shade)
			soup.tri(grid[r][s], grid[r + 1][s], grid[r + 1][e], shade)


## Leaf or petal: a pointed strip bent along `bend`, visible from both sides
## only with a cull-disabled material.
static func add_leaf(soup: Soup, base: Vector3, tip: Vector3, normal: Vector3, half_width: float, bend: float, color_a: Color, color_b: Color, steps: int = 5) -> void:
	var along: Vector3 = tip - base
	var side: Vector3 = along.cross(normal).normalized()
	var lift: Vector3 = side.cross(along).normalized()
	var prev_l: Vector3 = base
	var prev_r: Vector3 = base
	var prev_c: Color = color_a
	for i: int in range(1, steps + 1):
		var t: float = float(i) / float(steps)
		var mid: Vector3 = base + along * t + lift * sin(t * PI) * bend
		var w: float = half_width * sin(pow(t, 0.75) * PI)
		var l: Vector3 = mid - side * w
		var r: Vector3 = mid + side * w
		var c: Color = color_a.lerp(color_b, t)
		soup.tri_smooth(prev_l, l, r, lift, lift, lift, prev_c, c, c)
		soup.tri_smooth(prev_l, r, prev_r, lift, lift, lift, prev_c, c, prev_c)
		prev_l = l
		prev_r = r
		prev_c = c


## One mesh out of several parts below `root`, each in its flat colour.
static func merge(root: Node3D, parts: Array[MeshInstance3D]) -> ArrayMesh:
	var soup: Soup = Soup.new()
	for part: MeshInstance3D in parts:
		var xf: Transform3D = Transform3D.IDENTITY
		var node: Node3D = part
		while node != root:
			xf = node.transform * xf
			node = node.get_parent() as Node3D
		var turn: Basis = xf.basis.inverse().transposed()
		var tint: Color = (part.material_override as StandardMaterial3D).albedo_color
		for surface: int in part.mesh.get_surface_count():
			var arrays: Array = part.mesh.surface_get_arrays(surface)
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			var order: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(verts.size()))
			for i: int in order:
				soup.verts.append(xf * verts[i])
				soup.normals.append((turn * normals[i]).normalized())
				soup.colors.append(tint)
				soup.uvs.append(Vector2.ZERO)
	return soup.to_mesh()


static func add_mesh_instance(parent: Node3D, mesh: Mesh, material: Material, node_name: String, xf: Transform3D = Transform3D.IDENTITY) -> MeshInstance3D:
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = mesh
	instance.material_override = material
	instance.transform = xf
	# Lamps and halos shine, so they throw no shadow.
	if material is StandardMaterial3D and (material as StandardMaterial3D).shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)
	return instance


## Mesh plus an exactly matching trimesh collider tagged with a surface type.
static func add_solid(parent: Node3D, mesh: Mesh, material: Material, node_name: String, surface: int, xf: Transform3D = Transform3D.IDENTITY, layer: int = 1) -> StaticBody3D:
	var body: StaticBody3D = StaticBody3D.new()
	body.name = node_name
	body.collision_layer = layer
	body.collision_mask = 0
	body.transform = xf
	SurfaceMeta.tag(body, surface)
	var shape: ConcavePolygonShape3D = ConcavePolygonShape3D.new()
	shape.set_faces(mesh.get_faces())
	var collider: CollisionShape3D = CollisionShape3D.new()
	collider.shape = shape
	body.add_child(collider)
	parent.add_child(body)
	add_mesh_instance(body, mesh, material, "Mesh")
	return body


static func vertex_color_material(roughness: float = 0.85, metallic: float = 0.0, double_sided: bool = false) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = roughness
	material.metallic = metallic
	if double_sided:
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material


## Loads a project shader, or returns `fallback` when the file is missing.
static func shader_material(path: String, fallback: Material) -> Material:
	if not ResourceLoader.exists(path):
		return fallback
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = load(path) as Shader
	return material

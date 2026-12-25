class_name GrassField
extends Node3D
## Scattered blades, clover and flowers as MultiMeshes without colliders, plus
## a few tall hero blades the beetle can climb.

const SCATTER_HALF: float = 134.0
const HERO_SEGMENTS: int = 11
const HERO_THICKNESS: float = 0.8

var _blades: MultiMeshInstance3D
var _clover: MultiMeshInstance3D
var _flowers: MultiMeshInstance3D
var _sway_materials: Array[Material] = []
var _heroes: Array[StaticBody3D] = []


## `height_fn` is Callable(x: float, z: float) -> float. `exclusions` holds
## (x, z, radius) circles to keep clear.
func build(height_fn: Callable, exclusions: Array[Vector3], seed_val: int) -> void:
	var most: Dictionary = GameConfig.get_quality_params(GameConfig.QualityTier.HIGH)
	_blades = _scatter("Blades", _blade_mesh(), _sway_material(2.4, 0.0), int(most["blades"]), height_fn, exclusions, seed_val, Vector2(0.55, 1.5),
		[Color("86a83c"), Color("a5bd4c"), Color("6c9238"), Color("c4c75e")])
	_clover = _scatter("Clover", _clover_mesh(), _sway_material(0.7, 0.0), int(most["clover"]), height_fn, exclusions, seed_val + 101, Vector2(0.7, 1.5),
		[Color("6fa052"), Color("8ab75e"), Color("5a8f4c")])
	_flowers = _scatter("Flowers", _flower_mesh(), _sway_material(1.3, 0.0), int(most["flowers"]), height_fn, exclusions, seed_val + 202, Vector2(0.8, 1.5),
		[Color("fff3dc"), Color("f4d35e"), Color("d8b4e8"), Color("f2a7a0")])


## `placements` entries: {"pos": Vector2, "height": float, "lean": float, "yaw": float}.
func build_hero_blades(height_fn: Callable, placements: Array[Dictionary]) -> void:
	for i: int in placements.size():
		var entry: Dictionary = placements[i]
		var pos: Vector2 = entry["pos"]
		var ground: float = float(height_fn.call(pos.x, pos.y))
		_heroes.append(_build_hero(i, Vector3(pos.x, ground - 0.6, pos.y), float(entry["height"]), float(entry["lean"]), float(entry["yaw"])))


func get_hero_blades() -> Array[StaticBody3D]:
	return _heroes


func apply_settings(quality: int, reduced_motion: bool) -> void:
	var params: Dictionary = GameConfig.get_quality_params(quality)
	_blades.multimesh.visible_instance_count = int(params["blades"])
	_clover.multimesh.visible_instance_count = int(params["clover"])
	_flowers.multimesh.visible_instance_count = int(params["flowers"])
	var shadows: GeometryInstance3D.ShadowCastingSetting = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if params["grass_shadows"] else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_blades.cast_shadow = shadows
	_clover.cast_shadow = shadows
	_flowers.cast_shadow = shadows
	_set_param(&"motion_scale", 0.25 if reduced_motion else 1.0)


func set_wetness_sheen(rain_amount: float) -> void:
	_set_param(&"wetness", clampf(rain_amount, 0.0, 1.0))


func _set_param(param: StringName, value: float) -> void:
	for material: Material in _sway_materials:
		if material is ShaderMaterial:
			(material as ShaderMaterial).set_shader_parameter(param, value)


# Instances are placed in random order, so showing only the first N thins the
# whole lawn evenly.
func _scatter(node_name: String, mesh: Mesh, material: Material, count: int, height_fn: Callable, exclusions: Array[Vector3], seed_val: int, scale_range: Vector2, palette: Array[Color]) -> MultiMeshInstance3D:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_val
	var multi: MultiMesh = MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_colors = true
	multi.mesh = mesh
	multi.instance_count = count
	var placed: int = 0
	var tries: int = 0
	while placed < count:
		tries += 1
		var x: float = rng.randf_range(-SCATTER_HALF, SCATTER_HALF)
		var z: float = rng.randf_range(-SCATTER_HALF, SCATTER_HALF)
		# Clumps read as lawn; an even spread reads as confetti.
		var clump: float = MathNoise.fbm2(x * 0.045, z * 0.045, 2, seed_val)
		if tries < count * 20 and (_is_excluded(x, z, exclusions) or rng.randf() > smoothstep(0.40, 0.66, clump)):
			continue
		var size: float = rng.randf_range(scale_range.x, scale_range.y)
		var basis: Basis = Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.16, 0.16))
		var origin: Vector3 = Vector3(x, float(height_fn.call(x, z)) - 0.1, z)
		multi.set_instance_transform(placed, Transform3D(basis.scaled(Vector3.ONE * size), origin))
		var tint: Color = palette[rng.randi() % palette.size()]
		multi.set_instance_color(placed, tint.lightened(rng.randf() * 0.12).srgb_to_linear())
		placed += 1
	var instance: MultiMeshInstance3D = MultiMeshInstance3D.new()
	instance.name = node_name
	instance.multimesh = multi
	instance.material_override = material
	instance.extra_cull_margin = 4.0
	add_child(instance)
	return instance


static func _is_excluded(x: float, z: float, exclusions: Array[Vector3]) -> bool:
	for circle: Vector3 in exclusions:
		var dx: float = x - circle.x
		var dz: float = z - circle.y
		if dx * dx + dz * dz < circle.z * circle.z:
			return true
	return false


func _sway_material(sway: float, wet: float) -> Material:
	var material: Material
	if ResourceLoader.exists("res://shaders/grass_blade.gdshader"):
		material = MeshUtils.shader_material("res://shaders/grass_blade.gdshader", null)
	elif DisplayServer.get_name() != "headless":
		var shader: Shader = Shader.new()
		shader.code = """shader_type spatial;
render_mode cull_disabled;
uniform float sway_amount = 2.0;
uniform float wetness = 0.0;
uniform float motion_scale = 1.0;
void vertex() {
	mat3 m = mat3(MODEL_MATRIX);
	float s2 = max(dot(m[0], m[0]), 0.0001);
	float w = sin(TIME * 1.3 + MODEL_MATRIX[3].x * 0.05) * sway_amount * motion_scale * UV.y * UV.y;
	VERTEX += transpose(m) * vec3(w, 0.0, w * 0.6) / s2;
}
void fragment() {
	ALBEDO = COLOR.rgb * mix(0.4, 1.1, UV.y);
	ROUGHNESS = mix(0.7, 0.25, wetness);
}
"""
		var inline_material: ShaderMaterial = ShaderMaterial.new()
		inline_material.shader = shader
		material = inline_material
	else:
		material = MeshUtils.vertex_color_material(0.7, 0.0, true)
	if material is ShaderMaterial:
		(material as ShaderMaterial).set_shader_parameter(&"sway_amount", sway)
		(material as ShaderMaterial).set_shader_parameter(&"wetness", wet)
	_sway_materials.append(material)
	return material


# --- Meshes ----------------------------------------------------------------

# UV.y grows from root to tip and drives sway, tint and light leak.
static func _strip(verts: PackedVector3Array, normals: PackedVector3Array, uvs: PackedVector2Array, spine: PackedVector3Array, widths: PackedFloat32Array, side: Vector3, v0: float, v1: float) -> void:
	for i: int in spine.size() - 1:
		var last: float = float(spine.size() - 1)
		var va: float = lerpf(v0, v1, float(i) / last)
		var vb: float = lerpf(v0, v1, float(i + 1) / last)
		var n: Vector3 = side.cross(spine[i + 1] - spine[i]).normalized()
		var a: Vector3 = spine[i] - side * widths[i]
		var b: Vector3 = spine[i] + side * widths[i]
		var c: Vector3 = spine[i + 1] + side * widths[i + 1]
		var d: Vector3 = spine[i + 1] - side * widths[i + 1]
		verts.append_array([a, d, c])
		normals.append_array([n, n, n])
		uvs.append_array([Vector2(0.0, va), Vector2(0.0, vb), Vector2(1.0, vb)])
		if widths[i] > 0.0:
			verts.append_array([a, c, b])
			normals.append_array([n, n, n])
			uvs.append_array([Vector2(0.0, va), Vector2(1.0, vb), Vector2(1.0, va)])


static func _finish(verts: PackedVector3Array, normals: PackedVector3Array, uvs: PackedVector2Array) -> ArrayMesh:
	return MeshUtils.mesh_from_arrays(verts, normals, PackedColorArray(), uvs)


static func _blade_mesh() -> ArrayMesh:
	var verts: PackedVector3Array = PackedVector3Array()
	var normals: PackedVector3Array = PackedVector3Array()
	var uvs: PackedVector2Array = PackedVector2Array()
	# Three blades per tuft, so fewer instances cover more ground.
	for i: int in 3:
		var turn: float = TAU * float(i) / 3.0 + 0.4
		var out: Vector3 = Vector3(cos(turn), 0.0, sin(turn))
		var side: Vector3 = Vector3(-out.z, 0.0, out.x)
		var tall: float = 8.4 - 1.9 * float(i)
		var root: Vector3 = out * 0.35
		_strip(verts, normals, uvs,
			PackedVector3Array([root, root + out * 0.4 + Vector3.UP * tall * 0.38, root + out * 1.5 + Vector3.UP * tall * 0.74, root + out * 2.9 + Vector3.UP * tall]),
			PackedFloat32Array([0.30, 0.36, 0.24, 0.0]), side, 0.0, 1.0)
	return _finish(verts, normals, uvs)


static func _clover_mesh() -> ArrayMesh:
	var verts: PackedVector3Array = PackedVector3Array()
	var normals: PackedVector3Array = PackedVector3Array()
	var uvs: PackedVector2Array = PackedVector2Array()
	var top: Vector3 = Vector3(0.2, 3.4, 0.1)
	_strip(verts, normals, uvs, PackedVector3Array([Vector3.ZERO, top]), PackedFloat32Array([0.09, 0.07]), Vector3.RIGHT, 0.0, 0.55)
	for i: int in 3:
		var turn: float = TAU * float(i) / 3.0
		var out: Vector3 = Vector3(cos(turn), 0.0, sin(turn))
		var side: Vector3 = Vector3(-out.z, 0.0, out.x)
		_strip(verts, normals, uvs,
			PackedVector3Array([top, top + out * 0.8 + Vector3.UP * 0.22, top + out * 1.6 + Vector3.UP * 0.18, top + out * 1.95]),
			PackedFloat32Array([0.12, 0.78, 0.72, 0.18]), side, 0.55, 0.95)
	return _finish(verts, normals, uvs)


static func _flower_mesh() -> ArrayMesh:
	var verts: PackedVector3Array = PackedVector3Array()
	var normals: PackedVector3Array = PackedVector3Array()
	var uvs: PackedVector2Array = PackedVector2Array()
	var top: Vector3 = Vector3(0.0, 8.4, 0.0)
	_strip(verts, normals, uvs, PackedVector3Array([Vector3.ZERO, Vector3(0.3, 4.2, 0.0), top]), PackedFloat32Array([0.14, 0.11, 0.09]), Vector3.BACK, 0.0, 0.25)
	for i: int in 7:
		var turn: float = TAU * float(i) / 7.0
		var out: Vector3 = Vector3(cos(turn), 0.0, sin(turn))
		var side: Vector3 = Vector3(-out.z, 0.0, out.x)
		_strip(verts, normals, uvs,
			PackedVector3Array([top + out * 0.2, top + out * 1.1 + Vector3.UP * 0.45, top + out * 1.9 + Vector3.UP * 0.35]),
			PackedFloat32Array([0.14, 0.42, 0.12]), side, 0.85, 1.0)
	return _finish(verts, normals, uvs)


# --- Hero blades -----------------------------------------------------------

# Collision boxes and the drawn blade are swept from the same spine.
func _build_hero(index: int, origin: Vector3, tall: float, lean: float, yaw: float) -> StaticBody3D:
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "HeroBlade%d" % index
	body.collision_layer = GameConfig.LAYER_GRASS
	body.collision_mask = 0
	body.transform = Transform3D(Basis(Vector3.UP, yaw), origin)
	SurfaceMeta.tag(body, GameConfig.SurfaceType.WET_GRASS)
	add_child(body)
	var soup: MeshUtils.Soup = MeshUtils.Soup.new()
	var tint: Color = Color("5d8a34").lerp(Color("93b04c"), MathNoise.hash01(index, 3, 7))
	var prev: Vector3 = Vector3.ZERO
	for i: int in HERO_SEGMENTS:
		var t0: float = float(i) / float(HERO_SEGMENTS)
		var t1: float = float(i + 1) / float(HERO_SEGMENTS)
		var next: Vector3 = _hero_spine(t1, tall, lean)
		var along: Vector3 = next - prev
		var up: Vector3 = along.normalized()
		var basis: Basis = Basis(Vector3.RIGHT, up, Vector3.RIGHT.cross(up))
		var width: float = lerpf(4.6, 1.5, pow(t0, 1.6))
		var xf: Transform3D = Transform3D(basis, (prev + next) * 0.5)
		var size: Vector3 = Vector3(width, along.length() + 0.35, HERO_THICKNESS)
		var shape: BoxShape3D = BoxShape3D.new()
		shape.size = size
		var collider: CollisionShape3D = CollisionShape3D.new()
		collider.shape = shape
		collider.transform = xf
		body.add_child(collider)
		var c0: Color = tint.darkened(0.45 * (1.0 - t0))
		var c1: Color = tint.darkened(0.45 * (1.0 - t1))
		var w1: float = lerpf(4.6, 1.5, pow(t1, 1.6))
		_add_blade_section(soup, prev, next, _hero_normal(t0, tall, lean), _hero_normal(t1, tall, lean), width, w1, c0, c1)
		prev = next
	var tip_n: Vector3 = _hero_normal(1.0, tall, lean)
	var tip_dir: Vector3 = tip_n.cross(Vector3.RIGHT).normalized()
	_add_blade_section(soup, prev, prev + tip_dir * 2.2, tip_n, tip_n, 1.5, 0.12, tint, tint.lightened(0.15))
	var fallback: StandardMaterial3D = MeshUtils.vertex_color_material(0.6, 0.0, true)
	MeshUtils.add_mesh_instance(body, soup.to_mesh(), MeshUtils.shader_material("res://shaders/foliage_translucent.gdshader", fallback), "Mesh")
	return body


static func _hero_spine(t: float, tall: float, lean: float) -> Vector3:
	return Vector3(0.0, tall * (t - 0.12 * lean * t * t), tall * 0.55 * lean * t * t)


static func _hero_normal(t: float, tall: float, lean: float) -> Vector3:
	var along: Vector3 = (_hero_spine(t + 0.01, tall, lean) - _hero_spine(t - 0.01, tall, lean)).normalized()
	return Vector3.RIGHT.cross(along).normalized()


# A shallow V fold with thickness: two faces in front, two behind, two edges.
static func _add_blade_section(soup: MeshUtils.Soup, a: Vector3, b: Vector3, na: Vector3, nb: Vector3, wa: float, wb: float, ca: Color, cb: Color) -> void:
	var half: float = HERO_THICKNESS * 0.5
	for face: float in [1.0, -1.0]:
		for side: float in [1.0, -1.0]:
			var a_mid: Vector3 = a + na * (half * face * 0.75)
			var b_mid: Vector3 = b + nb * (half * face * 0.75)
			var a_out: Vector3 = a + Vector3.RIGHT * (side * wa * 0.5) + na * (half * face)
			var b_out: Vector3 = b + Vector3.RIGHT * (side * wb * 0.5) + nb * (half * face)
			var n0: Vector3 = (na * face + Vector3.RIGHT * (side * -0.18)).normalized()
			var n1: Vector3 = (nb * face + Vector3.RIGHT * (side * -0.18)).normalized()
			var rib_a: Color = ca.lightened(0.18)
			var rib_b: Color = cb.lightened(0.18)
			if face * side > 0.0:
				soup.tri_smooth(a_mid, b_mid, b_out, n0, n1, n1, rib_a, rib_b, cb)
				soup.tri_smooth(a_mid, b_out, a_out, n0, n1, n0, rib_a, cb, ca)
			else:
				soup.tri_smooth(a_mid, b_out, b_mid, n0, n1, n1, rib_a, cb, rib_b)
				soup.tri_smooth(a_mid, a_out, b_out, n0, n0, n1, rib_a, ca, cb)
	for side: float in [1.0, -1.0]:
		var n: Vector3 = Vector3.RIGHT * side
		var a0: Vector3 = a + n * (wa * 0.5) + na * half
		var a1: Vector3 = a + n * (wa * 0.5) - na * half
		var b0: Vector3 = b + n * (wb * 0.5) + nb * half
		var b1: Vector3 = b + n * (wb * 0.5) - nb * half
		if side > 0.0:
			soup.tri_smooth(a0, b0, b1, n, n, n, ca, cb, cb)
			soup.tri_smooth(a0, b1, a1, n, n, n, ca, cb, ca)
		else:
			soup.tri_smooth(a0, b1, b0, n, n, n, ca, cb, cb)
			soup.tri_smooth(a0, a1, b1, n, n, n, ca, ca, cb)

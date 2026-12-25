class_name OutlandsBuilder
extends Node3D
## Scenery of the outer lands: Lily Pond, Mushroom Hollow, Brickfall,
## Strawberry Vale, the Ant Hill and the Fallen Jar, plus two lost things in
## the far corners. Solid pieces collide with exactly what is drawn.

const PAD_LIFT: float = 0.2
const JAR_RADIUS: float = 28.0
# dx, dz from the hollow's centre, height, cap radius
const MUSHROOMS: Array[Vector4] = [
	Vector4(0.0, 0.0, 46.0, 19.0), Vector4(26.0, -14.0, 30.0, 12.0), Vector4(-28.0, -10.0, 36.0, 14.0), Vector4(-19.0, 24.0, 24.0, 10.0),
	Vector4(29.0, 19.0, 27.0, 11.0), Vector4(5.0, -34.0, 34.0, 13.0), Vector4(-44.0, 15.0, 19.0, 8.5), Vector4(46.0, -4.0, 20.0, 9.0), Vector4(11.0, 38.0, 15.0, 7.0),
]
const CAP_HUES: Array[Color] = [Color("7566c9"), Color("5c8fc4"), Color("9a68c4")]

## Named spots other systems place things on, filled in while building.
var points: Dictionary[String, Vector3] = {}

var _height_fn: Callable
var _matte: StandardMaterial3D
var _foliage: Material
var _gills: StandardMaterial3D
var _lamps: Array[OmniLight3D] = []


func build(height_fn: Callable, beacon_points: Dictionary[String, Vector3]) -> void:
	_height_fn = height_fn
	_matte = MeshUtils.vertex_color_material(0.86)
	_foliage = MeshUtils.shader_material("res://shaders/foliage_translucent.gdshader", MeshUtils.vertex_color_material(0.7, 0.0, true))
	_build_pond()
	_build_hollow()
	_build_bricks()
	_build_vale()
	_build_hill()
	_build_jar()
	_build_corners()
	for id: String in ["lily_pond", "mushroom_hollow", "brickfall", "strawberry_vale", "ant_hill", "fallen_jar"]:
		beacon_points[id] = points[id]


## The hollow lights up as the day goes dark.
func set_darkness(amount: float) -> void:
	_gills.albedo_color = Color("3b4a63").lerp(Color("7ff5e6"), amount)
	for lamp: OmniLight3D in _lamps:
		lamp.light_energy = 2.2 * amount
		lamp.visible = amount > 0.03


func _at(x: float, z: float, lift: float = 0.0) -> Vector3:
	return Vector3(x, float(_height_fn.call(x, z)) + lift, z)


func _solid(soup: MeshUtils.Soup, node_name: String, surface: int, xf: Transform3D = Transform3D.IDENTITY, material: Material = null) -> StaticBody3D:
	return MeshUtils.add_solid(self, soup.to_mesh(), _matte if material == null else material, node_name, surface, xf)


# --- Lily Pond -------------------------------------------------------------

func _build_pond() -> void:
	var center: Vector3 = Vector3(LandmarkData.POND.x, LandmarkData.POND_LEVEL, LandmarkData.POND.y)
	var reach: float = LandmarkData.POND_RADIUS * 1.07
	var rows: PackedVector2Array = PackedVector2Array()
	for i: int in 15:
		rows.append(Vector2(reach * (1.0 - float(i) / 14.0), 0.0))
	var water: MeshUtils.Soup = MeshUtils.Soup.new()
	MeshUtils.add_lathe(water, rows, 48, Color.WHITE, Color.WHITE)
	var clear: StandardMaterial3D = StandardMaterial3D.new()
	clear.albedo_color = Color(0.25, 0.52, 0.55, 0.75)
	clear.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	clear.roughness = 0.05
	var material: Material = MeshUtils.shader_material("res://shaders/water_meniscus.gdshader", clear)
	if material is ShaderMaterial:
		(material as ShaderMaterial).set_shader_parameter(&"pool_radius", reach)
		(material as ShaderMaterial).set_shader_parameter(&"ripple_size", 0.32)
	var surface: MeshInstance3D = MeshUtils.add_mesh_instance(self, water.to_mesh(), material, "PondWater", Transform3D(Basis.IDENTITY, center))
	surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# The middle leaf carries the great flower, and never sinks.
	var middle: MeshUtils.Soup = MeshUtils.Soup.new()
	add_pad(middle, 12.0)
	_solid(middle, "MiddlePad", GameConfig.SurfaceType.WET_GRASS, Transform3D(Basis.IDENTITY, center + Vector3.UP * PAD_LIFT))
	points["lily_pond"] = center + Vector3(0.0, 6.0, 5.0)

	var stones: MeshUtils.Soup = MeshUtils.Soup.new()
	for i: int in 26:
		var angle: float = TAU * float(i) / 26.0 + 0.1 * MathNoise.hash01(i, 1, 40)
		if absf(angle_difference(angle, PI)) < 0.3:
			continue
		var r: float = LandmarkData.POND_RADIUS * (1.06 + 0.07 * MathNoise.hash01(i, 2, 40))
		var size: float = 2.2 + 3.4 * MathNoise.hash01(i, 3, 40)
		MeshUtils.add_rock(stones, _at(center.x + cos(angle) * r, center.z + sin(angle) * r, 0.2), Vector3(size, size * 0.62, size * 0.9), 400 + i, Color("9b978a").lerp(Color("6f7a72"), MathNoise.hash01(i, 4, 40)), 9, 5)
	var perch: Vector2 = LandmarkData.POND + LawnLayout.FROG_ROCK
	MeshUtils.add_rock(stones, Vector3(perch.x, center.y - 1.0, perch.y), Vector3(11.0, 6.0, 9.5), 431, Color("7d8578"), 15, 8)
	_solid(stones, "PondStones", GameConfig.SurfaceType.TERRACOTTA)
	points["frog"] = Vector3(perch.x, center.y + 4.0, perch.y)

	var reeds: MeshUtils.Soup = MeshUtils.Soup.new()
	for i: int in 15:
		var angle: float = 0.5 + 0.13 * float(i) + (1.9 if i > 6 else 0.0)
		var r: float = LandmarkData.POND_RADIUS * (0.93 + 0.12 * MathNoise.hash01(i, 5, 40))
		var foot: Vector3 = _at(center.x + cos(angle) * r, center.z + sin(angle) * r, -1.0)
		var tall: float = 34.0 + 22.0 * MathNoise.hash01(i, 6, 40)
		var sway: Vector3 = Vector3(sin(angle * 9.0), 0.0, cos(angle * 7.0)) * 3.0
		MeshUtils.add_tube(reeds, PackedVector3Array([foot, foot + sway * 0.4 + Vector3.UP * tall * 0.5, foot + sway + Vector3.UP * tall]), PackedFloat32Array([0.8, 0.65, 0.45]), 7, Color("5f7d3c"), Color("93a75a"))
		if i % 2 == 0:
			var top: Vector3 = foot + sway + Vector3.UP * tall
			MeshUtils.add_tube(reeds, PackedVector3Array([top, top + Vector3.UP, top + Vector3.UP * 8.0, top + Vector3.UP * 9.0]), PackedFloat32Array([0.5, 1.6, 1.6, 0.4]), 9, Color("6a4326"), Color("845531"))
	_solid(reeds, "PondReeds", GameConfig.SurfaceType.WET_GRASS)

	var pier: MeshUtils.Soup = MeshUtils.Soup.new()
	var from: float = center.x - LandmarkData.POND_RADIUS * 1.12
	for i: int in 5:
		MeshUtils.add_tube(pier, PackedVector3Array([Vector3(from - 2.0, 1.7, center.z - 3.2 + 1.6 * float(i)), Vector3(from + 7.0, 1.9, center.z - 3.1 + 1.6 * float(i)), Vector3(from + 15.0, 1.5, center.z - 3.3 + 1.6 * float(i))]), PackedFloat32Array([0.8, 0.86, 0.78]), 8, Color("6d5139"), Color("93724e"))
	for end: float in [3.0, 13.5]:
		for side: float in [-1.0, 1.0]:
			MeshUtils.add_tube(pier, PackedVector3Array([Vector3(from + end, -6.0, center.z + side * 4.6), Vector3(from + end, 5.2, center.z + side * 4.6)]), PackedFloat32Array([0.7, 0.6]), 7, Color("5b4330"), Color("7d5f42"))
	_solid(pier, "MatchstickPier", GameConfig.SurfaceType.DRY_WOOD)
	points["pier"] = Vector3(from + 5.0, 2.7, center.z)


## A round floating leaf with a raised lip and pale ribs, its top at y = 0.3.
static func add_pad(soup: MeshUtils.Soup, r: float) -> void:
	MeshUtils.add_lathe(soup, PackedVector2Array([Vector2(0.0, -0.7), Vector2(r * 0.8, -0.6), Vector2(r, 0.1), Vector2(r * 0.985, 0.5), Vector2(r * 0.9, 0.3), Vector2(0.0, 0.3)]), 28, Color("7a4a4a"), Color("6fa84f"))
	for i: int in 9:
		var out: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, TAU * float(i) / 9.0)
		MeshUtils.add_tube(soup, PackedVector3Array([out * r * 0.08 + Vector3.UP * 0.26, out * r * 0.86 + Vector3.UP * 0.28]), PackedFloat32Array([0.16, 0.06]), 4, Color("a9cf7a"), Color("8abf62"))


# --- Mushroom Hollow -------------------------------------------------------

func _build_hollow() -> void:
	var center: Vector2 = LandmarkData.position_of("mushroom_hollow")
	_gills = StandardMaterial3D.new()
	_gills.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_gills.cull_mode = BaseMaterial3D.CULL_DISABLED
	var glow: MeshUtils.Soup = MeshUtils.Soup.new()
	for i: int in MUSHROOMS.size():
		var spec: Vector4 = MUSHROOMS[i]
		var foot: Vector3 = _at(center.x + spec.x, center.y + spec.y)
		var tall: float = spec.z
		var cap: float = spec.w
		var hue: Color = CAP_HUES[i % CAP_HUES.size()]
		var lean: Vector3 = Vector3(sin(float(i) * 2.3), 0.0, cos(float(i) * 1.7)) * tall * 0.06
		var top: Vector3 = foot + lean + Vector3.UP * tall
		var stem: MeshUtils.Soup = MeshUtils.Soup.new()
		MeshUtils.add_tube(stem, PackedVector3Array([foot + Vector3.DOWN * 1.5, foot + Vector3.UP * tall * 0.12, foot + lean * 0.3 + Vector3.UP * tall * 0.55, top]), PackedFloat32Array([tall * 0.12, tall * 0.085, tall * 0.062, tall * 0.07]), 12, Color("c9c2d6"), Color("eee8f2"))
		# Skirt ring below the cap.
		MeshUtils.add_lathe(stem, PackedVector2Array([Vector2(tall * 0.06, -0.5), Vector2(tall * 0.14, -1.4), Vector2(tall * 0.13, -0.8), Vector2(tall * 0.06, 0.5)]), 14, Color("d9d0e4"), Color("f3eef7"), foot + lean * 0.75 + Vector3.UP * tall * 0.78)
		_solid(stem, "HollowStem%d" % i, GameConfig.SurfaceType.DAMP_MOSS)
		var dome: MeshUtils.Soup = MeshUtils.Soup.new()
		MeshUtils.add_lathe(dome, PackedVector2Array([Vector2(tall * 0.05, -cap * 0.10), Vector2(cap * 0.96, -cap * 0.20), Vector2(cap, -cap * 0.12)]), 26, Color("cfc4dd"), Color("e6dcee"), top)
		MeshUtils.add_lathe(dome, PackedVector2Array([Vector2(cap, -cap * 0.12), Vector2(cap * 0.93, cap * 0.10), Vector2(cap * 0.72, cap * 0.30), Vector2(cap * 0.4, cap * 0.42), Vector2(0.0, cap * 0.46)]), 26, hue.darkened(0.3), hue.lightened(0.08), top)
		for spot: int in 9:
			var turn: float = float(spot) * 2.4 + float(i)
			var out: float = 0.25 + 0.065 * float(spot)
			var y: float = 0.47 - 0.42 * out * out
			CreatureMeshes.ball(dome, top + Vector3(cos(turn) * out, y - 0.02, sin(turn) * out) * cap, Vector3(1.0, 0.4, 1.0) * cap * (0.045 + 0.03 * MathNoise.hash01(spot, i, 41)), Color("efe6f5"), 8, 4, Color("efe6f5"))
		_solid(dome, "HollowCap%d" % i, GameConfig.SurfaceType.DAMP_MOSS)
		for gill: int in 24:
			var out: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, TAU * float(gill) / 24.0)
			var side: Vector3 = out.cross(Vector3.UP) * 0.10
			var a: Vector3 = top + out * tall * 0.07 + Vector3.DOWN * cap * 0.12
			var b: Vector3 = top + out * cap * 0.93 + Vector3.DOWN * cap * 0.21
			glow.quad(a - side, b - side, b + side + Vector3.DOWN * 0.3, a + side + Vector3.DOWN * 0.3, Color.WHITE)
		if i == 0:
			points["mushroom_hollow"] = top + Vector3.UP * (cap * 0.46 + 5.0)
			points["elder_gills"] = top + Vector3(cap * 0.55, -cap * 0.2 - 2.6, 0.0)
		if i < 3:
			var lamp: OmniLight3D = OmniLight3D.new()
			lamp.light_color = Color("7ff5e6")
			lamp.omni_range = 34.0
			lamp.position = foot + Vector3(4.0, tall * 0.55, 6.0)
			lamp.distance_fade_enabled = true
			lamp.distance_fade_begin = 130.0
			lamp.distance_fade_length = 30.0
			add_child(lamp)
			_lamps.append(lamp)
	var gills: MeshInstance3D = MeshUtils.add_mesh_instance(self, glow.to_mesh(), _gills, "Gills")
	gills.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	set_darkness(0.0)
	var litter: MeshUtils.Soup = MeshUtils.Soup.new()
	for i: int in 14:
		var angle: float = float(i) * 2.4
		var r: float = 14.0 + 3.0 * float(i)
		var spot: Vector3 = _at(center.x + cos(angle) * r, center.y + sin(angle) * r, 0.5)
		var along: Vector3 = Vector3(cos(angle * 3.0), 0.0, sin(angle * 3.0)) * (7.0 + 4.0 * MathNoise.hash01(i, 3, 41))
		MeshUtils.add_leaf(litter, spot - along, spot + along, Vector3.UP, 4.0, 1.4, Color("5d3f3a"), Color("a0673f").lerp(Color("7a4a62"), MathNoise.hash01(i, 4, 41)), 7)
	MeshUtils.add_mesh_instance(self, litter.to_mesh(), _foliage, "LeafLitter")


# --- Brickfall -------------------------------------------------------------

func _build_bricks() -> void:
	var spot: Vector2 = LandmarkData.position_of("brickfall")
	var ground: Vector3 = _at(spot.x, spot.y)
	var a: Transform3D = Transform3D(Basis(Vector3.UP, 0.12), ground + Vector3(-4.0, 29.0, 4.0))
	var b: Transform3D = Transform3D(Basis(Vector3.UP, 0.55), ground + Vector3(2.0, 89.0, -22.0))
	var c: Transform3D = Transform3D(Basis(Vector3.UP, -0.35) * Basis(Vector3.RIGHT, 0.42), ground + Vector3(16.0, 14.0, 106.0))
	_add_brick("BrickLower", a, Vector3(74.0, 62.0, 138.0), 3)
	_add_brick("BrickUpper", b, Vector3(78.0, 58.0, 76.0), 4)
	_add_brick("BrickRamp", c, Vector3(58.0, 34.0, 74.0), 5)
	points["brickfall"] = ground + Vector3(2.0, 123.5, -22.0)
	points["flag_0"] = a * Vector3(26.0, 32.4, 56.0)
	points["flag_1"] = b * Vector3(-26.0, 30.4, 26.0)
	points["flag_2"] = a * Vector3(38.6, -4.0, -20.0)
	points["brick_shade"] = a * Vector3(0.0, 32.4, 36.0)
	points["lizard"] = c * Vector3(4.0, 17.2, 4.0)
	var green: MeshUtils.Soup = MeshUtils.Soup.new()
	for i: int in 16:
		var on: Transform3D = a if i < 11 else b
		var u: float = -30.0 + 60.0 * MathNoise.hash01(i, 1, 42)
		var v: float = (-20.0 + 80.0 * MathNoise.hash01(i, 2, 42)) if i < 11 else (-30.0 + 60.0 * MathNoise.hash01(i, 2, 42))
		var size: float = 2.0 + 3.0 * MathNoise.hash01(i, 3, 42)
		MeshUtils.add_rock(green, on * Vector3(u, 30.8 if i < 11 else 28.8, v), Vector3(size * 1.6, size * 0.6, size * 1.4), 460 + i, Color("6d9440").lerp(Color("4a7236"), MathNoise.hash01(i, 4, 42)), 9, 5)
	_solid(green, "BrickMoss", GameConfig.SurfaceType.DAMP_MOSS)
	var rubble: MeshUtils.Soup = MeshUtils.Soup.new()
	for i: int in 20:
		var angle: float = TAU * float(i) / 20.0
		var out: Vector2 = Vector2(cos(angle) * (50.0 + 12.0 * MathNoise.hash01(i, 5, 42)), sin(angle) * (84.0 + 14.0 * MathNoise.hash01(i, 6, 42)))
		var size: float = 1.6 + 4.0 * MathNoise.hash01(i, 7, 42)
		if spot.x + out.x < -LandmarkData.WORLD_HALF + 6.0:
			continue
		MeshUtils.add_rock(rubble, _at(spot.x + out.x, spot.y + out.y, size * 0.2), Vector3(size, size * 0.7, size * 1.1), 480 + i, Color("b85a3c") if i % 3 != 0 else Color("bdb5a4"), 8, 5)
	_solid(rubble, "BrickRubble", GameConfig.SurfaceType.TERRACOTTA)


func _add_brick(node_name: String, xf: Transform3D, size: Vector3, seed_val: int) -> void:
	var soup: MeshUtils.Soup = MeshUtils.Soup.new()
	var half: Vector3 = size * 0.5
	for axis: int in 3:
		var u: int = (axis + 1) % 3
		var v: int = (axis + 2) % 3
		var us: PackedFloat32Array = _brick_steps(half[u])
		var vs: PackedFloat32Array = _brick_steps(half[v])
		for side: float in [-1.0, 1.0]:
			for i: int in us.size() - 1:
				for j: int in vs.size() - 1:
					var corner: Array[Vector3] = []
					for pick: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
						var p: Vector3 = Vector3.ZERO
						p[axis] = half[axis] * side
						p[u] = us[i + pick.x]
						p[v] = vs[j + pick.y]
						corner.append(_weather_brick(p, half, seed_val))
					var tone: float = MathNoise.hash01(i * 7 + axis * 91, j * 5 + int(side) * 13, seed_val)
					var color: Color = Color("bd6144").lerp(Color("ad5238"), tone)
					if tone > 0.95:
						color = Color("c9775a")
					if side > 0.0:
						soup.quad(corner[0], corner[3], corner[2], corner[1], color)
					else:
						soup.quad(corner[0], corner[1], corner[2], corner[3], color)
	_solid(soup, node_name, GameConfig.SurfaceType.TERRACOTTA, xf)


static func _brick_steps(half: float) -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array([-half, -half + 1.0, -half + 3.2])
	var inner: float = half - 3.2
	var count: int = maxi(roundi(inner * 2.0 / 9.0), 1)
	for i: int in range(1, count + 1):
		out.append(-inner + inner * 2.0 * float(i) / float(count))
	out.append_array([half - 1.0, half])
	return out


# Rounds the edges, then dents the faces. Depends only on the position, so
# neighbouring faces still meet.
static func _weather_brick(p: Vector3, half: Vector3, seed_val: int) -> Vector3:
	var core: Vector3 = p.clamp(-half + Vector3.ONE * 3.2, half - Vector3.ONE * 3.2)
	var out: Vector3 = (p - core).normalized()
	var dent: float = 1.3 * MathNoise.value2(p.x * 0.09 + p.y * 0.05 + 20.0, p.z * 0.09 - p.y * 0.07 + 20.0, seed_val)
	return core + out * (3.2 - dent)


# --- Strawberry Vale -------------------------------------------------------

func _build_vale() -> void:
	var center: Vector2 = LandmarkData.position_of("strawberry_vale")
	var stems: MeshUtils.Soup = MeshUtils.Soup.new()
	var leaves: MeshUtils.Soup = MeshUtils.Soup.new()
	var fruit: MeshUtils.Soup = MeshUtils.Soup.new()
	var crowns: Array[Vector2] = [Vector2(0.0, 0.0), Vector2(-38.0, -4.0), Vector2(36.0, -10.0), Vector2(-14.0, 30.0), Vector2(26.0, 28.0)]
	for i: int in crowns.size():
		var foot: Vector3 = _at(center.x + crowns[i].x, center.y + crowns[i].y)
		MeshUtils.add_rock(stems, foot + Vector3.UP * 0.6, Vector3(3.2, 2.6, 3.2), 520 + i, Color("6b4a2c"), 9, 5)
		for leaf: int in 5:
			var angle: float = TAU * float(leaf) / 5.0 + float(i) * 0.7
			var out: Vector3 = Vector3(cos(angle), 0.0, sin(angle))
			var tall: float = 24.0 + 14.0 * MathNoise.hash01(i, leaf, 43)
			var top: Vector3 = foot + out * tall * 0.42 + Vector3.UP * tall
			MeshUtils.add_tube(stems, PackedVector3Array([foot, foot + out * tall * 0.12 + Vector3.UP * tall * 0.55, top]), PackedFloat32Array([1.05, 0.8, 0.55]), 7, Color("8a4f3a"), Color("7ba04c"))
			for lobe: int in 3:
				var dir: Vector3 = out.rotated(Vector3.UP, (float(lobe) - 1.0) * 1.15)
				var length: float = 15.0 if lobe == 1 else 12.5
				MeshUtils.add_leaf(leaves, top, top + dir * length + Vector3.DOWN * 2.0, Vector3.UP, length * 0.42, 2.4, Color("5d8f3c"), Color("86b552"), 7)
		for berry: int in (1 if i == 0 else 2):
			var angle: float = float(i) * 1.9 + 2.6 * float(berry) + 0.9
			var out: Vector3 = Vector3(cos(angle), 0.0, sin(angle))
			var size: float = 13.0 if i == 0 else 6.0 + 3.0 * MathNoise.hash01(i, berry, 44)
			var spot: Vector3 = foot + out * (22.0 if i == 0 else 16.0)
			var hang: Vector3 = _at(spot.x, spot.z, size * (0.95 if i == 0 else 1.15 + 0.5 * float(berry)))
			_add_berry(fruit, hang, size)
			var knot: Vector3 = hang + Vector3.UP * size * 1.0
			MeshUtils.add_tube(stems, PackedVector3Array([foot, foot + out * 5.0 + Vector3.UP * (hang.y - foot.y + size * 2.0), knot + Vector3.UP * size * 0.5 - out * 2.0, knot]), PackedFloat32Array([0.8, 0.65, 0.5, 0.5]), 6, Color("8a4f3a"), Color("8fae58"))
			if i == 0:
				points["king_berry"] = hang + Vector3.UP * size * 0.8 + out * size * 0.35
				points["strawberry_vale"] = hang + Vector3.UP * (size + 5.0)
	_solid(stems, "BerryStems", GameConfig.SurfaceType.WET_GRASS)
	MeshUtils.add_mesh_instance(self, leaves.to_mesh(), _foliage, "BerryLeaves")
	_solid(fruit, "Strawberries", GameConfig.SurfaceType.DRY_WOOD, Transform3D.IDENTITY, MeshUtils.vertex_color_material(0.32))


func _add_berry(soup: MeshUtils.Soup, at: Vector3, r: float) -> void:
	var red: Color = Color("d32f35")
	MeshUtils.add_lathe(soup, PackedVector2Array([Vector2(0.0, -r * 1.12), Vector2(r * 0.34, -r * 0.94), Vector2(r * 0.68, -r * 0.45), Vector2(r * 0.92, r * 0.1), Vector2(r * 0.9, r * 0.5), Vector2(r * 0.6, r * 0.84), Vector2(0.0, r * 0.92)]), 22, red.darkened(0.12), red, at)
	for i: int in 44:
		var v: float = -0.85 + 1.5 * float(i) / 43.0
		var turn: float = float(i) * 2.399
		var wide: float = lerpf(0.42, 0.92, smoothstep(-0.95, 0.1, v)) * (1.0 if v < 0.45 else 0.93)
		CreatureMeshes.ball(soup, at + Vector3(cos(turn) * wide, v, sin(turn) * wide) * r, Vector3(0.045, 0.07, 0.045) * r, Color("f3cf62"), 5, 3, Color("f3cf62"))
	for i: int in 7:
		var out: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, TAU * float(i) / 7.0)
		MeshUtils.add_box(soup, Transform3D(Basis.looking_at(out, Vector3.UP) * Basis(Vector3.RIGHT, -0.32), at + out * r * 0.5 + Vector3.UP * r * 0.9), Vector3(r * 0.24, r * 0.05, r * 0.8), Color("6f9f45"))


# --- Ant Hill --------------------------------------------------------------

func _build_hill() -> void:
	var center: Vector2 = LandmarkData.position_of("ant_hill")
	var top: Vector3 = _at(center.x, center.y)
	points["ant_hill"] = top + Vector3(0.0, 12.0, 0.0)
	points["queen"] = _at(center.x + 11.0, center.y - 7.0)
	var straw: MeshUtils.Soup = MeshUtils.Soup.new()
	for i: int in 46:
		var angle: float = float(i) * 2.399
		var r: float = 11.0 + 0.62 * float(i)
		var spot: Vector3 = _at(center.x + cos(angle) * r, center.y + sin(angle) * r, 0.2)
		var turn: float = angle + 1.2 + MathNoise.hash01(i, 1, 45)
		var along: Vector3 = Vector3(cos(turn), 0.0, sin(turn)) * (3.0 + 4.0 * MathNoise.hash01(i, 2, 45))
		var a: Vector3 = _at(spot.x - along.x, spot.z - along.z, 0.35)
		var b: Vector3 = _at(spot.x + along.x, spot.z + along.z, 0.35)
		MeshUtils.add_tube(straw, PackedVector3Array([a, spot + Vector3.UP * 0.5, b]), PackedFloat32Array([0.3, 0.38, 0.26]), 5, Color("8d6a3f"), Color("c9a565"))
	_solid(straw, "HillStraw", GameConfig.SurfaceType.DRY_WOOD)
	var holes: MeshUtils.Soup = MeshUtils.Soup.new()
	for i: int in 6:
		var angle: float = 0.4 + float(i) * 1.05
		var r: float = 0.0 if i == 0 else 20.0 + 3.0 * float(i % 3)
		var spot: Vector3 = _at(center.x + cos(angle) * r, center.y + sin(angle) * r)
		var up: Vector3 = Critter.ground_normal(_height_fn, spot)
		var frame: Basis = Basis(MathNoise.any_tangent(up), up, MathNoise.any_tangent(up).cross(up))
		var disc: MeshUtils.Soup = MeshUtils.Soup.new()
		var wide: float = 3.4 if i == 0 else 2.0
		MeshUtils.add_lathe(disc, PackedVector2Array([Vector2(wide * 1.5, -0.4), Vector2(wide * 1.25, 0.8), Vector2(wide, 0.5)]), 14, Color("a87f4c"), Color("8a6338"))
		MeshUtils.add_lathe(disc, PackedVector2Array([Vector2(wide * 1.02, 0.34), Vector2(0.0, 0.28)]), 14, Color("21160e"), Color("0f0a07"))
		for v: int in disc.verts.size():
			holes.verts.append(spot + frame * disc.verts[v])
			holes.normals.append(frame * disc.normals[v])
		holes.colors.append_array(disc.colors)
		holes.uvs.append_array(disc.uvs)
	MeshUtils.add_mesh_instance(self, holes.to_mesh(), _matte, "HillDoors")


# --- Fallen Jar ------------------------------------------------------------

func _build_jar() -> void:
	var spot: Vector2 = LandmarkData.position_of("fallen_jar")
	var ground: Vector3 = _at(spot.x, spot.y)
	var mouth: Vector3 = Vector3(-1.0, 0.0, 1.0).normalized()
	var side: Vector3 = Vector3.UP.cross(mouth)
	var xf: Transform3D = Transform3D(Basis(side, mouth, side.cross(mouth)), ground + Vector3.UP * 17.0)
	var r: float = JAR_RADIUS
	var glass: MeshUtils.Soup = MeshUtils.Soup.new()
	MeshUtils.add_lathe(glass, PackedVector2Array([
		Vector2(0.0, -42.0), Vector2(r - 4.0, -42.0), Vector2(r, -37.0), Vector2(r, 22.0), Vector2(r - 2.0, 28.0), Vector2(21.4, 34.0), Vector2(21.4, 42.0),
		Vector2(20.0, 42.0), Vector2(20.0, 34.2), Vector2(r - 3.4, 27.4), Vector2(r - 1.4, 21.6), Vector2(r - 1.4, -36.4), Vector2(r - 5.0, -40.6), Vector2(0.0, -40.6)]), 40, Color.WHITE, Color.WHITE)
	var clear: StandardMaterial3D = StandardMaterial3D.new()
	clear.albedo_color = Color(0.8, 0.95, 0.95, 0.2)
	clear.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var jar: StaticBody3D = _solid(glass, "FallenJar", GameConfig.SurfaceType.PAINTED_ENAMEL, xf, MeshUtils.shader_material("res://shaders/glass_jar.gdshader", clear))
	(jar.get_node(^"Mesh") as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	points["fallen_jar"] = ground + mouth * 52.0 + Vector3.UP * 6.0
	points["archive"] = ground - mouth * 16.0
	points["jar_back"] = ground - mouth * 30.0 + side * 9.0
	points["jar_top"] = ground + Vector3.UP * (17.0 + r + 1.6) - mouth * 20.0
	var shelf: MeshUtils.Soup = MeshUtils.Soup.new()
	for i: int in 14:
		var along: float = -33.0 + 3.6 * float(i)
		var wing: float = 1.0 if i % 2 == 0 else -1.0
		var at: Vector3 = ground + mouth * along + side * wing * (12.0 + 3.0 * MathNoise.hash01(i, 1, 46))
		for sheet: int in 2 + i % 4:
			MeshUtils.add_box(shelf, Transform3D(Basis(Vector3.UP, 2.4 * MathNoise.hash01(i, sheet, 47)), at + Vector3.UP * (0.3 + 0.62 * float(sheet))), Vector3(5.4, 0.5, 4.0), UiKit.PAPER.lerp(UiKit.PAPER_DARK, MathNoise.hash01(i, sheet, 48)))
	_solid(shelf, "ArchiveStacks", GameConfig.SurfaceType.DRY_WOOD)
	var lid: MeshUtils.Soup = MeshUtils.Soup.new()
	MeshUtils.add_lathe(lid, PackedVector2Array([Vector2(0.0, -4.0), Vector2(22.5, -4.0), Vector2(23.0, -3.0), Vector2(23.0, 4.0), Vector2(21.8, 4.0), Vector2(21.8, -2.6), Vector2(0.0, -2.6)]), 36, Color("a8864a"), Color("cfae66"))
	var rest: Vector3 = ground + mouth * 74.0 + side * 30.0
	_solid(lid, "JarLid", GameConfig.SurfaceType.RUSTED_IRON, Transform3D(Basis(side, 0.16), _at(rest.x, rest.z, 3.4)), MeshUtils.vertex_color_material(0.35, 0.6))


# --- The far corners -------------------------------------------------------

func _build_corners() -> void:
	var cone: MeshUtils.Soup = MeshUtils.Soup.new()
	var foot: Vector3 = _at(LawnLayout.PINE_CONE.x, LawnLayout.PINE_CONE.y)
	MeshUtils.add_lathe(cone, PackedVector2Array([Vector2(8.0, -1.0), Vector2(13.0, 8.0), Vector2(11.0, 24.0), Vector2(6.0, 38.0), Vector2(0.0, 44.0)]), 14, Color("5d4028"), Color("6d4c30"), foot)
	for i: int in 78:
		var t: float = float(i) / 77.0
		var angle: float = float(i) * 2.399
		var out: Vector3 = Vector3(cos(angle), 0.0, sin(angle))
		var r: float = lerpf(14.5, 4.0, t * t)
		var frame: Basis = Basis.looking_at(out, Vector3.UP) * Basis(Vector3.RIGHT, 0.45)
		MeshUtils.add_box(cone, Transform3D(frame, foot + out * r + Vector3.UP * (2.0 + 40.0 * t)), Vector3(6.2, 1.5, 7.0) * lerpf(1.0, 0.55, t), Color("8a6240").lerp(Color("b58a58"), MathNoise.hash01(i, 1, 49)))
	_solid(cone, "PineCone", GameConfig.SurfaceType.DRY_WOOD)
	points["pine_top"] = foot + Vector3.UP * 45.0

	var key: MeshUtils.Soup = MeshUtils.Soup.new()
	var at: Vector3 = _at(LawnLayout.LOST_KEY.x, LawnLayout.LOST_KEY.y, 2.6)
	var brass: Color = Color("c79a3e")
	var bow: PackedVector3Array = PackedVector3Array()
	var width: PackedFloat32Array = PackedFloat32Array()
	for i: int in 25:
		var angle: float = TAU * float(i) / 24.0
		bow.append(at + Vector3(cos(angle) * 11.0, 0.0, sin(angle) * 11.0))
		width.append(2.5)
	MeshUtils.add_tube(key, bow, width, 9, brass, brass.lightened(0.1))
	MeshUtils.add_tube(key, PackedVector3Array([at + Vector3(11.0, 0.0, 0.0), at + Vector3(34.0, 0.4, 0.0), at + Vector3(58.0, 0.0, 0.0)]), PackedFloat32Array([2.4, 2.2, 2.4]), 10, brass, brass)
	for i: int in 3:
		MeshUtils.add_box(key, Transform3D(Basis.IDENTITY, at + Vector3(41.0 + 6.5 * float(i), 0.0, 5.0)), Vector3(3.4, 2.6, 9.0 - 2.0 * float(i % 2)), brass.darkened(0.1))
	_solid(key, "LostKey", GameConfig.SurfaceType.RUSTED_IRON, Transform3D.IDENTITY, MeshUtils.vertex_color_material(0.35, 0.65))
	points["key_eye"] = at + Vector3(0.0, -0.6, 0.0)

class_name FarlandsBuilder
extends Node3D
## Scenery of the far garden: Boot Town, the Great Sandpit, the Stone Gnome,
## the Blue Teacup, the Old Root, the Great Wheel, the Fallen Hive and the
## Lantern Pumpkin. Solid pieces collide with exactly what is drawn.

const SIGHT: float = 420.0
const WHEEL_RADIUS: float = 82.0
const WHEEL_TILT: float = 0.34
const SPOKES: int = 20
const COMB_CELL: float = 6.4
const TEA_LEVEL: float = 31.0
const CUP_RADIUS: float = 31.0

## Named spots other systems place things on, filled in while building.
var points: Dictionary[String, Vector3] = {}

var _height_fn: Callable
var _matte: StandardMaterial3D
var _gloss: StandardMaterial3D
var _metal: StandardMaterial3D
var _foliage: Material
var _flame: StandardMaterial3D
var _lamps: Array[OmniLight3D] = []


func build(height_fn: Callable, beacon_points: Dictionary[String, Vector3]) -> void:
	_height_fn = height_fn
	_matte = MeshUtils.vertex_color_material(0.88)
	_gloss = MeshUtils.vertex_color_material(0.28)
	_metal = MeshUtils.vertex_color_material(0.35, 0.6)
	_foliage = MeshUtils.shader_material("res://shaders/foliage_translucent.gdshader", MeshUtils.vertex_color_material(0.7, 0.0, true))
	_flame = MeshUtils.vertex_color_material(0.6)
	_flame.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_build_boot()
	_build_sandpit()
	_build_gnome()
	_build_teacup()
	_build_root()
	_build_wheel()
	_build_hive()
	_build_pumpkin()
	for entry: Dictionary in LandmarkData.LANDMARKS:
		if entry.get("far", false):
			beacon_points[entry["id"]] = points[entry["id"]]


## Lamps and candles burn brighter as the day goes dark.
func set_darkness(amount: float) -> void:
	for lamp: OmniLight3D in _lamps:
		lamp.light_energy = lerpf(0.7, 2.6, amount)
	_flame.albedo_color = Color(1.0, 1.0, 1.0).lerp(Color(1.25, 1.2, 1.1), amount)


func _at(x: float, z: float, lift: float = 0.0) -> Vector3:
	return Vector3(x, float(_height_fn.call(x, z)) + lift, z)


func _ground(id: String) -> Vector3:
	var spot: Vector2 = LandmarkData.position_of(id)
	return _at(spot.x, spot.y)


func _solid(soup: MeshUtils.Soup, node_name: String, surface: int, xf: Transform3D = Transform3D.IDENTITY, material: Material = null, sight: float = SIGHT) -> StaticBody3D:
	var body: StaticBody3D = MeshUtils.add_solid(self, soup.to_mesh(), _matte if material == null else material, node_name, surface, xf)
	(body.get_node(^"Mesh") as MeshInstance3D).visibility_range_end = sight
	return body


func _dress(soup: MeshUtils.Soup, node_name: String, material: Material, sight: float = 200.0) -> void:
	MeshUtils.add_mesh_instance(self, soup.to_mesh(), material, node_name).visibility_range_end = sight


func _lamp(at: Vector3, reach: float, color: Color = Color("ffc36a")) -> void:
	var lamp: OmniLight3D = OmniLight3D.new()
	lamp.position = at
	lamp.omni_range = reach
	lamp.light_color = color
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 120.0
	lamp.distance_fade_length = 40.0
	add_child(lamp)
	_lamps.append(lamp)


## A hollow shell with holes: `outer` gives the surface point for (around, down)
## in 0..1, `hole` tells which cells are cut away. Cut edges get walls.
static func add_carved_shell(soup: MeshUtils.Soup, columns: int, rows: int, thick: float, outer: Callable, hole: Callable, color: Callable, inside: Color) -> void:
	var skin: Array[PackedVector3Array] = []
	var lining: Array[PackedVector3Array] = []
	var normals: Array[PackedVector3Array] = []
	for r: int in rows + 1:
		var line: PackedVector3Array = PackedVector3Array()
		var line_n: PackedVector3Array = PackedVector3Array()
		var line_in: PackedVector3Array = PackedVector3Array()
		for c: int in columns:
			var u: float = float(c) / float(columns)
			var v: float = clampf(float(r) / float(rows), 0.004, 0.996)
			var p: Vector3 = outer.call(u, v)
			var n: Vector3 = ((outer.call(u, v + 0.004) as Vector3) - p).cross((outer.call(u + 0.004, v) as Vector3) - p).normalized()
			if n.dot(p - (outer.call(u + 0.5, v) as Vector3)) < 0.0:
				n = -n
			line.append(p)
			line_n.append(n)
			line_in.append(p - n * thick)
		skin.append(line)
		normals.append(line_n)
		lining.append(line_in)
	var gone: Callable = func(c: int, r: int) -> bool:
		return r < 0 or r >= rows or bool(hole.call((float(posmod(c, columns)) + 0.5) / float(columns), (float(r) + 0.5) / float(rows)))
	for r: int in rows:
		for c: int in columns:
			if gone.call(c, r):
				continue
			var e: int = (c + 1) % columns
			var tint: Color = color.call((float(c) + 0.5) / float(columns), (float(r) + 0.5) / float(rows))
			_face(soup, [skin[r][c], skin[r][e], skin[r + 1][e], skin[r + 1][c]], [normals[r][c], normals[r][e], normals[r + 1][e], normals[r + 1][c]], tint)
			_face(soup, [lining[r][c], lining[r][e], lining[r + 1][e], lining[r + 1][c]], [-normals[r][c], -normals[r][e], -normals[r + 1][e], -normals[r + 1][c]], inside)
			var middle: Vector3 = (skin[r][c] + skin[r + 1][e] + lining[r][c] + lining[r + 1][e]) * 0.25
			var edges: Array[Array] = [[gone.call(c - 1, r), r, c, r + 1, c], [gone.call(c + 1, r), r, e, r + 1, e], [r > 0 and gone.call(c, r - 1), r, c, r, e], [r < rows - 1 and gone.call(c, r + 1), r + 1, c, r + 1, e]]
			for edge: Array in edges:
				if not edge[0]:
					continue
				var a: Vector3 = skin[edge[1]][edge[2]]
				var b: Vector3 = skin[edge[3]][edge[4]]
				var c1: Vector3 = lining[edge[3]][edge[4]]
				var d: Vector3 = lining[edge[1]][edge[2]]
				var n: Vector3 = ((a + b + c1 + d) * 0.25 - middle).normalized()
				_face(soup, [a, b, c1, d], [n, n, n, n], inside.lerp(tint, 0.35))


# Four corners in order around, wound so the front looks along the normals.
static func _face(soup: MeshUtils.Soup, p: Array[Vector3], n: Array[Vector3], color: Color) -> void:
	var along: Vector3 = (p[0] - p[2]).cross(p[0] - p[1])
	if along.dot(n[0] + n[2]) >= 0.0:
		soup.tri_smooth(p[0], p[1], p[2], n[0], n[1], n[2], color, color, color)
		soup.tri_smooth(p[0], p[2], p[3], n[0], n[2], n[3], color, color, color)
	else:
		soup.tri_smooth(p[0], p[2], p[1], n[0], n[2], n[1], color, color, color)
		soup.tri_smooth(p[0], p[3], p[2], n[0], n[3], n[2], color, color, color)


# --- Boot Town -------------------------------------------------------------

func _build_boot() -> void:
	var ground: Vector3 = _ground("boot_town")
	var rubber: Color = Color("3f7f9f")
	var mouth: Vector3 = Vector3.LEFT
	var side: Vector3 = Vector3.UP.cross(mouth)
	var axis: Vector3 = ground + Vector3.UP * 26.0
	var shaft: MeshUtils.Soup = MeshUtils.Soup.new()
	MeshUtils.add_lathe(shaft, PackedVector2Array([Vector2(0.0, -66.0), Vector2(20.0, -63.0), Vector2(32.0, -54.0), Vector2(36.0, -40.0), Vector2(36.0, 40.0), Vector2(38.5, 44.0)]), 36, rubber.darkened(0.12), rubber)
	MeshUtils.add_lathe(shaft, PackedVector2Array([Vector2(38.5, 44.0), Vector2(38.5, 57.0), Vector2(36.0, 59.0), Vector2(33.6, 59.0)]), 36, Color("e8c45a"), Color("f0d27a"))
	MeshUtils.add_lathe(shaft, PackedVector2Array([Vector2(33.6, 59.0), Vector2(33.2, 40.0), Vector2(33.2, -40.0), Vector2(28.0, -52.0), Vector2(16.0, -60.0), Vector2(0.0, -62.0)]), 36, Color("c9b18a"), Color("8a7556"))
	_solid(shaft, "BootShaft", GameConfig.SurfaceType.TERRACOTTA, Transform3D(Basis(side, mouth, side.cross(mouth)), axis), _gloss)
	var foot: MeshUtils.Soup = MeshUtils.Soup.new()
	MeshUtils.add_tube(foot, PackedVector3Array([axis + Vector3(46.0, 0.0, 12.0), axis + Vector3(48.0, -1.0, -20.0), axis + Vector3(46.0, -5.0, -58.0), axis + Vector3(44.0, -8.0, -92.0), axis + Vector3(43.0, -9.0, -108.0)]), PackedFloat32Array([30.0, 33.0, 28.0, 25.0, 14.0]), 26, rubber.darkened(0.08), rubber, 0.92)
	for i: int in 13:
		MeshUtils.add_box(foot, Transform3D(Basis(Vector3.UP, 0.03), axis + Vector3(78.0 - 0.45 * float(i), -7.0, 22.0 - 11.0 * float(i))), Vector3(9.0, 44.0 - 0.7 * absf(float(i) - 5.0), 8.2), Color("2e3238"))
	_solid(foot, "BootFoot", GameConfig.SurfaceType.TERRACOTTA, Transform3D.IDENTITY, _gloss)

	# The street: matchbox houses down both sides, washing lines overhead.
	var houses: MeshUtils.Soup = MeshUtils.Soup.new()
	var glass: MeshUtils.Soup = MeshUtils.Soup.new()
	var paints: Array[Color] = [Color("c9543f"), Color("e0b04a"), Color("6f9a6a"), Color("d8cbb0"), Color("7d86b0"), Color("c07a4a")]
	for i: int in 8:
		var wing: float = -1.0 if i % 2 == 0 else 1.0
		var x: float = ground.x - 46.0 + 7.4 * float(i)
		var tall: float = 9.0 + 7.0 * MathNoise.hash01(i, 1, 60)
		var at: Vector3 = Vector3(x, ground.y, ground.z + wing * 15.6)
		var turn: Basis = Basis(Vector3.UP, 0.10 * (MathNoise.hash01(i, 2, 60) - 0.5))
		MeshUtils.add_box(houses, Transform3D(turn, at + Vector3.UP * (tall * 0.5 - 1.0)), Vector3(8.0, tall + 2.0, 7.0), paints[i % paints.size()])
		var ridge: PackedVector3Array = PackedVector3Array([at + Vector3(-4.8, tall, 0.0), at + Vector3(4.8, tall, 0.0)])
		MeshUtils.add_tube(houses, ridge, PackedFloat32Array([4.6, 4.6]), 3, Color("6a4a3a"), Color("7d5844"), 0.8, Vector3.UP)
		MeshUtils.add_box(houses, Transform3D(turn, at + Vector3(-1.8, 1.8, -wing * 3.6)), Vector3(2.2, 4.0, 0.4), Color("3d2c22"))
		for pane: int in 2:
			MeshUtils.add_box(glass, Transform3D(turn, at + Vector3(1.6, 2.6 + 4.2 * float(pane), -wing * 3.65)), Vector3(1.9, 1.9, 0.3), Color("ffdf8a"))
	_solid(houses, "BootHouses", GameConfig.SurfaceType.DRY_WOOD, Transform3D.IDENTITY, null, 220.0)
	_dress(glass, "BootWindows", _flame)
	var lines: MeshUtils.Soup = MeshUtils.Soup.new()
	for i: int in 3:
		var x: float = ground.x - 44.0 + 20.0 * float(i)
		var rope: PackedVector3Array = PackedVector3Array()
		var girth: PackedFloat32Array = PackedFloat32Array()
		for s: int in 7:
			var u: float = float(s) / 6.0
			rope.append(Vector3(x + 3.0 * u, ground.y + 27.0 - 4.0 * sin(u * PI), ground.z + lerpf(-29.0, 29.0, u)))
			girth.append(0.14)
		MeshUtils.add_tube(lines, rope, girth, 4, UiKit.CREAM, UiKit.CREAM)
		for s: int in range(1, 6):
			MeshUtils.add_leaf(lines, rope[s], rope[s] + Vector3(0.3, -5.0, 0.0), Vector3.RIGHT, 2.0, 0.4, paints[(s + i) % paints.size()], paints[(s + i) % paints.size()].lightened(0.2), 4)
	_dress(lines, "BootWashing", CreatureMeshes.body_material())
	_lamp(ground + Vector3(-34.0, 22.0, 0.0), 46.0)
	_lamp(ground + Vector3(0.0, 22.0, 0.0), 40.0)
	points["boot_town"] = ground + Vector3(4.0, 6.0, 0.0)
	points["boot_square"] = ground + Vector3(-14.0, 0.0, 5.0)
	points["boot_top"] = axis + Vector3(-20.0, 37.0, 0.0)
	points["boot_toe"] = axis + Vector3(44.0, 18.0, -92.0)


# --- The Great Sandpit -----------------------------------------------------

func _build_sandpit() -> void:
	var ground: Vector3 = _ground("sandpit")
	var wet: Color = Color("c49a5c")
	var castle: MeshUtils.Soup = MeshUtils.Soup.new()
	for spec: Vector4 in [Vector4(0.0, 0.0, 14.0, 30.0), Vector4(-23.0, 9.0, 8.0, 18.0), Vector4(20.0, 13.0, 8.0, 20.0), Vector4(5.0, -23.0, 8.0, 17.0)]:
		var foot: Vector3 = Vector3(ground.x + spec.x, ground.y - 2.0, ground.z + spec.y)
		MeshUtils.add_lathe(castle, PackedVector2Array([Vector2(spec.z * 1.12, 0.0), Vector2(spec.z, spec.w), Vector2(spec.z - 2.4, spec.w), Vector2(spec.z - 2.6, spec.w - 1.6), Vector2(0.0, spec.w - 1.4)]), 24, wet.darkened(0.12), wet.lightened(0.08), foot)
		var teeth: int = 8 if spec.z > 10.0 else 6
		for i: int in teeth:
			var out: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, TAU * float(i) / float(teeth))
			MeshUtils.add_box(castle, Transform3D(Basis.looking_at(out, Vector3.UP), foot + out * (spec.z - 1.3) + Vector3.UP * (spec.w + 1.2)), Vector3(spec.z * 0.42, 3.2, 2.4), wet.lightened(0.05))
	for i: int in 3:
		var angle: float = 0.4 + TAU * float(i) / 3.0
		var out: Vector3 = Vector3(cos(angle), 0.0, sin(angle))
		MeshUtils.add_box(castle, Transform3D(Basis.looking_at(out.cross(Vector3.UP), Vector3.UP), ground + out * 21.0 + Vector3.UP * 3.0), Vector3(4.0, 12.0, 26.0), wet)
	_solid(castle, "SandCastle", GameConfig.SurfaceType.TERRACOTTA)
	points["sandpit"] = ground + Vector3(0.0, 33.0, 0.0)
	points["castle_top"] = ground + Vector3(20.0, 18.0, 13.0)

	var toys: MeshUtils.Soup = MeshUtils.Soup.new()
	var red: Color = Color("cf3f36")
	var lying: Transform3D = Transform3D(Basis(Vector3(0.35, 0.0, 0.94).normalized(), PI * 0.5 - 0.14), _at(ground.x - 6.0, ground.z + 70.0, 15.0))
	var pail: MeshUtils.Soup = MeshUtils.Soup.new()
	MeshUtils.add_lathe(pail, PackedVector2Array([Vector2(0.0, -22.0), Vector2(15.0, -22.0), Vector2(20.0, 20.0), Vector2(22.0, 21.0), Vector2(22.0, 23.0), Vector2(18.8, 23.0), Vector2(14.0, -20.6), Vector2(0.0, -20.6)]), 30, red.darkened(0.15), red)
	_solid(pail, "ToyBucket", GameConfig.SurfaceType.TERRACOTTA, lying, _gloss)
	points["bucket"] = lying * Vector3(0.0, -8.0, 0.0) + Vector3.DOWN * 14.6
	var stick: Vector3 = _at(ground.x + 34.0, ground.z + 4.0, -4.0)
	var lean: Vector3 = Vector3(0.24, 1.0, -0.12).normalized()
	MeshUtils.add_tube(toys, PackedVector3Array([stick + lean * 14.0, stick + lean * 60.0]), PackedFloat32Array([2.4, 2.4]), 10, Color("3f6fc0"), Color("4f86d8"))
	MeshUtils.add_box(toys, Transform3D(Basis.looking_at(Vector3(-0.4, 0.0, -0.9), lean), stick + lean * 8.0), Vector3(20.0, 26.0, 1.6), Color("3f6fc0"))
	MeshUtils.add_tube(toys, PackedVector3Array([stick + lean * 60.0 + Vector3(-7.0, 0.0, 0.0), stick + lean * 60.0 + Vector3(7.0, 0.0, 0.0)]), PackedFloat32Array([2.4, 2.4]), 10, Color("3f6fc0"), Color("4f86d8"))
	_solid(toys, "ToySpade", GameConfig.SurfaceType.TERRACOTTA, Transform3D.IDENTITY, _gloss)
	points["spade_top"] = stick + lean * 60.0 + Vector3.UP * 3.0
	for i: int in LandmarkData.PITS.size():
		var pit: Vector2 = LandmarkData.SAND + LandmarkData.PITS[i]
		points["pit_%d" % i] = _at(pit.x, pit.y)


# --- The Stone Gnome -------------------------------------------------------

func _build_gnome() -> void:
	var ground: Vector3 = _ground("stone_gnome")
	var stone: Color = Color("a8a698")
	var coat: Color = Color("5f7f8c")
	var hat: Color = Color("a8483c")
	var body: MeshUtils.Soup = MeshUtils.Soup.new()
	MeshUtils.add_lathe(body, PackedVector2Array([Vector2(38.0, -3.0), Vector2(36.0, 5.0), Vector2(31.0, 8.0), Vector2(0.0, 8.5)]), 18, stone.darkened(0.2), stone, ground)
	for wing: float in [-1.0, 1.0]:
		CreatureMeshes.ball(body, ground + Vector3(12.0 * wing, 12.0, -13.0), Vector3(11.0, 7.5, 17.0), Color("5a4638"), 16, 9)
	MeshUtils.add_lathe(body, PackedVector2Array([Vector2(20.0, 10.0), Vector2(27.0, 22.0), Vector2(28.0, 40.0), Vector2(22.0, 60.0), Vector2(14.0, 72.0)]), 26, coat.darkened(0.1), coat, ground)
	MeshUtils.add_lathe(body, PackedVector2Array([Vector2(28.4, 30.0), Vector2(29.6, 31.0), Vector2(29.6, 36.0), Vector2(28.4, 37.0)]), 26, Color("3f342c"), Color("3f342c"), ground)
	MeshUtils.add_box(body, Transform3D(Basis.IDENTITY, ground + Vector3(0.0, 33.5, -29.6)), Vector3(9.0, 8.0, 2.0), Color("c9a04a"))
	for wing: float in [-1.0, 1.0]:
		MeshUtils.add_tube(body, PackedVector3Array([ground + Vector3(20.0 * wing, 60.0, 0.0), ground + Vector3(33.0 * wing, 44.0, -8.0), ground + Vector3(22.0 * wing, 36.0, -26.0)]), PackedFloat32Array([8.0, 7.5, 6.0]), 12, coat, coat.lightened(0.1))
		CreatureMeshes.ball(body, ground + Vector3(20.0 * wing, 36.0, -30.0), Vector3(6.5, 6.0, 6.5), Color("cfae90"), 12, 8)
	CreatureMeshes.ball(body, ground + Vector3(0.0, 82.0, -2.0), Vector3(18.0, 17.0, 17.0), Color("cfae90"), 24, 14)
	CreatureMeshes.ball(body, ground + Vector3(0.0, 80.0, -20.0), Vector3(5.0, 4.6, 5.0), Color("c98a72"), 12, 8)
	var beard: PackedVector3Array = PackedVector3Array([ground + Vector3(0.0, 78.0, -11.0), ground + Vector3(0.0, 66.0, -20.0), ground + Vector3(0.0, 50.0, -29.0), ground + Vector3(0.0, 40.0, -33.0)])
	MeshUtils.add_tube(body, beard, PackedFloat32Array([15.0, 14.0, 8.0, 2.0]), 14, Color("d9d6c8"), Color("c4c2b4"), 0.62)
	MeshUtils.add_lathe(body, PackedVector2Array([Vector2(17.0, 87.0), Vector2(23.0, 88.0), Vector2(23.5, 92.0), Vector2(19.0, 96.0)]), 24, hat.darkened(0.15), hat, ground)
	MeshUtils.add_tube(body, PackedVector3Array([ground + Vector3(0.0, 93.0, 0.0), ground + Vector3(0.0, 116.0, 2.0), ground + Vector3(3.0, 138.0, 6.0), ground + Vector3(10.0, 156.0, 9.0), ground + Vector3(19.0, 164.0, 10.0)]), PackedFloat32Array([20.0, 14.5, 9.0, 5.0, 3.4]), 18, hat, hat.lightened(0.12))
	for i: int in 34:
		var angle: float = float(i) * 2.399
		var level: float = 8.0 + 84.0 * MathNoise.hash01(i, 1, 62)
		var reach: float = 24.0 if level < 60.0 else 17.0
		MeshUtils.add_rock(body, ground + Vector3(cos(angle) * reach, level, sin(angle) * reach), Vector3(5.0, 1.8, 5.0) * (0.6 + 0.8 * MathNoise.hash01(i, 2, 62)), 620 + i, Color("6f8f45"), 8, 5)
	_solid(body, "StoneGnome", GameConfig.SurfaceType.TERRACOTTA)
	var eyes: MeshUtils.Soup = MeshUtils.Soup.new()
	for wing: float in [-1.0, 1.0]:
		CreatureMeshes.ball(eyes, ground + Vector3(7.0 * wing, 85.0, -17.4), Vector3(2.4, 2.8, 1.8), Color("26211c"), 10, 6)
	_dress(eyes, "GnomeEyes", _gloss)
	points["stone_gnome"] = ground + Vector3(19.0, 171.0, 10.0)
	points["gnome_hand"] = ground + Vector3(20.0, 43.0, -30.0)
	points["gnome_brim"] = ground + Vector3(-18.0, 95.0, 12.0)


# --- The Blue Teacup -------------------------------------------------------

func _build_teacup() -> void:
	var ground: Vector3 = _ground("blue_teacup")
	var white: Color = Color("e9ecef")
	var blue: Color = Color("3f66b0")
	var china: MeshUtils.Soup = MeshUtils.Soup.new()
	MeshUtils.add_lathe(china, PackedVector2Array([Vector2(24.0, -4.0), Vector2(46.0, 4.0), Vector2(50.0, 6.0)]), 40, white.darkened(0.15), white, ground)
	MeshUtils.add_lathe(china, PackedVector2Array([Vector2(50.0, 6.0), Vector2(49.6, 7.4), Vector2(44.0, 5.6)]), 40, blue, blue, ground)
	MeshUtils.add_lathe(china, PackedVector2Array([Vector2(44.0, 5.6), Vector2(26.0, 1.6), Vector2(0.0, 1.4)]), 40, white, white.darkened(0.05), ground)
	MeshUtils.add_lathe(china, PackedVector2Array([Vector2(17.0, 1.0), Vector2(17.0, 5.0), Vector2(24.0, 11.0), Vector2(29.6, 22.0)]), 40, white.darkened(0.12), white, ground)
	MeshUtils.add_lathe(china, PackedVector2Array([Vector2(29.6, 22.0), Vector2(30.8, 30.0)]), 40, blue, blue.lightened(0.1), ground)
	MeshUtils.add_lathe(china, PackedVector2Array([Vector2(30.8, 30.0), Vector2(32.6, 42.0), Vector2(31.8, 43.4), Vector2(30.6, 42.4), Vector2(28.6, 26.0), Vector2(22.0, 13.0), Vector2(0.0, 11.0)]), 40, white, white.darkened(0.08), ground)
	var loop: PackedVector3Array = PackedVector3Array()
	var girth: PackedFloat32Array = PackedFloat32Array()
	for i: int in 13:
		var angle: float = lerpf(1.9, -1.75, float(i) / 12.0)
		loop.append(ground + Vector3(31.0 + 13.5 * cos(angle), 25.0 + 12.5 * sin(angle), 0.0))
		girth.append(2.7)
	MeshUtils.add_tube(china, loop, girth, 12, white, blue)
	for i: int in 12:
		var angle: float = TAU * float(i) / 12.0
		var out: Vector3 = Vector3(cos(angle), 0.0, sin(angle))
		CreatureMeshes.ball(china, ground + out * 27.6 + Vector3.UP * 17.0, Vector3.ONE * 2.1, blue.lightened(0.15), 8, 5)
		CreatureMeshes.ball(china, ground + out * 38.0 + Vector3.UP * 4.0, Vector3(2.8, 0.9, 2.8), blue.lightened(0.15), 8, 5)
	_solid(china, "Teacup", GameConfig.SurfaceType.TERRACOTTA, Transform3D.IDENTITY, _gloss)
	# Rain tea. The skin of the water holds a beetle up.
	var tea: MeshUtils.Soup = MeshUtils.Soup.new()
	MeshUtils.add_lathe(tea, PackedVector2Array([Vector2(29.4, 0.0), Vector2(20.0, 0.0), Vector2(10.0, 0.0), Vector2(0.0, 0.0)]), 40, Color.WHITE, Color.WHITE)
	var clear: StandardMaterial3D = StandardMaterial3D.new()
	clear.albedo_color = Color(0.62, 0.36, 0.16, 0.8)
	clear.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	clear.roughness = 0.04
	var water: StaticBody3D = _solid(tea, "Tea", GameConfig.SurfaceType.DAMP_MOSS, Transform3D(Basis.IDENTITY, ground + Vector3.UP * TEA_LEVEL), clear)
	var sheet: MeshInstance3D = water.get_node(^"Mesh") as MeshInstance3D
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sheet.name = &"GroundTea"
	var raft: MeshUtils.Soup = MeshUtils.Soup.new()
	OutlandsBuilder.add_pad(raft, 7.0)
	_solid(raft, "TeaLeaf", GameConfig.SurfaceType.WET_GRASS, Transform3D(Basis.IDENTITY, ground + Vector3(-8.0, TEA_LEVEL + 0.2, 6.0)), null, 200.0)
	var sugar: MeshUtils.Soup = MeshUtils.Soup.new()
	MeshUtils.add_box(sugar, Transform3D(Basis(Vector3.UP, 0.5), ground + Vector3(-33.0, 10.0, -20.0)), Vector3(11.0, 11.0, 11.0), Color("f7f4ec"))
	MeshUtils.add_box(sugar, Transform3D(Basis(Vector3.UP, 1.1) * Basis(Vector3.RIGHT, 0.2), ground + Vector3(-22.0, 9.4, -34.0)), Vector3(11.0, 11.0, 11.0), Color("efe9dc"))
	_solid(sugar, "SugarLumps", GameConfig.SurfaceType.TERRACOTTA, Transform3D.IDENTITY, null, 260.0)
	points["blue_teacup"] = ground + Vector3(-8.0, TEA_LEVEL + 6.0, 6.0)
	points["tea"] = ground + Vector3.UP * TEA_LEVEL
	points["sugar_top"] = ground + Vector3(-33.0, 15.6, -20.0)
	points["cup_handle"] = ground + Vector3(36.0, 40.5, 0.0)


# --- The Old Root ----------------------------------------------------------

func _build_root() -> void:
	var ground: Vector3 = _ground("old_root")
	var bark: Color = Color("5f4a38")
	var trunk: MeshUtils.Soup = MeshUtils.Soup.new()
	var shape: Callable = func(u: float, v: float) -> Vector3:
		var angle: float = u * TAU
		var level: float = lerpf(76.0, -4.0, v)
		var folds: float = 4.2 * sin(angle * 9.0) + 2.2 * sin(angle * 17.0 + 1.0)
		var r: float = 43.0 + 17.0 * pow(v, 3.0) + folds * lerpf(0.55, 1.0, v)
		return ground + Vector3(cos(angle) * r, level, sin(angle) * r)
	var doorway: Callable = func(u: float, v: float) -> bool: return absf(u - 0.0) < 0.035 + 0.03 * v and v > 0.68 or u > 0.975 - 0.02 * v and v > 0.68
	add_carved_shell(trunk, 90, 16, 10.0, shape, doorway, func(u: float, v: float) -> Color: return bark.lerp(Color("8a735c"), 0.5 + 0.5 * sin(u * TAU * 9.0)).darkened(0.15 * v), Color("3d2f25"))
	_solid(trunk, "OldTrunk", GameConfig.SurfaceType.DRY_WOOD)
	var top: MeshUtils.Soup = MeshUtils.Soup.new()
	for i: int in 14:
		var r: float = 45.5 - 3.25 * float(i)
		MeshUtils.add_lathe(top, PackedVector2Array([Vector2(r, 75.4 + 0.12 * float(i)), Vector2(maxf(r - 3.25, 0.0), 75.52 + 0.12 * float(i))]), 40, Color("c9a878") if i % 2 == 0 else Color("a98658"), Color("b8976a"), ground)
	MeshUtils.add_lathe(top, PackedVector2Array([Vector2(0.0, 71.0), Vector2(45.5, 71.0), Vector2(45.5, 75.4)]), 40, Color("4a3a2c"), Color("7a6248"), ground)
	_solid(top, "TrunkTop", GameConfig.SurfaceType.DRY_WOOD)
	var roots: MeshUtils.Soup = MeshUtils.Soup.new()
	for i: int in 9:
		var angle: float = TAU * (float(i) + 0.5) / 9.0
		var line: PackedVector3Array = PackedVector3Array()
		var girth: PackedFloat32Array = PackedFloat32Array()
		var reach: float = 88.0 + 22.0 * MathNoise.hash01(i, 1, 63)
		for s: int in 9:
			var u: float = float(s) / 8.0
			var bend: float = angle + 0.32 * sin(u * 5.0 + float(i) * 1.7)
			var r: float = lerpf(44.0, reach, u)
			var spot: Vector3 = _at(ground.x + cos(bend) * r, ground.z + sin(bend) * r)
			line.append(spot + Vector3.UP * (19.0 * pow(1.0 - u, 2.2) + 3.4 * sin(u * 9.0 + float(i)) * (1.0 - u) - 2.6 * u))
			girth.append(lerpf(10.5, 2.0, pow(u, 0.7)))
		MeshUtils.add_tube(roots, line, girth, 11, bark, Color("7a6450"))
	_solid(roots, "OldRoots", GameConfig.SurfaceType.DRY_WOOD)
	# Shelf fungus: a stair around the trunk.
	var shelves: MeshUtils.Soup = MeshUtils.Soup.new()
	for i: int in 11:
		var angle: float = 0.9 + 0.5 * float(i)
		var out: Vector3 = Vector3(cos(angle), 0.0, sin(angle))
		var size: float = 9.5 - 0.35 * float(i)
		CreatureMeshes.ball(shelves, ground + out * 49.0 + Vector3.UP * (9.0 + 6.0 * float(i)), Vector3(size, 1.7, size), Color("d98f4a"), 16, 6, Color("efd9b0"))
	_solid(shelves, "ShelfFungus", GameConfig.SurfaceType.DAMP_MOSS)
	var drift: MeshUtils.Soup = MeshUtils.Soup.new()
	for i: int in 64:
		var angle: float = float(i) * 2.399
		var r: float = 58.0 + 58.0 * MathNoise.hash01(i, 2, 64)
		var spot: Vector3 = _at(ground.x + cos(angle) * r, ground.z + sin(angle) * r, 0.6)
		var along: Vector3 = Vector3(cos(angle * 3.0), 0.12 * MathNoise.hash01(i, 5, 64), sin(angle * 3.0)) * (8.0 + 6.0 * MathNoise.hash01(i, 3, 64))
		MeshUtils.add_leaf(drift, spot - along, spot + along, Vector3.UP, 5.0, 2.0, Color("7a4a28"), Color("c9742f").lerp(Color("d9a83f"), MathNoise.hash01(i, 4, 64)), 7)
	_dress(drift, "LeafDrift", _foliage, 260.0)
	_lamp(ground + Vector3(0.0, 24.0, 0.0), 52.0, Color("a8e08a"))
	points["old_root"] = ground + Vector3(0.0, 83.0, 0.0)
	points["root_hall"] = Vector3(ground.x, float(_height_fn.call(ground.x, ground.z)), ground.z)
	points["root_shelf"] = ground + Vector3(cos(3.4), 0.0, sin(3.4)) * 51.0 + Vector3.UP * 42.0


# --- The Great Wheel -------------------------------------------------------

func wheel_frame() -> Transform3D:
	var ground: Vector3 = _ground("great_wheel")
	return Transform3D(Basis(Vector3.UP, 0.5) * Basis(Vector3.RIGHT, WHEEL_TILT), ground + Vector3.UP * (WHEEL_RADIUS * cos(WHEEL_TILT) + 1.0))


func _build_wheel() -> void:
	var frame: Transform3D = wheel_frame()
	var ground: Vector3 = _ground("great_wheel")
	var tyre: MeshUtils.Soup = MeshUtils.Soup.new()
	var iron: MeshUtils.Soup = MeshUtils.Soup.new()
	var hoop: PackedVector3Array = PackedVector3Array()
	var rim: PackedVector3Array = PackedVector3Array()
	var fat: PackedFloat32Array = PackedFloat32Array()
	var thin: PackedFloat32Array = PackedFloat32Array()
	for i: int in 61:
		var angle: float = TAU * float(i) / 60.0
		var out: Vector3 = Vector3(cos(angle), sin(angle), 0.0)
		hoop.append(out * WHEEL_RADIUS)
		rim.append(out * (WHEEL_RADIUS - 8.6))
		fat.append(7.6 + 0.5 * float(i % 2))
		thin.append(3.2)
	MeshUtils.add_tube(tyre, hoop, fat, 14, Color("35373b"), Color("35373b"))
	MeshUtils.add_tube(iron, rim, thin, 9, Color("a9adb2"), Color("a9adb2"))
	for i: int in SPOKES:
		var angle: float = TAU * float(i) / float(SPOKES)
		var out: Vector3 = Vector3(cos(angle), sin(angle), 0.0)
		var flange: float = 7.0 if i % 2 == 0 else -7.0
		MeshUtils.add_tube(iron, PackedVector3Array([out * 8.0 + Vector3.BACK * flange, out * (WHEEL_RADIUS - 9.0)]), PackedFloat32Array([1.15, 1.15]), 6, Color("9aa0a6"), Color("c2c6ca"))
	var hub: MeshUtils.Soup = MeshUtils.Soup.new()
	MeshUtils.add_lathe(hub, PackedVector2Array([Vector2(0.0, -13.0), Vector2(5.0, -13.0), Vector2(5.0, -9.0), Vector2(10.0, -8.5), Vector2(10.0, -5.5), Vector2(6.0, -4.0), Vector2(6.0, 4.0), Vector2(10.0, 5.5), Vector2(10.0, 8.5), Vector2(5.0, 9.0), Vector2(5.0, 13.0), Vector2(0.0, 13.0)]), 20, Color("8d6a4a"), Color("b58a5c"))
	_solid(tyre, "WheelTyre", GameConfig.SurfaceType.DRY_WOOD, frame)
	_solid(iron, "WheelIron", GameConfig.SurfaceType.RUSTED_IRON, frame, _metal)
	_solid(hub, "WheelHub", GameConfig.SurfaceType.RUSTED_IRON, frame * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO), _metal)
	var prop: MeshUtils.Soup = MeshUtils.Soup.new()
	var back: Vector3 = frame.basis.z
	var foot: Vector2 = Vector2(ground.x + back.x * -8.0, ground.z + back.z * -8.0)
	var behind: Vector3 = frame * Vector3(30.0, 24.0, 0.0)
	MeshUtils.add_rock(prop, _at(behind.x + back.x * 34.0, behind.z + back.z * 34.0, 24.0), Vector3(34.0, 62.0, 30.0), 641, Color("8e8a80"), 16, 10)
	MeshUtils.add_rock(prop, _at(foot.x - back.x * 26.0 - 34.0, foot.y - back.z * 26.0, 3.0), Vector3(17.0, 12.0, 15.0), 642, Color("9a968a"), 13, 8)
	_solid(prop, "WheelStones", GameConfig.SurfaceType.TERRACOTTA)
	# A second, smaller cog lies in the grass.
	var cog: MeshUtils.Soup = MeshUtils.Soup.new()
	MeshUtils.add_lathe(cog, PackedVector2Array([Vector2(7.0, 0.0), Vector2(20.0, 0.0), Vector2(20.0, 2.6), Vector2(7.0, 2.6), Vector2(7.0, 0.0)]), 28, Color("8a6f55"), Color("a5876a"))
	for i: int in 18:
		var out: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, TAU * float(i) / 18.0)
		MeshUtils.add_box(cog, Transform3D(Basis.looking_at(out, Vector3.UP), out * 21.4 + Vector3.UP * 1.3), Vector3(3.0, 2.6, 4.4), Color("9a7d62"))
	_solid(cog, "OldCog", GameConfig.SurfaceType.RUSTED_IRON, Transform3D(Basis(Vector3.RIGHT, 0.1), _at(ground.x + 78.0, ground.z + 52.0, 0.4)), _metal, 220.0)
	points["great_wheel"] = frame * Vector3(0.0, 0.0, -20.0)
	points["wheel_top"] = frame * Vector3(0.0, WHEEL_RADIUS + 9.0, 0.0)
	points["cog"] = _at(ground.x + 78.0, ground.z + 52.0, 1.0)


# --- The Fallen Hive -------------------------------------------------------

func _build_hive() -> void:
	var ground: Vector3 = _ground("fallen_hive")
	var paper: Color = Color("b8a27c")
	var dome: MeshUtils.Soup = MeshUtils.Soup.new()
	var shape: Callable = func(u: float, v: float) -> Vector3:
		var angle: float = u * TAU
		var polar: float = v * PI * 0.62
		var r: float = 46.0 + 1.6 * sin(v * 42.0) + 2.0 * sin(angle * 5.0 + v * 6.0)
		return ground + Vector3(sin(polar) * cos(angle) * r, 4.0 + cos(polar) * r * 1.16, sin(polar) * sin(angle) * r)
	# Broken open toward the lawn, south-east.
	var torn: Callable = func(u: float, v: float) -> bool:
		var gap: float = absf(angle_difference(u * TAU, 0.9))
		return gap < 0.95 + 0.22 * sin(v * 19.0) and v > 0.16 + 0.05 * sin(u * 60.0)
	add_carved_shell(dome, 60, 22, 2.4, shape, torn, func(u: float, v: float) -> Color: return paper.lerp(Color("8f7a5a"), 0.5 + 0.5 * sin(v * 42.0 + sin(u * 31.0))), Color("7a6240"))
	_solid(dome, "HiveShell", GameConfig.SurfaceType.DRY_WOOD)
	var wax: MeshUtils.Soup = MeshUtils.Soup.new()
	var honey: MeshUtils.Soup = MeshUtils.Soup.new()
	var out: Vector3 = Vector3(cos(0.9), 0.0, sin(0.9))
	var along: Vector3 = Vector3.UP.cross(out)
	var spots: int = 0
	for plate: int in 4:
		var middle: Vector3 = ground - out * (25.0 - 15.0 * float(plate)) + along * (3.0 * float(plate % 2))
		var wide: int = [5, 7, 7, 5][plate]
		var tall: int = [4, 5, 4, 2][plate]
		for row: int in tall:
			for col: int in wide:
				var x: float = (float(col) - float(wide - 1) * 0.5 + 0.5 * float(row % 2)) * COMB_CELL * sqrt(3.0)
				var y: float = COMB_CELL * (0.7 + 1.5 * float(row))
				if row == tall - 1 and (col == 0 or col == wide - 1):
					continue
				var kind: int = int(MathNoise.hash01(col, row, 65 + plate) * 5.0)
				_add_cell(wax, honey, Transform3D(Basis(along, Vector3.UP, out), middle + along * x + Vector3.UP * y), kind)
				if kind == 2 and spots < 6 and row <= 3 and (col + row) % 2 == 0:
					points["honey_%d" % spots] = middle + along * x + Vector3.UP * y + out * 6.0
					spots += 1
		if plate == 1:
			points["fallen_hive"] = middle + Vector3.UP * (COMB_CELL * 1.5 * float(tall) + 8.0)
	while spots < 6:
		points["honey_%d" % spots] = ground + out * (38.0 + 5.0 * float(spots)) + along * (12.0 * float(spots % 3 - 1)) + Vector3.UP * 2.0
		points["honey_%d" % spots].y = float(_height_fn.call(points["honey_%d" % spots].x, points["honey_%d" % spots].z)) + 2.0
		spots += 1
	_solid(wax, "HoneyComb", GameConfig.SurfaceType.DRY_WOOD)
	var amber: StandardMaterial3D = MeshUtils.vertex_color_material(0.12)
	amber.emission_enabled = true
	amber.emission = Color(0.42, 0.2, 0.02)
	_solid(honey, "Honey", GameConfig.SurfaceType.WET_GRASS, Transform3D.IDENTITY, amber, 260.0)
	_lamp(ground + Vector3.UP * 34.0 + out * 6.0, 56.0, Color("ffb648"))
	var door: Vector3 = ground + out * 56.0
	points["hive_door"] = _at(door.x, door.z)


# One hexagonal room on each face of the comb: open, filled or capped.
func _add_cell(wax: MeshUtils.Soup, honey: MeshUtils.Soup, xf: Transform3D, kind: int) -> void:
	var color: Color = Color("e0b252").lerp(Color("c78f38"), MathNoise.hash01(int(xf.origin.x * 7.0), int(xf.origin.y * 7.0), 66))
	for face: float in [-1.0, 1.0]:
		for i: int in 6:
			var a: Vector3 = Vector3(sin(TAU * float(i) / 6.0), cos(TAU * float(i) / 6.0), 0.0)
			var b: Vector3 = Vector3(sin(TAU * float(i + 1) / 6.0), cos(TAU * float(i + 1) / 6.0), 0.0)
			var lip: Vector3 = Vector3(0.0, 0.0, 4.6 * face)
			var wide: float = COMB_CELL
			var slim: float = COMB_CELL - 1.1
			var up: Vector3 = xf.basis * Vector3(0.0, 0.0, face)
			var inward: Vector3 = xf.basis * -(a + b).normalized()
			_face(wax, [xf * (a * wide + lip), xf * (b * wide + lip), xf * (b * slim + lip), xf * (a * slim + lip)], [up, up, up, up], color.lightened(0.15))
			_face(wax, [xf * (a * slim + lip), xf * (b * slim + lip), xf * (b * slim), xf * (a * slim)], [inward, inward, inward, inward], color.darkened(0.12))
			_face(wax, [xf * (a * wide + lip), xf * (b * wide + lip), xf * (b * wide), xf * (a * wide)], [-inward, -inward, -inward, -inward], color)
			var level: Vector3 = Vector3(0.0, 0.0, face * (4.2 if kind >= 3 else (3.0 if kind == 2 else 0.1)))
			var soup: MeshUtils.Soup = honey if kind == 2 else wax
			var tint: Color = Color("f2a31c") if kind == 2 else (color.lightened(0.25) if kind >= 3 else color.darkened(0.45))
			var p: Array[Vector3] = [xf * level, xf * (a * slim + level), xf * (b * slim + level)]
			if (p[0] - p[2]).cross(p[0] - p[1]).dot(up) < 0.0:
				soup.tri(p[0], p[2], p[1], tint)
			else:
				soup.tri(p[0], p[1], p[2], tint)


# --- The Lantern Pumpkin ---------------------------------------------------

func _build_pumpkin() -> void:
	var ground: Vector3 = _ground("lantern_pumpkin")
	var skin: Color = Color("e07a24")
	var shell: MeshUtils.Soup = MeshUtils.Soup.new()
	# `u` runs clockwise seen from above; the face looks south, at u = 0.25.
	var shape: Callable = func(u: float, v: float) -> Vector3:
		var angle: float = u * TAU
		var polar: float = lerpf(0.0, PI * 0.80, v)
		var r: float = 48.0 * (1.0 - 0.07 * pow(absf(sin(angle * 6.0)), 6.0)) * (1.0 - 0.12 * exp(-v * 9.0))
		return ground + Vector3(sin(polar) * cos(angle) * r, 34.0 + cos(polar) * r * 0.80, sin(polar) * sin(angle) * r)
	var face: Callable = func(u: float, v: float) -> bool:
		if v < 0.1:
			return true
		var x: float = (u - 0.25) * TAU
		for wing: float in [-1.0, 1.0]:
			var ex: float = absf(x - wing * 0.44)
			if v > 0.40 and v < 0.56 and ex < 0.24 * (v - 0.38) / 0.18:
				return true
		if absf(x) < 0.09 and v > 0.58 and v < 0.66:
			return true
		var grin: float = 0.71 - 0.13 * x * x
		return absf(x) < 0.80 and v > grin + (0.05 if int((x + 2.0) * 5.0) % 3 == 0 else 0.0)
	add_carved_shell(shell, 96, 40, 5.0, shape, face, func(u: float, _v: float) -> Color: return skin.lerp(Color("b85a1c"), pow(absf(sin(u * TAU * 6.0)), 6.0)), Color("f0b04a"))
	_solid(shell, "PumpkinShell", GameConfig.SurfaceType.TERRACOTTA)
	var extras: MeshUtils.Soup = MeshUtils.Soup.new()
	var lid: Vector3 = _at(ground.x + 58.0, ground.z + 34.0, 5.0)
	MeshUtils.add_lathe(extras, PackedVector2Array([Vector2(0.0, -5.0), Vector2(13.0, -4.0), Vector2(16.0, 0.0), Vector2(8.0, 3.4), Vector2(0.0, 3.6)]), 22, Color("f0b04a"), skin, lid)
	MeshUtils.add_tube(extras, PackedVector3Array([lid + Vector3.UP * 2.0, lid + Vector3(1.0, 13.0, 0.0), lid + Vector3(8.0, 21.0, 2.0)]), PackedFloat32Array([4.6, 3.2, 3.8]), 8, Color("6f7a3a"), Color("8a8a4a"))
	var wax: Vector3 = ground + Vector3(0.0, 0.0, -14.0)
	MeshUtils.add_lathe(extras, PackedVector2Array([Vector2(8.0, -2.0), Vector2(7.6, 13.0), Vector2(5.6, 14.2), Vector2(0.0, 13.2)]), 20, Color("efe4c8"), Color("fff4d8"), wax)
	for i: int in 7:
		var angle: float = float(i) * 0.93
		CreatureMeshes.ball(extras, wax + Vector3(cos(angle) * 7.4, 9.0 - 1.1 * float(i % 3), sin(angle) * 7.4), Vector3(1.5, 3.6, 1.5), Color("fff4d8"), 8, 6)
	_solid(extras, "PumpkinLid", GameConfig.SurfaceType.DRY_WOOD)
	var fire: MeshUtils.Soup = MeshUtils.Soup.new()
	MeshUtils.add_lathe(fire, PackedVector2Array([Vector2(0.0, 13.8), Vector2(1.9, 16.4), Vector2(1.5, 19.4), Vector2(0.0, 24.0)]), 12, Color("ff9a2e"), Color("fff0a8"), wax)
	_dress(fire, "PumpkinFlame", _flame, 320.0)
	_lamp(wax + Vector3.UP * 24.0, 90.0, Color("ffab4a"))
	var vines: MeshUtils.Soup = MeshUtils.Soup.new()
	var leaves: MeshUtils.Soup = MeshUtils.Soup.new()
	for i: int in 4:
		var line: PackedVector3Array = PackedVector3Array()
		var girth: PackedFloat32Array = PackedFloat32Array()
		for s: int in 12:
			var u: float = float(s) / 11.0
			var bend: float = PI + 0.75 * float(i) + 0.5 * sin(u * 4.0 + float(i))
			var r: float = 46.0 + 66.0 * u
			var spot: Vector3 = _at(ground.x + cos(bend) * r, ground.z + sin(bend) * r, 1.4 + 2.4 * absf(sin(u * 8.0)))
			line.append(spot)
			girth.append(1.8 - 1.0 * u)
			if s % 3 == 1 and s < 11:
				var blade: Vector3 = Vector3(cos(bend + 1.4), 0.5, sin(bend + 1.4)) * 13.0
				MeshUtils.add_leaf(leaves, spot, spot + blade, Vector3.UP, 7.5, 1.6, Color("4f7a34"), Color("7fa548"), 7)
		MeshUtils.add_tube(vines, line, girth, 8, Color("5f7a38"), Color("7a9a48"))
	_solid(vines, "PumpkinVines", GameConfig.SurfaceType.WET_GRASS, Transform3D.IDENTITY, null, 220.0)
	_dress(leaves, "PumpkinLeaves", _foliage, 260.0)
	points["lantern_pumpkin"] = ground + Vector3(0.0, 6.0, 6.0)
	points["pumpkin_floor"] = Vector3(ground.x + 16.0, float(_height_fn.call(ground.x + 16.0, ground.z - 4.0)), ground.z - 4.0)
	points["pumpkin_brow"] = ground + Vector3(0.0, 70.0, 22.0)
	points["pumpkin_lid"] = lid + Vector3(9.0, 23.0, 2.0)

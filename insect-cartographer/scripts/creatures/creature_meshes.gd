class_name CreatureMeshes
extends RefCounted
## Builds every guide specimen and character. Models face -Z with their feet at
## y = 0. Moving parts are child nodes named "WingL", "WingR", "Leg0" to
## "Leg7" and "Bloom", which the creature scripts pose.

const DARK: Color = Color("2b2420")
const SOLID_FINDS: Array[String] = ["marble", "button", "penny", "shell"]

static var _body_material: StandardMaterial3D
static var _shiny_material: StandardMaterial3D
static var _wing_material: StandardMaterial3D
static var _glow_material: StandardMaterial3D
static var _glass_material: StandardMaterial3D
static var _cache: Dictionary[String, ArrayMesh] = {}


## Adds the model for a guide entry or character kind under `parent`.
static func build(id: String, parent: Node3D) -> void:
	_materials()
	match id:
		"clover", "harebell", "puffball", "lichen", "sundew", "moonflower", "feather":
			_build_plant(id, parent)
		"shell", "marble", "button", "penny":
			_build_find(id, parent)
		"ladybird":
			_part(parent, "ladybird", _ladybird, _shiny_material)
			_legs(parent, 6, 0.75, 1.15, 0.9, 0.09)
		"ant":
			_part(parent, "ant", _ant, _shiny_material)
			_legs(parent, 6, 0.95, 1.55, 0.6, 0.07)
		"bumblebee":
			_part(parent, "bumblebee", _bumblebee, _body_material)
			_legs(parent, 6, 0.95, 1.2, 0.8, 0.12)
			_wings(parent, Vector3(0.7, 2.5, -0.3), Vector3(3.0, 0.4, 1.3), 0.85, Color(0.86, 0.90, 0.95, 0.55), false)
		"butterfly":
			_part(parent, "butterfly", _slim_body.bind(Color("4c4a45"), 1.9), _body_material)
			_wings(parent, Vector3(0.2, 1.2, 0.0), Vector3(4.6, 0.2, -1.2), 2.3, Color(0.97, 0.96, 0.88, 1.0), true)
		"moth":
			_part(parent, "moth", _fuzzy_body, _body_material)
			_wings(parent, Vector3(0.5, 1.3, 0.0), Vector3(4.2, 0.2, 0.6), 2.2, Color(0.55, 0.32, 0.20, 1.0), true)
		"dragonfly":
			_part(parent, "dragonfly", _damselfly, _shiny_material)
			_wings(parent, Vector3(0.25, 1.6, -0.6), Vector3(5.2, 0.3, -0.2), 0.62, Color(0.75, 0.88, 0.96, 0.5), true)
		"firefly":
			_part(parent, "firefly", _firefly, _body_material)
			_part(parent, "firefly_lamp", _firefly_lamp, _glow_material)
			_legs(parent, 6, 0.55, 1.0, 0.7, 0.07)
			_wings(parent, Vector3(0.35, 1.45, -0.4), Vector3(2.3, 0.4, 1.4), 0.6, Color(0.85, 0.80, 0.60, 0.5), false)
		"grasshopper":
			_part(parent, "grasshopper", _grasshopper, _shiny_material)
			_legs(parent, 4, 1.1, 1.5, 0.9, 0.10)
		"snail":
			_part(parent, "snail", _snail, _shiny_material)
		"woodlouse":
			_part(parent, "woodlouse", _woodlouse, _shiny_material)
			_legs(parent, 8, 0.45, 1.5, 0.55, 0.08)
		"strider":
			_part(parent, "strider", _slim_body.bind(Color("5a4a3a"), 1.5), _shiny_material)
			_legs(parent, 6, 1.0, 3.4, 0.7, 0.07)
		"aphid":
			_part(parent, "aphid", _aphid, _body_material)
			_legs(parent, 6, 0.6, 0.8, 0.4, 0.05)
		"spider":
			_part(parent, "spider", _spider, _body_material)
			_legs(parent, 8, 1.35, 3.0, 0.75, 0.24, Color("4a423a"))
		"waterlily":
			var pad: MeshUtils.Soup = MeshUtils.Soup.new()
			_petal_ring(pad, 9, 6.4, 1.6, 1.5, Color("f0c9d8"), Color("fdf6f4"), 0.2)
			_petal_ring(pad, 7, 4.8, 3.4, 1.3, Color("f3d6de"), Color.WHITE, 0.6)
			ball(pad, Vector3(0.0, 1.0, 0.0), Vector3(1.3, 0.9, 1.3), Color("f2c230"), 12, 6)
			var bloom: Node3D = Node3D.new()
			bloom.name = "Bloom"
			parent.add_child(bloom)
			MeshUtils.add_mesh_instance(bloom, pad.to_mesh(), _body_material, "Petals")
		"berryflower", "ghostcap":
			_build_plant(id, parent)
		"frog":
			_part(parent, "frog", _frog, _shiny_material)
			_part(parent, "frog_eyes", _frog_eyes, _glow_material)
			_part(parent, "frog_lids", _frog_lids, _shiny_material).name = "Lids"
		"lizard":
			_part(parent, "lizard", _lizard, _shiny_material)
		"whirligig":
			_part(parent, "whirligig", _whirligig, _shiny_material)
			_legs(parent, 4, 0.35, 1.0, 0.8, 0.09)
		"stagbeetle":
			_part(parent, "stagbeetle", _stagbeetle, _shiny_material)
			_legs(parent, 6, 1.0, 2.5, 1.3, 0.16)
		"springtail":
			_part(parent, "springtail", _springtail, _body_material)
			_legs(parent, 6, 0.5, 0.7, 0.4, 0.06)
		"masonbee":
			_part(parent, "masonbee", _masonbee, _body_material)
			_legs(parent, 6, 0.8, 1.0, 0.6, 0.1)
			_wings(parent, Vector3(0.5, 1.9, -0.2), Vector3(2.6, 0.4, 1.0), 0.7, Color(0.86, 0.90, 0.95, 0.55), false)
		"caterpillar":
			_part(parent, "caterpillar", _caterpillar, _body_material)
		"lacewing":
			_part(parent, "lacewing", _slim_body.bind(Color("9fd66a"), 1.7), _body_material)
			_wings(parent, Vector3(0.2, 1.4, -0.2), Vector3(3.9, 0.5, 1.6), 1.1, Color(0.80, 0.98, 0.78, 0.5), true)
		"queenant":
			_part(parent, "queenant", _queenant, _shiny_material)
			_legs(parent, 6, 1.2, 2.2, 0.8, 0.11)
		"bombardier":
			_part(parent, "bombardier", _bombardier, _shiny_material)
			_legs(parent, 6, 0.8, 1.4, 0.85, 0.1, Color("c8622e"))
		"dungbeetle":
			_part(parent, "dungbeetle", _dungbeetle, _shiny_material)
			_legs(parent, 6, 0.8, 1.7, 0.9, 0.16)
		"oldbeetle":
			_part(parent, "oldbeetle", _oldbeetle, _shiny_material)
			_legs(parent, 6, 0.8, 1.6, 0.9, 0.12, Color("4a3c48"))
		"silverfish":
			_part(parent, "silverfish", _silverfish, _shiny_material)
			_legs(parent, 6, 0.45, 1.1, 0.5, 0.07, Color("8a97a3"))
		"larva":
			_part(parent, "larva", _larva, _body_material)
		"cricket":
			_part(parent, "cricket", _cricket, _shiny_material)
			_legs(parent, 4, 2.0, 2.7, 1.7, 0.17, Color("4a3020"))
		"fly":
			_part(parent, "fly", _fly, _shiny_material)
			_legs(parent, 6, 0.8, 1.2, 0.6, 0.07)
			_wings(parent, Vector3(0.5, 1.7, 0.0), Vector3(1.9, 0.3, 2.6), 0.8, Color(0.86, 0.92, 0.98, 0.5), false)
		"goldsnail":
			_part(parent, "goldsnail", _goldsnail, _glow_material)
		"antlion":
			_part(parent, "antlion", _antlion, _body_material)
		"earwig":
			_part(parent, "earwig", _earwig, _shiny_material)
			_legs(parent, 6, 0.75, 1.5, 0.8, 0.1, Color("a8642e"))
		"shieldbug":
			_part(parent, "shieldbug", _shieldbug, _shiny_material)
			_legs(parent, 6, 0.75, 1.9, 0.85, 0.1, Color("5a7a2e"))
		"weevil":
			_part(parent, "weevil", _weevil, _body_material)
			_legs(parent, 6, 0.8, 1.6, 0.75, 0.13)
		"sexton":
			_part(parent, "sexton", _sexton, _shiny_material)
			_legs(parent, 6, 0.8, 1.7, 0.95, 0.14)
		"honeybee":
			_part(parent, "honeybee", _honeybee, _body_material)
			_legs(parent, 6, 0.8, 1.0, 0.6, 0.1)
			_wings(parent, Vector3(0.5, 1.9, -0.2), Vector3(2.5, 0.4, 1.1), 0.7, Color(0.9, 0.93, 0.95, 0.5), false)
		"hawkmoth":
			_part(parent, "hawkmoth", _hawkmoth, _body_material)
			_wings(parent, Vector3(0.6, 1.8, -0.4), Vector3(5.4, 0.3, 1.0), 1.5, Color(0.78, 0.45, 0.50, 1.0), true)
		"cranefly":
			_part(parent, "cranefly", _slim_body.bind(Color("8a7a5a"), 2.1), _body_material)
			_legs(parent, 6, 2.4, 4.6, 0.6, 0.05, Color("6a5a42"))
			_wings(parent, Vector3(0.2, 1.3, -0.4), Vector3(4.6, 0.3, 0.8), 0.6, Color(0.88, 0.90, 0.86, 0.5), false)
		"bird":
			_part(parent, "bird", _bird, _body_material)


## Small props that tell characters apart from their wild cousins.
static func add_accessory(npc_id: String, parent: Node3D, accent: Color, worn: bool = false) -> void:
	_materials()
	var soup: MeshUtils.Soup = MeshUtils.Soup.new()
	match npc_id:
		"bramble":
			# Reading glasses on the eye stalks, and a rolled map on the shell.
			for side: float in [-1.0, 1.0]:
				ring(soup, Vector3(side * 0.55, 3.55, -3.45), 0.42, 0.07, Color("c69338"))
			MeshUtils.add_tube(soup, PackedVector3Array([Vector3(-1.7, 4.55, 0.8), Vector3(1.9, 4.55, 0.8)]), PackedFloat32Array([0.45, 0.45]), 9, UiKit.PAPER, UiKit.PAPER_DARK)
		"tik":
			MeshUtils.add_lathe(soup, PackedVector2Array([Vector2(1.0, 2.05), Vector2(0.95, 2.15), Vector2(0.62, 2.65), Vector2(0.0, 2.85)]), 14, accent.darkened(0.1), accent, Vector3(0.0, 0.0, -1.75))
		"marigold":
			for i: int in 7:
				var angle: float = TAU * float(i) / 7.0
				ball(soup, Vector3(cos(angle) * 0.45, 3.35, -2.0 + sin(angle) * 0.45), Vector3.ONE * 0.24, Color("fff2d0"), 7, 4)
			ball(soup, Vector3(0.0, 3.4, -2.0), Vector3.ONE * 0.26, accent, 8, 5)
		"luma":
			ring(soup, Vector3(0.0, 1.38, -1.75), 0.52, 0.12, Color("b34a4a"))
		"chirr":
			MeshUtils.add_box(soup, Transform3D(Basis(Vector3.UP, 0.4), Vector3(1.35, 1.2, -0.6)), Vector3(0.7, 0.12, 1.7), Color("a86a35"))
			MeshUtils.add_tube(soup, PackedVector3Array([Vector3(1.0, 1.35, -1.9), Vector3(1.7, 1.35, 0.7)]), PackedFloat32Array([0.05, 0.05]), 5, UiKit.CREAM, UiKit.CREAM)
		"pell":
			MeshUtils.add_box(soup, Transform3D(Basis(Vector3.BACK, 0.35), Vector3(1.55, 1.35, 0.2)), Vector3(0.4, 1.1, 1.4), Color("7a5232"))
			MeshUtils.add_box(soup, Transform3D(Basis(Vector3.BACK, 0.35), Vector3(1.70, 1.75, 0.2)), Vector3(0.2, 0.5, 1.1), UiKit.PAPER)
		"dot":
			MeshUtils.add_lathe(soup, PackedVector2Array([Vector2(0.75, 1.75), Vector2(0.85, 2.15), Vector2(0.0, 2.3)]), 14, Color.WHITE, UiKit.CREAM, Vector3(0.0, 0.0, -1.45))
			MeshUtils.add_box(soup, Transform3D(Basis.IDENTITY, Vector3(0.0, 2.05, -2.25)), Vector3(0.45, 0.14, 0.1), accent)
			MeshUtils.add_box(soup, Transform3D(Basis.IDENTITY, Vector3(0.0, 2.05, -2.25)), Vector3(0.14, 0.45, 0.1), accent)
		"weft":
			if not worn:
				ring(soup, Vector3(0.45, 1.25, -2.45), 0.4, 0.06, Color("c69338"))
			MeshUtils.add_box(soup, Transform3D(Basis.IDENTITY, Vector3(0.0, 2.25, -1.7)), Vector3(1.5, 0.1, 1.5), Color("3b3550"))
		"skim":
			# A captain's hat, two sizes too big.
			MeshUtils.add_lathe(soup, PackedVector2Array([Vector2(0.62, 1.45), Vector2(0.6, 1.55), Vector2(0.42, 1.6), Vector2(0.5, 1.95), Vector2(0.0, 2.05)]), 14, Color("23344f"), Color("2f4a72"), Vector3(0.0, 0.0, -1.05))
			ball(soup, Vector3(0.0, 1.76, -1.52), Vector3.ONE * 0.1, Color("f0cd5a"), 6, 4)
		"fennel":
			MeshUtils.add_lathe(soup, PackedVector2Array([Vector2(0.95, 0.75), Vector2(1.0, 0.95), Vector2(0.6, 1.5), Vector2(0.42, 1.62)]), 14, accent.darkened(0.25), accent, Vector3(0.0, 0.0, -1.0))
		"cinder":
			ring(soup, Vector3(0.36, 1.35, -2.35), 0.27, 0.07, Color("c69338"))
			ring(soup, Vector3(-0.36, 1.35, -2.35), 0.27, 0.07, Color("c69338"))
			MeshUtils.add_tube(soup, PackedVector3Array([Vector3(-0.9, 1.2, -1.7), Vector3(0.0, 1.05, -2.3), Vector3(0.9, 1.2, -1.7)]), PackedFloat32Array([0.16, 0.2, 0.16]), 6, accent, accent)
		"rolo":
			MeshUtils.add_box(soup, Transform3D(Basis.IDENTITY, Vector3(0.0, 1.9, -1.5)), Vector3(1.5, 0.16, 0.5), accent)
			MeshUtils.add_box(soup, Transform3D(Basis(Vector3.BACK, 0.4), Vector3(1.0, 2.1, -1.3)), Vector3(0.7, 0.12, 0.3), accent)
		"folio":
			for side: float in ([] if worn else [-1.0, 1.0]):
				ring(soup, Vector3(0.3 * side, 0.98, -2.42), 0.24, 0.05, Color("c69338"))
			MeshUtils.add_box(soup, Transform3D(Basis(Vector3.UP, 0.3), Vector3(0.0, 1.28, 0.4)), Vector3(1.1, 0.34, 1.4), Color("7a3b3b"))
			MeshUtils.add_box(soup, Transform3D(Basis(Vector3.UP, 0.1), Vector3(0.0, 1.58, 0.45)), Vector3(1.0, 0.28, 1.3), Color("3b5a7a"))
		"hobb":
			# A top hat and a chain of office.
			MeshUtils.add_lathe(soup, PackedVector2Array([Vector2(0.8, 1.45), Vector2(0.78, 1.55), Vector2(0.46, 1.58), Vector2(0.52, 2.6), Vector2(0.0, 2.65)]), 16, Color("26272e"), Color("3a3c48"), Vector3(0.0, 0.0, -1.9))
			if not worn:
				ring(soup, Vector3(0.0, 0.75, -2.35), 0.5, 0.09, Color("e0b84a"))
		"fitch":
			MeshUtils.add_lathe(soup, PackedVector2Array([Vector2(1.25, 2.4), Vector2(1.2, 2.5), Vector2(0.55, 2.55), Vector2(0.45, 3.1), Vector2(0.0, 3.2)]), 16, Color("c9a25a"), Color("e8cc8a"), Vector3(0.0, 0.0, -2.1))
			if not worn:
				MeshUtils.add_tube(soup, PackedVector3Array([Vector3(-0.7, 1.4, -1.5), Vector3(0.0, 1.0, -1.8), Vector3(0.7, 1.4, -1.5)]), PackedFloat32Array([0.16, 0.2, 0.16]), 6, accent, accent)
		"graphite":
			MeshUtils.add_tube(soup, PackedVector3Array([Vector3(0.6, 2.9, -1.0), Vector3(1.0, 3.0, 2.0)]), PackedFloat32Array([0.22, 0.22]), 6, accent, accent)
			MeshUtils.add_tube(soup, PackedVector3Array([Vector3(0.6, 2.9, -1.0), Vector3(0.52, 2.88, -1.6)]), PackedFloat32Array([0.22, 0.04]), 6, Color("e8cfa0"), Color("2a2a2e"))
		"amber":
			for i: int in 5:
				var angle: float = PI * float(i) / 4.0
				ball(soup, Vector3(cos(angle) * 0.6, 2.35 + 0.25 * sin(angle), -1.5), Vector3.ONE * 0.2, accent if i % 2 == 0 else Color("fff0c0"), 7, 4)
		"sift":
			MeshUtils.add_tube(soup, PackedVector3Array([Vector3(-0.8, 1.5, -1.6), Vector3(0.0, 1.75, -1.5), Vector3(0.8, 1.5, -1.6)]), PackedFloat32Array([0.3, 0.36, 0.3]), 7, accent, accent.lightened(0.2))
			MeshUtils.add_leaf(soup, Vector3(0.5, 1.6, -1.2), Vector3(1.0, 0.9, 1.4), Vector3.UP, 0.5, 0.2, accent, accent.lightened(0.2), 5)
		"wick":
			MeshUtils.add_lathe(soup, PackedVector2Array([Vector2(0.62, 1.55), Vector2(0.4, 2.0), Vector2(0.12, 2.9), Vector2(0.0, 3.0)]), 12, accent.darkened(0.3), accent, Vector3(0.0, 0.0, -1.5))
		"hazel":
			# A wide felt hat with a petal in the band, a shawl and round glasses.
			MeshUtils.add_lathe(soup, PackedVector2Array([Vector2(1.75, 1.72), Vector2(1.7, 1.84), Vector2(0.78, 1.92), Vector2(0.66, 2.5), Vector2(0.3, 2.66), Vector2(0.0, 2.58)]), 18, Color("6a4a34"), Color("9a7350"), Vector3(0.0, 0.0, -1.75))
			MeshUtils.add_leaf(soup, Vector3(0.68, 2.0, -1.7), Vector3(1.0, 3.1, -1.1), Vector3.RIGHT, 0.3, 0.2, Color("f08ab8"), Color("ffd0e2"), 5)
			if not worn:
				for side: float in [-1.0, 1.0]:
					ring(soup, Vector3(0.42 * side, 1.28, -2.52), 0.36, 0.05, Color("d8a83a"))
				MeshUtils.add_lathe(soup, PackedVector2Array([Vector2(1.72, 0.9), Vector2(1.66, 1.3), Vector2(1.1, 2.1), Vector2(0.7, 2.2)]), 16, accent.darkened(0.2), accent.lightened(0.25), Vector3(0.0, 0.0, -0.75))
		"tansy":
			# A pedlar's pack, taller than the shell it sits on.
			MeshUtils.add_box(soup, Transform3D(Basis(Vector3.UP, 0.1), Vector3(0.0, 4.9, 1.0)), Vector3(2.8, 1.9, 2.2), Color("8a5a3a"))
			MeshUtils.add_box(soup, Transform3D(Basis(Vector3.UP, -0.25), Vector3(0.1, 6.4, 1.0)), Vector3(2.1, 1.2, 1.8), accent)
			MeshUtils.add_tube(soup, PackedVector3Array([Vector3(-1.9, 6.0, 1.0), Vector3(1.9, 6.0, 1.0)]), PackedFloat32Array([0.42, 0.42]), 8, Color("d8cbb0"), Color("b8a888"))
			for side: float in ([] if worn else [-1.0, 1.0]):
				ball(soup, Vector3(1.6 * side, 4.3, -0.2), Vector3.ONE * 0.4, Color("e0b84a"), 8, 5)
	if not soup.verts.is_empty():
		MeshUtils.add_mesh_instance(parent, soup.to_mesh(), _body_material, "Accessory")


## Smooth ellipsoid.
static func ball(soup: MeshUtils.Soup, center: Vector3, radii: Vector3, color: Color, segments: int = 14, rows: int = 8, belly: Color = Color.TRANSPARENT) -> void:
	var low: Color = color.darkened(0.25) if belly.a <= 0.0 else belly
	for r: int in rows:
		var p0: float = PI * float(r) / float(rows)
		var p1: float = PI * float(r + 1) / float(rows)
		for s: int in segments:
			var a0: float = TAU * float(s) / float(segments)
			var a1: float = TAU * float(s + 1) / float(segments)
			var d: Array[Vector3] = [
				Vector3(sin(p0) * cos(a0), cos(p0), sin(p0) * sin(a0)), Vector3(sin(p0) * cos(a1), cos(p0), sin(p0) * sin(a1)),
				Vector3(sin(p1) * cos(a1), cos(p1), sin(p1) * sin(a1)), Vector3(sin(p1) * cos(a0), cos(p1), sin(p1) * sin(a0))]
			var n: Array[Vector3] = []
			var c: Array[Color] = []
			for v: Vector3 in d:
				n.append((v / radii).normalized())
				c.append(low.lerp(color, smoothstep(-0.7, 0.3, v.y)))
			soup.tri_smooth(center + d[0] * radii, center + d[2] * radii, center + d[1] * radii, n[0], n[2], n[1], c[0], c[2], c[1])
			soup.tri_smooth(center + d[0] * radii, center + d[3] * radii, center + d[2] * radii, n[0], n[3], n[2], c[0], c[3], c[2])


## Upright hoop facing Z.
static func ring(soup: MeshUtils.Soup, center: Vector3, radius: float, thickness: float, color: Color) -> void:
	var points: PackedVector3Array = PackedVector3Array()
	var radii: PackedFloat32Array = PackedFloat32Array()
	for i: int in 17:
		var angle: float = TAU * float(i) / 16.0
		points.append(center + Vector3(cos(angle), sin(angle), 0.0) * radius)
		radii.append(thickness)
	MeshUtils.add_tube(soup, points, radii, 5, color, color)


static func body_material() -> StandardMaterial3D:
	_materials()
	return _body_material


static func glow_material() -> StandardMaterial3D:
	_materials()
	return _glow_material


static func _materials() -> void:
	if _body_material != null:
		return
	_body_material = MeshUtils.vertex_color_material(0.75, 0.0, true)
	_shiny_material = MeshUtils.vertex_color_material(0.28, 0.0, true)
	_wing_material = MeshUtils.vertex_color_material(0.4, 0.0, true)
	_wing_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_glow_material = MeshUtils.vertex_color_material(0.6)
	_glow_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_glass_material = MeshUtils.vertex_color_material(0.05)
	_glass_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA


static func _part(parent: Node3D, key: String, builder: Callable, material: Material) -> MeshInstance3D:
	if not _cache.has(key):
		var soup: MeshUtils.Soup = MeshUtils.Soup.new()
		builder.call(soup)
		_cache[key] = soup.to_mesh()
	return MeshUtils.add_mesh_instance(parent, _cache[key], material, key.to_pascal_case())


# Bent legs in pairs, front to back. Each is its own node so gaits can swing it.
static func _legs(parent: Node3D, count: int, hip_y: float, reach: float, spacing: float, thickness: float, color: Color = DARK) -> void:
	var key: String = "leg_%.2f_%.2f_%.2f" % [hip_y, reach, thickness]
	if not _cache.has(key):
		var soup: MeshUtils.Soup = MeshUtils.Soup.new()
		MeshUtils.add_tube(soup, PackedVector3Array([Vector3.ZERO, Vector3(reach * 0.5, hip_y * 0.55, 0.0), Vector3(reach * 0.85, -hip_y * 0.55, 0.0), Vector3(reach, -hip_y, 0.0)]),
			PackedFloat32Array([thickness * 1.3, thickness * 1.1, thickness * 0.8, thickness * 0.5]), 6, color.lightened(0.12), color)
		_cache[key] = soup.to_mesh()
	var pairs: int = count / 2
	for i: int in count:
		var row: float = float(i / 2) - float(pairs - 1) * 0.5
		var right: bool = i % 2 == 0
		var splay: float = row * -0.5 if right else PI + row * 0.5
		var leg: MeshInstance3D = MeshUtils.add_mesh_instance(parent, _cache[key], _shiny_material, "Leg%d" % i,
			Transform3D(Basis(Vector3.UP, splay), Vector3(0.35 if right else -0.35, hip_y, row * spacing - 0.2)))
		leg.set_meta(&"splay", splay)


# One wing mesh, mirrored. `paired` adds a hind wing.
static func _wings(parent: Node3D, root: Vector3, tip: Vector3, width: float, color: Color, paired: bool) -> void:
	for side: float in [-1.0, 1.0]:
		var soup: MeshUtils.Soup = MeshUtils.Soup.new()
		var out: Vector3 = Vector3(tip.x * side, tip.y, tip.z)
		MeshUtils.add_leaf(soup, Vector3.ZERO, out, Vector3.UP, width, 0.15, color.darkened(0.12), color, 7)
		if paired:
			var hind: Vector3 = Vector3(out.x * 0.78, out.y, out.z + tip.x * 0.62)
			MeshUtils.add_leaf(soup, Vector3.ZERO, hind, Vector3.UP, width * 0.95, 0.12, color.darkened(0.2), color.darkened(0.04), 7)
			if color.a >= 1.0:
				for spot: Vector3 in [out * 0.62, hind * 0.62]:
					ball(soup, spot + Vector3.UP * 0.12, Vector3(0.38, 0.05, 0.38), DARK, 8, 4)
		var node: MeshInstance3D = MeshUtils.add_mesh_instance(parent, soup.to_mesh(), _wing_material if color.a < 1.0 else _body_material, "WingL" if side < 0.0 else "WingR")
		node.position = Vector3(root.x * side, root.y, root.z)
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func _eyes(soup: MeshUtils.Soup, at: Vector3, size: float) -> void:
	for side: float in [-1.0, 1.0]:
		var eye: Vector3 = Vector3(at.x * side, at.y, at.z)
		ball(soup, eye, Vector3.ONE * size, Color("17120f"), 9, 6, Color("17120f"))
		ball(soup, eye + Vector3(-0.25 * side, 0.45, -0.75) * size, Vector3.ONE * size * 0.32, Color.WHITE, 6, 4, Color.WHITE)


static func _feelers(soup: MeshUtils.Soup, at: Vector3, reach: float, color: Color) -> void:
	for side: float in [-1.0, 1.0]:
		var root: Vector3 = Vector3(at.x * side, at.y, at.z)
		MeshUtils.add_tube(soup, PackedVector3Array([root, root + Vector3(0.25 * side, 0.45, -0.45) * reach, root + Vector3(0.45 * side, 0.35, -1.0) * reach]), PackedFloat32Array([0.07, 0.05, 0.04]), 5, color, color)
		ball(soup, root + Vector3(0.45 * side, 0.35, -1.0) * reach, Vector3.ONE * 0.1, color, 6, 4)


static func _ladybird(soup: MeshUtils.Soup) -> void:
	ball(soup, Vector3(0.0, 1.1, 0.3), Vector3(1.55, 1.25, 1.75), Color("cf3322"), 20, 10, DARK)
	ball(soup, Vector3(0.0, 1.0, -1.3), Vector3(0.95, 0.75, 0.7), DARK)
	for side: float in [-1.0, 1.0]:
		ball(soup, Vector3(0.6 * side, 1.35, -1.55), Vector3(0.24, 0.24, 0.2), Color.WHITE, 8, 5, Color.WHITE)
	_eyes(soup, Vector3(0.48, 1.05, -1.85), 0.18)
	_feelers(soup, Vector3(0.25, 1.2, -1.8), 0.7, DARK)
	MeshUtils.add_tube(soup, PackedVector3Array([Vector3(0.0, 2.02, -1.05), Vector3(0.0, 2.37, 0.3), Vector3(0.0, 1.75, 1.7)]), PackedFloat32Array([0.05, 0.05, 0.05]), 5, DARK, DARK)
	for spot: Vector2 in [Vector2(0.0, -0.42), Vector2(0.55, -0.1), Vector2(-0.55, -0.1), Vector2(0.62, 0.42), Vector2(-0.62, 0.42), Vector2(0.28, 0.72), Vector2(-0.28, 0.72)]:
		var up: float = sqrt(maxf(1.0 - spot.length_squared(), 0.05))
		ball(soup, Vector3(0.0, 1.1, 0.3) + Vector3(spot.x * 1.55, up * 1.25, spot.y * 1.75), Vector3(0.33, 0.14, 0.33), DARK, 9, 5, DARK)


static func _ant(soup: MeshUtils.Soup) -> void:
	var brown: Color = Color("5b3422")
	ball(soup, Vector3(0.0, 1.15, 1.35), Vector3(0.85, 0.8, 1.15), brown)
	ball(soup, Vector3(0.0, 1.1, 0.2), Vector3(0.3, 0.3, 0.3), brown)
	ball(soup, Vector3(0.0, 1.15, -0.55), Vector3(0.5, 0.5, 0.75), brown)
	ball(soup, Vector3(0.0, 1.45, -1.75), Vector3(0.68, 0.6, 0.7), brown)
	_eyes(soup, Vector3(0.5, 1.6, -2.05), 0.16)
	_feelers(soup, Vector3(0.2, 1.75, -2.2), 1.2, brown)


static func _bumblebee(soup: MeshUtils.Soup) -> void:
	var fur: Array[Color] = [DARK, Color("f0b52e"), DARK, Color("f0b52e"), DARK, Color("f7f0e0")]
	var radii: Array[float] = [1.15, 1.45, 1.5, 1.7, 1.5, 1.0]
	var at: Array[float] = [-1.5, -0.8, -0.1, 0.8, 1.6, 2.3]
	for i: int in 6:
		ball(soup, Vector3(0.0, 1.75, at[i]), Vector3(radii[i], radii[i] * 0.92, 0.85), fur[i], 14, 8)
	ball(soup, Vector3(0.0, 1.6, -2.1), Vector3(0.85, 0.8, 0.65), DARK)
	_eyes(soup, Vector3(0.6, 1.75, -2.35), 0.24)
	_feelers(soup, Vector3(0.25, 2.1, -2.5), 0.9, DARK)


static func _slim_body(soup: MeshUtils.Soup, color: Color, reach: float) -> void:
	MeshUtils.add_tube(soup, PackedVector3Array([Vector3(0.0, 1.0, reach * 1.2), Vector3(0.0, 1.05, 0.4), Vector3(0.0, 1.15, -0.6), Vector3(0.0, 1.1, -reach * 0.7)]), PackedFloat32Array([0.12, 0.28, 0.38, 0.22]), 9, color, color)
	ball(soup, Vector3(0.0, 1.2, -reach * 0.7), Vector3(0.36, 0.34, 0.36), color)
	_eyes(soup, Vector3(0.26, 1.28, -reach * 0.7 - 0.2), 0.14)
	_feelers(soup, Vector3(0.12, 1.45, -reach * 0.7 - 0.2), 1.3, color)


static func _fuzzy_body(soup: MeshUtils.Soup) -> void:
	var cream: Color = Color("e9d9b8")
	ball(soup, Vector3(0.0, 1.2, -0.7), Vector3(0.75, 0.7, 0.85), cream)
	for i: int in 4:
		ball(soup, Vector3(0.0, 1.1, 0.2 + 0.55 * float(i)), Vector3.ONE * (0.66 - 0.1 * float(i)), Color("d8713a") if i % 2 == 0 else DARK, 11, 6)
	ball(soup, Vector3(0.0, 1.2, -1.5), Vector3(0.42, 0.4, 0.38), Color("8a5a38"))
	_eyes(soup, Vector3(0.3, 1.3, -1.7), 0.16)
	_feelers(soup, Vector3(0.18, 1.5, -1.6), 1.3, cream)


static func _damselfly(soup: MeshUtils.Soup) -> void:
	for i: int in 7:
		ball(soup, Vector3(0.0, 1.5, 0.3 + 0.75 * float(i)), Vector3(0.17, 0.17, 0.42), Color("3f9fe0") if i % 2 == 0 else DARK, 8, 5)
	ball(soup, Vector3(0.0, 1.45, -0.7), Vector3(0.42, 0.45, 0.8), Color("3f9fe0"))
	ball(soup, Vector3(0.0, 1.55, -1.65), Vector3(0.4, 0.34, 0.3), DARK)
	for side: float in [-1.0, 1.0]:
		ball(soup, Vector3(0.42 * side, 1.62, -1.7), Vector3.ONE * 0.27, Color("2a6fb0"), 9, 6)
		for i: int in 3:
			MeshUtils.add_tube(soup, PackedVector3Array([Vector3(0.2 * side, 1.2, -1.0 + 0.3 * float(i)), Vector3(0.7 * side, 0.7, -1.2 + 0.35 * float(i)), Vector3(0.6 * side, 0.0, -1.3 + 0.4 * float(i))]), PackedFloat32Array([0.05, 0.04, 0.03]), 5, DARK, DARK)


static func _firefly(soup: MeshUtils.Soup) -> void:
	ball(soup, Vector3(0.0, 1.05, 0.0), Vector3(0.7, 0.55, 1.3), Color("4a3a30"))
	ball(soup, Vector3(0.0, 1.15, -1.25), Vector3(0.72, 0.5, 0.6), Color("d0633a"))
	ball(soup, Vector3(0.0, 1.05, -1.75), Vector3(0.4, 0.35, 0.35), DARK)
	_eyes(soup, Vector3(0.3, 1.15, -1.95), 0.17)
	_feelers(soup, Vector3(0.15, 1.3, -1.95), 1.0, DARK)


static func _firefly_lamp(soup: MeshUtils.Soup) -> void:
	ball(soup, Vector3(0.0, 0.95, 1.35), Vector3(0.62, 0.52, 0.75), Color("e8ff7a"), 12, 7, Color("c8f04a"))


static func _grasshopper(soup: MeshUtils.Soup) -> void:
	var green: Color = Color("7da843")
	MeshUtils.add_tube(soup, PackedVector3Array([Vector3(0.0, 1.5, 3.4), Vector3(0.0, 1.45, 1.4), Vector3(0.0, 1.4, -0.6), Vector3(0.0, 1.55, -1.7)]), PackedFloat32Array([0.25, 0.62, 0.8, 0.7]), 12, green.darkened(0.2), green)
	ball(soup, Vector3(0.0, 1.65, -2.2), Vector3(0.6, 0.82, 0.55), green.lightened(0.1))
	_eyes(soup, Vector3(0.48, 2.0, -2.35), 0.24)
	_feelers(soup, Vector3(0.2, 2.35, -2.4), 1.5, green.darkened(0.3))
	for side: float in [-1.0, 1.0]:
		MeshUtils.add_leaf(soup, Vector3(0.45 * side, 1.95, -1.4), Vector3(0.35 * side, 1.8, 3.9), Vector3(side, 0.7, 0.0), 0.45, 0.1, Color("8f9a4a"), Color("a98a52"), 6)
		MeshUtils.add_tube(soup, PackedVector3Array([Vector3(0.6 * side, 1.3, 0.4), Vector3(1.2 * side, 2.3, 1.7), Vector3(1.35 * side, 3.1, 2.9)]), PackedFloat32Array([0.3, 0.38, 0.16]), 8, green, green.lightened(0.15))
		MeshUtils.add_tube(soup, PackedVector3Array([Vector3(1.35 * side, 3.1, 2.9), Vector3(1.45 * side, 1.5, 2.3), Vector3(1.5 * side, 0.0, 1.8)]), PackedFloat32Array([0.13, 0.11, 0.07]), 6, Color("b5533a"), Color("b5533a"))


static func _snail(soup: MeshUtils.Soup) -> void:
	var skin: Color = Color("b79a76")
	MeshUtils.add_tube(soup, PackedVector3Array([Vector3(0.0, 0.25, 4.0), Vector3(0.0, 0.5, 1.8), Vector3(0.0, 0.65, -0.8), Vector3(0.0, 1.1, -2.4), Vector3(0.0, 1.8, -3.1)]), PackedFloat32Array([0.15, 0.95, 1.05, 0.85, 0.6]), 12, skin.darkened(0.2), skin, 0.75, Vector3.RIGHT)
	ball(soup, Vector3(0.0, 1.95, -3.2), Vector3(0.62, 0.55, 0.6), skin)
	for side: float in [-1.0, 1.0]:
		MeshUtils.add_tube(soup, PackedVector3Array([Vector3(0.3 * side, 2.3, -3.2), Vector3(0.5 * side, 3.0, -3.3), Vector3(0.55 * side, 3.5, -3.4)]), PackedFloat32Array([0.13, 0.1, 0.08]), 6, skin, skin)
	_eyes(soup, Vector3(0.55, 3.55, -3.4), 0.2)
	_snail_shell(soup, Vector3(0.0, 2.5, 0.8), 1.0, Color("a5642f"), Color("f0cf8a"))


# A tube wound inward, widest at the mouth.
static func _snail_shell(soup: MeshUtils.Soup, center: Vector3, size: float, dark: Color, light: Color) -> void:
	var points: PackedVector3Array = PackedVector3Array()
	var radii: PackedFloat32Array = PackedFloat32Array()
	for i: int in 34:
		var t: float = float(i) / 33.0
		var angle: float = -PI * 0.5 + TAU * 2.4 * t
		var r: float = lerpf(1.75, 0.0, pow(t, 0.62)) * size
		points.append(center + Vector3(t * 1.1 * size, sin(angle) * r, -cos(angle) * r))
		radii.append(lerpf(0.98, 0.16, pow(t, 0.55)) * size)
	MeshUtils.add_tube(soup, points, radii, 12, dark, light)


static func _woodlouse(soup: MeshUtils.Soup) -> void:
	for i: int in 8:
		var t: float = float(i) / 7.0
		var width: float = 1.35 * (0.62 + 0.38 * sin(PI * (0.12 + 0.76 * t)))
		ball(soup, Vector3(0.0, 0.85, -1.7 + 3.5 * t), Vector3(width, 0.85 * width / 1.35 + 0.15, 0.42), Color("6d7686").lerp(Color("8b93a1"), float(i % 2)), 14, 7)
	ball(soup, Vector3(0.0, 0.9, -2.1), Vector3(0.62, 0.45, 0.4), Color("59616f"))
	_eyes(soup, Vector3(0.42, 1.15, -2.3), 0.15)
	_feelers(soup, Vector3(0.25, 0.95, -2.35), 1.1, Color("59616f"))


static func _aphid(soup: MeshUtils.Soup) -> void:
	var green: Color = Color("a9d468")
	ball(soup, Vector3(0.0, 0.8, 0.35), Vector3(0.75, 0.68, 1.0), green)
	ball(soup, Vector3(0.0, 0.75, -0.75), Vector3(0.42, 0.38, 0.4), green.lightened(0.1))
	_eyes(soup, Vector3(0.28, 0.88, -0.95), 0.1)
	_feelers(soup, Vector3(0.12, 0.95, -1.0), 0.9, green.darkened(0.3))
	for side: float in [-1.0, 1.0]:
		MeshUtils.add_tube(soup, PackedVector3Array([Vector3(0.35 * side, 1.2, 1.0), Vector3(0.45 * side, 1.6, 1.35)]), PackedFloat32Array([0.07, 0.05]), 5, green.darkened(0.4), green.darkened(0.4))


static func _larva(soup: MeshUtils.Soup) -> void:
	for i: int in 5:
		ball(soup, Vector3(0.0, 0.55, -0.9 + 0.5 * float(i)), Vector3(0.55, 0.5, 0.42) * (1.0 - 0.09 * float(i)), Color("4d5a73") if i % 2 == 0 else Color("e8923a"), 10, 6)
	ball(soup, Vector3(0.0, 0.65, -1.35), Vector3(0.4, 0.38, 0.35), Color("35405a"))
	_eyes(soup, Vector3(0.24, 0.78, -1.6), 0.13)


static func _spider(soup: MeshUtils.Soup) -> void:
	var fur: Color = Color("4a423a")
	var pale: Color = Color("ece4d2")
	ball(soup, Vector3(0.0, 1.7, 2.0), Vector3(1.55, 1.35, 1.95), fur, 18, 10)
	for i: int in 3:
		ball(soup, Vector3(0.0, 1.95, 1.0 + 0.95 * float(i)), Vector3(1.38 - 0.12 * float(i), 1.18 - 0.1 * float(i), 0.24), pale, 16, 8, fur)
	ball(soup, Vector3(0.0, 1.6, -0.7), Vector3(1.35, 1.1, 1.45), fur, 18, 10)
	ball(soup, Vector3(0.0, 2.1, -0.4), Vector3(1.0, 0.68, 0.3), pale, 14, 7, fur)
	for side: float in [-1.0, 1.0]:
		ball(soup, Vector3(0.38 * side, 1.7, -2.0), Vector3.ONE * 0.4, Color("120f0d"), 12, 8, Color("120f0d"))
		ball(soup, Vector3(0.28 * side, 1.85, -2.34), Vector3.ONE * 0.12, Color.WHITE, 7, 5, Color.WHITE)
		ball(soup, Vector3(0.95 * side, 1.9, -1.75), Vector3.ONE * 0.24, Color("120f0d"), 9, 6, Color("120f0d"))
		ball(soup, Vector3(1.05 * side, 2.2, -0.9), Vector3.ONE * 0.18, Color("120f0d"), 8, 5, Color("120f0d"))
		MeshUtils.add_tube(soup, PackedVector3Array([Vector3(0.3 * side, 1.1, -1.9), Vector3(0.38 * side, 0.6, -2.2), Vector3(0.26 * side, 0.2, -2.1)]), PackedFloat32Array([0.26, 0.22, 0.08]), 7, Color("3f8a6a"), Color("2a5a48"))


# Petals around the origin, rising from `lift` at the base to the tips.
static func _petal_ring(soup: MeshUtils.Soup, count: int, reach: float, lift: float, width: float, inner: Color, outer: Color, turn: float) -> void:
	for i: int in count:
		var angle: float = TAU * float(i) / float(count) + turn
		var out: Vector3 = Vector3(cos(angle), 0.0, sin(angle))
		MeshUtils.add_leaf(soup, out * 0.4, out * reach + Vector3.UP * lift, Vector3.UP, width, -0.6, inner, outer, 7)


static func _frog(soup: MeshUtils.Soup) -> void:
	var skin: Color = Color("6f9440")
	var pale: Color = Color("d9d8a0")
	ball(soup, Vector3(0.0, 6.0, 3.0), Vector3(7.6, 6.0, 10.0), skin, 24, 14, pale)
	ball(soup, Vector3(0.0, 8.4, -5.0), Vector3(6.8, 4.6, 6.6), skin.lightened(0.05), 22, 12, pale)
	MeshUtils.add_tube(soup, PackedVector3Array([Vector3(-6.3, 7.7, -6.4), Vector3(-3.6, 7.2, -10.6), Vector3(0.0, 7.1, -11.75), Vector3(3.6, 7.2, -10.6), Vector3(6.3, 7.7, -6.4)]), PackedFloat32Array([0.18, 0.26, 0.28, 0.26, 0.18]), 6, Color("46602c"), Color("46602c"))
	for side: float in [-1.0, 1.0]:
		ball(soup, Vector3(4.1 * side, 12.0, -5.4), Vector3(2.4, 2.5, 2.4), skin.lightened(0.08), 14, 9)
		ball(soup, Vector3(7.6 * side, 4.0, 6.0), Vector3(3.6, 3.6, 6.4), skin.darkened(0.08), 16, 9, pale)
		MeshUtils.add_tube(soup, PackedVector3Array([Vector3(8.6 * side, 3.4, 9.0), Vector3(12.0 * side, 1.6, 4.0), Vector3(10.0 * side, 0.7, -1.0)]), PackedFloat32Array([2.0, 1.5, 0.9]), 9, skin.darkened(0.12), skin)
		MeshUtils.add_tube(soup, PackedVector3Array([Vector3(5.2 * side, 5.4, -3.6), Vector3(7.6 * side, 2.8, -5.0), Vector3(6.6 * side, 0.6, -7.6)]), PackedFloat32Array([1.9, 1.5, 1.0]), 9, skin, skin)
		for toe: int in 3:
			var fan: float = (float(toe) - 1.0) * 0.55
			MeshUtils.add_tube(soup, PackedVector3Array([Vector3(6.6 * side, 0.6, -7.6), Vector3(6.6 * side + sin(fan) * 3.0, 0.4, -7.6 - cos(fan) * 3.0)]), PackedFloat32Array([0.6, 0.45]), 6, skin, pale)
			MeshUtils.add_tube(soup, PackedVector3Array([Vector3(10.0 * side, 0.7, -1.0), Vector3(10.0 * side + sin(fan) * 4.4, 0.4, -1.0 - cos(fan) * 4.4)]), PackedFloat32Array([0.7, 0.5]), 6, skin, pale)
	for i: int in 9:
		var angle: float = float(i) * 2.4
		var spot: Vector2 = Vector2(cos(angle), sin(angle)) * (0.2 + 0.07 * float(i))
		ball(soup, Vector3(spot.x * 7.6, 6.0 + 5.9 * sqrt(1.0 - spot.length_squared()), 3.0 + spot.y * 10.0), Vector3(1.0, 0.35, 1.2), Color("48672a"), 8, 4, Color("48672a"))


static func _frog_eyes(soup: MeshUtils.Soup) -> void:
	for side: float in [-1.0, 1.0]:
		ball(soup, Vector3(5.0 * side, 12.3, -6.5), Vector3.ONE * 1.75, Color("e8b83a"), 14, 9, Color("d9982a"))
		ball(soup, Vector3(5.75 * side, 12.4, -7.45), Vector3(0.95, 0.55, 0.75), Color("120f0d"), 10, 6, Color("120f0d"))
		ball(soup, Vector3(5.6 * side, 12.9, -7.95), Vector3.ONE * 0.24, Color.WHITE, 6, 4, Color.WHITE)


static func _frog_lids(soup: MeshUtils.Soup) -> void:
	for side: float in [-1.0, 1.0]:
		ball(soup, Vector3(5.0 * side, 12.35, -6.55), Vector3(2.0, 1.95, 2.0), Color("86a854"), 14, 9)


static func _lizard(soup: MeshUtils.Soup) -> void:
	var skin: Color = Color("8a7a52")
	var spine: PackedVector3Array = PackedVector3Array()
	var radii: PackedFloat32Array = PackedFloat32Array()
	for i: int in 17:
		var t: float = float(i) / 16.0
		spine.append(Vector3(3.4 * sin(t * 6.0) * t, 2.2 - 1.6 * t, -9.0 + 36.0 * t))
		radii.append(lerpf(1.5, 2.8, smoothstep(0.0, 0.25, t)) * (1.0 - smoothstep(0.4, 1.0, t) * 0.93))
	MeshUtils.add_tube(soup, spine, radii, 14, skin, Color("a99058"), 0.8, Vector3.RIGHT)
	ball(soup, Vector3(0.0, 2.6, -11.0), Vector3(2.3, 1.7, 3.4), skin.lightened(0.08), 16, 9, Color("cfc293"))
	_eyes(soup, Vector3(1.9, 3.2, -11.8), 0.42)
	for i: int in 12:
		var t: float = 0.05 + 0.045 * float(i)
		ball(soup, spine[int(t * 16.0)] + Vector3(0.0, radii[int(t * 16.0)] * 0.72, fposmod(t * 16.0, 1.0) * 2.2), Vector3(1.5, 0.3, 0.55), Color("3f4a2c"), 8, 4, Color("3f4a2c"))
	for row: int in 2:
		for side: float in [-1.0, 1.0]:
			var hip: Vector3 = Vector3(1.6 * side, 1.7, -5.5 + 10.5 * float(row))
			var foot: Vector3 = hip + Vector3(5.0 * side, -1.4, -2.6 if row == 0 else 2.6)
			MeshUtils.add_tube(soup, PackedVector3Array([hip, hip + Vector3(3.2 * side, 0.7, 0.4), foot]), PackedFloat32Array([0.95, 0.75, 0.5]), 8, skin, skin)
			for toe: int in 4:
				var fan: float = (float(toe) - 1.5) * 0.45
				MeshUtils.add_tube(soup, PackedVector3Array([foot, foot + Vector3(cos(fan) * side, -0.05, sin(fan)) * 1.9]), PackedFloat32Array([0.26, 0.1]), 5, skin, skin.darkened(0.3))


static func _whirligig(soup: MeshUtils.Soup) -> void:
	var steel: Color = Color("2f4350")
	ball(soup, Vector3(0.0, 0.7, 0.2), Vector3(1.05, 0.7, 1.75), steel, 18, 10, Color("8a5a3a"))
	ball(soup, Vector3(0.0, 0.65, -1.4), Vector3(0.7, 0.5, 0.55), steel.darkened(0.2))
	MeshUtils.add_tube(soup, PackedVector3Array([Vector3(0.0, 1.32, -0.9), Vector3(0.0, 1.43, 0.3), Vector3(0.0, 1.05, 1.6)]), PackedFloat32Array([0.04, 0.04, 0.04]), 5, Color("9fc4d0"), Color("9fc4d0"))
	_eyes(soup, Vector3(0.45, 0.95, -1.65), 0.17)
	_eyes(soup, Vector3(0.45, 0.45, -1.7), 0.13)


static func _stagbeetle(soup: MeshUtils.Soup) -> void:
	var shell: Color = Color("5a2f22")
	ball(soup, Vector3(0.0, 1.5, 1.7), Vector3(1.9, 1.3, 2.7), shell, 20, 11, DARK)
	MeshUtils.add_tube(soup, PackedVector3Array([Vector3(0.0, 2.75, -0.2), Vector3(0.0, 2.84, 1.7), Vector3(0.0, 2.1, 3.9)]), PackedFloat32Array([0.05, 0.06, 0.05]), 5, DARK, DARK)
	ball(soup, Vector3(0.0, 1.45, -1.3), Vector3(1.7, 1.05, 0.95), DARK, 18, 9)
	ball(soup, Vector3(0.0, 1.4, -2.6), Vector3(1.35, 0.8, 0.75), DARK, 16, 8)
	_eyes(soup, Vector3(1.15, 1.6, -2.8), 0.2)
	_feelers(soup, Vector3(0.9, 1.6, -3.0), 1.5, DARK)
	for side: float in [-1.0, 1.0]:
		MeshUtils.add_tube(soup, PackedVector3Array([Vector3(0.6 * side, 1.4, -3.1), Vector3(1.5 * side, 1.7, -4.3), Vector3(1.35 * side, 1.9, -5.7), Vector3(0.45 * side, 1.9, -6.6)]), PackedFloat32Array([0.38, 0.32, 0.24, 0.06]), 8, Color("6d3524"), Color("8a4630"))
		MeshUtils.add_tube(soup, PackedVector3Array([Vector3(1.4 * side, 1.85, -5.2), Vector3(0.7 * side, 1.85, -5.35)]), PackedFloat32Array([0.18, 0.04]), 6, Color("8a4630"), Color("8a4630"))


static func _springtail(soup: MeshUtils.Soup) -> void:
	ball(soup, Vector3(0.0, 0.85, 0.4), Vector3(0.85, 0.82, 0.95), Color("e8a23a"), 14, 9, Color("f3d590"))
	ball(soup, Vector3(0.0, 0.95, -0.7), Vector3(0.5, 0.5, 0.48), Color("f0b858"))
	_eyes(soup, Vector3(0.3, 1.15, -1.0), 0.17)
	_feelers(soup, Vector3(0.18, 1.3, -1.0), 1.0, Color("7a4a8a"))
	for i: int in 6:
		var angle: float = float(i) * 1.1
		ball(soup, Vector3(cos(angle) * 0.6, 1.4, 0.45 + sin(angle) * 0.62), Vector3(0.16, 0.08, 0.16), Color("8a4f9a"), 7, 4, Color("8a4f9a"))


static func _masonbee(soup: MeshUtils.Soup) -> void:
	for i: int in 5:
		ball(soup, Vector3(0.0, 1.35, 0.4 + 0.5 * float(i)), Vector3(0.9 - 0.09 * float(i), 0.85 - 0.09 * float(i), 0.5), Color("c9622a") if i % 2 == 0 else Color("a84a20"), 12, 7)
	ball(soup, Vector3(0.0, 1.45, -0.5), Vector3(0.95, 0.9, 0.85), Color("d9a05a"))
	ball(soup, Vector3(0.0, 1.35, -1.5), Vector3(0.68, 0.65, 0.5), DARK)
	ball(soup, Vector3(0.0, 1.15, -1.9), Vector3(0.3, 0.25, 0.2), Color.WHITE, 8, 5)
	_eyes(soup, Vector3(0.5, 1.5, -1.7), 0.2)
	_feelers(soup, Vector3(0.2, 1.85, -1.75), 0.9, DARK)


static func _caterpillar(soup: MeshUtils.Soup) -> void:
	for i: int in 9:
		var at: Vector3 = Vector3(0.0, 1.0 + 0.28 * sin(float(i) * 1.1), -2.8 + 0.92 * float(i))
		ball(soup, at, Vector3(0.95, 0.95, 0.62), Color("8fc24a"), 14, 8, Color("d7e8a0"))
		MeshUtils.add_tube(soup, PackedVector3Array([at + Vector3(-0.96, 0.1, 0.0), at + Vector3(-0.6, 0.8, 0.0), at + Vector3(0.0, 1.0, 0.0), at + Vector3(0.6, 0.8, 0.0), at + Vector3(0.96, 0.1, 0.0)]), PackedFloat32Array([0.1, 0.12, 0.12, 0.12, 0.1]), 5, DARK, DARK)
		for spot: float in [-0.55, 0.0, 0.55]:
			ball(soup, at + Vector3(spot * 1.5, 1.05 - absf(spot) * 0.65, 0.0), Vector3.ONE * 0.16, Color("f08a2c"), 6, 4, Color("f08a2c"))
		for side: float in [-1.0, 1.0]:
			ball(soup, at + Vector3(0.55 * side, -0.8, 0.0), Vector3(0.22, 0.3, 0.2), Color("5c7a34"), 7, 4)
	ball(soup, Vector3(0.0, 1.35, -3.6), Vector3(0.8, 0.8, 0.6), Color("9fcf5a"))
	_eyes(soup, Vector3(0.45, 1.6, -4.0), 0.18)


static func _queenant(soup: MeshUtils.Soup) -> void:
	var shell: Color = Color("6b2f22")
	for i: int in 4:
		ball(soup, Vector3(0.0, 1.6, 1.5 + 1.0 * float(i)), Vector3(1.45 - 0.12 * absf(float(i) - 1.0), 1.3 - 0.12 * absf(float(i) - 1.0), 0.95), shell if i % 2 == 0 else shell.lightened(0.12), 16, 9)
	ball(soup, Vector3(0.0, 1.5, 0.3), Vector3(0.4, 0.45, 0.4), shell)
	ball(soup, Vector3(0.0, 1.65, -0.8), Vector3(0.8, 0.85, 1.05), shell)
	ball(soup, Vector3(0.0, 2.0, -2.3), Vector3(0.85, 0.75, 0.85), shell)
	_eyes(soup, Vector3(0.62, 2.2, -2.7), 0.2)
	_feelers(soup, Vector3(0.25, 2.5, -2.9), 1.5, shell)
	MeshUtils.add_lathe(soup, PackedVector2Array([Vector2(0.52, 2.55), Vector2(0.56, 2.85), Vector2(0.48, 2.85), Vector2(0.44, 2.6)]), 12, Color("d9a93a"), Color("f5d878"), Vector3(0.0, 0.0, -2.2))
	for i: int in 5:
		var angle: float = TAU * float(i) / 5.0
		ball(soup, Vector3(cos(angle) * 0.52, 3.02, -2.2 + sin(angle) * 0.52), Vector3.ONE * 0.13, Color("f5d878"), 6, 4)


static func _bombardier(soup: MeshUtils.Soup) -> void:
	var rust: Color = Color("d0662c")
	ball(soup, Vector3(0.0, 1.15, 0.9), Vector3(1.15, 0.85, 1.6), Color("26405f"), 18, 10, rust)
	MeshUtils.add_tube(soup, PackedVector3Array([Vector3(0.0, 1.96, -0.2), Vector3(0.0, 2.02, 0.9), Vector3(0.0, 1.6, 2.2)]), PackedFloat32Array([0.05, 0.05, 0.05]), 5, DARK, DARK)
	ball(soup, Vector3(0.0, 1.1, -0.95), Vector3(0.62, 0.55, 0.72), rust)
	ball(soup, Vector3(0.0, 1.15, -1.95), Vector3(0.58, 0.45, 0.55), rust)
	_eyes(soup, Vector3(0.42, 1.35, -2.2), 0.16)
	_feelers(soup, Vector3(0.25, 1.4, -2.3), 1.3, rust.darkened(0.3))
	MeshUtils.add_tube(soup, PackedVector3Array([Vector3(0.0, 0.95, 2.3), Vector3(0.0, 1.1, 2.9)]), PackedFloat32Array([0.32, 0.22]), 8, DARK, Color("5a5148"))


static func _dungbeetle(soup: MeshUtils.Soup) -> void:
	var shell: Color = Color("2e2b4a")
	ball(soup, Vector3(0.0, 1.35, 0.7), Vector3(1.75, 1.25, 1.75), shell, 20, 11, DARK)
	for x: float in [-0.9, -0.45, 0.0, 0.45, 0.9]:
		MeshUtils.add_tube(soup, PackedVector3Array([Vector3(x, 2.35 - 0.35 * x * x, -0.4), Vector3(x, 2.55 - 0.4 * x * x, 0.7), Vector3(x * 0.8, 2.0 - 0.3 * x * x, 2.0)]), PackedFloat32Array([0.05, 0.05, 0.04]), 4, Color("6a5fa8"), Color("6a5fa8"))
	ball(soup, Vector3(0.0, 1.3, -1.1), Vector3(1.45, 0.95, 0.75), shell.lightened(0.08), 18, 9)
	ball(soup, Vector3(0.0, 1.1, -1.95), Vector3(0.95, 0.45, 0.6), DARK)
	_eyes(soup, Vector3(0.62, 1.45, -2.0), 0.18)
	_feelers(soup, Vector3(0.5, 1.4, -2.2), 0.7, Color("c07a3a"))


static func _oldbeetle(soup: MeshUtils.Soup) -> void:
	var shell: Color = Color("5f3f74")
	ball(soup, Vector3(0.0, 1.2, 0.8), Vector3(1.55, 1.2, 2.0), shell, 20, 11, Color("3a2c3c"))
	for x: float in [-0.7, 0.0, 0.7]:
		MeshUtils.add_tube(soup, PackedVector3Array([Vector3(x, 2.2 - 0.3 * x * x, -0.3), Vector3(x, 2.4 - 0.35 * x * x, 0.8), Vector3(x * 0.8, 1.85 - 0.3 * x * x, 2.2)]), PackedFloat32Array([0.05, 0.05, 0.04]), 4, Color("a98bc0"), Color("a98bc0"))
	ball(soup, Vector3(0.0, 1.15, -1.0), Vector3(1.2, 0.9, 0.7), shell.lightened(0.1), 18, 9)
	ball(soup, Vector3(0.0, 1.05, -1.85), Vector3(0.8, 0.65, 0.65), Color("463a44"))
	# A grey chin: it has been a long way.
	ball(soup, Vector3(0.0, 0.75, -2.2), Vector3(0.5, 0.3, 0.3), Color("cfc8c4"), 10, 6)
	_eyes(soup, Vector3(0.42, 1.28, -2.3), 0.2)
	_feelers(soup, Vector3(0.3, 1.5, -2.2), 0.9, Color("463a44"))


static func _silverfish(soup: MeshUtils.Soup) -> void:
	var silver: Color = Color("aebbc6")
	for i: int in 9:
		var t: float = float(i) / 8.0
		var wide: float = lerpf(0.85, 0.22, t)
		ball(soup, Vector3(0.0, 0.68, -1.2 + 3.6 * t), Vector3(wide, wide * 0.6 + 0.08, 0.36), silver if i % 2 == 0 else silver.darkened(0.16), 12, 6)
	ball(soup, Vector3(0.0, 0.72, -1.85), Vector3(0.62, 0.45, 0.5), silver.lightened(0.1))
	_eyes(soup, Vector3(0.38, 0.95, -2.15), 0.15)
	_feelers(soup, Vector3(0.25, 0.9, -2.25), 1.9, silver.darkened(0.3))
	for angle: float in [-0.5, 0.0, 0.5]:
		MeshUtils.add_tube(soup, PackedVector3Array([Vector3(0.0, 0.65, 2.4), Vector3(sin(angle) * 2.0, 0.6, 2.4 + cos(angle) * 2.0)]), PackedFloat32Array([0.07, 0.03]), 5, silver, silver)


static func _bird(soup: MeshUtils.Soup) -> void:
	var gold: Color = Color("d9a83a")
	ball(soup, Vector3.ZERO, Vector3(7.0, 6.0, 13.0), gold, 18, 10, Color("efe3c4"))
	ball(soup, Vector3(0.0, 4.0, -12.0), Vector3(5.0, 5.0, 5.0), Color("b03a2a"), 14, 8)
	MeshUtils.add_tube(soup, PackedVector3Array([Vector3(0.0, 3.6, -15.5), Vector3(0.0, 3.0, -20.5)]), PackedFloat32Array([1.6, 0.1]), 8, Color("e8d2b0"), Color("c9ab80"))
	_eyes(soup, Vector3(4.2, 5.4, -13.6), 0.9)
	for side: float in [-1.0, 1.0]:
		MeshUtils.add_leaf(soup, Vector3(5.0 * side, 2.0, -3.0), Vector3(40.0 * side, 7.0, 5.0), Vector3.UP, 8.0, 3.0, Color("e8c02e"), DARK, 7)
	MeshUtils.add_leaf(soup, Vector3(0.0, 0.0, 9.0), Vector3(0.0, 1.0, 30.0), Vector3.UP, 5.0, 0.5, DARK, DARK, 6)


static func _build_find(id: String, parent: Node3D) -> void:
	var soup: MeshUtils.Soup = MeshUtils.Soup.new()
	match id:
		"shell":
			_snail_shell(soup, Vector3(0.0, 4.2, 0.0), 1.9, Color("9a8467"), Color("efe3c8"))
			MeshUtils.add_mesh_instance(parent, soup.to_mesh(), _shiny_material, "Shell")
		"marble":
			ball(soup, Vector3(0.0, 7.4, 0.0), Vector3.ONE * 7.8, Color(0.72, 0.90, 0.86, 0.38), 32, 18, Color(0.42, 0.68, 0.66, 0.5))
			MeshUtils.add_mesh_instance(parent, soup.to_mesh(), _glass_material, "Glass")
			var core: MeshUtils.Soup = MeshUtils.Soup.new()
			for i: int in 3:
				var points: PackedVector3Array = PackedVector3Array()
				var radii: PackedFloat32Array = PackedFloat32Array()
				for s: int in 15:
					var t: float = float(s) / 14.0
					var angle: float = TAU * (float(i) / 3.0 + t * 0.7)
					points.append(Vector3(cos(angle) * sin(t * PI) * 3.4, 7.4 + (t - 0.5) * 11.0, sin(angle) * sin(t * PI) * 3.4))
					radii.append(0.2 + 1.2 * sin(t * PI))
				MeshUtils.add_tube(core, points, radii, 8, [Color("2f8f6a"), Color("e0b03a"), Color("3a6fc0")][i], Color("d8f0e4"), 0.3)
			MeshUtils.add_mesh_instance(parent, core.to_mesh(), _shiny_material, "Swirl")
		"button":
			var blue: Color = Color("3d5a80")
			MeshUtils.add_lathe(soup, PackedVector2Array([Vector2(8.6, -0.6), Vector2(9.0, 0.6), Vector2(8.6, 1.5), Vector2(7.2, 1.7), Vector2(6.6, 1.1), Vector2(0.0, 1.0)]), 32, blue.darkened(0.2), blue.lightened(0.12))
			MeshUtils.add_mesh_instance(parent, soup.to_mesh(), _shiny_material, "Button")
			var holes: MeshUtils.Soup = MeshUtils.Soup.new()
			for i: int in 4:
				var angle: float = TAU * (float(i) + 0.5) / 4.0
				MeshUtils.add_lathe(holes, PackedVector2Array([Vector2(1.15, 0.95), Vector2(1.05, 1.14), Vector2(0.0, 1.14)]), 14, DARK, DARK, Vector3(cos(angle), 0.0, sin(angle)) * 2.7)
			MeshUtils.add_mesh_instance(parent, holes.to_mesh(), _body_material, "Holes")
		"penny":
			var copper: Color = Color("b8693a")
			MeshUtils.add_lathe(soup, PackedVector2Array([Vector2(10.0, -0.7), Vector2(10.2, 1.0), Vector2(9.9, 1.4), Vector2(9.2, 1.4), Vector2(9.0, 1.15), Vector2(0.0, 1.15)]), 40, copper.darkened(0.25), copper.lightened(0.1))
			ball(soup, Vector3(0.6, 1.05, 0.0), Vector3(3.4, 0.55, 4.2), copper.lightened(0.18), 16, 8)
			ball(soup, Vector3(-2.6, 1.05, 0.6), Vector3(1.3, 0.4, 0.9), copper.lightened(0.18), 10, 6)
			MeshUtils.add_mesh_instance(parent, soup.to_mesh(), _shiny_material, "Penny")


## Makes a find from build() climbable.
static func add_find_collider(id: String, parent: Node3D) -> void:
	var source: MeshInstance3D = parent.get_child(0) as MeshInstance3D
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "Solid"
	body.collision_layer = GameConfig.LAYER_WORLD
	body.collision_mask = 0
	SurfaceMeta.tag(body, GameConfig.SurfaceType.RUSTED_IRON if id == "penny" else GameConfig.SurfaceType.TERRACOTTA)
	var shape: ConcavePolygonShape3D = ConcavePolygonShape3D.new()
	shape.set_faces(source.mesh.get_faces())
	var collider: CollisionShape3D = CollisionShape3D.new()
	collider.shape = shape
	body.add_child(collider)
	parent.add_child(body)


static func _build_plant(id: String, parent: Node3D) -> void:
	var soup: MeshUtils.Soup = MeshUtils.Soup.new()
	var green: Color = Color("5f8f3e")
	match id:
		"clover":
			MeshUtils.add_tube(soup, PackedVector3Array([Vector3(0.0, -0.5, 0.0), Vector3(0.3, 3.0, 0.2), Vector3(0.0, 6.4, 0.0)]), PackedFloat32Array([0.24, 0.2, 0.16]), 7, green.darkened(0.2), green)
			for i: int in 4:
				var angle: float = TAU * float(i) / 4.0 + 0.4
				var out: Vector3 = Vector3(cos(angle), 0.0, sin(angle))
				var side: Vector3 = Vector3(-out.z, 0.0, out.x)
				for half: float in [-1.0, 1.0]:
					MeshUtils.add_leaf(soup, Vector3(0.0, 6.4, 0.0), Vector3(0.0, 6.9, 0.0) + out * 3.6 + side * half * 0.9, Vector3.UP, 1.15, 0.3, Color("a9cf7c"), Color("4f8a3a"), 6)
		"harebell":
			for i: int in 3:
				var lean: Vector3 = Vector3(cos(float(i) * 2.2), 0.0, sin(float(i) * 2.2))
				var tall: float = 13.0 + 2.5 * float(i)
				var top: Vector3 = lean * 3.4 + Vector3.UP * tall
				MeshUtils.add_tube(soup, PackedVector3Array([Vector3(0.0, -0.5, 0.0), lean * 0.7 + Vector3.UP * tall * 0.6, lean * 2.0 + Vector3.UP * (tall + 0.6), top]), PackedFloat32Array([0.22, 0.18, 0.14, 0.1]), 6, green.darkened(0.2), green)
				MeshUtils.add_lathe(soup, PackedVector2Array([Vector2(2.1, -3.6), Vector2(1.45, -2.6), Vector2(1.35, -1.2), Vector2(0.8, -0.3), Vector2(0.0, 0.0)]), 12, Color("b9b4f0"), Color("6a62c8"), top)
		"puffball":
			ball(soup, Vector3(0.0, 3.0, 0.0), Vector3(3.6, 3.2, 3.6), Color("efe6d2"), 20, 11, Color("b9a88a"))
			ball(soup, Vector3(4.2, 1.3, 1.4), Vector3(1.6, 1.4, 1.6), Color("e6dac2"), 14, 8, Color("b9a88a"))
			ball(soup, Vector3(0.0, 6.05, 0.0), Vector3(0.6, 0.25, 0.6), Color("7a664c"), 9, 5)
		"lichen":
			for i: int in 9:
				var angle: float = float(i) * 2.4
				var at: Vector3 = Vector3(cos(angle), 0.0, sin(angle)) * (0.9 + 0.38 * float(i))
				var tall: float = 2.2 + 2.6 * MathNoise.hash01(i, 2, 5)
				MeshUtils.add_lathe(soup, PackedVector2Array([Vector2(0.28, -0.4), Vector2(0.24, tall * 0.6), Vector2(0.95, tall), Vector2(0.8, tall), Vector2(0.0, tall * 0.72)]), 10, Color("7f9a86"), Color("c4d4bd"), at)
		"sundew":
			for i: int in 7:
				var angle: float = TAU * float(i) / 7.0
				var tip: Vector3 = Vector3(cos(angle) * 4.2, 1.6 + 1.3 * float(i % 2), sin(angle) * 4.2)
				MeshUtils.add_tube(soup, PackedVector3Array([Vector3.ZERO, tip * 0.6 + Vector3.UP * 0.4, tip]), PackedFloat32Array([0.2, 0.16, 0.2]), 6, Color("8aa050"), Color("b85a48"))
				ball(soup, tip, Vector3(1.05, 0.3, 1.05), Color("c8503c"), 12, 6)
				for h: int in 7:
					var a: float = TAU * float(h) / 7.0
					var hair: Vector3 = tip + Vector3(cos(a) * 1.3, 0.9, sin(a) * 1.3)
					MeshUtils.add_tube(soup, PackedVector3Array([tip + Vector3(cos(a), 0.3, sin(a)) * 0.6, hair]), PackedFloat32Array([0.05, 0.04]), 4, Color("d0402e"), Color("d0402e"))
					ball(soup, hair, Vector3.ONE * 0.17, Color("ffd9cf"), 6, 4, Color("ff9a86"))
		"moonflower":
			MeshUtils.add_tube(soup, PackedVector3Array([Vector3(0.0, -0.5, 0.0), Vector3(0.5, 4.5, 0.0), Vector3(0.0, 9.0, 0.0)]), PackedFloat32Array([0.32, 0.26, 0.2]), 7, green.darkened(0.3), green)
			for i: int in 4:
				var angle: float = float(i) * 2.4
				MeshUtils.add_leaf(soup, Vector3(0.3, 1.0 + 1.4 * float(i), 0.0), Vector3(cos(angle) * 4.0, 2.4 + 1.5 * float(i), sin(angle) * 4.0), Vector3.UP, 0.7, 0.5, green.darkened(0.2), green)
			var bloom: Node3D = Node3D.new()
			bloom.name = "Bloom"
			bloom.position = Vector3(0.0, 9.0, 0.0)
			parent.add_child(bloom)
			var petals: MeshUtils.Soup = MeshUtils.Soup.new()
			for i: int in 5:
				var angle: float = TAU * float(i) / 5.0
				MeshUtils.add_leaf(petals, Vector3.ZERO, Vector3(cos(angle) * 3.4, 1.0, sin(angle) * 3.4), Vector3.UP, 1.3, 0.5, Color("d9c8f6"), Color("fbf7ff"), 7)
			ball(petals, Vector3(0.0, 0.4, 0.0), Vector3.ONE * 0.5, Color("f0d86a"), 8, 5)
			MeshUtils.add_mesh_instance(bloom, petals.to_mesh(), _body_material, "Petals")
		"ghostcap":
			for i: int in 5:
				var angle: float = float(i) * 2.5
				var foot: Vector3 = Vector3(cos(angle), 0.0, sin(angle)) * (0.4 + 0.55 * float(i))
				var tall: float = 9.0 - 1.3 * float(i)
				MeshUtils.add_tube(soup, PackedVector3Array([foot + Vector3.DOWN * 0.4, foot + Vector3(0.3, tall * 0.5, 0.0), foot + Vector3.UP * tall]), PackedFloat32Array([0.24, 0.18, 0.15]), 7, Color("a8b8c8"), Color("e6f4f4"))
			var bloom: Node3D = Node3D.new()
			bloom.name = "Bloom"
			parent.add_child(bloom)
			var bells: MeshUtils.Soup = MeshUtils.Soup.new()
			for i: int in 5:
				var angle: float = float(i) * 2.5
				var top: Vector3 = Vector3(cos(angle), 0.0, sin(angle)) * (0.4 + 0.55 * float(i)) + Vector3.UP * (9.0 - 1.3 * float(i))
				var wide: float = 1.9 - 0.22 * float(i)
				MeshUtils.add_lathe(bells, PackedVector2Array([Vector2(wide * 0.9, -1.5), Vector2(wide, -1.3), Vector2(wide * 0.72, 0.1), Vector2(wide * 0.3, 0.7), Vector2(0.0, 0.8)]), 14, Color("8ff7e8"), Color("e8fffb"), top)
			MeshUtils.add_mesh_instance(bloom, bells.to_mesh(), _glow_material, "Bells")
		"berryflower":
			MeshUtils.add_tube(soup, PackedVector3Array([Vector3(0.0, -0.5, 0.0), Vector3(0.6, 4.0, 0.0), Vector3(0.0, 8.0, 0.0)]), PackedFloat32Array([0.34, 0.28, 0.22]), 7, Color("8a4f3a"), green)
			for i: int in 5:
				var angle: float = TAU * float(i) / 5.0
				var out: Vector3 = Vector3(cos(angle), 0.0, sin(angle))
				MeshUtils.add_leaf(soup, out * 0.6 + Vector3.UP * 8.0, out * 4.6 + Vector3.UP * 8.7, Vector3.UP, 1.9, 0.4, Color("f3f0e2"), Color.WHITE, 7)
				var low: Vector3 = Vector3(cos(angle + 0.6), 0.0, sin(angle + 0.6))
				MeshUtils.add_leaf(soup, low * 0.5 + Vector3.UP * 7.7, low * 3.2 + Vector3.UP * 7.5, Vector3.UP, 0.6, 0.1, green, green, 4)
			ball(soup, Vector3(0.0, 8.5, 0.0), Vector3(1.1, 0.7, 1.1), Color("f0cf3a"), 12, 6)
		"feather":
			var quill: PackedVector3Array = PackedVector3Array()
			var radii: PackedFloat32Array = PackedFloat32Array()
			for i: int in 9:
				var t: float = float(i) / 8.0
				quill.append(Vector3(0.6 * sin(t * PI), 0.7 + 2.4 * sin(t * PI * 0.9), 11.0 - 22.0 * t))
				radii.append(lerpf(0.34, 0.08, t))
			MeshUtils.add_tube(soup, quill, radii, 7, Color("e9dfc8"), Color("6b5a48"))
			for i: int in 26:
				var t: float = 0.2 + 0.8 * float(i) / 25.0
				var at: Vector3 = quill[mini(int(t * 8.0), 7)].lerp(quill[mini(int(t * 8.0) + 1, 8)], fposmod(t * 8.0, 1.0))
				var reach: float = 3.4 * sin(PI * clampf(t * 0.8 + 0.12, 0.0, 1.0)) + 0.5
				var tone: Color = Color("e8c02e") if t > 0.32 and t < 0.66 else DARK
				for side: float in [-1.0, 1.0]:
					MeshUtils.add_leaf(soup, at, at + Vector3(side * reach, 0.35, -reach * 0.75), Vector3.UP, 0.55, 0.15, tone.lightened(0.1), tone, 3)
	MeshUtils.add_mesh_instance(parent, soup.to_mesh(), _body_material, "Plant")


# --- The far garden --------------------------------------------------------

static func _cricket(soup: MeshUtils.Soup) -> void:
	var brown: Color = Color("6a4428")
	MeshUtils.add_tube(soup, PackedVector3Array([Vector3(0.0, 2.3, 5.4), Vector3(0.0, 2.3, 2.0), Vector3(0.0, 2.4, -1.4), Vector3(0.0, 2.5, -3.0)]), PackedFloat32Array([0.5, 1.25, 1.35, 1.2]), 14, brown.darkened(0.2), brown)
	ball(soup, Vector3(0.0, 2.6, -3.9), Vector3(1.15, 1.2, 1.0), brown.lightened(0.08), 14, 9)
	_eyes(soup, Vector3(0.88, 3.0, -4.3), 0.36)
	_feelers(soup, Vector3(0.35, 3.5, -4.5), 3.4, brown.darkened(0.3))
	for side: float in [-1.0, 1.0]:
		MeshUtils.add_leaf(soup, Vector3(0.5 * side, 3.5, -1.8), Vector3(0.6 * side, 3.1, 4.6), Vector3(side * 0.6, 1.0, 0.0), 0.8, 0.2, Color("8a6236"), Color("b58a50"), 6)
		MeshUtils.add_tube(soup, PackedVector3Array([Vector3(0.9 * side, 2.2, 1.2), Vector3(2.0 * side, 4.1, 3.2), Vector3(2.3 * side, 4.9, 4.8)]), PackedFloat32Array([0.62, 0.75, 0.3]), 9, brown, Color("8f5f36"))
		MeshUtils.add_tube(soup, PackedVector3Array([Vector3(2.3 * side, 4.9, 4.8), Vector3(2.5 * side, 2.4, 4.3), Vector3(2.6 * side, 0.0, 3.4)]), PackedFloat32Array([0.26, 0.2, 0.12]), 6, Color("4a3020"), Color("4a3020"))
		MeshUtils.add_tube(soup, PackedVector3Array([Vector3(0.3 * side, 2.2, 5.2), Vector3(0.9 * side, 2.7, 7.2)]), PackedFloat32Array([0.14, 0.05]), 5, brown, brown)
	# The saddle: a felt pad, stirrup straps and a brass bell.
	ball(soup, Vector3(0.0, 3.55, -0.3), Vector3(1.35, 0.42, 1.7), Color("b8433a"), 14, 6)
	MeshUtils.add_tube(soup, PackedVector3Array([Vector3(-1.0, 3.8, -1.7), Vector3(0.0, 4.2, -1.8), Vector3(1.0, 3.8, -1.7)]), PackedFloat32Array([0.2, 0.26, 0.2]), 6, Color("e0b84a"), Color("e0b84a"))
	ball(soup, Vector3(0.0, 1.6, -3.3), Vector3.ONE * 0.38, Color("f0cd5a"), 9, 6)


static func _fly(soup: MeshUtils.Soup) -> void:
	ball(soup, Vector3(0.0, 1.3, 0.9), Vector3(0.85, 0.8, 1.1), Color("2f6a4a"), 13, 8)
	ball(soup, Vector3(0.0, 1.35, -0.5), Vector3(0.75, 0.75, 0.8), Color("3a4a55"), 12, 7)
	for side: float in [-1.0, 1.0]:
		ball(soup, Vector3(0.42 * side, 1.45, -1.5), Vector3(0.45, 0.5, 0.42), Color("b03a2e"), 11, 7)


static func _goldsnail(soup: MeshUtils.Soup) -> void:
	var skin: Color = Color("ffe08a")
	MeshUtils.add_tube(soup, PackedVector3Array([Vector3(0.0, 0.25, 3.4), Vector3(0.0, 0.5, 1.4), Vector3(0.0, 0.6, -0.8), Vector3(0.0, 1.0, -2.2), Vector3(0.0, 1.6, -2.8)]), PackedFloat32Array([0.15, 0.8, 0.9, 0.7, 0.5]), 12, Color("e0a83a"), skin, 0.75, Vector3.RIGHT)
	for side: float in [-1.0, 1.0]:
		MeshUtils.add_tube(soup, PackedVector3Array([Vector3(0.25 * side, 1.9, -2.9), Vector3(0.5 * side, 3.0, -3.1)]), PackedFloat32Array([0.11, 0.07]), 6, skin, skin)
		ball(soup, Vector3(0.5 * side, 3.1, -3.1), Vector3.ONE * 0.18, Color("5a3a10"), 7, 5, Color("5a3a10"))
	_snail_shell(soup, Vector3(0.0, 2.2, 0.6), 0.9, Color("d08a1a"), Color("fff0a0"))


static func _antlion(soup: MeshUtils.Soup) -> void:
	var dust: Color = Color("a88f68")
	ball(soup, Vector3(0.0, 0.1, 1.2), Vector3(1.9, 1.1, 2.3), dust, 16, 9)
	ball(soup, Vector3(0.0, 0.9, -1.2), Vector3(1.05, 0.6, 1.0), dust.darkened(0.15), 12, 7)
	_eyes(soup, Vector3(0.75, 1.2, -1.8), 0.17)
	for side: float in [-1.0, 1.0]:
		MeshUtils.add_tube(soup, PackedVector3Array([Vector3(0.5 * side, 0.95, -1.9), Vector3(1.6 * side, 1.7, -3.0), Vector3(1.5 * side, 2.3, -4.1), Vector3(0.5 * side, 2.6, -4.8)]), PackedFloat32Array([0.32, 0.28, 0.2, 0.05]), 7, Color("6a4a2a"), Color("2e2018"))
		for tooth: int in 2:
			var root: Vector3 = Vector3(1.55 * side, 1.8 + 0.4 * float(tooth), -3.2 - 0.6 * float(tooth))
			MeshUtils.add_tube(soup, PackedVector3Array([root, root + Vector3(-0.6 * side, 0.2, -0.1)]), PackedFloat32Array([0.12, 0.03]), 5, Color("2e2018"), Color("2e2018"))
	for i: int in 10:
		var angle: float = TAU * float(i) / 10.0
		var out: Vector3 = Vector3(cos(angle), 0.0, sin(angle))
		MeshUtils.add_tube(soup, PackedVector3Array([out * 1.5 + Vector3(0.0, 0.7, 1.2), out * 2.5 + Vector3(0.0, 1.3, 1.2)]), PackedFloat32Array([0.07, 0.03]), 4, Color("5a4630"), Color("5a4630"))


static func _earwig(soup: MeshUtils.Soup) -> void:
	var red: Color = Color("7a3a1e")
	for i: int in 6:
		ball(soup, Vector3(0.0, 0.95, 0.3 + 0.62 * float(i)), Vector3(0.72 + 0.06 * sin(float(i)), 0.5, 0.5), red if i % 2 == 0 else red.lightened(0.1), 12, 7)
	ball(soup, Vector3(0.0, 1.1, -0.5), Vector3(0.8, 0.5, 0.85), Color("a8642e"), 13, 7)
	ball(soup, Vector3(0.0, 1.0, -1.6), Vector3(0.6, 0.42, 0.6), red, 11, 7)
	_eyes(soup, Vector3(0.45, 1.15, -1.85), 0.14)
	_feelers(soup, Vector3(0.2, 1.2, -2.0), 1.5, Color("a8642e"))
	for side: float in [-1.0, 1.0]:
		MeshUtils.add_tube(soup, PackedVector3Array([Vector3(0.3 * side, 0.95, 3.6), Vector3(0.85 * side, 1.0, 4.4), Vector3(0.7 * side, 1.05, 5.3), Vector3(0.1 * side, 1.1, 5.7)]), PackedFloat32Array([0.2, 0.18, 0.13, 0.04]), 7, Color("a8642e"), Color("4a2412"))


static func _shieldbug(soup: MeshUtils.Soup) -> void:
	var green: Color = Color("5fa03a")
	ball(soup, Vector3(0.0, 0.95, 0.5), Vector3(1.55, 0.6, 1.9), green, 6, 9)
	ball(soup, Vector3(0.0, 1.05, -0.9), Vector3(1.75, 0.5, 0.8), green.lightened(0.12), 6, 8)
	ball(soup, Vector3(0.0, 1.35, 0.9), Vector3(0.75, 0.3, 1.2), Color("8a5a32"), 5, 6)
	ball(soup, Vector3(0.0, 1.0, -1.85), Vector3(0.5, 0.36, 0.45), green, 10, 6)
	_eyes(soup, Vector3(0.42, 1.1, -1.95), 0.13)
	_feelers(soup, Vector3(0.18, 1.15, -2.1), 1.1, Color("3a5a22"))


static func _weevil(soup: MeshUtils.Soup) -> void:
	var dust: Color = Color("9a8f7a")
	ball(soup, Vector3(0.0, 1.3, 0.8), Vector3(1.15, 1.1, 1.5), dust, 15, 9)
	for i: int in 8:
		var angle: float = float(i) * 2.4
		ball(soup, Vector3(0.85 * sin(angle), 1.9 + 0.35 * cos(angle), 0.5 + 0.22 * float(i) - 0.5), Vector3.ONE * 0.2, Color("d8b85a"), 6, 4)
	ball(soup, Vector3(0.0, 1.2, -0.9), Vector3(0.75, 0.75, 0.75), dust.darkened(0.12), 12, 7)
	MeshUtils.add_tube(soup, PackedVector3Array([Vector3(0.0, 1.35, -1.4), Vector3(0.0, 1.2, -2.4), Vector3(0.0, 0.6, -3.2)]), PackedFloat32Array([0.36, 0.2, 0.24]), 8, dust.darkened(0.2), Color("3a3028"))
	_eyes(soup, Vector3(0.34, 1.55, -1.65), 0.17)
	for side: float in [-1.0, 1.0]:
		MeshUtils.add_tube(soup, PackedVector3Array([Vector3(0.15 * side, 1.1, -2.5), Vector3(0.9 * side, 1.6, -2.7), Vector3(1.1 * side, 1.1, -3.3)]), PackedFloat32Array([0.06, 0.05, 0.1]), 5, Color("3a3028"), Color("3a3028"))


static func _sexton(soup: MeshUtils.Soup) -> void:
	ball(soup, Vector3(0.0, 1.1, 0.7), Vector3(1.15, 0.8, 1.7), Color("1d1a1a"), 16, 9)
	for z: float in [0.1, 1.4]:
		for side: float in [-1.0, 1.0]:
			ball(soup, Vector3(0.5 * side, 1.5, z), Vector3(0.62, 0.42, 0.34), Color("e8762a"), 10, 6)
	ball(soup, Vector3(0.0, 1.05, -1.2), Vector3(1.0, 0.65, 0.75), Color("26221f"), 13, 8)
	ball(soup, Vector3(0.0, 0.95, -2.1), Vector3(0.62, 0.5, 0.55), Color("1d1a1a"), 11, 7)
	_eyes(soup, Vector3(0.46, 1.1, -2.35), 0.16)
	for side: float in [-1.0, 1.0]:
		MeshUtils.add_tube(soup, PackedVector3Array([Vector3(0.25 * side, 1.2, -2.4), Vector3(0.6 * side, 1.7, -3.2)]), PackedFloat32Array([0.06, 0.05]), 5, DARK, DARK)
		ball(soup, Vector3(0.62 * side, 1.75, -3.3), Vector3.ONE * 0.2, Color("e8762a"), 7, 5)


static func _honeybee(soup: MeshUtils.Soup) -> void:
	for i: int in 5:
		ball(soup, Vector3(0.0, 1.35 - 0.05 * float(i), 0.5 + 0.5 * float(i)), Vector3(0.78, 0.72, 0.42) * (1.0 - 0.1 * float(i)), Color("d8942a") if i % 2 == 0 else Color("4a2f1a"), 12, 7)
	ball(soup, Vector3(0.0, 1.45, -0.5), Vector3(0.82, 0.8, 0.85), Color("b98a4a"), 13, 8)
	ball(soup, Vector3(0.0, 1.3, -1.6), Vector3(0.6, 0.6, 0.42), Color("3a2a1c"), 11, 7)
	_eyes(soup, Vector3(0.48, 1.4, -1.75), 0.2)
	_feelers(soup, Vector3(0.2, 1.75, -1.9), 0.7, DARK)
	for side: float in [-1.0, 1.0]:
		ball(soup, Vector3(0.95 * side, 0.6, 0.7), Vector3.ONE * 0.34, Color("f5c63a"), 8, 5)


static func _hawkmoth(soup: MeshUtils.Soup) -> void:
	var olive: Color = Color("8f8a4a")
	var pink: Color = Color("e08a9a")
	ball(soup, Vector3(0.0, 1.8, -0.5), Vector3(0.95, 0.9, 1.2), olive, 14, 8)
	for i: int in 6:
		ball(soup, Vector3(0.0, 1.65, 0.6 + 0.55 * float(i)), Vector3.ONE * (0.8 - 0.11 * float(i)), pink if i % 2 == 0 else olive, 12, 7)
	ball(soup, Vector3(0.0, 1.8, -1.8), Vector3(0.6, 0.58, 0.5), pink, 11, 7)
	_eyes(soup, Vector3(0.44, 1.95, -2.05), 0.2)
	_feelers(soup, Vector3(0.22, 2.2, -2.0), 1.3, Color("f5ead0"))


# --- Things the beetle wears ------------------------------------------------

## Fits something to wear onto the beetle's body. Friends' gifts are their own
## belongings, measured and scaled to size.
static func add_wearable(id: String, parent: Node3D) -> void:
	var hat: Dictionary = FriendData.get_hat(id)
	if hat.is_empty():
		return
	var loose: Node3D = Node3D.new()
	loose.name = "Wearable"
	if QuestData.get_npc(id).is_empty() or id == "bramble":
		var soup: MeshUtils.Soup = MeshUtils.Soup.new()
		_hat(soup, id)
		_materials()
		MeshUtils.add_mesh_instance(loose, soup.to_mesh(), _body_material, "Accessory")
	else:
		add_accessory(id, loose, QuestData.get_npc(id)["accent"], true)
	var part: MeshInstance3D = loose.get_node(^"Accessory") as MeshInstance3D
	var box: AABB = part.get_aabb()
	var size: float = float(hat["wide"]) / maxf(box.size.x, 0.05)
	part.scale = Vector3.ONE * size
	var middle: Vector3 = box.get_center() * size
	match str(hat["at"]):
		"head":
			part.position = Vector3(0.0, 0.33, -1.26) - Vector3(middle.x, box.position.y * size, middle.z)
		"neck":
			part.position = Vector3(0.0, 0.2, -1.62) - middle if id in ["bramble", "cinder"] else Vector3(0.0, 0.10 + float(hat.get("lift", 0.0)), -1.08) - middle
		"back":
			part.position = Vector3(0.0, 0.70 - float(hat.get("drop", 0.0)), 0.55) - Vector3(middle.x, box.position.y * size, middle.z)
	parent.add_child(loose)


static func _hat(soup: MeshUtils.Soup, id: String) -> void:
	match id:
		"acorn":
			MeshUtils.add_lathe(soup, PackedVector2Array([Vector2(1.0, 0.0), Vector2(1.08, 0.12), Vector2(0.95, 0.5), Vector2(0.5, 0.85), Vector2(0.12, 0.95), Vector2(0.1, 1.35), Vector2(0.0, 1.38)]), 16, Color("7a5230"), Color("a87a48"))
		"bonnet":
			for i: int in 12:
				var angle: float = TAU * float(i) / 12.0
				var out: Vector3 = Vector3(cos(angle), 0.0, sin(angle))
				MeshUtils.add_leaf(soup, out * 0.4 + Vector3.UP * 0.25, out * 1.5 + Vector3.UP * (0.12 if i % 2 == 0 else 0.3), Vector3.UP, 0.38, 0.15, Color("f4eede"), Color.WHITE, 6)
			ball(soup, Vector3(0.0, 0.32, 0.0), Vector3(0.62, 0.42, 0.62), Color("f5c63a"), 14, 8, Color("d8962a"))
		"button_cap":
			MeshUtils.add_lathe(soup, PackedVector2Array([Vector2(0.75, 0.0), Vector2(1.1, 0.2), Vector2(1.12, 0.42), Vector2(0.6, 0.62), Vector2(0.0, 0.62)]), 18, Color("8a2f4a"), Color("c04a68"))
			ball(soup, Vector3(0.0, 0.7, 0.0), Vector3(0.2, 0.16, 0.2), Color("ffe3a8"), 8, 5)
		"toadstool":
			MeshUtils.add_lathe(soup, PackedVector2Array([Vector2(0.45, 0.0), Vector2(0.4, 0.3), Vector2(1.3, 0.25), Vector2(1.35, 0.42), Vector2(0.95, 0.95), Vector2(0.4, 1.2), Vector2(0.0, 1.25)]), 18, Color("b02a20"), Color("e04a34"))
			for i: int in 7:
				var angle: float = TAU * float(i) / 6.0
				var r: float = 0.92 if i < 6 else 0.0
				ball(soup, Vector3(cos(angle) * r, 0.92 if i < 6 else 1.24, sin(angle) * r), Vector3(0.2, 0.13, 0.2), Color("fff6e4"), 8, 5)
		"sprout":
			MeshUtils.add_tube(soup, PackedVector3Array([Vector3.ZERO, Vector3(0.0, 0.9, 0.0)]), PackedFloat32Array([0.12, 0.08]), 6, Color("5f9a3a"), Color("7fb84a"))
			for side: float in [-1.0, 1.0]:
				MeshUtils.add_leaf(soup, Vector3(0.0, 0.85, 0.0), Vector3(1.25 * side, 1.45, 0.0), Vector3.UP, 0.42, 0.15, Color("5f9a3a"), Color("b4e86a"), 5)
		"leafcrown":
			for i: int in 9:
				var angle: float = TAU * float(i) / 9.0
				var out: Vector3 = Vector3(cos(angle), 0.0, sin(angle))
				MeshUtils.add_leaf(soup, out * 0.85, out * 1.35 + Vector3.UP * 1.0, out, 0.36, 0.2, Color("4f8f30"), Color("c8f078") if i % 3 > 0 else Color("ffd257"), 5)
				ball(soup, out * 0.9 + Vector3.UP * 0.1, Vector3.ONE * 0.2, [Color("d8402e"), Color("ffd257"), Color("f4efe2")][i % 3], 6, 4)
		"crown":
			MeshUtils.add_tube(soup, PackedVector3Array([Vector3.ZERO, Vector3(0.0, 0.42, 0.0)]), PackedFloat32Array([0.9, 0.95]), 14, Color("e0a82a"), Color("f8d860"))
			for i: int in 7:
				var angle: float = TAU * float(i) / 7.0
				var out: Vector3 = Vector3(cos(angle), 0.0, sin(angle)) * 0.92
				MeshUtils.add_leaf(soup, out + Vector3.UP * 0.35, out * 1.06 + Vector3.UP * 1.05, out, 0.34, 0.1, Color("f8d860"), Color("ffe890"), 4)
				ball(soup, out * 1.06 + Vector3.UP * 1.08, Vector3.ONE * 0.12, [Color("e0503a"), Color("4f9ae0"), Color("62b85a")][i % 3], 7, 5)
		"bramble":
			for side: float in [-1.0, 1.0]:
				ring(soup, Vector3(side * 0.5, 0.0, 0.0), 0.42, 0.07, Color("d8a83a"))
			MeshUtils.add_tube(soup, PackedVector3Array([Vector3(-0.1, 0.06, 0.0), Vector3(0.1, 0.06, 0.0)]), PackedFloat32Array([0.06, 0.06]), 5, Color("d8a83a"), Color("d8a83a"))

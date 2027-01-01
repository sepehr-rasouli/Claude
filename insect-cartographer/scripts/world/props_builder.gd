class_name PropsBuilder
extends Node3D
## Hero scenery for the seven landmarks, scattered small props, and the garden
## giants on the horizon. Solid pieces collide with exactly what is drawn.

const CAP_RADIUS: float = 14.0
const CAP_HEIGHT: float = 6.2
const SPIRE_HEIGHT: float = 44.0
const ARCH_SPAN: float = 17.0
const ARCH_HEIGHT: float = 19.0
const ARCH_SEGMENTS: int = 11

## Where each beacon should float, by landmark id, filled in as props are built.
var beacon_points: Dictionary[String, Vector3] = {}

var _dewdrops: Array[DewdropNode] = []
var _matte: StandardMaterial3D
var _stone: StandardMaterial3D
var _brass: StandardMaterial3D
var _foliage: Material
var _pebbles: ChunkedScatter
var _last_focus: Vector2 = Vector2.ZERO


func _init() -> void:
	_matte = MeshUtils.vertex_color_material(0.88)
	_stone = MeshUtils.vertex_color_material(0.7)
	_brass = MeshUtils.vertex_color_material(0.35, 0.65)
	_foliage = MeshUtils.shader_material("res://shaders/foliage_translucent.gdshader", MeshUtils.vertex_color_material(0.7, 0.0, true))


func get_dewdrops() -> Array[DewdropNode]:
	return _dewdrops


func apply_settings(quality: int, reduced_motion: bool) -> void:
	for drop: DewdropNode in _dewdrops:
		drop.set_reduced_motion(reduced_motion)
	if _pebbles != null:
		_pebbles.density = float(GameConfig.get_quality_params(quality)["pebbles"]) / float(GameConfig.get_quality_params(GameConfig.QualityTier.HIGH)["pebbles"])
		focus(_last_focus, true)


## Thins far pebbles. Called a few times a second with the camera position.
func focus(at: Vector2, now: bool = false) -> void:
	_pebbles.focus(at, now or at.distance_to(_last_focus) > GrassField.FAR_JUMP)
	_last_focus = at


func build_moss_camp(origin: Vector3) -> Node3D:
	var root: Node3D = _root("MossCamp", origin)
	var moss: MeshUtils.Soup = MeshUtils.Soup.new()
	for i: int in 9:
		var angle: float = TAU * float(i) / 9.0 + 0.3
		if i == 2 or i == 3:
			continue
		var r: float = 7.6 + 1.2 * MathNoise.hash01(i, 1, 5)
		var size: float = 1.5 + 1.3 * MathNoise.hash01(i, 2, 5)
		MeshUtils.add_rock(moss, Vector3(cos(angle) * r, size * 0.12, sin(angle) * r), Vector3(size * 1.35, size * 0.8, size * 1.25), 60 + i, Color("6d9440").lerp(Color("4a7236"), MathNoise.hash01(i, 3, 5)), 11, 6)
	MeshUtils.add_solid(root, moss.to_mesh(), _matte, "MossCushions", GameConfig.SurfaceType.DAMP_MOSS)
	# A dry leaf propped on a twig makes the tent.
	var tent: MeshUtils.Soup = MeshUtils.Soup.new()
	MeshUtils.add_leaf(tent, Vector3(-7.0, 0.0, 2.6), Vector3(3.4, 6.2, -5.6), Vector3(0.5, 1.0, 0.8), 3.7, 1.5, Color("9a6234"), Color("d49a4c"), 9)
	var leaf: MeshInstance3D = MeshUtils.add_mesh_instance(root, tent.to_mesh(), _foliage, "LeafTent")
	leaf.position.y = 0.1
	var twigs: MeshUtils.Soup = MeshUtils.Soup.new()
	MeshUtils.add_tube(twigs, PackedVector3Array([Vector3(1.6, -0.5, -4.5), Vector3(1.9, 3.0, -4.3), Vector3(1.7, 6.6, -4.4)]), PackedFloat32Array([0.32, 0.26, 0.2]), 7, Color("5b4330"), Color("7d5f42"))
	MeshUtils.add_tube(twigs, PackedVector3Array([Vector3(2.0, 0.3, 4.6), Vector3(6.2, 0.55, 3.0)]), PackedFloat32Array([0.55, 0.45]), 8, Color("6a4d35"), Color("8a6a49"))
	MeshUtils.add_solid(root, twigs.to_mesh(), _matte, "Twigs", GameConfig.SurfaceType.DRY_WOOD)
	var acorn: MeshUtils.Soup = MeshUtils.Soup.new()
	MeshUtils.add_lathe(acorn, PackedVector2Array([Vector2(1.5, -0.3), Vector2(1.95, 0.7), Vector2(1.75, 1.35), Vector2(0.0, 1.5)]), 14, Color("6d4e30"), Color("a07a4c"))
	MeshUtils.add_solid(root, acorn.to_mesh(), _matte, "AcornStool", GameConfig.SurfaceType.DRY_WOOD, Transform3D(Basis.IDENTITY, Vector3(-2.4, 0.0, 5.2)))
	beacon_points["moss_home"] = origin + Vector3(0.0, 4.6, 0.0)
	return root


func build_bottle_cap(origin: Vector3, ramp_base: Vector3) -> Node3D:
	var root: Node3D = _root("BottleCap", origin)
	var paint: Material = MeshUtils.shader_material("res://shaders/enamel_brass.gdshader", _brass)
	var crown: MeshUtils.Soup = MeshUtils.Soup.new()
	MeshUtils.add_lathe(crown, PackedVector2Array([Vector2(CAP_RADIUS - 1.2, CAP_HEIGHT - 0.5), Vector2(CAP_RADIUS - 2.4, CAP_HEIGHT), Vector2(7.0, CAP_HEIGHT + 0.35), Vector2(0.0, CAP_HEIGHT + 0.5)]), 40, Color.WHITE, Color.WHITE)
	MeshUtils.add_solid(root, crown.to_mesh(), paint, "Crown", GameConfig.SurfaceType.PAINTED_ENAMEL)
	# Twenty flutes: the skirt radius swells between teeth and pinches at them.
	var skirt: MeshUtils.Soup = MeshUtils.Soup.new()
	var segments: int = 80
	var levels: Array[Vector2] = [Vector2(1.0, -0.4), Vector2(0.75, 1.6), Vector2(0.3, 3.8), Vector2(0.0, CAP_HEIGHT - 0.5)]
	for i: int in levels.size() - 1:
		for s: int in segments:
			var a0: float = TAU * float(s) / float(segments)
			var a1: float = TAU * float(s + 1) / float(segments)
			var a: Vector3 = _skirt_point(a0, levels[i])
			var b: Vector3 = _skirt_point(a1, levels[i])
			var c: Vector3 = _skirt_point(a1, levels[i + 1])
			var d: Vector3 = _skirt_point(a0, levels[i + 1])
			skirt.quad(a, b, c, d, Color(0.25 if i == 2 else 0.0, 0.0, 0.0))
	MeshUtils.add_solid(root, skirt.to_mesh(), paint, "Skirt", GameConfig.SurfaceType.RUSTED_IRON)
	var toward: Vector3 = (ramp_base - origin) * Vector3(1.0, 0.0, 1.0)
	var top: Vector3 = origin + toward.normalized() * (CAP_RADIUS - 1.6) + Vector3.UP * (CAP_HEIGHT - 0.25)
	_build_plank("BarkRamp", ramp_base + Vector3.DOWN * 0.5, top, 5.4)
	beacon_points["bottle_cap_ridge"] = origin + Vector3(0.0, CAP_HEIGHT + 4.4, 0.0)
	return root


static func _skirt_point(angle: float, level: Vector2) -> Vector3:
	var flute: float = 0.5 + 0.5 * cos(angle * 20.0)
	var r: float = CAP_RADIUS - 1.2 + level.x * (0.9 + 1.5 * flute)
	return Vector3(cos(angle) * r, level.y, sin(angle) * r)


func build_dew_cistern(origin: Vector3) -> Node3D:
	var root: Node3D = _root("DewCistern", origin)
	var radius: float = 10.0
	var stones: MeshUtils.Soup = MeshUtils.Soup.new()
	for i: int in 15:
		var angle: float = TAU * float(i) / 15.0
		var size: float = 2.3 + 0.9 * MathNoise.hash01(i, 4, 9)
		MeshUtils.add_rock(stones, Vector3(cos(angle) * (radius + 1.4), 0.3, sin(angle) * (radius + 1.4)), Vector3(size, size * 0.72, size * 0.95), 80 + i, Color("a39a86").lerp(Color("7d8278"), MathNoise.hash01(i, 5, 9)), 10, 6)
	MeshUtils.add_solid(root, stones.to_mesh(), _stone, "StoneRim", GameConfig.SurfaceType.TERRACOTTA)
	var water: MeshUtils.Soup = MeshUtils.Soup.new()
	var rows: PackedVector2Array = PackedVector2Array()
	for i: int in 9:
		rows.append(Vector2(radius * (1.0 - float(i) / 8.0), 0.0))
	MeshUtils.add_lathe(water, rows, 36, Color.WHITE, Color.WHITE)
	var clear: StandardMaterial3D = StandardMaterial3D.new()
	clear.albedo_color = Color(0.35, 0.65, 0.68, 0.7)
	clear.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	clear.roughness = 0.05
	var surface: MeshInstance3D = MeshUtils.add_mesh_instance(root, water.to_mesh(), MeshUtils.shader_material("res://shaders/water_meniscus.gdshader", clear), "Meniscus", Transform3D(Basis.IDENTITY, Vector3(0.0, 0.85, 0.0)))
	surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var reeds: MeshUtils.Soup = MeshUtils.Soup.new()
	for i: int in 5:
		var angle: float = 2.3 + 0.34 * float(i)
		var foot: Vector3 = Vector3(cos(angle), 0.0, sin(angle)) * (radius + 4.2 + float(i % 2) * 1.3)
		var tall: float = 21.0 + 7.0 * MathNoise.hash01(i, 6, 9)
		var sway: Vector3 = Vector3(sin(angle * 5.0), 0.0, cos(angle * 3.0)) * 1.6
		MeshUtils.add_tube(reeds, PackedVector3Array([foot + Vector3.DOWN, foot + sway * 0.4 + Vector3.UP * tall * 0.5, foot + sway + Vector3.UP * tall]), PackedFloat32Array([0.55, 0.45, 0.36]), 8, Color("6f8a45"), Color("8fa257"))
		MeshUtils.add_tube(reeds, PackedVector3Array([foot + sway + Vector3.UP * (tall - 0.3), foot + sway + Vector3.UP * (tall + 0.5), foot + sway + Vector3.UP * (tall + 5.0), foot + sway + Vector3.UP * (tall + 5.8)]), PackedFloat32Array([0.4, 1.1, 1.1, 0.3]), 10, Color("6a4326"), Color("845531"))
	MeshUtils.add_solid(root, reeds.to_mesh(), _matte, "Cattails", GameConfig.SurfaceType.WET_GRASS)
	var basin: DewdropNode = _add_dew(root, Vector3(0.0, -4.6, 0.0), 7.6, 0.7, false)
	basin.set_bead_visible(false)
	for i: int in 3:
		var angle: float = 0.4 + 2.1 * float(i)
		_add_dew(root, Vector3(cos(angle) * (radius + 5.2), 1.5, sin(angle) * (radius + 5.2)), 1.7 + 0.3 * float(i), 0.6, true)
	beacon_points["dew_basin"] = origin + Vector3(0.0, 5.4, 0.0)
	return root


func build_thistle_spire(origin: Vector3) -> Node3D:
	var root: Node3D = _root("ThistleSpire", origin)
	var stem: MeshUtils.Soup = MeshUtils.Soup.new()
	var points: PackedVector3Array = PackedVector3Array()
	var radii: PackedFloat32Array = PackedFloat32Array()
	for i: int in 13:
		var t: float = float(i) / 12.0
		points.append(Vector3(sin(t * 2.6) * 1.5, -1.0 + t * (SPIRE_HEIGHT + 1.0), sin(t * 1.9) * -1.2))
		radii.append(lerpf(2.5, 1.5, t))
	MeshUtils.add_tube(stem, points, radii, 12, Color("55703a"), Color("7f9a5a"))
	MeshUtils.add_solid(root, stem.to_mesh(), _matte, "Stem", GameConfig.SurfaceType.WET_GRASS)
	var leaves: MeshUtils.Soup = MeshUtils.Soup.new()
	for i: int in 22:
		var t: float = 0.05 + 0.82 * float(i) / 21.0
		var at: Vector3 = points[0].lerp(points[12], t)
		at.x = sin(t * 2.6) * 1.5
		at.z = sin(t * 1.9) * -1.2
		var angle: float = float(i) * 2.399
		var out: Vector3 = Vector3(cos(angle), 0.0, sin(angle))
		var reach: float = lerpf(10.5, 4.0, t)
		MeshUtils.add_leaf(leaves, at + out * 1.2, at + out * reach + Vector3.UP * reach * 0.42, Vector3.UP, reach * 0.15, reach * 0.12, Color("4d6b38"), Color("9db36c"), 6)
	MeshUtils.add_mesh_instance(root, leaves.to_mesh(), _foliage, "Bracts")
	var head: Vector3 = points[12]
	var bulb: MeshUtils.Soup = MeshUtils.Soup.new()
	MeshUtils.add_lathe(bulb, PackedVector2Array([Vector2(0.0, -1.0), Vector2(1.6, -0.6), Vector2(4.2, 1.4), Vector2(5.0, 3.4), Vector2(4.6, 5.2)]), 20, Color("5c7a42"), Color("7a6a86"), head)
	MeshUtils.add_solid(root, bulb.to_mesh(), _matte, "Bulb", GameConfig.SurfaceType.WET_GRASS)
	var pad: MeshUtils.Soup = MeshUtils.Soup.new()
	MeshUtils.add_lathe(pad, PackedVector2Array([Vector2(4.6, 5.2), Vector2(5.5, 6.0), Vector2(5.1, 6.8), Vector2(0.0, 7.1)]), 24, Color("7c5a9c"), Color("a97fd0"), head)
	MeshUtils.add_solid(root, pad.to_mesh(), _matte, "SummitPad", GameConfig.SurfaceType.DAMP_MOSS)
	var spikes: MeshUtils.Soup = MeshUtils.Soup.new()
	for i: int in 40:
		var angle: float = TAU * float(i) / 40.0
		var out: Vector3 = Vector3(cos(angle), 0.0, sin(angle))
		var flare: float = 3.4 + 1.6 * MathNoise.hash01(i, 7, 3)
		MeshUtils.add_leaf(spikes, head + out * 4.9 + Vector3.UP * 6.0, head + out * (6.2 + flare * 0.7) + Vector3.UP * (6.6 + flare), Vector3.UP, 0.34, 0.4, Color("8d5fc0"), Color("d9b3f0"), 4)
		MeshUtils.add_leaf(spikes, head + out * 3.6 + Vector3.UP * 0.8, head + out * 6.4 + Vector3.UP * (0.4 + flare * 0.5), Vector3.UP, 0.4, -0.4, Color("5c7a42"), Color("b7c58a"), 4)
	MeshUtils.add_mesh_instance(root, spikes.to_mesh(), _foliage, "Petals")
	beacon_points["thistle_top"] = origin + head + Vector3(0.0, 11.4, 0.0)
	return root


func build_bark_arch(origin: Vector3) -> Node3D:
	var root: Node3D = _root("BarkArch", origin)
	root.rotation.y = 0.5
	for i: int in ARCH_SEGMENTS:
		var soup: MeshUtils.Soup = MeshUtils.Soup.new()
		var points: PackedVector3Array = PackedVector3Array()
		var radii: PackedFloat32Array = PackedFloat32Array()
		for s: int in 4:
			var t: float = (float(i) + float(s) / 3.0) / float(ARCH_SEGMENTS)
			points.append(_arch_point(t))
			radii.append(4.6 + 0.5 * sin(t * 23.0) + 0.9 * absf(t - 0.5) * 2.0)
		var shade: Color = Color("7a5a3f").lerp(Color("5f4632"), MathNoise.hash01(i, 8, 2))
		MeshUtils.add_tube(soup, points, radii, 12, shade, shade.lightened(0.06), 0.30, Vector3.BACK)
		MeshUtils.add_solid(root, soup.to_mesh(), _matte, "ArchSegment%d" % i, GameConfig.SurfaceType.DRY_WOOD)
	var ridges: MeshUtils.Soup = MeshUtils.Soup.new()
	for i: int in 7:
		var offset: float = -3.6 + 1.2 * float(i)
		var line: PackedVector3Array = PackedVector3Array()
		var widths: PackedFloat32Array = PackedFloat32Array()
		for s: int in 17:
			var t: float = float(s) / 16.0
			var out: Vector3 = _arch_normal(t)
			line.append(_arch_point(t) + out * (1.28 * sqrt(maxf(1.0 - offset * offset / 23.0, 0.1))) + Vector3.BACK * (offset + 0.3 * sin(t * 17.0 + float(i))))
			widths.append(0.14 + 0.24 * MathNoise.hash01(s, i, 4))
		MeshUtils.add_tube(ridges, line, widths, 5, Color("4e3a2a"), Color("8c6b4c"))
	MeshUtils.add_mesh_instance(root, ridges.to_mesh(), _matte, "BarkRidges")
	var shelves: MeshUtils.Soup = MeshUtils.Soup.new()
	for i: int in 5:
		var t: float = 0.10 + 0.055 * float(i)
		var side: float = 1.0 if i % 2 == 0 else -1.0
		var at: Vector3 = _arch_point(t) + Vector3.BACK * side * 4.6
		var size: float = 2.9 - 0.3 * float(i)
		MeshUtils.add_lathe(shelves, PackedVector2Array([Vector2(0.0, -0.7), Vector2(size * 0.7, -0.35), Vector2(size, 0.0), Vector2(size * 0.92, 0.35), Vector2(0.0, 0.6)]), 14, Color("e8cfa0"), Color("c97b3e"), at)
	MeshUtils.add_solid(root, shelves.to_mesh(), _matte, "ShelfFungus", GameConfig.SurfaceType.DAMP_MOSS)
	var apex: Vector3 = _arch_point(0.5) + Vector3.DOWN * 5.0
	beacon_points["bark_overhang"] = root.transform * apex
	return root


static func _arch_point(t: float) -> Vector3:
	var angle: float = PI * (1.0 - t)
	return Vector3(cos(angle) * ARCH_SPAN, -1.2 + sin(angle) * (ARCH_HEIGHT + 1.2), 0.0)


static func _arch_normal(t: float) -> Vector3:
	var along: Vector3 = (_arch_point(t + 0.01) - _arch_point(t - 0.01)).normalized()
	return Vector3(-along.y, along.x, 0.0)


## Returns the two silk anchor points on top of the posts.
func build_silk_wayposts(foot_a: Vector3, foot_b: Vector3) -> Array[Vector3]:
	var root: Node3D = _root("SilkWayposts", Vector3.ZERO)
	var tops: Array[Vector3] = []
	var index: int = 0
	for foot: Vector3 in [foot_a, foot_b]:
		var tall: float = LandmarkData.SILK_POST_HEIGHT
		var post: MeshUtils.Soup = MeshUtils.Soup.new()
		var tilt: Vector3 = Vector3(0.5, 0.0, -0.3) * (1.0 if index == 0 else -1.0)
		var top: Vector3 = foot + tilt + Vector3.UP * tall
		MeshUtils.add_tube(post, PackedVector3Array([foot + Vector3.DOWN, foot + tilt * 0.3 + Vector3.UP * tall * 0.5, top]), PackedFloat32Array([1.9, 1.6, 1.75]), 12, Color("6b5038"), Color("a5825a"))
		MeshUtils.add_solid(root, post.to_mesh(), _matte, "SilkPost_%s" % ("A" if index == 0 else "B"), GameConfig.SurfaceType.DRY_WOOD)
		var rings: MeshUtils.Soup = MeshUtils.Soup.new()
		for i: int in 2:
			var at: Vector3 = foot.lerp(top, 0.80 + 0.11 * float(i))
			MeshUtils.add_lathe(rings, PackedVector2Array([Vector2(1.6, -0.36), Vector2(2.0, -0.26), Vector2(2.0, 0.26), Vector2(1.6, 0.36)]), 18, Color("c69338"), Color("e4bb62"), at)
		MeshUtils.add_mesh_instance(root, rings.to_mesh(), _brass, "Rings%d" % index)
		tops.append(top + Vector3.UP * 0.45)
		index += 1
	beacon_points["silk_waypost"] = (tops[0] + tops[1]) * 0.5 + Vector3.UP * 5.0
	return tops


func build_curio_shrine(origin: Vector3) -> Node3D:
	var root: Node3D = _root("CurioShrine", origin)
	var plinth: MeshUtils.Soup = MeshUtils.Soup.new()
	MeshUtils.add_lathe(plinth, PackedVector2Array([Vector2(6.4, -0.8), Vector2(6.0, 0.8), Vector2(5.4, 1.2), Vector2(0.0, 1.35)]), 9, Color("8b8576"), Color("b8af9a"))
	MeshUtils.add_solid(root, plinth.to_mesh(), _stone, "Plinth", GameConfig.SurfaceType.TERRACOTTA)
	# One wing case, standing like a door: a slice of an ellipsoid shell.
	var shell: MeshUtils.Soup = MeshUtils.Soup.new()
	var rows: int = 14
	var cols: int = 9
	for r: int in rows:
		for c: int in cols:
			var a: Vector3 = _wing_point(r, c, rows, cols)
			var b: Vector3 = _wing_point(r, c + 1, rows, cols)
			var d: Vector3 = _wing_point(r + 1, c, rows, cols)
			var e: Vector3 = _wing_point(r + 1, c + 1, rows, cols)
			var na: Vector3 = _wing_normal(a)
			var nb: Vector3 = _wing_normal(b)
			var nd: Vector3 = _wing_normal(d)
			var ne: Vector3 = _wing_normal(e)
			shell.tri_smooth(a, b, e, na, nb, ne, Color.WHITE, Color.WHITE, Color.WHITE)
			shell.tri_smooth(a, e, d, na, ne, nd, Color.WHITE, Color.WHITE, Color.WHITE)
	var amber: Material = MeshUtils.shader_material("res://shaders/beetle_shell.gdshader", MeshUtils.vertex_color_material(0.2, 0.3, true))
	if amber is ShaderMaterial:
		(amber as ShaderMaterial).set_shader_parameter(&"color_a", Color("b5531a"))
		(amber as ShaderMaterial).set_shader_parameter(&"color_b", Color("f0a03a"))
		(amber as ShaderMaterial).set_shader_parameter(&"color_c", Color("ffe28a"))
	MeshUtils.add_mesh_instance(root, shell.to_mesh(), amber, "WingCase")
	var inner: MeshUtils.Soup = MeshUtils.Soup.new()
	for i: int in range(0, shell.verts.size(), 3):
		var shift: Vector3 = Vector3(0.0, 0.0, -0.12)
		inner.tri(shell.verts[i] + shift, shell.verts[i + 2] + shift, shell.verts[i + 1] + shift, Color("8a4a1c"))
	MeshUtils.add_mesh_instance(root, inner.to_mesh(), _matte, "WingCaseInside")
	var guards: MeshUtils.Soup = MeshUtils.Soup.new()
	for i: int in 6:
		var angle: float = PI * 0.15 + PI * 1.7 * float(i) / 5.0 + PI * 0.5
		var foot: Vector3 = Vector3(cos(angle), 0.0, sin(angle)) * 8.6
		var tall: float = 9.0 + 4.0 * MathNoise.hash01(i, 9, 6)
		MeshUtils.add_tube(guards, PackedVector3Array([foot + Vector3.DOWN, foot + Vector3.UP * tall * 0.6, foot * 0.86 + Vector3.UP * tall]), PackedFloat32Array([0.55, 0.42, 0.2]), 8, Color("5f7d3c"), Color("a6b566"))
	MeshUtils.add_solid(root, guards.to_mesh(), _matte, "GuardStems", GameConfig.SurfaceType.WET_GRASS)
	beacon_points["curio_elytra"] = origin + Vector3(0.0, 5.4, 4.2)
	return root


static func _wing_point(r: int, c: int, rows: int, cols: int) -> Vector3:
	var v: float = PI * float(r) / float(rows)
	var u: float = PI * float(c) / float(cols)
	return Vector3(-cos(u) * sin(v) * 4.4, 8.6 + cos(v) * 7.8, sin(u) * sin(v) * 2.6 - 1.0)


static func _wing_normal(p: Vector3) -> Vector3:
	return Vector3(p.x / 19.4, (p.y - 8.6) / 60.8, (p.z + 1.0) / 6.8).normalized() if p.distance_to(Vector3(0.0, 8.6, -1.0)) > 0.01 else Vector3.BACK


func scatter_micro_props(height_fn: Callable, world_half: float, exclusions: Array[Vector3], mask: ClearMask, seed_val: int) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_val
	var rock: MeshUtils.Soup = MeshUtils.Soup.new()
	MeshUtils.add_rock(rock, Vector3.ZERO, Vector3(1.0, 0.65, 0.85), 5, Color.WHITE, 8, 5)
	var recipe: ChunkedScatter.Recipe = ChunkedScatter.Recipe.new()
	recipe.mesh = rock.to_mesh()
	recipe.material = _stone
	recipe.per_block = GrassField.per_block(int(GameConfig.get_quality_params(GameConfig.QualityTier.HIGH)["pebbles"]))
	recipe.seed_val = seed_val + 303
	recipe.sizes = Vector2(0.35, 1.1)
	recipe.palette = [Color("b5aa92"), Color("9a8f7b"), Color("7f7565")]
	recipe.clumped = false
	recipe.lift = 0.0
	recipe.lift_by_size = 0.2
	recipe.margin = 1.0
	recipe.mask = mask
	recipe.height_fn = height_fn
	_pebbles = ChunkedScatter.new()
	_pebbles.name = "Pebbles"
	_pebbles.far_share = 0.0
	add_child(_pebbles)
	_pebbles.build(recipe)
	_pebbles.set_shadows(false)

	# The inner garden keeps its own count, so it stays as it was.
	_scatter_loose(rng, height_fn, LandmarkData.MID_HALF - 16.0, 0.0, exclusions, Vector3i(22, 18, 12))
	_scatter_loose(rng, height_fn, world_half - 16.0, LandmarkData.MID_HALF - 16.0, exclusions, Vector3i(44, 36, 26))


# Toadstools, twigs and dewdrops between two squares.
func _scatter_loose(rng: RandomNumberGenerator, height_fn: Callable, half: float, inside: float, exclusions: Array[Vector3], counts: Vector3i) -> void:
	for i: int in counts.x:
		var spot: Vector2 = _free_spot(rng, half, exclusions, inside)
		_build_toadstool(i, Vector3(spot.x, float(height_fn.call(spot.x, spot.y)), spot.y), rng.randf_range(5.0, 12.0), rng)
	for i: int in counts.y:
		var spot: Vector2 = _free_spot(rng, half, exclusions, inside)
		var angle: float = rng.randf() * TAU
		var reach: float = rng.randf_range(7.0, 15.0)
		var line: PackedVector3Array = PackedVector3Array()
		for s: int in 4:
			var u: float = float(s) / 3.0 - 0.5
			var x: float = spot.x + cos(angle) * reach * u
			var z: float = spot.y + sin(angle) * reach * u
			line.append(Vector3(x, float(height_fn.call(x, z)) + 0.55 + 0.35 * sin(float(s) * 2.0), z))
		var twig: MeshUtils.Soup = MeshUtils.Soup.new()
		MeshUtils.add_tube(twig, line, PackedFloat32Array([0.7, 0.85, 0.75, 0.45]), 8, Color("5d4632"), Color("8b6d4e"))
		var stick: StaticBody3D = MeshUtils.add_solid(self, twig.to_mesh(), _matte, "Twig%d" % i, GameConfig.SurfaceType.DRY_WOOD)
		(stick.get_node(^"Mesh") as MeshInstance3D).visibility_range_end = 140.0
	for i: int in counts.z:
		var spot: Vector2 = _free_spot(rng, half * 0.92, exclusions, inside)
		_add_dew(self, Vector3(spot.x, float(height_fn.call(spot.x, spot.y)) + 1.2, spot.y), rng.randf_range(1.3, 1.9), 0.5, true)


## The giants of the garden. The can and the pot stand in the far lands and can
## be climbed; the table is out of reach.
func build_garden_giants(height_fn: Callable) -> Node3D:
	var root: Node3D = _root("GardenGiants", Vector3.ZERO)
	var edge: Vector3 = LandmarkData.table_edge()
	var wood: Color = Color("9c7a55")
	var table: MeshUtils.Soup = MeshUtils.Soup.new()
	for i: int in 5:
		var z: float = edge.z - 44.0 - 90.0 * float(i)
		MeshUtils.add_box(table, Transform3D(Basis.IDENTITY, Vector3(edge.x - 20.0, edge.y - 12.0, z)), Vector3(820.0, 24.0, 84.0), wood.darkened(0.12 * MathNoise.hash01(i, 1, 1)))
	for x: float in [-300.0, 300.0]:
		for lean: float in [-1.0, 1.0]:
			MeshUtils.add_box(table, Transform3D(Basis(Vector3.RIGHT, lean * 0.42), Vector3(edge.x - 20.0 + x, edge.y * 0.5 - 14.0, edge.z - 225.0 + lean * 82.0)), Vector3(46.0, edge.y * 1.16, 30.0), wood.darkened(0.25))
		MeshUtils.add_box(table, Transform3D(Basis.IDENTITY, Vector3(edge.x - 20.0 + x, edge.y - 44.0, edge.z - 225.0)), Vector3(40.0, 40.0, 400.0), wood.darkened(0.3))
	_add_giant(root, table, "PicnicTable")

	# The can stands east of the lawn; its spout reaches back over the grass.
	var tin: Color = Color("6f9a94")
	var spout: Vector3 = LandmarkData.SPOUT_END
	var base: Vector3 = Vector3(LandmarkData.CAN_XZ.x, float(height_fn.call(LandmarkData.CAN_XZ.x, LandmarkData.CAN_XZ.y)), LandmarkData.CAN_XZ.y)
	var can: MeshUtils.Soup = MeshUtils.Soup.new()
	MeshUtils.add_lathe(can, PackedVector2Array([Vector2(108.0, -20.0), Vector2(112.0, 40.0), Vector2(104.0, 236.0), Vector2(96.0, 250.0), Vector2(0.0, 262.0)]), 32, tin.darkened(0.2), tin.lightened(0.1), base)
	var pipe: MeshUtils.Soup = MeshUtils.Soup.new()
	MeshUtils.add_tube(pipe, PackedVector3Array([base + Vector3(-90.0, 52.0, 6.0), base.lerp(spout, 0.55) + Vector3(0.0, 40.0, 0.0), spout + Vector3(16.0, -36.0, -1.0), spout + Vector3(0.0, -17.0, 0.0)]), PackedFloat32Array([26.0, 17.0, 11.0, 9.0]), 14, tin.darkened(0.1), tin)
	var handle: PackedVector3Array = PackedVector3Array()
	var grips: PackedFloat32Array = PackedFloat32Array()
	for i: int in 11:
		var angle: float = PI * float(i) / 10.0
		handle.append(base + Vector3(20.0 - cos(angle) * 84.0, 244.0 + sin(angle) * 118.0, 0.0))
		grips.append(9.0)
	MeshUtils.add_tube(can, handle, grips, 10, tin.darkened(0.25), tin.darkened(0.1))
	_add_giant(root, pipe, "WateringSpout")
	_add_climbable(root, can, "WateringCan", GameConfig.SurfaceType.RUSTED_IRON)

	var ground: float = float(height_fn.call(LandmarkData.POT_XZ.x, LandmarkData.POT_XZ.y))
	var pot: MeshUtils.Soup = MeshUtils.Soup.new()
	var rim: float = LandmarkData.POT_RIM_HEIGHT
	var clay: Color = Color("b8663f")
	MeshUtils.add_lathe(pot, PackedVector2Array([Vector2(44.0, -12.0), Vector2(62.0, rim - 24.0), Vector2(70.0, rim - 23.0), Vector2(72.0, rim), Vector2(62.0, rim), Vector2(58.0, rim - 14.0), Vector2(0.0, rim - 12.0)]), 30, clay.darkened(0.2), clay.lightened(0.08), Vector3(LandmarkData.POT_XZ.x, ground, LandmarkData.POT_XZ.y))
	_add_climbable(root, pot, "TerracottaPot", GameConfig.SurfaceType.TERRACOTTA)
	return root


func _add_climbable(root: Node3D, soup: MeshUtils.Soup, node_name: String, surface: int) -> void:
	var body: StaticBody3D = MeshUtils.add_solid(root, soup.to_mesh(), _matte, node_name, surface)
	(body.get_node(^"Mesh") as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _add_giant(root: Node3D, soup: MeshUtils.Soup, node_name: String) -> void:
	var instance: MeshInstance3D = MeshUtils.add_mesh_instance(root, soup.to_mesh(), _matte, node_name)
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _root(node_name: String, origin: Vector3) -> Node3D:
	var node: Node3D = Node3D.new()
	node.name = node_name
	node.position = origin
	add_child(node)
	return node


func _build_plank(node_name: String, from: Vector3, to: Vector3, width: float) -> void:
	var along: Vector3 = to - from
	var fwd: Vector3 = along.normalized()
	var side: Vector3 = fwd.cross(Vector3.UP).normalized()
	var soup: MeshUtils.Soup = MeshUtils.Soup.new()
	MeshUtils.add_box(soup, Transform3D(Basis(side, side.cross(fwd), -fwd), (from + to) * 0.5), Vector3(width, 0.9, along.length() + 1.0), Color("8a6a4a"))
	for i: int in 4:
		var offset: Vector3 = side * (width * (-0.36 + 0.24 * float(i))) + side.cross(fwd) * 0.36
		MeshUtils.add_tube(soup, PackedVector3Array([from + offset, (from + to) * 0.5 + offset, to + offset]), PackedFloat32Array([0.26, 0.32, 0.26]), 5, Color("6d5139"), Color("9b7a56"))
	MeshUtils.add_solid(self, soup.to_mesh(), _matte, node_name, GameConfig.SurfaceType.DRY_WOOD)


func _build_toadstool(index: int, foot: Vector3, tall: float, rng: RandomNumberGenerator) -> void:
	var cap: float = tall * rng.randf_range(0.36, 0.5)
	var hue: Color = [Color("c9502f"), Color("d99a45"), Color("b98a6a")][index % 3]
	var soup: MeshUtils.Soup = MeshUtils.Soup.new()
	MeshUtils.add_tube(soup, PackedVector3Array([foot + Vector3.DOWN * 0.6, foot + Vector3(tall * 0.05, tall * 0.5, 0.0), foot + Vector3.UP * tall]), PackedFloat32Array([tall * 0.11, tall * 0.075, tall * 0.07]), 9, Color("e4d8bd"), Color("f1e9d4"))
	MeshUtils.add_lathe(soup, PackedVector2Array([Vector2(tall * 0.06, tall * 0.94), Vector2(cap * 0.95, tall * 0.88), Vector2(cap, tall * 0.96)]), 16, Color("d8c6a2"), Color("e9dcc0"), foot)
	MeshUtils.add_lathe(soup, PackedVector2Array([Vector2(cap, tall * 0.96), Vector2(cap * 0.78, tall * 1.14), Vector2(cap * 0.4, tall * 1.25), Vector2(0.0, tall * 1.28)]), 16, hue.darkened(0.12), hue, foot)
	var body: StaticBody3D = MeshUtils.add_solid(self, soup.to_mesh(), _matte, "Toadstool%d" % index, GameConfig.SurfaceType.DAMP_MOSS)
	(body.get_node(^"Mesh") as MeshInstance3D).visibility_range_end = 190.0


func _add_dew(parent: Node3D, pos: Vector3, radius: float, wetness: float, can_pop: bool) -> DewdropNode:
	var drop: DewdropNode = DewdropNode.new()
	drop.name = "Dewdrop%d" % _dewdrops.size()
	drop.setup(radius, wetness, can_pop)
	drop.position = pos
	parent.add_child(drop)
	_dewdrops.append(drop)
	return drop


## A clear spot in the square `half`, and outside the square `inside`.
static func _free_spot(rng: RandomNumberGenerator, half: float, exclusions: Array[Vector3], inside: float = 0.0) -> Vector2:
	for i: int in 60:
		var spot: Vector2 = Vector2(rng.randf_range(-half, half), rng.randf_range(-half, half))
		var clear: bool = maxf(absf(spot.x), absf(spot.y)) >= inside
		for circle: Vector3 in exclusions:
			if spot.distance_to(Vector2(circle.x, circle.y)) < circle.z + 3.0:
				clear = false
				break
		if clear:
			return spot
	return Vector2(half, half)

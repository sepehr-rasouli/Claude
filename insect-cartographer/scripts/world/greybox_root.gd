class_name GreyboxRoot
extends WorldRoot
## Checkpoint A arena: the full game loop on plain blocks at the real landmark
## coordinates, with silk wired in so bridges and saving can be tested here.

const TERRAIN_RES: int = 84


## A bare marker: core sphere and spinning ring, no silhouette.
class GreyboxBeacon:
	extends LandmarkBeacon

	func setup_marker(entry: Dictionary) -> void:
		setup(entry["id"], entry["kind"], entry["title"], entry["note"], entry["accent"], false)


var _grey: StandardMaterial3D
var _enamel: StandardMaterial3D
var _post_tops: Array[Vector3] = []


func _terrain_res() -> int:
	return TERRAIN_RES


## Swap in a different SilkManager and add beacons built elsewhere.
func attach_checkpoint_b(silk_manager: SilkManager, extra_beacons: Array[LandmarkBeacon]) -> void:
	if silk_manager != null and silk_manager != silk:
		if silk != null:
			silk.queue_free()
		silk = silk_manager
		if silk.get_parent() == null:
			add_child(silk)
		_connect_silk()
		hud.attach_dependencies(input_router, player, silk)
	for beacon: LandmarkBeacon in extra_beacons:
		if _beacons.has(beacon):
			continue
		_beacons.append(beacon)
		beacon.discovered.connect(_on_beacon_discovered)
		beacon.restore_discovered(SaveManager.is_landmark_discovered(beacon.beacon_id))
	player.attach_dependencies(camera, silk, input_router, _beacons)
	herbarium_map.set_landmarks(_beacons)
	_update_count()


func _build_scenery() -> void:
	_grey = MeshUtils.vertex_color_material(0.9)
	_enamel = MeshUtils.vertex_color_material(0.2)
	var points: Dictionary[String, Vector3] = {}
	for entry: Dictionary in LandmarkData.LANDMARKS:
		var pos: Vector2 = entry["pos"]
		points[entry["id"]] = _ground(pos) + Vector3.UP * 5.0

	var cap: Vector3 = _ground(LandmarkData.position_of("bottle_cap_ridge"))
	_lathe("BottleCap", cap, [Vector2(15.0, -0.5), Vector2(13.0, 6.0), Vector2(0.0, 6.2)], Color("b8b2a4"), GameConfig.SurfaceType.RUSTED_IRON)
	var ramp_base: Vector3 = _ground(LandmarkData.CAP_RAMP_BASE)
	var inward: Vector3 = (ramp_base - cap) * Vector3(1.0, 0.0, 1.0)
	_ramp("CapRamp", ramp_base + Vector3.DOWN * 0.5, cap + inward.normalized() * 12.4 + Vector3.UP * 5.8, 6.0, _grey, GameConfig.SurfaceType.DRY_WOOD)
	points["bottle_cap_ridge"] = cap + Vector3.UP * 10.0

	var spire: Vector3 = _ground(LandmarkData.position_of("thistle_top"))
	_lathe("ThistleSpire", spire, [Vector2(2.6, -1.0), Vector2(1.8, 40.0)], Color("9fa88f"), GameConfig.SurfaceType.WET_GRASS)
	_lathe("ThistleCrown", spire + Vector3.UP * 40.0, [Vector2(0.0, -0.5), Vector2(6.0, 1.5), Vector2(6.0, 3.0), Vector2(0.0, 3.2)], Color("a79bb5"), GameConfig.SurfaceType.DAMP_MOSS)
	points["thistle_top"] = spire + Vector3.UP * 48.0

	var arch: Vector3 = _ground(LandmarkData.position_of("bark_overhang"))
	for i: int in 9:
		var soup: MeshUtils.Soup = MeshUtils.Soup.new()
		var a0: float = PI * float(i) / 9.0
		var a1: float = PI * float(i + 1) / 9.0
		MeshUtils.add_tube(soup, PackedVector3Array([arch + Vector3(cos(a0) * 17.0, sin(a0) * 18.0 - 1.0, 0.0), arch + Vector3(cos(a1) * 17.0, sin(a1) * 18.0 - 1.0, 0.0)]), PackedFloat32Array([4.4, 4.4]), 10, Color("a8957f"), Color("a8957f"), 0.32, Vector3.BACK)
		MeshUtils.add_solid(self, soup.to_mesh(), _grey, "BarkArch_%d" % i, GameConfig.SurfaceType.DRY_WOOD)
	points["bark_overhang"] = arch + Vector3.UP * 12.0

	var pool: Vector3 = _ground(LandmarkData.position_of("dew_basin"))
	var water: StandardMaterial3D = StandardMaterial3D.new()
	water.albedo_color = Color(0.5, 0.75, 0.8, 0.6)
	water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var disc: MeshUtils.Soup = MeshUtils.Soup.new()
	MeshUtils.add_lathe(disc, PackedVector2Array([Vector2(11.0, 0.0), Vector2(0.0, 0.01)]), 28, Color.WHITE, Color.WHITE)
	MeshUtils.add_mesh_instance(self, disc.to_mesh(), water, "DewPoolSurface", Transform3D(Basis.IDENTITY, pool + Vector3.UP * 0.8))
	var dew: DewdropNode = DewdropNode.new()
	dew.name = "DewPool"
	dew.setup(8.0, 0.7, false)
	dew.position = pool + Vector3.DOWN * 5.0
	add_child(dew)
	dew.set_bead_visible(false)

	var slope: Vector3 = _ground(Vector2(-22.0, -40.0))
	_ramp("EnamelRamp", slope + Vector3.DOWN * 0.5, slope + Vector3(0.0, 11.0, -22.0), 10.0, _enamel, GameConfig.SurfaceType.PAINTED_ENAMEL, Color("c4574a"))

	for post: Vector2 in [LandmarkData.SILK_POST_A, LandmarkData.SILK_POST_B]:
		var foot: Vector3 = _ground(post)
		var tall: float = LandmarkData.SILK_POST_HEIGHT
		_lathe("SilkPost_%s" % ("A" if _post_tops.is_empty() else "B"), foot, [Vector2(1.9, -1.0), Vector2(1.7, tall), Vector2(0.0, tall + 0.1)], Color("a08d74"), GameConfig.SurfaceType.DRY_WOOD)
		_post_tops.append(foot + Vector3.UP * (tall + 0.55))
	points["silk_waypost"] = (_post_tops[0] + _post_tops[1]) * 0.5 + Vector3.UP * 5.0

	var shrine: Vector3 = _ground(LandmarkData.position_of("curio_elytra"))
	_lathe("CurioPedestal", shrine, [Vector2(4.0, -0.5), Vector2(3.4, 2.0), Vector2(0.0, 2.2)], Color("b7ad9b"), GameConfig.SurfaceType.TERRACOTTA)
	points["curio_elytra"] = shrine + Vector3.UP * 5.6

	for entry: Dictionary in LandmarkData.LANDMARKS:
		if LandmarkData.ring_of(entry["id"]) > 0:
			continue
		var beacon: GreyboxBeacon = GreyboxBeacon.new()
		beacon.setup_marker(entry)
		beacon.position = points[entry["id"]]
		add_child(beacon)
		_beacons.append(beacon)


func _build_starter_silk() -> void:
	silk.create_line(_post_tops[0], _post_tops[1], 1.2, true)


func _ground(at: Vector2) -> Vector3:
	return Vector3(at.x, sample_height(at.x, at.y), at.y)


func _lathe(node_name: String, origin: Vector3, profile: Array[Vector2], color: Color, surface: int) -> void:
	var soup: MeshUtils.Soup = MeshUtils.Soup.new()
	MeshUtils.add_lathe(soup, PackedVector2Array(profile), 20, color, color)
	MeshUtils.add_solid(self, soup.to_mesh(), _grey, node_name, surface, Transform3D(Basis.IDENTITY, origin))


func _ramp(node_name: String, from: Vector3, to: Vector3, width: float, material: Material, surface: int, color: Color = Color("b3a48c")) -> void:
	var fwd: Vector3 = (to - from).normalized()
	var side: Vector3 = fwd.cross(Vector3.UP).normalized()
	var soup: MeshUtils.Soup = MeshUtils.Soup.new()
	MeshUtils.add_box(soup, Transform3D(Basis(side, side.cross(fwd), -fwd), (from + to) * 0.5), Vector3(width, 1.0, from.distance_to(to)), color)
	MeshUtils.add_solid(self, soup.to_mesh(), material, node_name, surface)

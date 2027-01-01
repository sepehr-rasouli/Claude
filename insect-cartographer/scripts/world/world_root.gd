class_name WorldRoot
extends Node3D
## Everything the greybox and the finished diorama share: terrain, actors, UI,
## pausing, saving and settings. Subclasses add scenery and beacons.

signal checkpoint_beacon_discovered(beacon_id: String, title: String)

const WORLD_HALF: float = LandmarkData.WORLD_HALF
const MAP_REFRESH: float = 0.2
const EXPLORE_RADIUS: float = 24.0
const SPAWN_FACING: float = -0.9
const TERRAIN_BLOCKS: int = 12
const SAND_LEVEL: float = 1.0
const NEARBY_SIDE: int = 12

static var _nearby: Array[Array] = []

var player: BugController
var camera: MacroCamera
var input_router: InputRouter
var hud: HudOverlay
var herbarium_map: HerbariumMap
var settings_drawer: SettingsDrawer
var silk: SilkManager
var sun: DirectionalLight3D
var world_env: WorldEnvironment
var terrain: StaticBody3D
var frame_keeper: FrameKeeper

var _beacons: Array[LandmarkBeacon] = []
var _heights: PackedFloat32Array = PackedFloat32Array()
var _terrain_material: Material
var _map_timer: float = 0.0
var _explore_save_timer: float = 0.0


func _ready() -> void:
	frame_keeper = FrameKeeper.new()
	frame_keeper.name = "FrameKeeper"
	add_child(frame_keeper)
	frame_keeper.relief_changed.connect(_on_relief)
	_build_light()
	_build_heights()
	_build_terrain()
	_build_scenery()
	_build_actors()
	_build_silk()
	_build_ui()
	_wire()
	_restore_progress()
	_apply_all_settings(SaveManager.get_settings())
	_place_player()
	herbarium_map.set_landmarks(_beacons)
	_update_count()


# --- For subclasses --------------------------------------------------------

func _terrain_res() -> int:
	return 168


func _build_scenery() -> void:
	pass


## Called once SilkManager exists, before saved lines are restored.
func _build_starter_silk() -> void:
	pass


func _uses_silk() -> bool:
	return true


func _apply_scene_settings(_quality: int, _reduced_motion: bool) -> void:
	pass


# --- Public contract -------------------------------------------------------

func get_beacons() -> Array[LandmarkBeacon]:
	return _beacons


func get_scene_refs() -> Dictionary:
	return {
		"player": player, "camera": camera, "input_router": input_router, "hud": hud,
		"herbarium_map": herbarium_map, "settings_drawer": settings_drawer, "silk": silk,
		"beacons": _beacons, "terrain": terrain, "sun": sun, "world_env": world_env,
	}


## Ground height on the exact triangles that are drawn and collided with.
func sample_height(x: float, z: float) -> float:
	if absf(x) > WORLD_HALF or absf(z) > WORLD_HALF:
		return _shape_height(x, z)
	var res: int = _terrain_res()
	var gx: float = (x + WORLD_HALF) / (2.0 * WORLD_HALF) * float(res)
	var gz: float = (z + WORLD_HALF) / (2.0 * WORLD_HALF) * float(res)
	var ix: int = clampi(int(gx), 0, res - 1)
	var iz: int = clampi(int(gz), 0, res - 1)
	var u: float = gx - float(ix)
	var v: float = gz - float(iz)
	var row: int = res + 1
	var h10: float = _heights[iz * row + ix + 1]
	var h01: float = _heights[(iz + 1) * row + ix]
	if u + v <= 1.0:
		var h00: float = _heights[iz * row + ix]
		return h00 + u * (h10 - h00) + v * (h01 - h00)
	var h11: float = _heights[(iz + 1) * row + ix + 1]
	return h11 + (1.0 - u) * (h01 - h11) + (1.0 - v) * (h10 - h11)


# --- Terrain ---------------------------------------------------------------

# Every row is independent, so all processor cores share the work.
func _build_heights() -> void:
	_sort_landmarks()
	var row: int = _terrain_res() + 1
	var rows: Array[PackedFloat32Array] = []
	rows.resize(row)
	_share_rows(func(z: int) -> void:
		var line: PackedFloat32Array = PackedFloat32Array()
		line.resize(row)
		for x: int in row:
			line[x] = _shape_height(_grid_coord(x), _grid_coord(z))
		rows[z] = line)
	_heights.clear()
	for line: PackedFloat32Array in rows:
		_heights.append_array(line)


func _share_rows(work: Callable) -> void:
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(work, _terrain_res() + 1, -1, true, "Terrain"))


# Which landmarks can shape each 100 mm square, so a point asks only those.
static func _sort_landmarks() -> void:
	if not _nearby.is_empty():
		return
	for i: int in NEARBY_SIDE * NEARBY_SIDE:
		var middle: Vector2 = (Vector2(float(i % NEARBY_SIDE), float(i / NEARBY_SIDE)) + Vector2.ONE * (0.5 - float(NEARBY_SIDE) * 0.5)) * 100.0
		var near: Array[Dictionary] = []
		for entry: Dictionary in LandmarkData.LANDMARKS:
			if middle.distance_to(entry["pos"]) < float(entry["flat"]) * 1.55 + 71.0:
				near.append(entry)
		_nearby.append(near)


static func _landmarks_near(x: float, z: float) -> Array:
	var cx: int = floori(x / 100.0) + NEARBY_SIDE / 2
	var cz: int = floori(z / 100.0) + NEARBY_SIDE / 2
	return _nearby[cz * NEARBY_SIDE + cx] if cx >= 0 and cz >= 0 and cx < NEARBY_SIDE and cz < NEARBY_SIDE else []


func _grid_coord(i: int) -> float:
	return -WORLD_HALF + 2.0 * WORLD_HALF * float(i) / float(_terrain_res())


static func _rolling(x: float, z: float) -> float:
	return (MathNoise.fbm2(x * 0.016 + 7.3, z * 0.016 + 2.1, 3, 5) - 0.5) * 21.0


## The analytic lawn: rolling bumps, level pads at landmarks, the pond, the
## hollow and the ant hill, a raised rim, and a slow swell out to the edge of
## the garden basin.
static func _shape_height(x: float, z: float) -> float:
	var h: float = _rolling(x, z)
	var spawn_blend: float = 1.0 - smoothstep(5.0, 16.0, Vector2(x, z).length())
	h = lerpf(h, _rolling(0.0, 0.0), spawn_blend)
	for entry: Dictionary in _landmarks_near(x, z):
		var pos: Vector2 = entry["pos"]
		var flat: float = entry["flat"]
		var gap: float = Vector2(x - pos.x, z - pos.y).length()
		if gap < flat * 1.55:
			h = lerpf(h, _rolling(pos.x, pos.y), 1.0 - smoothstep(flat * 0.8, flat * 1.55, gap))
	h = _shape_regions(x, z, h)
	var edge: float = maxf(absf(x), absf(z)) / WORLD_HALF
	h += 22.0 * smoothstep(0.93, 1.0, edge)
	return lerpf(h, 4.0 + (MathNoise.fbm2(x * 0.006, z * 0.006, 3, 9) - 0.5) * 60.0, smoothstep(1.0, 1.7, edge))


static func _shape_regions(x: float, z: float, base: float) -> float:
	var h: float = base
	var shore: float = Vector2(x, z).distance_to(LandmarkData.POND) / LandmarkData.POND_RADIUS
	if shore < 1.5:
		var bowl: float = LandmarkData.POND_LEVEL - 7.0 * (1.0 - shore * shore)
		h = lerpf(minf(bowl, LandmarkData.POND_LEVEL + 3.0), h, smoothstep(1.08, 1.5, shore))
	var hollow: float = Vector2(x, z).distance_to(LandmarkData.position_of("mushroom_hollow"))
	h -= 7.0 * (1.0 - smoothstep(18.0, 52.0, hollow))
	var hill: float = Vector2(x, z).distance_to(LandmarkData.position_of("ant_hill"))
	h += LandmarkData.HILL_HEIGHT * (1.0 - smoothstep(5.0, LandmarkData.HILL_RADIUS, hill)) - 5.0 * (1.0 - smoothstep(0.0, 8.0, hill))
	return _shape_sand(x, z, h)


# Dunes in the box of the old sandpit, and the funnels the antlions dug.
static func _shape_sand(x: float, z: float, base: float) -> float:
	var at: Vector2 = Vector2(x, z) - LandmarkData.SAND
	var out: float = at.length() / LandmarkData.SAND_RADIUS
	if out > 1.2:
		return base
	var dune: float = SAND_LEVEL + 3.4 * sin(at.x * 0.085 + 1.6 * sin(at.y * 0.031)) + 1.6 * sin(at.y * 0.12 + at.x * 0.04)
	dune = lerpf(SAND_LEVEL, dune, smoothstep(18.0, 40.0, at.length()))
	for pit: Vector2 in LandmarkData.PITS:
		var gap: float = at.distance_to(pit) / LandmarkData.PIT_RADIUS
		if gap < 1.5:
			dune = lerpf(SAND_LEVEL + 1.8, dune, smoothstep(0.95, 1.5, gap))
			dune -= (LandmarkData.PIT_DEPTH + 1.8) * (1.0 - clampf(gap, 0.0, 1.0))
	return lerpf(dune, base, smoothstep(0.92, 1.2, out))


# Normals and colours are worked out once per grid point, then shared by every
# triangle that touches it. The drawn ground is cut into blocks so the renderer
# can skip those behind the camera; one collider covers it all.
func _build_terrain() -> void:
	var res: int = _terrain_res()
	var row: int = res + 1
	var grid: PackedVector3Array = PackedVector3Array()
	var grid_normals: PackedVector3Array = PackedVector3Array()
	var grid_colors: PackedColorArray = PackedColorArray()
	var masks: Array[PackedColorArray] = []
	masks.resize(row)
	_share_rows(func(z: int) -> void:
		var line: PackedColorArray = PackedColorArray()
		line.resize(row)
		for x: int in row:
			line[x] = _terrain_mask(_grid_coord(x), _grid_coord(z))
		masks[z] = line)
	for z: int in row:
		grid_colors.append_array(masks[z])
		for x: int in row:
			grid.append(Vector3(_grid_coord(x), _heights[z * row + x], _grid_coord(z)))
			grid_normals.append(_grid_normal(x, z))
	var fallback: StandardMaterial3D = StandardMaterial3D.new()
	fallback.albedo_color = Color("6f8a45")
	fallback.roughness = 0.95
	_terrain_material = MeshUtils.shader_material("res://shaders/terrain_ground.gdshader", fallback)
	if _terrain_material is ShaderMaterial:
		(_terrain_material as ShaderMaterial).set_shader_parameter(&"noise_map", _noise_map())
	terrain = StaticBody3D.new()
	terrain.name = "Terrain"
	terrain.collision_layer = GameConfig.LAYER_WORLD
	terrain.collision_mask = 0
	SurfaceMeta.tag(terrain, GameConfig.SurfaceType.DAMP_MOSS)
	var faces: PackedVector3Array = PackedVector3Array()
	var block: int = ceili(float(res) / float(TERRAIN_BLOCKS))
	for bz: int in TERRAIN_BLOCKS:
		for bx: int in TERRAIN_BLOCKS:
			var order: PackedInt32Array = PackedInt32Array()
			for z: int in range(bz * block, mini((bz + 1) * block, res)):
				for x: int in range(bx * block, mini((bx + 1) * block, res)):
					var p00: int = z * row + x
					# Clockwise from above: p00, p10, p01, p10, p11, p01.
					order.append_array([p00, p00 + 1, p00 + row, p00 + 1, p00 + row + 1, p00 + row])
			var verts: PackedVector3Array = PackedVector3Array()
			var normals: PackedVector3Array = PackedVector3Array()
			var colors: PackedColorArray = PackedColorArray()
			for i: int in order:
				verts.append(grid[i])
				normals.append(grid_normals[i])
				colors.append(grid_colors[i])
			faces.append_array(verts)
			MeshUtils.add_mesh_instance(terrain, MeshUtils.mesh_from_arrays(verts, normals, colors), _terrain_material, "Ground%d_%d" % [bx, bz]).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var shape: ConcavePolygonShape3D = ConcavePolygonShape3D.new()
	shape.set_faces(faces)
	var collider: CollisionShape3D = CollisionShape3D.new()
	collider.shape = shape
	terrain.add_child(collider)
	add_child(terrain)
	_build_skirt()


func _grid_normal(x: int, z: int) -> Vector3:
	var res: int = _terrain_res()
	if x == 0 or z == 0 or x == res or z == res:
		return _terrain_normal(_grid_coord(x), _grid_coord(z))
	var row: int = res + 1
	var at: int = z * row + x
	return Vector3(_heights[at - 1] - _heights[at + 1], 4.0 * WORLD_HALF / float(res), _heights[at - row] - _heights[at + row]).normalized()


static func _terrain_normal(x: float, z: float) -> Vector3:
	var e: float = 1.5
	return Vector3(_shape_height(x - e, z) - _shape_height(x + e, z), 2.0 * e, _shape_height(x, z - e) - _shape_height(x, z + e)).normalized()


## Red is moss, green is bare soil, blue is shade, missing alpha is sand.
static func _terrain_mask(x: float, z: float) -> Color:
	var soil: float = smoothstep(0.52, 0.72, MathNoise.fbm2(x * 0.03 + 40.0, z * 0.03, 3, 21)) * 0.75
	for entry: Dictionary in _landmarks_near(x, z):
		var pos: Vector2 = entry["pos"]
		var d: float = Vector2(x - pos.x, z - pos.y).length() / float(entry["flat"])
		soil = maxf(soil, (1.0 - smoothstep(0.55, 1.1, d)) * 0.72)
	var at: Vector2 = Vector2(x, z)
	soil = maxf(soil, 1.0 - smoothstep(1.02, 1.22, at.distance_to(LandmarkData.POND) / LandmarkData.POND_RADIUS))
	soil = maxf(soil, 1.0 - smoothstep(0.6, 1.0, at.distance_to(LandmarkData.position_of("ant_hill")) / LandmarkData.HILL_RADIUS))
	var shade: float = 0.55 * (1.0 - smoothstep(20.0, 62.0, at.distance_to(LandmarkData.position_of("mushroom_hollow"))))
	for spot: Vector3 in [Vector3(LandmarkData.POT_XZ.x, LandmarkData.POT_XZ.y, 70.0), Vector3(LandmarkData.CAN_XZ.x, LandmarkData.CAN_XZ.y, 108.0)]:
		soil = maxf(soil, 1.0 - smoothstep(0.9, 1.25, at.distance_to(Vector2(spot.x, spot.y)) / spot.z))
	var root: float = at.distance_to(LandmarkData.position_of("old_root"))
	soil = maxf(soil, 0.8 * (1.0 - smoothstep(60.0, 110.0, root)))
	shade = maxf(shade, 0.4 * (1.0 - smoothstep(48.0, 104.0, root)))
	return Color(1.0 - soil, soil, shade, smoothstep(0.9, 1.12, at.distance_to(LandmarkData.SAND) / LandmarkData.SAND_RADIUS))


# Decorative ground from the playable edge to the end of the basin. Its inner
# ring reuses the terrain's border vertices, so there is no seam.
func _build_skirt() -> void:
	var res: int = _terrain_res()
	var rings: Array[float] = [1.0, 1.06, 1.18, 1.36, 1.6, GameConfig.BASIN_HALF_EXTENT / WORLD_HALF]
	var border: PackedVector2Array = PackedVector2Array()
	for i: int in res:
		border.append(Vector2(_grid_coord(i), -WORLD_HALF))
	for i: int in res:
		border.append(Vector2(WORLD_HALF, _grid_coord(i)))
	for i: int in res:
		border.append(Vector2(-_grid_coord(i), WORLD_HALF))
	for i: int in res:
		border.append(Vector2(-WORLD_HALF, -_grid_coord(i)))
	var points: PackedVector3Array = PackedVector3Array()
	var point_normals: PackedVector3Array = PackedVector3Array()
	var point_colors: PackedColorArray = PackedColorArray()
	for ring: float in rings:
		for spot: Vector2 in border:
			var p: Vector2 = spot * ring
			points.append(Vector3(p.x, _shape_height(p.x, p.y), p.y))
			point_normals.append(_terrain_normal(p.x, p.y))
			point_colors.append(_terrain_mask(p.x, p.y))
	var verts: PackedVector3Array = PackedVector3Array()
	var normals: PackedVector3Array = PackedVector3Array()
	var colors: PackedColorArray = PackedColorArray()
	var count: int = border.size()
	for r: int in rings.size() - 1:
		for i: int in count:
			var a: int = r * count + i
			var b: int = r * count + (i + 1) % count
			for p: int in [a, a + count, b + count, a, b + count, b]:
				verts.append(points[p])
				normals.append(point_normals[p])
				colors.append(point_colors[p])
	var skirt: MeshInstance3D = MeshUtils.add_mesh_instance(terrain, MeshUtils.mesh_from_arrays(verts, normals, colors), _terrain_material, "Basin")
	skirt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func set_ground_wetness(amount: float) -> void:
	if _terrain_material is ShaderMaterial:
		(_terrain_material as ShaderMaterial).set_shader_parameter(&"wetness", amount)


# --- Light, actors, UI -----------------------------------------------------

func _build_light() -> void:
	sun = DirectionalLight3D.new()
	sun.name = "Sun"
	sun.basis = Basis.looking_at(-GameConfig.SUN_DIR.normalized(), Vector3.UP)
	sun.light_color = Color(1.0, 0.92, 0.78)
	sun.light_energy = 1.5
	sun.shadow_enabled = true
	sun.shadow_bias = 0.10
	sun.shadow_normal_bias = 2.6
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_split_1 = 0.22
	add_child(sun)
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky: Sky = Sky.new()
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	sky.sky_material = MeshUtils.shader_material("res://shaders/sky_meadow.gdshader", ProceduralSkyMaterial.new())
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.70, 0.77, 0.78)
	env.ambient_light_energy = 0.65
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 4.0
	env.fog_enabled = true
	env.fog_light_color = Color(0.88, 0.88, 0.78)
	env.fog_density = 0.0015
	env.fog_sky_affect = 0.0
	env.glow_intensity = 0.35
	env.glow_bloom = 0.04
	world_env = WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	world_env.environment = env
	add_child(world_env)


func _build_actors() -> void:
	input_router = InputRouter.new()
	input_router.name = "InputRouter"
	add_child(input_router)
	player = BugController.new()
	player.name = "Beetle"
	add_child(player)
	camera = MacroCamera.new()
	camera.name = "MacroCamera"
	add_child(camera)
	camera.make_current()


func _build_silk() -> void:
	if not _uses_silk():
		return
	silk = SilkManager.new()
	silk.name = "SilkManager"
	add_child(silk)
	_build_starter_silk()


func _build_ui() -> void:
	hud = HudOverlay.new()
	hud.name = "Hud"
	add_child(hud)
	herbarium_map = HerbariumMap.new()
	herbarium_map.name = "HerbariumMap"
	add_child(herbarium_map)
	settings_drawer = SettingsDrawer.new()
	settings_drawer.name = "SettingsDrawer"
	add_child(settings_drawer)


func _wire() -> void:
	player.attach_dependencies(camera, silk, input_router, _beacons)
	camera.attach_dependencies(player, input_router)
	hud.attach_dependencies(input_router, player, silk)
	settings_drawer.attach_dependencies(input_router, hud)
	var res: int = _terrain_res()
	herbarium_map.set_world_bounds(Vector2.ONE * -WORLD_HALF, Vector2.ONE * WORLD_HALF)
	herbarium_map.set_elevation_field(_heights, res + 1, res + 1)
	for beacon: LandmarkBeacon in _beacons:
		beacon.discovered.connect(_on_beacon_discovered)
	input_router.toggle_map_requested.connect(_on_toggle_map)
	input_router.pause_requested.connect(_on_pause_requested)
	herbarium_map.closed.connect(_sync_pause_state)
	settings_drawer.closed.connect(_sync_pause_state)
	settings_drawer.open_map_requested.connect(_on_drawer_open_map)
	settings_drawer.rescue_requested.connect(_on_drawer_rescue)
	settings_drawer.quit_requested.connect(_on_quit)
	SaveManager.settings_changed.connect(_apply_all_settings)


func _restore_progress() -> void:
	for beacon: LandmarkBeacon in _beacons:
		beacon.restore_discovered(SaveManager.is_landmark_discovered(beacon.beacon_id))
	var explored: String = SaveManager.get_explored()
	herbarium_map.import_explored(explored)
	if silk != null:
		silk.restore_lines(_lines_still_standing(explored))
		silk.set_spool(SaveManager.get_spool(GameConfig.MAX_SPOOL))
		_connect_silk()


# The old lawn had a raised rim that is level ground now, so lines tied to it
# would hang in the air.
func _lines_still_standing(explored: String) -> Array[Dictionary]:
	var records: Array[Dictionary] = SaveManager.get_silk_lines()
	var rim: float = HerbariumMap.page_half(explored)
	if rim >= WORLD_HALF:
		return records
	rim *= 0.74 if rim <= LandmarkData.OLD_HALF else 0.86
	return records.filter(func(record: Dictionary) -> bool:
		for end: String in ["a", "b"]:
			var at: Variant = record.get(end)
			if at is Array and (at as Array).size() == 3 and maxf(absf(float(at[0])), absf(float(at[2]))) > rim:
				return false
		return true)


func _connect_silk() -> void:
	silk.line_created.connect(_on_silk_changed)
	silk.line_removed.connect(_on_silk_changed)
	silk.spool_changed.connect(func(amount: float, _most: float) -> void: SaveManager.set_spool(amount))
	herbarium_map.set_silk_lines(silk.get_lines())


func set_spawn_point() -> void:
	player.spawn_point = Vector3(LandmarkData.SPAWN.x, sample_height(LandmarkData.SPAWN.x, LandmarkData.SPAWN.y) + 1.0, LandmarkData.SPAWN.y)


func _place_player() -> void:
	set_spawn_point()
	player.current_fwd = Vector3(-sin(SPAWN_FACING), 0.0, -cos(SPAWN_FACING))
	player.global_position = player.spawn_point + Vector3.UP * 2.0
	camera.reset_view_behind_target()
	hud.show_toast("Insect Cartographer", "Nothing on this lawn is on any map", 5.0)


# --- Running ---------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if silk != null:
		if input_router.consume_pressed(&"silk"):
			silk.try_anchor_action(camera, player.get_silk_anchor_fallback())
		if input_router.consume_pressed(&"reel"):
			silk.reel_last_line()
		silk.update_preview(camera)
	_map_timer += delta
	if _map_timer < MAP_REFRESH:
		return
	_map_timer = 0.0
	if player.area_bounds.has_volume():
		return
	herbarium_map.update_player_marker(player.global_position, player.current_fwd)
	# Height is a vantage point: climbing reveals more of the page.
	var above: float = maxf(player.global_position.y - sample_height(player.global_position.x, player.global_position.z), 0.0)
	herbarium_map.record_explored(player.global_position, EXPLORE_RADIUS + above * 0.6)
	_explore_save_timer += MAP_REFRESH
	if _explore_save_timer > 4.0:
		_store_explored()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_on_pause_requested()
	elif what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		if herbarium_map != null:
			_store_explored()
			SaveManager.flush()


func _exit_tree() -> void:
	get_tree().paused = false


func _store_explored() -> void:
	_explore_save_timer = 0.0
	SaveManager.set_explored(herbarium_map.export_explored())


func _on_toggle_map() -> void:
	if herbarium_map.is_map_open():
		herbarium_map.close_map()
		return
	if settings_drawer.is_drawer_open():
		settings_drawer.close_drawer()
	herbarium_map.update_player_marker(player.global_position, player.current_fwd)
	herbarium_map.open_map()
	_sync_pause_state()


func _on_pause_requested() -> void:
	if herbarium_map.is_map_open():
		herbarium_map.close_map()
	elif settings_drawer.is_drawer_open():
		settings_drawer.close_drawer()
	else:
		settings_drawer.open_drawer()
	_sync_pause_state()


func _on_drawer_open_map() -> void:
	settings_drawer.close_drawer()
	_on_toggle_map()


func _on_drawer_rescue() -> void:
	settings_drawer.close_drawer()
	player.force_rescue()
	camera.reset_view_behind_target()


func _on_quit() -> void:
	_store_explored()
	SaveManager.flush()
	get_tree().quit()


func _is_menu_open() -> bool:
	return herbarium_map.is_map_open() or settings_drawer.is_drawer_open()


# A page that covers most of the garden.
func _is_page_open() -> bool:
	return herbarium_map.is_map_open()


func _sync_pause_state() -> void:
	if not is_inside_tree():
		return
	var paused: bool = _is_menu_open()
	if paused and not get_tree().paused:
		input_router.clear_runtime_input()
		hud.release_all()
		ProceduralAudio.set_pen_scratch_active(false)
	hud.visible = not paused
	frame_keeper.resting = _is_page_open()
	camera.set_paused_orbit(paused)
	get_tree().paused = paused


func _on_silk_changed(_line: SilkLine) -> void:
	SaveManager.save_silk_lines(silk.serialize_lines())


func _on_beacon_discovered(beacon_id: String, title: String) -> void:
	SaveManager.mark_landmark_discovered(beacon_id)
	if LandmarkData.is_curio(beacon_id):
		SaveManager.mark_curio(beacon_id)
	if silk != null:
		silk.refill_spool(GameConfig.MAX_SPOOL)
	_update_count()
	var found: int = _count_found()
	if found == _beacons.size():
		hud.show_toast("The atlas is complete", "Every place on this lawn has a name now", 7.0)
	else:
		hud.show_toast(title, str(LandmarkData.get_entry(beacon_id).get("note", "")), 4.5)
	checkpoint_beacon_discovered.emit(beacon_id, title)


func _count_found() -> int:
	var found: int = 0
	for beacon: LandmarkBeacon in _beacons:
		if beacon.is_discovered():
			found += 1
	return found


func _update_count() -> void:
	hud.set_discovered_count(_count_found(), _beacons.size())


# Value noise in 64 by 64 cells that repeats at the edges.
static func _noise_map() -> ImageTexture:
	var size: int = 256
	var cells: int = 64
	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(size * size)
	var grid: PackedFloat32Array = PackedFloat32Array()
	for i: int in cells * cells:
		grid.append(MathNoise.hash01(i % cells, i / cells, 17))
	# The blend between two cells is the same for every cell.
	var step: int = size / cells
	var ease_in: PackedFloat32Array = PackedFloat32Array()
	for i: int in step:
		ease_in.append(smoothstep(0.0, 1.0, float(i) / float(step)))
	for y: int in size:
		var row: int = (y / step) * cells
		var below: int = ((y / step + 1) % cells) * cells
		var v: float = ease_in[y % step]
		for x: int in size:
			var left: int = x / step
			var right: int = (left + 1) % cells
			var u: float = ease_in[x % step]
			bytes[y * size + x] = int(255.0 * lerpf(lerpf(grid[row + left], grid[row + right], u), lerpf(grid[below + left], grid[below + right], u), v))
	var image: Image = Image.create_from_data(size, size, false, Image.FORMAT_R8, bytes)
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


# The phone cannot keep up even at its lowest resolution: draw less.
func _on_relief(level: int) -> void:
	sun.directional_shadow_max_distance = minf(sun.directional_shadow_max_distance, 90.0)
	if level >= 3:
		get_viewport().msaa_3d = Viewport.MSAA_DISABLED
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL


# --- Settings --------------------------------------------------------------

func _apply_all_settings(settings: Dictionary) -> void:
	var quality: int = clampi(int(settings.get("graphics_quality", 1)), 0, 2)
	var calm: bool = bool(settings.get("reduced_motion", false))
	var params: Dictionary = GameConfig.get_quality_params(quality)
	input_router.apply_settings(float(settings.get("camera_sensitivity", 1.0)), bool(settings.get("invert_y", false)))
	camera.apply_settings(calm, quality)
	player.reduced_motion = calm
	player.speed_scale = float(settings.get("walk_speed", 1.0))
	if silk != null:
		silk.apply_settings(calm)
	for beacon: LandmarkBeacon in _beacons:
		beacon.set_reduced_motion(calm)
	ProceduralAudio.apply_volumes(float(settings.get("vol_master", 1.0)), float(settings.get("vol_ambience", 1.0)), float(settings.get("vol_sfx", 1.0)), float(settings.get("vol_music", 1.0)), float(settings.get("vol_voices", 1.0)))
	var viewport: Viewport = get_viewport()
	frame_keeper.apply(float(params["render_scale"]), int(settings.get("fps_cap", 60)), bool(settings.get("auto_resolution", true)))
	hud.show_fps = bool(settings.get("show_fps", false))
	viewport.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][int(params["msaa"])]
	RenderingServer.directional_shadow_atlas_set_size(int(params["shadow_size"]), true)
	sun.directional_shadow_max_distance = float(params["shadow_distance"])
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL if quality == 0 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	world_env.environment.glow_enabled = bool(params["glow"])
	_apply_scene_settings(quality, calm)

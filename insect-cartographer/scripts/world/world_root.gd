class_name WorldRoot
extends Node3D
## Everything the greybox and the finished diorama share: terrain, actors, UI,
## pausing, saving and settings. Subclasses add scenery and beacons.

signal checkpoint_beacon_discovered(beacon_id: String, title: String)

const WORLD_HALF: float = LandmarkData.WORLD_HALF
const MAP_REFRESH: float = 0.2
const EXPLORE_RADIUS: float = 24.0
const SPAWN_FACING: float = -0.9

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

var _beacons: Array[LandmarkBeacon] = []
var _heights: PackedFloat32Array = PackedFloat32Array()
var _terrain_material: Material
var _map_timer: float = 0.0
var _explore_save_timer: float = 0.0


func _ready() -> void:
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
	return 48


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

func _build_heights() -> void:
	var res: int = _terrain_res()
	_heights.resize((res + 1) * (res + 1))
	for z: int in res + 1:
		for x: int in res + 1:
			_heights[z * (res + 1) + x] = _shape_height(_grid_coord(x), _grid_coord(z))


func _grid_coord(i: int) -> float:
	return -WORLD_HALF + 2.0 * WORLD_HALF * float(i) / float(_terrain_res())


static func _rolling(x: float, z: float) -> float:
	return (MathNoise.fbm2(x * 0.016 + 7.3, z * 0.016 + 2.1, 3, 5) - 0.5) * 21.0


## The analytic lawn: rolling bumps, level pads at landmarks, a raised rim, and
## a slow swell out to the edge of the garden basin.
static func _shape_height(x: float, z: float) -> float:
	var h: float = _rolling(x, z)
	var spawn_blend: float = 1.0 - smoothstep(5.0, 16.0, Vector2(x, z).length())
	h = lerpf(h, _rolling(0.0, 0.0), spawn_blend)
	for entry: Dictionary in LandmarkData.LANDMARKS:
		var pos: Vector2 = entry["pos"]
		var flat: float = entry["flat"]
		var blend: float = 1.0 - smoothstep(flat * 0.8, flat * 1.55, Vector2(x - pos.x, z - pos.y).length())
		if blend > 0.0:
			h = lerpf(h, _rolling(pos.x, pos.y), blend)
	var edge: float = maxf(absf(x), absf(z)) / WORLD_HALF
	h += 15.0 * smoothstep(0.74, 1.0, edge)
	return lerpf(h, 4.0 + (MathNoise.fbm2(x * 0.006, z * 0.006, 3, 9) - 0.5) * 60.0, smoothstep(1.0, 2.2, edge))


func _build_terrain() -> void:
	var res: int = _terrain_res()
	var verts: PackedVector3Array = PackedVector3Array()
	var normals: PackedVector3Array = PackedVector3Array()
	var colors: PackedColorArray = PackedColorArray()
	for z: int in res:
		for x: int in res:
			# Clockwise from above: p00, p10, p01, p10, p11, p01.
			for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var wx: float = _grid_coord(x + corner.x)
				var wz: float = _grid_coord(z + corner.y)
				verts.append(Vector3(wx, _heights[(z + corner.y) * (res + 1) + x + corner.x], wz))
				normals.append(_terrain_normal(wx, wz))
				colors.append(_terrain_mask(wx, wz))
	var fallback: StandardMaterial3D = StandardMaterial3D.new()
	fallback.albedo_color = Color("6f8a45")
	fallback.roughness = 0.95
	_terrain_material = MeshUtils.shader_material("res://shaders/terrain_ground.gdshader", fallback)
	terrain = StaticBody3D.new()
	terrain.name = "Terrain"
	terrain.collision_layer = GameConfig.LAYER_WORLD
	terrain.collision_mask = 0
	SurfaceMeta.tag(terrain, GameConfig.SurfaceType.DAMP_MOSS)
	var shape: ConcavePolygonShape3D = ConcavePolygonShape3D.new()
	shape.set_faces(verts)
	var collider: CollisionShape3D = CollisionShape3D.new()
	collider.shape = shape
	terrain.add_child(collider)
	add_child(terrain)
	MeshUtils.add_mesh_instance(terrain, MeshUtils.mesh_from_arrays(verts, normals, colors), _terrain_material, "Ground")
	_build_skirt()


static func _terrain_normal(x: float, z: float) -> Vector3:
	var e: float = 1.5
	return Vector3(_shape_height(x - e, z) - _shape_height(x + e, z), 2.0 * e, _shape_height(x, z - e) - _shape_height(x, z + e)).normalized()


## Red is moss, green is bare soil, blue is shade.
static func _terrain_mask(x: float, z: float) -> Color:
	var soil: float = smoothstep(0.52, 0.72, MathNoise.fbm2(x * 0.03 + 40.0, z * 0.03, 3, 21)) * 0.75
	for entry: Dictionary in LandmarkData.LANDMARKS:
		var pos: Vector2 = entry["pos"]
		var d: float = Vector2(x - pos.x, z - pos.y).length() / float(entry["flat"])
		soil = maxf(soil, (1.0 - smoothstep(0.55, 1.1, d)) * 0.72)
	return Color(1.0 - soil, soil, 0.0)


# Decorative ground from the playable edge to the end of the basin. Its inner
# ring reuses the terrain's border vertices, so there is no seam.
func _build_skirt() -> void:
	var res: int = _terrain_res()
	var rings: Array[float] = [1.0, 1.12, 1.3, 1.6, 2.1, 2.8, 3.8, 5.0, GameConfig.BASIN_HALF_EXTENT / WORLD_HALF]
	var border: PackedVector2Array = PackedVector2Array()
	for i: int in res:
		border.append(Vector2(_grid_coord(i), -WORLD_HALF))
	for i: int in res:
		border.append(Vector2(WORLD_HALF, _grid_coord(i)))
	for i: int in res:
		border.append(Vector2(-_grid_coord(i), WORLD_HALF))
	for i: int in res:
		border.append(Vector2(-WORLD_HALF, -_grid_coord(i)))
	var verts: PackedVector3Array = PackedVector3Array()
	var normals: PackedVector3Array = PackedVector3Array()
	var colors: PackedColorArray = PackedColorArray()
	for r: int in rings.size() - 1:
		for i: int in border.size():
			var a: Vector2 = border[i]
			var b: Vector2 = border[(i + 1) % border.size()]
			var quad: Array[Vector2] = [a * rings[r], a * rings[r + 1], b * rings[r + 1], b * rings[r]]
			for corner: int in [0, 1, 2, 0, 2, 3]:
				var p: Vector2 = quad[corner]
				verts.append(Vector3(p.x, _shape_height(p.x, p.y), p.y))
				normals.append(_terrain_normal(p.x, p.y))
				colors.append(_terrain_mask(p.x, p.y))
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
	herbarium_map.import_explored(SaveManager.get_explored())
	if silk != null:
		silk.restore_lines(SaveManager.get_silk_lines())
		silk.set_spool(SaveManager.get_spool(GameConfig.MAX_SPOOL))
		_connect_silk()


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
	hud.show_toast("Insect Cartographer", "Seven places on this lawn are not on any map", 5.0)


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


func _sync_pause_state() -> void:
	if not is_inside_tree():
		return
	var paused: bool = _is_menu_open()
	if paused and not get_tree().paused:
		input_router.clear_runtime_input()
		hud.release_all()
		ProceduralAudio.set_pen_scratch_active(false)
	hud.visible = not paused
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
	ProceduralAudio.apply_volumes(float(settings.get("vol_master", 1.0)), float(settings.get("vol_ambience", 1.0)), float(settings.get("vol_sfx", 1.0)), float(settings.get("vol_music", 1.0)))
	var viewport: Viewport = get_viewport()
	viewport.scaling_3d_scale = float(params["render_scale"])
	viewport.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][int(params["msaa"])]
	RenderingServer.directional_shadow_atlas_set_size(int(params["shadow_size"]), true)
	sun.directional_shadow_max_distance = float(params["shadow_distance"])
	world_env.environment.glow_enabled = bool(params["glow"])
	_apply_scene_settings(quality, calm)

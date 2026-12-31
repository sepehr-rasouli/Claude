extends SceneTree
## Headless smoke test on the greybox arena.
##   godot --headless --path . --script res://tests/smoke_test.gd
## Project classes are loaded at run time: autoload names do not exist yet when
## a --script file is compiled, so naming those classes here would not parse.

enum Phase { BOOT_WAIT, UNIT_TESTS, SETTLE_PLAYER, MOVE_FORWARD, JUMP_AND_RESCUE, UI_AND_BEACON, DONE }

const WATCHDOG_FRAMES: int = 360
const SCENE: String = "res://scenes/test_greybox.tscn"
const TEST_SAVE: String = "user://smoke_test_save.json"
const CHECKPOINT_B: Array[String] = [
	"res://scripts/silk/silk_manager.gd", "res://scripts/world/dewdrop_node.gd", "res://scripts/world/landmark_beacon.gd",
	"res://scripts/world/grass_field.gd", "res://scripts/world/props_builder.gd", "res://scripts/world/weather_atmosphere.gd",
	"res://scripts/world/diorama_builder.gd",
]

var _phase: Phase = Phase.BOOT_WAIT
var _phase_frames: int = 0
var _frames: int = 0
var _passed: int = 0
var _failed: int = 0
var _world: Node
var _refs: Dictionary = {}
var _start: Vector3 = Vector3.ZERO
var _saw_airborne: bool = false


func _initialize() -> void:
	physics_frame.connect(_tick)


func _check(ok: bool, label: String) -> void:
	if ok:
		_passed += 1
	else:
		_failed += 1
		print("FAIL  ", label)


func _enter(next: Phase) -> void:
	print("phase ", Phase.keys()[_phase], " done, ", _passed, " passed so far")
	_phase = next
	_phase_frames = 0


func _tick() -> void:
	_frames += 1
	_phase_frames += 1
	if _frames > WATCHDOG_FRAMES and _phase != Phase.DONE:
		_check(false, "watchdog: stuck in %s" % Phase.keys()[_phase])
		_finish()
		return
	match _phase:
		Phase.BOOT_WAIT:
			_boot()
		Phase.UNIT_TESTS:
			_test_ik()
			_test_marching_squares()
			_test_stamps()
			_test_router()
			_test_config_and_audio()
			_test_save()
			_enter(Phase.SETTLE_PLAYER)
		Phase.SETTLE_PLAYER:
			_settle()
		Phase.MOVE_FORWARD:
			_move()
		Phase.JUMP_AND_RESCUE:
			_jump_and_rescue()
		Phase.UI_AND_BEACON:
			_ui_and_beacon()


func _boot() -> void:
	if _phase_frames == 2:
		# Never touch the player's real save.
		var save: Node = root.get_node("SaveManager")
		save.set("save_path", TEST_SAVE)
		save.set("data", save.call("_default_data"))
		_world = (load(SCENE) as PackedScene).instantiate()
		root.add_child(_world)
	elif _phase_frames > 4:
		_refs = _world.call("get_scene_refs")
		for key: String in ["player", "camera", "input_router", "hud", "herbarium_map", "settings_drawer", "silk"]:
			_check(_refs.get(key) != null, "scene ref %s" % key)
		_check((_world.call("get_beacons") as Array).size() == 7, "seven beacons")
		_enter(Phase.UNIT_TESTS)


func _test_ik() -> void:
	var rig: Script = load("res://scripts/player/bug_rig_ik.gd")
	var hip: Vector3 = Vector3(1.0, 2.0, 3.0)
	var foot: Vector3 = hip + Vector3(1.0, -1.0, 0.4)
	var knee: Vector3 = rig.call("solve_two_bone_ik", hip, foot, Vector3.UP, 1.2, 1.5)
	_check(absf(knee.distance_to(hip) - 1.2) < 0.001, "ik upper length")
	_check(absf(knee.distance_to(foot) - 1.5) < 0.001, "ik lower length")
	var far: Vector3 = rig.call("solve_two_bone_ik", hip, hip + Vector3.RIGHT * 50.0, Vector3.UP, 1.2, 1.5)
	_check(far.is_finite() and absf(far.distance_to(hip) - 1.2) < 0.001, "ik clamps unreachable target")
	for case: Array in [[hip, hip, Vector3.UP], [hip, foot, Vector3.ZERO], [hip, hip + Vector3.UP, Vector3.UP], [hip, hip, Vector3.ZERO]]:
		var result: Vector3 = rig.call("solve_two_bone_ik", case[0], case[1], case[2], 1.2, 1.5)
		_check(result.is_finite(), "ik degenerate case stays finite")


func _test_marching_squares() -> void:
	var atlas: Script = load("res://scripts/ui/herbarium_map.gd")
	for mask: int in 16:
		var grid: PackedFloat32Array = PackedFloat32Array([float(mask & 1), float((mask >> 1) & 1), float((mask >> 3) & 1), float((mask >> 2) & 1)])
		var points: PackedVector2Array = atlas.call("compute_marching_squares", grid, 2, 2, 0.5)
		var expected: int = 0 if mask == 0 or mask == 15 else (4 if mask == 5 or mask == 10 else 2)
		_check(points.size() == expected, "marching squares mask %d" % mask)
	# Saddles: the cell centre decides which corners join up.
	for case: Array in [
		[PackedFloat32Array([1.0, 0.4, 0.4, 1.0]), true], [PackedFloat32Array([0.6, 0.0, 0.0, 0.6]), false],
		[PackedFloat32Array([0.4, 1.0, 1.0, 0.4]), false], [PackedFloat32Array([0.0, 0.6, 0.6, 0.0]), true],
	]:
		var points: PackedVector2Array = atlas.call("compute_marching_squares", case[0], 2, 2, 0.5)
		# First segment starts on the top edge exactly when top joins right.
		var top_first: bool = points.size() == 4 and is_zero_approx(points[0].y) and points[0].x > 0.0
		_check(top_first == bool(case[1]), "saddle disambiguation")


func _test_stamps() -> void:
	var atlas: Script = load("res://scripts/ui/herbarium_map.gd")
	var kinds: Array[String] = ["camp_moss", "bottle_cap", "dew_cistern", "thistle_spire", "bark_arch", "silk_anchor", "curio"]
	for i: int in kinds.size():
		_check(int(atlas.call("resolve_stamp_kind", kinds[i])) == i, "stamp %s" % kinds[i])
	var registry: Script = load("res://scripts/data/landmark_data.gd")
	var ids: PackedStringArray = registry.call("ids")
	_check(ids == PackedStringArray(["moss_home", "bottle_cap_ridge", "dew_basin", "thistle_top", "bark_overhang", "silk_waypost", "curio_elytra", "lily_pond", "mushroom_hollow", "brickfall", "strawberry_vale", "ant_hill", "fallen_jar",
		"boot_town", "sandpit", "stone_gnome", "blue_teacup", "old_root", "great_wheel", "fallen_hive", "lantern_pumpkin"]), "landmark ids")
	var edge: Vector3 = registry.call("table_edge")
	_check(is_equal_approx(edge.y, 416.0) and absf(edge.distance_to(Vector3(50.0, 345.0, -185.0)) - 123.15) < 0.01, "table to spout gap")


func _test_router() -> void:
	var router: Node = (load("res://scripts/player/input_router.gd") as Script).new()
	root.add_child(router)
	router.call("apply_settings", 9.0, true)
	_check(is_equal_approx(router.get("camera_sensitivity"), 2.5) and router.get("invert_y") == true, "sensitivity clamps to 2.5")
	router.call("set_virtual_action", &"jump", true)
	_check(router.call("is_jump_pressed"), "jump is held")
	_check(router.call("consume_jump_pressed") and not router.call("consume_jump_pressed"), "jump latch fires once")
	router.call("set_virtual_action", &"jump", true)
	_check(not router.call("consume_jump_pressed"), "holding does not re-latch")
	router.set("stick_active", true)
	router.set("stick_pos", Vector2(900.0, 0.0))
	router.call("_process", 0.016)
	_check(absf((router.get("move_vec") as Vector2).length() - 1.0) < 0.001, "stick clamps to unit length")
	router.set("cam_delta", Vector2(0.2, 0.1))
	_check(router.call("consume_cam_delta") == Vector2(0.2, 0.1) and router.call("consume_cam_delta") == Vector2.ZERO, "camera delta is consumed")
	router.call("clear_runtime_input")
	_check(not router.call("is_jump_pressed") and router.get("move_vec") == Vector2.ZERO and not router.get("stick_active"), "clear resets input")
	router.queue_free()


func _test_config_and_audio() -> void:
	var config: Node = root.get_node("GameConfig")
	for surface: int in 7:
		_check(float((config.call("get_surface_params", surface) as Dictionary)["grip"]) > 0.0, "surface %d has params" % surface)
	for tier: int in 3:
		_check(int((config.call("get_quality_params", tier) as Dictionary)["blades"]) == [1900, 4600, 8200][tier], "quality tier %d" % tier)
	var buffers: Dictionary = root.get_node("ProceduralAudio").get_script().call("bake_all_buffers")
	for key: String in ["dew_splash", "landmark_chime", "silk_zip", "grass_flick", "silk_pluck", "wind_bed", "pen_scratch"]:
		_check(buffers.get(key) is AudioStreamWAV and (buffers[key] as AudioStreamWAV).data.size() > 1000, "audio %s" % key)
	# Godot 4.8 reads the frame at loop_end, so it must exist or Android crashes.
	for key: String in buffers:
		var stream: AudioStreamWAV = buffers[key]
		if stream.loop_mode != AudioStreamWAV.LOOP_DISABLED:
			_check(stream.loop_end < stream.data.size() / 2, "%s has data past its loop end" % key)
	# Every key passed to play_sfx in the project must be baked.
	var pattern: RegEx = RegEx.create_from_string("play_sfx\\(\"([a-z_]+)\"(?: if [^,]+ else \"([a-z_]+)\")?")
	for path: String in _scripts_under("res://scripts"):
		for found: RegExMatch in pattern.search_all(FileAccess.get_file_as_string(path)):
			for group: int in [1, 2]:
				var key: String = found.get_string(group)
				_check(key.is_empty() or buffers.has(key), "%s plays unknown sound %s" % [path, key])


func _scripts_under(folder: String) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for sub: String in DirAccess.get_directories_at(folder):
		out.append_array(_scripts_under(folder.path_join(sub)))
	for file: String in DirAccess.get_files_at(folder):
		if file.ends_with(".gd"):
			out.append(folder.path_join(file))
	return out


func _test_save() -> void:
	var save: Node = (load("res://scripts/core/save_manager.gd") as Script).new()
	var path: String = "user://smoke_roundtrip.json"
	_check(save.call("mark_landmark", "moss_home") and not save.call("mark_landmark", "moss_home"), "landmark marks once")
	_check(save.call("record_discovery", "dew_basin") and save.call("is_landmark_discovered", "dew_basin"), "discovery alias")
	_check(save.call("mark_curio", "curio_elytra"), "curio marks")
	var records: Array[Dictionary] = [{"a": [1.0, 2.0, 3.0], "b": [30.0, 2.0, 3.0], "sag": 1.5}]
	save.call("save_silk_lines", records)
	save.call("set_setting", "graphics_quality", 2)
	_check(save.call("save_to_path", path) and save.call("save_to_path", path), "atomic save twice")
	_check(not FileAccess.file_exists(path + ".tmp"), "no temp file left behind")
	var other: Node = (load("res://scripts/core/save_manager.gd") as Script).new()
	_check(other.call("load_from_path", path), "save loads")
	_check((other.get("data") as Dictionary)["landmarks"] == ["moss_home", "dew_basin"], "landmarks survive")
	_check((other.call("get_silk_lines") as Array).size() == 1 and other.call("get_setting", "graphics_quality", 0) == 2, "silk and settings survive")
	var broken: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	broken.store_string("{\"landmarks\": [")
	broken.close()
	_check(other.call("load_from_path", path) and other.call("is_landmark_discovered", "moss_home"), "damaged save falls back to backup")
	for suffix: String in ["", ".bak"]:
		DirAccess.remove_absolute(path + suffix)
	_check(not other.call("load_from_path", path) and (other.get("data") as Dictionary)["landmarks"] == [], "missing save gives defaults")
	save.free()
	other.free()


func _settle() -> void:
	var player: CharacterBody3D = _refs["player"]
	if _phase_frames < 45:
		return
	_check(player.get("move_state") == 0, "player settles on the ground")
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(Vector3(3.0, 90.0, 4.0), Vector3(3.0, -90.0, 4.0), 3)
	var hit: PhysicsIntersectRayResult3D = PhysicsIntersectRayResult3D.new()
	_check(player.get_world_3d().direct_space_state.intersect_ray_into(query, hit), "intersect_ray_into hits terrain")
	_check(hit.normal.y > 0.5 and hit.collider != null, "terrain faces up")
	_check(absf(hit.position.y - float(_world.call("sample_height", 3.0, 4.0))) < 0.02, "sample_height matches the collider")
	_start = player.global_position
	_set_stick(Vector2.UP)
	_enter(Phase.MOVE_FORWARD)


func _set_stick(dir: Vector2) -> void:
	var router: Node = _refs["input_router"]
	router.set("stick_active", dir != Vector2.ZERO)
	router.set("stick_origin", Vector2.ZERO)
	router.set("stick_pos", dir * 92.0)


func _move() -> void:
	if _phase_frames < 30:
		return
	var player: CharacterBody3D = _refs["player"]
	_check(player.global_position.distance_to(_start) > 6.0, "virtual stick moves the player")
	_check(player.get("move_state") == 0, "player stays on the surface")
	_set_stick(Vector2.ZERO)
	(_refs["input_router"] as Node).call("set_virtual_action", &"jump", true)
	_enter(Phase.JUMP_AND_RESCUE)


func _jump_and_rescue() -> void:
	var player: CharacterBody3D = _refs["player"]
	_saw_airborne = _saw_airborne or player.get("move_state") == 2
	if _phase_frames == 10:
		_check(_saw_airborne, "jump goes airborne")
		(_refs["input_router"] as Node).call("clear_runtime_input")
		player.global_position = Vector3(0.0, -120.0, 0.0)
		player.call("force_rescue")
		_check(player.get("move_state") == 0 and player.global_position.y > -20.0, "force_rescue returns to the surface")
		_enter(Phase.UI_AND_BEACON)


func _ui_and_beacon() -> void:
	var atlas: Node = _refs["herbarium_map"]
	var drawer: Node = _refs["settings_drawer"]
	var router: Node = _refs["input_router"]
	match _phase_frames:
		2:
			router.emit_signal("toggle_map_requested")
			_check(atlas.call("is_map_open") and paused, "map opens and pauses")
			router.emit_signal("pause_requested")
			_check(not atlas.call("is_map_open") and not paused, "back closes the map and resumes")
			router.emit_signal("pause_requested")
			_check(drawer.call("is_drawer_open") and paused, "drawer opens and pauses")
			drawer.emit_signal("open_map_requested")
			_check(atlas.call("is_map_open") and not drawer.call("is_drawer_open") and paused, "drawer hands over to the map, still paused")
			atlas.call("close_map")
			_check(not paused, "closing the map resumes")
		4:
			var beacon: Node = (_world.call("get_beacons") as Array)[0]
			var heard: Array[String] = []
			_world.connect("checkpoint_beacon_discovered", func(id: String, _title: String) -> void: heard.append(id))
			beacon.call("complete_discovery")
			beacon.call("complete_discovery")
			_check(heard == ["moss_home"], "discovery signal fires once")
			_check(root.get_node("SaveManager").call("is_landmark_discovered", "moss_home"), "discovery is saved")
			_check((_refs["hud"] as Node).call("get_toast_title") == "First Moss Camp", "toast names the landmark")
			var camera: Camera3D = _refs["camera"]
			camera.call("apply_settings", false, 2)
			_check(camera.attributes != null, "Lush enables depth of field")
			camera.call("apply_settings", false, 0)
			_check(camera.attributes == null, "Low disables depth of field")
			var present: int = 0
			for path: String in CHECKPOINT_B:
				present += int(ResourceLoader.exists(path))
			_check(present == CHECKPOINT_B.size(), "Checkpoint B scripts present: %d of %d" % [present, CHECKPOINT_B.size()])
			_finish()


func _finish() -> void:
	_enter(Phase.DONE)
	if _world != null:
		_world.queue_free()
	var save: Node = root.get_node("SaveManager")
	save.set("_dirty", false)
	for suffix: String in ["", ".bak"]:
		DirAccess.remove_absolute(TEST_SAVE + suffix)
	print("=== Smoke Test Complete: %d passed, %d failed ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)

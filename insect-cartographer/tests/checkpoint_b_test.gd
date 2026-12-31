extends SceneTree
## Plays the finished lawn through the virtual stick and buttons.
##   godot --headless --fixed-fps 60 --path . --script res://tests/checkpoint_b_test.gd
## --fixed-fps runs the simulation as fast as the machine allows.

const TEST_SAVE: String = "user://checkpoint_b_save.json"
const SURFACE: int = 0
const SILK_WALK: int = 1
const AIRBORNE: int = 2
const RAPPEL: int = 3

var _passed: int = 0
var _failed: int = 0
var _world: Node
var _player: CharacterBody3D
var _router: Node
var _camera: Camera3D
var _silk: Node3D
var _save: Node


func _initialize() -> void:
	_run()


func _check(ok: bool, label: String) -> void:
	_passed += int(ok)
	_failed += int(not ok)
	print("ok    " if ok else "FAIL  ", label)


func _run() -> void:
	await process_frame
	_save = root.get_node("SaveManager")
	_save.set("save_path", TEST_SAVE)
	_save.set("data", _save.call("_default_data"))
	_save.call("set_setting", "peaceful", true)
	await _load_world()
	_test_contents()
	_test_winding()
	_test_silk()
	await _test_touch()
	await _test_dew()
	await _test_wall_and_summit()
	await _test_hero_blades()
	await _test_overhang_and_rappel()
	await _test_silk_walk()
	await _test_glide()
	await _test_survey()
	await _test_wander()
	await _test_persistence()
	_world.queue_free()
	await process_frame
	_save.set("_dirty", false)
	for suffix: String in ["", ".bak"]:
		DirAccess.remove_absolute(TEST_SAVE + suffix)
	print("=== Checkpoint B Complete: %d passed, %d failed ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _load_world() -> void:
	_world = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	_world.set("show_title", false)
	root.add_child(_world)
	var refs: Dictionary = _world.call("get_scene_refs")
	_player = refs["player"]
	_router = refs["input_router"]
	_camera = refs["camera"]
	_silk = refs["silk"]
	(refs["weather"] as Node).call("set_auto_cycle", false)
	await _frames(40)


func _frames(count: int) -> void:
	for i: int in count:
		await physics_frame


func _stick(dir: Vector2) -> void:
	_router.set("stick_active", dir != Vector2.ZERO)
	_router.set("stick_origin", Vector2.ZERO)
	_router.set("stick_pos", dir * 92.0)


func _press(action: StringName, down: bool) -> void:
	_router.call("set_virtual_action", action, down)


func _state() -> int:
	return _player.get("move_state")


func _ground(x: float, z: float) -> float:
	return _world.call("sample_height", x, z)


## Puts the player down facing `toward`, camera behind.
func _place(x: float, z: float, toward: Vector2) -> void:
	_router.call("clear_runtime_input")
	_player.call("teleport", Vector3(x, _ground(x, z) + 1.0, z))
	var dir: Vector2 = (toward - Vector2(x, z)).normalized()
	_player.set("current_fwd", Vector3(dir.x, 0.0, dir.y))
	_camera.call("set_orbit_angles", atan2(-dir.x, -dir.y), 0.3)
	_camera.call("snap_to_target")


func _test_contents() -> void:
	_check((_world.call("get_beacons") as Array).size() == 21, "twenty-one landmark beacons")
	for prop: String in ["MossCamp", "BottleCap", "DewCistern", "ThistleSpire", "BarkArch", "SilkWayposts", "CurioShrine", "GardenGiants"]:
		_check(_world.get_node_or_null("Props/" + prop) != null, "prop %s" % prop)
	_check((_world.get_node("GrassField").call("get_hero_blades") as Array).size() == 12, "twelve hero blades")
	_check((_silk.call("get_lines") as Array).size() == 1 and _silk.call("get_line_count") == 0, "starter bridge strung, no player lines")
	var worst: float = 0.0
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.new()
	var hit: PhysicsIntersectRayResult3D = PhysicsIntersectRayResult3D.new()
	var ground: StaticBody3D = _world.get("terrain")
	var tested: int = 0
	for i: int in 400:
		var x: float = -478.0 + fmod(float(i) * 73.31, 956.0)
		var z: float = -478.0 + fmod(float(i) * 41.17, 956.0)
		query.from = Vector3(x, 200.0, z)
		query.to = Vector3(x, -60.0, z)
		if _player.get_world_3d().direct_space_state.intersect_ray_into(query, hit) and hit.collider == ground:
			worst = maxf(worst, absf(hit.position.y - _ground(x, z)))
			tested += 1
	_check(tested > 200 and worst < 0.02, "sample_height matches terrain at %d points (worst %.4f)" % [tested, worst])


# Closed solids wound clockwise-outward enclose positive volume by this sum.
func _test_winding() -> void:
	var inverted: PackedStringArray = PackedStringArray()
	for node: Node in _world.find_children("*", "MeshInstance3D", true, false):
		var holder: Node = node.get_parent()
		if not (holder is StaticBody3D or node.name in [&"PicnicTable", &"WateringCan", &"TerracottaPot", &"Stalk", &"MapRoll", &"Upper0", &"Lower0"]):
			continue
		if node.name == &"Basin":
			continue
		var faces: PackedVector3Array = (node as MeshInstance3D).mesh.get_faces()
		if String(node.name).begins_with("Ground"):
			# An open sheet: every triangle has to look up instead.
			for i: int in range(0, faces.size(), 3):
				if (faces[i + 2] - faces[i]).cross(faces[i + 1] - faces[i]).y < 0.0:
					inverted.append("%s/%s" % [holder.name, node.name])
					break
			continue
		var middle: Vector3 = Vector3.ZERO
		for v: Vector3 in faces:
			middle += v / float(faces.size())
		var volume: float = 0.0
		for i: int in range(0, faces.size(), 3):
			volume += (faces[i] - middle).dot((faces[i + 2] - middle).cross(faces[i + 1] - middle)) / 6.0
		if volume <= 0.0:
			inverted.append("%s/%s" % [holder.name, node.name])
	_check(inverted.is_empty(), "solids face outward %s" % ", ".join(inverted))


func _test_silk() -> void:
	var a: Vector3 = Vector3(-30.0, 30.0, 0.0)
	_check(_silk.call("create_line", a, a + Vector3.RIGHT * 13.0) == null, "span under 14 refused")
	_check(_silk.call("create_line", a, a + Vector3.RIGHT * 151.0) == null, "span over 150 refused")
	var line: Node3D = _silk.call("create_line", a, a + Vector3.RIGHT * 40.0)
	_check(line != null and is_equal_approx(line.get("span_length"), 40.0) and (line.get("sample_points") as PackedVector3Array).size() > 8, "line created")
	var found: Dictionary = _silk.call("find_walkable_line", a + Vector3(20.0, -1.0, 0.5))
	_check(found.get("line") == line and absf(float(found["t"]) - 0.5) < 0.05, "find_walkable_line")
	_check((_silk.call("find_walkable_line", a + Vector3.UP * 60.0) as Dictionary).is_empty(), "no line far away")
	_silk.call("set_spool", 50.0)
	_check(_silk.call("reel_last_line"), "reel_last_line")
	_check(absf(float(_silk.get("spool")) - (50.0 + (12.0 + 0.18 * 40.0) * 0.75)) < 0.001, "reel refunds 75 percent")
	_check(not _silk.call("reel_last_line"), "starter bridge cannot be reeled")
	for i: int in 13:
		_silk.call("create_line", a + Vector3.BACK * float(i) * 3.0, a + Vector3(20.0, 0.0, float(i) * 3.0))
	_check(_silk.call("get_line_count") == 12, "twelve line limit")
	while _silk.call("get_line_count") > 0:
		_silk.call("reel_last_line")
	_silk.call("set_spool", 100.0)
	# Two taps through the camera, aiming at the ground ahead.
	_place(0.0, 0.0, Vector2(-1.0, -1.0))
	_camera.call("set_orbit_angles", 0.7, 0.75)
	_camera.call("snap_to_target")
	_check(_silk.call("try_anchor_action", _camera, _player.global_position), "first tap anchors")
	_check(_silk.call("has_pending_anchor"), "anchor is pending")
	_camera.call("set_orbit_angles", 0.7 + PI, 0.45)
	_camera.call("snap_to_target")
	_check(_silk.call("try_anchor_action", _camera, _player.global_position), "second tap strings a line")
	_check(_silk.call("get_line_count") == 1 and float(_silk.get("spool")) < 86.0, "line costs thread")


func _touch(finger: int, pos: Vector2, down: bool) -> void:
	var event: InputEventScreenTouch = InputEventScreenTouch.new()
	event.index = finger
	event.position = root.get_final_transform() * pos
	event.pressed = down
	Input.parse_input_event(event)


# Real touch events: one thumb steers while the other presses jump.
func _test_touch() -> void:
	_place(0.0, 0.0, Vector2(-1.0, 0.0))
	var hud: Node = _world.get("hud")
	var rest: Vector2 = Vector2(200.0, 400.0)
	_touch(0, rest, true)
	var drag: InputEventScreenDrag = InputEventScreenDrag.new()
	drag.index = 0
	drag.position = root.get_final_transform() * (rest + Vector2(0.0, -80.0))
	Input.parse_input_event(drag)
	await _frames(12)
	_check((_router.get("move_vec") as Vector2).y < -0.6, "left thumb steers")
	_touch(1, hud.call("_center", &"jump"), true)
	await _frames(4)
	_check(_state() == AIRBORNE and _router.call("is_jump_pressed"), "second thumb jumps while steering")
	_touch(1, hud.call("_center", &"jump"), false)
	await _frames(2)
	_check(not _router.call("is_jump_pressed") and (_router.get("move_vec") as Vector2).y < -0.6, "jump releases, stick keeps going")
	_touch(0, rest, false)
	await _frames(2)
	_check((_router.get("move_vec") as Vector2) == Vector2.ZERO, "lifting the thumb stops")
	_touch(2, hud.call("_center", &"map"), true)
	_touch(2, hud.call("_center", &"map"), false)
	await _frames(3)
	_check((_world.get("herbarium_map") as Node).call("is_map_open"), "map button opens the map")
	(_world.get("herbarium_map") as Node).call("close_map")
	await _frames(2)


func _test_dew() -> void:
	var drop: Area3D = (_world.get("props").call("get_dewdrops") as Array)[1]
	drop.set("respawn_time", 0.5)
	var heard: Array[Node3D] = []
	drop.connect("splashed", func(actor: Node3D) -> void: heard.append(actor))
	_check(drop.call("trigger_splash", _player) and not drop.call("trigger_splash", _player), "drop splashes once")
	_check(heard.size() == 1 and float(_player.get("wetness")) > 0.4, "splash wets the beetle")
	await _frames(150)
	_check(drop.call("is_available"), "drop condenses again")
	_check(float(_player.get("wetness")) < 0.1, "beetle dries off")
	# And by touch: the pool in the cistern.
	_place(-42.0, 48.0, Vector2(-42.0, 30.0))
	_player.call("teleport", Vector3(-42.0, _ground(-42.0, 30.0) + 1.0, 30.0))
	await _frames(6)
	_check(float(_player.get("wetness")) > 0.3, "walking into the cistern wets the beetle")


func _test_wall_and_summit() -> void:
	_place(16.0, -52.0, Vector2(16.0, -68.0))
	_stick(Vector2.UP)
	var top: float = -INF
	var base: float = _ground(16.0, -68.0)
	var vertical: bool = false
	var under: bool = false
	for i: int in 960:
		await physics_frame
		var height: float = _player.global_position.y - base
		var up: Vector3 = _player.get("current_up")
		vertical = vertical or (height > 12.0 and absf(up.y) < 0.4)
		under = under or up.y < -0.4
		top = maxf(top, height)
		if height > 50.5 and up.y > 0.7:
			break
	_check(vertical, "climbs the thistle stem")
	_check(under, "crosses the underside of the thistle head")
	_check(top > 50.0 and (_player.get("current_up") as Vector3).y > 0.7, "reaches the thistle summit (height %.1f)" % top)
	_stick(Vector2.ZERO)


func _test_hero_blades() -> void:
	var climbed: int = 0
	for blade: StaticBody3D in _world.get_node("GrassField").call("get_hero_blades"):
		var foot: Vector3 = blade.global_position
		# Approach the broad face the blade leans away from.
		var front: Vector3 = -blade.global_basis.z
		_place(foot.x + front.x * 7.0, foot.z + front.z * 7.0, Vector2(foot.x, foot.z))
		_stick(Vector2.UP)
		var top: float = 0.0
		for i: int in 260:
			await physics_frame
			if _state() == SURFACE:
				top = maxf(top, _player.global_position.y - foot.y)
		if top > 20.0:
			climbed += 1
		else:
			print("      ", blade.name, " only reached ", snappedf(top, 0.1))
	_check(climbed == 12, "climbs %d of 12 hero blades" % climbed)
	_stick(Vector2.ZERO)


func _test_overhang_and_rappel() -> void:
	var arch: Node3D = _world.get_node("Props/BarkArch")
	var foot: Vector3 = arch.global_transform * Vector3(-17.0, 0.0, 0.0)
	var inside: Vector3 = arch.global_transform * Vector3(-7.0, 0.0, 0.0)
	_place(inside.x, inside.z, Vector2(foot.x, foot.z))
	_stick(Vector2.UP)
	var lowest_up: float = 1.0
	for i: int in 340:
		await physics_frame
		lowest_up = minf(lowest_up, (_player.get("current_up") as Vector3).y)
		if lowest_up < -0.93:
			break
	_stick(Vector2.ZERO)
	_check(lowest_up < -0.93 and _state() == SURFACE, "walks upside down under the bark arch (up.y %.2f)" % lowest_up)
	await _frames(20)
	_check(_state() == SURFACE, "holds on while standing still upside down")
	var hung_from: float = _player.global_position.y
	_press(&"rappel", true)
	await _frames(3)
	_press(&"rappel", false)
	_check(_state() == RAPPEL, "hangs from a thread")
	_stick(Vector2.DOWN)
	await _frames(22)
	_check(_player.global_position.y < hung_from - 3.0, "descends the thread")
	for i: int in 200:
		await physics_frame
		if _state() == SURFACE:
			break
	_check(_state() == SURFACE and (_player.get("current_up") as Vector3).y > 0.5, "touches down from the thread")
	_stick(Vector2.ZERO)


func _test_silk_walk() -> void:
	var line: Node3D = (_silk.call("get_lines") as Array)[0]
	var a: Vector3 = line.get("anchor_a")
	var b: Vector3 = line.get("anchor_b")
	_place(a.x, a.z, Vector2(b.x, b.z))
	_player.call("teleport", a + Vector3.UP)
	await _frames(4)
	_stick(Vector2.UP)
	var walked: bool = false
	var crossed: bool = false
	for i: int in 360:
		await physics_frame
		walked = walked or _state() == SILK_WALK
		if walked and _state() == SURFACE and Vector2(_player.global_position.x - b.x, _player.global_position.z - b.z).length() < 4.0:
			crossed = true
			break
	_check(walked, "steps onto the starter bridge")
	_check(crossed, "crosses it to the other post")
	_stick(Vector2.ZERO)


func _test_glide() -> void:
	_router.call("clear_runtime_input")
	_player.call("teleport", Vector3(0.0, _ground(0.0, 0.0) + 1.0, 0.0))
	_player.global_position += Vector3.UP * 60.0
	_player.call("_detach", 0.0)
	_press(&"jump", true)
	_router.call("consume_jump_pressed")
	await _frames(50)
	var speed: float = -_player.velocity.y
	_check(_player.call("is_gliding") and absf(speed - 30.0) < 4.0, "glide holds near 30 (%.1f)" % speed)
	_press(&"jump", false)
	for i: int in 200:
		await physics_frame
		if _state() == SURFACE:
			break
	_check(_state() == SURFACE, "lands from a long fall")


func _test_survey() -> void:
	var beacon: Node3D = (_world.call("get_beacons") as Array)[0]
	_place(6.0, -3.0, Vector2(8.0, -6.0))
	await _frames(5)
	_check(_player.call("get_survey_target") == beacon, "camp is in survey range")
	_press(&"survey", true)
	await _frames(60)
	_check(_state() == 4 and not beacon.call("is_discovered"), "survey takes time")
	_press(&"survey", false)
	await _frames(3)
	_check(_state() == SURFACE and not beacon.call("is_discovered"), "letting go cancels")
	_press(&"survey", true)
	await _frames(135)
	_press(&"survey", false)
	_check(beacon.call("is_discovered"), "two second hold charts the camp")


# Random walking and jumping: the beetle must stay finite, inside the world,
# and never sink below the lawn.
func _test_wander() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 77
	var sank: float = 0.0
	var finite: bool = true
	var outside: bool = false
	var stuck_air: int = 0
	var longest_air: int = 0
	for run: int in 14:
		_place(rng.randf_range(-110.0, 110.0), rng.randf_range(-110.0, 110.0), Vector2.ZERO)
		for leg: int in 6:
			_stick(Vector2.from_angle(rng.randf() * TAU))
			_press(&"jump", rng.randf() < 0.4)
			for i: int in 40:
				await physics_frame
				var pos: Vector3 = _player.global_position
				finite = finite and pos.is_finite()
				outside = outside or maxf(absf(pos.x), absf(pos.z)) > 477.0
				sank = maxf(sank, _ground(pos.x, pos.z) - pos.y)
				stuck_air = stuck_air + 1 if _state() == AIRBORNE else 0
				longest_air = maxi(longest_air, stuck_air)
			_press(&"jump", false)
	_stick(Vector2.ZERO)
	_check(finite and not outside, "wandering stays finite and in bounds")
	_check(sank < 0.6, "never sinks below the lawn (deepest %.2f)" % sank)
	_check(longest_air < 200, "never hangs in the air (longest %d frames)" % longest_air)


func _test_persistence() -> void:
	var before: int = _silk.call("get_line_count")
	var spool: float = _silk.get("spool")
	_world.call("_store_explored")
	_save.call("flush")
	_world.queue_free()
	await _frames(3)
	_save.set("data", _save.call("_default_data"))
	_check(_save.call("load_from_path", TEST_SAVE), "save file reloads")
	await _load_world()
	_check(before == 1 and _silk.call("get_line_count") == before, "silk line survives a restart")
	_check(absf(float(_silk.get("spool")) - spool) < 0.01, "spool survives a restart")
	_check((_world.call("get_beacons") as Array)[0].call("is_discovered"), "charted camp survives a restart")
	_check((_world.get("herbarium_map") as Node).call("is_explored", Vector2(0.0, 0.0)), "explored map survives a restart")

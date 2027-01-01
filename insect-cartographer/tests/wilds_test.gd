extends SceneTree
## Plays the far garden and the open world: camps, lookouts, chests, charms,
## wisps, dandelion clocks, funnels, the cricket, roaming events, map and pins.
##   godot --headless --fixed-fps 60 --path . --script res://tests/wilds_test.gd

const TEST_SAVE: String = "user://wilds_test_save.json"
const SURFACE: int = 0
const SILK_WALK: int = 1
const AIRBORNE: int = 2
const TUCK: int = 5
const ACTIVE: int = 1
const READY: int = 2
const DONE: int = 3

var _passed: int = 0
var _failed: int = 0
var _world: Node
var _player: CharacterBody3D
var _router: Node
var _silk: Node3D
var _game: Node
var _items: Node
var _dialogue: Node
var _save: Node
var _wilds: Node3D
var _events: Node3D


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
	_make_old_save()
	await _load_world()
	_test_old_page()
	_finish("first_ink")
	_game.call("heal", 9)
	await _test_ground()
	await _test_places()
	await _test_people_stand_free()
	await _test_camps()
	await _test_lookouts()
	await _test_chests_and_charms()
	await _test_wisps()
	await _test_clocks()
	await _test_pits_and_shells()
	await _test_honey()
	await _test_bath()
	await _test_bells_and_pip()
	await _test_events()
	await _test_map()
	await _test_steering()
	await _test_reload()
	_world.queue_free()
	await process_frame
	_save.set("_dirty", false)
	for suffix: String in ["", ".bak"]:
		DirAccess.remove_absolute(TEST_SAVE + suffix)
	print("=== Wilds Complete: %d passed, %d failed ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _load_world() -> void:
	_world = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	_world.set("show_title", false)
	root.add_child(_world)
	var refs: Dictionary = _world.call("get_scene_refs")
	_player = refs["player"]
	_router = refs["input_router"]
	_silk = refs["silk"]
	_game = refs["director"]
	_dialogue = refs["dialogue"]
	_items = _game.get("items")
	(refs["weather"] as Node).call("set_auto_cycle", false)
	_wilds = _game.get("wilds")
	_events = _game.get("events")
	_events.set("_wait", 9999.0)
	await _frames(40)


func _frames(count: int) -> void:
	for i: int in count:
		await physics_frame


func _press(action: StringName, down: bool) -> void:
	_router.call("set_virtual_action", action, down)


func _stick(dir: Vector2) -> void:
	_router.set("stick_active", dir != Vector2.ZERO)
	_router.set("stick_origin", Vector2.ZERO)
	_router.set("stick_pos", dir * 92.0)


func _put(at: Vector3) -> void:
	_router.call("clear_runtime_input")
	_player.call("teleport", at + Vector3.UP)


func _ground(x: float, z: float) -> Vector3:
	return Vector3(x, _world.call("sample_height", x, z), z)


func _state(id: String) -> int:
	return _game.call("quest_state", id)


# Reads a whole conversation, then takes `choice` if one is offered.
func _read(choice: int = 0) -> void:
	for i: int in 40:
		if not _dialogue.call("is_open"):
			return
		var offered: Array = _dialogue.get("_choices")
		if int(_dialogue.get("_index")) == (_dialogue.get("_lines") as Array).size() - 1 and not offered.is_empty():
			_dialogue.call("_finish", choice)
			return
		_dialogue.call("advance")


func _talk(id: String, choice: int = 0) -> void:
	_put((_game.get("npcs")[id] as Node3D).position + Vector3(3.0, 0.0, 0.0))
	await _frames(3)
	_game.call("talk", id)
	_check(_dialogue.call("is_open") and paused, "%s speaks and the game waits" % id)
	_read(choice)
	await _frames(2)


func _flags() -> Array:
	return (_save.call("get_game") as Dictionary)["flags"]


# Marks a favour done, as if it had been played.
func _finish(id: String) -> void:
	((_save.call("get_game") as Dictionary)["quests"] as Dictionary)[id] = {"s": READY, "n": 1}
	_game.call("complete", id)


func _stat(id: String) -> float:
	return _game.call("get_stat", id)


# Puts the beetle on the solid surface closest to a pickup, walls and ceilings
# included, the way a climbing player would arrive.
func _reach(kind: String, index: int) -> void:
	var goal: Vector3 = (_wilds.call("get_pickup", kind, index) as Node3D).global_position
	var space: PhysicsDirectSpaceState3D = _player.get_world_3d().direct_space_state
	_put(_ground(100.0, 0.0))
	await _frames(2)
	var spot: Vector3 = Vector3.INF
	var up: Vector3 = Vector3.UP
	for i: int in 600:
		var y: float = 1.0 - 2.0 * (float(i) + 0.5) / 600.0
		var turn: float = float(i) * 2.39996
		var ray: Vector3 = Vector3(cos(turn) * sqrt(1.0 - y * y), y, sin(turn) * sqrt(1.0 - y * y)) * 8.0
		var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(goal, goal + ray))
		if not hit.is_empty() and goal.distance_to(hit["position"]) < goal.distance_to(spot):
			spot = hit["position"]
			up = hit["normal"]
	_check(spot.is_finite(), "%s %d has something to stand on" % [kind, index])
	_player.set("global_position", spot + up)
	_player.set("current_up", up)
	await _frames(3)
	_check(not (_wilds.call("get_pickup", kind, index) as Node3D).visible, "%s %d can be picked up from there" % [kind, index])


# --- Tests -----------------------------------------------------------------

# A page from 0.3.0: 96 by 96 cells, all of them walked.
func _make_old_save() -> void:
	var bits: PackedByteArray = PackedByteArray()
	bits.resize(1152)
	bits.fill(255)
	var data: Dictionary = _save.call("_default_data")
	data["explored"] = Marshalls.raw_to_base64(bits)
	data["landmarks"] = ["moss_home"]
	(data["game"] as Dictionary)["milestones"] = 4
	((data["game"] as Dictionary)["stats"] as Dictionary)["explored"] = 100.0
	_save.set("data", data)


func _test_old_page() -> void:
	var map: Node = (_world.call("get_scene_refs") as Dictionary)["herbarium_map"]
	var share: float = map.call("get_explored_share")
	_check(share > 0.2 and share < 0.3, "a 0.3.0 map keeps its place on the wider page (%.2f)" % share)
	_check(map.call("is_explored", Vector2(200.0, 200.0)) and not map.call("is_explored", Vector2(300.0, 0.0)), "with the far garden still blank")
	_check(_stat("explored") < 40.0, "explored milestones count from the new size")


func _test_ground() -> void:
	for spot: Vector2 in [Vector2(470.0, 470.0), Vector2(-470.0, -470.0), Vector2(300.0, -440.0)]:
		_put(_ground(spot.x, spot.y))
		await _frames(30)
		_check(_player.get("move_state") == SURFACE, "solid ground at %s" % spot)
	_put(_ground(476.0, 100.0))
	_player.set("global_position", Vector3(600.0, 5.0, 100.0))
	await _frames(3)
	_check(_player.global_position.x < 478.0, "the hedge keeps the beetle in")


func _test_places() -> void:
	var points: Dictionary = (_world.get("farlands") as Node).get("points")
	for beacon: Node3D in _world.call("get_beacons"):
		if not points.has(beacon.get("beacon_id")):
			continue
		_check(beacon.global_position.distance_to(points[beacon.get("beacon_id")]) < 12.0, "%s marks its place" % beacon.get("beacon_id"))
		beacon.call("complete_discovery")
	await _frames(3)
	_check(_stat("far") == 8.0 and _stat("outer") == 0.0, "far places have a count of their own")
	_check(_state("seven_places") != READY, "and do not count as the first seven")


func _test_people_stand_free() -> void:
	var space: PhysicsDirectSpaceState3D = _player.get_world_3d().direct_space_state
	for id: String in ["hobb", "fitch", "graphite", "amber", "sift", "wick", "tansy"]:
		var npc: Node3D = _game.get("npcs")[id]
		var under: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(npc.position + Vector3.UP * 3.0, npc.position + Vector3.DOWN * 4.0))
		_check(not under.is_empty() and absf((under["position"] as Vector3).y - npc.position.y) < 1.6, "%s stands on something" % id)
		_put(npc.position + Vector3(0.0, 0.0, 4.5))
		await _frames(20)
		_check(_game.call("get_talk_target") == id, "%s can be reached" % id)


func _test_camps() -> void:
	var spot: Vector3 = _wilds.call("get_camp", 1)
	_check(not _wilds.call("is_pitched", 1) and not _game.call("travel", "camp_1"), "no lift to a camp nobody pitched")
	_put(spot + Vector3(7.0, 0.0, 7.0))
	await _frames(20)
	_check(_wilds.call("is_pitched", 1) and _flags().has("camp_1"), "walking into a camp pitches it")
	_check(_game.call("get_talk_target") == "tent" and _game.call("is_at_camp"), "and it is a place to rest")
	_game.call("_talk_nearest")
	_check(_dialogue.call("is_open"), "the tent offers sleep")
	_read(99)
	# A faint far out wakes at the nearest camp, not at home.
	_put(_ground(300.0, 220.0))
	await _frames(4)
	_game.set("_fainting", 0.0)
	await _frames(170)
	_check(_player.global_position.distance_to(spot) < 22.0, "a faint wakes at the nearest camp")
	_check(_player.get("move_state") == SURFACE, "on its feet")


func _test_lookouts() -> void:
	var map: Node = (_world.call("get_scene_refs") as Dictionary)["herbarium_map"]
	var before: float = map.call("get_explored_share")
	var lookout: Node3D = _wilds.call("get_lookout", 0)
	_put(lookout.position + Vector3.DOWN * 4.0)
	await _frames(20)
	_check(_player.get("move_state") == SURFACE and lookout.position.y - _player.global_position.y < 7.0, "there is room to stand on a pencil")
	_press(&"survey", true)
	await _frames(130)
	_press(&"survey", false)
	_check(lookout.get("done") and _flags().has("lookout_0"), "the view can be drawn")
	_check(float(map.call("get_explored_share")) > before + 0.02, "and fills in the map around it")
	_check(_wilds.call("is_noticed", 2), "chests in sight are noticed")
	await _frames(4)


func _test_chests_and_charms() -> void:
	var charms: Array = (_save.call("get_game") as Dictionary)["charms"]
	for i: int in 18:
		var at: Vector3 = _wilds.call("get_chest", i)
		var found: bool = false
		for turn: int in 8:
			_put(at + Vector3(cos(TAU * float(turn) / 8.0), 0.3, sin(TAU * float(turn) / 8.0)) * 3.4)
			await _frames(14)
			if int(_wilds.call("chest_here", _player.global_position)) == i and _game.call("get_talk_target") == "chest":
				found = true
				break
		_check(found, "chest %d can be reached" % i)
		_game.call("open_chest", i)
	_check(_stat("chests") == 18.0 and charms.size() == 4, "eighteen chests, four charms")
	var worn: Array = (_save.call("get_game") as Dictionary)["worn"]
	_check(worn.size() == 2, "two are worn at once")
	_game.call("wear", "spring")
	if not worn.has("spring"):
		_game.call("wear", "spring")
	_check(worn.size() == 2 and worn.has("spring") and float(_player.get("jump_scale")) > 1.1, "a charm makes room for itself and works")
	_game.call("wear", "spring")
	_check(is_equal_approx(_player.get("jump_scale"), 1.0), "and stops when taken off")
	_game.set("ink", 200)
	await _talk("tansy", 3)
	_check(charms.has("dewbead") and int(_game.get("ink")) == 110, "Tansy sells a charm for ink")
	if not worn.has("dewbead"):
		_game.call("wear", "dewbead")
	_check(int(_game.call("max_hearts")) == 4, "the dew bead is worth a heart")
	_game.call("wear", "dewbead")
	_check(int(_game.get("hearts")) <= 3, "which leaves with it")
	_game.set("ink", 5)
	_check(not _game.call("buy_charm", "needle"), "no ink, no needle")


func _test_wisps() -> void:
	_game.call("accept", "wisps")
	var wisp: Node3D = _wilds.call("get_wisp", 1)
	_put(wisp.position + Vector3(0.0, -2.0, 1.0))
	await _frames(3)
	_check(float(_wilds.get("wisp_left")) > 0.0, "a wisp starts to run")
	await _frames(440)
	_check(float(_wilds.get("wisp_left")) < 0.0 and wisp.visible, "and gets away from the slow")
	_put(_ground(150.0, 200.0))
	await _frames(200)
	_put(wisp.position + Vector3(0.0, -2.0, 1.0))
	await _frames(3)
	for hop: int in 5:
		_player.call("teleport", (_wilds.get("_hops") as PackedVector3Array)[mini(hop, 4)])
		await _frames(70)
	_check(not wisp.visible and _flags().has("wisp_1") and _game.call("quest_count", "wisps") == 1, "keeping up for five hops catches it")
	for index: int in 8:
		_wilds.call("stop_chase")
		var clear: bool = true
		for hop: Vector3 in _wilds.call("_plan_hops", index):
			clear = clear and _wilds.call("_is_open_ground", Vector2(hop.x, hop.z))
		_check(clear, "wisp %d runs over open ground" % index)


func _test_clocks() -> void:
	var at: Vector3 = _wilds.call("get_clock", 0)
	_put(at + Vector3(3.0, 0.0, 0.0))
	await _frames(50)
	_check(_player.global_position.y > at.y + 60.0 and _stat("clocks") == 1.0, "a dandelion clock throws the beetle up")
	_put(at + Vector3(20.0, 0.0, 0.0))
	await _frames(10)


func _test_pits_and_shells() -> void:
	var points: Dictionary = (_world.get("farlands") as Node).get("points")
	var pit: Vector3 = points["pit_1"]
	_put(_ground(pit.x + 11.0, pit.z))
	await _frames(20)
	var before: float = Vector2(_player.global_position.x - pit.x, _player.global_position.z - pit.z).length()
	await _frames(25)
	var after: float = Vector2(_player.global_position.x - pit.x, _player.global_position.z - pit.z).length()
	_check(after < before - 2.0, "sand slides towards the antlion")
	var hearts: int = _game.get("hearts")
	await _frames(110)
	_check(int(_game.get("hearts")) == hearts - 1, "which snaps once")
	_game.call("heal", 9)
	_put(_ground(pit.x + 5.0, pit.z))
	(_world.get("camera") as Node).call("set_orbit_angles", -PI * 0.5, 0.3)
	await _frames(2)
	_stick(Vector2(0.0, -1.0))
	await _frames(130)
	_stick(Vector2.ZERO)
	_check(_player.global_position.x - pit.x > 17.0, "but walking straight out gets out (%.1f)" % (_player.global_position.x - pit.x))
	_game.call("accept", "shells")
	for i: int in 4:
		var shell: Node3D = _wilds.call("get_pickup", "shell", i)
		_check(shell.visible, "shell %d waits" % i)
		_put(shell.position + Vector3.DOWN)
		await _frames(3)
	_check(_state("shells") == READY, "four shells snatched")
	await _talk("sift")
	_check(_state("shells") == DONE, "and handed over")


func _test_honey() -> void:
	_game.call("accept", "honey")
	for i: int in 6:
		await _reach("honey", i)
	_check(_state("honey") == READY, "six drops of honey")
	await _talk("amber")
	_check(_state("honey") == DONE, "for Sister Amber")


func _test_bath() -> void:
	var tea: Vector3 = ((_world.get("farlands") as Node).get("points") as Dictionary)["tea"]
	_game.set("hearts", 1)
	_put(tea)
	await _frames(150)
	_check(int(_game.get("hearts")) >= 2 and _stat("baths") >= 1.0, "a soak in the teacup mends a heart")


func _test_bells_and_pip() -> void:
	var pip: Node3D = _game.get("cricket")
	_put(_ground(150.0, 250.0))
	await _frames(20)
	_press(&"ride", true)
	await _frames(2)
	_press(&"ride", false)
	_check(int(pip.get("mood")) == 0, "no cricket before the bells")
	await _talk("fitch")
	_check(_state("bells") == ACTIVE, "Fitch asks for the bells")
	for i: int in 3:
		var bell: Node3D = _wilds.call("get_pickup", "bell", i)
		_put(bell.position)
		await _frames(4)
	_check(_state("bells") == READY, "three bells")
	await _talk("fitch")
	_check(pip.get("unlocked"), "Pip has his bells on")
	_put(_ground(150.0, 250.0))
	(_world.get("camera") as Node).call("set_orbit_angles", 0.0, 0.3)
	await _frames(20)
	_press(&"ride", true)
	await _frames(2)
	_press(&"ride", false)
	await _frames(110)
	_check(_player.get("mounted"), "Pip comes to the whistle")
	var from: Vector3 = _player.global_position
	_stick(Vector2(0.0, -1.0))
	await _frames(60)
	_check(from.distance_to(_player.global_position) > 32.0, "and is fast (%.0f mm in a second)" % from.distance_to(_player.global_position))
	_stick(Vector2.ZERO)
	await _frames(10)
	_press(&"ride", true)
	await _frames(2)
	_press(&"ride", false)
	await _frames(5)
	_check(not _player.get("mounted") and pip.visible, "hopping off leaves him waiting")
	# Walls are for people with no ambition.
	var pencil: Vector3 = Vector3(196.0, 0.0, 266.0)
	_put(_ground(pencil.x, pencil.z + 16.0))
	await _frames(10)
	pip.call("_mount")
	_stick(Vector2(0.0, -1.0))
	await _frames(90)
	_stick(Vector2.ZERO)
	_check(not _player.get("mounted"), "Pip does not climb")
	pip.call("send_away")
	_check(_stat("ride") > 25.0, "the ride is counted")


func _test_events() -> void:
	_put(_ground(150.0, 250.0))
	await _frames(10)
	for kind: String in ["star", "seedfall", "thief", "snail"]:
		var done: float = _stat("events")
		_events.set("enabled", true)
		_events.call("start", kind)
		_check(_events.get("current") == kind and (_events.call("get_spot") as Vector3).is_finite(), "%s begins" % kind)
		await _frames(100)
		for i: int in 60:
			if (_events.get("current") as String).is_empty():
				break
			if kind == "seedfall":
				for item: Node3D in _events.call("get_seeds"):
					if item.visible:
						_player.set("global_position", item.global_position)
						break
			else:
				_player.set("global_position", (_events.call("get_spot") as Vector3) + Vector3.DOWN * 3.0)
			_player.set("velocity", Vector3.ZERO)
			await _frames(2)
		_check(_stat("events") == done + 1.0, "%s can be won" % kind)
	_events.call("start", "star")
	_events.set("time_left", 0.01)
	await _frames(3)
	_check((_events.get("current") as String).is_empty(), "an event left alone fades")
	_events.set("_wait", 9999.0)


func _test_map() -> void:
	var map: Node = (_world.call("get_scene_refs") as Dictionary)["herbarium_map"]
	_put(_ground(150.0, 250.0))
	await _frames(5)
	_world.call("_on_toggle_map")
	await process_frame
	await process_frame
	_check(map.get("visible") and (map.get("_contours") as Array).size() == 14, "the map opens with its contours")
	for zoom: int in 3:
		map.call("zoom_by", -2)
		map.call("zoom_by", zoom)
		var world: Vector2 = Vector2(170.0, 270.0)
		_check((map.call("_to_world", map.call("_to_page", world)) as Vector2).distance_to(world) < 0.1, "zoom %d maps both ways" % zoom)
	map.call("zoom_by", 2)
	map.call("_look_at", Vector2(150.0, 250.0))
	var spot: Vector2 = Vector2(186.0, 230.0)
	map.call("pick_at", map.call("_to_page", spot))
	_check((_game.call("get_pin") as Vector2).distance_to(spot) < 1.0, "a tap on empty paper sets a pin")
	map.call("_look_at", Vector2(238.0, 256.0))
	map.call("pick_at", map.call("_to_page", Vector2(238.0, 256.0)))
	_check(map.get("_picked") == "camp_1", "a pitched camp can be picked")
	map.call("close_map")
	await _frames(3)
	var kinds: Array[String] = []
	for mark: Dictionary in _game.call("_compass_marks"):
		kinds.append(mark["kind"])
	_check(kinds.has("pin") and kinds.has("camp"), "the compass shows pin and camp")
	_put(_ground(spot.x, spot.y))
	await _frames(8)
	_game.call("_compass_marks")
	_check(not (_game.call("get_pin") as Vector2).is_finite(), "reaching the pin takes it off")
	_check(_game.call("get_travel_problem") is String, "lifts answer")
	_finish("pollen")
	_put(_ground(150.0, 250.0))
	await _frames(20)
	_check(_game.call("travel", "camp_1"), "Marigold flies to camps")
	await _frames(200)
	_check(_player.global_position.distance_to(_wilds.call("get_camp", 1)) < 40.0, "and lands there")


# Walking on after climbing over a root must follow the camera again.
func _test_steering() -> void:
	_put(_ground(150.0, 250.0))
	(_world.get("camera") as Node).call("set_orbit_angles", 0.0, 0.3)
	await _frames(10)
	_stick(Vector2(0.0, -1.0))
	await _frames(5)
	_player.set("_ref_fwd", Vector3.BACK)
	await _frames(60)
	var from: Vector3 = _player.global_position
	await _frames(30)
	_stick(Vector2.ZERO)
	_check(_player.global_position.z < from.z - 5.0, "the stick never stays reversed on level ground")


func _test_reload() -> void:
	_game.call("set_pin", Vector2(10.0, 20.0))
	_save.call("flush")
	_world.queue_free()
	await _frames(3)
	_save.set("data", _save.call("_default_data"))
	_save.call("load_from_path", TEST_SAVE)
	await _load_world()
	_check(_wilds.call("is_pitched", 1) and _wilds.call("is_open", 5) and _wilds.call("get_lookout", 0).get("done"), "camps, chests and views survive a reload")
	_check((_game.get("cricket") as Node).get("unlocked") and _game.call("owns_charm", "dewbead"), "and so do Pip and the charms")
	_check((_game.call("get_pin") as Vector2) == Vector2(10.0, 20.0), "and the pin")
	_check(_save.call("get_game")["pin"] is Array, "pin is kept as a list")

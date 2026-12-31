extends SceneTree
## Plays the game layer: quests, the field guide, dangers, upgrades, trials,
## the Great Gap, menus and saves.
##   godot --headless --fixed-fps 60 --path . --script res://tests/game_test.gd

const TEST_SAVE: String = "user://game_test_save.json"
const SURFACE: int = 0
const SILK_WALK: int = 1
const AIRBORNE: int = 2
const TUCK: int = 5
const ACTIVE: int = 1
const READY: int = 2
const DONE: int = 3
const SNARED: int = 5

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
	_test_old_save()
	_save.set("data", _save.call("_default_data"))
	await _load_world()
	await _test_first_quest()
	await _test_tuck_and_shy()
	await _test_guide()
	await _test_items()
	await _test_flowers_and_air()
	await _test_spider()
	await _test_hearts()
	await _test_bird_and_rain()
	_test_chord()
	_test_workshop()
	await _test_trials()
	await _test_gap()
	await _test_menus()
	await _test_reload()
	_world.queue_free()
	await process_frame
	_save.set("_dirty", false)
	for suffix: String in ["", ".bak"]:
		DirAccess.remove_absolute(TEST_SAVE + suffix)
	print("=== Game Complete: %d passed, %d failed ===" % [_passed, _failed])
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


# --- Tests -----------------------------------------------------------------

func _test_old_save() -> void:
	var file: FileAccess = FileAccess.open(TEST_SAVE, FileAccess.WRITE)
	file.store_string('{"version": 1, "landmarks": ["moss_home"], "curios": [], "silk_lines": [], "explored": "", "settings": {"vol_sfx": 0.5}}')
	file.close()
	_check(_save.call("load_from_path", TEST_SAVE), "a version 1 save loads")
	_check(_save.call("is_landmark_discovered", "moss_home") and int(_save.call("get_game")["ink"]) == 0, "it keeps places and gains empty game progress")
	file = FileAccess.open(TEST_SAVE, FileAccess.WRITE)
	file.store_string('{"version": 2, "game": {"ink": "many", "guide": 7, "quests": [], "mood": 2.0, "stats": {"bounce": 3}}}')
	file.close()
	_save.call("load_from_path", TEST_SAVE)
	var game: Dictionary = _save.call("get_game")
	_check(game["ink"] is int and game["guide"] is Array and game["quests"] is Dictionary and game["mood"] == 2, "wrong types in a save are ignored")


func _test_first_quest() -> void:
	_check((_game.get("npcs") as Dictionary).size() == 20 and (_game.get("critters") as Dictionary).size() == 43, "20 characters and 43 critters")
	_put((_game.get("npcs")["bramble"] as Node3D).position + Vector3(3.0, 0.0, 1.0))
	await _frames(5)
	_check(_game.call("get_talk_target") == "bramble", "Bramble is in talking range")
	_press(&"survey", true)
	await _frames(5)
	_press(&"survey", false)
	await _frames(3)
	_check(_dialogue.call("is_open"), "tapping the pen talks")
	_read()
	await _frames(2)
	_check(not paused and _state("first_ink") == ACTIVE, "first quest accepted")
	_check(_state("seven_places") == 0 and _state("seeds") == 0, "nothing else accepted")
	_press(&"survey", true)
	await _frames(140)
	_press(&"survey", false)
	await _frames(2)
	_check(_state("first_ink") == READY, "charting the camp completes the goal")
	_check(int(_game.get("ink")) == 25, "a landmark pays ink")
	await _talk("bramble")
	_check(_state("first_ink") == DONE and int(_game.get("ink")) == 55, "reward handed over, and a first heart")
	await _talk("bramble")
	_check(_state("seven_places") == ACTIVE and int(_game.call("quest_count", "seven_places")) == 1, "the camp already counts toward seven places")


func _test_tuck_and_shy() -> void:
	_put(_ground(0.0, 2.0))
	await _frames(10)
	_press(&"rappel", true)
	await _frames(45)
	_check(_player.get("move_state") == TUCK and _player.call("is_hidden"), "holding the button tucks in")
	_press(&"rappel", false)
	await _frames(4)
	_check(_player.get("move_state") == SURFACE, "letting go stands up")
	_check(absf(float(_player.call("walk_speed")) - 21.0) < 0.01, "walks at 21, down from 46")
	_save.call("set_setting", "walk_speed", 0.6)
	_check(absf(float(_player.call("walk_speed")) - 12.6) < 0.01, "speed slider reaches the beetle")
	_save.call("set_setting", "walk_speed", 1.0)
	var hopper: Node3D = _game.get("critters")["grasshopper"]
	hopper.set("_timer", 50.0)
	_put(hopper.position + Vector3(12.0, 0.0, 0.0))
	var before: Vector3 = hopper.position
	await _frames(20)
	_check(hopper.position.distance_to(before) < 0.1, "a shy one ignores a still beetle")
	_player.velocity = Vector3(20.0, 0.0, 0.0)
	hopper.call("_tick_hop", 0.016, true)
	await _frames(60)
	_check(hopper.position.distance_to(before) > 8.0, "and leaps away from a rush")


func _test_guide() -> void:
	var clover: Node3D = _game.get("critters")["clover"]
	_put(clover.position + Vector3(5.0, 0.0, 0.0))
	await _frames(5)
	_press(&"survey", true)
	await _frames(115)
	_press(&"survey", false)
	_check(clover.call("is_discovered") and (_save.call("get_game")["guide"] as Array).has("clover"), "holding the pen sketches the clover")
	var moth: Node3D = _game.get("critters")["moth"]
	_check(not moth.visible and not moth.call("is_sketchable"), "the moth is away by day")
	(_world.get("weather") as Node).call("set_mood", 4, true)
	await _frames(150)
	_check(moth.visible and moth.call("is_sketchable"), "and out at night")
	(_world.get("weather") as Node).call("set_mood", 1, true)
	var hidden: PackedStringArray = PackedStringArray()
	for id: String in _game.get("critters"):
		var at: Vector3 = (_game.get("critters")[id] as Node3D).position
		if at.y < _ground(at.x, at.z).y - 0.6:
			hidden.append(id)
	_check(hidden.is_empty(), "nothing is buried %s" % ", ".join(hidden))
	var aphid: Node3D = _game.get("critters")["aphid"]
	_put(_ground(-22.0, 4.0))
	await _frames(10)
	_check(aphid.position.y > _ground(-22.0, 12.0).y + 8.0, "the aphid sits up on its blade")


func _test_items() -> void:
	var ink: int = _game.get("ink")
	_put((_items.get("_bead_home") as PackedVector3Array)[5])
	await _frames(4)
	_check(int(_game.get("ink")) >= ink + 3, "beads give ink")
	await _talk("tik")
	for node: Node3D in _items.get("_seeds"):
		_check(node.visible, "seed is out")
		_put(node.position)
		await _frames(4)
	_check(_state("seeds") == READY, "six seeds gathered")
	await _talk("tik")
	_check(_state("seeds") == DONE, "Tik is satisfied")
	await _talk("pell")
	for node: Node3D in _items.get("_letters"):
		_player.global_position = node.position + Vector3(0.0, 0.0, 4.0)
		await _frames(3)
	_check(_state("letters") == READY, "three letters delivered")
	await _talk("pell")
	await _talk("dot")
	for i: int in 4:
		_put((_items.get("_larvae")[i] as Node3D).position + Vector3(2.0, 0.0, 0.0))
		await _frames(3)
	_check(int(_items.get("following")) == 4, "four larvae follow")
	_put((_game.get("npcs")["dot"] as Node3D).position + Vector3(4.0, 0.0, 0.0))
	await _frames(4)
	_check(_state("larvae") == READY, "larvae are home")
	await _talk("dot")
	await _talk("luma")
	_check(float(_items.get("glow")) > 40.0, "Luma lends her glow")
	for node: Node3D in _items.get("_lanterns"):
		_put(_ground(node.position.x + 3.0, node.position.z))
		await _frames(3)
	_check(_state("lanterns") == READY, "five lanterns lit")
	await _talk("luma")


func _test_flowers_and_air() -> void:
	await _talk("marigold")
	for i: int in 6:
		_put(_items.call("get_flower_top", i))
		await _frames(24)
		if i == 0:
			var from: float = (_items.call("get_flower_top", 0) as Vector3).y
			var top: float = _player.global_position.y
			for step: int in 40:
				await physics_frame
				top = maxf(top, _player.global_position.y)
			_check(top - from > 25.0, "a flower throws the beetle high (%.0f)" % (top - from))
	_check(_state("pollen") == READY, "five flowers pollinated")
	await _talk("marigold")
	var warm: Vector3 = _ground(28.0, -52.0)
	_player.global_position = warm + Vector3.UP * 20.0
	_player.call("launch", Vector3.ZERO)
	_press(&"jump", true)
	await _frames(70)
	_check(_player.global_position.y > warm.y + 30.0, "gliding in warm air climbs (%.0f)" % (_player.global_position.y - warm.y))
	_press(&"jump", false)
	_put(_ground(-34.0, -74.0))
	await _frames(12)
	_check(float(_player.get("float_time")) > 5.0 and _player.get("move_state") == AIRBORNE, "thistledown carries the beetle")


func _test_spider() -> void:
	await _talk("weft")
	var spider: Node3D = _game.get("spiders")[0]
	var home: Vector3 = spider.get("home")
	_put(_ground(home.x + 20.0, home.z))
	spider.position = _ground(home.x, home.z)
	spider.set("_timer", 0.0)
	await _frames(20)
	_check(spider.call("is_hunting"), "the spider notices the beetle")
	_press(&"rappel", true)
	await _frames(60)
	_check(not spider.call("is_hunting"), "a tucked beetle bores it")
	_press(&"rappel", false)
	_check(float(_game.call("get_stat", "fooled")) >= 1.0, "fooling it counts")
	# A low line between the two, then let it come.
	spider.position = _ground(home.x - 12.0, home.z)
	_put(_ground(home.x + 16.0, home.z))
	var line: Node3D = _silk.call("create_line", _ground(home.x + 2.0, home.z - 14.0) + Vector3.UP * 2.5, _ground(home.x + 2.0, home.z + 14.0) + Vector3.UP * 2.5)
	spider.set("_timer", 0.0)
	var caught: bool = false
	for i: int in 420:
		await physics_frame
		if int(spider.get("hunt")) == SNARED:
			caught = true
			break
	_check(line != null and caught, "a low line snares it")
	_check(_state("snare") == READY and spider.call("is_sketchable"), "the quest counts it, and it can be sketched")
	spider.call("complete_discovery")
	_check((_save.call("get_game")["guide"] as Array).has("spider"), "spider in the guide")
	await _talk("weft")
	_silk.call("reel_last_line")
	_save.call("set_setting", "peaceful", true)
	spider.call("_set_hunt", 0, 0.0)
	_put(_ground(home.x + 12.0, home.z))
	await _frames(40)
	_check(not spider.call("is_hunting"), "peaceful lawns have no hunters")
	_save.call("set_setting", "peaceful", false)


func _test_hearts() -> void:
	_put(_ground(0.0, 40.0))
	_game.set("hearts", 3)
	_game.set("_grace", 0.0)
	_game.call("hurt", _player.global_position + Vector3.RIGHT * 2.0, "test")
	_game.call("hurt", _player.global_position, "test")
	_check(int(_game.get("hearts")) == 2 and _player.get("move_state") == AIRBORNE, "a hit costs one heart, then there is a pause")
	_player.call("apply_dew_splash", 0.5)
	_check(int(_game.get("hearts")) == 3, "dew heals")
	for i: int in 3:
		_game.set("_grace", 0.0)
		_game.call("hurt", _player.global_position + Vector3.RIGHT, "test")
	await _frames(200)
	var camp: Vector3 = _ground(8.0, -6.0)
	_check(int(_game.get("hearts")) == 3 and _player.global_position.distance_to(camp) < 12.0, "fainting wakes the beetle at camp with full hearts")


func _test_bird_and_rain() -> void:
	var sky: Node = _game.get("hazards")
	_put(_ground(-10.0, 8.0))
	_game.set("_grace", 0.0)
	sky.call("call_bird")
	await _frames(390)
	_check(int(_game.get("hearts")) == 2, "the finch hits a beetle in the open")
	_game.call("heal", 5)
	_put(_ground(-10.0, 8.0))
	await _frames(20)
	_game.set("_grace", 0.0)
	sky.call("call_bird")
	_press(&"rappel", true)
	await _frames(390)
	_press(&"rappel", false)
	_check(int(_game.get("hearts")) == 3, "and misses a pebble")
	(_world.get("weather") as Node).call("set_mood", 3, true)
	await _frames(400)
	_check(int(_game.get("hearts")) == 3, "rain drops never cost hearts")
	(_world.get("weather") as Node).call("set_mood", 1, true)


func _test_chord() -> void:
	_game.call("accept", "chord")
	var a: Vector3 = Vector3(-30.0, 60.0, 0.0)
	for span: float in [20.0, 45.0]:
		_silk.call("create_line", a, a + Vector3.RIGHT * span)
	_check(int(_game.call("quest_count", "chord")) == 2, "two notes of the chord")
	_silk.call("create_line", a, a + Vector3.RIGHT * 80.0)
	_check(_state("chord") == READY, "three lengths make the chord")
	_game.call("complete", "chord")
	while _silk.call("get_line_count") > 0:
		_silk.call("reel_last_line")


func _test_workshop() -> void:
	_game.set("ink", 20)
	_check(not _game.call("buy", "spool"), "too little ink buys nothing")
	_game.set("ink", 2000)
	for id: String in ["spool", "wings", "feet", "shell", "hooks", "eye"]:
		for i: int in 3:
			_check(_game.call("buy", id), "buys %s %d" % [id, i + 1])
		_check(not _game.call("buy", id), "%s stops at three" % id)
	_check(is_equal_approx(float(_silk.get("max_spool")), 200.0) and int(_game.call("max_hearts")) == 6, "spool and hearts grow")
	_check(is_equal_approx(float(_player.get("glide_fall")), 13.0) and is_equal_approx(float(_player.get("speed_scale")), 1.3), "wings and feet improve")


func _test_trials() -> void:
	var trials: Node = _game.get("trials")
	for course: int in 3:
		var points: PackedVector3Array = trials.call("get_points", course)
		trials.set("_cooldown", 0.0)
		for point: Vector3 in points:
			_player.global_position = point
			_player.velocity = Vector3.ZERO
			await _frames(2)
		_check(not trials.call("is_running"), "trial %d finishes" % course)
	_check((_save.call("get_game")["trials"] as Dictionary).size() == 3 and (_save.call("get_game")["feats"] as Array).has("racer"), "three golds earn the feat")
	trials.set("_cooldown", 0.0)
	_player.global_position = (trials.call("get_points", 0) as PackedVector3Array)[0]
	await _frames(2)
	_check(trials.call("is_running"), "a trial starts at its gate")
	trials.set("clock", 100.0)
	await _frames(2)
	_check(not trials.call("is_running"), "and times out")


func _test_gap() -> void:
	for beacon: Node in _world.call("get_beacons"):
		beacon.call("complete_discovery")
	_check(_state("seven_places") == READY, "all seven places charted")
	await _talk("bramble")
	await _talk("bramble")
	for id: String in _game.get("critters"):
		if (_save.call("get_game")["guide"] as Array).size() < 12:
			_game.get("critters")[id].call("complete_discovery")
	_check(_state("field_guide") == READY, "twelve sketches")
	await _talk("bramble")
	await _talk("bramble")
	_check(_state("great_gap") == ACTIVE, "the last page is open")
	await _talk("marigold", 0)
	await _frames(5)
	_check(_game.get("on_the_gap") and _player.global_position.y > 340.0 and _player.get("move_state") == SURFACE, "Marigold carries the beetle to the spout")
	# Take the real shot: anchor at the feet, then aim at the table.
	var camera: Camera3D = _world.get("camera")
	_check(_silk.call("try_anchor_action", camera, _player.call("get_silk_anchor_fallback")), "anchors at the spout")
	var strung: bool = false
	for pitch: int in 40:
		camera.call("set_orbit_angles", 0.0, 0.1 - 0.015 * float(pitch))
		camera.call("snap_to_target")
		if _silk.call("_aim", camera) and _silk.call("_span_problem", _silk.get("_pending_anchor"), (_silk.get("_hit") as PhysicsIntersectRayResult3D).position) == "":
			strung = _silk.call("try_anchor_action", camera, _player.global_position)
			if strung:
				break
	_check(strung, "the line reaches the table")
	if not strung:
		return
	var line: Node3D = (_silk.call("get_lines") as Array).back()
	_player.call("teleport", (line.get("anchor_a") as Vector3) + Vector3.UP)
	camera.call("set_orbit_angles", 0.0, 0.2)
	_game.set("_gust_clock", 0.0)
	_stick(Vector2.UP)
	var rode: bool = false
	var thrown: bool = false
	var landed: bool = false
	for i: int in 2400:
		var beat: float = fposmod(float(_game.get("_gust_clock")), 9.0)
		_stick(Vector2.ZERO if beat > 6.9 else Vector2.UP)
		await physics_frame
		rode = rode or _player.get("move_state") == SILK_WALK
		thrown = thrown or (rode and _player.global_position.y < 340.0)
		if _player.global_position.y > 416.5 and _player.get("move_state") == SURFACE:
			landed = true
			break
	_stick(Vector2.ZERO)
	_check(rode and not thrown and landed, "walks the silk to the table top, pausing for gusts")
	_player.call("teleport", (_game.get("_table") as Node3D).position + Vector3(2.0, 0.0, 4.0))
	await _frames(5)
	_press(&"survey", true)
	await _frames(200)
	_press(&"survey", false)
	_check(_dialogue.call("is_open") and _state("great_gap") == READY, "charting the table shows the ending")
	_dialogue.call("_finish", 0)
	await _frames(3)
	_game.call("talk", "marigold")
	_read(0)
	await _frames(5)
	_check(not _game.get("on_the_gap") and _player.global_position.y < 150.0, "and Marigold drops the beetle over the lawn")
	for i: int in 400:
		await physics_frame
		if _player.get("move_state") == SURFACE:
			break
	_check(_player.get("move_state") == SURFACE and absf(_player.global_position.x) < 477.0, "safely home")
	await _talk("bramble")
	_check(_state("great_gap") == DONE, "Bramble hears the end of the story")
	# Falling from the line comes back to the spout.
	_game.call("start_gap")
	await _frames(3)
	_player.global_position += Vector3(0.0, 0.0, -50.0)
	_player.call("launch", Vector3.ZERO)
	await _frames(160)
	_check(_player.global_position.y > 340.0, "a fall returns to the spout")
	_game.call("leave_gap")
	await _frames(200)


func _test_menus() -> void:
	var journal: Node = _world.get("journal")
	_world.call("_on_toggle_journal")
	_check(journal.call("is_open") and paused, "journal opens and pauses")
	for tab: int in 4:
		journal.call("_show_tab", tab)
		await process_frame
	for entry: String in ["marble", "clover", "spider", "sundew"]:
		journal.set("_entry", entry)
		journal.call("_show_entry")
		await process_frame
	_world.call("_on_pause_requested")
	await process_frame
	_check(not paused, "back closes it")
	_put(_ground(3.6, -9.6))
	await _frames(3)
	_game.call("_offer_rest")
	_read(3)
	await _frames(3)
	_check((_world.get("weather") as Node).call("get_mood") == 4, "resting in the tent brings night")
	_world.call("_on_toggle_map")
	_check(paused, "map opens")
	_world.call("_on_toggle_map")


func _test_reload() -> void:
	_save.call("flush")
	_world.queue_free()
	await _frames(3)
	_save.set("data", _save.call("_default_data"))
	_save.call("load_from_path", TEST_SAVE)
	await _load_world()
	_check(_state("great_gap") == DONE and _state("seeds") == DONE, "quests survive a restart")
	_check(is_equal_approx(float(_silk.get("max_spool")), 200.0) and int(_game.call("max_hearts")) == 6, "upgrades survive a restart")
	_check((_world.get("weather") as Node).call("get_mood") == 4, "so does the hour")
	_check((_game.get("critters")["clover"] as Node).call("is_discovered"), "and the guide")

extends SceneTree
## Plays what makes wandering fun: rolling, the 36 hidelings, the way-finder,
## lively music, and the long evening that ends the story.
##   godot --headless --fixed-fps 60 --path . --script res://tests/play_test.gd

const TEST_SAVE: String = "user://play_test_save.json"
const ACTIVE: int = 1
const READY: int = 2
const DONE: int = 3
const TUCK: int = 5
const AIRBORNE: int = 2

var _passed: int = 0
var _failed: int = 0
var _world: Node
var _player: CharacterBody3D
var _router: Node
var _game: Node
var _dialogue: Node
var _camera: Node
var _save: Node
var _hide: Node3D
var _giant: Node3D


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
	_quests()["first_ink"] = {"s": DONE, "n": 1}
	# No hunters, so that standing still is safe.
	((_save.get("data") as Dictionary)["settings"] as Dictionary)["peaceful"] = true
	await _load_world()
	await _test_roll()
	await _test_strike()
	await _test_way()
	await _test_offers()
	await _test_hidelings()
	await _test_giant_waits()
	await _test_evening()
	await _test_reload()
	_world.queue_free()
	await process_frame
	_save.set("_dirty", false)
	for suffix: String in ["", ".bak"]:
		DirAccess.remove_absolute(TEST_SAVE + suffix)
	print("=== Play Complete: %d passed, %d failed ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _quests() -> Dictionary:
	return (_save.call("get_game") as Dictionary)["quests"]


func _state(id: String) -> int:
	return _game.call("quest_state", id)


func _load_world() -> void:
	_world = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	_world.set("show_title", false)
	root.add_child(_world)
	var refs: Dictionary = _world.call("get_scene_refs")
	_player = refs["player"]
	_router = refs["input_router"]
	_camera = refs["camera"]
	_game = refs["director"]
	_dialogue = refs["dialogue"]
	(refs["weather"] as Node).call("set_auto_cycle", false)
	_hide = _game.get("hidelings")
	_giant = _game.get("giant")
	(_game.get("events") as Node).set("_wait", 9999.0)
	await _frames(30)


func _frames(count: int) -> void:
	for i: int in count:
		await physics_frame


func _stick(dir: Vector2) -> void:
	_router.set("touch_mode", true)
	_router.set("stick_active", dir != Vector2.ZERO)
	_router.set("stick_origin", Vector2.ZERO)
	_router.set("stick_pos", dir * 92.0)


func _tuck(on: bool) -> void:
	_router.call("set_virtual_action", &"rappel", on)


func _put(at: Vector2, yaw: float = 0.0) -> void:
	_player.call("teleport", Vector3(at.x, float(_world.call("sample_height", at.x, at.y)) + 1.0, at.y))
	_camera.call("set_orbit_angles", yaw, 0.3)
	await _frames(20)


# Accepts whatever is said, picking the first answer.
func _talk(id: String, answer: int = 0) -> void:
	_game.call("talk", id)
	for i: int in 8:
		if not _dialogue.call("is_open"):
			break
		_dialogue.call("_finish", answer)
		await _frames(2)


func _test_roll() -> void:
	await _put(Vector2(60.0, 120.0), 3.0)
	_tuck(true)
	await _frames(60)
	_check(_player.get("move_state") == TUCK and not bool(_player.call("is_rolling")) and _player.call("is_hidden"), "tucking in on the spot is still a pebble")
	_tuck(false)
	await _frames(5)
	_stick(Vector2.UP)
	await _frames(30)
	var walking: float = _player.velocity.length()
	_tuck(true)
	var fastest: float = 0.0
	for i: int in 200:
		await physics_frame
		fastest = maxf(fastest, _player.velocity.length())
	_check(_player.call("is_rolling") and fastest > walking * 1.4, "tucking in on the move rolls (walk %.0f, roll %.0f)" % [walking, fastest])
	_check(not bool(_player.call("is_hidden")), "a rolling beetle fools nobody")
	_check(float(_game.call("get_stat", "rolled")) > 40.0, "rolling is counted")
	var before: float = _player.velocity.length()
	_router.call("set_virtual_action", &"jump", true)
	await _frames(3)
	_router.call("set_virtual_action", &"jump", false)
	_check(_player.get("move_state") == AIRBORNE and Vector2(_player.velocity.x, _player.velocity.z).length() > before * 0.8, "a jump keeps the speed of the roll")
	_tuck(false)
	_stick(Vector2.ZERO)
	await _frames(120)
	_check(_player.velocity.length() < 2.0, "and it ends standing still")
	# Everywhere on the lawn a roll must end on its feet.
	var lost: int = 0
	for i: int in 12:
		var angle: float = float(i) * 2.1
		await _put(Vector2(cos(angle), sin(angle)) * (60.0 + 28.0 * float(i)), angle)
		_stick(Vector2.UP)
		_tuck(true)
		await _frames(150)
		_stick(Vector2.ZERO)
		_tuck(false)
		await _frames(60)
		var ground: float = _world.call("sample_height", _player.global_position.x, _player.global_position.z)
		lost += int(_player.global_position.y < ground - 3.0 or not _player.global_position.is_finite())
	_check(lost == 0, "twelve rolls around the garden stay above ground")


func _test_strike() -> void:
	var spider: Node3D = (_game.get("spiders") as Array)[0]
	_game.set("hearts", 3)
	_player.velocity = Vector3.FORWARD * 50.0
	_player.global_position = spider.global_position + Vector3(2.0, 0.5, 0.0)
	_player.emit_signal("rolled", 1.0)
	_check(float(_game.call("get_stat", "bowled")) == 1.0, "a fast roll bowls a spider over")
	_player.velocity = Vector3.ZERO
	await _put(Vector2(0.0, 0.0))


func _test_way() -> void:
	_game.call("accept", "seeds")
	_game.call("accept", "letters")
	var guide: Node3D = _game.get("guide")
	var first: String = _game.call("_tracked_quest")
	_router.call("set_virtual_action", &"task", true)
	await _frames(3)
	_router.call("set_virtual_action", &"task", false)
	_check(guide.visible and _game.call("_tracked_quest") == first, "one tap on the task sends a light ahead")
	await _frames(60)
	var goal: Vector3 = (_game.call("get_objective") as Dictionary)["pos"]
	_check(guide.global_position.distance_to(goal) < _player.global_position.distance_to(goal), "the light leads toward the goal")
	_check((_game.call("_goal_spot", "page") as Vector3).is_finite(), "torn pages have a place to search")
	_game.call("press_task")
	_check(_game.call("_tracked_quest") != first, "a second tap moves to the next task")
	await _frames(460)
	_check(not guide.visible, "the light goes out by itself")


func _test_offers() -> void:
	_quests()["seven_places"] = {"s": DONE, "n": 7}
	await _talk("bramble")
	await _talk("bramble")
	_check(_state("field_guide") == ACTIVE and _state("outer_places") == ACTIVE, "a running favour hides no new one")
	_check(_game.call("_tracked_quest") == "field_guide", "and the story stays in view")
	_quests()["field_guide"] = {"s": DONE, "n": 12}
	_quests()["great_gap"] = {"s": ACTIVE, "n": 0}
	_check(_state("pollen") == 0, "nothing asked of Marigold yet")
	_game.call("talk", "marigold")
	_check((_dialogue.get("_choices") as Array).size() == 3, "she offers the lift, and her own favour beside it")
	_dialogue.call("_finish", 2)
	await _frames(2)
	_dialogue.call("_finish", -1)
	_check(_state("pollen") == ACTIVE, "the favour can still be had")
	await _talk("marigold")
	_check(_game.get("on_the_gap"), "the story gets its lift at once")
	_game.call("leave_gap")
	await _frames(5)


func _test_hidelings() -> void:
	var spots: Array[Vector3] = []
	var kinds: Dictionary = {}
	var close: float = INF
	for i: int in 36:
		var spot: Vector3 = _hide.call("get_spot", i)
		for other: Vector3 in spots:
			close = minf(close, spot.distance_to(other))
		spots.append(spot)
		kinds[_hide.call("kind_of", i)] = int(kinds.get(_hide.call("kind_of", i), 0)) + 1
	_check(kinds.size() == 5 and close > 20.0, "36 hiding places of five kinds, %.0f mm apart or more %s" % [close, kinds])
	# One of each, by playing it.
	var first: Dictionary = {}
	for i: int in 36:
		if not first.has(_hide.call("kind_of", i)):
			first[_hide.call("kind_of", i)] = i
	var ring: int = first[0]
	_player.call("teleport", spots[ring] + Vector3(1.0, 1.0, 0.0))
	await _frames(20)
	_check(_hide.call("is_found", ring), "stepping into the pebble ring finds one")
	var hopper: int = first[1]
	for i: int in 12:
		if _hide.call("is_found", hopper):
			break
		var leaf: Node3D = ((_hide.get("_parts") as Array)[hopper] as Array)[0]
		_player.call("teleport", leaf.global_position + Vector3(1.5, 1.0, 1.5))
		await _frames(45)
	_check(_hide.call("is_found", hopper), "the leaf gives up after three hops")
	var chimes: int = first[2]
	for k: int in [1, 0, 1, 2]:
		if _hide.call("is_found", chimes):
			break
		var bell: Node3D = ((_hide.get("_parts") as Array)[chimes] as Array)[k]
		_player.call("teleport", bell.global_position + Vector3(0.5, 1.0, 1.0))
		await _frames(15)
		if k == 1 and not bool(_hide.call("is_found", chimes)) and int((_hide.get("_state") as Array)[chimes]) == 0:
			print("      the middle bell alone does nothing")
	_check(_hide.call("is_found", chimes), "low, middle, high rings one out")
	var pins: int = first[3]
	await _put(Vector2(spots[pins].x + 3.0, spots[pins].z + 1.0))
	_check(not bool(_hide.call("is_found", pins)), "pins do not fall for a walker")
	_player.set("_rolling", true)
	_player.velocity = Vector3.FORWARD * 40.0
	_hide.call("_tick_pins", pins, spots[pins], 0.016)
	_player.velocity = Vector3.ZERO
	_player.set("_rolling", false)
	await _frames(60)
	_check(_hide.call("is_found", pins), "they do for a roller")
	var bud: int = first[4]
	await _put(Vector2(spots[bud].x + 6.0, spots[bud].z))
	await _frames(170)
	_check(_hide.call("is_found", bud), "the bud opens for a quiet guest")
	_check(int(_hide.call("count")) == 5 and (_hide.get("_crowd") as MultiMesh).visible_instance_count == 5, "the found ones stand at the camp")
	_check(((_save.call("get_game") as Dictionary)["hats"] as Array).has("sprout"), "four of them bring a sprout to wear")


func _test_giant_waits() -> void:
	for id: String in ["great_gap", "supper", "word", "watch"]:
		_quests()[id] = {"s": DONE, "n": 1}
	_game.call("_sync_quests")
	_giant.call("place", 0.6)
	await _put(Vector2(200.0, -60.0))
	_game.call("accept", "giant")
	await _frames(20)
	_check(_giant.global_position.distance_to(_player.global_position) < 250.0, "the giant comes to whoever looks for it")
	_quests()["giant"] = {"s": DONE, "n": 3}
	_game.call("_sync_quests")


func _test_evening() -> void:
	await _put(Vector2(0.0, 0.0))
	await _talk("hazel")
	_check(_state("evening") == ACTIVE, "Hazel wants a party")
	var heart: int = _game.call("max_hearts")
	for i: int in 36:
		if int(_hide.call("count")) >= 18:
			break
		if not bool(_hide.call("is_found", i)):
			_hide.call("_find", i)
	_check(_state("evening") == READY, "a dozen hidelings are enough")
	_check(int(_game.call("max_hearts")) == heart + 1, "eighteen bring a heart")
	var home: Vector3 = ((_game.get("npcs") as Dictionary)["hobb"] as Node3D).position
	await _talk("hazel")
	await _frames(10)
	var party: Node = _game.get("evening")
	_check(party != null and _state("evening") == DONE, "the party begins")
	var far: float = 0.0
	for id: String in _game.get("npcs"):
		far = maxf(far, ((_game.get("npcs") as Dictionary)[id] as Node3D).position.distance_to(_player.global_position))
	_check(far < 40.0, "and everybody came (furthest %.0f mm)" % far)
	for i: int in 60 * 60:
		await physics_frame
		if _dialogue.call("is_open"):
			break
	_check(_dialogue.call("is_open"), "the last page comes up by itself")
	_dialogue.call("_finish", 0)
	await _frames(5)
	_check(_game.get("evening") == null and ((_game.get("npcs") as Dictionary)["hobb"] as Node3D).position.distance_to(home) < 1.0, "in the morning they are home again")


func _test_reload() -> void:
	_save.call("flush")
	_world.queue_free()
	await _frames(3)
	_save.set("data", _save.call("_default_data"))
	_save.call("load_from_path", TEST_SAVE)
	await _load_world()
	_check(int(_hide.call("count")) == 18, "hidelings stay found after a reload")
	_check(is_equal_approx(float(_player.get("roll_drag")), 0.36), "and the longer roll stays learned")

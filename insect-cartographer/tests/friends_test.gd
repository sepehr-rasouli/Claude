extends SceneTree
## Plays what is about people and rewards: voices, friendships, gifts, trinkets,
## ranks, things to wear and bead streaks.
##   godot --headless --fixed-fps 60 --path . --script res://tests/friends_test.gd

const TEST_SAVE: String = "user://friends_test_save.json"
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
var _audio: Node
var _voices: Node
var _data: GDScript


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
	_audio = root.get_node("ProceduralAudio")
	_voices = _audio.get("voices")
	_data = load("res://scripts/data/friend_data.gd")
	_test_data()
	_test_voices()
	await _load_world()
	((_save.call("get_game") as Dictionary)["quests"] as Dictionary)["first_ink"] = {"s": DONE, "n": 1}
	await _test_talking()
	await _test_muttering()
	await _test_trinkets()
	await _test_gifts()
	await _test_hearts()
	await _test_streak()
	await _test_ranks()
	await _test_wear()
	await _test_dawn()
	await _test_journal()
	await _test_reload()
	_world.queue_free()
	await process_frame
	_save.set("_dirty", false)
	for suffix: String in ["", ".bak"]:
		DirAccess.remove_absolute(TEST_SAVE + suffix)
	print("=== Friends Complete: %d passed, %d failed ===" % [_passed, _failed])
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


func _page() -> Dictionary:
	return _save.call("get_game")


func _test_data() -> void:
	var people: Array = (load("res://scripts/data/quest_data.gd") as GDScript).get_script_constant_map()["NPCS"]
	var friends: Dictionary = _data.get_script_constant_map()["FRIENDS"]
	var kinds: Array = (_data.get_script_constant_map()["TRINKETS"] as Array).map(func(t: Dictionary) -> String: return t["id"])
	var whole: bool = friends.size() == people.size()
	for npc: Dictionary in people:
		var friend: Dictionary = friends.get(npc["id"], {})
		whole = whole and not friend.is_empty() and kinds.has(friend["loves"]) and kinds.has(friend["likes"]) and friend["loves"] != friend["likes"]
		whole = whole and (friend["lines"] as Array).size() == 3 and not (_data.call("get_hat", npc["id"]) as Dictionary).is_empty()
	_check(whole, "everyone has a favourite, secrets and a keepsake")
	_check(_data.call("rank_for", 0) == 1 and _data.call("rank_for", 60) == 2 and _data.call("rank_for", 99999) == 10, "ranks run from 1 to 10")
	_check(_data.call("hearts_for", 1) == 0 and _data.call("hearts_for", 18) == 5, "hearts run from 0 to 5")


func _test_voices() -> void:
	var voice: GDScript = load("res://scripts/data/voice_data.gd")
	var people: Array = (load("res://scripts/data/quest_data.gd") as GDScript).get_script_constant_map()["NPCS"]
	var seen: Dictionary[int, String] = {}
	var baked: Dictionary[int, String] = {}
	for npc: Dictionary in people:
		var id: String = npc["id"]
		seen[(voice.call("get_voice", id) as Dictionary).hash()] = id
		_check(voice.call("id_for", npc["name"]) == id, "%s has a voice" % npc["name"])
		_voices.call("begin", id)
		var streams: Array = (_voices.get("_baked") as Dictionary)[id]
		baked[hash((streams[0] as AudioStreamWAV).data)] = id
	_check(seen.size() == people.size() and baked.size() == people.size(), "and no two sound the same")
	var fine: bool = true
	for id: String in _voices.get("_baked"):
		for stream: AudioStreamWAV in (_voices.get("_baked") as Dictionary)[id]:
			fine = fine and stream.get_length() > 0.03 and stream.get_length() < 0.5 and stream.loop_mode == AudioStreamWAV.LOOP_DISABLED
	_check(fine, "syllables are short and never loop")
	var strangers: Dictionary[int, bool] = {}
	for id: String in ["ladybird", "cranefly", "weevil", "antlion", "honeybee", "newt"]:
		strangers[(voice.call("get_voice", id) as Dictionary).hash()] = true
	_check(strangers.size() == 6, "creatures nobody tuned get voices of their own")
	var said: Array = voice.call("read", "Good morning. Are you lost?", 2.0)
	_check(said.size() >= 5 and said.size() <= 9, "a line is read in syllables")
	_check(float(said[-1]["tune"]) > float(said[-2]["tune"]), "and a question goes up at the end")


func _test_talking() -> void:
	_put(_ground(60.0, 60.0))
	await _frames(5)
	var before: int = _voices.get("spoken")
	_game.call("talk", "luma")
	var npc: Node3D = _game.get("npcs")["luma"]
	var nodded: bool = false
	for i: int in 40:
		await process_frame
		nodded = nodded or float(npc.get("_pulse")) > 0.0
	_check(int(_voices.get("spoken")) > before + 1, "letters come with syllables")
	_check(nodded, "and the speaker nods along")
	_check((_dialogue.get("_portrait") as Control).visible, "with a portrait")
	_dialogue.call("advance")
	var skipped: int = _voices.get("spoken")
	for i: int in 20:
		await process_frame
	_check(int(_voices.get("spoken")) == skipped, "skipping the line ends the chatter")
	_dialogue.call("_finish", -1)
	await _frames(2)
	_check(not (_dialogue.get("_portrait") as Control).visible and not paused, "and the talk ends cleanly")


func _test_muttering() -> void:
	var before: int = _voices.get("spoken")
	_put((_game.get("npcs")["dot"] as Node3D).position + Vector3(8.0, 0.0, 0.0))
	await _frames(60)
	_check(int(_voices.get("spoken")) > before, "neighbours say hello when you pass")
	(_game.get("_chatter") as Dictionary).clear()
	var critter: Node3D = (_game.get("critters") as Dictionary)["ladybird"]
	before = _voices.get("spoken")
	_put(critter.global_position + Vector3(4.0, 0.0, 0.0))
	await _frames(90)
	_check((_game.get("_chatter") as Dictionary).has("ladybird") and int(_voices.get("spoken")) > before, "creatures mutter as you come near")
	_check(not (_game.get_script() as GDScript).call("_has_voice", "clover"), "and clover keeps quiet")


func _test_trinkets() -> void:
	var field: Node3D = _game.get("trinkets")
	var spot: Vector3 = field.call("get_spot", 0)
	var kind: String = field.call("get_kind", 0)
	_put(spot)
	await _frames(20)
	_check(_game.call("trinket_count", kind) == 1, "a trinket is picked up")
	_put(_ground(0.0, 60.0))
	await _frames(5)
	_put(spot)
	await _frames(20)
	_check(_game.call("trinket_count", kind) == 1, "only once a day")


func _test_gifts() -> void:
	(_page()["quests"] as Dictionary)["lanterns"] = {"s": DONE, "n": 5}
	for kind: String in ["amber", "petal"]:
		(_page()["trinkets"] as Dictionary)[kind] = 3
	(_page()["friends"] as Dictionary)["luma"] = 2
	var from: int = _game.call("friend_points", "luma")
	_put(_ground(60.0, 60.0))
	_game.call("talk", "luma")
	var offered: Array = _dialogue.get("_choices")
	_check(offered.size() >= 3 and "amber" in str(offered[0]), "a known favourite is offered first")
	_read(0)
	_check(_dialogue.call("is_open"), "she answers the gift")
	_read()
	await _frames(2)
	_check(int(_game.call("friend_points", "luma")) >= from + 5 and _game.call("trinket_count", "amber") == 2, "and a loved gift counts most")
	_game.call("talk", "luma")
	_check((_dialogue.get("_choices") as Array).is_empty(), "one gift a day")
	_read()
	await _frames(2)
	var held: int = _game.call("trinket_count", "petal")
	_game.call("give", "luma", "petal")
	_check(_game.call("trinket_count", "petal") == held, "a second one is not taken")
	_game.call("talk", "tansy")
	offered = _dialogue.get("_choices")
	_read(offered.size() - 1)
	_check(_dialogue.call("is_open") and str((_dialogue.get("_choices") as Array)[0]).begins_with("Give"), "Tansy can be given things too")
	_read(0)
	_read()
	await _frames(2)
	_check((_page()["gifted"] as Array).has("tansy") and not paused, "and takes them")


func _test_hearts() -> void:
	var before: int = _game.get("ink")
	(_page()["friends"] as Dictionary)["chirr"] = 17
	_game.call("_befriend", "chirr", 1)
	_check(_game.call("friend_hearts", "chirr") == 5 and int(_game.get("ink")) >= before + 50, "five hearts pay in ink")
	_check((_page()["hats"] as Array).has("chirr"), "and with a keepsake")
	var lines: Array[String] = []
	for i: int in 6:
		lines.append(_game.call("_idle", "chirr"))
	_check("I wrote you a song. It is mostly rests." in lines, "friends say more")
	var quest: Dictionary = (load("res://scripts/data/quest_data.gd") as GDScript).call("get_quest", "seeds")
	var points: int = _game.call("friend_points", quest["npc"])
	(_page()["quests"] as Dictionary)["seeds"] = {"s": READY, "n": 1}
	_game.call("complete", "seeds")
	_check(_game.call("friend_points", quest["npc"]) == points + 3, "a favour brings you closer")
	await _frames(2)


func _test_streak() -> void:
	_game.set("combo", 0)
	var before: int = _game.get("ink")
	for i: int in 5:
		_game.call("_on_bead", _player.global_position)
	_check(_game.get("combo") == 5 and _game.call("combo_worth") == 2, "five beads in a row double the ink")
	_check(int(_game.get("ink")) - before >= 3 * 4 + 6, "and it is paid")
	_check((_game.get("sparkles") as Node3D).visible, "sparkles fly")
	await _frames(60 * 8)
	_check(_game.get("combo") == 0 and _game.call("combo_worth") == 1, "a streak ends after a pause")
	_check(not (_game.get("sparkles") as Node3D).visible, "and the sparkles settle")


func _test_ranks() -> void:
	_page()["earned"] = 319
	_page()["rank"] = 3
	_game.call("add_ink", 1)
	_check(_page()["rank"] == 4 and (_page()["hats"] as Array).has("bonnet"), "enough ink brings a rank and a bonnet")
	_check(_game.call("most_worn") == 2, "two charms at first")
	_page()["earned"] = 1249
	_game.call("add_ink", 1)
	_check(_page()["rank"] == 7 and _game.call("most_worn") == 3, "and a third from rank seven")
	var rank: int = _page()["rank"]
	_page()["ink"] = 0
	_game.call("_check_rank")
	_check(_page()["rank"] == rank, "spending never lowers it")


func _test_wear() -> void:
	var body: Node = (_player.get("_rig") as Node).get("_body")
	for hat: Dictionary in _data.get_script_constant_map()["HATS"]:
		_player.call("wear", hat["id"])
		var part: MeshInstance3D = body.get_node_or_null(^"Wearable/Accessory") as MeshInstance3D
		var box: AABB = part.transform * part.get_aabb() if part != null else AABB()
		if part == null or box.size.length() > 4.5 or box.get_center().length() > 2.6:
			_check(false, "%s fits" % hat["name"])
	_game.call("put_on", "acorn")
	_check(_page()["hat"] == "acorn" and body.has_node(^"Wearable"), "a hat goes on")
	_game.call("put_on", "crown")
	_check(_page()["hat"] == "acorn", "but not one you have not earned")
	_game.call("put_on", "acorn")
	await _frames(2)
	_check(_page()["hat"] == "" and not body.has_node(^"Wearable"), "and comes off")
	_game.call("put_on", "bonnet")


func _test_dawn() -> void:
	var field: Node3D = _game.get("trinkets")
	_check(not (_page()["chatted"] as Array).is_empty(), "today's chats are counted")
	_game.call("on_mood", 3, false)
	_game.call("on_mood", 0, false)
	_check((_page()["chatted"] as Array).is_empty() and (_page()["gifted"] as Array).is_empty(), "a new day clears them")
	_check(_page()["day"] == 2 and (field.get("_items") as Array).all(func(item: Node3D) -> bool: return item.visible), "and trinkets wash up again")
	await _frames(2)


func _test_journal() -> void:
	var journal: Node = _world.get("journal")
	journal.call("open_journal")
	for tab: int in 8:
		journal.call("_show_tab", tab)
	_check(journal.get("_tab") == 7, "every journal page opens")
	journal.call("close_journal")
	await _frames(2)


func _test_reload() -> void:
	_save.call("flush")
	_world.queue_free()
	await _frames(3)
	_save.set("data", _save.call("_default_data"))
	_save.call("load_from_path", TEST_SAVE)
	await _load_world()
	_check(_game.call("friend_hearts", "chirr") == 5 and _game.call("trinket_count", "amber") == 2, "friends and trinkets survive a reload")
	_check(_page()["hat"] == "bonnet" and ((_player.get("_rig") as Node).get("_body") as Node).has_node(^"Wearable"), "and the bonnet stays on")

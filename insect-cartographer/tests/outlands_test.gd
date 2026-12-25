extends SceneTree
## Plays the outer lands: the pond, the choir, rolling berries, flags and the
## puff, lifts, the notice board, shell colours and the frame keeper.
##   godot --headless --fixed-fps 60 --path . --script res://tests/outlands_test.gd

const TEST_SAVE: String = "user://outlands_test_save.json"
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
var _pond: Node3D
var _games: Node3D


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
	await _test_places()
	await _test_pads_and_water()
	await _test_boat()
	await _test_frog()
	await _test_cargo()
	await _test_choir()
	await _test_berries()
	await _test_flags_and_puff()
	await _test_pages()
	await _test_lift()
	_test_board()
	_test_paint()
	_test_scatter()
	_test_frame_keeper()
	_world.queue_free()
	await process_frame
	_save.set("_dirty", false)
	for suffix: String in ["", ".bak"]:
		DirAccess.remove_absolute(TEST_SAVE + suffix)
	print("=== Outlands Complete: %d passed, %d failed ===" % [_passed, _failed])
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
	_pond = _game.get("pond")
	_games = _game.get("games")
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
	var goal: Vector3 = (_games.call("get_pickup", kind, index) as Node3D).global_position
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
	_check(not (_games.call("get_pickup", kind, index) as Node3D).visible, "%s %d can be picked up from there" % [kind, index])


# --- Tests -----------------------------------------------------------------

# A page from the smaller lawn: 64 by 64 cells, all of them walked.
func _make_old_save() -> void:
	var bits: PackedByteArray = PackedByteArray()
	bits.resize(512)
	bits.fill(255)
	var data: Dictionary = _save.call("_default_data")
	data["explored"] = Marshalls.raw_to_base64(bits)
	data["landmarks"] = ["moss_home"]
	_save.set("data", data)


func _test_old_page() -> void:
	var map: Node = (_world.call("get_scene_refs") as Dictionary)["herbarium_map"]
	var share: float = map.call("get_explored_share")
	_check(share > 0.28 and share < 0.42, "an old map keeps its place on the wider page (%.2f)" % share)


func _test_places() -> void:
	for beacon: Node3D in _world.call("get_beacons"):
		var id: String = beacon.get("beacon_id")
		_put(beacon.global_position + Vector3(1.0, 1.0, 0.0))
		await _frames(40)
		var off: Vector3 = _player.global_position - beacon.global_position
		_check(int(_player.get("move_state")) == SURFACE and Vector2(off.x, off.z).length() < 12.0, "a beetle can stand at %s" % id)
	for id: String in _game.get("npcs"):
		var npc: Node3D = _game.get("npcs")[id]
		_check(npc.global_position.y > float(_world.call("sample_height", npc.global_position.x, npc.global_position.z)) - 0.6, "%s stands above ground" % id)


func _test_pads_and_water() -> void:
	_put(_pond.call("get_pad_top", 5) as Vector3)
	await _frames(200)
	_check(int(_player.get("move_state")) == SURFACE and _player.global_position.distance_to(_pond.call("get_pad_top", 5)) < 5.0, "a green pad holds")
	var wet: Array[int] = [0]
	_pond.connect("splashed", func() -> void: wet[0] += 1)
	_put(_pond.call("get_pad_top", 1) as Vector3)
	await _frames(45)
	_check(wet[0] == 0, "a pale pad holds for a moment")
	await _frames(200)
	_check(wet[0] == 1, "then it sinks")
	await _frames(60)
	_check(wet[0] == 1 and _player.global_position.y > 0.6, "the beetle is back on something dry")


func _test_boat() -> void:
	var boat: Node3D = _pond.call("get_boat")
	_put(boat.global_position + Vector3(0.0, 1.0, 0.0))
	await _frames(30)
	_check(_pond.call("is_on_boat"), "the beetle can board the leaf boat")
	var from: Vector3 = boat.global_position
	_player.call("ride", Vector3(0.0, 0.0, 3.4))
	await _frames(130)
	_check(boat.global_position.z - from.z > 6.0, "leaning sails the boat (%.1f)" % (boat.global_position.z - from.z))
	_check(_pond.call("is_on_boat") and _stat("sail") > 5.0, "and it carries the beetle along")


func _test_frog() -> void:
	var frog: Node3D = (_game.get("critters") as Dictionary)["frog"] if (_game.get("critters") as Dictionary).has("frog") else null
	_check(frog != null, "the frog is home")
	var pad: Vector3 = _pond.call("get_pad_top", 5)
	var hits: Array[int] = [0, 0]
	_pond.connect("frog_struck", func(_from: Vector3) -> void: hits[0] += 1)
	_pond.connect("frog_fooled", func() -> void: hits[1] += 1)
	_put(pad)
	await _frames(20)
	_pond.set("_eye_clock", 3.3)
	await _frames(180)
	_check(hits[0] == 0 and hits[1] == 1, "a still beetle fools the frog")
	_put(pad)
	await _frames(20)
	_pond.set("_eye_clock", 3.3)
	for i: int in 120:
		_stick(Vector2.LEFT if (i / 12) % 2 == 0 else Vector2.RIGHT)
		await physics_frame
	_stick(Vector2.ZERO)
	_check(hits[0] == 1, "a moving one does not")
	_game.call("heal", 9)


func _test_cargo() -> void:
	_game.call("accept", "cargo")
	for i: int in 4:
		var crate: Node3D = _games.call("get_pickup", "cargo", i)
		_check(crate.visible, "crate %d is out" % i)
		_put(crate.global_position - Vector3.UP)
		await _frames(5)
	_check(_state("cargo") == READY, "four crates are enough")
	await _talk("skim")
	_check(_state("cargo") == DONE, "Captain Skim takes them")


func _bounce_on(index: int) -> void:
	_put(_games.call("get_cap_top", index) as Vector3)
	_player.set("velocity", Vector3.DOWN * 4.0)
	await _frames(30)


func _test_choir() -> void:
	_game.call("accept", "melody")
	var tune: Array = [0, 2, 1, 3, 2]
	_put(_ground(-16.0, -128.0))
	await _frames(20)
	for length: int in [3, 4, 5]:
		for wait: int in 600:
			if int(_games.get("_playing")) < 0:
				break
			await physics_frame
		if length == 4:
			await _bounce_on(3)
			_check(int(_games.get("_playing")) >= 0 and int(_games.get("_length")) == 4, "a wrong note starts the tune again")
			_put(_ground(-16.0, -128.0))
			for wait: int in 600:
				if int(_games.get("_playing")) < 0:
					break
				await physics_frame
		for i: int in length:
			await _bounce_on(tune[i])
		_put(_ground(-16.0, -128.0))
		await _frames(5)
	_check(_state("melody") == READY, "five notes in a row finish the tune")


func _test_berries() -> void:
	_game.call("accept", "berries")
	var ball: Node3D = _games.call("get_ball", 0)
	var from: Vector3 = ball.position
	_put(_ground(from.x - 9.0, from.z))
	await _frames(20)
	((_world.call("get_scene_refs") as Dictionary)["camera"] as Node).call("set_orbit_angles", -PI * 0.5, 0.3)
	_stick(Vector2.UP)
	await _frames(70)
	_stick(Vector2.ZERO)
	_check(ball.position.x > from.x + 4.0, "walking into a blueberry rolls it (%.1f)" % (ball.position.x - from.x))
	for i: int in 3:
		(_games.call("get_ball", i) as Node3D).position = _ground(3.0, 146.0) + Vector3.UP * 3.2
		_put(_ground(-14.0, 150.0))
		await _frames(4)
	_check(_state("berries") == READY, "three in the basket is a full count")


func _test_flags_and_puff() -> void:
	_player.call("teleport", _ground(120.0, 0.0) + Vector3.UP * 40.0)
	await _frames(20)
	_check(not _player.call("can_puff"), "no puff before Cinder teaches it")
	_game.call("accept", "flags")
	for i: int in 3:
		await _reach("flag", i)
	_check(_state("flags") == READY, "three flags found")
	await _talk("cinder")
	_check(_player.get("puff_known"), "Cinder teaches the puff")
	_put(_ground(100.0, 0.0))
	await _frames(30)
	_press(&"jump", true)
	await _frames(14)
	_press(&"jump", false)
	await _frames(2)
	_check(_player.call("can_puff"), "a puff is ready in the air")
	var before: float = _player.velocity.y
	_press(&"rappel", true)
	await _frames(2)
	_press(&"rappel", false)
	_check(_player.velocity.y > before + 15.0 and _stat("puff") == 1.0, "it kicks the beetle upward")
	await _frames(4)
	_check(not _player.call("can_puff"), "one puff per jump")
	await _frames(150)
	_check(_player.get("_puff_ready"), "landing loads the next one")


func _test_pages() -> void:
	_game.call("accept", "pages")
	for i: int in 10:
		await _reach("page", i)
	_check(_state("pages") == READY and _flags().has("page_9"), "all ten pages can be read")


func _test_lift() -> void:
	_check(not str(_game.call("get_travel_problem")).is_empty() and not _game.call("travel", "moss_home"), "no lift before Marigold's favour")
	_finish("pollen")
	_check(not _game.call("travel", "ant_hill"), "no lift to an uncharted place")
	_put(_ground(120.0, 0.0))
	await _frames(10)
	_check(_game.call("travel", "moss_home"), "a lift to a charted one")
	await _frames(240)
	_check(Vector2(_player.global_position.x - 8.0, _player.global_position.z + 6.0).length() < 30.0 and int(_game.get("hearts")) > 0, "it lands near camp")


func _test_board() -> void:
	var board: Node = _game.get("board")
	_check((board.call("get_jobs") as Array).size() == 3, "three jobs on the board")
	var before: int = _game.get("ink")
	for entry: Dictionary in board.call("get_jobs"):
		_game.call("add_stat", entry["job"]["stat"], float(entry["job"]["count"]))
	board.call("check")
	var all_done: bool = true
	for entry: Dictionary in board.call("get_jobs"):
		all_done = all_done and bool(entry["done"])
	_check(all_done and int(_game.get("ink")) > before, "finished jobs pay once")
	before = _game.get("ink")
	board.call("check")
	_check(int(_game.get("ink")) == before, "and only once")
	board.call("grow", 14)
	_check(int(board.call("get_stage")) == 6, "the camp grows six times")


func _test_paint() -> void:
	var paints: Array = (load("res://scripts/data/upgrade_data.gd") as GDScript).get_script_constant_map()["PAINTS"]
	_game.set("ink", 0)
	_check(not _game.call("choose_paint", paints[-1]["id"]), "paint costs ink")
	_game.set("ink", 999)
	_check(_game.call("choose_paint", paints[-1]["id"]) and _game.call("owns_paint", paints[-1]["id"]), "a shell colour can be bought")
	var left: int = _game.get("ink")
	_game.call("choose_paint", paints[-1]["id"])
	_check(int(_game.get("ink")) == left, "and is then free to wear")


func _test_scatter() -> void:
	var script: GDScript = load("res://scripts/world/chunked_scatter.gd")
	var far_less: bool = true
	var found: int = 0
	for node: Node in _world.find_children("*", "Node3D", true, false):
		if node.get_script() != script:
			continue
		found += 1
		node.call("focus", Vector2.ZERO)
		far_less = far_less and int(node.call("shown")) < int(node.call("total"))
	_check(found >= 4 and far_less, "distant plants are thinned in %d scatters" % found)


func _test_frame_keeper() -> void:
	var keeper: Node = (load("res://scripts/core/frame_keeper.gd") as GDScript).new()
	keeper.call("apply", 0.9, 60, true)
	for i: int in 30:
		keeper.call("judge", 30.0)
	_check(is_equal_approx(keeper.call("get_scale"), 0.55), "slow frames lower the resolution to a floor")
	for i: int in 2000:
		keeper.call("judge", 60.0)
	_check(is_equal_approx(keeper.call("get_scale"), 0.9), "steady frames bring it back")
	keeper.free()
	Engine.max_fps = 0

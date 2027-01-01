extends SceneTree
## Plays the second part of the story: Hazel, the warnings, the light mirrors
## and the Tin Giant, from the table to the music box.
##   godot --headless --fixed-fps 60 --path . --script res://tests/giant_test.gd

const TEST_SAVE: String = "user://giant_test_save.json"
const ACTIVE: int = 1
const READY: int = 2
const DONE: int = 3

var _passed: int = 0
var _failed: int = 0
var _world: Node
var _player: CharacterBody3D
var _router: Node
var _game: Node
var _dialogue: Node
var _save: Node
var _mirrors: Node3D
var _giant: Node3D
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
	_data = load("res://scripts/data/chapter_data.gd")
	var quests: Dictionary = (_save.call("get_game") as Dictionary)["quests"]
	# Everything that came before is behind us.
	for quest: Dictionary in (load("res://scripts/data/quest_data.gd") as GDScript).get("QUESTS"):
		if not ["supper", "word", "watch", "giant"].has(quest["id"]):
			quests[quest["id"]] = {"s": DONE, "n": int(quest["count"])}
	await _load_world()
	await _test_hazel()
	await _test_warnings()
	await _test_mirrors()
	await _test_route()
	await _test_climb()
	await _test_catches()
	await _test_end()
	await _test_reload()
	_world.queue_free()
	await process_frame
	_save.set("_dirty", false)
	for suffix: String in ["", ".bak"]:
		DirAccess.remove_absolute(TEST_SAVE + suffix)
	print("=== Giant Complete: %d passed, %d failed ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _load_world() -> void:
	_world = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	_world.set("show_title", false)
	root.add_child(_world)
	var refs: Dictionary = _world.call("get_scene_refs")
	_player = refs["player"]
	_router = refs["input_router"]
	_game = refs["director"]
	_dialogue = refs["dialogue"]
	(refs["weather"] as Node).call("set_auto_cycle", false)
	_mirrors = _game.get("mirrors")
	_giant = _game.get("giant")
	(_game.get("events") as Node).set("_wait", 9999.0)
	await _frames(30)


func _frames(count: int) -> void:
	for i: int in count:
		await physics_frame


func _quest(id: String) -> int:
	return _game.call("quest_state", id)


# Talks to somebody and says yes to whatever they ask.
func _talk(id: String) -> void:
	_game.call("talk", id)
	for i: int in 12:
		if not _dialogue.call("is_open"):
			break
		_dialogue.call("_finish", 0)
		await _frames(2)
	await _frames(2)


func _npc(id: String) -> Node3D:
	return (_game.get("npcs") as Dictionary)[id]


func _test_hazel() -> void:
	_check(not _giant.visible, "no giant before Hazel has told of it")
	var table: Vector3 = (_game.get("_table") as Node3D).global_position
	_check(_npc("hazel").global_position.distance_to(table) < 40.0, "Hazel waits on the Great Table")
	await _talk("bramble")
	_check(_quest("supper") == ACTIVE, "Bramble asks for Hazel")
	await _talk("hazel")
	_check(_quest("supper") == READY, "Hazel wants to come home")
	await _talk("bramble")
	_check(_quest("supper") == DONE, "and Bramble hears it")
	var gap: float = _npc("hazel").global_position.distance_to(_npc("bramble").global_position)
	_check(gap < 30.0 and gap > 5.0, "Hazel moves into the camp (%.1f from Bramble)" % gap)
	_check(_giant.visible, "the giant is out there now")


func _test_warnings() -> void:
	await _talk("hazel")
	_check(_quest("word") == ACTIVE, "Hazel asks to warn the neighbours")
	for id: String in (_data.get("WARNINGS") as Dictionary):
		await _talk(id)
		_check(not bool(_game.call("_has_news", id)), id + " has heard")
	_check(_quest("word") == READY, "six warnings are enough")
	await _talk("hazel")
	_check(_quest("word") == DONE, "and Hazel is pleased")


func _test_mirrors() -> void:
	if _quest("watch") == 0:
		await _talk("hazel")
	_check(_quest("watch") == ACTIVE, "Hazel asks for light")
	var sites: Array = _data.get("SITES")
	for site: int in sites.size():
		_check(not bool(_mirrors.call("is_lit", site)), "watch %d starts dark" % site)
		var count: int = (sites[site]["mirrors"] as Array).size()
		var start: Array = ((_mirrors.get("_turns") as Array)[site] as Array).duplicate()
		var best: Array = []
		var fewest: int = 999
		# Every way to turn them, tried on paper.
		for code: int in int(pow(8.0, count)):
			var taps: int = 0
			var turns: Array = []
			for k: int in count:
				var t: int = (code >> (3 * k)) & 7
				turns.append((int(start[k]) + t) % 8)
				taps += t
			if taps < fewest and _solves(sites[site], turns):
				fewest = taps
				best = turns
		_check(fewest >= 4 and fewest < 999, "watch %d can be solved, in %d taps" % [site, fewest])
		if best.is_empty():
			continue
		for k: int in count:
			var at: Vector3 = _mirrors.call("get_mirror", site, k)
			_player.call("teleport", at + Vector3(3.0, 0.0, 3.0))
			await _frames(25)
			_check(_game.call("get_talk_target") == "mirror", "mirror %d at watch %d is in reach" % [k, site])
			while int(_mirrors.call("get_turn", site, k)) != int(best[k]):
				_game.call("_talk_nearest")
				await physics_frame
		_check(_mirrors.call("is_lit", site), "and the bell at watch %d rings" % site)
	_check(_quest("watch") == READY, "three lights")
	await _talk("hazel")
	_check(_quest("watch") == DONE, "Hazel can see its road")


# The same rules as the game, written a second time.
func _solves(site: Dictionary, turns: Array) -> bool:
	var at: Vector2 = site["source"]
	var dir: Vector2 = Vector2.RIGHT
	var used: Array[int] = []
	for leg: int in turns.size() + 1:
		var near: float = 46.0
		var hit: int = -1
		var marks: Array = (site["mirrors"] as Array) + [site["bell"]] + (site["stones"] as Array)
		for m: int in marks.size():
			var gap: Vector2 = (marks[m] as Vector2) - at
			var ahead: float = gap.dot(dir)
			var wide: float = 3.0 if m > turns.size() else 1.4
			if ahead > 1.0 and ahead < near and absf(gap.cross(dir)) < wide:
				near = ahead
				hit = m
		if hit == turns.size():
			return true
		if hit < 0 or hit > turns.size() or used.has(hit):
			return false
		used.append(hit)
		at = marks[hit]
		dir = Vector2.from_angle(float(turns[hit]) * TAU / 8.0)
	return false


func _test_route() -> void:
	var space: PhysicsDirectSpaceState3D = _player.get_world_3d().direct_space_state
	var ball: SphereShape3D = SphereShape3D.new()
	ball.radius = 15.0
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	query.shape = ball
	query.collision_mask = 1
	query.exclude = [_giant.get_rid(), _player.get_rid()]
	var hits: Array[String] = []
	for i: int in 200:
		_giant.call("place", float(i) / 200.0)
		query.transform = Transform3D(Basis.IDENTITY, _giant.position + Vector3.UP * 3.0)
		for hit: Dictionary in space.intersect_shape(query, 4):
			var label: String = "%s at %s" % [(hit["collider"] as Node).name, _giant.position.round()]
			hits.append(label)
	_check(hits.is_empty(), "nothing tall stands on its road %s" % [hits.slice(0, 6)])


# From the grass, up the ribbon, with nothing but the stick.
func _test_climb() -> void:
	if _quest("giant") == 0:
		await _talk("hazel")
	_check(_quest("giant") == ACTIVE and _giant.get("hunting"), "the giant is the next thing to draw")
	_giant.call("place", 0.5)
	await _frames(3)
	var tail: Vector3 = _giant.call("get_goal", _player.global_position)
	var back: Vector3 = _giant.global_basis.z
	_player.call("teleport", Vector3(tail.x, _world.call("sample_height", tail.x + back.x * 22.0, tail.z + back.z * 22.0), tail.z) + Vector3(back.x * 22.0, 1.0, back.z * 22.0))
	var camera: Node = (_world.call("get_scene_refs") as Dictionary)["camera"]
	_router.set("touch_mode", true)
	var top: float = -INF
	var boarded: int = -1
	for i: int in 1500:
		# Head for the loose end, then up between the tail and the key.
		var aim: Vector3 = (_giant.global_transform * Vector3(0.0, 0.0, -10.0 if bool(_giant.call("is_aboard")) else 41.0)) - _player.global_position
		camera.call("set_orbit_angles", atan2(-aim.x, -aim.z), 0.3)
		_router.set("stick_active", true)
		_router.set("stick_origin", Vector2.ZERO)
		_router.set("stick_pos", Vector2(0.0, -92.0))
		await physics_frame
		if _giant.call("is_aboard"):
			if boarded < 0:
				boarded = i
			top = maxf(top, _giant.to_local(_player.global_position).y)
			if top > 9.0:
				break
	_router.call("clear_runtime_input")
	_check(boarded >= 0, "the ribbon can be caught on foot (after %d ticks)" % boarded)
	_check(top > 9.0, "and climbed to the back (reached %.1f)" % top)


func _ride_at(local: Vector3) -> void:
	_player.call("teleport", _giant.global_transform * local)
	await _frames(40)


func _test_catches() -> void:
	await _ride_at(Vector3(0.0, 15.0, 0.0))
	_check(_giant.call("is_aboard"), "the beetle stands on its back")
	var before: Vector3 = _giant.to_local(_player.global_position)
	var start: Vector3 = _giant.position
	await _frames(180)
	_check(_giant.position.distance_to(start) > 20.0 and _giant.to_local(_player.global_position).distance_to(before) < 2.5, "and is carried along (slipped %.2f)" % _giant.to_local(_player.global_position).distance_to(before))
	var latches: Array = _giant.get("LATCHES")
	# Walk down the left side until the catch clicks, then hold still.
	_router.set("touch_mode", true)
	for i: int in 400:
		var aim: Vector3 = (_giant.global_transform * Vector3(-30.0, 0.0, 1.0)) - _player.global_position
		((_world.call("get_scene_refs") as Dictionary)["camera"] as Node).call("set_orbit_angles", atan2(-aim.x, -aim.z), 0.3)
		_router.set("stick_active", true)
		_router.set("stick_origin", Vector2.ZERO)
		_router.set("stick_pos", Vector2(0.0, -92.0))
		await physics_frame
		if _giant.call("is_latched", 0):
			break
	_router.call("clear_runtime_input")
	await _frames(2)
	_check(_giant.call("is_latched", 0) and int(((_save.call("get_game") as Dictionary)["quests"] as Dictionary)["giant"]["n"]) == 1, "the first catch can be reached on foot, and counts")
	_check(_giant.call("is_shivering"), "and makes it shiver")
	await _frames(200)
	_check(_giant.call("is_aboard") and not bool(_giant.call("is_shivering")), "holding still works")
	_press(1)
	_router.set("touch_mode", true)
	_router.set("stick_active", true)
	_router.set("stick_origin", Vector2.ZERO)
	_router.set("stick_pos", Vector2(0.0, -30.0))
	await _frames(125)
	_router.call("clear_runtime_input")
	_check(not bool(_giant.call("is_aboard")), "walking does not")
	_check(_quest("giant") == ACTIVE and latches.size() == 3, "two of three so far")
	await _frames(120)
	await _ride_at(Vector3(0.0, 15.0, 0.0))
	_press(2)
	await _frames(3)
	_check(_quest("giant") == READY, "three catches open the box")
	_check(_giant.call("is_dancing"), "it stops and sings")
	# On paper: every catch is within reach of somewhere a beetle can stand.
	var space: PhysicsDirectSpaceState3D = _player.get_world_3d().direct_space_state
	for i: int in latches.size():
		var at: Vector3 = _giant.call("get_latch", i)
		var out: Vector3 = (_giant.global_basis * (latches[i] as Vector3)).normalized()
		var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(at + out * 12.0, at - out * 6.0, 1)
		var hit: Dictionary = space.intersect_ray(ray)
		_check(hit.get("collider") == _giant and (hit["position"] as Vector3).distance_to(at) < 3.0, "catch %d sits on the tin" % i)


# Steps on a catch: the beetle is put at its edge for one tick.
func _press(index: int) -> void:
	_giant.get("_latched")[index] = true
	_giant.emit_signal("latched", index)
	if (_giant.get("_latched") as Array).has(false):
		_giant.set("_shiver", 0.0)
		_giant.emit_signal("shivering", 1.7)


func _test_end() -> void:
	await _frames(int(60.0 * 14.5))
	_check(not bool(_giant.call("is_dancing")), "the song ends and it walks on")
	var cards: Array[String] = []
	_game.connect("card_requested", func(title: String, _text: String, _button: String, _then: Callable) -> void: cards.append(title))
	await _talk("hazel")
	_check(_quest("giant") == DONE and cards.size() == 1, "the last page is turned")
	var ridden: float = _game.call("get_stat", "tinride")
	_check(ridden > 30.0, "riding is counted (%.0f mm)" % ridden)
	_check(not bool(_giant.get("hunting")), "the catches stay shut")


func _test_reload() -> void:
	_save.call("flush")
	_world.queue_free()
	await _frames(3)
	_save.set("data", _save.call("_default_data"))
	_save.call("load_from_path", TEST_SAVE)
	await _load_world()
	_check(_giant.visible and _quest("giant") == DONE, "the giant still walks after a reload")
	_check(_mirrors.call("is_lit", 0) and _mirrors.call("is_lit", 2), "the lights still burn")
	_check(_npc("hazel").global_position.distance_to(_npc("bramble").global_position) < 30.0, "and Hazel is still home")

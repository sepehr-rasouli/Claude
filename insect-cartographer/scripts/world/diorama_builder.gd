class_name DioramaBuilder
extends WorldRoot
## The finished lawn: scenery, weather, a starter bridge between the Twin Silk
## Posts, and the full game run by GameDirector.

const TERRAIN_RES: int = 192
const SEED: int = 1207
const MOOD_SECONDS: float = 150.0
# x, z, height, lean, yaw
const HERO_BLADES: Array[Array] = [
	[-14.0, -18.0, 34.0, 0.9, 0.6], [-20.0, -11.0, 42.0, 0.7, 1.4], [26.0, -6.0, 30.0, 1.1, -0.8],
	[2.0, 30.0, 38.0, 0.8, 2.6], [-22.0, 12.0, 46.0, 0.8, -2.0], [40.0, 4.0, 40.0, 0.9, 3.6],
	[62.0, 30.0, 48.0, 0.8, -1.2], [-6.0, -44.0, 44.0, 0.9, 0.2], [38.0, -62.0, 36.0, 1.0, 1.9],
	[-78.0, 4.0, 50.0, 0.7, 0.9], [-44.0, 72.0, 40.0, 1.0, 2.2], [24.0, 66.0, 45.0, 0.9, -2.7],
]

const INTRO: Array[String] = [
	"To the bearer of this pen: congratulations, you are now a cartographer.",
	"Your garden is nine hundred and sixty millimetres wide and entirely unmapped. Bring us all of it.",
	"Ask for Bramble, at the moss camp. You will know her by the shell. Look for the yellow mark.",
]

## Set before adding to the tree to start straight in the game.
var show_title: bool = true
var weather: WeatherAtmosphere
var props: PropsBuilder
var grass: GrassField
var outlands: OutlandsBuilder
var farlands: FarlandsBuilder

var _post_tops: Array[Vector3] = []
var _wetness: float = -1.0
var _far_wait: float = 0.0
var _clearings: Array[Vector3] = []

var director: GameDirector
var dialogue: DialogueBox
var journal: Journal
var title_screen: TitleScreen

static var _fresh_start: bool = false


func _terrain_res() -> int:
	return TERRAIN_RES


func get_scene_refs() -> Dictionary:
	var refs: Dictionary = super()
	refs["weather"] = weather
	refs["props"] = props
	refs["grass"] = grass
	refs["outlands"] = outlands
	refs["farlands"] = farlands
	refs["director"] = director
	refs["dialogue"] = dialogue
	refs["journal"] = journal
	refs["title_screen"] = title_screen
	return refs


func _build_scenery() -> void:
	weather = WeatherAtmosphere.new()
	weather.name = "WeatherAtmosphere"
	add_child(weather)
	weather.setup(sun, world_env)
	weather.set_auto_cycle(true, MOOD_SECONDS)

	props = PropsBuilder.new()
	props.name = "Props"
	add_child(props)
	props.build_moss_camp(_ground(LandmarkData.position_of("moss_home")))
	props.build_bottle_cap(_ground(LandmarkData.position_of("bottle_cap_ridge")), _ground(LandmarkData.CAP_RAMP_BASE))
	props.build_dew_cistern(_ground(LandmarkData.position_of("dew_basin")))
	props.build_thistle_spire(_ground(LandmarkData.position_of("thistle_top")))
	props.build_bark_arch(_ground(LandmarkData.position_of("bark_overhang")))
	_post_tops = props.build_silk_wayposts(_ground(LandmarkData.SILK_POST_A), _ground(LandmarkData.SILK_POST_B))
	props.build_curio_shrine(_ground(LandmarkData.position_of("curio_elytra")))
	outlands = OutlandsBuilder.new()
	outlands.name = "Outlands"
	add_child(outlands)
	outlands.build(sample_height, props.beacon_points)
	farlands = FarlandsBuilder.new()
	farlands.name = "Farlands"
	add_child(farlands)
	farlands.build(sample_height, props.beacon_points)
	var clearings: Array[Vector3] = LandmarkData.exclusions()
	clearings.append_array(LawnLayout.exclusions())
	var placements: Array[Dictionary] = []
	for row: Array in HERO_BLADES:
		placements.append({"pos": Vector2(row[0], row[1]), "height": row[2], "lean": row[3], "yaw": row[4]})
		clearings.append(Vector3(float(row[0]), float(row[1]), 4.0))
	_clearings = clearings
	var bare: Array[Vector3] = clearings.duplicate()
	bare.append_array(ChapterData.clear_spots())
	var mask: ClearMask = ClearMask.new(bare)
	props.scatter_micro_props(sample_height, WORLD_HALF, clearings, mask, SEED)
	props.build_garden_giants(sample_height)

	grass = GrassField.new()
	grass.name = "GrassField"
	add_child(grass)
	grass.build(sample_height, mask, SEED)
	grass.build_hero_blades(sample_height, placements)

	for entry: Dictionary in LandmarkData.LANDMARKS:
		var beacon: LandmarkBeacon = LandmarkBeacon.new()
		beacon.setup(entry["id"], entry["kind"], entry["title"], entry["note"], entry["accent"], false)
		beacon.position = props.beacon_points[entry["id"]]
		add_child(beacon)
		_beacons.append(beacon)


func _build_starter_silk() -> void:
	silk.create_line(_post_tops[0], _post_tops[1], 1.2, true)


func _build_ui() -> void:
	super()
	dialogue = DialogueBox.new()
	dialogue.name = "Dialogue"
	add_child(dialogue)
	journal = Journal.new()
	journal.name = "Journal"
	add_child(journal)
	title_screen = TitleScreen.new()
	title_screen.name = "TitleScreen"
	add_child(title_screen)


func _wire() -> void:
	super()
	weather.attach_target(player)
	hud.journal_enabled = true
	input_router.journal_requested.connect(_on_toggle_journal)
	journal.closed.connect(_sync_pause_state)
	dialogue.closed.connect(_sync_pause_state)
	title_screen.continue_requested.connect(_start_playing)
	title_screen.new_game_requested.connect(_on_new_game)
	title_screen.settings_requested.connect(func() -> void: settings_drawer.open_drawer())
	title_screen.quit_requested.connect(_on_quit)


# The director starts after saved lines are back, so they are not counted as
# newly strung.
func _restore_progress() -> void:
	silk.max_spool = GameDirector.spool_size(int((SaveManager.get_game()["upgrades"] as Dictionary).get("spool", 0)))
	super()
	# A page from a smaller garden: explored shares start again from what is left.
	if HerbariumMap.page_half(SaveManager.get_explored()) < WORLD_HALF:
		(SaveManager.get_game()["stats"] as Dictionary).erase("explored")
		SaveManager.get_game()["milestones"] = 0
		_store_explored()
	weather.set_mood(int(SaveManager.get_game()["mood"]), true)
	director = GameDirector.new()
	director.name = "GameDirector"
	add_child(director)
	director.setup(self, _clearings)
	director.dialogue_requested.connect(_on_dialogue)
	director.card_requested.connect(_on_card)
	dialogue.spoke.connect(director.on_spoke)
	dialogue.closed.connect(director.on_talk_over)
	director.board_requested.connect(func() -> void:
		journal.open_journal(0)
		_sync_pause_state())
	herbarium_map.travel_requested.connect(_on_travel)
	herbarium_map.pin_moved.connect(_on_pin_moved)
	checkpoint_beacon_discovered.connect(func(id: String, _title: String) -> void: director.on_landmark(id))
	journal.attach_dependencies(director)


func _place_player() -> void:
	super()
	if _fresh_start or not show_title:
		_fresh_start = false
		_start_playing()
		return
	var game: Dictionary = SaveManager.get_game()
	var has_save: bool = bool(game["started"]) or _count_found() > 0
	var status: String = "%d of %d places, %d of %d sketches, %d ink" % [_count_found(), _beacons.size(), (game["guide"] as Array).size(), GuideData.ENTRIES.size(), int(game["ink"])]
	hud.show_toast("", "", 0.0)
	camera.set_orbit_angles(1.3, 0.13)
	camera.h_offset = -3.4
	camera.snap_to_target()
	title_screen.open(has_save, status if has_save else "Best with headphones and patience")
	hud.visible = false
	# Let the beetle land before the cover picture freezes.
	await get_tree().create_timer(0.7).timeout
	_sync_pause_state()
	if title_screen.is_open():
		camera.set_paused_orbit(false)


func _start_playing() -> void:
	title_screen.close()
	camera.h_offset = 0.0
	_sync_pause_state()
	camera.reset_view_behind_target()
	var game: Dictionary = SaveManager.get_game()
	if bool(game["started"]) or not show_title:
		game["started"] = true
		SaveManager.touch()
		return
	game["started"] = true
	SaveManager.touch()
	_on_dialogue("A letter, slightly chewed", UiKit.BRASS, INTRO, [] as Array[String], Callable())


func _on_new_game() -> void:
	if not bool(SaveManager.get_game()["started"]) and _count_found() == 0:
		_start_playing()
		return
	SaveManager.reset_progress()
	SaveManager.flush()
	_fresh_start = true
	get_tree().paused = false
	get_tree().reload_current_scene()


func _on_dialogue(speaker: String, accent: Color, lines: Array[String], choices: Array[String], picked: Callable) -> void:
	dialogue.say(speaker, accent, lines, choices, picked)
	_sync_pause_state()


func _on_card(title: String, body: String, button: String, done: Callable) -> void:
	dialogue.show_card(title, body, button, done)
	_sync_pause_state()


func _is_page_open() -> bool:
	return super() or journal.is_open()


func _on_relief(level: int) -> void:
	super(level)
	if level >= 2:
		grass.set_density(0.6)


func _is_menu_open() -> bool:
	return super() or journal.is_open() or dialogue.is_open() or title_screen.is_open()


func _on_toggle_journal() -> void:
	if journal.is_open():
		journal.close_journal()
		return
	if _is_menu_open():
		return
	journal.open_journal()
	_sync_pause_state()


func _on_toggle_map() -> void:
	if dialogue.is_open() or title_screen.is_open():
		return
	if journal.is_open():
		journal.close_journal()
	var marks: Array[Dictionary] = []
	for id: String in director.npcs:
		var npc: LawnNpc = director.npcs[id]
		var at: Vector2 = Vector2(npc.position.x, npc.position.z)
		if herbarium_map.is_explored(at) and not director.on_the_gap:
			marks.append({"pos": at, "color": npc.accent, "text": npc.display_name.get_slice(" ", npc.display_name.get_slice_count(" ") - 1)})
	var wilds: OpenWorld = director.wilds
	var stops: Array[Dictionary] = []
	for i: int in GardenData.CAMPS.size():
		var spot: Vector2 = GardenData.CAMPS[i]["pos"]
		if wilds.is_pitched(i):
			stops.append({"id": "camp_%d" % i, "title": GardenData.CAMPS[i]["name"], "note": "A dry leaf, a warm ember, and nobody in it.", "pos": spot})
	for i: int in GardenData.LOOKOUTS.size():
		if herbarium_map.is_explored(GardenData.LOOKOUTS[i]):
			marks.append({"pos": GardenData.LOOKOUTS[i], "color": UiKit.MOSS if wilds.get_lookout(i).done else Color("e0b030"), "text": "", "shape": "pencil"})
	for i: int in GardenData.CHESTS.size():
		var chest: Vector3 = wilds.get_chest(i)
		if not wilds.is_open(i) and wilds.is_noticed(i):
			marks.append({"pos": Vector2(chest.x, chest.z), "color": Color("a86a35"), "text": "", "shape": "acorn"})
	var stray: Vector3 = director.events.get_spot()
	if stray.is_finite():
		marks.append({"pos": Vector2(stray.x, stray.z), "color": Color("4fb0d8"), "text": "", "shape": "star"})
	herbarium_map.set_stops(stops)
	herbarium_map.pin = director.get_pin()
	var goal: Vector3 = director.get_objective()["pos"]
	if goal.is_finite() and not director.on_the_gap:
		marks.append({"pos": Vector2(goal.x, goal.z), "color": UiKit.RUST, "text": ""})
	herbarium_map.set_marks(marks)
	herbarium_map.travel_note = director.get_travel_problem()
	super()


## Is this level ground with nothing built on it?
func open_world_ground(spot: Vector2) -> bool:
	return director == null or director.wilds._is_open_ground(spot)


func _on_pin_moved(at: Vector2) -> void:
	director.set_pin(at)
	herbarium_map.pin = director.get_pin()


func _on_travel(id: String) -> void:
	herbarium_map.close_map()
	director.travel(id)


func _on_pause_requested() -> void:
	if dialogue.is_open():
		return
	if journal.is_open():
		journal.close_journal()
		return
	if title_screen.is_open() and not settings_drawer.is_drawer_open():
		_on_quit()
		return
	super()


func _apply_scene_settings(quality: int, reduced_motion: bool) -> void:
	weather.apply_settings(quality, reduced_motion)
	props.apply_settings(quality, reduced_motion)
	grass.apply_settings(quality, reduced_motion)
	grass.set_density(1.0)
	if director != null:
		director.set_leg_shadows(quality == GameConfig.QualityTier.HIGH)
		director.apply_upgrades()


func _process(delta: float) -> void:
	_far_wait -= delta
	if _far_wait <= 0.0:
		_far_wait = 0.4
		props.focus(Vector2(camera.global_position.x, camera.global_position.z))
		outlands.set_darkness(weather.get_darkness())
		farlands.set_darkness(weather.get_darkness())
	var wet: float = weather.get_ground_wetness()
	if absf(wet - _wetness) < 0.004:
		return
	_wetness = wet
	grass.set_wetness_sheen(wet)
	set_ground_wetness(wet)


func _ground(at: Vector2) -> Vector3:
	return Vector3(at.x, sample_height(at.x, at.y), at.y)

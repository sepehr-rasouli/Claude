class_name GameDirector
extends Node3D
## Runs the game on top of the lawn: ink, hearts, quests, the field guide,
## upgrades, charms, friendships, ranks, feats, dangers and the crossing to the Great Table. The world
## node owns the scenery; everything that counts or rewards lives here.

signal progress_changed
signal dialogue_requested(speaker: String, accent: Color, lines: Array[String], choices: Array[String], picked: Callable)
## The beetle tapped the notice board.
signal board_requested
signal card_requested(title: String, body: String, button: String, done: Callable)

enum Quest { UNSEEN, ACTIVE, READY, DONE }

const TAP_SECONDS: float = 0.3
const KNOCK_SPEED: float = 46.0
const DAWN: int = WeatherAtmosphere.Mood.MORNING_DEW
const CAMP_RADIUS: float = 13.0
const MILESTONES: Array[int] = [25, 50, 75, 100]
const GUST_EVERY: float = 9.0
const GUST_WARNING: float = 1.8
const GUST_SECONDS: float = 1.8
const GAP_FLOOR: float = 285.0
const SLEEP_RADIUS: float = 125.0
## Creatures further away than this draw no shadow.
const SHADOW_RADIUS: float = 52.0
const REGION_RADIUS: float = 58.0
const PUFF_REACH: float = 18.0
## Further than this, the giant comes to meet whoever is looking for it.
const GIANT_FAR: float = 250.0
const CONFETTI: Array[Color] = [Color("ffd257"), Color("f08ab8"), Color("6fd0ff"), Color("9fe07a"), Color("ff9a4a"), Color("fff6e0")]
## Seconds to reach the next bead of a streak.
const COMBO_SECONDS: float = 7.0
## Beads in a row for double, triple and quadruple ink.
const COMBO_STEPS: Array[int] = [5, 12, 24]
# A pentatonic run, so a streak climbs like a tune.
const COMBO_NOTES: Array[int] = [0, 2, 4, 7, 9, 12, 14, 16, 19, 21, 24]
const CHATTER_RADIUS: float = 15.0
const CHATTER_WAIT: float = 26.0
const LOOKOUT_REVEAL: float = 135.0
const COMPASS_REACH: float = 260.0
const PIN_REACH: float = 12.0
const DROP_HEIGHT: float = 34.0

var ink: int = 0
var hearts: int = GameConfig.MAX_HEARTS
var npcs: Dictionary[String, LawnNpc] = {}
var critters: Dictionary[String, Critter] = {}
var spiders: Array[JumpingSpider] = []
var items: LawnItems
var trials: RingTrials
var hazards: SkyHazards
var pond: PondLife
var games: OutlandGames
var board: NoticeBoard
var wilds: OpenWorld
var events: RoamingEvents
var cricket: CricketMount
var trinkets: TrinketField
var sparkles: Sparkles
var mirrors: LightMirrors
var giant: TinGiant
var hidelings: Hidelings
var guide: GuideFly
var evening: LongEvening
## Beads picked up in a row, each within a few seconds of the last.
var combo: int = 0
var on_the_gap: bool = false

var _world: DioramaBuilder
var _player: BugController
var _hud: HudOverlay
var _silk: SilkManager
var _router: InputRouter
var _game: Dictionary = {}
var _pen_was: bool = false
var _pen_time: float = 0.0
var _pen_target: bool = false
var _grace: float = 0.0
var _fainting: float = -1.0
var _stat_clock: float = 0.0
var _last_pos: Vector3 = Vector3.ZERO
var _table: TableBeacon
var _gust_clock: float = 0.0
var _night_light: OmniLight3D
var _idle_line: Dictionary[String, int] = {}
var _stage: StaticBody3D
var _frog_told: bool = false
var _puff: MeshInstance3D
var _puff_age: float = 9.0
var _bodies: Array[Node3D] = []
var _combo_left: float = 0.0
var _speaker: String = ""
var _chatter: Dictionary[String, float] = {}
var _chatter_wait: float = 0.0
var _slow: Dictionary = {}
var _slow_wait: int = 0
var _leg_shadows: bool = false


## The page about the Great Table, charted like any landmark.
class TableBeacon:
	extends Sketchable
	signal charted
	var done: bool = false

	func is_discovered() -> bool:
		return done

	func complete_discovery() -> void:
		done = true
		charted.emit()


func setup(world: DioramaBuilder, clearings: Array[Vector3]) -> void:
	_world = world
	_player = world.player
	_hud = world.hud
	_silk = world.silk
	_router = world.input_router
	_game = SaveManager.get_game()
	ink = int(_game["ink"])
	items = LawnItems.new()
	items.name = "Items"
	add_child(items)
	items.setup(world, clearings)
	pond = PondLife.new()
	pond.name = "Pond"
	add_child(pond)
	pond.setup(_player)
	games = OutlandGames.new()
	games.name = "OutlandGames"
	add_child(games)
	games.setup(world, pond)
	board = NoticeBoard.new()
	board.name = "NoticeBoard"
	add_child(board)
	board.setup(world.sample_height, _game, get_stat)
	wilds = OpenWorld.new()
	wilds.name = "OpenWorld"
	add_child(wilds)
	wilds.setup(world, clearings)
	events = RoamingEvents.new()
	events.name = "RoamingEvents"
	add_child(events)
	events.setup(world)
	cricket = CricketMount.new()
	cricket.name = "Pip"
	add_child(cricket)
	cricket.setup(_player, world.sample_height)
	_limit_sight(cricket, 160.0)
	trinkets = TrinketField.new()
	trinkets.name = "Trinkets"
	add_child(trinkets)
	trinkets.setup(world, clearings)
	trinkets.wash_up(int(_game["day"]))
	sparkles = Sparkles.new()
	sparkles.name = "Sparkles"
	add_child(sparkles)
	mirrors = LightMirrors.new()
	mirrors.name = "Mirrors"
	add_child(mirrors)
	mirrors.setup(world, _game["flags"])
	giant = TinGiant.new()
	giant.name = "TinGiant"
	add_child(giant)
	giant.setup(_player, world.sample_height, _game["flags"])
	hidelings = Hidelings.new()
	hidelings.name = "Hidelings"
	add_child(hidelings)
	hidelings.setup(world, clearings, world.get_beacons()[0].global_position, _game["flags"])
	guide = GuideFly.new()
	guide.name = "Guide"
	add_child(guide)
	guide.setup(_player)
	_build_people()
	_build_creatures()
	_bodies.append_array(npcs.values())
	_bodies.append_array(critters.values())
	_bodies.append_array(spiders)
	for spider: JumpingSpider in spiders:
		_limit_sight(spider, 120.0)
	_limit_sight(items, 150.0)
	pond.attach_frog(critters["frog"])
	var trail: AntTrail = AntTrail.new()
	add_child(trail)
	trail.setup(world.sample_height, _player)
	trials = RingTrials.new()
	trials.name = "Trials"
	add_child(trials)
	trials.setup(world)
	hazards = SkyHazards.new()
	hazards.name = "Hazards"
	add_child(hazards)
	hazards.setup(_player, world.weather, world.sample_height)
	_build_stage()
	_night_light = OmniLight3D.new()
	_night_light.light_color = Color("ffe2ae")
	_night_light.omni_range = 24.0
	add_child(_night_light)
	_build_puff()
	_wire()
	_wire_outlands()
	_wire_wilds()
	_wire_friends()
	_wire_chapter()
	_wire_hidelings()
	hearts = clampi(int(_game["hearts"]), 1, max_hearts())
	items.set_larva_home(npcs["dot"].position)
	_sync_quests()
	board.grow(_done_count())
	apply_paint()
	_player.wear(_game["hat"])
	_check_rank(true)
	max_stat("outer", _count_places(1))
	max_stat("far", _count_places(2))
	on_mood(world.weather.get_mood(), true)
	_rest_far_things()


func _wire() -> void:
	items.collected.connect(_on_collected)
	items.bounced.connect(func() -> void:
		add_stat("bounce", 1.0)
		ProceduralAudio.play_sfx("bounce", randf_range(0.92, 1.1), -4.0))
	items.pollinated.connect(func(index: int) -> void:
		set_flag("bloom_%d" % index)
		_reward_pop("The flower opens")
		notify("pollinate"))
	items.lantern_lit.connect(func(index: int) -> void:
		set_flag("lantern_%d" % index)
		_reward_pop("Lantern lit")
		notify("lantern"))
	items.larva_home.connect(func() -> void: notify("larva"))
	trials.started.connect(func(course: String) -> void:
		_hud.show_toast(course, "Follow the green rings", 2.5)
		ProceduralAudio.play_sfx("curio_chime", 1.0, -6.0))
	trials.ring_passed.connect(func(index: int, _total: int) -> void: ProceduralAudio.play_sfx("coin", 0.9 + 0.08 * float(index), -5.0))
	trials.finished.connect(_on_trial_finished)
	trials.missed.connect(func(course: String) -> void: _hud.show_toast(course, "Out of time. The gold ring is waiting", 3.0))
	hazards.bird_warned.connect(func() -> void:
		_hud.show_warning("A finch! Take cover, or tuck in your legs", SkyHazards.WARNING_SECONDS)
		ProceduralAudio.play_sfx("chirp", 1.0, -4.0))
	hazards.bird_struck.connect(func(from: Vector3) -> void:
		_hud.show_warning("", 0.0)
		hurt(from, "The finch almost had you"))
	hazards.bird_missed.connect(func(hidden: bool) -> void:
		if hidden:
			_on_fooled())
	hazards.drop_hit.connect(func(from: Vector3) -> void:
		_player.apply_dew_splash(0.8)
		_knock(from, 0.7))
	_silk.line_created.connect(_on_line)
	_silk.line_removed.connect(func(_line: SilkLine) -> void: _check_chord())
	_player.dew_splashed.connect(func(_amount: float) -> void: heal(1))
	_world.weather.mood_changed.connect(func(mood: int) -> void: on_mood(mood, false))


func _wire_outlands() -> void:
	games.picked.connect(_on_picked)
	games.cap_bounced.connect(func(_index: int) -> void: add_stat("song", 1.0))
	games.melody_changed.connect(func(text: String) -> void: _hud.show_toast("The hollow choir", text, 2.2))
	games.melody_done.connect(func() -> void:
		ProceduralAudio.play_sfx("landmark_chime", 1.0, -3.0)
		notify("melody"))
	games.berry_home.connect(func(index: int) -> void:
		set_flag("berry_%d" % index)
		_reward_pop("In it goes")
		_refresh_absolute())
	pond.splashed.connect(func() -> void:
		_hud.fade_through(0.45)
		_hud.queue_toast("Splash", "Beetles float. They do not swim"))
	pond.sailed.connect(func(distance: float) -> void: add_stat("sail", distance))
	pond.frog_woke.connect(func() -> void:
		_hud.show_warning("The frog is looking. Hold still" if not _frog_told else "Hold still", PondLife.EYES_OPEN)
		_frog_told = true)
	pond.frog_struck.connect(func(from: Vector3) -> void:
		_hud.show_warning("", 0.0)
		hurt(from, "The frog saw you move"))
	pond.frog_fooled.connect(_on_fooled)
	_player.puffed.connect(_on_puff)
	board.job_done.connect(func(job: Dictionary) -> void:
		add_ink(int(job["ink"]))
		add_stat("jobs", 1.0)
		ProceduralAudio.play_sfx("quest", 1.3, -6.0)
		_hud.queue_toast("Job done: " + str(job["text"]), "+%d ink" % int(job["ink"]))
		progress_changed.emit())


func _wire_chapter() -> void:
	mirrors.turned.connect(func(_at: Vector3) -> void: ProceduralAudio.play_sfx("ui_tick", 1.5, -4.0))
	mirrors.lit.connect(func(site: int, at: Vector3) -> void:
		set_flag("mirror_%d" % site)
		max_stat("mirrors", float(_count_flags("mirror_")))
		ProceduralAudio.play_sfx("landmark_chime", 1.2, -2.0)
		sparkles.burst(at, CONFETTI, 50, 34.0)
		add_ink(25)
		_hud.show_toast("%s is lit" % ChapterData.SITES[site]["name"], "You can see it from anywhere now", 4.0)
		notify("mirror"))
	giant.stepped.connect(func(at: Vector3) -> void:
		var gap: float = at.distance_to(_player.global_position)
		if gap > 130.0:
			return
		ProceduralAudio.play_sfx("thud", 0.62 + 0.05 * float(randi() % 3), -6.0 - gap * 0.16)
		if gap < 45.0 and not giant.is_aboard():
			_world.camera.add_trauma(0.16 * (1.0 - gap / 45.0)))
	giant.trodden.connect(func(at: Vector3) -> void:
		if bool(SaveManager.get_setting("peaceful", false)) or quest_state("giant") == Quest.DONE:
			_knock(at, 0.6)
		else:
			hurt(at, "A tin foot came down"))
	giant.latched.connect(_on_latch)
	giant.sang.connect(func(semitone: int) -> void:
		ProceduralAudio.play_sfx("coin", 0.62 * pow(2.0, float(semitone) / 12.0), -4.0)
		ProceduralAudio.play_sfx("curio_chime", 0.5 * pow(2.0, float(semitone) / 12.0), -12.0))
	giant.carried.connect(func(distance: float) -> void: add_stat("tinride", distance))
	giant.shivering.connect(func(seconds: float) -> void:
		_hud.show_warning("It shivers! Do not move a foot", seconds + TinGiant.SHIVER_SECONDS)
		ProceduralAudio.play_sfx("gust", 1.5, -6.0))
	giant.thrown.connect(func(from: Vector3) -> void:
		_hud.show_warning("", 0.0)
		_hud.show_toast("It shook you off", "Hold jump to glide. When it shivers, hold still", 3.0)
		_knock(from, 1.2))


func _on_latch(index: int) -> void:
	set_flag("latch_%d" % index)
	var open: int = _count_flags("latch_")
	for note: int in open + 1:
		ProceduralAudio.play_sfx("landmark_chime", pow(2.0, float([0, 4, 7, 12][note]) / 12.0), -6.0)
	sparkles.burst(giant.get_latch(index), CONFETTI, 24)
	ProceduralAudio.voices.babble("giant", 2 + open, 5.0, -2.0)
	notify("latch")
	if open < TinGiant.LATCHES.size():
		_hud.show_toast("A catch clicks open", "%d of %d. Something inside is humming" % [open, TinGiant.LATCHES.size()], 3.0)
		return
	giant.hunting = false
	giant.dance()
	celebrate(80)
	max_stat("giant", 1.0)
	_hud.show_toast("It is a music box", "Stay for the song. Then tell Hazel", 6.0)


func _wire_hidelings() -> void:
	hidelings.found.connect(_on_hideling)
	hidelings.giggled.connect(func(at: Vector3) -> void:
		if on_the_gap or not _speaker.is_empty():
			return
		var gap: float = at.distance_to(_player.global_position)
		ProceduralAudio.voices.babble("hideling", 2 + randi() % 3, 6.0, lerpf(-5.0, -17.0, gap / Hidelings.GIGGLE_RADIUS)))
	hidelings.chimed.connect(func(note: int, _at: Vector3) -> void:
		ProceduralAudio.play_sfx("curio_chime", [0.75, 1.0, 1.5][note], -3.0))
	hidelings.hopped.connect(func(at: Vector3) -> void:
		ProceduralAudio.play_sfx("bounce", 1.6, -7.0)
		sparkles.burst(at, [Color("b8e068"), Color("6fb03a")], 8, 14.0))
	hidelings.toppled.connect(func(_at: Vector3) -> void:
		ProceduralAudio.play_sfx("thud", 1.7, -4.0)
		ProceduralAudio.play_sfx("step_hard", 0.8, 0.0)
		_world.camera.add_trauma(0.25))
	_player.rolled.connect(func(distance: float) -> void:
		add_stat("rolled", distance)
		if _player.velocity.length() < BugController.ROLL_FAST:
			return
		for spider: JumpingSpider in spiders:
			if spider.global_position.distance_to(_player.global_position) < 6.0 and spider.hunt != JumpingSpider.Hunt.RECOVER:
				spider.stun()
				add_stat("bowled", 1.0)
				ProceduralAudio.play_sfx("thud", 1.3, -3.0)
				_world.camera.add_trauma(0.4)
				_hud.show_toast("Strike!", "It will need a moment", 2.0))
	_apply_hide_gifts()


func _on_hideling(index: int, at: Vector3) -> void:
	set_flag("hide_%d" % index)
	var found: int = hidelings.count()
	max_stat("hidelings", float(found))
	add_ink(HideData.INK)
	sparkles.burst(at + Vector3.UP * 2.0, CONFETTI, 36, 26.0)
	ProceduralAudio.play_sfx("quest", 1.5, -6.0)
	ProceduralAudio.voices.babble("hideling", 5, 7.0, 0.0)
	_hud.show_toast("A hideling!  %d of %d" % [found, HideData.COUNT], "\"%s\"" % HideData.LINES[index % HideData.LINES.size()], 3.5)
	if found == 1:
		_hud.queue_toast("They went to the camp to wait for you", "Look twice at odd things in the grass, and listen for giggles")
	var gift: Dictionary = HideData.gift_at(found)
	if not gift.is_empty():
		_hud.queue_toast(gift["title"], gift["text"])
		if gift.has("hat"):
			gain_hat(gift["hat"])
		if gift.has("ink"):
			add_ink(gift["ink"])
		_apply_hide_gifts()
		if gift.has("heart"):
			heal(1)
	notify("hideling")


func _apply_hide_gifts() -> void:
	_player.roll_drag = 0.36 if HideData.has_gift(hidelings.count(), "roll") else 0.55


## A tap on the task shows the way. Another tap soon after moves to the next.
func press_task() -> void:
	var open: Array[String] = []
	for quest: Dictionary in QuestData.QUESTS:
		if quest_state(quest["id"]) in [Quest.ACTIVE, Quest.READY]:
			open.append(quest["id"])
	if guide.is_leading() and open.size() > 1 and not on_the_gap and not trials.is_running():
		var next: String = open[(open.find(_tracked_quest()) + 1) % open.size()]
		track(next)
		_slow["objective"] = get_objective()
	var id: String = _tracked_quest()
	if not id.is_empty() and not on_the_gap:
		var quest: Dictionary = QuestData.get_quest(id)
		var text: String = quest["task"] if quest_state(id) == Quest.ACTIVE else "Done. Return to %s" % npcs[quest["npc"]].display_name
		if id == "pages" and quest_state(id) == Quest.ACTIVE and games.nearest_page(_player.global_position) >= 0:
			text = PageData.PAGES[games.nearest_page(_player.global_position)]["hint"]
		_hud.show_toast(quest["title"], text, 4.5)
	ProceduralAudio.play_sfx("ui_tick", 1.3, -6.0)
	guide.lead(func() -> Vector3: return get_objective()["pos"])


# Where the second part of the story stands decides who is where.
func _sync_chapter() -> void:
	if evening != null:
		return
	var home: bool = quest_state("supper") == Quest.DONE
	giant.set_awake(home and not on_the_gap)
	giant.hunting = quest_state("giant") == Quest.ACTIVE
	var hazel: LawnNpc = npcs["hazel"]
	var spot: Vector3 = _spot_for(QuestData.get_npc("hazel"), QuestData.get_npc("hazel")["pos"]) if home else _table.position + Vector3(-15.0, -4.0, -10.0)
	if hazel.position.distance_to(spot) > 1.0:
		hazel.place(spot, Vector3.ZERO if home else LandmarkData.SPOUT_END)


func _wire_friends() -> void:
	trinkets.found.connect(func(kind: String, at: Vector3) -> void:
		gain_trinket(kind)
		sparkles.burst(at, [FriendData.get_trinket(kind)["color"], Color.WHITE], 14)
		ProceduralAudio.play_sfx("curio_chime", 1.3, -6.0))
	for id: String in npcs:
		npcs[id].greeted.connect(_on_greeted)


func _wire_wilds() -> void:
	wilds.picked.connect(_on_picked)
	wilds.camp_pitched.connect(func(index: int) -> void:
		set_flag("camp_%d" % index)
		max_stat("camps", _count_flags("camp_"))
		add_ink(10)
		heal(max_hearts())
		ProceduralAudio.play_sfx("quest", 0.9, -5.0)
		_hud.show_toast(GardenData.CAMPS[index]["name"], "Camp pitched. Rest here, wake here, and fly here", 4.0))
	wilds.surveyed.connect(_on_surveyed)
	wilds.wisp_started.connect(func() -> void:
		_hud.show_toast("Keep up with it!", "Five hops, seven seconds each", 2.0)
		ProceduralAudio.play_sfx("curio_chime", 1.4, -6.0))
	wilds.wisp_caught.connect(func(index: int) -> void:
		set_flag("wisp_%d" % index)
		max_stat("wisps", _count_flags("wisp_"))
		add_ink(20)
		ProceduralAudio.play_sfx("landmark_chime", 1.3, -6.0)
		_hud.queue_toast("Wisp caught", "%d of %d" % [_count_flags("wisp_"), GardenData.WISPS.size()])
		_refresh_absolute())
	wilds.wisp_lost.connect(func() -> void: _hud.queue_toast("The wisp got away", "It drifts back to where it was"))
	wilds.clock_blown.connect(func() -> void:
		add_stat("clocks", 1.0)
		ProceduralAudio.play_sfx("wing_open", 1.2, -2.0)
		_hud.queue_toast("Dandelion clock", "Hold jump up here to glide"))
	wilds.pit_bite.connect(func(from: Vector3) -> void: hurt(from, "The antlion snaps"))
	wilds.bathed.connect(func() -> void:
		if get_stat("baths") < 1.0:
			_hud.queue_toast("Warm, brown, perfect", "A soak in the teacup mends hearts")
		add_stat("baths", 1.0)
		heal(1))
	events.announced.connect(func(title: String, text: String) -> void:
		_hud.queue_toast(title, text)
		ProceduralAudio.play_sfx("curio_chime", 0.7, -5.0))
	events.seed_caught.connect(func() -> void: ProceduralAudio.play_sfx("coin", 1.2, -6.0))
	events.rewarded.connect(func(title: String, amount: int) -> void:
		add_ink(amount)
		add_stat("events", 1.0)
		gain_trinket(FriendData.TRINKETS[randi() % FriendData.TRINKETS.size()]["id"])
		celebrate(24)
		ProceduralAudio.play_sfx("quest", 1.2, -5.0)
		_hud.queue_toast(title + ": well done", "+%d ink" % amount))
	events.faded.connect(func(title: String, text: String) -> void: _hud.queue_toast(title, text))
	cricket.refused.connect(func(why: String) -> void: _hud.queue_toast(why, ""))


# From the top of a pencil the map fills in as far as the eye goes.
func _on_surveyed(index: int) -> void:
	set_flag("lookout_%d" % index)
	max_stat("lookouts", _count_flags("lookout_"))
	add_ink(20)
	_world.herbarium_map.record_explored(wilds.get_lookout(index).position, LOOKOUT_REVEAL)
	var seen: int = 0
	for i: int in GardenData.CHESTS.size():
		if not wilds.is_open(i) and wilds.get_chest(i).distance_to(wilds.get_lookout(index).position) < GardenData.LOOKOUT_SIGHT:
			seen += 1
	ProceduralAudio.play_sfx("landmark_chime", 0.9, -4.0)
	_hud.show_toast("The long view", "You marked %d acorn chests on the map" % seen if seen != 1 else "You marked an acorn chest on the map", 4.5)
	_refresh_absolute()


func open_chest(index: int) -> void:
	if wilds.is_open(index):
		return
	wilds.open_chest(index)
	set_flag("chest_%d" % index)
	max_stat("chests", _count_flags("chest_"))
	var chest: Dictionary = GardenData.CHESTS[index]
	add_ink(chest["ink"])
	sparkles.burst(wilds.get_chest(index) + Vector3.UP * 2.0, CONFETTI, 30)
	gain_trinket(FriendData.TRINKETS[index % FriendData.TRINKETS.size()]["id"])
	ProceduralAudio.play_sfx("landmark_chime", 1.2, -5.0)
	if chest.has("charm"):
		gain_charm(chest["charm"])
	else:
		_hud.queue_toast("Acorn chest", "+%d ink, and a smell of autumn" % int(chest["ink"]))


# --- Building --------------------------------------------------------------

func _build_people() -> void:
	for data: Dictionary in QuestData.NPCS:
		var spot: Vector2 = data["pos"]
		var at: Vector3 = _spot_for(data, spot)
		var npc: LawnNpc = LawnNpc.new()
		add_child(npc)
		npc.setup(data, at, Vector3.UP if data.has("on") else Critter.ground_normal(_world.sample_height, at), _player)
		_limit_sight(npc, 130.0)
		npcs[npc.npc_id] = npc


# Standing on the ground, or on a named piece of scenery.
func _spot_for(data: Dictionary, spot: Vector2) -> Vector3:
	if data.get("on", "") == "lily":
		return Vector3(spot.x, LandmarkData.POND_LEVEL + 0.4, spot.y)
	if data.has("on"):
		var spots: Dictionary[String, Vector3] = _world.outlands.points
		return spots[data["on"]] if spots.has(data["on"]) else _world.farlands.points[data["on"]]
	return Vector3(spot.x, _world.sample_height(spot.x, spot.y), spot.y)


## Small things stop being drawn beyond `reach`.
static func _limit_sight(root: Node, reach: float) -> void:
	for node: Node in root.find_children("*", "GeometryInstance3D", true, false):
		if not node is MultiMeshInstance3D:
			(node as GeometryInstance3D).visibility_range_end = reach


func _build_creatures() -> void:
	var known: Array = _game["guide"]
	for entry: Dictionary in GuideData.ENTRIES:
		if entry["move"] == "spider":
			continue
		var spot: Vector2 = entry["pos"]
		var at: Vector3 = _spot_for(entry, spot)
		if entry["move"] == "skate":
			at.y = LandmarkData.POND_LEVEL + 0.1 if entry["id"] == "whirligig" else at.y + 0.9
		var critter: Critter = Critter.new()
		add_child(critter)
		critter.setup(entry, at, _world.sample_height, _player)
		critter.restore(known.has(entry["id"]))
		critter.sketched.connect(sketch)
		_limit_sight(critter, 300.0 if entry["id"] in ["frog", "lizard"] else 130.0)
		critters[critter.entry_id] = critter
		_player.add_sketchable(critter)
	for den: Vector2 in LawnLayout.SPIDER_DENS:
		var spider: JumpingSpider = JumpingSpider.new()
		spider.name = "Spider%d" % spiders.size()
		add_child(spider)
		spider.setup(Vector3(den.x, _world.sample_height(den.x, den.y), den.y), _world.sample_height, _player, _silk)
		spider.restore(known.has("spider"))
		spider.sketched.connect(sketch)
		spider.snared.connect(_on_snared)
		spider.fooled.connect(_on_fooled)
		spider.struck.connect(func(from: Vector3) -> void: hurt(from, "The spider strikes"))
		spiders.append(spider)
		_player.add_sketchable(spider)


# --- Every frame -----------------------------------------------------------

func _physics_process(delta: float) -> void:
	_grace = maxf(_grace - delta, 0.0)
	_night_light.global_position = _player.global_position + Vector3.UP * 5.0
	_night_light.light_energy = 1.5 * _world.weather.get_darkness()
	_night_light.visible = _night_light.light_energy > 0.02
	_player.sneaking = _router.sneak_held
	if _router.consume_pressed(&"ride"):
		cricket.press()
	if _router.consume_pressed(&"task"):
		press_task()
	if _fainting >= 0.0:
		_tick_faint(delta)
		return
	_tick_pen(delta)
	_tick_stats(delta)
	if on_the_gap:
		_tick_gap(delta)
	_tick_puff(delta)
	_tick_chatter(delta)
	if combo > 0:
		_combo_left -= delta
		if _combo_left <= 0.0:
			combo = 0
	pond.peaceful = bool(SaveManager.get_setting("peaceful", false))
	hazards.bird_enabled = evening == null and quest_state("first_ink") == Quest.DONE and not bool(SaveManager.get_setting("peaceful", false)) and not is_at_camp()
	trials.enabled = not on_the_gap and evening == null
	wilds.peaceful = pond.peaceful
	events.enabled = evening == null and quest_state("first_ink") == Quest.DONE and not on_the_gap and not trials.is_running() and _fainting < 0.0
	# What changes slowly is looked up ten times a second.
	_slow_wait -= 1
	if _slow_wait <= 0:
		_slow_wait = 6
		ProceduralAudio.set_music_energy(_music_energy())
		if giant.hunting and not giant.is_aboard() and giant.global_position.distance_to(_player.global_position) > GIANT_FAR:
			giant.bring_near(_player.global_position)
		_slow = {"objective": get_objective(), "eye": _eye_targets(), "talk": get_talk_title(), "compass": _compass_marks()}
	_hud.set_game_state({
		"hearts": hearts, "max_hearts": max_hearts(), "ink": ink, "objective": _slow["objective"],
		"clock": trials.clock, "course": trials.get_course_name(), "rings": trials.get_progress(),
		"glow": items.glow, "larvae": items.following, "pollen": items.pollen >= 0, "eye": _slow["eye"],
		"talk": _slow["talk"], "event": _event_state(), "ride": cricket.unlocked and not on_the_gap, "riding": _player.mounted,
		"compass": _slow["compass"], "combo": combo, "combo_left": _combo_left / COMBO_SECONDS, "worth": combo_worth(),
		"rank": int(_game["rank"]), "rank_share": FriendData.rank_share(int(_game["earned"])),
	})


# Movement is heard: wings, wheels and high places each lift the music.
func _music_energy() -> float:
	if _player.is_gliding():
		return 1.0
	if _player.is_rolling():
		return clampf(_player.velocity.length() / 50.0, 0.3, 0.9)
	if _player.mounted:
		return 0.7 if _player.velocity.length() > 20.0 else 0.0
	return 0.5 if giant.is_aboard() else 0.0


func _event_state() -> Dictionary:
	if wilds.wisp_left >= 0.0:
		return {"text": "Follow the wisp", "left": wilds.wisp_left, "pos": wilds.nearest("wisp", Vector3.ZERO)}
	if events.current.is_empty():
		return {}
	return {"text": RoamingEvents.TITLES[events.current], "left": events.time_left, "pos": events.get_spot()}


# What the strip at the top points to: {"pos", "kind"}.
func _compass_marks() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if on_the_gap:
		return out
	var at: Vector3 = _player.global_position
	for beacon: LandmarkBeacon in _world.get_beacons():
		if not beacon.is_discovered() and at.distance_to(beacon.global_position) < COMPASS_REACH:
			out.append({"pos": beacon.global_position, "kind": "place"})
	var camp: int = wilds.nearest_camp(at)
	if camp >= 0:
		out.append({"pos": wilds.get_camp(camp), "kind": "camp"})
	if wears("needle"):
		var chest: Vector3 = wilds.nearest("chest", at)
		if chest.is_finite():
			out.append({"pos": chest, "kind": "chest"})
	var pin: Vector2 = get_pin()
	if pin.is_finite():
		out.append({"pos": Vector3(pin.x, at.y, pin.y), "kind": "pin"})
		if Vector2(at.x, at.z).distance_to(pin) < PIN_REACH:
			set_pin(Vector2.INF)
			_hud.queue_toast("You reached your pin", "")
	return out


## The mark the player set on the map, or INF.
func get_pin() -> Vector2:
	var saved: Array = _game["pin"]
	return Vector2(float(saved[0]), float(saved[1])) if saved.size() == 2 and saved[0] is float and saved[1] is float else Vector2.INF


func set_pin(at: Vector2) -> void:
	_game["pin"] = [at.x, at.y] if at.is_finite() else []
	SaveManager.touch()


# The pen does two jobs: a tap talks, a hold draws.
func _tick_pen(delta: float) -> void:
	var down: bool = _router.is_held(&"survey")
	if down:
		if not _pen_was:
			_pen_time = 0.0
			_pen_target = _player.get_survey_target() != null
			if not _pen_target:
				_talk_nearest()
		_pen_time += delta
	elif _pen_was and _pen_target and _pen_time < TAP_SECONDS:
		_talk_nearest()
	_pen_was = down


func _tick_stats(delta: float) -> void:
	_stat_clock += delta
	if _stat_clock < 0.25:
		return
	var moved: float = _player.global_position.distance_to(_last_pos)
	_last_pos = _player.global_position
	if _player.move_state != BugController.MoveState.AIRBORNE and moved < 20.0:
		add_stat("ride" if _player.mounted else "distance", moved)
	if _player.is_gliding():
		add_stat("glide", _stat_clock)
	if _player.move_state == BugController.MoveState.SURFACE and _player.current_up.y < -0.6:
		add_stat("upside_down", _stat_clock)
	if not on_the_gap and _player.move_state != BugController.MoveState.AIRBORNE:
		var at: Vector3 = _player.global_position
		max_stat("height", at.y - _world.sample_height(at.x, at.z))
	if wears("spindle") and _player.move_state == BugController.MoveState.SURFACE:
		_silk.refill_spool(1.5 * _stat_clock)
	if _player.zip_distance > 0.0:
		add_stat("zip", _player.zip_distance)
		_player.zip_distance = 0.0
	_stat_clock = 0.0
	_rest_far_things()
	_greet_region()
	board.check()
	var share: float = _world.herbarium_map.get_explored_share() * 100.0
	max_stat("explored", share)
	var step: int = int(_game["milestones"])
	if step < MILESTONES.size() and share >= float(MILESTONES[step]) * 0.98:
		_game["milestones"] = step + 1
		add_ink(25)
		_hud.queue_toast("%d%% of the lawn explored" % MILESTONES[step], "25 ink for the atlas")
	if is_at_camp() and hearts < max_hearts() and _grace <= 0.0:
		_grace = 2.0
		heal(1)


# Creatures and characters beyond the beetle's world sleep.
func _rest_far_things() -> void:
	var at: Vector3 = _player.global_position
	for id: String in critters:
		critters[id].set_awake(at.distance_to(critters[id].home) < SLEEP_RADIUS)
	for id: String in npcs:
		npcs[id].set_process(at.distance_to(npcs[id].global_position) < SLEEP_RADIUS)
	for spider: JumpingSpider in spiders:
		spider.set_physics_process(at.distance_to(spider.home) < SLEEP_RADIUS)
	for body: Node3D in _bodies:
		_set_shadows(body, at.distance_to(body.global_position) < SHADOW_RADIUS + (4.0 if body.get_meta(&"shaded", true) else 0.0))


## Thin legs cast shadows only where the graphics chip has room for it.
func set_leg_shadows(on: bool) -> void:
	_leg_shadows = on
	for body: Node3D in _bodies:
		if bool(body.get_meta(&"shaded", true)):
			body.set_meta(&"shaded", false)
			_set_shadows(body, true)


# Every leg and wing is a draw call of its own in the shadow pass.
func _set_shadows(body: Node3D, on: bool) -> void:
	if bool(body.get_meta(&"shaded", true)) == on:
		return
	body.set_meta(&"shaded", on)
	if not body.has_meta(&"casters"):
		var casters: Array[GeometryInstance3D] = []
		for node: Node in body.find_children("*", "GeometryInstance3D", true, false):
			if (node as GeometryInstance3D).cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
				casters.append(node)
		body.set_meta(&"casters", casters)
	for part: GeometryInstance3D in body.get_meta(&"casters"):
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on and (_leg_shadows or not part.name.begins_with("Leg")) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# The first visit to each outer land gets a proper welcome.
func _greet_region() -> void:
	if on_the_gap or trials.is_running():
		return
	var at: Vector2 = Vector2(_player.global_position.x, _player.global_position.z)
	for entry: Dictionary in LandmarkData.LANDMARKS:
		var reach: float = maxf(REGION_RADIUS, float(entry["flat"]) + 26.0)
		if LandmarkData.ring_of(entry["id"]) == 0 or at.distance_to(entry["pos"]) > reach:
			continue
		var flag: String = "seen_" + str(entry["id"])
		if (_game["flags"] as Array).has(flag):
			continue
		set_flag(flag)
		add_ink(10)
		ProceduralAudio.play_sfx("landmark_chime", 0.8, -7.0)
		_hud.show_toast(entry["title"], "New land. Find its marker to put it on the map", 4.5)


func is_at_camp() -> bool:
	var camp: Vector2 = LandmarkData.position_of("moss_home")
	if on_the_gap:
		return false
	return Vector2(_player.global_position.x, _player.global_position.z).distance_to(camp) < CAMP_RADIUS or wilds.camp_here(_player.global_position) >= 0


func on_mood(mood: int, instant: bool) -> void:
	for id: String in critters:
		critters[id].on_mood(mood, instant)
	_game["mood"] = mood
	SaveManager.touch()
	ProceduralAudio.set_music_mood(mood)
	if mood == DAWN:
		items.respawn_beads()
		games.respawn_snacks()
		if not instant:
			_start_day()
			board.pin_new_jobs(bool(SaveManager.get_setting("peaceful", false)))
			_hud.queue_toast("Three new jobs", "Pinned to the notice board at camp")
	if not instant:
		_hud.queue_toast(WeatherAtmosphere.MOOD_NAMES[mood], _mood_hint(mood))


func _mood_hint(mood: int) -> String:
	for entry: Dictionary in GuideData.ENTRIES:
		if (entry["moods"] as Array).has(mood) and not (_game["guide"] as Array).has(entry["id"]):
			return "Look for: " + str(entry["name"])
	return ["The dew is back on the grass", "The stones are warm. Good gliding", "Long shadows, slow air", "Mind the big drops, they knock", "Quiet now. The lanterns help"][mood]


# --- Talking ---------------------------------------------------------------

func _tent_spot() -> Vector3:
	return Vector3(LawnLayout.TENT.x, _world.sample_height(LawnLayout.TENT.x, LawnLayout.TENT.y), LawnLayout.TENT.y)


## Who would answer a tap right now: a character id, "tent", "board", "chest", or "".
func get_talk_target() -> String:
	if _player.move_state == BugController.MoveState.AIRBORNE:
		return ""
	var at: Vector3 = _player.global_position
	var best: String = ""
	var best_d: float = LawnNpc.TALK_RADIUS
	for id: String in npcs:
		var d: float = at.distance_to(npcs[id].global_position)
		if d < best_d:
			best_d = d
			best = id
	if best.is_empty() and not on_the_gap and at.distance_to(_tent_spot()) < 5.5:
		return "tent"
	if best.is_empty() and not on_the_gap and at.distance_to(board.get_spot()) < 5.5:
		return "board"
	if best.is_empty() and not on_the_gap:
		if wilds.chest_here(at) >= 0:
			return "chest"
		if mirrors.mirror_here(at).x >= 0:
			return "mirror"
		if wilds.camp_here(at) >= 0:
			return "tent"
	return best


func get_talk_title() -> String:
	var id: String = get_talk_target()
	if id == "tent":
		return "rest in the leaf tent"
	if id == "board":
		return "read the notice board"
	if id == "chest":
		return "open the acorn chest"
	if id == "mirror":
		return "turn the mirror"
	return "talk to " + npcs[id].display_name if not id.is_empty() else ""


func _talk_nearest() -> void:
	var id: String = get_talk_target()
	if id == "tent":
		_offer_rest()
	elif id == "board":
		board_requested.emit()
	elif id == "chest":
		open_chest(wilds.chest_here(_player.global_position))
	elif id == "mirror":
		mirrors.turn(mirrors.mirror_here(_player.global_position))
	elif not id.is_empty():
		talk(id)


func _offer_rest() -> void:
	var choices: Array[String] = []
	var moods: Array[int] = []
	for mood: int in WeatherAtmosphere.DAY_ORDER:
		if mood != _world.weather.get_mood():
			moods.append(mood)
			choices.append(WeatherAtmosphere.MOOD_NAMES[mood])
	choices.append("Stay up")
	var lines: Array[String] = ["The leaf is dry and the moss is soft. Sleep until when?"]
	dialogue_requested.emit("Leaf tent", Color("d49a4c"), lines, choices, func(index: int) -> void:
		if index < 0 or index >= moods.size():
			return
		_hud.fade_through(0.5)
		_world.weather.set_mood(moods[index], true)
		heal(max_hearts()))


func talk(id: String) -> void:
	var npc: LawnNpc = npcs[id]
	npc.speak()
	_speaker = id
	if id == "marigold" and on_the_gap:
		_offer_descent(npc)
		return
	if _has_news(id):
		_tell_news(npc)
		return
	if id == "marigold" and quest_state("pollen") != Quest.READY and (quest_state("great_gap") == Quest.ACTIVE or quest_state("supper") == Quest.ACTIVE):
		# The story waits for nobody's sore wing.
		_offer_ascent(npc)
		return
	var quest: Dictionary = _quest_for(id)
	if quest.is_empty():
		if id == "hazel" and quest_state("supper") != Quest.DONE:
			_say(npc, [ChapterData.HAZEL_TABLE[randi() % 2]])
			return
		if id == "tansy":
			_befriend(id, FriendData.CHAT_POINTS, "chatted")
			_offer_wares(npc)
			return
		if id == "marigold" and quest_state("great_gap") != Quest.UNSEEN:
			_befriend(id, FriendData.CHAT_POINTS, "chatted")
			_offer_ascent(npc)
			return
		_befriend(id, FriendData.CHAT_POINTS, "chatted")
		_offer_gifts(npc, _idle(id))
		return
	match quest_state(quest["id"]):
		Quest.UNSEEN:
			_say(npc, quest["ask"], func() -> void: accept(quest["id"]))
		Quest.ACTIVE:
			if quest["id"] == "lanterns":
				items.give_glow()
				_say(npc, ["Here, take the glow again. Five stalks, and mind the clock."])
			else:
				_offer_gifts(npc, str(quest["task"]) + ".")
		Quest.READY:
			_say(npc, quest["done"], func() -> void: complete(quest["id"]))


# Whether the beetle has something to tell this character.
func _has_news(id: String) -> bool:
	if id == "hazel":
		return quest_state("supper") == Quest.ACTIVE
	return quest_state("word") == Quest.ACTIVE and ChapterData.WARNINGS.has(id) and not (_game["flags"] as Array).has("warned_" + id)


func _tell_news(npc: LawnNpc) -> void:
	var id: String = npc.npc_id
	if id == "hazel":
		_say(npc, ChapterData.HAZEL_MEET, func() -> void: notify("meet"))
		return
	_say(npc, ChapterData.WARNINGS[id], func() -> void:
		set_flag("warned_" + id)
		_befriend(id, FriendData.CHAT_POINTS)
		notify("warn")
		_sync_quests())


# Small talk. With a trinket in the bag, one of them can be given away.
func _offer_gifts(npc: LawnNpc, line: String) -> void:
	var id: String = npc.npc_id
	_speaker = id
	var held: Array[String] = _gifts_for(id)
	if held.is_empty():
		_say(npc, [line])
		return
	var choices: Array[String] = []
	for kind: String in held:
		choices.append("Give %s" % FriendData.get_trinket(kind)["name"])
	choices.append("Just hello")
	dialogue_requested.emit(npc.display_name, npc.accent, [line] as Array[String], choices, func(index: int) -> void:
		if index >= 0 and index < held.size():
			give(id, held[index]))


# Up to three kinds to offer, none after today's gift. Known favourites come
# first.
func _gifts_for(id: String) -> Array[String]:
	var out: Array[String] = []
	if (_game["gifted"] as Array).has(id):
		return out
	for trinket: Dictionary in FriendData.TRINKETS:
		if trinket_count(trinket["id"]) > 0:
			out.append(trinket["id"])
	if friend_hearts(id) >= 1:
		out.sort_custom(func(a: String, b: String) -> bool: return FriendData.gift_points(id, a) > FriendData.gift_points(id, b))
	return out.slice(0, 3)


func give(id: String, kind: String) -> void:
	if trinket_count(kind) <= 0 or (_game["gifted"] as Array).has(id):
		return
	(_game["trinkets"] as Dictionary)[kind] = trinket_count(kind) - 1
	add_stat("gifts", 1.0)
	var points: int = FriendData.gift_points(id, kind)
	var npc: LawnNpc = npcs[id]
	npc.speak()
	_speaker = id
	npc.emote("\u2665" if points >= 3 else "\u266a", Color("ff6a7a") if points >= 3 else Color("ffd766"), 3.0)
	sparkles.burst(npc.global_position + Vector3.UP * 5.0, [Color("ff6a7a"), Color("ffc0c8"), Color("fff0f0")], 12 * points / 2)
	ProceduralAudio.play_sfx("heal", 1.1, -6.0)
	var reply: String = {5: str(FriendData.FRIENDS[id]["thanks"]), 3: "Oh, I like this. Good eye.", 2: "For me? That is kind."}[points]
	_say(npc, [reply], func() -> void: _befriend(id, points, "gifted"))


## Hearts with a character, 0 to 5.
func friend_hearts(id: String) -> int:
	return FriendData.hearts_for(friend_points(id))


func friend_points(id: String) -> int:
	return int((_game["friends"] as Dictionary).get(id, 0))


# `once` names the list that keeps this to one time a day.
func _befriend(id: String, points: int, once: String = "") -> void:
	if not once.is_empty():
		if (_game[once] as Array).has(id):
			return
		(_game[once] as Array).append(id)
	var before: int = friend_hearts(id)
	(_game["friends"] as Dictionary)[id] = friend_points(id) + points
	SaveManager.touch()
	var now: int = friend_hearts(id)
	if now <= before:
		return
	var friend: String = npcs[id].display_name
	npcs[id].emote("\u2665", Color("ff6a7a"), 3.0)
	sparkles.burst(npcs[id].global_position + Vector3.UP * 5.0, [Color("ff6a7a"), Color("ffc0c8"), Color("ffd257")], 30)
	add_ink(FriendData.HEART_INK * now)
	ProceduralAudio.play_sfx("quest", 1.2, -5.0)
	var best: int = 0
	for other: String in npcs:
		best += int(friend_hearts(other) >= FriendData.HEARTS.size())
	max_stat("friends", best)
	if now >= FriendData.HEARTS.size():
		_hud.show_toast("%s is a friend for life" % friend, "They gave you something of theirs to wear", 5.0)
		gain_hat(id)
	else:
		_hud.queue_toast("%s  %s" % [friend, "\u2665".repeat(now)], ["", "You are getting on well", "They have more to tell you now", "They have more to tell you now", "They have more to tell you now"][now])


func trinket_count(kind: String) -> int:
	return int((_game["trinkets"] as Dictionary).get(kind, 0))


func gain_trinket(kind: String) -> void:
	(_game["trinkets"] as Dictionary)[kind] = trinket_count(kind) + 1
	add_stat("trinkets", 1.0)
	var name_of: String = FriendData.get_trinket(kind)["name"]
	_hud.queue_toast(name_of[0].to_upper() + name_of.substr(1), "Someone would like this")
	SaveManager.touch()


# Dawn: everyone has slept, and the grass is full of finds again.
func _start_day() -> void:
	_game["day"] = int(_game["day"]) + 1
	(_game["chatted"] as Array).clear()
	(_game["gifted"] as Array).clear()
	trinkets.wash_up(int(_game["day"]))
	SaveManager.touch()


# --- Voices ----------------------------------------------------------------

func on_spoke(strength: float) -> void:
	if npcs.has(_speaker):
		npcs[_speaker].pulse(strength)


func on_talk_over() -> void:
	if npcs.has(_speaker):
		npcs[_speaker].fall_silent()
	_speaker = ""


func _on_greeted(id: String) -> void:
	ProceduralAudio.voices.prepare(id)
	if on_the_gap or _fainting >= 0.0 or not _speaker.is_empty():
		return
	ProceduralAudio.voices.babble(id, 2 + int(friend_hearts(id) >= 2), 3.0, -7.0)
	npcs[id].emote("\u2665" if friend_hearts(id) >= 3 else "\u266a", Color("ff8a9a") if friend_hearts(id) >= 3 else Color("fff0c0"))


# Plants, stones and lost buttons keep quiet.
static func _has_voice(id: String) -> bool:
	return str(GuideData.get_entry(id).get("move", "still")) != "still" or VoiceData.VOICES.has(id) or id == "antlion"


# Creatures mutter when the beetle comes near, each in its own way.
func _tick_chatter(delta: float) -> void:
	_chatter_wait -= delta
	if _chatter_wait > 0.0 or on_the_gap:
		return
	_chatter_wait = 0.3
	var now: float = float(Time.get_ticks_msec()) * 0.001
	for id: String in critters:
		var critter: Critter = critters[id]
		var gap: float = critter.global_position.distance_to(_player.global_position)
		if gap > CHATTER_RADIUS or not critter.is_present() or not _has_voice(id) or now < _chatter.get(id, 0.0):
			continue
		_chatter[id] = now + CHATTER_WAIT
		_chatter_wait = 1.4
		ProceduralAudio.voices.babble(id, 2 + randi() % 3, randf_range(-2.0, 5.0), lerpf(-8.0, -17.0, gap / CHATTER_RADIUS))
		return


# --- Streaks, ranks and hats -----------------------------------------------

## How many times its ink a bead is worth right now.
func combo_worth() -> int:
	var out: int = 1
	for step: int in COMBO_STEPS:
		out += int(combo >= step)
	return out


func _on_bead(at: Vector3) -> void:
	combo += 1
	_combo_left = COMBO_SECONDS
	max_stat("combo", float(combo))
	add_ink((5 if wears("crumb") else 3) * combo_worth(), false)
	add_stat("beads", 1.0)
	var note: int = COMBO_NOTES[mini(combo - 1, COMBO_NOTES.size() - 1)]
	ProceduralAudio.play_sfx("coin", 0.8 * pow(2.0, float(note) / 12.0), -7.0)
	sparkles.burst(at, [Color("ffd257"), Color("8fd8ff"), Color("ff9ac0")], 5 + 2 * combo_worth(), 15.0)
	if combo in COMBO_STEPS:
		ProceduralAudio.play_sfx("quest", 1.0 + 0.15 * float(combo_worth()), -8.0)


func celebrate(count: int) -> void:
	sparkles.burst(_player.global_position + Vector3.UP * 2.0, CONFETTI, count, 30.0)


# Ranks follow the ink ever earned, so nothing spent is lost.
func _check_rank(quiet: bool = false) -> void:
	var rank: int = FriendData.rank_for(int(_game["earned"]))
	var before: int = int(_game["rank"])
	if rank <= before:
		return
	_game["rank"] = rank
	for hat: Dictionary in FriendData.HATS:
		if hat.has("rank") and int(hat["rank"]) <= rank:
			gain_hat(hat["id"], quiet or before == 0)
	if quiet or before == 0 or sparkles == null:
		# A garden saved before ranks existed gets them all at once.
		if rank > 1:
			_hud.queue_toast("Rank %d: %s" % [rank, FriendData.RANKS[rank - 1]["title"]], "New things to wear are in your journal")
		return
	var news: String = "+%d ink" % FriendData.RANK_INK
	for hat: Dictionary in FriendData.HATS:
		if int(hat.get("rank", 0)) == rank:
			news += ", and a new thing to wear: " + str(hat["name"]).to_lower()
	if rank == FriendData.CHARM_RANK:
		news += ", and room for a third charm"
	ProceduralAudio.play_sfx("landmark_chime", 0.84, -3.0)
	celebrate(60)
	_hud.show_toast("Rank %d: %s" % [rank, FriendData.RANKS[rank - 1]["title"]], news, 5.0)
	add_ink(FriendData.RANK_INK)


func most_worn() -> int:
	return GardenData.WORN + int(int(_game["rank"]) >= FriendData.CHARM_RANK)


func gain_hat(id: String, quiet: bool = true) -> void:
	if (_game["hats"] as Array).has(id):
		return
	(_game["hats"] as Array).append(id)
	SaveManager.touch()
	if not quiet:
		_hud.queue_toast(FriendData.get_hat(id)["name"], "Try it on in your journal")


func put_on(id: String) -> void:
	if not id.is_empty() and not (_game["hats"] as Array).has(id):
		return
	_game["hat"] = "" if _game["hat"] == id else id
	_player.wear(_game["hat"])
	ProceduralAudio.play_sfx("ui_tick", 1.2, -8.0)
	ProceduralAudio.voices.babble("beetle", 2, 4.0, -4.0)
	SaveManager.touch()


func _say(npc: LawnNpc, lines: Array, then: Callable = Callable()) -> void:
	_speaker = npc.npc_id
	var spoken: Array[String] = []
	spoken.assign(lines)
	dialogue_requested.emit(npc.display_name, npc.accent, spoken, [] as Array[String], func(_index: int) -> void:
		if then.is_valid():
			then.call())


func _idle(id: String) -> String:
	if id == "bramble":
		var missing: int = _favours_needed()
		if missing > 0 and quest_state("field_guide") == Quest.DONE:
			return "One page left, and it is a brave one. Help %d more of our neighbours first. You will need the practice." % missing
	var lines: Array = (QuestData.get_npc(id)["idle"] as Array).duplicate()
	# Friends hear more. The newest secret comes first.
	var secrets: Array = FriendData.FRIENDS[id]["lines"]
	for i: int in clampi(friend_hearts(id) - 1, 0, secrets.size()):
		lines.push_front(secrets[i])
	var index: int = _idle_line.get(id, 0)
	_idle_line[id] = index + 1
	return lines[index % lines.size()]


func _favours_needed() -> int:
	var done: int = 0
	for quest: Dictionary in QuestData.QUESTS:
		if not quest.get("main", false) and quest_state(quest["id"]) == Quest.DONE:
			done += 1
	return maxi(int(QuestData.get_quest("great_gap")["side_needed"]) - done, 0)


# --- Quests ----------------------------------------------------------------

func quest_state(id: String) -> int:
	return int((_game["quests"] as Dictionary).get(id, {}).get("s", Quest.UNSEEN))


func quest_count(id: String) -> int:
	return int((_game["quests"] as Dictionary).get(id, {}).get("n", 0))


func is_offered(quest: Dictionary) -> bool:
	for need: String in quest["needs"]:
		if quest_state(need) != Quest.DONE:
			return false
	return not quest.has("side_needed") or _favours_needed() == 0


# What this character has to say first: a reward, a new favour, a reminder.
func _quest_for(npc_id: String) -> Dictionary:
	for wanted: int in [Quest.READY, Quest.UNSEEN, Quest.ACTIVE]:
		for quest: Dictionary in QuestData.QUESTS:
			if quest["npc"] == npc_id and quest_state(quest["id"]) == wanted and is_offered(quest):
				return quest
	return {}


func accept(id: String) -> void:
	if quest_state(id) != Quest.UNSEEN:
		return
	(_game["quests"] as Dictionary)[id] = {"s": Quest.ACTIVE, "n": 0}
	var quest: Dictionary = QuestData.get_quest(id)
	# A second favour from the same friend does not turn the compass away from
	# the story.
	var now: Dictionary = QuestData.get_quest(_game["tracked"])
	if now.is_empty() or quest_state(now["id"]) != Quest.ACTIVE or not now.has("main") or now["npc"] != quest["npc"] or quest.has("main"):
		_game["tracked"] = id
	ProceduralAudio.play_sfx("quest", 1.0, -5.0)
	_hud.queue_toast(quest["title"], "New task in your journal")
	if id == "lanterns":
		items.give_glow()
	_sync_quests()
	_refresh_absolute()


## Counts `amount` toward every active quest with this goal.
func notify(event: String, amount: int = 1) -> void:
	for quest: Dictionary in QuestData.QUESTS:
		if quest["goal"] == event and quest_state(quest["id"]) == Quest.ACTIVE:
			_set_count(quest, quest_count(quest["id"]) + amount)


# Landmarks, sketches and the chord are counted from the world, not by events,
# so work done before accepting still counts.
func _refresh_absolute() -> void:
	for quest: Dictionary in QuestData.QUESTS:
		if quest_state(quest["id"]) != Quest.ACTIVE:
			continue
		match str(quest["goal"]):
			"landmark":
				_set_count(quest, _count_places(0))
			"outer":
				_set_count(quest, _count_places(1))
			"far":
				_set_count(quest, _count_places(2))
			"lookout", "wisp", "mirror", "latch":
				_set_count(quest, _count_flags(str(quest["goal"]) + "_"))
			"page":
				_set_count(quest, _count_flags("page_"))
			"hideling":
				_set_count(quest, hidelings.count())
			"berry":
				_set_count(quest, _count_flags("berry_"))
			"sketch":
				_set_count(quest, (_game["guide"] as Array).size())
			"chord":
				_set_count(quest, _chord_notes())


func _count_places(ring: int) -> int:
	var found: int = 0
	for beacon: LandmarkBeacon in _world.get_beacons():
		found += int(beacon.is_discovered() and LandmarkData.ring_of(beacon.beacon_id) == ring)
	return found


func _count_flags(prefix: String) -> int:
	var found: int = 0
	for flag: String in _game["flags"]:
		found += int(flag.begins_with(prefix))
	return found


func _set_count(quest: Dictionary, count: int) -> void:
	var goal: int = quest["count"]
	var entry: Dictionary = (_game["quests"] as Dictionary)[quest["id"]]
	if int(entry["n"]) == mini(count, goal) and count < goal:
		return
	entry["n"] = mini(count, goal)
	if count >= goal:
		entry["s"] = Quest.READY
		ProceduralAudio.play_sfx("quest", 1.25, -5.0)
		_hud.queue_toast(quest["title"], "Done. Return to %s" % QuestData.get_npc(quest["npc"])["name"])
	elif goal > 1 and count > 0:
		_hud.queue_toast(quest["title"], "%d of %d" % [count, goal])
	_sync_quests()


func complete(id: String) -> void:
	if quest_state(id) != Quest.READY:
		return
	((_game["quests"] as Dictionary)[id] as Dictionary)["s"] = Quest.DONE
	var quest: Dictionary = QuestData.get_quest(id)
	add_ink(quest["ink"])
	ProceduralAudio.play_sfx("landmark_chime", 1.12, -5.0)
	celebrate(40)
	_befriend(quest["npc"], FriendData.FAVOUR_POINTS)
	_hud.queue_toast("Favour done: " + str(quest["title"]), "+%d ink" % int(quest["ink"]))
	if _game["tracked"] == id:
		_game["tracked"] = ""
	_sync_quests()
	apply_upgrades()
	if id == "flags":
		_hud.show_toast("You learned to puff", "In the air, press the pebble button", 5.0)
	elif id == "bells":
		_hud.show_toast("Pip will come when you whistle", "Press the cricket button on open ground" if _router.touch_mode else "Press Q on open ground", 5.0)
	elif id == "supper":
		_hud.fade_through(1.2)
		_hud.show_toast("Hazel is home", "She has unpacked her pens beside the camp", 6.0)
	elif id == "evening":
		start_evening()
	elif id == "giant":
		card_requested.emit(ChapterData.CARD_TITLE, ChapterData.CARD_TEXT, "Turn the page", func() -> void:
			_hud.show_toast("The giant is a friend", "Catch its ribbon and ride along whenever you like", 6.0))
	elif id == "pollen":
		_hud.show_toast("Marigold owes you a lift", "Tap a charted place on the map to fly there", 5.0)
	for piece: String in board.grow(_done_count()):
		_hud.queue_toast("The camp grows", piece)


func track(id: String) -> void:
	_game["tracked"] = id
	_sync_quests()


func _sync_quests() -> void:
	var states: Dictionary = {}
	for quest: Dictionary in QuestData.QUESTS:
		states[quest["id"]] = quest_state(quest["id"])
	items.sync(states, _game["flags"])
	games.sync(states, _game["flags"])
	wilds.sync(states, _game["flags"])
	_sync_chapter()
	for id: String in npcs:
		var quest: Dictionary = _quest_for(id)
		var state: int = quest_state(quest["id"]) if not quest.is_empty() else -1
		if _has_news(id):
			npcs[id].set_mark("!")
			continue
		npcs[id].set_mark("!" if state == Quest.UNSEEN else ("?" if state == Quest.READY else ""))
	SaveManager.touch()
	progress_changed.emit()


## {"text": String, "pos": Vector3}. `pos` is INF when there is no one place.
func get_objective() -> Dictionary:
	if trials.is_running():
		return {"text": "", "pos": trials.get_next_point()}
	if on_the_gap:
		if quest_state("supper") == Quest.ACTIVE and _table.done:
			return {"text": "Cross to the Great Table and talk to Hazel", "pos": npcs["hazel"].global_position + Vector3.UP * 7.0}
		if _table.done:
			return {"text": "Talk to Marigold to go home, or stay for the view", "pos": npcs["marigold"].global_position + Vector3.UP * 6.0}
		return {"text": "Aim at the table and tap silk to string a line. Walk it, then chart the table", "pos": _table.global_position}
	var id: String = _tracked_quest()
	if id.is_empty():
		for npc_id: String in npcs:
			var offer: Dictionary = _quest_for(npc_id)
			if not offer.is_empty():
				return {"text": "Someone has a favour to ask: " + npcs[npc_id].display_name, "pos": npcs[npc_id].global_position + Vector3.UP * 7.0}
		return {"text": "", "pos": Vector3.INF}
	var quest: Dictionary = QuestData.get_quest(id)
	var giver: LawnNpc = npcs[quest["npc"]]
	if quest_state(id) == Quest.READY:
		return {"text": "Return to " + giver.display_name, "pos": giver.global_position + Vector3.UP * 7.0}
	var text: String = quest["title"]
	if int(quest["count"]) > 1:
		text += "  %d of %d" % [quest_count(id), int(quest["count"])]
	return {"text": text, "pos": _goal_spot(quest["goal"])}


func _tracked_quest() -> String:
	var tracked: String = _game["tracked"]
	if not tracked.is_empty() and quest_state(tracked) in [Quest.ACTIVE, Quest.READY]:
		return tracked
	for wanted: int in [Quest.READY, Quest.ACTIVE]:
		for quest: Dictionary in QuestData.QUESTS:
			if quest_state(quest["id"]) == wanted:
				return quest["id"]
	return ""


func _goal_spot(goal: String) -> Vector3:
	var at: Vector3 = _player.global_position
	var best: Vector3 = Vector3.INF
	match goal:
		"landmark":
			if not _world.get_beacons()[0].is_discovered():
				return _world.get_beacons()[0].global_position
			for beacon: LandmarkBeacon in _world.get_beacons():
				if not beacon.is_discovered() and LandmarkData.ring_of(beacon.beacon_id) == 0 and at.distance_squared_to(beacon.global_position) < at.distance_squared_to(best):
					best = beacon.global_position
		"outer", "far":
			for beacon: LandmarkBeacon in _world.get_beacons():
				if not beacon.is_discovered() and LandmarkData.ring_of(beacon.beacon_id) == (1 if goal == "outer" else 2) and at.distance_squared_to(beacon.global_position) < at.distance_squared_to(best):
					best = beacon.global_position
		"cargo", "flag", "berry", "melody":
			return games.nearest(goal, at)
		"bell", "honey", "shell", "lookout", "wisp":
			return wilds.nearest(goal, at)
		"sketch":
			for id: String in critters:
				var critter: Critter = critters[id]
				if not critter.is_discovered() and critter.is_present() and at.distance_squared_to(critter.global_position) < at.distance_squared_to(best):
					best = critter.global_position + Vector3.UP * 3.0
		"snare":
			for spider: JumpingSpider in spiders:
				if at.distance_squared_to(spider.home) < at.distance_squared_to(best):
					best = spider.home
		"warn":
			for id: String in ChapterData.WARNINGS:
				if _has_news(id) and at.distance_squared_to(npcs[id].global_position) < at.distance_squared_to(best):
					best = npcs[id].global_position + Vector3.UP * 7.0
		"mirror":
			return mirrors.nearest(at)
		"latch":
			return giant.get_goal(at)
		"hideling":
			return hidelings.hint(at)
		"page":
			var page: int = games.nearest_page(at)
			return games.page_area(page) if page >= 0 else Vector3.INF
		"table", "meet":
			return npcs["marigold"].global_position + Vector3.UP * 7.0
		_:
			return items.nearest(goal, at)
	return best


# Unsketched things and trinkets the Keen eye upgrade can point out.
func _eye_targets() -> PackedVector3Array:
	var out: PackedVector3Array = PackedVector3Array()
	var reach: float = [0.0, 35.0, 60.0, 100.0][upgrade_level("eye")]
	if reach <= 0.0 or on_the_gap:
		return out
	for id: String in critters:
		var critter: Critter = critters[id]
		if not critter.is_discovered() and critter.is_present() and _player.global_position.distance_to(critter.global_position) < reach:
			out.append(critter.global_position + Vector3.UP * 3.0)
	out.append_array(trinkets.near(_player.global_position, reach))
	out.append_array(hidelings.near(_player.global_position, reach * 0.5))
	return out


# --- Collecting ------------------------------------------------------------

func _on_collected(kind: String, index: int, _at: Vector3) -> void:
	match kind:
		"bead":
			_on_bead(_at)
		"seed", "letter":
			set_flag("%s_%d" % [kind, index])
			ProceduralAudio.play_sfx("curio_chime", 1.0, -6.0)
			notify(kind)
		"larva":
			_hud.queue_toast("A lost larva", "It follows you now. Lead it to Nurse Dot")
			ProceduralAudio.voices.babble("larva", 3, 4.0)
		"larva_home":
			set_flag("larva_%d" % index)
			ProceduralAudio.play_sfx("curio_chime", 1.15, -6.0)
		"thistledown":
			ProceduralAudio.play_sfx("wing_open", 1.3, -6.0)


func _on_picked(kind: String, index: int) -> void:
	match kind:
		"snack":
			add_stat("snack", 1.0)
			ProceduralAudio.play_sfx("bounce", 1.5, -10.0)
			if hearts < max_hearts():
				heal(1)
			else:
				add_ink(2)
		"page":
			set_flag("page_%d" % index)
			var found: int = _count_flags("page_")
			max_stat("pages", found)
			add_ink(15)
			ProceduralAudio.play_sfx("map_open", 1.0, -4.0)
			ProceduralAudio.play_sfx("curio_chime", 0.9, -6.0)
			_hud.show_toast("A torn page, %d of %d" % [found, PageData.PAGES.size()], "Read it in your journal", 4.0)
			_refresh_absolute()
			_sync_quests()
		_:
			set_flag("%s_%d" % [kind, index])
			ProceduralAudio.play_sfx("curio_chime", 1.0, -6.0)
			notify(kind)


func sketch(id: String) -> void:
	var known: Array = _game["guide"]
	if known.has(id):
		return
	known.append(id)
	var entry: Dictionary = GuideData.get_entry(id)
	if id == "spider":
		for spider: JumpingSpider in spiders:
			spider.restore(true)
	add_ink(entry["ink"])
	ProceduralAudio.play_sfx("curio_chime", 1.0, -4.0)
	_hud.show_toast(entry["name"], entry["note"], 5.0)
	if _has_voice(id):
		ProceduralAudio.voices.babble(id, 4, 5.0)
	celebrate(18)
	max_stat("sketch", known.size())
	_refresh_absolute()
	_sync_quests()


func on_landmark(_id: String) -> void:
	add_ink(25)
	max_stat("outer", _count_places(1))
	max_stat("far", _count_places(2))
	_refresh_absolute()
	_sync_quests()


func add_ink(amount: int, loud: bool = true) -> void:
	ink += amount
	_game["ink"] = ink
	_game["earned"] = int(_game["earned"]) + maxi(amount, 0)
	_check_rank()
	if loud and amount > 0:
		_hud.pop_ink(amount)
	SaveManager.touch()


func set_flag(flag: String) -> void:
	if not (_game["flags"] as Array).has(flag):
		(_game["flags"] as Array).append(flag)
	SaveManager.touch()


func _reward_pop(text: String) -> void:
	ProceduralAudio.play_sfx("curio_chime", 1.1, -5.0)
	_hud.queue_toast(text, "")


func _on_line(line: SilkLine) -> void:
	if line.is_starter:
		return
	add_stat("lines", 1.0)
	max_stat("longest", line.span_length)
	_check_chord()


func _check_chord() -> void:
	if quest_state("chord") == Quest.ACTIVE:
		_refresh_absolute()


# How many of short, middle and long are strung at this moment.
func _chord_notes() -> int:
	var found: Array[bool] = [false, false, false]
	for line: SilkLine in _silk.get_lines():
		if not line.is_starter:
			found[0 if line.span_length < 30.0 else (1 if line.span_length <= 60.0 else 2)] = true
	return found.count(true)


func _on_snared() -> void:
	add_stat("snare", 1.0)
	ProceduralAudio.play_sfx("silk_zip", 0.7, -3.0)
	_hud.queue_toast("Snared!", "Now is a good moment to sketch it")
	add_ink(10)
	notify("snare")


func _on_fooled() -> void:
	add_stat("fooled", 1.0)
	_hud.queue_toast("Just a pebble", "It lost interest")


# --- The bombardier trick --------------------------------------------------

func _on_puff() -> void:
	add_stat("puff", 1.0)
	ProceduralAudio.play_sfx("thud", 1.5, -4.0)
	ProceduralAudio.play_sfx("hiss", 1.8, -4.0)
	_puff_age = 0.0
	_puff.global_position = _player.global_position - _player.current_fwd * 2.0
	for spider: JumpingSpider in spiders:
		if spider.global_position.distance_to(_player.global_position) < PUFF_REACH:
			spider.stun()


func _build_puff() -> void:
	_puff = MeshInstance3D.new()
	_puff.name = "PuffCloud"
	_puff.top_level = true
	var ball: SphereMesh = SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 14
	ball.rings = 7
	_puff.mesh = ball
	_puff.material_override = LawnItems._bright(Color(1.0, 0.92, 0.74, 0.6))
	(_puff.material_override as StandardMaterial3D).transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_puff.visible = false
	add_child(_puff)


func _tick_puff(delta: float) -> void:
	_puff_age += delta
	_puff.visible = _puff_age < 0.45
	if _puff.visible:
		var u: float = _puff_age / 0.45
		_puff.scale = Vector3.ONE * lerpf(0.8, 5.0, sqrt(u))
		(_puff.material_override as StandardMaterial3D).albedo_color.a = 0.6 * (1.0 - u)


# --- Travel ----------------------------------------------------------------

## Why Marigold cannot carry the beetle now, or "" when she can.
func get_travel_problem() -> String:
	if on_the_gap:
		return "Marigold is already with you up here."
	if quest_state("pollen") != Quest.DONE:
		return "Marigold gives lifts to friends who help with her flowers."
	if trials.is_running():
		return "Not in the middle of a ring trial."
	return ""


## Carries the beetle to a charted place and lets go above it.
func travel(id: String) -> bool:
	if not get_travel_problem().is_empty() or _fainting >= 0.0:
		return false
	for i: int in GardenData.CAMPS.size():
		if id == "camp_%d" % i and wilds.is_pitched(i):
			_drop_at(wilds.get_camp(i) + Vector3(12.0, 0.0, 6.0), GardenData.CAMPS[i]["name"])
			return true
	for beacon: LandmarkBeacon in _world.get_beacons():
		if beacon.beacon_id == id and beacon.is_discovered():
			_drop_at(beacon.global_position, beacon.title)
			return true
	return false


func _drop_at(at: Vector3, title: String) -> void:
	_silk.cancel_pending_anchor()
	cricket.send_away()
	_player.teleport(at + Vector3.UP * 2.0)
	_player.global_position = at + Vector3(0.0, _drop_room(at), 6.0)
	_player.launch(Vector3.ZERO, 0.2)
	_player.float_time = 2.2
	_world.camera.reset_view_behind_target()
	_hud.fade_through(0.8)
	_hud.show_toast(title, "Marigold: mind the landing!", 3.0)
	ProceduralAudio.play_sfx("wing_open", 0.8, -4.0)
	add_stat("rides", 1.0)


# Under a roof, such as the boot or the pumpkin, Marigold flies lower.
func _drop_room(at: Vector3) -> float:
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(at + Vector3(0.0, 1.0, 6.0), at + Vector3(0.0, DROP_HEIGHT + 4.0, 6.0), GameConfig.PROBE_MASK)
	query.hit_back_faces = true
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	return DROP_HEIGHT if hit.is_empty() else maxf(((hit["position"] as Vector3).y - at.y) * 0.5, 1.0)


# --- Trials ----------------------------------------------------------------

func _on_trial_finished(id: String, seconds: float, medal: int) -> void:
	var best: Dictionary = (_game["trials"] as Dictionary).get(id, {"time": 0.0, "medal": 0})
	var before: int = int(best["medal"])
	var reward: int = 0
	for step: int in range(before + 1, medal + 1):
		reward += [0, 10, 20, 40][step]
	if before == 0 or seconds < float(best["time"]):
		best["time"] = snappedf(seconds, 0.01)
	best["medal"] = maxi(before, medal)
	(_game["trials"] as Dictionary)[id] = best
	ProceduralAudio.play_sfx("landmark_chime", 1.0 + 0.08 * float(medal), -4.0)
	_hud.show_toast("%s in %.1f seconds" % [["", "Bronze", "Silver", "Gold"][medal], seconds], "+%d ink" % reward if reward > 0 else "Best %.1f" % float(best["time"]), 4.0)
	if reward > 0:
		add_ink(reward)
	var golds: int = 0
	for key: String in _game["trials"]:
		golds += int(int(_game["trials"][key]["medal"]) == 3)
	max_stat("golds", golds)
	add_stat("races", 1.0)


# --- Feats and stats -------------------------------------------------------

func get_stat(id: String) -> float:
	return float((_game["stats"] as Dictionary).get(id, 0.0))


func add_stat(id: String, amount: float) -> void:
	max_stat(id, get_stat(id) + amount)


func max_stat(id: String, value: float) -> void:
	if value <= get_stat(id):
		return
	(_game["stats"] as Dictionary)[id] = snappedf(value, 0.01)
	SaveManager.touch()
	for feat: Dictionary in UpgradeData.FEATS:
		if feat["stat"] == id and value >= float(feat["goal"]) and not (_game["feats"] as Array).has(feat["id"]):
			(_game["feats"] as Array).append(feat["id"])
			add_ink(UpgradeData.FEAT_INK)
			ProceduralAudio.play_sfx("quest", 1.5, -6.0)
			celebrate(20)
			_hud.queue_toast("Feat: " + str(feat["name"]), "+%d ink" % UpgradeData.FEAT_INK)


# --- Upgrades --------------------------------------------------------------

func upgrade_level(id: String) -> int:
	return clampi(int((_game["upgrades"] as Dictionary).get(id, 0)), 0, UpgradeData.COSTS.size())


## Cost of the next step, or -1 when complete.
func upgrade_cost(id: String) -> int:
	var level: int = upgrade_level(id)
	return UpgradeData.COSTS[level] if level < UpgradeData.COSTS.size() else -1


func buy(id: String) -> bool:
	var cost: int = upgrade_cost(id)
	if cost < 0 or ink < cost:
		ProceduralAudio.play_sfx("silk_deny", 1.0, -8.0)
		return false
	ink -= cost
	_game["ink"] = ink
	(_game["upgrades"] as Dictionary)[id] = upgrade_level(id) + 1
	if id == "shell":
		hearts = max_hearts()
	apply_upgrades()
	if id == "spool":
		_silk.refill_spool(200.0)
	ProceduralAudio.play_sfx("quest", 1.35, -5.0)
	SaveManager.touch()
	progress_changed.emit()
	return true


func owns_paint(id: String) -> bool:
	return (_game["paints"] as Array).has(id)


## Wears a shell colour, buying it first if needed.
func choose_paint(id: String) -> bool:
	for paint: Dictionary in UpgradeData.PAINTS:
		if paint["id"] != id:
			continue
		if not owns_paint(id):
			if ink < int(paint["cost"]):
				ProceduralAudio.play_sfx("silk_deny", 1.0, -8.0)
				return false
			ink -= int(paint["cost"])
			_game["ink"] = ink
			(_game["paints"] as Array).append(id)
			ProceduralAudio.play_sfx("quest", 1.35, -5.0)
		_game["paint"] = id
		apply_paint()
		SaveManager.touch()
		return true
	return false


func apply_paint() -> void:
	for paint: Dictionary in UpgradeData.PAINTS:
		if paint["id"] == _game["paint"]:
			_player.set_paint(paint["colors"])


# --- Charms ----------------------------------------------------------------

func owns_charm(id: String) -> bool:
	return (_game["charms"] as Array).has(id)


func wears(id: String) -> bool:
	return (_game["worn"] as Array).has(id)


func gain_charm(id: String) -> void:
	if owns_charm(id):
		return
	(_game["charms"] as Array).append(id)
	var charm: Dictionary = GardenData.get_charm(id)
	_hud.show_toast("A charm: " + str(charm["name"]), "%s. Worn from your journal" % charm["text"], 5.0)
	if (_game["worn"] as Array).size() < most_worn():
		wear(id)
	SaveManager.touch()
	progress_changed.emit()


## Puts a charm on or takes it off. The one worn longest makes room.
func wear(id: String) -> void:
	if not owns_charm(id):
		return
	var worn: Array = _game["worn"]
	if worn.has(id):
		worn.erase(id)
	else:
		worn.append(id)
		if worn.size() > most_worn():
			worn.pop_front()
	hearts = mini(hearts, max_hearts())
	_game["hearts"] = hearts
	apply_upgrades()
	ProceduralAudio.play_sfx("ui_tick", 0.9, -8.0)
	SaveManager.touch()


func _offer_wares(npc: LawnNpc) -> void:
	var choices: Array[String] = []
	var wares: Array[String] = []
	for charm: Dictionary in GardenData.CHARMS:
		if charm.has("cost") and not owns_charm(charm["id"]):
			wares.append(charm["id"])
			choices.append("%s, %d ink" % [charm["name"], int(charm["cost"])])
	if wares.is_empty():
		_offer_gifts(npc, _idle("tansy"))
		return
	choices.append("Only looking")
	if not _gifts_for("tansy").is_empty():
		choices.append("I have a gift")
	var lines: Array[String] = ["Charms! Junk! Mostly charms! Everything in this pack fell off something bigger.", "You can only wear a few at a time. You have %d ink. What will it be?" % ink]
	dialogue_requested.emit(npc.display_name, npc.accent, lines, choices, func(index: int) -> void:
		if index == wares.size() + 1:
			_offer_gifts(npc, "A gift? In MY direction?")
		if index < 0 or index >= wares.size():
			return
		buy_charm(wares[index]))


func buy_charm(id: String) -> bool:
	var cost: int = int(GardenData.get_charm(id).get("cost", -1))
	if cost < 0 or owns_charm(id):
		return false
	if ink < cost:
		ProceduralAudio.play_sfx("silk_deny", 1.0, -8.0)
		_hud.queue_toast("Not enough ink", "%d more" % (cost - ink))
		return false
	ink -= cost
	_game["ink"] = ink
	ProceduralAudio.play_sfx("quest", 1.35, -5.0)
	gain_charm(id)
	return true


func apply_upgrades() -> void:
	_player.quiet = wears("quiet")
	_player.jump_scale = 1.16 if wears("spring") else 1.0
	items.bead_reach = 9.0 if wears("lodestone") else 3.0
	cricket.unlocked = quest_state("bells") == Quest.DONE
	_player.puff_known = quest_state("flags") == Quest.DONE
	_player.speed_scale = float(SaveManager.get_setting("walk_speed", 1.0)) * (1.0 + 0.1 * float(upgrade_level("feet")))
	_player.glide_fall = [GameConfig.GLIDE_FALL_CAP, 24.0, 18.0, 13.0][upgrade_level("wings")] * (0.78 if wears("feather") else 1.0)
	_player.grip_bonus = float(upgrade_level("hooks")) / 3.0
	_silk.max_spool = spool_size(upgrade_level("spool"))
	_silk.set_spool(_silk.spool)
	for spider: JumpingSpider in spiders:
		spider.peaceful = bool(SaveManager.get_setting("peaceful", false))


static func spool_size(level: int) -> float:
	return [GameConfig.MAX_SPOOL, 130.0, 165.0, 200.0][clampi(level, 0, 3)]


# --- Hearts ----------------------------------------------------------------

func max_hearts() -> int:
	return GameConfig.MAX_HEARTS + upgrade_level("shell") + int(wears("dewbead")) + int(hidelings != null and HideData.has_gift(hidelings.count(), "heart"))


func heal(amount: int) -> void:
	if hearts >= max_hearts() or _fainting >= 0.0:
		return
	hearts = mini(hearts + amount, max_hearts())
	_game["hearts"] = hearts
	ProceduralAudio.play_sfx("heal", 1.0, -8.0)
	SaveManager.touch()


func hurt(from: Vector3, reason: String) -> void:
	if _grace > 0.0 or _fainting >= 0.0:
		return
	_grace = GameConfig.HURT_GRACE
	hearts -= 1
	_game["hearts"] = maxi(hearts, 1)
	_hud.flash_hurt()
	ProceduralAudio.play_sfx("hurt", 1.0, -2.0)
	_world.camera.add_trauma(0.7)
	trials.cancel()
	if hearts <= 0:
		_fainting = 0.0
		_hud.show_toast("Everything goes dark", "Someone carries you to the nearest camp", 3.5)
	else:
		_hud.show_toast(reason, "%d hearts left. Dew and the camp heal you" % hearts if hearts > 1 else "One heart left. Drink dew or go back to camp", 3.0)
	_knock(from, 1.0)
	SaveManager.touch()


func _knock(from: Vector3, power: float) -> void:
	var away: Vector3 = MathNoise.tangent(_player.global_position - from, Vector3.UP, -_player.current_fwd)
	_player.launch((away * KNOCK_SPEED + Vector3.UP * 52.0) * power, 0.2)
	ProceduralAudio.play_sfx("thud", 1.0, -5.0)


# Fade out, wake at camp with full hearts. Nothing is lost.
func _tick_faint(delta: float) -> void:
	var before: float = _fainting
	_fainting += delta
	_hud.fade = clampf(_fainting / 0.9, 0.0, 1.0) if _fainting < 1.4 else clampf((2.6 - _fainting) / 1.0, 0.0, 1.0)
	if before < 1.4 and _fainting >= 1.4:
		var camp: Vector2 = LandmarkData.position_of("moss_home")
		var bed: Vector3 = Vector3(camp.x, _world.sample_height(camp.x, camp.y) + 1.0, camp.y + 2.0)
		var near: int = wilds.nearest_camp(_player.global_position)
		if near >= 0 and _player.global_position.distance_to(wilds.get_camp(near)) < _player.global_position.distance_to(bed):
			bed = wilds.get_camp(near) + Vector3(11.0, 1.0, 5.0)
		cricket.send_away()
		wilds.stop_chase()
		_player.teleport(bed)
		_world.camera.reset_view_behind_target()
		items.drop_all()
		hearts = max_hearts()
		_game["hearts"] = hearts
	if _fainting >= 2.6:
		_fainting = -1.0
		_grace = 3.0
		_hud.fade = 0.0


# --- The Great Gap ---------------------------------------------------------

# Colliders for the giants matter only here: the sprinkler rose at the end of
# the spout, and the near boards of the table.
func _build_stage() -> void:
	var spout: Vector3 = LandmarkData.SPOUT_END
	var rose: MeshUtils.Soup = MeshUtils.Soup.new()
	MeshUtils.add_lathe(rose, PackedVector2Array([Vector2(0.0, -16.0), Vector2(11.0, -14.0), Vector2(15.0, -1.5), Vector2(14.4, 0.0), Vector2(0.0, 0.2)]), 30, Color("4f7772"), Color("8db8b0"), spout)
	_stage = MeshUtils.add_solid(self, rose.to_mesh(), CreatureMeshes.body_material(), "SpoutRose", GameConfig.SurfaceType.RUSTED_IRON)
	var dots: MeshUtils.Soup = MeshUtils.Soup.new()
	for i: int in 18:
		var angle: float = float(i) * 2.4
		MeshUtils.add_lathe(dots, PackedVector2Array([Vector2(0.7, 0.1), Vector2(0.6, 0.3), Vector2(0.0, 0.3)]), 8, Color("2c4642"), Color("2c4642"), spout + Vector3(cos(angle), 0.0, sin(angle)) * (2.6 * sqrt(float(i)) + 1.0))
	MeshUtils.add_mesh_instance(self, dots.to_mesh(), CreatureMeshes.body_material(), "RoseHoles")
	var edge: Vector3 = LandmarkData.table_edge()
	var top: StaticBody3D = StaticBody3D.new()
	top.name = "TableTop"
	top.collision_layer = GameConfig.LAYER_WORLD
	top.collision_mask = 0
	SurfaceMeta.tag(top, GameConfig.SurfaceType.DRY_WOOD)
	for i: int in 5:
		var box: BoxShape3D = BoxShape3D.new()
		box.size = Vector3(820.0, 24.0, 84.0)
		var collider: CollisionShape3D = CollisionShape3D.new()
		collider.shape = box
		collider.position = Vector3(edge.x - 20.0, edge.y - 12.0, edge.z - 44.0 - 90.0 * float(i))
		top.add_child(collider)
	add_child(top)
	_build_table_setting(edge)
	var dew: DewdropNode = DewdropNode.new()
	dew.name = "SpoutDew"
	dew.setup(1.8, 0.4, true, 5.0)
	dew.position = spout + Vector3(-9.0, 1.6, 4.0)
	add_child(dew)
	_table = TableBeacon.new()
	_table.name = "GreatTable"
	_table.title = "the Great Table"
	_table.survey_radius = 14.0
	_table.hold_seconds = 3.0
	add_child(_table)
	_table.position = edge + Vector3(0.0, 4.0, -22.0)
	_table.done = (_game["flags"] as Array).has("table")
	var mark: MeshUtils.Soup = MeshUtils.Soup.new()
	CreatureMeshes.ring(mark, Vector3.UP * 2.0, 3.0, 0.22, Color("ffd766"))
	CreatureMeshes.ball(mark, Vector3.UP * 2.0, Vector3.ONE * 1.1, Color("ffe9a8"), 14, 8, Color("ffd766"))
	MeshUtils.add_mesh_instance(_table, mark.to_mesh(), CreatureMeshes.glow_material(), "Mark")
	_table.charted.connect(_on_table_charted)
	_player.add_sketchable(_table)


# What the giants left behind: crumbs, a cherry, a teaspoon and a paper map.
func _build_table_setting(edge: Vector3) -> void:
	var soup: MeshUtils.Soup = MeshUtils.Soup.new()
	for i: int in 26:
		var size: float = 0.8 + 3.0 * MathNoise.hash01(i, 1, 77)
		var at: Vector3 = edge + Vector3(-60.0 + 120.0 * MathNoise.hash01(i, 2, 77), size * 0.25, -12.0 - 58.0 * MathNoise.hash01(i, 3, 77))
		MeshUtils.add_rock(soup, at, Vector3(size, size * 0.8, size), 300 + i, Color("d9b06a").lerp(Color("a8733a"), MathNoise.hash01(i, 4, 77)), 9, 5)
	MeshUtils.add_solid(self, soup.to_mesh(), CreatureMeshes.body_material(), "Crumbs", GameConfig.SurfaceType.TERRACOTTA)
	var treats: MeshUtils.Soup = MeshUtils.Soup.new()
	CreatureMeshes.ball(treats, edge + Vector3(46.0, 10.0, -44.0), Vector3(11.0, 10.0, 11.0), Color("b3202f"), 24, 14, Color("6a1020"))
	MeshUtils.add_tube(treats, PackedVector3Array([edge + Vector3(46.0, 19.0, -44.0), edge + Vector3(52.0, 34.0, -48.0), edge + Vector3(64.0, 46.0, -50.0)]), PackedFloat32Array([0.8, 0.6, 0.9]), 7, Color("6d8a3a"), Color("7a5a30"))
	MeshUtils.add_solid(self, treats.to_mesh(), CreatureMeshes.body_material(), "Cherry", GameConfig.SurfaceType.PAINTED_ENAMEL)
	var spoon: MeshUtils.Soup = MeshUtils.Soup.new()
	CreatureMeshes.ball(spoon, edge + Vector3(-52.0, 2.4, -46.0), Vector3(15.0, 2.6, 21.0), Color("c9ced2"), 22, 9)
	MeshUtils.add_tube(spoon, PackedVector3Array([edge + Vector3(-52.0, 3.2, -64.0), edge + Vector3(-50.0, 6.0, -90.0), edge + Vector3(-44.0, 3.0, -170.0)]), PackedFloat32Array([3.0, 2.4, 4.6]), 10, Color("b8bec3"), Color("d8dde0"), 0.45)
	MeshUtils.add_solid(self, spoon.to_mesh(), CreatureMeshes.body_material(), "Teaspoon", GameConfig.SurfaceType.PAINTED_ENAMEL)


func _offer_ascent(npc: LawnNpc) -> void:
	var lines: Array[String] = ["Up? UP? I know exactly how far up! Hold on to my fuzz.", "From the spout, string a line to the table. When the wind roars, stop and hold still."]
	var choices: Array[String] = ["Carry me to the spout", "Not yet"]
	var favour: bool = quest_state("pollen") == Quest.UNSEEN
	if favour:
		choices.append("Can I help you with something?")
	elif not _gifts_for("marigold").is_empty():
		choices.append("I have a gift")
	dialogue_requested.emit(npc.display_name, npc.accent, lines, choices, func(index: int) -> void:
		if index == 2 and favour:
			_say(npc, QuestData.get_quest("pollen")["ask"], func() -> void: accept("pollen"))
		elif index == 2:
			_offer_gifts(npc, "For me? For ME?")
		elif index == 0:
			start_gap())


func _offer_descent(npc: LawnNpc) -> void:
	var lines: Array[String] = ["The lawn is that green smudge down there. Shall we?"]
	var choices: Array[String] = ["Drop me over the lawn", "Stay here"]
	dialogue_requested.emit(npc.display_name, npc.accent, lines, choices, func(index: int) -> void:
		if index == 0:
			leave_gap())


func start_gap() -> void:
	var spout: Vector3 = LandmarkData.SPOUT_END
	var edge: Vector3 = LandmarkData.table_edge()
	on_the_gap = true
	_silk.one_tap = true
	giant.set_awake(false)
	cricket.send_away()
	events.stop()
	wilds.stop_chase()
	_gust_clock = 0.0
	trials.cancel()
	items.drop_all()
	items.process_mode = Node.PROCESS_MODE_DISABLED
	_player.updraft = 0.0
	_player.area_bounds = AABB(Vector3(-120.0, GAP_FLOOR - 40.0, edge.z - 330.0), Vector3(340.0, 330.0, spout.z + 60.0 - (edge.z - 330.0)))
	_player.floor_y = GAP_FLOOR
	_player.spawn_point = spout + Vector3(0.0, 1.5, 3.0)
	_player.current_fwd = Vector3.FORWARD
	_player.teleport(_player.spawn_point)
	_world.camera.set_orbit_angles(0.0, -0.22)
	_world.camera.snap_to_target()
	npcs["marigold"].position = spout + Vector3(10.0, 0.2, 6.0)
	_rest_far_things()
	_silk.cancel_pending_anchor()
	_silk.refill_spool(200.0)
	_hud.fade_through(0.7)
	_hud.show_toast("The Great Gap", "123 millimetres of nothing, and then a table", 5.0)


func leave_gap() -> void:
	on_the_gap = false
	_silk.one_tap = false
	_sync_chapter()
	items.process_mode = Node.PROCESS_MODE_INHERIT
	WindSystem.intensity_mult = 1.0
	_player.area_bounds = AABB()
	_player.floor_y = GameConfig.RESCUE_Y
	_world.set_spawn_point()
	_silk.cancel_pending_anchor()
	var home: Vector2 = QuestData.get_npc("marigold")["pos"]
	npcs["marigold"].position = Vector3(home.x, _world.sample_height(home.x, home.y), home.y)
	_player.teleport(_player.spawn_point)
	_player.global_position = Vector3(20.0, 120.0, -90.0)
	_player.current_fwd = Vector3.BACK
	_player.launch(Vector3.UP * 10.0, 0.3)
	_world.camera.reset_view_behind_target()
	_hud.fade_through(0.7)
	_hud.show_toast("Home", "Hold jump to glide down", 4.0)


# Wind over the gap comes in beats: a warning, then a push that throws off
# anything still walking the line.
func _tick_gap(delta: float) -> void:
	_gust_clock += delta
	var beat: float = fposmod(_gust_clock, GUST_EVERY)
	var before: float = fposmod(_gust_clock - delta, GUST_EVERY)
	var warn_at: float = GUST_EVERY - GUST_WARNING - GUST_SECONDS
	var blow_at: float = GUST_EVERY - GUST_SECONDS
	if before < warn_at and beat >= warn_at:
		_hud.show_warning("A gust is coming. Stop and hold still", GUST_WARNING + 0.4)
		ProceduralAudio.play_sfx("gust", 1.0, -3.0)
	WindSystem.intensity_mult = lerpf(WindSystem.intensity_mult, 3.4 if beat >= blow_at else 1.0, MathNoise.damp(5.0, delta))
	if beat >= blow_at and _player.move_state == BugController.MoveState.SILK_WALK and _router.move_vec.length() > 0.15:
		_player.launch(Vector3(WindSystem.wind_dir.x * 46.0, 18.0, WindSystem.wind_dir.y * 46.0), 0.2)
		_hud.show_toast("The wind takes you", "Hold still while it blows", 2.5)


func _on_table_charted() -> void:
	set_flag("table")
	notify("table")
	max_stat("table", 1.0)
	add_ink(50)
	ProceduralAudio.play_sfx("landmark_chime", 0.84, -2.0)
	_hud.fade_through(1.2)
	npcs["marigold"].position = _table.position + Vector3(9.0, -4.0, -4.0)
	card_requested.emit("The Great Table", get_ending_text(), "Fold the map", func() -> void:
		_hud.show_toast("There is still a lawn down there", "Marigold has flown over to carry you home", 6.0))


func get_ending_text() -> String:
	return "\n".join([
		"From up here the whole lawn fits under one foot.",
		"The camp, the cap, the cistern, the spire. Every line of silk catches the light like a signature.",
		"",
		"No map had ever reached this far. Now one has.",
		"",
		"%d of %d places charted      %d of %d sketches" % [_world._count_found(), _world.get_beacons().size(), (_game["guide"] as Array).size(), GuideData.ENTRIES.size()],
		"%.1f metres on foot      %d lines of silk      %d favours done" % [get_stat("distance") / 1000.0, int(get_stat("lines")), _done_count()],
	])


# --- The long evening ------------------------------------------------------

func start_evening() -> void:
	if evening != null or on_the_gap:
		return
	trials.cancel()
	cricket.send_away()
	wilds.stop_chase()
	events.stop()
	evening = LongEvening.new()
	evening.name = "LongEvening"
	add_child(evening)
	_hud.fade_through(1.6)
	_world.weather.set_mood(4, true)
	heal(max_hearts())
	evening.setup(npcs, _world, sparkles)
	trials.visible = false
	_player.teleport(evening.get_floor() + Vector3(0.0, 1.0, 4.0))
	_world.camera.reset_view_behind_target()
	ProceduralAudio.set_dance(true)
	_hud.show_toast("The long evening", "Everybody came", 4.0)
	evening.spoke_up.connect(func(id: String, text: String) -> void:
		ProceduralAudio.voices.prepare(id)
		ProceduralAudio.voices.babble(id, 5, 4.0, -3.0)
		_hud.show_toast(npcs[id].display_name, text, 4.0))
	evening.ended.connect(func() -> void:
		card_requested.emit(HideData.END_TITLE, HideData.END_TEXT, "Good night", _end_evening))


func _end_evening() -> void:
	ProceduralAudio.set_dance(false)
	_hud.fade_through(1.6)
	trials.visible = true
	evening.send_home()
	evening.queue_free()
	evening = null
	_world.weather.set_mood(0, true)
	_sync_quests()
	_rest_far_things()
	_hud.show_toast("A new morning", "%d hidelings are still out there" % (HideData.COUNT - hidelings.count()) if hidelings.count() < HideData.COUNT else "Everyone is home", 6.0)


func _done_count() -> int:
	var done: int = 0
	for quest: Dictionary in QuestData.QUESTS:
		done += int(quest_state(quest["id"]) == Quest.DONE)
	return done

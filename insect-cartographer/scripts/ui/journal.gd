class_name Journal
extends CanvasLayer
## The beetle's notebook: tasks, the field guide with a turning specimen, the
## workshop where ink buys tools, and feats.

signal closed

const TABS: Array[String] = ["Tasks", "Field guide", "Workshop", "Feats", "Hazel", "Charms", "Friends", "Outfits"]

var _director: GameDirector
var _root: Control
var _panel: PanelContainer
var _tab_row: HBoxContainer
var _ink: Label
var _body: HBoxContainer
var _list: VBoxContainer
var _scroll: ScrollContainer
var _detail: VBoxContainer
var _tab: int = 0
var _entry: String = ""
var _specimen: Node3D
var _stand: Node3D
var _lens: Camera3D
var _view: SubViewportContainer


func _ready() -> void:
	layer = 22
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	visible = false


func attach_dependencies(director: GameDirector) -> void:
	_director = director


func is_open() -> bool:
	return visible


func open_journal(tab: int = -1) -> void:
	if tab >= 0:
		_tab = tab
	visible = true
	_layout()
	ProceduralAudio.play_sfx("map_open", 1.1, -8.0)
	_refresh()
	(_tab_row.get_child(_tab) as Button).grab_focus()


func close_journal() -> void:
	if not visible:
		return
	visible = false
	ProceduralAudio.play_sfx("map_open", 1.3, -11.0)
	closed.emit()


func _process(delta: float) -> void:
	if visible and _specimen != null:
		_stand.rotation.y += delta * 0.6


func _show_tab(index: int) -> void:
	_tab = index
	ProceduralAudio.play_sfx("ui_tick", 1.0, -10.0)
	_refresh()


func _refresh() -> void:
	if _director == null:
		return
	_ink.text = "%d ink" % _director.ink
	for i: int in TABS.size():
		(_tab_row.get_child(i) as Button).disabled = i == _tab
	_clear(_list)
	_clear(_detail)
	_view.visible = false
	_drop_specimen()
	match _tab:
		0:
			_fill_tasks()
		1:
			_fill_guide()
		2:
			_fill_workshop()
		3:
			_fill_feats()
		4:
			_fill_pages()
		5:
			_fill_charms()
		6:
			_fill_friends()
		7:
			_fill_outfits()


# --- Tabs ------------------------------------------------------------------

func _fill_tasks() -> void:
	var shown: int = 0
	for wanted: int in [GameDirector.Quest.READY, GameDirector.Quest.ACTIVE]:
		for quest: Dictionary in QuestData.QUESTS:
			var id: String = quest["id"]
			if _director.quest_state(id) != wanted:
				continue
			shown += 1
			var giver: String = QuestData.get_npc(quest["npc"])["name"]
			var text: String = "Return to %s" % giver if wanted == GameDirector.Quest.READY else str(quest["task"])
			if int(quest["count"]) > 1 and wanted == GameDirector.Quest.ACTIVE:
				text += "\n%d of %d" % [_director.quest_count(id), int(quest["count"])]
			var tracked: bool = _director._tracked_quest() == id
			_row(quest["title"], text, "Following" if tracked else "Follow", not tracked, func() -> void:
				_director.track(id)
				_refresh())
	if shown == 0:
		_note("No open tasks. Anyone wearing a yellow ! has a favour to ask.")
	_list.add_child(UiKit.heading("On the notice board", 24))
	for entry: Dictionary in _director.board.get_jobs():
		var job: Dictionary = entry["job"]
		_row(job["text"], "%d ink" % int(job["ink"]), "Done" if entry["done"] else "%d / %d" % [int(entry["count"]), int(job["count"])], false, Callable())
	_note("Three new jobs go up every dawn.")
	_detail.add_child(UiKit.heading("Favours done", 22))
	var done: int = 0
	for quest: Dictionary in QuestData.QUESTS:
		if _director.quest_state(quest["id"]) == GameDirector.Quest.DONE:
			_line(_detail, str(quest["title"]), UiKit.MOSS)
			done += 1
	if done == 0:
		_line(_detail, "None yet", UiKit.INK_SOFT)
	_detail.add_child(UiKit.heading("Ring trials", 22))
	for i: int in LawnLayout.TRIALS.size():
		var course: Dictionary = LawnLayout.TRIALS[i]
		var best: Dictionary = (SaveManager.get_game()["trials"] as Dictionary).get(course["id"], {})
		var result: String = "not run yet, gold under %d s" % int(course["gold"])
		if not best.is_empty():
			result = "%s, %.1f s (gold %d s)" % [["", "bronze", "silver", "gold"][int(best["medal"])], float(best["time"]), int(course["gold"])]
		_line(_detail, "%s: %s" % [course["name"], result], UiKit.INK_SOFT)


func _fill_guide() -> void:
	var known: Array = SaveManager.get_game()["guide"]
	_note("%d of %d sketched. Hold the pen near a creature or find to draw it." % [known.size(), GuideData.ENTRIES.size()])
	var grid: GridContainer = GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override(&"h_separation", 8)
	grid.add_theme_constant_override(&"v_separation", 8)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_child(grid)
	if _entry.is_empty():
		_entry = str(known[known.size() - 1]) if not known.is_empty() else str(GuideData.ENTRIES[0]["id"])
	for entry: Dictionary in GuideData.ENTRIES:
		var id: String = entry["id"]
		var button: Button = Button.new()
		button.text = str(entry["name"]) if known.has(id) else "?  " + GuideData.when_text(entry)
		button.custom_minimum_size.y = 48.0
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.clip_text = true
		button.add_theme_font_size_override(&"font_size", 17)
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		if not known.has(id):
			button.add_theme_color_override(&"font_color", UiKit.INK_SOFT)
		button.pressed.connect(func() -> void:
			_entry = id
			_show_entry())
		grid.add_child(button)
	_show_entry()


func _show_entry() -> void:
	_clear(_detail)
	_drop_specimen()
	var entry: Dictionary = GuideData.get_entry(_entry)
	var found: bool = (SaveManager.get_game()["guide"] as Array).has(_entry)
	_detail.add_child(UiKit.heading(entry["name"] if found else "Not yet sketched", 27))
	_line(_detail, GuideData.when_text(entry), UiKit.BRASS.darkened(0.25))
	_line(_detail, entry["note"] if found else "Rumour: " + str(entry["hint"]), UiKit.INK)
	_view.visible = found
	if not found:
		return
	_specimen = Node3D.new()
	_stand.add_child(_specimen)
	CreatureMeshes.build(_entry, _specimen)
	var bounds: AABB = AABB()
	var first: bool = true
	for node: Node in _specimen.find_children("*", "MeshInstance3D", true, false):
		var part: MeshInstance3D = node as MeshInstance3D
		var box: AABB = _specimen.global_transform.affine_inverse() * part.global_transform * part.get_aabb()
		bounds = box if first else bounds.merge(box)
		first = false
	var size: float = 3.6 / maxf(bounds.size.length(), 0.1)
	_specimen.scale = Vector3.ONE * size
	_specimen.position = -bounds.get_center() * size


func _fill_workshop() -> void:
	_note("Ink comes from sketches, places, favours, feats and the coloured beads in the grass.")
	for upgrade: Dictionary in UpgradeData.UPGRADES:
		var id: String = upgrade["id"]
		var level: int = _director.upgrade_level(id)
		var cost: int = _director.upgrade_cost(id)
		var steps: Array = upgrade["steps"]
		var text: String = str(upgrade["text"])
		text += "\nNow: %s" % (steps[level - 1] if level > 0 else "plain")
		if cost >= 0:
			text += "    Next: %s" % steps[level]
		_row("%s  %s" % [upgrade["name"], "●".repeat(level) + "○".repeat(steps.size() - level)], text, "%d ink" % cost if cost >= 0 else "Complete", cost >= 0 and _director.ink >= cost, func() -> void:
			_director.buy(id)
			_refresh())
	_list.add_child(UiKit.heading("Shell colours", 24))
	for paint: Dictionary in UpgradeData.PAINTS:
		var id: String = paint["id"]
		var owned: bool = _director.owns_paint(id)
		var worn: bool = SaveManager.get_game()["paint"] == id
		var cost: int = paint["cost"]
		_row(paint["name"], "You own this colour" if owned else "A new coat for the wing cases", "Wearing" if worn else ("Wear" if owned else "%d ink" % cost), not worn and (owned or _director.ink >= cost), func() -> void:
			_director.choose_paint(id)
			_refresh())
	_detail.add_child(UiKit.heading("Good to know", 22))
	for tip: String in [
		"Hold the pebble button to tuck in your legs. Hunters forget about pebbles.",
		"Silk strung low over the ground trips a jumping spider.",
		"Slate that shimmers makes warm air. Glide into it to rise.",
		"Big flowers bounce. So do beetles.",
		"Dew and the camp both mend hearts.",
		"The leaf tent at camp lets you choose the hour.",
		"Silk that slopes down is a slide.",
		"Pale leaves on the pond sink if you linger.",
		"Climb the giant pencils and draw the view to fill in the map.",
		"Tap empty paper on the map to set a pin.",
	]:
		_line(_detail, tip, UiKit.INK_SOFT)


func _fill_feats() -> void:
	var earned: Array = SaveManager.get_game()["feats"]
	_note("%d of %d feats. Each is worth %d ink." % [earned.size(), UpgradeData.FEATS.size(), UpgradeData.FEAT_INK])
	for feat: Dictionary in UpgradeData.FEATS:
		var done: bool = earned.has(feat["id"])
		var progress: String = "Done" if done else "%d / %d" % [int(_director.get_stat(feat["stat"])), int(feat["goal"])]
		_row(feat["name"], feat["text"], progress, false, Callable())
	_detail.add_child(UiKit.heading("So far", 22))
	for line: String in [
		"%.1f metres walked" % (_director.get_stat("distance") / 1000.0),
		"%d lines strung, the longest %d mm" % [int(_director.get_stat("lines")), int(_director.get_stat("longest"))],
		"%d seconds in the air on open wings" % int(_director.get_stat("glide")),
		"%d mm above the lawn at the highest" % int(_director.get_stat("height")),
		"%d%% of the map explored" % int(_director._world.herbarium_map.get_explored_share() * 100.0),
		"%d mm sailed, %d mm slid down silk" % [int(_director.get_stat("sail")), int(_director.get_stat("zip"))],
		"%d lifts from Marigold, %.1f metres on Pip" % [int(_director.get_stat("rides")), _director.get_stat("ride") / 1000.0],
		"%d of %d camps, %d of %d pencils, %d of %d chests, %d of %d wisps" % [int(_director.get_stat("camps")), GardenData.CAMPS.size(), int(_director.get_stat("lookouts")), GardenData.LOOKOUTS.size(),
			int(_director.get_stat("chests")), GardenData.CHESTS.size(), int(_director.get_stat("wisps")), GardenData.WISPS.size()],
		"%d stray events followed" % int(_director.get_stat("events")),
		"%d ink earned in all" % int(SaveManager.get_game()["earned"]),
	]:
		_line(_detail, line, UiKit.INK_SOFT)


func _fill_pages() -> void:
	var flags: Array = SaveManager.get_game()["flags"]
	var found: int = 0
	for i: int in PageData.PAGES.size():
		found += int(flags.has("page_%d" % i))
	_note("%d of %d pages from the journal of Hazel, the last cartographer." % [found, PageData.PAGES.size()])
	for i: int in PageData.PAGES.size():
		var page: Dictionary = PageData.PAGES[i]
		if flags.has("page_%d" % i):
			_line(_list, str(page["text"]), UiKit.INK)
		else:
			_line(_list, "Missing. " + str(page["hint"]), UiKit.INK_SOFT)
	_detail.add_child(UiKit.heading("Hazel", 26))
	_line(_detail, "Cartographer before you. Left one autumn to look at a dark shape in the sky. Everyone says she was eaten." if found < PageData.PAGES.size() else "Cartographer before you. Lives on the Great Table. Not eaten.", UiKit.INK_SOFT)


func _fill_charms() -> void:
	_note("Wear up to %d at a time. Some are hidden in the far garden, and Tansy the pedlar sells the rest by the great flower pot." % _director.most_worn())
	for charm: Dictionary in GardenData.CHARMS:
		var id: String = charm["id"]
		if _director.owns_charm(id):
			_row(charm["name"], charm["text"], "Take off" if _director.wears(id) else "Wear", true, func() -> void:
				_director.wear(id)
				_refresh())
		else:
			_row("?  " + str(charm["name"]), "Tansy sells it for %d ink" % int(charm["cost"]) if charm.has("cost") else "Hidden. %s" % charm["where"], "", false, Callable())
	_detail.add_child(UiKit.heading("Around your neck", 24))
	var worn: Array = SaveManager.get_game()["worn"]
	for id: String in worn:
		var charm: Dictionary = GardenData.get_charm(id)
		_line(_detail, "%s: %s" % [charm["name"], str(charm["text"]).to_lower()], UiKit.INK)
	for i: int in _director.most_worn() - worn.size():
		_line(_detail, "An empty loop of thread", UiKit.INK_SOFT)


func _fill_friends() -> void:
	_note("A chat each day, a favour or a gift brings you closer. Friends have more to say, and a friend for life gives you something to wear.")
	for npc: Dictionary in QuestData.NPCS:
		var id: String = npc["id"]
		if _director.friend_points(id) <= 0:
			continue
		var hearts: int = _director.friend_hearts(id)
		var likes: Dictionary = FriendData.FRIENDS[id]
		var text: String = "Likes: ?"
		if hearts >= 3:
			text = "Loves a %s, likes a %s" % [FriendData.get_trinket(likes["loves"])["name"], FriendData.get_trinket(likes["likes"])["name"]]
		elif hearts >= 1:
			text = "Likes a %s" % FriendData.get_trinket(likes["likes"])["name"]
		if hearts < FriendData.HEARTS.size():
			text += "\n%d of %d to the next heart" % [_director.friend_points(id), FriendData.HEARTS[hearts]]
		_row(npc["name"], text, "\u2665".repeat(hearts) + "\u2661".repeat(FriendData.HEARTS.size() - hearts), false, Callable())
	var known: int = _director.npcs.keys().filter(func(id: String) -> bool: return _director.friend_points(id) > 0).size()
	_note("%d of %d neighbours met." % [known, QuestData.NPCS.size()])
	_detail.add_child(UiKit.heading("Your trinkets", 24))
	for trinket: Dictionary in FriendData.TRINKETS:
		_line(_detail, "%d  %s" % [_director.trinket_count(trinket["id"]), trinket["name"]], UiKit.INK)
	_line(_detail, "They wash up in the grass every dawn. Chests and passing events have them too. One gift a day for each friend.", UiKit.INK_SOFT)


func _fill_outfits() -> void:
	var owned: Array = SaveManager.get_game()["hats"]
	_note("%d of %d things to wear. Some come with rank, some from hidelings, the rest from friends for life." % [owned.size(), FriendData.HATS.size()])
	for hat: Dictionary in FriendData.HATS:
		var id: String = hat["id"]
		if owned.has(id):
			_row(hat["name"], _origin(hat, "Earned at rank %d", "From %s", "From the hidelings"), "Take off" if SaveManager.get_game()["hat"] == id else "Put on", true, func() -> void:
				_director.put_on(id)
				_refresh())
		else:
			_row("?", _origin(hat, "Rank %d", "%s has one like it", "The hidelings have one like it"), "", false, Callable())
	var game: Dictionary = SaveManager.get_game()
	var rank: int = maxi(int(game["rank"]), 1)
	_detail.add_child(UiKit.heading("Rank %d: %s" % [rank, FriendData.RANKS[rank - 1]["title"]], 24))
	if rank < FriendData.RANKS.size():
		_line(_detail, "%d of %d ink earned for the next rank" % [int(game["earned"]), int(FriendData.RANKS[rank]["ink"])], UiKit.INK)
	for i: int in FriendData.RANKS.size():
		_line(_detail, "%d  %s" % [i + 1, FriendData.RANKS[i]["title"]], UiKit.MOSS if i < rank else UiKit.INK_SOFT)


# Where a thing to wear comes from, in one of three wordings.
static func _origin(hat: Dictionary, by_rank: String, by_friend: String, by_seed: String) -> String:
	if hat.has("rank"):
		return by_rank % int(hat["rank"])
	var friend: Dictionary = QuestData.get_npc(hat["id"])
	return by_seed if friend.is_empty() else by_friend % friend["name"]


# --- Pieces ----------------------------------------------------------------

func _row(title: String, text: String, action: String, enabled: bool, pressed: Callable) -> void:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 14)
	var words: VBoxContainer = VBoxContainer.new()
	words.add_theme_constant_override(&"separation", -1)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_child(UiKit.heading(title, 21))
	_line(words, text, UiKit.INK_SOFT)
	row.add_child(words)
	if pressed.is_valid():
		var button: Button = Button.new()
		button.text = action
		button.disabled = not enabled
		button.custom_minimum_size = Vector2(124.0, 50.0)
		button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		button.pressed.connect(pressed)
		row.add_child(button)
	else:
		var label: Label = Label.new()
		label.text = action
		label.add_theme_color_override(&"font_color", UiKit.MOSS if action == "Done" else UiKit.INK_SOFT)
		row.add_child(label)
	_list.add_child(row)


func _note(text: String) -> void:
	_line(_list, text, UiKit.INK)


static func _line(parent: Control, text: String, color: Color) -> void:
	var label: Label = Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.add_theme_font_size_override(&"font_size", 17)
	label.add_theme_color_override(&"font_color", color)
	parent.add_child(label)


static func _clear(box: Control) -> void:
	for child: Node in box.get_children():
		box.remove_child(child)
		child.queue_free()


func _drop_specimen() -> void:
	if _specimen != null:
		_specimen.queue_free()
		_specimen = null


func _build_ui() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = UiKit.theme()
	add_child(_root)
	var shade: ColorRect = ColorRect.new()
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.13, 0.10, 0.06, 0.62)
	_root.add_child(shade)
	_panel = PanelContainer.new()
	_root.add_child(_panel)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 14)
	_panel.add_child(column)
	var top: HBoxContainer = HBoxContainer.new()
	top.add_theme_constant_override(&"separation", 10)
	column.add_child(top)
	_tab_row = HBoxContainer.new()
	_tab_row.add_theme_constant_override(&"separation", 8)
	_tab_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_tab_row)
	for i: int in TABS.size():
		var tab: Button = Button.new()
		tab.text = TABS[i]
		tab.custom_minimum_size = Vector2(92.0, 52.0)
		tab.pressed.connect(_show_tab.bind(i))
		_tab_row.add_child(tab)
	_ink = UiKit.heading("", 24)
	_ink.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	top.add_child(_ink)
	var close: Button = Button.new()
	close.text = "Close"
	close.custom_minimum_size = Vector2(100.0, 52.0)
	close.pressed.connect(close_journal)
	top.add_child(close)
	_body = HBoxContainer.new()
	_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body.add_theme_constant_override(&"separation", 26)
	column.add_child(_body)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.size_flags_stretch_ratio = 1.55
	_body.add_child(_scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override(&"separation", 14)
	_scroll.add_child(_list)
	var side: VBoxContainer = VBoxContainer.new()
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side.add_theme_constant_override(&"separation", 10)
	_body.add_child(side)
	_view = SubViewportContainer.new()
	_view.stretch = true
	_view.custom_minimum_size.y = 260.0
	side.add_child(_view)
	_build_viewer()
	_detail = VBoxContainer.new()
	_detail.add_theme_constant_override(&"separation", 8)
	side.add_child(_detail)
	_root.resized.connect(_layout)


func _build_viewer() -> void:
	var viewport: SubViewport = SubViewport.new()
	viewport.own_world_3d = true
	viewport.transparent_bg = true
	viewport.msaa_3d = Viewport.MSAA_2X
	viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	_view.add_child(viewport)
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(UiKit.PAPER_DARK, 0.0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("fff3dc")
	env.ambient_light_energy = 0.65
	var holder: WorldEnvironment = WorldEnvironment.new()
	holder.environment = env
	viewport.add_child(holder)
	var lamp: DirectionalLight3D = DirectionalLight3D.new()
	lamp.rotation_degrees = Vector3(-50.0, 35.0, 0.0)
	lamp.light_energy = 1.3
	viewport.add_child(lamp)
	_stand = Node3D.new()
	viewport.add_child(_stand)
	_lens = Camera3D.new()
	_lens.fov = 38.0
	_lens.position = Vector3(0.0, 2.0, 5.2)
	_lens.rotation.x = -0.36
	viewport.add_child(_lens)


func _layout() -> void:
	var margins: Vector4 = UiKit.safe_margins(get_viewport())
	_panel.position = Vector2(margins.x + 34.0, margins.y + 24.0)
	_panel.size = Vector2(_root.size.x - margins.x - margins.z - 68.0, _root.size.y - margins.y - margins.w - 48.0)

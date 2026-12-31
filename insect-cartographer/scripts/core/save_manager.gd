extends Node
## Versioned JSON save with atomic writes (autoload `SaveManager`).

signal settings_changed(settings: Dictionary)
signal progress_changed()

const SAVE_VERSION: int = 2
const AUTOSAVE_DELAY: float = 0.8
const DEFAULT_SETTINGS: Dictionary = {
	"camera_sensitivity": 1.0,
	"invert_y": false,
	"reduced_motion": false,
	"graphics_quality": 1,
	"vol_master": 0.9,
	"vol_ambience": 0.7,
	"vol_sfx": 0.85,
	"vol_music": 0.6,
	"vol_voices": 0.8,
	"walk_speed": 1.0,
	"peaceful": false,
	"fps_cap": 60,
	"auto_resolution": true,
	"show_fps": false,
}

var data: Dictionary = _default_data()
var save_path: String = "user://insect_cartographer.json"

var _dirty: bool = false
var _dirty_for: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_from_path(save_path)


func _process(delta: float) -> void:
	if not _dirty:
		return
	_dirty_for += delta
	if _dirty_for >= AUTOSAVE_DELAY:
		flush()


func _notification(what: int) -> void:
	# Android may kill a backgrounded app without another callback.
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_EXIT_TREE:
		flush()


## Writes pending changes now.
func flush() -> void:
	if not _dirty:
		return
	_dirty = false
	_dirty_for = 0.0
	save_to_path(save_path)


## Loads `path`, falling back to its backup copy. Returns false and leaves
## defaults in place when neither can be read.
func load_from_path(path: String) -> bool:
	var parsed: Variant = _read_json(path)
	if not parsed is Dictionary:
		parsed = _read_json(path + ".bak")
	data = _default_data()
	if not parsed is Dictionary:
		return false
	_merge_loaded(parsed as Dictionary)
	return true


## Write to a temp file, keep the previous save as .bak, then rename into place.
func save_to_path(path: String) -> bool:
	var tmp_path: String = path + ".tmp"
	var file: FileAccess = FileAccess.open(tmp_path, FileAccess.WRITE)
	if file == null:
		push_warning("SaveManager: cannot write %s" % tmp_path)
		return false
	file.store_string(JSON.stringify(data, "\t"))
	file.flush()
	var write_error: Error = file.get_error()
	file.close()
	if write_error != OK:
		return false
	if FileAccess.file_exists(path):
		if FileAccess.file_exists(path + ".bak"):
			DirAccess.remove_absolute(path + ".bak")
		DirAccess.rename_absolute(path, path + ".bak")
	return DirAccess.rename_absolute(tmp_path, path) == OK


func mark_landmark(id: String) -> bool:
	return _mark("landmarks", id)


func mark_curio(id: String) -> bool:
	return _mark("curios", id)


func mark_landmark_discovered(id: String) -> bool:
	return mark_landmark(id)


func record_discovery(id: String) -> bool:
	return mark_landmark(id)


func is_landmark_discovered(id: String) -> bool:
	return (data["landmarks"] as Array).has(id)


func is_curio_found(id: String) -> bool:
	return (data["curios"] as Array).has(id)


## Records are JSON-safe dictionaries: {"a": [x, y, z], "b": [x, y, z], "sag": float}.
func set_silk_lines(records: Array[Dictionary]) -> void:
	data["silk_lines"] = records.duplicate(true)
	_queue_save()
	progress_changed.emit()


func save_silk_lines(records: Array[Dictionary]) -> void:
	set_silk_lines(records)


func get_silk_lines() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for record: Variant in data["silk_lines"] as Array:
		if record is Dictionary:
			out.append(record as Dictionary)
	return out


func set_spool(amount: float) -> void:
	data["spool"] = amount
	_queue_save()


func get_spool(default_amount: float) -> float:
	return float(data.get("spool", default_amount))


func set_explored(encoded: String) -> void:
	if data["explored"] != encoded:
		data["explored"] = encoded
		_queue_save()


func get_explored() -> String:
	return str(data["explored"])


func get_setting(key: String, default_value: Variant) -> Variant:
	return (data["settings"] as Dictionary).get(key, default_value)


func set_setting(key: String, value: Variant) -> void:
	var settings: Dictionary = data["settings"]
	if settings.has(key) and settings[key] == value:
		return
	settings[key] = value
	_queue_save()
	settings_changed.emit(settings.duplicate())


func get_settings() -> Dictionary:
	return (data["settings"] as Dictionary).duplicate()


## Clears exploration progress and keeps the player's settings.
func reset_progress() -> void:
	var settings: Dictionary = data["settings"]
	data = _default_data()
	data["settings"] = settings
	_queue_save()
	progress_changed.emit()


func _mark(bucket: String, id: String) -> bool:
	var found: Array = data[bucket]
	if id.is_empty() or found.has(id):
		return false
	found.append(id)
	_queue_save()
	progress_changed.emit()
	return true


func _queue_save() -> void:
	if not _dirty:
		_dirty_for = 0.0
	_dirty = true


static func _default_data() -> Dictionary:
	return {
		"version": SAVE_VERSION,
		"landmarks": [],
		"curios": [],
		"silk_lines": [],
		"explored": "",
		"game": default_game(),
		"settings": DEFAULT_SETTINGS.duplicate(),
	}


## Everything the full game tracks. Values keep the type given here.
static func default_game() -> Dictionary:
	return {
		"started": false, "ink": 0, "earned": 0, "hearts": GameConfig.MAX_HEARTS, "mood": 0, "milestones": 0, "tracked": "",
		"guide": [], "feats": [], "flags": [], "upgrades": {}, "quests": {}, "stats": {}, "trials": {}, "board": [], "paint": "emerald", "paints": ["emerald"],
		"charms": [], "worn": [], "pin": [],
		"friends": {}, "trinkets": {}, "chatted": [], "gifted": [], "hats": [], "hat": "", "rank": 0, "day": 1,
	}


func get_game() -> Dictionary:
	return data["game"]


## Call after changing the dictionary returned by get_game().
func touch() -> void:
	_queue_save()


static func _read_json(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	var parser: JSON = JSON.new()
	if parser.parse(FileAccess.get_file_as_string(path)) != OK:
		push_warning("SaveManager: %s is damaged and was ignored" % path)
		return null
	return parser.data


# Only accepts values whose type matches the default, so a hand-edited or
# older file can never put the wrong type into `data`.
func _merge_loaded(loaded: Dictionary) -> void:
	for key: String in ["landmarks", "curios"]:
		if loaded.get(key) is Array:
			for id: Variant in loaded[key] as Array:
				if id is String and not (data[key] as Array).has(id):
					(data[key] as Array).append(id)
	if loaded.get("silk_lines") is Array:
		data["silk_lines"] = loaded["silk_lines"]
	if loaded.get("explored") is String:
		data["explored"] = loaded["explored"]
	if loaded.get("spool") is float:
		data["spool"] = loaded["spool"]
	if loaded.get("game") is Dictionary:
		var saved: Dictionary = loaded["game"]
		var game: Dictionary = data["game"]
		for key: String in game:
			var value: Variant = saved.get(key)
			if game[key] is int and not game[key] is bool and (value is float or value is int):
				game[key] = int(value)
			elif typeof(value) == typeof(game[key]):
				game[key] = value
	if loaded.get("settings") is Dictionary:
		var incoming: Dictionary = loaded["settings"]
		var settings: Dictionary = data["settings"]
		for key: String in DEFAULT_SETTINGS:
			var fallback: Variant = DEFAULT_SETTINGS[key]
			var value: Variant = incoming.get(key)
			if fallback is bool and value is bool:
				settings[key] = value
			elif fallback is int and not fallback is bool and (value is float or value is int):
				settings[key] = int(value)
			elif fallback is float and (value is float or value is int):
				settings[key] = float(value)

class_name LandmarkData
extends RefCounted
## The one registry of places. Two scales share a world measured in millimetres:
## the seven macro-lawn landmarks are playable and chartable, and the garden
## giants beyond them are scenery on the horizon.

const WORLD_HALF: float = 140.0
const SPAWN: Vector2 = Vector2(0.0, 0.0)

const CAP_RAMP_BASE: Vector2 = Vector2(30.0, -22.0)
const SILK_POST_A: Vector2 = Vector2(28.0, 22.0)
const SILK_POST_B: Vector2 = Vector2(12.0, 14.0)
const SILK_POST_HEIGHT: float = 15.0

const LANDMARKS: Array[Dictionary] = [
	{"id": "moss_home", "kind": "camp_moss", "prop": "MossCamp", "title": "First Moss Camp", "pos": Vector2(8.0, -6.0), "flat": 11.0, "accent": Color("7fae5a"),
		"note": "Soft ground, dry leaf, a good place to start a map."},
	{"id": "bottle_cap_ridge", "kind": "bottle_cap", "prop": "BottleCap", "title": "Brass Crown Cap", "pos": Vector2(48.0, -34.0), "flat": 20.0, "accent": Color("d9a441"),
		"note": "Twenty bent teeth and a lacquered roof. Slippery when wet."},
	{"id": "dew_basin", "kind": "dew_cistern", "prop": "DewCistern", "title": "Dew Cistern", "pos": Vector2(-42.0, 30.0), "flat": 17.0, "accent": Color("5fb3c4"),
		"note": "Cold, clear and always full before the sun gets here."},
	{"id": "thistle_top", "kind": "thistle_spire", "prop": "ThistleSpire", "title": "Thistle Spire", "pos": Vector2(16.0, -68.0), "flat": 12.0, "accent": Color("a57bc9"),
		"note": "The highest pen stroke on the lawn. The wind lives up here."},
	{"id": "bark_overhang", "kind": "bark_arch", "prop": "BarkArch", "title": "Bark Arch", "pos": Vector2(-54.0, -24.0), "flat": 23.0, "accent": Color("b07a4b"),
		"note": "Charted upside down, from the shaded side."},
	{"id": "silk_waypost", "kind": "silk_anchor", "prop": "SilkWayposts", "title": "Twin Silk Posts", "pos": Vector2(20.0, 18.0), "flat": 14.0, "accent": Color("d8cfe6"),
		"note": "Someone strung a line here long before me."},
	{"id": "curio_elytra", "kind": "curio", "prop": "CurioShrine", "title": "Amber Wing Case", "pos": Vector2(-18.0, 58.0), "flat": 11.0, "accent": Color("e08a3c"),
		"note": "A single wing case, left standing like a door."},
]

# Garden giants, kept from the original notes at true millimetre scale.
const PICNIC_TABLE_TOP_Y: float = 416.0
const SPOUT_END: Vector3 = Vector3(50.0, 345.0, -185.0)
const SPOUT_GAP: float = 123.15
const POT_XZ: Vector2 = Vector2(-260.0, 370.0)
const POT_RIM_HEIGHT: float = 82.0


static func ids() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for entry: Dictionary in LANDMARKS:
		out.append(str(entry["id"]))
	return out


static func get_entry(id: String) -> Dictionary:
	for entry: Dictionary in LANDMARKS:
		if entry["id"] == id:
			return entry
	return {}


static func position_of(id: String) -> Vector2:
	return get_entry(id).get("pos", Vector2.ZERO)


static func is_curio(id: String) -> bool:
	return get_entry(id).get("kind", "") == "curio"


## Table edge point facing the spout, exactly SPOUT_GAP away and level with the top.
static func table_edge() -> Vector3:
	var rise: float = PICNIC_TABLE_TOP_Y - SPOUT_END.y
	var run: float = sqrt(SPOUT_GAP * SPOUT_GAP - rise * rise)
	return Vector3(SPOUT_END.x, PICNIC_TABLE_TOP_Y, SPOUT_END.z - run)


## Circles that scattered plants must keep clear, as (x, z, radius).
static func exclusions() -> Array[Vector3]:
	var out: Array[Vector3] = [Vector3(SPAWN.x, SPAWN.y, 7.0), Vector3(CAP_RAMP_BASE.x, CAP_RAMP_BASE.y, 8.0)]
	for entry: Dictionary in LANDMARKS:
		var pos: Vector2 = entry["pos"]
		out.append(Vector3(pos.x, pos.y, float(entry["flat"]) * 0.86))
	return out

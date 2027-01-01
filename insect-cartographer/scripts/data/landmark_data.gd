class_name LandmarkData
extends RefCounted
## The one registry of places. Two scales share a world measured in millimetres:
## the landmarks are playable and chartable (seven inside the first lawn, six in
## the outer lands, eight in the far garden), and the garden giants tower over them.

const WORLD_HALF: float = 480.0
## Where earlier versions of the lawn ended. Old saves are converted from them.
const OLD_HALF: float = 140.0
const MID_HALF: float = 240.0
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
	{"id": "lily_pond", "kind": "lily_pad", "prop": "LilyPond", "title": "Lily Pond", "pos": POND, "flat": 12.0, "accent": Color("6fc3a8"), "outer": true,
		"note": "A sea, with a far shore. The leaves are ships if you lean."},
	{"id": "mushroom_hollow", "kind": "mushroom", "prop": "MushroomHollow", "title": "Mushroom Hollow", "pos": Vector2(-20.0, -184.0), "flat": 12.0, "accent": Color("8f7be0"), "outer": true,
		"note": "The caps sing when you land on them. They glow when nobody looks."},
	{"id": "brickfall", "kind": "brick", "prop": "Brickfall", "title": "Brickfall", "pos": Vector2(-190.0, -24.0), "flat": 58.0, "accent": Color("c8603f"), "outer": true,
		"note": "Three red mountains. Someone baked them."},
	{"id": "strawberry_vale", "kind": "strawberry", "prop": "StrawberryVale", "title": "Strawberry Vale", "pos": Vector2(40.0, 188.0), "flat": 14.0, "accent": Color("e0484a"), "outer": true,
		"note": "Red moons on green strings. Lunch, for a month."},
	{"id": "ant_hill", "kind": "ant_hill", "prop": "AntHill", "title": "The Ant Hill", "pos": Vector2(-164.0, 160.0), "flat": 12.0, "accent": Color("b98a4a"), "outer": true,
		"note": "Forty thousand people and not one door."},
	{"id": "fallen_jar", "kind": "glass_jar", "prop": "FallenJar", "title": "The Fallen Jar", "pos": Vector2(172.0, -172.0), "flat": 34.0, "accent": Color("a9d6d8"), "outer": true,
		"note": "Weather stops at the glass. An archive needs that."},
	{"id": "boot_town", "kind": "boot", "prop": "BootTown", "title": "Boot Town", "pos": Vector2(345.0, 34.0), "flat": 66.0, "accent": Color("4f86a8"), "far": true,
		"note": "A whole street inside one lost boot. The rent is reasonable."},
	{"id": "sandpit", "kind": "sand", "prop": "Sandpit", "title": "The Great Sandpit", "pos": SAND, "flat": 24.0, "accent": Color("dcb765"), "far": true,
		"note": "A desert with a castle. Walk around the funnels, not into them."},
	{"id": "stone_gnome", "kind": "gnome", "prop": "StoneGnome", "title": "The Stone Gnome", "pos": Vector2(48.0, 388.0), "flat": 44.0, "accent": Color("b0584a"), "far": true,
		"note": "He has never answered a single question. A good listener."},
	{"id": "blue_teacup", "kind": "teacup", "prop": "BlueTeacup", "title": "The Blue Teacup", "pos": Vector2(-392.0, 246.0), "flat": 52.0, "accent": Color("5f8fd0"), "far": true,
		"note": "Rain, steeped for a season. The bath of kings."},
	{"id": "old_root", "kind": "stump", "prop": "OldRoot", "title": "The Old Root", "pos": Vector2(-374.0, 24.0), "flat": 62.0, "accent": Color("9a6f45"), "far": true,
		"note": "I counted eighty rings before it got dark."},
	{"id": "great_wheel", "kind": "wheel", "prop": "GreatWheel", "title": "The Great Wheel", "pos": Vector2(-350.0, -340.0), "flat": 40.0, "accent": Color("8b96a3"), "far": true,
		"note": "Twenty roads, all of them to the middle."},
	{"id": "fallen_hive", "kind": "hive", "prop": "FallenHive", "title": "The Fallen Hive", "pos": Vector2(-120.0, -372.0), "flat": 44.0, "accent": Color("e3a02f"), "far": true,
		"note": "Six walls to a room. Bees do not waste a corner."},
	{"id": "lantern_pumpkin", "kind": "pumpkin", "prop": "LanternPumpkin", "title": "The Lantern Pumpkin", "pos": Vector2(120.0, -384.0), "flat": 54.0, "accent": Color("ef8432"), "far": true,
		"note": "It grins at everyone. Inside, it is only warm."},
]

## The pond: centre, shore radius and water level.
const POND: Vector2 = Vector2(180.0, 34.0)
const POND_RADIUS: float = 46.0
const POND_LEVEL: float = 0.0
## The sandpit, and its antlion funnels as (dx, dz) from the centre.
const SAND: Vector2 = Vector2(335.0, 335.0)
const SAND_RADIUS: float = 104.0
const PITS: Array[Vector2] = [Vector2(-54.0, -30.0), Vector2(46.0, -48.0), Vector2(56.0, 34.0), Vector2(-36.0, 56.0)]
const PIT_RADIUS: float = 19.0
const PIT_DEPTH: float = 11.0
const HILL_HEIGHT: float = 26.0
const HILL_RADIUS: float = 48.0

# Garden giants, kept from the original notes at true millimetre scale.
const PICNIC_TABLE_TOP_Y: float = 416.0
const SPOUT_END: Vector3 = Vector3(50.0, 345.0, -185.0)
const SPOUT_GAP: float = 123.15
const POT_XZ: Vector2 = Vector2(-260.0, 370.0)
const POT_RIM_HEIGHT: float = 82.0
const CAN_XZ: Vector2 = Vector2(430.0, -250.0)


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


static func is_outer(id: String) -> bool:
	return get_entry(id).get("outer", false)


## 0 for the first lawn, 1 for the outer lands, 2 for the far garden.
static func ring_of(id: String) -> int:
	return 2 if get_entry(id).get("far", false) else int(is_outer(id))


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
	out.append(Vector3(POND.x, POND.y, POND_RADIUS * 1.12))
	out.append(Vector3(SAND.x, SAND.y, SAND_RADIUS * 0.93))
	out.append(Vector3(POT_XZ.x, POT_XZ.y, 74.0))
	out.append(Vector3(CAN_XZ.x, CAN_XZ.y, 114.0))
	var hill: Vector2 = position_of("ant_hill")
	out.append(Vector3(hill.x, hill.y, HILL_RADIUS * 0.72))
	return out

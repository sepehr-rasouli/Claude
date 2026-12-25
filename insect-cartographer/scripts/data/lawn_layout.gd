class_name LawnLayout
extends RefCounted
## Where the game's loose objects stand, as (x, z) in millimetres.

const TENT: Vector2 = Vector2(3.6, -9.6)

const FLOWERS: Array[Vector2] = [
	Vector2(-8.0, 44.0), Vector2(10.0, 78.0), Vector2(40.0, 64.0), Vector2(-48.0, 78.0), Vector2(56.0, 26.0), Vector2(-24.0, -52.0),
]
const FLOWER_TINTS: Array[Color] = [Color("f4c542"), Color("ef8fb0"), Color("f7f1e3"), Color("e5703a"), Color("b79be8"), Color("f0e36a")]

## Warm air rises here. Glide in to be lifted.
const UPDRAFTS: Array[Vector2] = [Vector2(28.0, -52.0), Vector2(-74.0, -4.0), Vector2(72.0, 58.0), Vector2(-14.0, 96.0)]
const THISTLEDOWN: Array[Vector2] = [Vector2(-34.0, -74.0), Vector2(88.0, 16.0), Vector2(-66.0, 66.0), Vector2(4.0, 100.0), Vector2(66.0, -88.0)]

const SEEDS: Array[Vector2] = [Vector2(20.0, -10.0), Vector2(29.0, -46.0), Vector2(14.0, -34.0), Vector2(43.0, -12.0), Vector2(66.0, -50.0), Vector2(0.0, -24.0)]
const LETTER_PLACES: Array[String] = ["bottle_cap_ridge", "bark_overhang", "thistle_top"]
const LANTERNS: Array[Vector2] = [Vector2(-32.0, 2.0), Vector2(-16.0, -26.0), Vector2(-36.0, -46.0), Vector2(-66.0, 8.0), Vector2(-24.0, 24.0)]
const LARVAE: Array[Vector2] = [Vector2(58.0, 78.0), Vector2(8.0, 52.0), Vector2(44.0, 24.0), Vector2(74.0, 26.0)]
const SPIDER_DENS: Array[Vector2] = [Vector2(82.0, 78.0), Vector2(-88.0, -76.0)]

## Ring courses. Points are (x, height above the lawn, z).
const TRIALS: Array[Dictionary] = [
	{"id": "dash", "name": "Clover dash", "text": "Run through every ring", "limit": 30.0, "gold": 6.0, "silver": 9.0,
		"rings": [Vector3(-6.0, 2.2, 12.0), Vector3(-15.0, 2.2, 22.0), Vector3(-14.0, 2.2, 36.0), Vector3(-1.0, 2.2, 42.0), Vector3(13.0, 2.2, 40.0), Vector3(17.0, 2.2, 52.0), Vector3(8.0, 2.2, 64.0)]},
	{"id": "drop", "name": "Thistle drop", "text": "Jump from the spire and glide the rings", "limit": 25.0, "gold": 4.0, "silver": 6.0,
		"rings": [Vector3(16.0, 53.5, -67.0), Vector3(14.0, 50.0, -52.0), Vector3(8.0, 36.0, -36.0), Vector3(0.0, 21.0, -21.0), Vector3(-9.0, 7.0, -7.0)]},
	{"id": "climb", "name": "Bark scramble", "text": "Over the arch, wall to wall", "limit": 50.0, "gold": 9.0, "silver": 14.0,
		"rings": [Vector3(-33.0, 2.2, -13.0), Vector3(-38.0, 12.0, -33.0), Vector3(-54.0, 22.5, -24.0), Vector3(-70.0, 12.0, -15.0), Vector3(-78.0, 2.2, -10.0), Vector3(-72.0, 2.2, 6.0), Vector3(-54.0, 2.2, 8.0)]},
]


## Circles that grass and scattered props keep clear, as (x, z, radius).
static func exclusions() -> Array[Vector3]:
	var out: Array[Vector3] = [Vector3(TENT.x, TENT.y, 5.0)]
	for spot: Vector2 in FLOWERS:
		out.append(Vector3(spot.x, spot.y, 7.0))
	for spots: Array[Vector2] in [UPDRAFTS, THISTLEDOWN, LANTERNS]:
		for spot: Vector2 in spots:
			out.append(Vector3(spot.x, spot.y, 5.0))
	for spots: Array[Vector2] in [SEEDS, LARVAE]:
		for spot: Vector2 in spots:
			out.append(Vector3(spot.x, spot.y, 3.0))
	for npc: Dictionary in QuestData.NPCS:
		var at: Vector2 = npc["pos"]
		out.append(Vector3(at.x, at.y, 6.0))
	for entry: Dictionary in GuideData.ENTRIES:
		var at: Vector2 = entry["pos"]
		if entry["move"] == "still":
			out.append(Vector3(at.x, at.y, 11.0 if entry["id"] in ["marble", "button", "penny", "shell", "feather"] else 6.0))
	for den: Vector2 in SPIDER_DENS:
		out.append(Vector3(den.x, den.y, 9.0))
	var dash: Array = TRIALS[0]["rings"]
	for point: Vector3 in dash:
		out.append(Vector3(point.x, point.z, 4.0))
	return out

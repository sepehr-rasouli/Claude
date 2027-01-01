class_name LawnLayout
extends RefCounted
## Where the game's loose objects stand, as (x, z) in millimetres.

const TENT: Vector2 = Vector2(3.6, -9.6)

const FLOWERS: Array[Vector2] = [
	Vector2(-8.0, 44.0), Vector2(10.0, 78.0), Vector2(40.0, 64.0), Vector2(-48.0, 78.0), Vector2(56.0, 26.0), Vector2(-24.0, -52.0),
	Vector2(116.0, 92.0), Vector2(-70.0, 128.0), Vector2(86.0, -128.0), Vector2(-116.0, 62.0),
]
const FLOWER_TINTS: Array[Color] = [Color("f4c542"), Color("ef8fb0"), Color("f7f1e3"), Color("e5703a"), Color("b79be8"), Color("f0e36a"), Color("f28fb5"), Color("ffffff"), Color("8fb8f2"), Color("f7a852")]

## Warm air rises here. Glide in to be lifted.
const UPDRAFTS: Array[Vector2] = [Vector2(28.0, -52.0), Vector2(-74.0, -4.0), Vector2(72.0, 58.0), Vector2(-14.0, 96.0),
	Vector2(-128.0, -46.0), Vector2(118.0, -58.0), Vector2(-66.0, -146.0), Vector2(100.0, 176.0), Vector2(-112.0, 118.0),
	Vector2(262.0, 54.0), Vector2(180.0, 372.0), Vector2(-150.0, 262.0), Vector2(-290.0, 84.0), Vector2(-286.0, -262.0), Vector2(-30.0, -330.0), Vector2(206.0, -330.0)]
const THISTLEDOWN: Array[Vector2] = [Vector2(-34.0, -74.0), Vector2(88.0, 16.0), Vector2(-66.0, 66.0), Vector2(4.0, 100.0), Vector2(66.0, -88.0),
	Vector2(126.0, 10.0), Vector2(-124.0, 14.0), Vector2(60.0, -186.0), Vector2(-60.0, 196.0), Vector2(130.0, 150.0),
	Vector2(240.0, -10.0), Vector2(150.0, 262.0), Vector2(-10.0, 440.0), Vector2(-350.0, 170.0), Vector2(-330.0, -190.0), Vector2(60.0, -300.0)]

const SEEDS: Array[Vector2] = [Vector2(20.0, -10.0), Vector2(29.0, -46.0), Vector2(14.0, -34.0), Vector2(43.0, -12.0), Vector2(66.0, -50.0), Vector2(0.0, -24.0)]
const LETTER_PLACES: Array[String] = ["bottle_cap_ridge", "bark_overhang", "thistle_top"]
const LANTERNS: Array[Vector2] = [Vector2(-32.0, 2.0), Vector2(-16.0, -26.0), Vector2(-36.0, -46.0), Vector2(-66.0, 8.0), Vector2(-24.0, 24.0)]
const LARVAE: Array[Vector2] = [Vector2(58.0, 78.0), Vector2(8.0, 52.0), Vector2(44.0, 24.0), Vector2(74.0, 26.0)]
const SPIDER_DENS: Array[Vector2] = [Vector2(82.0, 78.0), Vector2(-88.0, -76.0), Vector2(150.0, 176.0), Vector2(-140.0, -164.0),
	Vector2(420.0, 170.0), Vector2(-130.0, 430.0), Vector2(-420.0, 370.0), Vector2(-440.0, -80.0), Vector2(230.0, -440.0)]

## Ring courses. Points are (x, height above the lawn, z).
const GROUND_TRIALS: Array[int] = [0, 4, 7, 8]
const TRIALS: Array[Dictionary] = [
	{"id": "dash", "name": "Clover dash", "text": "Run through every ring", "limit": 30.0, "gold": 6.0, "silver": 9.0,
		"rings": [Vector3(-6.0, 2.2, 12.0), Vector3(-15.0, 2.2, 22.0), Vector3(-14.0, 2.2, 36.0), Vector3(-1.0, 2.2, 42.0), Vector3(13.0, 2.2, 40.0), Vector3(17.0, 2.2, 52.0), Vector3(8.0, 2.2, 64.0)]},
	{"id": "drop", "name": "Thistle drop", "text": "Jump from the spire and glide the rings", "limit": 25.0, "gold": 4.0, "silver": 6.0,
		"rings": [Vector3(16.0, 53.5, -67.0), Vector3(14.0, 50.0, -52.0), Vector3(8.0, 36.0, -36.0), Vector3(0.0, 21.0, -21.0), Vector3(-9.0, 7.0, -7.0)]},
	{"id": "climb", "name": "Bark scramble", "text": "Over the arch, wall to wall", "limit": 50.0, "gold": 9.0, "silver": 14.0,
		"rings": [Vector3(-33.0, 2.2, -13.0), Vector3(-38.0, 12.0, -33.0), Vector3(-54.0, 22.5, -24.0), Vector3(-70.0, 12.0, -15.0), Vector3(-78.0, 2.2, -10.0), Vector3(-72.0, 2.2, 6.0), Vector3(-54.0, 2.2, 8.0)]},
	{"id": "cliff", "name": "Brick dive", "text": "Leap from the top brick and glide the rings", "limit": 30.0, "gold": 5.5, "silver": 8.0,
		"rings": [Vector3(-158.0, 119.0, -34.0), Vector3(-124.0, 110.0, -26.0), Vector3(-94.0, 81.0, -34.0), Vector3(-68.0, 54.0, -22.0), Vector3(-56.0, 30.0, 2.0), Vector3(-64.0, 8.0, 24.0)]},
	{"id": "berries", "name": "Berry slalom", "text": "Weave between the strawberry stems", "limit": 40.0, "gold": 8.0, "silver": 12.0,
		"rings": [Vector3(-22.0, 2.2, 182.0), Vector3(-6.0, 2.2, 192.0), Vector3(12.0, 2.2, 202.0), Vector3(20.0, 2.2, 186.0), Vector3(36.0, 2.2, 172.0), Vector3(58.0, 2.2, 192.0), Vector3(86.0, 2.2, 186.0)]},
	{"id": "hollow", "name": "Cap to cap", "text": "Down from the elder cap through the hollow", "limit": 40.0, "gold": 7.0, "silver": 11.0,
		"rings": [Vector3(-9.0, 54.0, -172.0), Vector3(3.0, 42.0, -161.0), Vector3(14.0, 26.0, -150.0), Vector3(-6.0, 12.0, -140.0), Vector3(-30.0, 2.4, -146.0)]},
	{"id": "gnome", "name": "Off the hat", "text": "Jump from the gnome's hat and glide the rings", "limit": 30.0, "gold": 7.0, "silver": 10.0,
		"rings": [Vector3(66.0, 169.0, 389.0), Vector3(66.0, 131.0, 354.0), Vector3(58.0, 97.0, 320.0), Vector3(43.0, 64.0, 290.0), Vector3(28.0, 32.0, 260.0), Vector3(26.0, 10.0, 239.0)]},
	{"id": "dunes", "name": "Dune run", "text": "Round the funnels. Bring a cricket", "limit": 60.0, "gold": 11.0, "silver": 21.0,
		"rings": [Vector3(253.0, 2.8, 355.0), Vector3(251.0, 2.8, 315.0), Vector3(269.0, 2.8, 271.0), Vector3(319.0, 2.8, 263.0), Vector3(353.0, 2.8, 273.0), Vector3(415.0, 2.8, 293.0), Vector3(423.0, 2.8, 335.0), Vector3(405.0, 2.8, 393.0)]},
	{"id": "roots", "name": "Root rounds", "text": "Once around the Old Root, over every root", "limit": 60.0, "gold": 17.0, "silver": 32.0,
		"rings": [Vector3(-289.4, 4.0, 54.8), Vector3(-329.0, 4.0, 101.9), Vector3(-389.6, 4.0, 112.6), Vector3(-442.9, 4.0, 81.9), Vector3(-456.0, 4.0, 24.0), Vector3(-442.9, 4.0, -33.9), Vector3(-389.6, 4.0, -64.6), Vector3(-329.0, 4.0, -53.9), Vector3(-289.4, 4.0, -6.8)]},
]

## Leaves on the pond, as (dx, dz, radius) from its centre. SINKERS go under
## when stood on for a while.
const PADS: Array[Vector3] = [
	Vector3(-34.0, 9.0, 6.0), Vector3(-22.0, -4.0, 5.2), Vector3(-8.0, -22.0, 5.6), Vector3(6.0, -34.0, 6.0), Vector3(17.0, 15.0, 5.2),
	Vector3(27.0, 0.0, 5.4), Vector3(8.0, 32.0, 6.2), Vector3(-13.0, 23.0, 5.2),
]
const SINKERS: Array[int] = [1, 4, 7]
const FROG_ROCK: Vector2 = Vector2(33.0, -17.0)
const BOAT_START: Vector2 = Vector2(-26.0, -16.0)
## Pads that hold Captain Skim's cargo.
const CARGO_PADS: Array[int] = [3, 5, 6, 0]

## Four caps that sing, low to high.
const SONG_CAPS: Array[Vector2] = [Vector2(-38.0, -134.0), Vector2(-25.0, -122.0), Vector2(-7.0, -122.0), Vector2(6.0, -134.0)]

const BALLS: Array[Vector2] = [Vector2(-26.0, 160.0), Vector2(30.0, 146.0), Vector2(-4.0, 172.0)]
const BASKET: Vector2 = Vector2(2.0, 146.0)
## Small ripe berries that mend a heart. They grow back at dawn.
const SNACKS: Array[Vector2] = [Vector2(14.0, 176.0), Vector2(62.0, 170.0), Vector2(74.0, 204.0), Vector2(20.0, 218.0), Vector2(-12.0, 200.0), Vector2(96.0, 60.0), Vector2(-110.0, -92.0), Vector2(120.0, -120.0),
	Vector2(250.0, -28.0), Vector2(180.0, 330.0), Vector2(-70.0, 330.0), Vector2(-330.0, 160.0), Vector2(-300.0, -120.0), Vector2(-190.0, -290.0), Vector2(60.0, -330.0)]

const PINE_CONE: Vector2 = Vector2(178.0, 184.0)
const LOST_KEY: Vector2 = Vector2(-206.0, -176.0)
const NOTICE_BOARD: Vector2 = Vector2(15.5, -11.0)


## Circles that grass and scattered props keep clear, as (x, z, radius).
static func exclusions() -> Array[Vector3]:
	var out: Array[Vector3] = [Vector3(TENT.x, TENT.y, 5.0)]
	for spot: Vector2 in FLOWERS:
		out.append(Vector3(spot.x, spot.y, 7.0))
	for spots: Array[Vector2] in [UPDRAFTS, THISTLEDOWN, LANTERNS, SONG_CAPS, SNACKS, BALLS]:
		for spot: Vector2 in spots:
			out.append(Vector3(spot.x, spot.y, 5.0))
	for spots: Array[Vector2] in [SEEDS, LARVAE]:
		for spot: Vector2 in spots:
			out.append(Vector3(spot.x, spot.y, 3.0))
	for npc: Dictionary in QuestData.NPCS:
		# Came later, to ground that was clear already.
		if npc.has("late"):
			continue
		var at: Vector2 = npc["pos"]
		out.append(Vector3(at.x, at.y, 6.0))
	for entry: Dictionary in GuideData.ENTRIES:
		var at: Vector2 = entry["pos"]
		if entry["move"] == "still":
			out.append(Vector3(at.x, at.y, 11.0 if entry["id"] in ["marble", "button", "penny", "shell", "feather"] else 6.0))
	out.append(Vector3(BASKET.x, BASKET.y, 9.0))
	out.append(Vector3(NOTICE_BOARD.x, NOTICE_BOARD.y, 5.0))
	out.append(Vector3(PINE_CONE.x, PINE_CONE.y, 22.0))
	out.append(Vector3(LOST_KEY.x, LOST_KEY.y, 14.0))
	out.append(Vector3(LOST_KEY.x + 36.0, LOST_KEY.y, 13.0))
	var hollow: Vector2 = LandmarkData.position_of("mushroom_hollow")
	for spec: Vector4 in OutlandsBuilder.MUSHROOMS:
		out.append(Vector3(hollow.x + spec.x, hollow.y + spec.y, 5.0))
	var brick: Vector2 = LandmarkData.position_of("brickfall")
	for step: int in 4:
		out.append(Vector3(brick.x + 6.0 * float(step), brick.y - 34.0 + 48.0 * float(step), 44.0))
	for den: Vector2 in SPIDER_DENS:
		out.append(Vector3(den.x, den.y, 9.0))
	out.append_array(GardenData.exclusions())
	for course: int in GROUND_TRIALS:
		var rings: Array = TRIALS[course]["rings"]
		for point: Vector3 in rings:
			out.append(Vector3(point.x, point.z, 4.0))
	return out

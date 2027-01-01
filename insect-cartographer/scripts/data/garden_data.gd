class_name GardenData
extends RefCounted
## Where the open-world finds stand: rest camps, lookout pencils, acorn chests,
## wisps, dandelion clocks and the things the far neighbours lost. Spots are
## (x, z) in millimetres; `on` names a point from FarlandsBuilder instead.

const CAMPS: Array[Dictionary] = [
	{"name": "Boot Road camp", "pos": Vector2(262.0, 86.0)},
	{"name": "Dune's Edge camp", "pos": Vector2(238.0, 256.0)},
	{"name": "Gnome Lawn camp", "pos": Vector2(-22.0, 330.0)},
	{"name": "Teatime camp", "pos": Vector2(-324.0, 262.0)},
	{"name": "Root Hollow camp", "pos": Vector2(-258.0, 24.0)},
	{"name": "Spoke camp", "pos": Vector2(-268.0, -292.0)},
	{"name": "Honey Road camp", "pos": Vector2(2.0, -334.0)},
	{"name": "Can Shadow camp", "pos": Vector2(292.0, -186.0)},
]
const CAMP_RADIUS: float = 10.0

const LOOKOUTS: Array[Vector2] = [Vector2(252.0, -76.0), Vector2(196.0, 266.0), Vector2(-98.0, 292.0), Vector2(-286.0, 136.0),
	Vector2(-262.0, -136.0), Vector2(-226.0, -262.0), Vector2(22.0, -288.0), Vector2(246.0, -330.0)]
const PENCIL_HEIGHT: float = 58.0
## A chest within this reach of a finished lookout shows on the map.
const LOOKOUT_SIGHT: float = 165.0

const CHESTS: Array[Dictionary] = [
	{"pos": Vector2(88.0, 128.0), "ink": 20}, {"pos": Vector2(-112.0, -118.0), "ink": 20}, {"pos": Vector2(206.0, -84.0), "ink": 20},
	{"pos": Vector2(-222.0, 214.0), "ink": 20}, {"pos": Vector2(140.0, 292.0), "ink": 20}, {"pos": Vector2(-40.0, 444.0), "ink": 25},
	{"pos": Vector2(444.0, 176.0), "ink": 25}, {"pos": Vector2(-452.0, -122.0), "ink": 25}, {"pos": Vector2(-452.0, 414.0), "ink": 30},
	{"pos": Vector2(440.0, -440.0), "ink": 30}, {"pos": Vector2(-20.0, -450.0), "ink": 25}, {"pos": Vector2(208.0, -258.0), "ink": 20},
	{"on": "bucket", "ink": 20, "charm": "lodestone"}, {"on": "root_hall", "ink": 20, "charm": "quiet"},
	{"on": "gnome_hand", "ink": 20, "charm": "spring"}, {"on": "wheel_top", "ink": 30, "charm": "spindle"},
	{"on": "boot_toe", "ink": 30}, {"on": "sugar_top", "ink": 25},
]

const WISPS: Array[Vector2] = [Vector2(250.0, 20.0), Vector2(150.0, 240.0), Vector2(-40.0, 262.0), Vector2(-150.0, 302.0),
	Vector2(-300.0, -60.0), Vector2(-200.0, -330.0), Vector2(40.0, -262.0), Vector2(260.0, -400.0)]
const WISP_HOPS: int = 5
const WISP_STEP: float = 17.0

const CLOCKS: Array[Vector2] = [Vector2(92.0, -66.0), Vector2(-90.0, 96.0), Vector2(236.0, 150.0), Vector2(120.0, 330.0), Vector2(-120.0, 380.0),
	Vector2(-300.0, 190.0), Vector2(-440.0, 110.0), Vector2(-280.0, -210.0), Vector2(-20.0, -290.0), Vector2(230.0, -230.0), Vector2(400.0, 240.0), Vector2(-420.0, -230.0)]

const BELLS: Array[Vector2] = [Vector2(306.0, -78.0), Vector2(312.0, 158.0), Vector2(248.0, 196.0)]

const CHARMS: Array[Dictionary] = [
	{"id": "lodestone", "name": "Lodestone", "text": "Pigment beads come to you", "where": "In a toy lost in the sand"},
	{"id": "quiet", "name": "Quiet shoes", "text": "Shy creatures do not hear you run", "where": "In the hall under the Old Root"},
	{"id": "spring", "name": "Flea spring", "text": "Jump a third higher", "where": "In a hand of stone"},
	{"id": "spindle", "name": "Old spindle", "text": "Thread grows back on its own", "where": "As high as the Great Wheel goes"},
	{"id": "needle", "name": "Bent needle", "text": "Your compass points to acorn chests", "cost": 40},
	{"id": "feather", "name": "Down feather", "text": "Fall slower on open wings", "cost": 60},
	{"id": "crumb", "name": "Lucky crumb", "text": "Pigment beads are worth more ink", "cost": 70},
	{"id": "dewbead", "name": "Dew bead", "text": "One more heart", "cost": 90},
]
const WORN: int = 2


static func get_charm(id: String) -> Dictionary:
	for charm: Dictionary in CHARMS:
		if charm["id"] == id:
			return charm
	return {}


## Circles that grass and scattered props keep clear, as (x, z, radius).
static func exclusions() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for camp: Dictionary in CAMPS:
		var at: Vector2 = camp["pos"]
		out.append(Vector3(at.x, at.y, 9.0))
	for chest: Dictionary in CHESTS:
		if chest.has("pos"):
			var at: Vector2 = chest["pos"]
			out.append(Vector3(at.x, at.y, 4.0))
	for spot: Vector2 in LOOKOUTS:
		out.append(Vector3(spot.x, spot.y, 7.0))
	for spot: Vector2 in CLOCKS:
		out.append(Vector3(spot.x, spot.y, 9.0))
	for spots: Array[Vector2] in [WISPS, BELLS]:
		for spot: Vector2 in spots:
			out.append(Vector3(spot.x, spot.y, 5.0))
	return out

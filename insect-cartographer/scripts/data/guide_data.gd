class_name GuideData
extends RefCounted
## The field guide: 24 things to sketch. `moods` lists when each can be found
## (empty means always), using WeatherAtmosphere.Mood values.

const MORNING: int = 0
const NOON: int = 1
const DUSK: int = 2
const RAIN: int = 3
const NIGHT: int = 4

const ENTRIES: Array[Dictionary] = [
	{"id": "clover", "name": "Four-leaf clover", "move": "still", "pos": Vector2(-26.0, -34.0), "ink": 12, "moods": [],
		"hint": "South of nowhere special, west of the thistle.", "note": "Four leaves, not three. The ants say it is a mistake. I say it is a good omen."},
	{"id": "harebell", "name": "Harebell", "move": "still", "pos": Vector2(64.0, 8.0), "ink": 12, "moods": [],
		"hint": "It rings beyond the hill east of the posts.", "note": "Rings when the wind leans on it, though only very small people can hear."},
	{"id": "puffball", "name": "Puffball", "move": "still", "pos": Vector2(-88.0, -52.0), "ink": 12, "moods": [],
		"hint": "Pale and round, past the Bark Arch.", "note": "One touch and it sneezes a thousand children into the air."},
	{"id": "lichen", "name": "Pixie-cup lichen", "move": "still", "pos": Vector2(-66.0, -40.0), "ink": 12, "moods": [],
		"hint": "Grey goblets in the shade of the Bark Arch.", "note": "Two creatures pretending to be one plant. A successful marriage."},
	{"id": "sundew", "name": "Sundew", "move": "still", "pos": Vector2(-62.0, 44.0), "ink": 18, "moods": [MORNING, RAIN],
		"hint": "Opens near the cistern when the air is wet.", "note": "Its dew is glue. Do not drink. Do not touch. Do admire."},
	{"id": "moonflower", "name": "Night-scented stock", "move": "still", "pos": Vector2(76.0, -70.0), "ink": 20, "moods": [NIGHT],
		"hint": "Shut all day. Look beyond the Brass Cap after dark.", "note": "It waits for the moon, then smells like a letter from someone you miss."},
	{"id": "feather", "name": "Goldfinch feather", "move": "still", "pos": Vector2(92.0, 48.0), "ink": 14, "moods": [],
		"hint": "Something large dropped it in the far east.", "note": "Longer than six beetles. I would rather not meet the rest of it."},
	{"id": "shell", "name": "Empty snail shell", "move": "still", "pos": Vector2(-96.0, 62.0), "ink": 12, "moods": [],
		"hint": "A house to let, far west of the cistern.", "note": "Bramble went quiet when I showed her this page."},
	{"id": "marble", "name": "Glass marble", "move": "still", "pos": Vector2(46.0, 84.0), "ink": 16, "moods": [],
		"hint": "A small frozen planet in the south.", "note": "There is a green storm inside. It has not moved all day."},
	{"id": "button", "name": "Coat button", "move": "still", "pos": Vector2(-8.0, -100.0), "ink": 14, "moods": [],
		"hint": "North, where the giants lose things.", "note": "Four holes, no purpose. Excellent table."},
	{"id": "penny", "name": "Lost penny", "move": "still", "pos": Vector2(104.0, -22.0), "ink": 16, "moods": [],
		"hint": "Copper, east of everything.", "note": "A giant's face on one side. They must be very proud of it."},
	{"id": "ladybird", "name": "Seven-spot ladybird", "move": "walk", "pos": Vector2(28.0, -6.0), "ink": 14, "moods": [MORNING, NOON, DUSK],
		"hint": "Red, round, and in no hurry. Daytime.", "note": "I counted twice. Seven."},
	{"id": "ant", "name": "Garden ant", "move": "walk", "pos": Vector2(36.0, -14.0), "ink": 12, "moods": [],
		"hint": "Always somewhere near the cap ramp.", "note": "Would not stop for a portrait. Drew it from behind."},
	{"id": "butterfly", "name": "Cabbage white", "move": "fly", "pos": Vector2(-14.0, 26.0), "ink": 18, "moods": [MORNING, NOON],
		"hint": "Dances over the open lawn on bright days.", "note": "It lands like a dropped page."},
	{"id": "bumblebee", "name": "Buff-tailed bumblebee", "move": "fly", "pos": Vector2(8.0, 62.0), "ink": 18, "moods": [NOON, DUSK],
		"hint": "Loud. Try the southern flowers after noon.", "note": "Too heavy to fly, according to people who have never asked her."},
	{"id": "dragonfly", "name": "Azure damselfly", "move": "fly", "pos": Vector2(-42.0, 30.0), "ink": 22, "moods": [NOON],
		"hint": "Patrols the Dew Cistern at noon.", "note": "Four wings, each with its own opinion. Hold still or it goes."},
	{"id": "grasshopper", "name": "Meadow grasshopper", "move": "hop", "pos": Vector2(70.0, 40.0), "ink": 22, "moods": [MORNING, NOON, DUSK],
		"hint": "Eastern grass. Approach slowly or not at all.", "note": "It let me get close only after I stopped wanting to."},
	{"id": "moth", "name": "Garden tiger moth", "move": "fly", "pos": Vector2(-54.0, -24.0), "ink": 24, "moods": [NIGHT],
		"hint": "Circles the Bark Arch at night.", "note": "A carpet that learned to fly and is embarrassed about it."},
	{"id": "firefly", "name": "Firefly", "move": "fly", "pos": Vector2(14.0, 40.0), "ink": 20, "moods": [NIGHT],
		"hint": "You will not need directions after dark.", "note": "It writes one word, over and over: here, here, here."},
	{"id": "snail", "name": "Grove snail", "move": "walk", "pos": Vector2(-20.0, 84.0), "ink": 18, "moods": [RAIN, NIGHT],
		"hint": "Travels south of the Wing Case when it rains.", "note": "Leaves its own road behind it. A fellow cartographer."},
	{"id": "woodlouse", "name": "Pill woodlouse", "move": "walk", "pos": Vector2(-80.0, 14.0), "ink": 16, "moods": [],
		"hint": "West, under the tallest blade. Rolls up if rushed.", "note": "Not an insect. It asked me to be clear about that."},
	{"id": "strider", "name": "Pond skater", "move": "skate", "pos": Vector2(-42.0, 30.0), "ink": 18, "moods": [MORNING, NOON, RAIN],
		"hint": "Walks where you would swim.", "note": "The water bends under its feet and never breaks."},
	{"id": "aphid", "name": "Green aphid", "move": "perch", "pos": Vector2(-22.0, 12.0), "ink": 16, "moods": [],
		"hint": "Halfway up a tall blade between camp and cistern.", "note": "Drinks all day and is somehow never late."},
	{"id": "spider", "name": "Zebra jumping spider", "move": "spider", "pos": Vector2(82.0, 70.0), "ink": 40, "moods": [],
		"hint": "Hunts the wild corners. Silk near the ground will hold it.", "note": "Eight eyes, all of them on me. Drew it quickly."},
]


static func get_entry(id: String) -> Dictionary:
	for entry: Dictionary in ENTRIES:
		if entry["id"] == id:
			return entry
	return {}


static func when_text(entry: Dictionary) -> String:
	var moods: Array = entry["moods"]
	if moods.is_empty():
		return "Any time"
	var names: PackedStringArray = PackedStringArray()
	for mood: int in moods:
		names.append(["morning", "noon", "dusk", "rain", "night"][mood])
	return "Seen at: " + ", ".join(names)

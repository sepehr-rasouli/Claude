class_name GuideData
extends RefCounted
## The field guide: 44 things to sketch. `moods` lists when each can be found
## (empty means always), using WeatherAtmosphere.Mood values. `on` names
## a spot from the scenery builders' points when it does not stand on the ground.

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
	{"id": "waterlily", "name": "White water lily", "move": "still", "on": "lily", "pos": Vector2(180.0, 34.0), "ink": 16, "moods": [MORNING, NOON, DUSK],
		"hint": "Open by day in the middle of the Lily Pond.", "note": "It shuts at night like a shop. I waited outside."},
	{"id": "frog", "name": "Common frog", "move": "still", "on": "frog", "yaw": 2.05, "reach": 20.0, "pos": Vector2(213.0, 17.0), "ink": 40, "moods": [],
		"hint": "On the far rock in the pond. It sees only what moves.", "note": "It looked straight at me and saw a pebble. I have never been so glad to be overlooked."},
	{"id": "whirligig", "name": "Whirligig beetle", "move": "skate", "pos": Vector2(166.0, 56.0), "ink": 20, "moods": [MORNING, NOON, DUSK],
		"hint": "Writes circles on the Lily Pond in daylight.", "note": "Two pairs of eyes: one for the sky, one for the deep. I envy the pair that rests."},
	{"id": "ghostcap", "name": "Ghost bonnet", "move": "still", "pos": Vector2(-66.0, -192.0), "ink": 22, "moods": [NIGHT, RAIN],
		"hint": "Opens in Mushroom Hollow in the dark or the wet.", "note": "Light with no warmth in it. The moths are furious."},
	{"id": "stagbeetle", "name": "Stag beetle", "move": "walk", "pos": Vector2(28.0, -206.0), "ink": 26, "moods": [DUSK, NIGHT],
		"hint": "Walks the far side of Mushroom Hollow at dusk.", "note": "Antlers, for a beetle. We nodded to each other as equals. I am not his equal."},
	{"id": "springtail", "name": "Globular springtail", "move": "hop", "pos": Vector2(-52.0, -158.0), "ink": 22, "moods": [],
		"hint": "Pops about at the edge of the hollow.", "note": "It has a spring under its belly and no plan whatsoever."},
	{"id": "masonbee", "name": "Red mason bee", "move": "fly", "pos": Vector2(-132.0, -20.0), "ink": 22, "moods": [MORNING, NOON],
		"hint": "Busy in front of Brickfall on fine days.", "note": "Carries mud in her arms like a baker with bread."},
	{"id": "lizard", "name": "Wall lizard", "move": "still", "on": "lizard", "yaw": -0.6, "reach": 21.0, "pos": Vector2(-174.0, 82.0), "ink": 30, "moods": [NOON, DUSK],
		"hint": "Suns itself on the leaning brick when it is warm.", "note": "As long as a street. Asleep, I hope. Drawn from the tail end."},
	{"id": "caterpillar", "name": "Swallowtail caterpillar", "move": "walk", "pos": Vector2(76.0, 156.0), "ink": 18, "moods": [],
		"hint": "Always eating, north-east of the strawberries.", "note": "It does not know yet. I did not like to spoil it."},
	{"id": "berryflower", "name": "Strawberry flower", "move": "still", "pos": Vector2(-8.0, 214.0), "ink": 14, "moods": [],
		"hint": "White, at the southern foot of the vale.", "note": "Five petals and a promise."},
	{"id": "lacewing", "name": "Green lacewing", "move": "fly", "pos": Vector2(140.0, -138.0), "ink": 24, "moods": [DUSK, NIGHT],
		"hint": "Near the mouth of the Fallen Jar after sundown.", "note": "Wings like a window somebody drew. Golden eyes, very polite."},
	{"id": "queenant", "name": "Queen of the hill", "move": "still", "on": "queen", "pos": Vector2(-153.0, 153.0), "ink": 30, "moods": [],
		"hint": "Takes the air at the top of the Ant Hill.", "note": "She asked how many legs I had, and seemed satisfied with the answer."},
	{"id": "earwig", "name": "Common earwig", "move": "walk", "pos": Vector2(262.0, 116.0), "ink": 24, "moods": [],
		"hint": "Hurries about outside Boot Town.", "note": "The pincers are for show. She told me so while showing them."},
	{"id": "honeybee", "name": "Honeybee", "move": "fly", "pos": Vector2(-84.0, -318.0), "ink": 24, "moods": [MORNING, NOON],
		"hint": "Works in front of the Fallen Hive on fine days.", "note": "She drew me a map by dancing. It was better than mine."},
	{"id": "antlion", "name": "Antlion", "move": "still", "on": "pit_0", "yaw": 2.4, "reach": 17.0, "pos": Vector2(281.0, 305.0), "ink": 40, "moods": [],
		"hint": "At the bottom of a funnel in the sand. Draw it from the rim.", "note": "Patience, with jaws. Sketched at arm's length, and I have six."},
	{"id": "shieldbug", "name": "Green shieldbug", "move": "walk", "pos": Vector2(-272.0, 72.0), "ink": 22, "moods": [],
		"hint": "Among the fallen leaves by the Old Root.", "note": "Wears a coat of arms and no arms. Smells of trouble."},
	{"id": "weevil", "name": "Vine weevil", "move": "walk", "pos": Vector2(96.0, 344.0), "ink": 22, "moods": [],
		"hint": "Plods around the feet of the Stone Gnome.", "note": "It has a very long nose, and it is in everybody's business."},
	{"id": "cranefly", "name": "Crane fly", "move": "fly", "pos": Vector2(-330.0, 220.0), "ink": 26, "moods": [MORNING, DUSK, RAIN],
		"hint": "Drifts by the Blue Teacup in damp air.", "note": "All legs. I counted twice, because one of them stayed behind."},
	{"id": "hawkmoth", "name": "Elephant hawkmoth", "move": "fly", "pos": Vector2(92.0, -316.0), "ink": 30, "moods": [DUSK, NIGHT],
		"hint": "Comes to the light of the Lantern Pumpkin.", "note": "Pink and green, at midnight, for nobody. I felt underdressed."},
	{"id": "sexton", "name": "Sexton beetle", "move": "walk", "pos": Vector2(-286.0, -350.0), "ink": 28, "moods": [DUSK, NIGHT, RAIN],
		"hint": "Keeps late hours near the Great Wheel.", "note": "Buries what nobody else will. Lifted his hat to me. I walked a little faster."},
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

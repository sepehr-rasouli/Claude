class_name ChapterData
extends RefCounted
## The second part of the story: Hazel comes home, and the Tin Giant.

## Who has to hear about the giant, and what each says to it.
const WARNINGS: Dictionary[String, Array] = {
	"tik": ["A giant. Made of tin. Walking.", "How many legs? SIX? ...Then it is one of ours, legally. Fine. I will move four thousand sisters by lunch."],
	"dot": ["Oh, my small ones. All right. Everyone holds a leg of the one in front.", "We will make it a game. They love games. I will do the being frightened for all of us."],
	"rolo": ["I felt it. In the ground. I thought it was the best ball in the world, coming to see me.", "I will roll the heavy ones in front of the vale. It is not much of a wall. It is a very round wall."],
	"hobb": ["As mayor I must ask: does it pay taxes?", "Then it has no business in my boot. Ring the bell! We have no bell. Shout like a bell!"],
	"sift": ["I know the sound. Tick, tick, tick. It went past in the night and the sand jumped.", "It did not step on me, you know. It stepped round me. I have been thinking about that."],
	"amber": ["We have fallen once this year already. We would rather not do it twice.", "The hive will hum low tonight. If it passes, it will think that we are only the wind."],
}

const HAZEL_TABLE: Array[String] = ["Mind the crumbs. That one is load-bearing.", "From here the lawn fits under one foot. I do not recommend trying it. I have been homesick ever since."]
const HAZEL_MEET: Array[String] = [
	"Bramble sent you? ...She still asks if maps are ever finished. Of course she does.",
	"I told them I would be back by supper. Then a year went by, and it is hard to come home late by a year.",
	"But I have to, now. I have seen something from up here. At night. Something tall, with six legs, walking round and round the lawn. And it SHINES.",
	"Go and tell Bramble to put the tea on. I will ask that bee for a lift. And bring your good pen.",
]
const SIX_LEGS: Array[String] = ["It is louder tonight. Tick, tick, tick. Do you hear?", "Nobody draws a thing properly while running away from it. I have tried."]

const CARD_TITLE: String = "The Tin Giant"
const CARD_TEXT: String = "It was never a monster. Somebody small, in the house past the table, once wound it up and let it go.\n\nIt has walked ever since, round and round, stepping over everyone, looking for the hand that turned the key.\n\nNow there are a few hundred hands. Small ones. They take turns.\n\nHazel drew it from below. Bramble drew it from behind. You drew it from the top, while it was dancing.\n\nOn the map, where the page used to end, it says: here be friends."

## Three watch places. Distances are in millimetres from `pos`, all on a grid
## of eighths of a turn, so that every beam can hit its mark exactly. `turns`
## is where each mirror points at first, in eighths clockwise from east.
const SITES: Array[Dictionary] = [
	{"pos": Vector2(280.0, -40.0), "name": "East Watch", "source": Vector2(-22.0, 0.0), "mirrors": [Vector2(0.0, 0.0), Vector2(0.0, -20.0)], "turns": [2, 5], "bell": Vector2(20.0, -20.0), "stones": [Vector2(12.0, -7.0)]},
	{"pos": Vector2(-60.0, 300.0), "name": "South Watch", "source": Vector2(-22.0, 12.0), "mirrors": [Vector2(0.0, 12.0), Vector2(12.0, 0.0), Vector2(12.0, -20.0)], "turns": [3, 1, 7], "bell": Vector2(-20.0, -20.0), "stones": [Vector2(-8.0, -3.0), Vector2(-3.0, -12.0)]},
	{"pos": Vector2(-180.0, -250.0), "name": "North Watch", "source": Vector2(-22.0, -14.0), "mirrors": [Vector2(-4.0, -14.0), Vector2(-4.0, 10.0), Vector2(18.0, 10.0), Vector2(16.0, -14.0)], "turns": [0, 3, 1, 4], "bell": Vector2(18.0, -4.0), "stones": [Vector2(6.0, -14.0), Vector2(7.0, 0.0)]},
]

## The giant's round, free of everything taller than a toadstool.
const ROUTE: Array[Vector2] = [
	Vector2(222.0, -6.0), Vector2(186.0, 30.0), Vector2(150.0, 66.0), Vector2(162.0, 102.0), Vector2(162.0, 138.0), Vector2(138.0, 162.0), Vector2(126.0, 198.0), Vector2(114.0, 234.0),
	Vector2(90.0, 270.0), Vector2(54.0, 270.0), Vector2(18.0, 270.0), Vector2(-18.0, 236.0), Vector2(-54.0, 222.0), Vector2(-90.0, 210.0), Vector2(-126.0, 186.0), Vector2(-162.0, 162.0),
	Vector2(-198.0, 138.0), Vector2(-234.0, 114.0), Vector2(-258.0, 78.0), Vector2(-258.0, 42.0), Vector2(-270.0, 6.0), Vector2(-270.0, -30.0), Vector2(-270.0, -66.0), Vector2(-246.0, -102.0),
	Vector2(-210.0, -126.0), Vector2(-174.0, -150.0), Vector2(-138.0, -186.0), Vector2(-102.0, -222.0), Vector2(-66.0, -246.0), Vector2(-30.0, -270.0), Vector2(6.0, -258.0), Vector2(30.0, -234.0),
	Vector2(66.0, -210.0), Vector2(90.0, -174.0), Vector2(90.0, -138.0), Vector2(126.0, -126.0), Vector2(150.0, -90.0), Vector2(186.0, -54.0),
]


## Circles that plants keep clear. The stones and twigs of the lawn were laid
## out before these places existed and already miss them.
static func clear_spots() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for site: Dictionary in SITES:
		var at: Vector2 = site["pos"]
		out.append(Vector3(at.x, at.y, 30.0))
	return out

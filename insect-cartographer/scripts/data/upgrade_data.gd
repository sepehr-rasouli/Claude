class_name UpgradeData
extends RefCounted
## Workshop tools bought with ink, and feats earned by playing.

const COSTS: Array[int] = [30, 70, 130]

const UPGRADES: Array[Dictionary] = [
	{"id": "spool", "name": "Deeper spool", "text": "Carry more thread", "steps": ["130 thread", "165 thread", "200 thread"]},
	{"id": "wings", "name": "Waxed wings", "text": "Glide slower and further", "steps": ["fall 24", "fall 18", "fall 13"]},
	{"id": "feet", "name": "Quick feet", "text": "Walk faster", "steps": ["+10%", "+20%", "+30%"]},
	{"id": "shell", "name": "Lacquered shell", "text": "One more heart each time", "steps": ["4 hearts", "5 hearts", "6 hearts"]},
	{"id": "hooks", "name": "Tarsal hooks", "text": "Hold on to wet and slippery things", "steps": ["a third", "two thirds", "completely"]},
	{"id": "eye", "name": "Keen eye", "text": "Marks unsketched things nearby", "steps": ["within 35 mm", "within 60 mm", "within 100 mm"]},
]

const FEATS: Array[Dictionary] = [
	{"id": "walker", "name": "Many small steps", "text": "Walk 3 metres", "stat": "distance", "goal": 3000},
	{"id": "climber", "name": "Above the grass", "text": "Stand 45 mm above the ground", "stat": "height", "goal": 45},
	{"id": "ceiling", "name": "The other floor", "text": "Spend 10 seconds upside down", "stat": "upside_down", "goal": 10},
	{"id": "glider", "name": "Leaf in no hurry", "text": "Glide for 60 seconds in total", "stat": "glide", "goal": 60},
	{"id": "weaver", "name": "Civil engineer", "text": "String 15 silk lines", "stat": "lines", "goal": 15},
	{"id": "span", "name": "Long division", "text": "String a line over 100 mm", "stat": "longest", "goal": 100},
	{"id": "bouncer", "name": "Petal percussion", "text": "Bounce on flowers 25 times", "stat": "bounce", "goal": 25},
	{"id": "pebble", "name": "Just a pebble", "text": "Fool a hunter by tucking in 3 times", "stat": "fooled", "goal": 3},
	{"id": "trapper", "name": "Thread and patience", "text": "Snare spiders 3 times", "stat": "snare", "goal": 3},
	{"id": "collector", "name": "Pigment hunter", "text": "Collect 60 pigment beads", "stat": "beads", "goal": 60},
	{"id": "racer", "name": "Three golds", "text": "Win gold in 3 ring trials", "stat": "golds", "goal": 3},
	{"id": "guide", "name": "The whole living page", "text": "Fill the field guide", "stat": "sketch", "goal": 44},
	{"id": "surveyor", "name": "No blank paper", "text": "Explore the whole map", "stat": "explored", "goal": 95},
	{"id": "finisher", "name": "Signed by a beetle", "text": "Chart the Great Table", "stat": "table", "goal": 1},
	{"id": "allgold", "name": "Hoop dreams", "text": "Win gold in all 9 ring trials", "stat": "golds", "goal": 9},
	{"id": "sailor", "name": "Able seabeetle", "text": "Sail the leaf boat 400 mm", "stat": "sail", "goal": 400},
	{"id": "singer", "name": "Perfect pitch", "text": "Bounce on the singing caps 30 times", "stat": "song", "goal": 30},
	{"id": "zipper", "name": "Downhill thread", "text": "Slide 600 mm down silk lines", "stat": "zip", "goal": 600},
	{"id": "puffer", "name": "Family trick", "text": "Puff 25 times", "stat": "puff", "goal": 25},
	{"id": "summit", "name": "As high as red goes", "text": "Stand 110 mm above the ground", "stat": "height", "goal": 110},
	{"id": "reader", "name": "Dear colleague", "text": "Find all of Hazel's pages", "stat": "pages", "goal": 10},
	{"id": "handy", "name": "Pillar of the community", "text": "Finish 12 notice board jobs", "stat": "jobs", "goal": 12},
	{"id": "outlander", "name": "Beyond the rim", "text": "Chart all six outer lands", "stat": "outer", "goal": 6},
	{"id": "farlander", "name": "To the last hedge", "text": "Chart all eight places of the far garden", "stat": "far", "goal": 8},
	{"id": "warden", "name": "The long view", "text": "Draw the view from all 8 pencils", "stat": "lookouts", "goal": 8},
	{"id": "camper", "name": "Eight beds", "text": "Pitch all 8 rest camps", "stat": "camps", "goal": 8},
	{"id": "squirrel", "name": "Not a squirrel", "text": "Open 18 acorn chests", "stat": "chests", "goal": 18},
	{"id": "wisper", "name": "Will o' the many", "text": "Catch 8 wisps", "stat": "wisps", "goal": 8},
	{"id": "rider", "name": "Six more legs", "text": "Ride Pip for 4 metres", "stat": "ride", "goal": 4000},
	{"id": "witness", "name": "Right place, right time", "text": "Follow 8 stray events to their end", "stat": "events", "goal": 8},
	{"id": "roller", "name": "Like a marble", "text": "Roll for 5 metres in total", "stat": "rolled", "goal": 5000},
	{"id": "bowler", "name": "Strike", "text": "Bowl over a hunter while rolling", "stat": "bowled", "goal": 1},
	{"id": "seeker", "name": "Ready or not", "text": "Find 12 hidelings", "stat": "hidelings", "goal": 12},
	{"id": "seeker_all", "name": "Nobody left to find", "text": "Find all 36 hidelings", "stat": "hidelings", "goal": 36},
	{"id": "watch", "name": "Keeper of the light", "text": "Light all three watch places", "stat": "mirrors", "goal": 3},
	{"id": "giant", "name": "Here be friends", "text": "Find out what the Tin Giant is", "stat": "giant", "goal": 1},
	{"id": "tinride", "name": "Scenic route", "text": "Ride the Tin Giant for 2 metres", "stat": "tinride", "goal": 2000},
	{"id": "streak", "name": "On a roll", "text": "Pick up 24 beads in one streak", "stat": "combo", "goal": 24},
	{"id": "giver", "name": "Deep pockets", "text": "Give away 15 trinkets", "stat": "gifts", "goal": 15},
	{"id": "beloved", "name": "A friend for life", "text": "Reach five hearts with someone", "stat": "friends", "goal": 1},
	{"id": "adored", "name": "The whole garden", "text": "Reach five hearts with ten characters", "stat": "friends", "goal": 10},
	{"id": "tallest", "name": "Taller than a gnome", "text": "Stand 160 mm above the ground", "stat": "height", "goal": 160},
]
## Shell colours: base, sheen and rim for the beetle's wing cases.
const PAINTS: Array[Dictionary] = [
	{"id": "emerald", "name": "Emerald", "cost": 0, "colors": [Color("058066"), Color("73c742"), Color("d973cc")]},
	{"id": "ember", "name": "Ember", "cost": 40, "colors": [Color("a3200f"), Color("f08a2c"), Color("ffd45e")]},
	{"id": "ink", "name": "Midnight ink", "cost": 40, "colors": [Color("141b4d"), Color("3f63c4"), Color("8fe3ff")]},
	{"id": "rose", "name": "Rose chafer", "cost": 60, "colors": [Color("8c2f5a"), Color("e58aa8"), Color("ffe3a8")]},
	{"id": "pearl", "name": "Pearl", "cost": 90, "colors": [Color("b9c4c9"), Color("f4efe2"), Color("c7a8e8")]},
	{"id": "honey", "name": "Honeycomb", "cost": 60, "colors": [Color("8a4a08"), Color("f0a81e"), Color("fff0b8")]},
	{"id": "teal", "name": "Boot rubber", "cost": 60, "colors": [Color("1f4f63"), Color("4fa0bd"), Color("f0d27a")]},
	{"id": "gold", "name": "Golden scarab", "cost": 160, "colors": [Color("a06a10"), Color("f5cc4a"), Color("fff3b0")]},
]
const FEAT_INK: int = 15


static func get_upgrade(id: String) -> Dictionary:
	for upgrade: Dictionary in UPGRADES:
		if upgrade["id"] == id:
			return upgrade
	return {}

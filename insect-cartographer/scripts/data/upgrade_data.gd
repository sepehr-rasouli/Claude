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
	{"id": "racer", "name": "Three golds", "text": "Win gold in every ring trial", "stat": "golds", "goal": 3},
	{"id": "guide", "name": "The whole living page", "text": "Fill the field guide", "stat": "sketch", "goal": 24},
	{"id": "surveyor", "name": "No blank paper", "text": "Explore the whole map", "stat": "explored", "goal": 95},
	{"id": "finisher", "name": "Signed by a beetle", "text": "Chart the Great Table", "stat": "table", "goal": 1},
]
const FEAT_INK: int = 15


static func get_upgrade(id: String) -> Dictionary:
	for upgrade: Dictionary in UPGRADES:
		if upgrade["id"] == id:
			return upgrade
	return {}

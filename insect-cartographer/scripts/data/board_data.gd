class_name BoardData
extends RefCounted
## Small jobs pinned to the notice board at camp. Three hang there at a time,
## and a new three each dawn. Each measures how far a stat has moved.

const SLOTS: int = 3
const JOBS: Array[Dictionary] = [
	{"id": "beads", "text": "Collect 12 pigment beads", "stat": "beads", "count": 12, "ink": 20},
	{"id": "walk", "text": "Walk 900 mm", "stat": "distance", "count": 900, "ink": 15},
	{"id": "bounce", "text": "Bounce on flowers 6 times", "stat": "bounce", "count": 6, "ink": 15},
	{"id": "glide", "text": "Glide for 15 seconds", "stat": "glide", "count": 15, "ink": 20},
	{"id": "lines", "text": "String 3 silk lines", "stat": "lines", "count": 3, "ink": 15},
	{"id": "ceiling", "text": "Spend 8 seconds upside down", "stat": "upside_down", "count": 8, "ink": 20},
	{"id": "zip", "text": "Slide 120 mm down silk lines", "stat": "zip", "count": 120, "ink": 20},
	{"id": "sail", "text": "Sail the leaf boat 80 mm", "stat": "sail", "count": 80, "ink": 25},
	{"id": "song", "text": "Bounce on the singing caps 8 times", "stat": "song", "count": 8, "ink": 25},
	{"id": "snack", "text": "Eat 2 ripe strawberries", "stat": "snack", "count": 2, "ink": 20},
	{"id": "trial", "text": "Finish any ring trial", "stat": "races", "count": 1, "ink": 25},
	{"id": "events", "text": "Follow one stray event to its end", "stat": "events", "count": 1, "ink": 30},
	{"id": "clocks", "text": "Take off from 2 dandelion clocks", "stat": "clocks", "count": 2, "ink": 20},
	{"id": "gifts", "text": "Give someone a trinket", "stat": "gifts", "count": 1, "ink": 20},
	{"id": "trinkets", "text": "Find 3 trinkets in the grass", "stat": "trinkets", "count": 3, "ink": 20},
	{"id": "bath", "text": "Soak in the Blue Teacup", "stat": "baths", "count": 1, "ink": 30},
	{"id": "fool", "text": "Fool a hunter by keeping still", "stat": "fooled", "count": 1, "ink": 30},
]


static func get_job(id: String) -> Dictionary:
	for job: Dictionary in JOBS:
		if job["id"] == id:
			return job
	return {}

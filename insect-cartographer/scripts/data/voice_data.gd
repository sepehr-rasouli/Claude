class_name VoiceData
extends RefCounted
## How everyone sounds. Nobody in the garden speaks a real language: each
## voice says the vowels of the written line in its own tone.
##
## hz: pitch. head: size of the mouth, higher is smaller and cuter. wave: "reed"
## (a throat), "flute" (a whistle), "buzz" (a kazoo) or "glass" (a small bell).
## breath: 0 to 1, how whispery. trill: flutter in Hz, with depth. slide:
## semitones each syllable bends. long: seconds. pace: letters a second. lilt:
## semitones the tune wanders.

const DEFAULTS: Dictionary = {"hz": 330.0, "head": 1.4, "wave": "reed", "breath": 0.05, "trill": 0.0, "depth": 0.0, "slide": 0.0, "long": 0.10, "pace": 44.0, "lilt": 2.0, "gain": 1.0}

const VOICES: Dictionary[String, Dictionary] = {
	# The moss camp and the old lawn.
	"bramble": {"hz": 176.0, "head": 1.10, "slide": -2.5, "long": 0.17, "pace": 29.0, "lilt": 1.5},
	"tik": {"hz": 392.0, "head": 1.42, "wave": "buzz", "long": 0.06, "pace": 58.0, "lilt": 1.0, "gain": 1.12},
	"marigold": {"hz": 440.0, "head": 1.38, "wave": "buzz", "trill": 38.0, "depth": 0.45, "slide": 2.5, "long": 0.10, "pace": 54.0, "lilt": 4.5},
	"luma": {"hz": 587.0, "head": 1.55, "wave": "glass", "slide": -0.6, "long": 0.20, "pace": 30.0, "lilt": 3.5, "gain": 0.6},
	"chirr": {"hz": 494.0, "head": 1.50, "trill": 24.0, "depth": 0.75, "slide": 1.2, "long": 0.11, "pace": 46.0, "lilt": 5.0, "gain": 1.25},
	"pell": {"hz": 349.0, "head": 1.45, "slide": 1.6, "long": 0.09, "pace": 48.0, "lilt": 2.6},
	"dot": {"hz": 523.0, "head": 1.68, "wave": "flute", "breath": 0.10, "slide": 1.0, "long": 0.09, "pace": 46.0, "lilt": 3.0},
	"weft": {"hz": 208.0, "head": 1.22, "wave": "buzz", "breath": 0.10, "slide": 0.8, "long": 0.11, "pace": 40.0, "lilt": 3.6, "gain": 1.12},
	# The outer lands.
	"skim": {"hz": 262.0, "head": 1.30, "trill": 7.0, "depth": 0.35, "slide": 3.5, "long": 0.13, "pace": 38.0, "lilt": 2.4},
	"fennel": {"hz": 415.0, "head": 1.42, "wave": "flute", "breath": 0.40, "slide": -1.4, "long": 0.19, "pace": 30.0, "lilt": 2.2, "gain": 0.88},
	"cinder": {"hz": 294.0, "head": 1.34, "wave": "buzz", "breath": 0.22, "slide": -4.0, "long": 0.08, "pace": 56.0, "lilt": 3.2, "gain": 1.15},
	"rolo": {"hz": 147.0, "head": 1.06, "slide": 1.8, "long": 0.14, "pace": 34.0, "lilt": 2.8},
	"folio": {"hz": 466.0, "head": 1.62, "breath": 0.60, "long": 0.07, "pace": 50.0, "lilt": 1.4},
	# The far garden.
	"hobb": {"hz": 165.0, "head": 1.16, "wave": "buzz", "slide": -1.2, "long": 0.12, "pace": 38.0, "lilt": 3.4, "gain": 1.12},
	"fitch": {"hz": 311.0, "head": 1.36, "trill": 17.0, "depth": 0.5, "slide": 2.2, "long": 0.12, "pace": 42.0, "lilt": 3.4},
	"graphite": {"hz": 124.0, "head": 1.02, "slide": -1.0, "long": 0.12, "pace": 34.0, "lilt": 0.8},
	"amber": {"hz": 370.0, "head": 1.30, "wave": "buzz", "trill": 52.0, "depth": 0.35, "slide": -0.6, "long": 0.15, "pace": 36.0, "lilt": 1.6},
	"sift": {"hz": 233.0, "head": 1.24, "breath": 0.50, "trill": 11.0, "depth": 0.3, "slide": -2.0, "long": 0.13, "pace": 32.0, "lilt": 2.0, "gain": 1.25},
	"wick": {"hz": 659.0, "head": 1.60, "wave": "flute", "breath": 0.30, "trill": 9.0, "depth": 0.4, "slide": -2.0, "long": 0.13, "pace": 36.0, "lilt": 3.0},
	"tansy": {"hz": 277.0, "head": 1.28, "wave": "buzz", "slide": 3.0, "long": 0.13, "pace": 42.0, "lilt": 5.0},
	"hazel": {"hz": 247.0, "head": 1.26, "breath": 0.28, "trill": 6.0, "depth": 0.45, "slide": 1.4, "long": 0.14, "pace": 33.0, "lilt": 3.8, "gain": 1.05},
	"hideling": {"hz": 640.0, "head": 0.72, "breath": 0.1, "trill": 9.0, "depth": 0.5, "slide": 3.5, "long": 0.075, "pace": 52.0, "lilt": 6.5, "gain": 0.8},
	# Things that are not quite people.
	"giant": {"hz": 131.0, "head": 0.9, "wave": "glass", "slide": -1.0, "long": 0.34, "pace": 20.0, "lilt": 5.0, "gain": 0.8},
	"tent": {"hz": 220.0, "head": 1.0, "breath": 0.85, "long": 0.20, "pace": 30.0, "lilt": 1.0, "gain": 0.7},
	"beetle": {"hz": 554.0, "head": 1.75, "slide": 2.0, "long": 0.08, "pace": 50.0, "lilt": 3.0},
	"pip": {"hz": 700.0, "head": 1.7, "wave": "flute", "trill": 30.0, "depth": 0.8, "slide": 3.0, "long": 0.09, "lilt": 4.0},
	# Creatures whose size or temper needs saying.
	"frog": {"hz": 98.0, "head": 0.80, "wave": "buzz", "trill": 26.0, "depth": 0.8, "slide": 3.0, "long": 0.22, "lilt": 1.0},
	"lizard": {"hz": 110.0, "head": 0.86, "breath": 0.6, "slide": -2.0, "long": 0.20, "lilt": 1.0},
	"spider": {"hz": 240.0, "head": 1.1, "breath": 0.65, "trill": 34.0, "depth": 0.7, "slide": -3.0, "long": 0.12, "lilt": 2.0},
	"stagbeetle": {"hz": 116.0, "head": 0.98, "slide": -1.5, "long": 0.17, "lilt": 1.0},
	"snail": {"hz": 196.0, "head": 1.12, "slide": -4.0, "long": 0.24, "lilt": 1.5},
	"bumblebee": {"hz": 185.0, "head": 1.2, "wave": "buzz", "trill": 44.0, "depth": 0.5, "slide": 1.0, "long": 0.16, "lilt": 3.0},
	"grasshopper": {"hz": 520.0, "head": 1.5, "trill": 28.0, "depth": 0.85, "long": 0.13, "lilt": 1.0},
}
const WAVES: Array[String] = ["reed", "flute", "buzz", "glass"]


## Every setting of one voice. Creatures without an entry get one worked out
## from their name, so each still sounds like nobody else.
static func get_voice(id: String) -> Dictionary:
	var out: Dictionary = DEFAULTS.duplicate()
	if VOICES.has(id):
		out.merge(VOICES[id], true)
		return out
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = id.hash()
	out["hz"] = 300.0 * pow(2.0, rng.randf_range(0.0, 1.5))
	out["head"] = rng.randf_range(1.35, 1.8)
	out["wave"] = WAVES[rng.randi() % WAVES.size()]
	out["breath"] = rng.randf_range(0.0, 0.35)
	out["trill"] = rng.randf_range(8.0, 45.0)
	out["depth"] = maxf(rng.randf_range(-0.4, 0.8), 0.0)
	out["slide"] = rng.randf_range(-3.5, 3.5)
	out["long"] = rng.randf_range(0.07, 0.15)
	out["lilt"] = rng.randf_range(1.5, 5.0)
	return out


## The voice behind a name in the dialogue box, or "" for silent paper.
static func id_for(speaker: String) -> String:
	for npc: Dictionary in QuestData.NPCS:
		if npc["name"] == speaker:
			return npc["id"]
	# Bramble wrote the letter that starts it all.
	return {"Leaf tent": "tent", "A letter, slightly chewed": "bramble"}.get(speaker, "")


## Turns a written line into syllables: {"at": letter, "vowel": 0 to 4, "hard":
## bool, "tune": semitones, "gain": 0 to 1.5}. The same line always sounds the
## same. Questions rise, full stops fall, shouting is higher and louder.
static func read(line: String, lilt: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = line.hash()
	var first: int = 0
	var start: int = 0
	var spoken: bool = false
	for i: int in line.length() + 1:
		var letter: String = line[i].to_lower() if i < line.length() else "."
		var vowel: int = _vowel_at(line, i)
		if letter in " ,.;:!?":
			# "Hm" and "Shh" have no vowel, but they are said all the same.
			if not spoken and i > start and _is_letter(line[i - 1]):
				out.append({"at": start, "vowel": 4, "hard": false, "tune": rng.randf_range(-lilt, lilt) * 0.5, "gain": 0.8})
			start = i + 1
			spoken = false
		elif vowel >= 0 and (i == 0 or _vowel_at(line, i - 1) < 0):
			var before: String = line[i - 1].to_lower() if i > 0 else ""
			var loud: bool = line.length() > i + 1 and i > 0 and line[i] != letter and line[i - 1] != before
			out.append({"at": i, "vowel": vowel, "hard": before != "" and before in "bcdgkpqtxj", "tune": rng.randf_range(-lilt, lilt) + (4.0 if loud else 0.0), "gain": 1.35 if loud else 1.0})
			spoken = true
		if letter in ".!?" and out.size() > first:
			_shape(out, first, letter, lilt)
			first = out.size()
	return out


static func _is_letter(letter: String) -> bool:
	return letter.to_lower() != letter.to_upper()


static func _vowel_at(line: String, i: int) -> int:
	if i < 0 or i >= line.length():
		return -1
	var letter: String = line[i].to_lower()
	if letter == "y" and i > 0 and _is_letter(line[i - 1]):
		return 2
	# The silent e at the end of "slide".
	if letter == "e" and i > 2 and (i + 1 == line.length() or not _is_letter(line[i + 1])) and _is_letter(line[i - 1]) and _is_letter(line[i - 2]):
		return -1
	return "aeiou".find(letter)


# The tune of one sentence.
static func _shape(out: Array[Dictionary], first: int, stop: String, lilt: float) -> void:
	var count: int = out.size() - first
	for i: int in count:
		var u: float = float(i + 1) / float(count)
		var step: Dictionary = out[first + i]
		match stop:
			"?":
				step["tune"] = float(step["tune"]) * 0.7 - 1.0 + (6.0 * smoothstep(0.6, 1.0, u) if count > 1 else 4.0)
			"!":
				step["tune"] = float(step["tune"]) * 1.2 + 2.5 - 1.5 * u + lilt * 0.4 * sin(u * PI)
				step["gain"] = float(step["gain"]) * 1.12
			_:
				step["tune"] = float(step["tune"]) + 1.2 - 3.0 * u

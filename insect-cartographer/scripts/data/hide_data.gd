class_name HideData
extends RefCounted
## Hidelings: tiny shy seed folk who play hide and seek all over the garden.
## Each hides behind something a little odd, and odd things are worth a look.

enum Kind { RING, HOPPER, CHIMES, PINS, SHY }

const COUNT: int = 36
const INNER: int = 11
const INK: int = 15
## Space between two hiding places.
const APART: float = 46.0

## What finding so many of them brings.
const GIFTS: Array[Dictionary] = [
	{"at": 4, "title": "A sprout of your own", "text": "A new hat is in your journal", "hat": "sprout"},
	{"at": 9, "title": "They showed you how to roll further", "text": "Rolling slows down later", "roll": true},
	{"at": 18, "title": "A cheer from eighteen small voices", "text": "One more heart", "heart": true},
	{"at": 27, "title": "They gave you an armful of ink", "text": "+150 ink", "ink": 150},
	{"at": 36, "title": "Nobody left to find", "text": "The leaf crown is yours, and +300 ink", "hat": "leafcrown", "ink": 300},
]

## What one says when it is found.
const LINES: Array[String] = [
	"You looked! Nobody ever looks!", "I was being a pebble. Was I good?", "Again! Again! No, the next one. I am tired.", "I have been here since spring.",
	"Do not tell the others about this spot.", "I counted to four. Then I forgot what comes next.", "Is it supper?", "I can hold my breath for eleven.",
	"You walk very loudly for somebody so small.", "I won! No? You won. Well, we both won.", "My cousin is hiding too. She is better at it.", "Carry me! No? I will fly, then.",
]

## What people say at the long evening, by character.
const EVENING: Array[Array] = [
	["bramble", "I only meant to come out for a minute. That was hours ago."],
	["tik", "Four thousand guests! I have a list! I have LOST the list!"],
	["rolo", "May I have this roll?"],
	["marigold", "Look at me! I am not even flying! This is just DANCING!"],
	["weft", "Statistically, this is the best evening so far."],
	["chirr", "There. Now the lawn has its chord back."],
	["folio", "I have filed tonight under L. For lovely."],
	["hobb", "I declare this party legal!"],
	["hazel", "I drew every edge of this garden, and I never once drew the middle."],
]
const END_TITLE: String = "The long evening"
const END_TEXT: String = "Nobody remembers who went home first. Perhaps nobody did.\n\nHazel and Bramble shared one leaf and argued about a coastline. The hidelings fell asleep in a heap, in order of size, and then out of order.\n\nAnd on the first page of the next book, in two kinds of handwriting, it says:\n\n\"Start anywhere. Somebody will be glad you came.\""


## The gift that comes with find number `found`, or {}.
static func gift_at(found: int) -> Dictionary:
	for gift: Dictionary in GIFTS:
		if int(gift["at"]) == found:
			return gift
	return {}


static func has_gift(found: int, kind: String) -> bool:
	for gift: Dictionary in GIFTS:
		if gift.has(kind) and found >= int(gift["at"]):
			return true
	return false

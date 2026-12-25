class_name QuestData
extends RefCounted
## Characters and what they ask for. A quest counts the `goal` event up to
## `count`; `needs` lists quests that must be finished first.

const NPCS: Array[Dictionary] = [
	{"id": "bramble", "name": "Bramble", "kind": "snail", "pos": Vector2(11.6, -4.4), "accent": Color("d99a6a"),
		"idle": ["Slow is a direction too, you know.", "I have been mapping this lawn for nine years. I am nearly past the tent.", "Rest in the leaf tent if you want a different hour of the day."]},
	{"id": "tik", "name": "Foreman Tik", "kind": "ant", "pos": Vector2(25.0, -28.0), "accent": Color("e8b93c"),
		"idle": ["Break's over. Break is always over.", "Good hauling. You have the shoulders of an ant."]},
	{"id": "marigold", "name": "Marigold", "kind": "bumblebee", "pos": Vector2(-8.0, 67.0), "accent": Color("f2b134"),
		"idle": ["Bounce on the big flowers! Everyone should!", "Pollen goes from one flower to a different one. That is the whole secret of summer."]},
	{"id": "luma", "name": "Luma", "kind": "firefly", "pos": Vector2(-40.0, -12.0), "accent": Color("d8f27a"),
		"idle": ["The dark is only a room nobody has lit.", "Look how far you can see now."]},
	{"id": "chirr", "name": "Chirr", "kind": "grasshopper", "pos": Vector2(21.0, 27.0), "accent": Color("9fd06a"),
		"idle": ["Long lines hum. Short lines sing. Tune the whole lawn, friend.", "Hear that? That is your bridge, playing itself."]},
	{"id": "pell", "name": "Postmistress Pell", "kind": "ladybird", "pos": Vector2(-34.0, 47.0), "accent": Color("d9473a"),
		"idle": ["Neither rain nor shoe nor lawnmower.", "Nobody writes to spiders. I think that is half the trouble."]},
	{"id": "dot", "name": "Nurse Dot", "kind": "ladybird", "pos": Vector2(32.0, 50.0), "accent": Color("f08a5a"),
		"idle": ["All counted, all fed, all asleep. For now.", "They ask about you every night."]},
	{"id": "weft", "name": "Professor Weft", "kind": "woodlouse", "pos": Vector2(-72.0, 34.0), "accent": Color("8fa3c9"),
		"idle": ["When it crouches, count one, then run sideways.", "Tuck in your legs and be a pebble. Pebbles have no enemies."]},
]

const QUESTS: Array[Dictionary] = [
	{"id": "first_ink", "npc": "bramble", "title": "First ink", "goal": "landmark", "count": 1, "ink": 20, "needs": [], "main": true,
		"task": "Chart the First Moss Camp: stand near the floating marker and hold the pen",
		"ask": ["Ah. The new cartographer. You are smaller than your letter.", "Nobody has ever finished a map of this lawn. The last one was eaten.", "Start here. Stand by that floating marker and hold your pen until the page is full."],
		"done": ["There. Now this place exists.", "Take some ink. Your journal turns ink into better tools."]},
	{"id": "seven_places", "npc": "bramble", "title": "Seven places", "goal": "landmark", "count": 7, "ink": 80, "needs": ["first_ink"], "main": true,
		"task": "Chart all seven landmarks on the lawn",
		"ask": ["Seven places on this lawn deserve a name. You have begun.", "You can walk up anything: stems, stones, even the underside of the arch. Trust your feet.", "And mind the wild corners. Something there jumps."],
		"done": ["Seven. I never got past four.", "I am not jealous. Snails are never jealous. We are just quiet sometimes."]},
	{"id": "field_guide", "npc": "bramble", "title": "The living page", "goal": "sketch", "count": 12, "ink": 80, "needs": ["seven_places"], "main": true,
		"task": "Sketch 12 insects, plants or finds for the field guide",
		"ask": ["A map without its creatures is a floor plan.", "Sketch a dozen of them. Some come only at night, some only in rain.", "Shy ones hate footsteps. Tilt the stick gently and creep."],
		"done": ["You drew the ant from behind. It is the best one.", "I think you may be ready for the thing nobody has mapped."]},
	{"id": "great_gap", "npc": "bramble", "title": "The Great Gap", "goal": "table", "count": 1, "ink": 200, "needs": ["seven_places", "field_guide"], "side_needed": 4, "main": true,
		"task": "Cross from the watering can to the Great Table and chart it",
		"ask": ["Look up. Past the grass. That dark shape is a table, and no map has ever reached it.", "Marigold can carry you to the spout of the watering can. From there it is a hundred and twenty-three millimetres of nothing.", "Aim your silk at the table's edge. When a gust comes, stop and hold still until it has passed.", "Come back and tell me what is up there."],
		"done": ["A table. With crumbs. And you could see the whole lawn?", "Then it is finished. The first complete map of the lawn, signed by a beetle.", "Stay a while. There is always another page."]},
	{"id": "seeds", "npc": "tik", "title": "Six seeds short", "goal": "seed", "count": 6, "ink": 50, "needs": ["first_ink"],
		"task": "Gather 6 spilled seeds between the camp and the Brass Cap",
		"ask": ["Halt! Are you on the roster? No? Good, the roster is a mess.", "We spilled six seeds. SIX. Winter does not forgive a number like that.", "Find them, bring them. They glow a little if you squint."],
		"done": ["...four, five, six. The number is whole again.", "You are now an honorary ant. There is no pay. There is this ink."]},
	{"id": "pollen", "npc": "marigold", "title": "Borrowed wings", "goal": "pollinate", "count": 5, "ink": 50, "needs": ["first_ink"],
		"task": "Carry pollen between the big flowers: bounce on one, then on another, 5 times",
		"ask": ["Hello hello hello! Do you bounce? You look like you bounce!", "My wing is sore and five flowers are waiting. Land on one, it dusts you gold. Land on a different one, it blooms!"],
		"done": ["Five! FIVE! You are the fuzziest beetle I know!", "If you ever need to go somewhere very high, ask me."]},
	{"id": "lanterns", "npc": "luma", "title": "Five small moons", "goal": "lantern", "count": 5, "ink": 60, "needs": ["first_ink"],
		"task": "Carry Luma's glow to 5 lantern stalks. The glow fades, but each lit lantern renews it",
		"ask": ["The lanterns went out in the last storm. I am too old to fly the round.", "Take my glow. It lasts about forty seconds, and every lantern you light gives it back.", "Plan your road before you run it."],
		"done": ["Look at the lawn. It has stars on both sides now."]},
	{"id": "chord", "npc": "chirr", "title": "The silk chord", "goal": "chord", "count": 3, "ink": 60, "needs": ["first_ink"],
		"task": "String three of your own lines: short (under 30 mm), middle (30 to 60) and long (over 60)",
		"ask": ["Shh. Listen. No? Exactly. The lawn has lost its chord.", "Silk sings by its length. String me a short line, a middle one and a long one, all up at once.", "The number on your aim tells you how long it will be."],
		"done": ["Oh, that is it. That is the one. I have been humming around it for a year."]},
	{"id": "letters", "npc": "pell", "title": "Late post", "goal": "letter", "count": 3, "ink": 60, "needs": ["first_ink"],
		"task": "Deliver 3 letters: on the Brass Cap, under the Bark Arch and on top of the Thistle Spire",
		"ask": ["You climb? Wonderful. My wings are for weekends.", "Three letters, three awkward addresses. One on the Brass Cap, one beneath the Bark Arch, one at the very top of the Thistle.", "Each has a little red post flag. Just reach it."],
		"done": ["Delivered, all three, and only slightly chewed. Thank you."]},
	{"id": "larvae", "npc": "dot", "title": "Lost in the clover", "goal": "larva", "count": 4, "ink": 60, "needs": ["first_ink"],
		"task": "Find 4 lost larvae and lead them back to Nurse Dot. They follow in your footsteps",
		"ask": ["Have you seen four small children with too many legs?", "They will follow anybody who walks with confidence. Please walk with confidence. This way."],
		"done": ["One, two, three, four. Do NOT teach them to climb.", "...they are climbing already."]},
	{"id": "snare", "npc": "weft", "title": "The patient trap", "goal": "snare", "count": 1, "ink": 80, "needs": ["first_ink"],
		"task": "Snare a jumping spider with a silk line strung low across its path",
		"ask": ["Two jumping spiders hunt the wild corners, south-east and north-west. Fascinating. Terrible.", "They are faster than you in the air, and slower than you on foot. They cannot climb grass.", "But string a line low, near the ground, and let one chase you across it."],
		"done": ["You caught it with its own idea! Magnificent.", "It will wriggle free, of course. Leave it some dignity."]},
]


static func get_npc(id: String) -> Dictionary:
	for npc: Dictionary in NPCS:
		if npc["id"] == id:
			return npc
	return {}


static func get_quest(id: String) -> Dictionary:
	for quest: Dictionary in QUESTS:
		if quest["id"] == id:
			return quest
	return {}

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
	{"id": "skim", "name": "Captain Skim", "kind": "strider", "on": "pier", "pos": Vector2(133.0, 34.0), "accent": Color("4f8fc0"),
		"idle": ["Lean where you want to go. That is all sailing is.", "The frog? He sees what moves. So when his eyes open, don't."]},
	{"id": "fennel", "name": "Sister Fennel", "kind": "moth", "pos": Vector2(-16.0, -140.0), "accent": Color("b59be8"),
		"idle": ["Play whatever you like. The caps are kind to beginners.", "At night the hollow lights its own lamps. Come and see."]},
	{"id": "cinder", "name": "Cinder", "kind": "bombardier", "pos": Vector2(-132.0, 8.0), "accent": Color("e0713a"),
		"idle": ["Jump, then puff. In that order. I have scars about the order.", "A puff near a spider and it sits down to think for a while."]},
	{"id": "rolo", "name": "Rolo", "kind": "dungbeetle", "pos": Vector2(10.0, 158.0), "accent": Color("7a5fa8"),
		"idle": ["Round things want to go places. We only make suggestions.", "I do not discuss what I rolled before berries."]},
	{"id": "folio", "name": "Archivist Folio", "kind": "silverfish", "on": "archive", "pos": Vector2(183.0, -183.0), "accent": Color("9fb8c4"),
		"idle": ["Please do not lick the archive. I am the only one allowed.", "The jar keeps the rain out and the words in."]},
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
	{"id": "outer_places", "npc": "bramble", "title": "Beyond the rim", "goal": "outer", "count": 6, "ink": 150, "needs": ["seven_places"],
		"task": "Chart the six outer lands: the pond in the east, the hollow in the north, the bricks in the west, the vale in the south, the hill and the jar",
		"ask": ["You thought that was all of it? So did I, for nine years.", "The storm flattened the old rim. There is lawn behind it. A sea to the east, red mountains to the west, and in the north something that sings.", "It is a long walk. Marigold may give you a lift back to places you have charted, if you have done her a kindness."],
		"done": ["A sea. Mountains. A palace of glass. And I have been worrying about the tent.", "Draw me the brick again. The big one. Slower this time."]},
	{"id": "cargo", "npc": "skim", "title": "Lost cargo", "goal": "cargo", "count": 4, "ink": 70, "needs": ["first_ink"],
		"task": "Recover 4 crates from the leaves of the Lily Pond. Stand at the edge of the leaf boat to lean it that way",
		"ask": ["Ahoy, landwalker. Lost four crates in the last blow. They are out there on the leaves.", "Take the leaf boat. It has no rudder. It goes where you lean, so walk to the side you want.", "Some leaves sink if you dawdle. And when the frog opens his eyes, be a stone."],
		"done": ["Four crates! Dry, mostly! You have salt in your blood, or whatever you keep in there.", "The boat is yours whenever you like."]},
	{"id": "melody", "npc": "fennel", "title": "The hollow choir", "goal": "melody", "count": 1, "ink": 70, "needs": ["first_ink"],
		"task": "Listen to the four singing caps, then bounce the tune back to them in the same order. It grows from three notes to five",
		"ask": ["Hush. The caps are tuning up. Four of them, low to high.", "They will sing you a short line. Land on the same caps in the same order, and they will add a note.", "If you lose the thread, they simply begin again. They have all night."],
		"done": ["Five notes, and you never once looked at your feet. All six of them.", "The hollow will remember that tune. So will I."]},
	{"id": "flags", "npc": "cinder", "title": "Three red mountains", "goal": "flag", "count": 3, "ink": 80, "needs": ["first_ink"],
		"task": "Fetch 3 flags from the ledges of Brickfall. You can walk straight up the wall",
		"ask": ["See the bricks? I planted three flags up there. Then I lost my temper, and my grip.", "Bring them down and I will teach you the family trick. We bombardiers are famous for it.", "It is chemistry. It is loud. You will love it."],
		"done": ["All three! Right. Lesson one, and also the last lesson.", "Jump. In the air, press the pebble button. PUFF. It throws you the way you face, once until you land.", "And anything with eight legs standing close will need a moment."]},
	{"id": "berries", "npc": "rolo", "title": "A matter of momentum", "goal": "berry", "count": 3, "ink": 70, "needs": ["first_ink"],
		"task": "Roll 3 blueberries into the acorn cup. Walk into them to push, and mind the slopes",
		"ask": ["You have the look of a pusher. It is a compliment.", "Three blueberries, one acorn cup. Do not carry. Do not drag. Roll.", "Get behind it, walk at it, and think about where it wants to go."],
		"done": ["Beautiful. Beautiful! The second one had real feeling.", "Eat a strawberry on your way out. They mend whatever hurts."]},
	{"id": "pages", "npc": "folio", "title": "The last cartographer", "goal": "page", "count": 10, "ink": 160, "needs": ["first_ink"],
		"task": "Find the 10 torn pages of Hazel's journal. Each hides at a place worth the climb. Read them in your journal",
		"ask": ["Before you there was Hazel. Everyone will tell you she was eaten.", "I file things for a living, and I never filed that. All I have is a cover and ten missing pages.", "The wind took them to high places, low places and one or two silly places. Would you look?"],
		"done": ["So. Not eaten. Not even slightly.", "I will correct the record this evening. In ink. In very large letters."]},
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

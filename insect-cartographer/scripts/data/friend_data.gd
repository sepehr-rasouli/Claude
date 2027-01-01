class_name FriendData
extends RefCounted
## Friendships, the trinkets people like, what they say once they trust you,
## things to wear, and the ranks a cartographer climbs.

## Points needed for each of the five hearts.
const HEARTS: Array[int] = [2, 5, 9, 13, 18]
const CHAT_POINTS: int = 1
const FAVOUR_POINTS: int = 3
const HEART_INK: int = 10

const TRINKETS: Array[Dictionary] = [
	{"id": "petal", "name": "pressed petal", "color": Color("f08ab8")},
	{"id": "grain", "name": "shiny grain", "color": Color("ffe07a")},
	{"id": "pip", "name": "berry pip", "color": Color("c8402f")},
	{"id": "thread", "name": "blue thread", "color": Color("4f8fe0")},
	{"id": "amber", "name": "amber chip", "color": Color("f09a2c")},
	{"id": "down", "name": "tuft of down", "color": Color("f4f2ea")},
]
const TRINKET_SPOTS: int = 54
const INNER_SPOTS: int = 20

## loves: worth 5 points. likes: worth 3. Anything else is worth 2.
const FRIENDS: Dictionary[String, Dictionary] = {
	"bramble": {"loves": "petal", "likes": "amber", "thanks": "A petal? For me? I shall eat it. I mean keep it.", "lines": [
		"I was fast once. For about a minute. I did not care for it.", "Hazel used to sit where you are sitting. She hummed when she drew. You do it too.", "I kept a place for you on my shell map. It says: friend, in the middle."]},
	"tik": {"loves": "pip", "likes": "grain", "thanks": "This is off the books. I never saw it. Thank you.", "lines": [
		"I have four thousand sisters. You are the only one who says good morning.", "Do not tell the others, but I counted the clouds on my break. Eleven.", "I put you on the roster. Under: do not lose."]},
	"marigold": {"loves": "thread", "likes": "petal", "thanks": "A string! A STRING! I will wear it on all my legs!", "lines": [
		"I bumped into a window once. It was very rude about it!", "Do you know bees dream? I dream I am a bigger bee!", "You are my best friend! I have nine best friends, but you are the one with the hat!"]},
	"luma": {"loves": "amber", "likes": "down", "thanks": "It has a little evening trapped in it. How lovely.", "lines": [
		"When I was young I could light a whole fern. Now I do teacups.", "I blink your name some nights. It is two long and one short.", "If you are ever lost, look for a light that is waiting. That will be me."]},
	"chirr": {"loves": "thread", "likes": "down", "thanks": "Listen to it! No, really, pluck it. That is a perfect fifth!", "lines": [
		"I wrote you a song. It is mostly rests.", "My leg squeaks in B flat. I have built a career on it.", "The best audience is one beetle who stays to the end."]},
	"pell": {"loves": "grain", "likes": "thread", "thanks": "It will do for a stamp. The good kind.", "lines": [
		"I have read every postcard on this lawn. It is a duty and also a hobby.", "There is a letter in my bag with no address. I bring it along in case it knows.", "I addressed one to you. It only says: well done. I meant to send it for weeks."]},
	"dot": {"loves": "down", "likes": "petal", "thanks": "A pillow for the smallest one. You think of everything.", "lines": [
		"I count them at night. Then I count them again, for the pleasure of it.", "They drew you. You have eleven legs and a lovely smile.", "If you ever need looking after, there is a bed. It is small. You are small."]},
	"weft": {"loves": "amber", "likes": "pip", "thanks": "There is a gnat in it! Forty million years old! We must be quiet!", "lines": [
		"My thesis was on puddles. It evaporated.", "I am afraid of spiders, you know. That is why I study them.", "I have dedicated my next paper to you. It is about mud. Good mud."]},
	"skim": {"loves": "grain", "likes": "thread", "thanks": "Gold, by the look of it! We will bury it and forget where.", "lines": [
		"I have never been under the water. Only on it. It is a matter of trust.", "The frog and I were at school together. He was quiet even then.", "If I had a second boat, you would be her captain. I would name her after you."]},
	"fennel": {"loves": "down", "likes": "amber", "thanks": "So soft. The hollow went quiet when you took it out. Did you hear?", "lines": [
		"Moths do not chase the light. We are only very polite to it.", "The lowest cap sings flat in the rain. I would not change it.", "There is a note in the tune that was missing. I think it was your footsteps."]},
	"cinder": {"loves": "pip", "likes": "amber", "thanks": "Ha! Do you know how well these BURN?", "lines": [
		"I sneezed at a wedding once. We do not talk about the cake.", "Under all this noise I am quite shy. PUFF. See? Hiding.", "Nobody ever stood this close to me on purpose before. Thanks, partner."]},
	"rolo": {"loves": "grain", "likes": "pip", "thanks": "Small. Round. Honest. I will roll it somewhere nice.", "lines": [
		"At night I steer by the stars. Only the Milky Way. The others are show-offs.", "I made a perfect ball once. I let it go. You have to.", "Some push. Some pull. You walk beside. That is rarer."]},
	"folio": {"loves": "thread", "likes": "petal", "thanks": "A bookmark. At last, somebody who understands.", "lines": [
		"I have eaten one book in my life. It was a bad book. I regret nothing.", "I keep your map in the dry corner. The good corner.", "I have opened a new shelf. It has your name on it, and room."]},
	"hobb": {"loves": "amber", "likes": "grain", "thanks": "I accept this on behalf of the town. The town is in my left pocket.", "lines": [
		"I ran for mayor unopposed. I still only just won.", "The boot had a twin once. We do not speak of the other foot.", "I am giving you the key to the town. It is a crumb. The door is a hole. But it is meant."]},
	"fitch": {"loves": "down", "likes": "pip", "thanks": "For his bedding! Pip will sleep like a stone. A bouncy one.", "lines": [
		"He was the smallest of the brood. Nobody wanted him. Look at him now.", "Pip looks for you, you know. Ears go up when he hears six feet.", "I have been thinking he is really yours. I just do the brushing."]},
	"graphite": {"loves": "thread", "likes": "grain", "thanks": "A plumb line. Straight and useful. Good.", "lines": [
		"I salute the sunrise. It has never saluted back. That is all right.", "I was afraid of heights. So I asked for the tallest post there was.", "At ease. No. Really. With you, I mean it."]},
	"amber": {"loves": "petal", "likes": "down", "thanks": "From the old meadow. I can taste the hill it grew on.", "lines": [
		"We say good night to every room. It takes until morning.", "When we fell, nobody let go of anybody. That is what a hive is.", "There is an empty room next to mine. We have started calling it yours."]},
	"sift": {"loves": "petal", "likes": "thread", "thanks": "Colour. I had forgotten there was that one.", "lines": [
		"Forty summers I have swept this sand. There is more now than when I started.", "The antlion sends his regards. He says you taste of nothing. It is a compliment.", "I used to talk to the sea in the shell. Now I tell it about you."]},
	"wick": {"loves": "down", "likes": "amber", "thanks": "It floats up when the candle breathes. Look. Look.", "lines": [
		"I named every flicker. That one is Gerald.", "I flew into it once. It said sorry. I said sorry. We are very careful now.", "I used to think the flame was the brightest thing in here."]},
	"tansy": {"loves": "pip", "likes": "petal", "thanks": "Oh, you shouldn't have! What do you want for it? Nothing? NOTHING?", "lines": [
		"I sold a snail his own shell once. He was delighted.", "Everything has a price, my dear. Except this chat. This one is on me.", "I kept one thing back all these years. Not for sale. It is for friends."]},
	"hazel": {"loves": "petal", "likes": "grain", "thanks": "Pressed flat and kept. Just how I felt about the lawn, up there.", "lines": [
		"The pages were not torn by the wind. I tore them. I wanted somebody to come looking.", "I chewed your letter because I was nervous. Do not tell Folio.", "I have been writing a last page. It says: see next book. The next book is yours."]},
}

## Things to wear. `rank` is earned by rank, the rest by friendship. `at` says
## where it sits: head, neck or back.
const HATS: Array[Dictionary] = [
	{"id": "acorn", "name": "Acorn cap", "rank": 2, "at": "head", "wide": 1.05},
	{"id": "bonnet", "name": "Daisy bonnet", "rank": 4, "at": "head", "wide": 1.9},
	{"id": "button_cap", "name": "Button beret", "rank": 6, "at": "head", "wide": 1.15},
	{"id": "toadstool", "name": "Toadstool", "rank": 8, "at": "head", "wide": 1.7},
	{"id": "crown", "name": "Paper crown", "rank": 10, "at": "head", "wide": 0.95},
	{"id": "sprout", "name": "Hideling sprout", "at": "head", "wide": 0.5},
	{"id": "leafcrown", "name": "Leaf crown", "at": "head", "wide": 1.2},
	{"id": "bramble", "name": "Bramble's spare spectacles", "at": "neck", "wide": 0.95},
	{"id": "tik", "name": "Foreman's helmet", "at": "head", "wide": 1.0},
	{"id": "marigold", "name": "Marigold's posy", "at": "head", "wide": 1.0},
	{"id": "luma", "name": "Luma's red scarf", "at": "neck", "wide": 1.05},
	{"id": "chirr", "name": "Travelling fiddle", "at": "back", "wide": 0.95},
	{"id": "pell", "name": "Honorary mailbag", "at": "back", "wide": 0.5},
	{"id": "dot", "name": "Nurse's cap", "at": "head", "wide": 0.95},
	{"id": "weft", "name": "Mortarboard", "at": "head", "wide": 1.15},
	{"id": "skim", "name": "Captain's hat", "at": "head", "wide": 1.05},
	{"id": "fennel", "name": "Choir ruff", "at": "neck", "wide": 1.45, "lift": 0.1},
	{"id": "cinder", "name": "Blast goggles", "at": "neck", "wide": 1.05},
	{"id": "rolo", "name": "Roller's sweatband", "at": "head", "wide": 1.0},
	{"id": "folio", "name": "Overdue books", "at": "back", "wide": 0.85},
	{"id": "hobb", "name": "Mayor's top hat", "at": "head", "wide": 0.95},
	{"id": "fitch", "name": "Stable straw hat", "at": "head", "wide": 1.7},
	{"id": "graphite", "name": "Warden's pencil", "at": "back", "wide": 0.42, "drop": 0.08},
	{"id": "amber", "name": "Honey crown", "at": "head", "wide": 0.95},
	{"id": "sift", "name": "Desert scarf", "at": "neck", "wide": 1.35, "lift": 0.35},
	{"id": "wick", "name": "Candle snuffer", "at": "head", "wide": 0.8},
	{"id": "hazel", "name": "Hazel's walking hat", "at": "head", "wide": 1.75},
	{"id": "tansy", "name": "The thing not for sale", "at": "back", "wide": 1.2},
]

## Ink earned in all, counted from the first drop.
const RANKS: Array[Dictionary] = [
	{"title": "Smudge", "ink": 0}, {"title": "Pencil sharpener", "ink": 60}, {"title": "Doodler", "ink": 160}, {"title": "Pathfinder", "ink": 320},
	{"title": "Surveyor's mate", "ink": 550}, {"title": "Surveyor", "ink": 850}, {"title": "Trail master", "ink": 1250}, {"title": "Garden geographer", "ink": 1800},
	{"title": "Royal cartographer", "ink": 2500}, {"title": "Legend", "ink": 3400},
]
## A third charm may be worn from this rank on.
const CHARM_RANK: int = 7
const RANK_INK: int = 30


static func get_trinket(id: String) -> Dictionary:
	for trinket: Dictionary in TRINKETS:
		if trinket["id"] == id:
			return trinket
	return {}


static func get_hat(id: String) -> Dictionary:
	for hat: Dictionary in HATS:
		if hat["id"] == id:
			return hat
	return {}


static func gift_points(npc: String, trinket: String) -> int:
	var friend: Dictionary = FRIENDS[npc]
	return 5 if friend["loves"] == trinket else (3 if friend["likes"] == trinket else 2)


## Hearts for a number of points, 0 to 5.
static func hearts_for(points: int) -> int:
	var out: int = 0
	for need: int in HEARTS:
		out += int(points >= need)
	return out


## Rank for ink earned in all, 1 to 10.
static func rank_for(earned: int) -> int:
	var out: int = 0
	for rank: Dictionary in RANKS:
		out += int(earned >= int(rank["ink"]))
	return out


## How far along the present rank is, 0 to 1.
static func rank_share(earned: int) -> float:
	var rank: int = rank_for(earned)
	if rank >= RANKS.size():
		return 1.0
	var from: int = RANKS[rank - 1]["ink"]
	return clampf(float(earned - from) / float(int(RANKS[rank]["ink"]) - from), 0.0, 1.0)

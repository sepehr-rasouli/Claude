# Chicky Wings

A pixel-art flight game for Android and the web. You are Pip, a small chicken with big plans, flying over twenty lands and sixty levels.

**Play it:** install `dist/ChickyWings.apk` on an Android 7+ phone, or open `dist/index.html` in any modern browser. It works fully offline, with no ads, purchases or tracking.

## The game

| Land | Collect | Levels |
| --- | --- | --- |
| Sunny Acres | corn | First Flutter, Barnstormer, Lost Chicks |
| Coconut Isles | shells | Shell Shuffle, Fox on the Beach, Lagoon Slalom |
| Sugar Canyon | candies | Sweet Tooth, Licorice Bends, The Candy Crow |
| Petal Valley | blossoms | Hanami Drift, Temple Chicks, Thousand Gates |
| Pharaoh Sands | scarabs | Scarab Rush, Tomb Raid Fox, Sandstorm Thief |
| Frostfeather Peaks | snowflakes | Snow Business, Avalanche Alley, Cold Little Feet |
| Glowcap Hollow | glowcaps | Spore Score, Foxglove Fields, Moonlit Bandit |
| Drumstick Volcano | embers | Hot Wings, Magma Virage, Out of the Frying Pan |
| Neon Nugget City | batteries | Power Hour, Downtown Foxes, Midnight Express |
| The Milky Whey | stars | Stardust Supper, Chicks in Space, The Crow King |
| **Second journey** | | |
| Cumulus Keep | cloud puffs | Silver Lining, Castle Circuit, Rooster Rivalry |
| Acacia Plains | mangoes | Mango Run, Hide and Cheep, Stampede Stunts |
| Bubble Reef | pearls | Pearl Dive, Current Affairs, Shipwreck Foxes |
| Spooky Hollow | little ghosts | Trick or Tweet, Graveyard Shift, Count Eggula (boss) |
| Toybox Town | bricks | Playtime, Nursery Rival, Foxes in the Box |
| Dino Dell | fossils | Bone Collector, Eggstinction Event, Raptor Rapids |
| Cogsworth Works | cogs | Loose Cogs, Steam Show, The Clockwork Cuckoo (boss) |
| Jade Jungle | idols | Idol Wings, Temple Sprint, Toucan Take It |
| Pixel Arcade | bytes | High Score, Fox Invaders, Speedrun |
| Stormcrown Citadel | crown jewels | Crown Jewels, Eye of the Storm, The Storm Goose (boss) |

- **Eight mission types:** harvest, ring race, chick rescue, egg bombing with a live impact marker, thief chase, air show (varied tricks score style), rooster duel, and boss fights where gates and trios crack the shield. Plus **Forever Flight**, an endless mode with a new course each day, and a **Daily twist**: a level you know with one rule changed.
- **Unlimited**, open from the first minute: *Unlimited Journey* has no clock and no end. Fly gates to open a portal, carry on into the next land with new weather, pick a lucky feather, finish goals that raise your multiplier, and meet a villain every fourth land. It saves at every portal. *Free flight* opens all twenty lands by day, dusk or night. *Forever Flight* is the race with the clock.
- **Flight school:** twelve one-minute lessons with bronze, silver and gold medals.
- **A living sky:** day and night, rain, fog, storms and tailwinds, and travelling geese you can join in formation.
- **Every day:** five golden letters hidden in your flights spell the word of the day.
- **Buddies:** eight chicks that fly beside you, each with a job. Golden eggs hatch them and wins raise them to level 5.
- **Second chances:** once per flight, six quick flaps save you when the last heart goes. After two losses on a level you get an extra heart and more time.
- **Trios:** treats come in three colours. Three of a colour in a row bursts and pulls in the rest nearby. Chain trios for more.
- **Virages:** gates on bends are tilted to the exact bank a clean turn needs. Match the lean for a perfect virage.
- **Risk pays:** near misses and low skimming score, refill your wings and charge the Cluck Rush.
- **The air itself:** thermals lift and refill you, green boost rings throw you forward, and lightning warns before it strikes.
- **Dress up:** 38 chickens with small talents, a hat rack that fits any chicken, 12 wing trails, and mystery eggs that never hatch a duplicate.
- **Always something next:** stars, star chests, ranks, missions, 40 trophies, daily gifts, 60 hidden golden eggs, 8 upgrade tracks, and a ghost of your best run in every ring race.

## Controls

| | Touch | Keyboard |
| --- | --- | --- |
| Steer | left thumb | WASD or arrows |
| Flap | Flap (hold to keep flapping) | Space |
| Dive | hold Dive | Shift |
| Barrel roll / loop / tumble | tap Dive while steering hard / pulling up / pushing down | tap Shift |
| Drop egg, Cluck Rush | Egg, Rush | E, R |

Tilt steering (Android), pull-down-to-climb, left-handed layout, flight assist, pixel size and flight speed (60% to 140%) are in Settings. The speed setting scales the whole flight, timers included, so levels stay fair.

## Flight model

`src/flight.js` runs at 120 Hz. Lift comes from angle of attack with a real stall break, drag is parasitic plus lift-induced, and wind and ground effect are included. The chicken only turns because banking tilts its lift, so hard turns cost speed and dives store it. Wind that meets a hillside rises, so slopes give lift; rough air rolls the wings; the nose swings wide as you roll in; a stall drops one wing; flying close behind another bird cuts drag; and a dive that ends in a clean pull-out is a swoop. A fly-by-wire layer turns the thumbstick into bank and climb-angle requests.

## Build

```
npm install
npm run build        # bundles src/ into dist/index.html and the Android assets
npm test             # the autopilot flies all 60 levels (needs Playwright and Chromium)
cd android && gradle assembleRelease   # needs JDK 17+ and Android SDK 35
```

The release build is signed with the local debug key (`~/.android/debug.keystore`) so it can be sideloaded. Android only installs an update over an older copy when both were signed with the same key, so keep that file. Before publishing to Google Play, set your own upload key in `android/app/build.gradle`.

Code: `world.js` terrain, course and collision; `game.js` rules and camera; `more.js` unlimited modes, school, weather, geese and daily letters; `gfx.js` pixel renderer; `models.js` and `models2.js` every model; `lands.js` and `lands2.js` lands and levels; `audio.js` synthesised music and sound; `ui.js` menus and HUD; `save.js` progress.
Uses [three.js](https://threejs.org) (MIT) and the Jersey 15 font (OFL).

## Level ideas (2.3)

`src/ideas.js` holds the things that make one level play differently from the next: cracker walls, a chaser behind you, secret gold-ring routes, drums, balloon bunches, swinging and breathing gates, colour orders and runaway golden eggs. `IDEA` in `src/lands.js` gives each of the 60 levels one or two of them; journeys pick theirs per land. The same file has the halfway nest (`stepHalf`, `rewind`), golden hour and the nest party. Crown runs are a twist (`CROWN`) opened by three stars.

`node tools/tour.cjs` flies all levels as an imperfect player, films them to `/tmp/p` and prints crashes, quiet stretches and scores. Use it for balance; `tools/playtest.mjs` only proves that a level can be finished.

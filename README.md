# Chicky Wings

A pixel-art flight game for Android and the web. You are Pip, a small chicken with big plans, flying over ten lands and thirty levels.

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

- **Five mission types:** harvest, ring race, chick rescue, egg bombing with a live impact marker, and crow chase. Plus **Forever Flight**, an endless mode with a new course each day.
- **Trios:** treats come in three colours. Three of a colour in a row bursts and pulls in the rest nearby. Chain trios for more.
- **Virages:** gates on bends are tilted to the exact bank a clean turn needs. Match the lean for a perfect virage.
- **Risk pays:** near misses and low skimming score, refill your wings and charge the Cluck Rush.
- **Always something next:** stars, ranks, missions, daily gifts, 30 hidden golden eggs, 12 chickens and 6 upgrade tracks.

## Controls

| | Touch | Keyboard |
| --- | --- | --- |
| Steer | left thumb | WASD or arrows |
| Flap | Flap (hold to keep flapping) | Space |
| Dive | hold Dive | Shift |
| Barrel roll / loop | tap Dive while steering hard / pulling up | tap Shift |
| Drop egg, Cluck Rush | Egg, Rush | E, R |

Tilt steering (Android), pull-down-to-climb, left-handed layout, flight assist and pixel size are in Settings.

## Flight model

`src/flight.js` runs at 120 Hz. Lift comes from angle of attack with a real stall break, drag is parasitic plus lift-induced, and wind and ground effect are included. The chicken only turns because banking tilts its lift, so hard turns cost speed and dives store it. A fly-by-wire layer turns the thumbstick into bank and climb-angle requests.

## Build

```
npm install
npm run build        # bundles src/ into dist/index.html and the Android assets
npm test             # the autopilot flies all 30 levels (needs Playwright and Chromium)
cd android && gradle assembleRelease   # needs JDK 17+ and Android SDK 35
```

The release build is signed with the local debug key so it can be sideloaded. Before publishing to Google Play, set your own upload key in `android/app/build.gradle`.

Code: `world.js` terrain, course and collision; `game.js` rules and camera; `gfx.js` pixel renderer; `models.js` every model; `lands.js` lands and levels; `audio.js` synthesised music and sound; `ui.js` menus and HUD; `save.js` progress.
Uses [three.js](https://threejs.org) (MIT) and the Jersey 15 font (OFL).

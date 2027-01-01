# Insect Cartographer

Godot 4.8-stable, Android first. A beetle maps a lawn, helps its neighbours and crosses to the Great Table. World units are millimetres.

## Checks

Run from this folder. All must pass before a commit.

```bash
godot --headless --path . --import
godot --headless --path . --quit-after 120 res://scenes/test_greybox.tscn > /tmp/ic_gb.log 2>&1
godot --headless --path . --script res://tests/smoke_test.gd
godot --headless --fixed-fps 60 --path . --script res://tests/checkpoint_b_test.gd
godot --headless --fixed-fps 60 --path . --script res://tests/game_test.gd
godot --headless --fixed-fps 60 --path . --script res://tests/outlands_test.gd
godot --headless --fixed-fps 60 --path . --script res://tests/wilds_test.gd
godot --headless --fixed-fps 60 --path . --script res://tests/friends_test.gd
godot --headless --fixed-fps 60 --path . --script res://tests/giant_test.gd
godot --headless --fixed-fps 60 --path . --script res://tests/play_test.gd
godot --headless --path . --quit-after 180 res://scenes/main.tscn > /tmp/ic_run.log 2>&1
grep -cE 'SCRIPT ERROR|^ERROR:|SHADER ERROR' /tmp/ic_gb.log /tmp/ic_run.log   # 0 and 0
```

Headless runs never compile shaders. After a shader change, also run the game with a real renderer, once with `--rendering-method mobile` and once with `--rendering-method gl_compatibility`.

## Layout

- `scripts/core`: autoloads `GameConfig`, `WindSystem`, `SaveManager`, `ProceduralAudio`.
- `scripts/world/world_root.gd`: terrain, actors, UI, pause, saving and settings shared by both scenes. `greybox_root.gd` (test scene) and `diorama_builder.gd` (main scene) only add scenery and beacons.
- `scripts/data/landmark_data.gd`: the only place landmark ids and coordinates live.
- `scripts/game/game_director.gd`: ink, hearts, quests, feats, upgrades and the finale. It exists only in the main scene. Everything that counts progress goes through it.
- `scripts/data/quest_data.gd`, `guide_data.gd`, `upgrade_data.gd`, `page_data.gd`, `board_data.gd`, `lawn_layout.gd`: story, creatures, shop, notes, jobs and positions. Change content there first.
- `scripts/world/outlands_builder.gd`: scenery of the six outer lands and named spots in `points`. Their games run in `scripts/game/pond_life.gd` and `outland_games.gd`.
- `scripts/world/farlands_builder.gd`: scenery of the eight far places, also with named spots in `points`. `scripts/data/garden_data.gd` places camps, lookouts, chests, wisps and charms, and `scripts/game/open_world.gd` runs them. `roaming_events.gd` runs the passing events, `cricket_mount.gd` is Pip.
- `scripts/data/voice_data.gd`: how each character and creature speaks, and how a line is read in syllables. `scripts/core/voice_box.gd` (reached as `ProceduralAudio.voices`) bakes and plays them. The dialogue box speaks in time with its letters.
- `scripts/data/friend_data.gd`: friendship, trinkets, ranks and things to wear. `trinket_field.gd` and `sparkles.gd` are the finds and the confetti.
- `scripts/data/chapter_data.gd`: the second part of the story, with its texts, mirror puzzles and the giant's road. `light_mirrors.gd` and `tin_giant.gd` play it. Mirror marks sit on lines of eighths of a turn, and `giant_test.gd` proves every puzzle can be solved and the road is clear. Move a large prop and that test says whether the giant now walks into it.
- `scripts/data/hide_data.gd` and `hidelings.gd`: 36 hiding places of five kinds, placed by a fixed seed, saved as flags `hide_N`. Changing the seed or count moves places that saves have already counted. `long_evening.gd` is the closing party. It borrows the characters and sends them home.
- Rolling lives in `BugController._tick_roll()`, inside the TUCK state: still is a pebble, moving is a roll. `is_hidden()` is false while rolling.
- An offer comes before a reminder in `_quest_for()`, so a running favour never hides a new one. Marigold's lift comes first while the story needs it.
- Characters with `late` in `QuestData.NPCS` are left out of `LawnLayout.exclusions()`, because a new exclusion moves every random prop.
- Cost: still meshes are merged and indexed, beads, pollen and rain move in shaders, the HUD draws its calm parts every third frame, and the director looks for goals and talk targets every sixth tick. `frame_keeper.gd` lowers resolution first, then grass, shadows and the rest in three steps (`relief`).
- `scripts/creatures`: `Critter` and `JumpingSpider` extend `Sketchable`, as `LandmarkBeacon` does. Models come from `creature_meshes.gd`, face -Z and stand at y = 0.
- `scripts/player`, `scripts/silk`, `scripts/ui`, `scripts/util`: as named.

## Rules

- Static types everywhere. `#` and `##` comments only. An inner class never extends its outer class.
- Raycasts: reuse one `PhysicsRayQueryParameters3D` and one `PhysicsIntersectRayResult3D`, call `intersect_ray_into()`. On a miss the result keeps its old values, so always check the returned bool.
- Triangles wind clockwise seen from outside. The Checkpoint B test measures this on every solid.
- Terrain mesh, collider and `sample_height()` use the same grid triangles (`p00, p10, p01, p10, p11, p01`). Place things with `sample_height()`.
- Shaders: `NORMAL` and `VIEW` are view-space in `fragment()`. Clamp the base of `pow()` above zero (Adreno returns NaN for zero). In grass, turn a world offset local with `transpose(m) * v / s2`, which needs uniform instance scale.
- `WindSystem.sample_wind_raw()` and `wind_at()` in `grass_blade.gdshader` are the same formula. Change both together.
- Looping `AudioStreamWAV`s need spare frames after `loop_end`: Godot 4.8 reads one frame too far, which crashes on Android and passes silently on desktop. `ProceduralAudio._wav()` adds them.
- The world is 960 mm across. Changing `WORLD_HALF` or the map's `FOG_RES` needs an entry in `HerbariumMap.OLD_PAGES`, or saved maps are lost.
- Heights, scatter blocks and map contours are computed on `WorkerThreadPool`. Code there must not touch nodes.
- Small repeated things go through `ChunkedScatter`, which grows 80 mm blocks around the camera only, single small meshes get a `visibility_range_end`, and creatures sleep and lose their shadow with distance (`GameDirector._rest_far_things()`).
- A new character needs an entry in `VoiceData.VOICES`, `FriendData.FRIENDS` and `FriendData.HATS`, and an accessory in `CreatureMeshes.add_accessory()`. Pass `worn` there to leave out parts that do not fit the beetle.
- Moving solids carry the beetle with `BugController.ride(step)`.
- No `GPUParticles3D`. Use pooled MultiMeshes.
- HUD buttons read raw touches in `HudOverlay._input()`. Godot GUI buttons only follow the first finger, so do not swap them in.
- `--script` tests are compiled before autoloads exist. Load project classes at run time with `load()`, never by class name.
- Tests set `SaveManager.save_path` to their own file first. Keep it that way so they never touch a real save.

- Progress lives in `SaveManager.get_game()`. Add new keys to `default_game()` with the right type, and call `touch()` after a change. JSON turns nested ints into floats, so cast on read.
- New menus must be added to `DioramaBuilder._is_menu_open()`, which decides when the game pauses.
- Tests set `show_title = false` on the main scene before adding it to the tree.

## Android

```bash
godot --headless --path . --export-debug Android build/insect-cartographer.apk
$ANDROID_HOME/build-tools/36.1.0/aapt2 dump permissions build/insect-cartographer.apk
```

The build must request no permissions. The export needs the 4.8 templates, and the Java and Android SDK paths in Godot's editor settings.

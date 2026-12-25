# Insect Cartographer

A macro-scale exploration game for Godot 4.8-stable. You are a beetle with a map roll, charting a lawn by climbing, gliding and stringing silk.

- **Story:** thirteen characters, seventeen quests, and an ending on the Great Table, reached by a silk line strung from the watering can. Ten torn pages tell what became of Hazel, the last cartographer.
- **World:** a lawn 480 mm across with thirteen places to chart. Around the old lawn lie a lily pond, a glowing mushroom hollow, a fallen brick wall, a strawberry vale, an ant hill and a jar turned library.
- **Field guide:** 36 creatures, plants and lost things to sketch. Some appear only at night, at noon or in rain, and shy ones flee from fast walkers.
- **Danger:** four jumping spiders, a frog that sees only what moves, a finch, and rain drops as big as the beetle. Three hearts, healed by dew, ripe berries or the camp. Fainting costs nothing. Settings has a peaceful lawn without hunters.
- **Tricks:** tuck in your legs to pass for a pebble, trip spiders with low silk, slide down sloping silk, tune silk by its length, bounce on flowers, ride warm air and thistledown, sail a leaf boat by leaning, play a tune on singing mushrooms, roll blueberries, and kick off the air with a bombardier's puff.
- **Progress:** ink buys six tools with three steps each, and shell colours. There are 23 feats, six timed ring courses, three small jobs a day on the notice board, a camp that grows with every few favours, a leaf tent where you choose the hour, and lifts by bumblebee to places you have charted.

Open this folder in Godot 4.8 and press Play, or run `godot --path .`.

| Action | Touch | Keyboard | Gamepad |
|---|---|---|---|
| Walk, climb | left thumb | WASD | left stick |
| Look | right thumb drag | mouse drag | right stick |
| Jump, hold to glide | double chevron | Space | A |
| Silk: tap to anchor, tap to string | silk button | F | R1 |
| Reel the last line, or cancel an anchor | loop arrow | R | L1 |
| Hang from a thread, on walls and silk | down arrow | C | B |
| Tuck in and hide, on the ground (hold) | shell | C | B |
| Talk (tap), sketch or chart (hold) | pen | E | X |
| Puff, in the air, once learned | shell | C | B |
| Creep past shy creatures | tilt the stick halfway | Shift | left stick, halfway |
| Journal, map, pause | top right | B, M, Esc | Back, Y, Start |

Thread is limited. Dew refills a quarter of the spool, and charting a landmark fills it.

## Files

```text
insect-cartographer/
  project.godot  export_presets.cfg  icon.svg  CLAUDE.md
  scenes/        main.tscn  test_greybox.tscn
  shaders/       beetle_shell  dewdrop  enamel_brass  foliage_translucent  grass_blade
                 parchment_map  silk_strand  sky_meadow  terrain_ground  water_meniscus  glass_jar
  scripts/core/    game_config  wind_system  save_manager  procedural_audio  music_box  frame_keeper
  scripts/data/    landmark_data  surface_meta  guide_data  quest_data  upgrade_data  lawn_layout
                   page_data  board_data
  scripts/util/    math_noise  mesh_utils
  scripts/player/  input_router  bug_rig_ik  bug_controller  macro_camera
  scripts/silk/    silk_line  silk_manager
  scripts/creatures/ creature_meshes  critter  npc  jumping_spider  ant_trail
  scripts/game/    game_director  lawn_items  ring_trials  sky_hazards
                   pond_life  outland_games  notice_board
  scripts/ui/      ui_kit  hud_overlay  herbarium_map  settings_drawer
                   title_screen  dialogue_box  journal
  scripts/world/   world_root  greybox_root  diorama_builder  sketchable  landmark_beacon
                   dewdrop_node  grass_field  props_builder  weather_atmosphere
                   outlands_builder  chunked_scatter  clear_mask
  tests/           smoke_test  checkpoint_b_test  game_test  outlands_test
```

## Verification

Godot 4.8-stable, Linux, 25 December 2026. Commands are in `CLAUDE.md`.

| Check | Exit | Result |
|---|---|---|
| Import | 0 | 0 error lines |
| Greybox scene, 120 frames | 0 | 0 error lines |
| Smoke test | 0 | 236 passed, 0 failed |
| Main scene, 180 frames | 0 | 0 error lines |
| Checkpoint B playthrough | 0 | 61 passed, 0 failed |
| Game playthrough: story, dangers, shop, ending, reload | 0 | 129 passed, 0 failed |
| Outer lands playthrough: every place, page, flag, boat, frog, choir, lifts | 0 | 97 passed, 0 failed |
| Mobile (Vulkan) and Compatibility (OpenGL) renderers | 0 | 0 shader errors, on a software GPU |
| Android debug export | 0 | signed arm64 APK, no permissions requested |

Version 0.1.0 started on a POCO X7 Pro and then closed within seconds, matching a Godot 4.8 audio bug that 0.1.1 works around. Version 0.1.1 runs there without closing. Version 0.3.0 has not run on a phone yet, and frame rate and heat are still unmeasured. Settings can show the frame rate.
Godot prints one shutdown warning about two leaked audio objects. It appears on quit and affects nothing in play.

## Android export

Needs the Godot 4.8 export templates, a JDK (17 or newer), and Android `platform-tools`, `build-tools;36.1.0` and `platforms;android-36`. Set both SDK paths in Godot under Editor Settings, Export, Android.

```bash
mkdir -p build
godot --headless --path . --export-debug Android build/insect-cartographer.apk
$ANDROID_HOME/build-tools/36.1.0/aapt2 dump permissions build/insect-cartographer.apk
adb install -r build/insect-cartographer.apk
```

`aapt2` should print only `package: com.insectcartographer.game`. Change that id in `export_presets.cfg` before a store release. For release, add your keystore to the preset and use `--export-release`.

## Tuning

Everything here is in `scripts/core/game_config.gd` unless noted.

| Area | Setting | Value | Effect |
|---|---|---|---|
| Physics | `PLAYER_WALK_SPEED` | 21 | about 5 body lengths a second, times the walking speed setting (0.6 to 1.5) |
| Physics | `JUMP_UP_IMPULSE`, `GRAVITY_ACCEL` | 76, 195 | jump height about 14.8 mm |
| Physics | `GLIDE_FALL_CAP`, `TERMINAL_FALL_SPEED` | 30, 160 | lower the first for a floatier glide |
| Physics | enamel `grip`, `slick` | 0.34, 0.30 | higher slick slides faster |
| Wind | mood `wind` (`weather_atmosphere.gd`) | 0.45 to 1.35 | drives grass, silk, glide and thread swing |
| Wind | `sway_amount` (`grass_field.gd`) | 2.4 blades, 0.7 clover, 1.3 flowers | bend at the tip, in mm |
| Silk | span | 14 to 150 | allowed line length in mm |
| Silk | cost | 12 + 0.18 per mm | 40 mm costs 19.2 of 100, 75% back on reel |
| Silk | `MAX_SILK_LINES` | 12 | the starter bridge is not counted |
| Danger | `CROUCH_SECONDS`, `STALK_SPEED` (`jumping_spider.gd`) | 0.85, 16 | warning before a pounce, and chase speed |
| Danger | `bird_wait`, `WARNING_SECONDS` (`sky_hazards.gd`) | 80 to 130 s, 4.5 s | how often the finch comes, and its warning |
| Pace | `MOOD_SECONDS` (`diorama_builder.gd`) | 150 | seconds in each of the five hours of a day |
| Pace | `COSTS` (`upgrade_data.gd`) | 30, 70, 130 | ink for each step of a tool |
| Quality | blades: Low, Balanced, Lush | 1900, 4600, 8200 | over four times the old area, thinned with distance |
| Quality | `NEAR`, `FAR` (`chunked_scatter.gd`) | 95, 190 | where plants start and stop thinning out |
| Quality | `LOWEST` (`frame_keeper.gd`) | 0.55 | how far the resolution may drop to hold the frame rate |
| Quality | shadow map | 1024, 2048, 4096 | |
| Quality | render scale | 0.75, 0.9, 1.0 | the first thing to lower on a slow phone |

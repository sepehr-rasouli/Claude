# Insect Cartographer

A macro-scale exploration game for Godot 4.8-stable. You are a beetle with a map roll, charting a lawn by climbing, gliding and stringing silk.

- **Story:** twenty-one characters and twenty-eight quests in two parts. The first ends on the Great Table, reached by a silk line strung from the watering can. In the second, Hazel, the lost cartographer, comes home and a tin giant walks round the garden.
- **The Tin Giant:** warn the neighbours, lead sunlight through turning mirrors at three watch places, then catch the giant's ribbon, climb it while it walks and hold still when it shivers. Afterwards it is a ride around the garden, and a party at the camp ends the story.
- **Hidelings:** 36 shy seed folk play hide and seek along the walks. Look for a ring of pebbles, a leaf with feet, three bells, a set of pins and a bud that waits for quiet, and listen for giggles. They move to the camp and bring gifts: hats, a longer roll, a heart.
- **Rolling:** tuck in while walking and the beetle rolls. Slopes make it fast, a jump keeps the speed, and a fast roll bowls over spiders.
- **Finding the way:** tap the task at the top left and a light flies ahead. Tap again for the next task.
- **World:** a garden 960 mm across with twenty-one places to chart. Around the old lawn lie a lily pond, a glowing mushroom hollow, a fallen brick wall, a strawberry vale, an ant hill and a jar turned library. Beyond them stand Boot Town, a sandpit with antlion funnels, a stone gnome, a blue teacup, a hollow stump, a cart wheel, a fallen hive and a lit pumpkin.
- **Open world:** eight rest camps to wake at and fly to, eight giant pencils to climb and survey from, eighteen acorn chests, eight wisps to chase, dandelion clocks that throw you into the air, passing events (a falling star, a seed fall, a gem thief, a golden snail), eight charms of which you wear two (three from rank 7), and Pip, a cricket to ride. A compass strip shows what is around, and the map zooms and takes a pin.
- **Voices:** everyone speaks gibberish in a voice of their own, one syllable at a time with the text. Creatures mutter when you come near, and the beetle answers. Settings has a volume for it.
- **Friends:** chat daily, do favours and give trinkets found in the grass. Five hearts with someone unlock secrets and a keepsake to wear.
- **Field guide:** 44 creatures, plants and lost things to sketch. Some appear only at night, at noon or in rain, and shy ones flee from fast walkers.
- **Danger:** four jumping spiders, a frog that sees only what moves, a finch, and rain drops as big as the beetle. Three hearts, healed by dew, ripe berries or the camp. Fainting costs nothing. Settings has a peaceful lawn without hunters.
- **Tricks:** tuck in your legs to pass for a pebble, trip spiders with low silk, slide down sloping silk, tune silk by its length, bounce on flowers, ride warm air and thistledown, sail a leaf boat by leaning, play a tune on singing mushrooms, roll blueberries, and kick off the air with a bombardier's puff.
- **Progress:** ink buys six tools with three steps each, and shell colours. Ink earned also raises your rank, from Smudge to Legend, and beads picked up in a quick streak pay up to four times. There are 28 things to wear, 42 feats, nine timed ring courses, three small jobs a day on the notice board, a camp that grows with every few favours, a leaf tent where you choose the hour, and lifts by bumblebee to places you have charted.

Open this folder in Godot 4.8 and press Play, or run `godot --path .`.

| Action | Touch | Keyboard | Gamepad |
|---|---|---|---|
| Walk, climb | left thumb | WASD | left stick |
| Look | right thumb drag | mouse drag | right stick |
| Jump, hold to glide | double chevron | Space | A |
| Silk: tap to anchor, tap to string | silk button | F | R1 |
| Reel the last line, or cancel an anchor | loop arrow | R | L1 |
| Hang from a thread, on walls and silk | down arrow | C | B |
| Tuck in and hide, or roll while walking (hold) | shell | C | B |
| Show the way, next task | tap the task | T | D-pad down |
| Talk (tap), sketch or chart (hold) | pen | E | X |
| Puff, in the air, once learned | shell | C | B |
| Whistle for Pip, ride, hop off, once earned | cricket | Q | D-pad up |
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
  scripts/core/    game_config  wind_system  save_manager  procedural_audio  music_box  frame_keeper  voice_box
  scripts/data/    landmark_data  surface_meta  guide_data  quest_data  upgrade_data  lawn_layout
                   page_data  board_data  garden_data  voice_data  friend_data
                   chapter_data  hide_data
  scripts/util/    math_noise  mesh_utils
  scripts/player/  input_router  bug_rig_ik  bug_controller  macro_camera
  scripts/silk/    silk_line  silk_manager
  scripts/creatures/ creature_meshes  critter  npc  jumping_spider  ant_trail
                   cricket_mount
  scripts/game/    game_director  lawn_items  ring_trials  sky_hazards
                   pond_life  outland_games  notice_board
                   open_world  roaming_events  trinket_field  sparkles
  scripts/ui/      ui_kit  hud_overlay  herbarium_map  settings_drawer
                   title_screen  dialogue_box  portrait  journal
  scripts/world/   world_root  greybox_root  diorama_builder  sketchable  landmark_beacon
                   dewdrop_node  grass_field  props_builder  weather_atmosphere
                   outlands_builder  farlands_builder  chunked_scatter  clear_mask
  tests/           smoke_test  checkpoint_b_test  game_test  outlands_test
                   wilds_test  friends_test  giant_test
                   play_test
```

## Verification

Godot 4.8-stable, Linux, 31 December 2026. Commands are in `CLAUDE.md`.

| Check | Exit | Result |
|---|---|---|
| Import | 0 | 0 error lines |
| Greybox scene, 120 frames | 0 | 0 error lines |
| Smoke test | 0 | 278 passed, 0 failed |
| Main scene, 180 frames | 0 | 0 error lines |
| Checkpoint B playthrough | 0 | 61 passed, 0 failed |
| Game playthrough: story, dangers, shop, ending, reload | 0 | 129 passed, 0 failed |
| Outer lands playthrough: every place, page, flag, boat, frog, choir, lifts | 0 | 112 passed, 0 failed |
| Far garden playthrough: camps, lookouts, chests, charms, wisps, events, Pip, map, pins, a 0.3.0 save | 0 | 142 passed, 0 failed |
| Friends playthrough: voices, gifts, hearts, streaks, ranks, outfits, a new day, reload | 0 | 67 passed, 0 failed |
| Mobile (Vulkan) and Compatibility (OpenGL) renderers | 0 | 0 shader errors, on a software GPU |
| Android debug export | 0 | signed arm64 APK, no permissions requested |

Version 0.1.0 started on a POCO X7 Pro and then closed within seconds, matching a Godot 4.8 audio bug that 0.1.1 works around. Version 0.1.1 runs there without closing. Versions 0.2.0 to 0.7.0 have not been reported from a phone yet, and frame rate and heat are still unmeasured. Settings can show the frame rate.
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
| Quality | blades: Low, Balanced, Lush | 1900, 4600, 8200 | per 480 mm square, grown around the camera only and thinned with distance |
| Quality | `NEAR`, `FAR` (`chunked_scatter.gd`) | 95, 190 | where plants start and stop thinning out |
| Quality | `LOWEST` (`frame_keeper.gd`) | 0.55 | how far the resolution may drop to hold the frame rate |
| Quality | shadow map | 1024, 2048, 4096 | |
| Quality | render scale | 0.75, 0.9, 1.0 | the first thing to lower on a slow phone |

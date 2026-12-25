# Insect Cartographer

A macro-scale exploration game for Godot 4.8-stable. You are a beetle with a map roll, charting seven places on a lawn by climbing, gliding and stringing silk.

Open this folder in Godot 4.8 and press Play, or run `godot --path .`.

| Action | Touch | Keyboard | Gamepad |
|---|---|---|---|
| Walk, climb | left thumb | WASD | left stick |
| Look | right thumb drag | mouse drag | right stick |
| Jump, hold to glide | double chevron | Space | A |
| Silk: tap to anchor, tap to string | silk button | F | R1 |
| Reel the last line, or cancel an anchor | loop arrow | R | L1 |
| Hang from a thread | down arrow, on walls and silk | C | B |
| Chart a landmark (hold) | pen | E | X |
| Map, pause | top right | M, Esc | Y, Start |

Thread is limited. Dew refills a quarter of the spool, and charting a landmark fills it.

## Files

```text
insect-cartographer/
  project.godot  export_presets.cfg  icon.svg  CLAUDE.md
  scenes/        main.tscn  test_greybox.tscn
  shaders/       beetle_shell  dewdrop  enamel_brass  foliage_translucent  grass_blade
                 parchment_map  silk_strand  sky_meadow  terrain_ground  water_meniscus
  scripts/core/    game_config  wind_system  save_manager  procedural_audio
  scripts/data/    landmark_data  surface_meta
  scripts/util/    math_noise  mesh_utils
  scripts/player/  input_router  bug_rig_ik  bug_controller  macro_camera
  scripts/silk/    silk_line  silk_manager
  scripts/ui/      ui_kit  hud_overlay  herbarium_map  settings_drawer
  scripts/world/   world_root  greybox_root  diorama_builder  landmark_beacon
                   dewdrop_node  grass_field  props_builder  weather_atmosphere
  tests/           smoke_test  checkpoint_b_test
```

## Verification

Godot 4.8-stable, Linux, 25 December 2026. Commands are in `CLAUDE.md`.

| Check | Exit | Result |
|---|---|---|
| Import | 0 | 0 error lines |
| Greybox scene, 120 frames | 0 | 0 error lines |
| Smoke test | 0 | 129 passed, 0 failed |
| Main scene, 180 frames | 0 | 0 error lines |
| Checkpoint B playthrough | 0 | 61 passed, 0 failed |
| Mobile (Vulkan) and Compatibility (OpenGL) renderers | 0 | 0 shader errors, on a software GPU |
| Android debug export | 0 | signed arm64 APK, no permissions requested |

Version 0.1.0 started on a POCO X7 Pro and then closed within seconds, matching a Godot 4.8 audio bug that 0.1.1 works around. Frame rate and heat on phones are still unmeasured.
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
| Physics | `PLAYER_WALK_SPEED` | 46 | about 11 body lengths a second |
| Physics | `JUMP_UP_IMPULSE`, `GRAVITY_ACCEL` | 76, 195 | jump height about 14.8 mm |
| Physics | `GLIDE_FALL_CAP`, `TERMINAL_FALL_SPEED` | 68, 160 | lower the first for a floatier glide |
| Physics | enamel `grip`, `slick` | 0.34, 0.30 | higher slick slides faster |
| Wind | mood `wind` (`weather_atmosphere.gd`) | 0.6 to 1.35 | drives grass, silk, glide and thread swing |
| Wind | `sway_amount` (`grass_field.gd`) | 2.4 blades, 0.7 clover, 1.3 flowers | bend at the tip, in mm |
| Silk | span | 14 to 150 | allowed line length in mm |
| Silk | cost | 12 + 0.18 per mm | 40 mm costs 19.2 of 100, 75% back on reel |
| Silk | `MAX_SILK_LINES` | 12 | the starter bridge is not counted |
| Quality | blades: Low, Balanced, Lush | 750, 1800, 3200 | |
| Quality | shadow map | 1024, 2048, 4096 | |
| Quality | render scale | 0.75, 0.9, 1.0 | the first thing to lower on a slow phone |

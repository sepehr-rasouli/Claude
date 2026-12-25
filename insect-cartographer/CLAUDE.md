# Insect Cartographer

Godot 4.8-stable, Android first. A beetle maps seven landmarks on a lawn. World units are millimetres.

## Checks

Run from this folder. All must pass before a commit.

```bash
godot --headless --path . --import
godot --headless --path . --quit-after 120 res://scenes/test_greybox.tscn > /tmp/ic_gb.log 2>&1
godot --headless --path . --script res://tests/smoke_test.gd
godot --headless --fixed-fps 60 --path . --script res://tests/checkpoint_b_test.gd
godot --headless --path . --quit-after 180 res://scenes/main.tscn > /tmp/ic_run.log 2>&1
grep -cE 'SCRIPT ERROR|^ERROR:|SHADER ERROR' /tmp/ic_gb.log /tmp/ic_run.log   # 0 and 0
```

Headless runs never compile shaders. After a shader change, also run the game with a real renderer, once with `--rendering-method mobile` and once with `--rendering-method gl_compatibility`.

## Layout

- `scripts/core`: autoloads `GameConfig`, `WindSystem`, `SaveManager`, `ProceduralAudio`.
- `scripts/world/world_root.gd`: terrain, actors, UI, pause, saving and settings shared by both scenes. `greybox_root.gd` (test scene) and `diorama_builder.gd` (main scene) only add scenery and beacons.
- `scripts/data/landmark_data.gd`: the only place landmark ids and coordinates live.
- `scripts/player`, `scripts/silk`, `scripts/ui`, `scripts/util`: as named.

## Rules

- Static types everywhere. `#` and `##` comments only. An inner class never extends its outer class.
- Raycasts: reuse one `PhysicsRayQueryParameters3D` and one `PhysicsIntersectRayResult3D`, call `intersect_ray_into()`. On a miss the result keeps its old values, so always check the returned bool.
- Triangles wind clockwise seen from outside. The Checkpoint B test measures this on every solid.
- Terrain mesh, collider and `sample_height()` use the same grid triangles (`p00, p10, p01, p10, p11, p01`). Place things with `sample_height()`.
- Shaders: `NORMAL` and `VIEW` are view-space in `fragment()`. Clamp the base of `pow()` above zero (Adreno returns NaN for zero). In grass, turn a world offset local with `transpose(m) * v / s2`, which needs uniform instance scale.
- `WindSystem.sample_wind_raw()` and `wind_at()` in `grass_blade.gdshader` are the same formula. Change both together.
- Looping `AudioStreamWAV`s need spare frames after `loop_end`: Godot 4.8 reads one frame too far, which crashes on Android and passes silently on desktop. `ProceduralAudio._wav()` adds them.
- No `GPUParticles3D`. Use pooled MultiMeshes.
- HUD buttons read raw touches in `HudOverlay._input()`. Godot GUI buttons only follow the first finger, so do not swap them in.
- `--script` tests are compiled before autoloads exist. Load project classes at run time with `load()`, never by class name.
- Tests set `SaveManager.save_path` to their own file first. Keep it that way so they never touch a real save.

## Android

```bash
godot --headless --path . --export-debug Android build/insect-cartographer.apk
$ANDROID_HOME/build-tools/36.1.0/aapt2 dump permissions build/insect-cartographer.apk
```

The build must request no permissions. The export needs the 4.8 templates, and the Java and Android SDK paths in Godot's editor settings.

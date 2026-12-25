# Building Tehran Drive

Everything below was run on Ubuntu Linux, x86-64, on 24 December 2026.

## Tools and versions

| Tool | Version | Note |
|---|---|---|
| Godot | 4.7.2-stable (`ed1daf0bf`), standard build | Checksum verified against the published SHA-512 |
| Godot export templates | 4.7.2.stable | |
| JDK | 21 | |
| Android SDK | platform 36, build-tools 36.0.0, platform-tools | |
| Python | 3 with the packages in `pipeline/requirements.txt` | Only for rebuilding the map or assets |
| osmium-tool | any 1.x | Only for a new OSM import |

**Why Godot.** Unity could not be downloaded from the build machine and needs a licence. Godot is free, has a Vulkan mobile renderer and Jolt physics, and builds without an account. The cost is less headroom than Unity or Unreal for reflections and lighting on phones.

## Make the APK

1. Install the tools and templates, and set the Java and Android SDK paths in Godot's editor settings.
2. Create a debug key outside the repository and point Godot's editor settings at it:
   `keytool -genkeypair -keystore ~/debug.keystore -alias androiddebugkey -storepass android -keypass android -dname "CN=Android Debug,O=Android,C=US" -keyalg RSA -validity 10000`
3. From `game/`:
   ```
   godot --headless --path . --import
   godot --headless --path . --export-debug Android ../build/tehran-drive-debug.apk
   ```
4. Install with `adb install -r build/tehran-drive-debug.apk`.

The baked world is in the repository, so the map pipeline is not needed for this. Keystores and APKs are git-ignored. A store release needs its own release key, which must never be committed.

The second preset, *Android emulator x86_64*, starts with `--headless` because the software emulator here could not show a picture. Remove that argument for an emulator with a GPU.

## Rebuild the map

From `pipeline/`:

```
python3 fetch_overture.py && python3 fetch_osm.py && python3 fetch_dem.py   # only to refresh raw data
python3 make_textures.py && python3 make_art.py && python3 make_tower.py && python3 make_vehicles.py
python3 make_props.py && python3 make_audio.py
python3 build_world.py          # 1.5 to 3 minutes, writes game/data and docs/coverage.json
python3 coverage_map.py
../game/tools/bake.sh           # converts game/data to game/world, fails on any error
```

Roads keep their OSM way IDs. Manual fixes go in `corrections.json`, which is applied after each import and never overwritten.

## Tests

From `game/`:

```
tools/check.sh                                              # format and syntax
godot --headless --path . --fixed-fps 120 -s tests/physics_test.gd
godot --headless --path . -s tests/nav_test.gd
tests/drive.sh 400 --loop=1 --loop=2 --loop=3 --loop=4      # the regression drives, 1 to 7
godot --headless --path . -s tests/probe.gd -- --box=-700,900  # solid objects inside lanes, by easting
tests/drive.sh 200 "--loop=1 --traffic=1"
TEST=tests/system_test.gd tests/drive.sh 60 --part=input --part=stream --part=levels --part=overlap
KEEP= TEST=tests/system_test.gd tests/drive.sh 60 --part=save
TEST=tests/traffic_test.gd tests/drive.sh 280 "--at=431,20 --min=10"
```

## Keyboard and controller

W/S or arrow keys for pedals, A/D to steer, H for horn. A connected controller uses the left stick and triggers, with the right stick for looking around.

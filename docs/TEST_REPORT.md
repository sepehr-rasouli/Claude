# Test report, version 0.2.0 (25 December 2026)

**No physical phone was available. Nothing here is a phone result.** "Computer" means the same scripts run on a Linux machine. "Emulator" means Android 11 (API 30, x86-64) emulated in software, without a GPU.

## Acceptance checks

| Check | Result | Where |
|---|---|---|
| ARM64 test APK builds, signature valid (v2, v3) | Pass | Computer |
| Install and start | Pass for **version 0.1.0**, x86-64 build, drawing switched off. **Not repeated for 0.2.0**; the same goes for every emulator row below | Emulator |
| Picture on Android | **Not shown.** With drawing on, the emulator logged a Vulkan present error and no frame was ever seen | Emulator |
| Offline | APK has no internet permission; the game loaded with airplane mode on | Emulator |
| Loop 1, Azadi Square, with traffic | Pass, 5.76 km | Computer |
| Loop 2, north of the square, with traffic, hatchback | Pass, 7.20 km | Computer |
| Loop 3, west and south, no traffic | Pass, 8.21 km | Computer |
| Loop 4, Azadi Square to Enghelab Square and the university gate, with traffic, SUV | Pass, 5.01 km | Computer |
| Loop 5, university gate back to Azadi Square, with traffic | Pass, 6.42 km | Computer |
| Loop 6, streets around Enghelab Square, with traffic | Pass, 9.98 km | Computer |
| Loop 7, Yadegar, southern streets, Enghelab Square, with traffic | Pass, 8.40 km | Computer |
| A traffic car forced inside the player's car, 12 times | Pass, car rises 0.11 m at most | Computer |
| Every lane checked for solid objects | Two signals and two parked cars stood in lanes; moved, and a second scan is clear of them. **Still open:** a wall is tight against the lane in the underpass near (837, −100) and (837, −160) | Computer |
| Traffic soak at Tohid | **Fail** against our own limit, see below | Computer |
| Missed turn recalculates the route | Pass | Computer |
| Traffic takes only permitted exits; levels stay separate | Pass, 0 illegal turns | Computer |
| Repeated chunk crossing | Pass, up to 106 per drive, never without ground | Computer |
| Park, close, reopen: place, heading, time, weather, car, destination, settings | Pass | Computer |
| Save restored after a cold start, and autosave | Pass (car, date, weather, destination, settings; place snaps to the lane, 3 m off) | Emulator |
| Save when sent to the background | Pass the first time after a start | Emulator |
| **Return from background** | **Not proven.** Android reported the app as not responding. An empty Godot app also failed to resume in this no-display setup, so the cause is unclear. Test this first on a phone | Emulator |
| Touch: steer and pedal together, focus loss, left-handed layout | Pass with simulated touches | Computer |
| Touch on Android, tilt, controller, haptics, sound output | **Untested** | |
| Persian search and text shaping | Works; **no Persian reader has reviewed it** | Computer |
| Three views compared with authorised photographs | **Not done.** Wikimedia Commons was blocked on the build machine | |

## Vehicle handling (computer, 120 Hz physics)

| Car | 0–100 km/h | 100–0 km/h | Lateral grip |
|---|---|---|---|
| Small sedan | 15.5 s | 47.6 m | 0.78 g |
| Hatchback | 10.7 s | 42.0 m | 0.87 g |
| Medium sedan | 11.8 s | 44.6 m | 0.85 g |
| Large sedan | 11.2 s | 45.1 m | 0.84 g |
| SUV | 12.2 s | 46.1 m | 0.82 g |

Cars stay put on a hill with the handbrake on (under 2 mm of creep). Values are tuned to a class of car, not measured from a real one.

## Traffic soak (computer)

| Run | Vehicles seen | Mean speed | Illegal turns | Overlapping pairs | Longest wait |
|---|---|---|---|---|---|
| 10 min, Enghelab Square, 08:00 | 283 | 26 km/h | 0 | 3, worst 0.7 m | 572 s, behind the test car, which was parked in a live lane |
| 10 min, Azadi Street at Yadegar, 13:00 | 161 | 28 km/h | 0 | 1, worst 1.9 m | 37 s |
| 10 min, Tohid junction, 18:00 | 324 | 25 km/h | 0 | **13, worst 1.8 m: 4 %, above our 3 % limit** | 39 s |

At Tohid, carriageways that run side by side are mapped closer together than the widths we estimate, so cars in neighbouring lanes can brush through each other.

## Navigation and levels (computer)
- 303.2 of 307.2 directed kilometres are mutually reachable by guidance.
- 61,940 lane points over the whole map checked against drivable ground: 13 did not match. 8 are near (130, −66) by Azadi Square, 2 near (1964, 167) and 3 around (3660, 330).

## Faults these tests found, now fixed
- A leftover limit from the smaller map put the car back every moment beyond 4 km east of the tower, so Enghelab Square could not be reached.
- Traffic and pedestrians could disappear in the same area.
- The northern and southern border had no barrier in the eastern half.
- Guidance found no route when the destination was further along the same street.
- A traffic car overlapping the player could flip the player's car.

## Performance (computer, not a phone)

| Measure | Value |
|---|---|
| Load time, no drawing | 0.8–1.1 s on the computer |
| Draw calls, Medium preset | about 170–510 |
| Triangles, Medium preset | about 0.5–1.3 million |
| Loaded map chunks | 27 at most |
| Longest chunk attach | 35 ms |
| APK size | 265 MB (0.1.0: 122 MB) |

Frame rate, memory, heat and battery on a phone are unknown. The 30 fps target is a design goal, not a result. A 20-minute drive has not been profiled on any device.

## Screenshots and clip
Everything in `docs/media` is the unmodified game drawn by a software renderer on a computer, not a phone. In the clip a scripted driver steers the car, and it was recorded frame by frame, so its smoothness says nothing about speed.

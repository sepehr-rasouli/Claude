# Test report, version 0.1.0 (24 December 2026)

**No physical phone was available. Nothing here is a phone result.** "Computer" means the same scripts run on a Linux machine. "Emulator" means Android 11 (API 30, x86-64) emulated in software, without a GPU.

## Acceptance checks

| Check | Result | Where |
|---|---|---|
| ARM64 test APK builds, signature valid (v2, v3) | Pass | Computer |
| Install and start | Pass for an x86-64 build of the same code, with drawing switched off | Emulator |
| Picture on Android | **Not shown.** With drawing on, the emulator logged a Vulkan present error and no frame was ever seen | Emulator |
| Offline | APK has no internet permission; the game loaded with airplane mode on | Emulator |
| Loop 1, with traffic | Pass, 7.67 km | Computer |
| Loop 2, with traffic, hatchback | Pass, 7.35 km | Computer |
| Loop 3, small sedan, no traffic | Pass, 8.36 km, including one reversing manoeuvre | Computer |
| Missed turn recalculates the route | Pass | Computer |
| Traffic takes only permitted exits; levels stay separate | Pass, 0 illegal turns | Computer |
| Repeated chunk crossing | Pass, up to 100 per drive, never without ground | Computer |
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
| 20 min, Azadi Street | 941 | 39 km/h | 0 | 13, worst 1.8 m | 3 s |
| 10 min, three places | 349–472 | 31–39 km/h | 0 | 6–7, worst 2.3 m | 11 s |

## Navigation and levels (computer)
- 90.8 of 94.2 directed kilometres are mutually reachable by guidance.
- 18,961 lane points checked against drivable ground: 8 did not match, all near (130, −66) by the square.

## Performance (computer, not a phone)

| Measure | Value |
|---|---|
| Load time, no drawing | 0.7–0.8 s on the computer, about 90 s on the software emulator |
| Draw calls, Medium preset | about 170–510 |
| Triangles, Medium preset | about 0.5–1.3 million |
| Loaded map chunks | 27 at most |
| Longest chunk attach | 27–52 ms |
| APK size | 122 MB |

Frame rate, memory, heat and battery on a phone are unknown. The 30 fps target is a design goal, not a result. A 20-minute drive has not been profiled on any device.

## Screenshots and clip
Everything in `docs/media` is the unmodified game drawn by a software renderer on a computer, not a phone. In the clip a scripted driver steers the car, and it was recorded frame by frame, so its smoothness says nothing about speed.

# Tehran Drive | تهران‌گردی

A free-roam driving game for Android, built on real map data. Version 0.1.0 covers Azadi Square, the Azadi Tower and the streets around Azadi Street: 2.2 × 1.3 km with 70 km of drivable carriageway.

![Azadi Street at sunset](docs/media/sunset.jpg)

*Real gameplay, drawn on a computer, not a phone. [Clip](docs/media/gameplay.mp4) · [Coverage map](docs/coverage-map.png)*

**Status:** early test version. It has never run on a physical phone.

## Play it

Install `tehran-drive-debug.apk` on an ARM64 phone with Android 7 or later and Vulkan. It is a test build signed with a debug key. It asks for no network permission and runs offline.

- **Steer** with the wheel on the left, **pedals** on the right. Settings offer buttons, tilt, a left-handed layout and sensitivity.
- **Top row:** camera, lights, indicators, wipers, window, radio, reset, map, menu.
- **Map:** tap to set a destination, or search in Persian or English.
- Drag anywhere empty to look around.
- **Reset** puts the car back on the nearest street.

## What is in it

- Real street layout, one-way rules, turn restrictions, underpasses and gradients around the square
- Five original, unbranded cars with their own handling, a cockpit with working gauges and mirror, manual or automatic gearbox
- Traffic that follows lanes, signals and priorities: taxis, buses, vans, motorcycles
- Guidance that respects one-way streets and recalculates after a missed turn
- Day and night by real sun position, haze, rain, snow and four seasons
- Five graphics presets and automatic resolution scaling
- Your car, place, time, weather, destination and settings are saved

## Documents

| | |
|---|---|
| [Build instructions](docs/BUILD.md) | Tools, versions, map import, tests |
| [Test report](docs/TEST_REPORT.md) | What was tested, how, and what was not |
| [Accuracy](docs/ACCURACY.md) | What is from source, estimated or invented |
| [Source register](docs/SOURCES.md) | Data, licences, attribution |
| [Known issues](docs/KNOWN_ISSUES.md) | Limits of this version |
| [Roadmap](docs/ROADMAP.md) | What comes next |

Map data © OpenStreetMap contributors, available under the [Open Database License](https://www.openstreetmap.org/copyright). See the source register for the rest.

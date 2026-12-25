# Roadmap

Each step ends with a playable build, a new coverage map and the regression drives passing.

1. **Prove it on phones.** Run the benchmark drive on one mid-range phone, fix what it shows, and set the presets from real numbers. Still open. Every step below adds risk until it is done.
2. **Check the square against photographs.** Correct the Azadi Tower's arches, ribs and tile pattern and the plaza layout. Have a Persian reader review signs and interface text.
3. **Azadi and Enghelab Streets to Enghelab Square. Built in 0.2.0,** apart from bus lanes the map does not tag, fast buses calling at the platforms, and the university campus behind the gate.
4. **North-west: Jenah, Hemmat and Milad Tower.** Interchanges with full grade separation, tunnels, stronger gradients.
5. **Valiasr Street and Tajrish.** Plane-tree avenue, joob channels with running water, steep side streets, Alborz foreground.
6. **City life.** Taxi trips, parking challenges, landmark discovery, people crossing and boarding, fuel stations, garages and repair.
7. **Depth.** Saved garages, vehicle customisation, on-foot mode, wider choice of vehicles, controller remapping, store release with its own signing key.

Later districts follow the same pipeline: change the area in `pipeline/config.py`, import, correct by OSM ID, bake.

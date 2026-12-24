# Known issues and limits, version 0.1.0

**Not proven**
- Never run on a physical phone. Frame rate, heat, memory, battery, touch feel, tilt steering and controller support are untested on real hardware.
- Rendering was only checked with a software renderer. Phone GPUs may show differences.
- The tower and square have not been compared with photographs.
- Persian text has not been reviewed by a Persian reader.

**Map**
- The playable area is 2.2 × 1.3 km, not Tehran. Streets end at its border: a notice appears about 130 m ahead and the car is brought back in on the nearest inbound street or, when a route is set, on the one the route uses.
- 3.4 of 94.2 directed kilometres, mainly bus-terminal bays, cannot be reached by route guidance.
- Widths, underpass depths, most heights and all facades are estimates (see `ACCURACY.md`).
- Side and rear walls of buildings are plain brick. Close up, facades repeat.
- BRT station buildings and the metro entrances are missing.

**Driving and traffic**
- In a 10-minute soak, 6 to 7 pairs of vehicles out of about 350 to 470 briefly overlapped, mostly while merging.
- Traffic cars do not crash, dent or react to being hit; they stop. The player's car has a damage value that affects driving, but no visible dents.
- Pedestrians walk on pavements. They do not cross the road, and cars pass through them.
- Traffic drivers differ in pace, gap and lane use. They do not overtake on the opposite side, double-park or argue over space.

**From the brief, not built yet**
- Taxi and delivery jobs, parking challenges, landmark rewards, garages, on-foot mode, customisation, fuel stations, replay.
- Tabiat Bridge, Milad Tower and every district outside the area.
- Real reflections of the street on cars and wet roads: reflections show the sky only. No volumetric fog and no moving water in the joob channels.
- Side mirrors are plain; only the centre mirror shows a live view (Medium quality and above).
- Tilt steering, controller and haptics exist but are untested.

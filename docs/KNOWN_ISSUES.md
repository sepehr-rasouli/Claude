# Known issues and limits, version 0.2.0

**Not proven**
- Never run on a physical phone. Frame rate, heat, memory, battery, touch feel, tilt steering and controller support are untested on real hardware.
- Returning from the background is unproven: a software-emulated Android reported the app as not responding. The game saves every 10 seconds, so little is lost if Android closes it.
- Rendering was only checked with a software renderer. Phone GPUs may show differences.
- The Azadi Tower, both squares and the university gate have not been compared with photographs.
- Persian text, including the lines of poetry on the tile bands, has not been reviewed by a Persian reader.

**Map**
- The playable area is a strip of 6.1 × 1.3 km, not Tehran. Streets end at its border: a notice appears about 130 m ahead and the car is brought back in on the nearest inbound street or, when a route is set, on the one the route uses.
- 4.0 of 307.2 directed kilometres, mainly bus-terminal bays, cannot be reached by route guidance.
- Widths, underpass depths, most heights and all facades are estimates (see `ACCURACY.md`).
- Most of the bus lane on Azadi Street is not tagged in the map, so the median is paved there and no buses call at the platforms.
- Metro entrances cannot be entered. The stairs are only painted dark.
- The university campus behind the gate is mostly open ground with a few buildings.
- Footbridges can be driven under but not walked on. Their stairs and railings have no collision.
- Side and rear walls still repeat, although walls facing open space now have windows.

**Driving and traffic**
- In soak tests about 1 pair per 100 vehicles briefly overlapped, mostly while merging. At Tohid it was 4 per 100, because neighbouring carriageways are drawn too wide for their mapped spacing.
- One lane's guide line dips about 0.8 m under the road for a few metres near (130, −66), so a traffic car may look sunken there. Two other places are off by up to about 0.5 m.
- In the underpass near (837, −100) and (837, −160) a side wall comes into the edge of the lane. A wide car may scrape it.
- Traffic does not drive around a car that is parked in its lane; it queues behind it.
- Traffic cars do not crash, dent or react to being hit; they stop. The player's car has a damage value that affects driving, but no visible dents.
- Pedestrians walk on pavements. They do not cross the road, and cars pass through them.
- Traffic drivers differ in pace, gap and lane use. They do not overtake on the opposite side, double-park or argue over space.

**From the brief, not built yet**
- Taxi and delivery jobs, parking challenges, landmark rewards, garages, on-foot mode, customisation, fuel stations, replay.
- Tabiat Bridge, Milad Tower and every district outside the area.
- Real reflections of the street on cars and wet roads: reflections show the sky only. No volumetric fog and no moving water in the joob channels.
- Side mirrors are plain; only the centre mirror shows a live view (Medium quality and above).
- Tilt steering, controller and haptics exist but are untested.

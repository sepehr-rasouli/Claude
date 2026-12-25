# What is verified, estimated or invented

| Element | Status | Basis |
|---|---|---|
| Road centrelines, one-way directions, names, 58 turn restrictions | From source | OpenStreetMap, 21 Dec 2026. Not checked on site |
| Which roads cross at different levels | From source | OSM `layer`, `bridge`, `tunnel` tags |
| Lane counts | Tagged on 57.1 km, estimated on 159.2 km | OSM `lanes`, otherwise by road class |
| Road widths, kerbs, pavements, joob channels | Estimated | Road class and lane count |
| Underpass depths and ramps | Estimated | Headroom and gradient limits, not survey |
| Terrain | From source, coarse | 30 m grid; small slopes and steps are lost |
| Building footprints | From source | OSM and machine-detected Microsoft footprints |
| Building heights | 169 tagged, 8,222 estimated | Class, area and distance to main roads |
| Facades, colours, shops, roof objects | Invented | Generated in the manner of the district |
| Azadi Tower overall height and footprint | From source | 45 m published; 42.2 × 69.9 m from OSM |
| Azadi Tower arches, ribs, openings, tile pattern | Estimated | Hand-modelled from general knowledge of the monument; no drawings or photographs were available |
| Plaza paths and lawns | Outline from source, detail estimated | OSM |
| Traffic signals | Position from source, timing invented | OSM; 15 junctions |
| Fast-bus platforms, metro entrances | Position and name from source, building form estimated | OSM. Where a mapped point falls on a road or building, the structure is moved to the nearest free pavement or median. Three metro stations have no mapped entrance and get one near the station point |
| Dedicated bus lanes on Azadi Street | Missing where the map does not tag them | OSM; the median is shown paved instead |
| Dome in Enghelab Square | Footprint, 6 m height, dome shape and blue colour from source; tile pattern, drum, doors and planting estimated | OSM; 4 m dome from Hamshahri |
| Enghelab Square, everything else | Roads from source, paving and planting invented. Temporary statues and displays are left out on purpose | OSM |
| University of Tehran main gate | Position from source; height about 7.5 m from one weak source; number, curve and spacing of the concrete leaves estimated | OSM, AroundUs |
| Footbridges | Line from source; deck height, stairs, piers and tile bands estimated | OSM |
| Mosque domes and minarets | Building from source; dome and minarets invented in a common Iranian form | OSM |
| Walls and fences (1.3 km) | Line from source, height and brick pattern estimated | OSM |
| Tiled fountains, benches, planters, book stalls, carts, posters, murals, tile bands | Invented and placed by rule; a few benches, baskets and fountains at mapped positions | Persian ornament in general, not records of what stands there |
| Trees, poles, lamps, parked cars | Mostly invented positions | Placement rules; mapped trees used where present |
| Vehicle performance | Tuned to a class, not a model | See `TEST_REPORT.md` |
| Sun position, seasons | Calculated for 35.70° N, 51.34° E | Astronomical formula |

**Persian text** is shaped and ordered correctly by the engine and the texture generator, but no Persian reader has reviewed it yet.

## Map corrections
`pipeline/corrections.json` holds manual overrides keyed by OSM way ID. They are applied after every import, so refreshed data does not erase them. It is empty today.

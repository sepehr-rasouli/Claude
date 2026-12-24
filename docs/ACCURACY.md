# What is verified, estimated or invented

| Element | Status | Basis |
|---|---|---|
| Road centrelines, one-way directions, names, 15 turn restrictions | From source | OpenStreetMap, 21 Dec 2026. Not checked on site |
| Which roads cross at different levels | From source | OSM `layer`, `bridge`, `tunnel` tags |
| Lane counts | Tagged on 22.5 km, estimated on 47.8 km | OSM `lanes`, otherwise by road class |
| Road widths, kerbs, pavements, joob channels | Estimated | Road class and lane count |
| Underpass depths and ramps | Estimated | Headroom and gradient limits, not survey |
| Terrain | From source, coarse | 30 m grid; small slopes and steps are lost |
| Building footprints | From source | OSM and machine-detected Microsoft footprints |
| Building heights | 29 tagged, 1,942 estimated | Class, area and distance to main roads |
| Facades, colours, shops, roof objects | Invented | Generated in the manner of the district |
| Azadi Tower overall height and footprint | From source | 45 m published; 42.2 × 69.9 m from OSM |
| Azadi Tower arches, ribs, openings, tile pattern | Estimated | Hand-modelled from general knowledge of the monument; no drawings or photographs were available |
| Plaza paths and lawns | Outline from source, detail estimated | OSM |
| Traffic signals | Position from source, timing invented | OSM; one cluster in the area |
| BRT stations and lanes | Lanes where tagged, station buildings missing | OSM |
| Trees, poles, lamps, parked cars | Mostly invented positions | Placement rules; mapped trees used where present |
| Vehicle performance | Tuned to a class, not a model | See `TEST_REPORT.md` |
| Sun position, seasons | Calculated for 35.70° N, 51.34° E | Astronomical formula |

**Persian text** is shaped and ordered correctly by the engine and the texture generator, but no Persian reader has reviewed it yet.

## Map corrections
`pipeline/corrections.json` holds manual overrides keyed by OSM way ID. They are applied after every import, so refreshed data does not erase them. It is empty today.

"""Shared settings for the Tehran Drive map pipeline."""
import math, os
HERE = os.path.dirname(os.path.abspath(__file__))
RAW = os.path.join(HERE, "raw")                # dated source extracts (committed: small)
OUT = os.path.join(HERE, "..", "game", "data") # processed game data
# Azadi Tower. The local metric frame is centred here: 1 unit = 1 m,
# Godot x = east, y = up, z = south.
LAT0, LON0 = 35.69970, 51.33800
# Extract window (W, S, E, N)
BBOX = (51.3180, 35.6880, 51.3700, 35.7120)
OVERTURE_RELEASE = "2026-12-16.0"
OVERTURE = "https://overturemaps-us-west-2.s3.us-west-2.amazonaws.com"
PLANET = "https://osm-pds.s3.amazonaws.com/2026/planet-261221.osm.pbf"
PLANET_DATE = "2026-12-21"

_a, _f = 6378137.0, 1 / 298.257223563
_e2 = _f * (2 - _f)
_s = math.sin(math.radians(LAT0))
_N = _a / math.sqrt(1 - _e2 * _s * _s)
_M = _a * (1 - _e2) / (1 - _e2 * _s * _s) ** 1.5
KX = math.radians(1) * _N * math.cos(math.radians(LAT0))
KY = math.radians(1) * _M
def to_local(lon, lat):
    """lon/lat -> metres east, north (ellipsoidal local tangent; <3 cm error within 3 km)."""
    return (lon - LON0) * KX * (1 - ((lat - LAT0) * 0.017453292519943295) * math.tan(math.radians(LAT0))), (lat - LAT0) * KY
def to_lonlat(x, y):
    lat = LAT0 + y / KY
    return LON0 + x / (KX * (1 - ((lat - LAT0) * 0.017453292519943295) * math.tan(math.radians(LAT0)))), lat

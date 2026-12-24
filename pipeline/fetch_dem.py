"""Copernicus GLO-30 elevation -> raw/dem_near.npy (city) and raw/dem_far.npy (Alborz skyline)."""
import json, numpy as np, rasterio
from rasterio.merge import merge
from config import *
B = "https://copernicus-dem-30m.s3.amazonaws.com/Copernicus_DSM_COG_10_N{:02d}_00_E{:03d}_00_DEM/Copernicus_DSM_COG_10_N{:02d}_00_E{:03d}_00_DEM.tif"
def grab(w, s, e, n, step):
    src = [rasterio.open("/vsicurl/" + B.format(la, lo, la, lo)) for la in range(int(s), int(n) + 1) for lo in range(int(w), int(e) + 1)]
    a, t = merge(src, bounds=(w, s, e, n), res=step / 3600)
    return a[0].astype("float32"), [t.c, t.f, t.a, t.e]
near, tn = grab(51.29, 35.66, 51.40, 35.74, 1); far, tf = grab(50.95, 35.45, 51.95, 36.12, 6)
np.savez_compressed(f"{RAW}/dem.npz", near=near, near_t=tn, far=far, far_t=tf)
print(near.shape, near.min(), near.max(), far.shape, far.max())

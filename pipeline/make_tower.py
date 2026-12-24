"""Azadi Tower, modelled by hand as explicit lofts (1 unit = 1 m, z=0 is the plaza deck).

Verified: 45 m height (published), 42.2 m (E-W) x 69.9 m (N-S) footprint and position (OSM).
Estimated from general knowledge of the building: waist height, arch crowns, rib spacing, slot layout.
The structure is four mirrored corner legs. At height z each leg occupies [a(z),D(z)] x [A(z),W(z)]:
W/D = outer silhouette half-width/half-depth, A = main (east-west) arch, a = minor (north-south) arch."""
import numpy as np, sys
from meshlib import *; from config import *
Hh = 45.0; W0, D0 = 33.4, 20.0; W1, D1 = 13.2, 8.2; Zw = 27.0
def ease(z, k): return np.clip(1 - z / Zw, 0, 1) ** k
def W(z): return W1 + (W0 - W1) * ease(z, 2.35) + .035 * np.clip(z - 30, 0, None) ** 1.35 * .6
def D(z): return D1 + (D0 - D1) * ease(z, 2.1) + .02 * np.clip(z - 30, 0, None)
MC, SC = 21.0, 13.0                                   # crowns of the main and minor arches
def A(z): return 11.6 * np.sqrt(np.clip(1 - (np.clip(z, 0, None) / MC) ** 2.3, 0, 1)) + 1.6 * ease(z, 5)      # catenary-like Sasanian vault
def a(z): return 6.4 * np.sqrt(np.clip(1 - (np.clip(z, 0, None) / SC) ** 2.2, 0, 1)) + 1.0 * ease(z, 5)
PC = 33.5                                              # tip of the pointed (Islamic) arch
def Pt(z): return np.where(z < 17, 11.6, 11.6 * np.clip((PC - z) / (PC - 17), 0, 1) ** .62) * (z < PC)
def tower():
    m = Mesh(); tq = Mesh()
    z = np.unique(np.concatenate([np.linspace(0, 12, 20), np.linspace(12, 34, 48), np.linspace(34, 41.6, 10), [MC - .02, MC, MC + .02, SC, PC]]))
    uv = lambda P, u: np.stack([P[..., u] / 4, P[..., 2] / 4], -1)
    for sx in (1, -1):
        for sy in (1, -1):
            # --- front face: outside the pointed arch, with sweeping ribs that follow the taper
            t = np.linspace(0, 1, 65); zz, tt = np.meshgrid(z, t, indexing="ij")
            inn, ou = np.maximum(A(zz), Pt(zz)), W(zz); y = inn + (ou - inn) * tt
            fade = np.clip((40.5 - zz) / 5, 0, 1) * np.clip(zz / 1.5, .0, 1); s = (tt * 8) % 1; rib = np.clip(1.25 - np.abs(s - .5) * 3.2, 0, 1) * .62 * fade * np.clip((ou - inn) / 9, .25, 1)
            P = np.stack([sx * (D(zz) + rib), sy * y, zz], -1); sh = .74 + .26 * np.clip(rib / .3, 0, 1); C = np.stack([sh, sh, sh, np.ones_like(sh)], -1); m.grid(P, uv(P, 1), col=C, out=(sx, 0, .1))
            # --- recessed ribbed fan vault between the round lower arch and the pointed upper arch
            k = z[(z >= 0) & (z <= PC)]; t = np.linspace(0, 1, 49); zz, tt = np.meshgrid(k, t, indexing="ij"); lo, hi = A(zz), np.maximum(Pt(zz), A(zz)); y = lo + (hi - lo) * tt
            up = np.clip((zz - 9) / (PC - 9), 0, 1); s = (y * .72 + zz * .42) % 1; s2 = (y * .72 - zz * .42) % 1; net = np.maximum(np.clip(1 - np.abs(s - .5) * 7, 0, 1), np.clip(1 - np.abs(s2 - .5) * 7, 0, 1))
            dep = -(.5 + 2.7 * np.sin(np.pi * np.clip(up * .95 + .05, 0, 1)) * (1 - tt * .75)) * (hi - lo > .02); P = np.stack([sx * (D(zz) + dep + net * .32), sy * y, zz], -1); sh = .52 + .42 * net
            tint = np.stack([sh * (.62 + .38 * net), sh * (.86 + .1 * net), sh * (.92 + .04 * net), np.ones_like(sh)], -1); m.grid(P, uv(P, 1), col=tint, out=(sx, 0, 0))
            # reveal of the pointed arch
            R = np.stack([np.stack([sx * D(k), sy * np.maximum(Pt(k), A(k)), k], -1), np.stack([sx * (D(k) - .9), sy * np.maximum(Pt(k), A(k)), k], -1)], 1); m.grid(R, np.stack([np.tile([0, .2], (len(k), 1)), np.repeat(k[:, None] / 4, 2, 1)], -1), col=(.8, .8, .8, 1), out=(0, -sy, 0))
            # --- side (north/south) face
            t = np.linspace(0, 1, 41); zz, tt = np.meshgrid(z, t, indexing="ij"); inn, ou = a(zz), D(zz); x = inn + (ou - inn) * tt; s = (tt * 5) % 1
            fade = np.clip((40.5 - zz) / 5, 0, 1) * np.clip(zz / 1.5, 0, 1); rib = np.clip(1.25 - np.abs(s - .5) * 3.2, 0, 1) * .55 * fade; P = np.stack([sx * x, sy * (W(zz) + rib), zz], -1); sh = .74 + .26 * np.clip(rib / .3, 0, 1)
            m.grid(P, uv(P, 0), col=np.stack([sh, sh, sh, np.ones_like(sh)], -1), out=(0, sy, .1))
            # --- soffits
            k = np.linspace(0, 1, 60); kz = MC * np.sin(k * np.pi / 2); t = np.linspace(0, 1, 40); zz, tt = np.meshgrid(kz, t, indexing="ij"); lo = np.where(zz < SC, a(zz), 0); x = lo + (D(zz) - .5 - lo) * tt; cof = np.clip(1 - np.abs(((x * .5) % 1) - .5) * 8, 0, 1) * .22
            P = np.stack([sx * x, sy * np.maximum(A(zz) - cof, 0), zz], -1); sh = np.clip(.42 + .4 * tt ** 1.5 + cof, 0, 1) * (1 - .25 * zz / MC); m.grid(P, uv(P, 0), col=np.stack([sh, sh * .99, sh * .97, np.ones_like(sh)], -1), out=(0, -sy, -.3))
            kz = SC * np.sin(k * np.pi / 2); zz, tt = np.meshgrid(kz, t, indexing="ij"); y = A(zz) + (W(zz) - A(zz)) * tt; P = np.stack([sx * a(zz), sy * y, zz], -1); sh = .45 + .4 * tt ** 1.5; m.grid(P, uv(P, 1), col=np.stack([sh, sh * .99, sh * .97, np.ones_like(sh)], -1), out=(-sx, 0, -.3))
    # --- crown: stepped cornice and merlons
    for z0, z1, g in ((41.4, 42.1, .55), (42.1, 43.3, .15), (43.3, 43.8, .6)): m.box((0, 0, (z0 + z1) / 2), (D(41.5) + g, W(41.5) + g, (z1 - z0) / 2), uvs=4)
    for i in range(-8, 9):
        for sx in (1, -1): m.box((sx * (D(41.5) + .1), i * W(41.5) / 8.2, 44.4), (.45, .52, .6), uvs=4)
    for i in range(-5, 6):
        for sy in (1, -1): m.box((i * D(41.5) / 5.2, sy * (W(41.5) + .1), 44.4), (.52, .45, .6), uvs=4)
    # --- tall window slots with turquoise reveals
    for sx in (1, -1):
        for y in (-9, -6, -3, 0, 3, 6, 9):
            h = 2.3 if abs(y) > 7 else 2.9; x = sx * (D(38) + .5)
            tq.box((x, y, 37.6), (.32, .72, h), uvs=2, col=(.10, .46, .50, 1)); tq.box((x + sx * .1, y, 37.6), (.32, .42, h - .3), uvs=2, col=(.03, .05, .06, .4))
        for q in range(26): tq.box((sx * (D(41) + .42), -12.2 + q * .976, 41.05), (.12, .3, .2), uvs=2, col=(.10, .48, .52, 1))
    for sy in (1, -1):
        for x in (-5, -2.5, 0, 2.5, 5): tq.box((x, sy * (W(38) + .45), 37.6), (.62, .3, 2.5), uvs=2, col=(.10, .46, .50, 1)); tq.box((x, sy * (W(38) + .55), 37.6), (.36, .3, 2.2), uvs=2, col=(.03, .05, .06, .4))
    # --- stepped marble podium
    for i, (g, zt) in enumerate(((3.2, -.02), (2.2, .22), (1.2, .46))):
        for sx in (1, -1):
            for sy in (1, -1): m.box((sx * (D0 + a(0.)) / 2, sy * (W0 + A(0.)) / 2, zt - .15), ((D0 - a(0.)) / 2 + g, (W0 - A(0.)) / 2 + g, .17), uvs=4, col=(.92, .92, .92, 1))
    return m, tq
if __name__ == "__main__":
    m, t = tower(); save(OUT + "/tower.bin", {"marble": m.arrays(), "tile": t.arrays()}); print("tower tris", sum(len(i) for i in m.I + t.I))

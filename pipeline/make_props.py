"""Original street-furniture and vegetation meshes. uv2.x: 0 solid colour, 1 leaf card, 2 lamp glow, 3 glass, 4 metal, 5 sign face, 6 signal red,7 amber,8 green, 9 water/plastic."""
import numpy as np
from meshlib import *; from config import *
r = np.random.default_rng(9)
STEEL = (.42, .43, .44, 1); DARK = (.10, .10, .11, 1); CONC = (.62, .61, .58, 1)
def tree(kind):
    m = Mesh(); L = Mesh()
    if kind == "plane":                         # Platanus orientalis: tall pale mottled trunk, high crown
        m.tube([(0, 0, -.2), (.05, .02, 1.5), (.02, .10, 3.4), (.1, .05, 5.2), (.1, .1, 7.4)], [.19, .155, .13, .09, .03], 8, (0, 0), (.50, .47, .39, 1))
        for k in range(8):
            a = k * 2.4; z = 3.0 + k * .45; e = np.array([np.cos(a) * 2., np.sin(a) * 2., z + 2.0]); m.tube([(.05, .06, z), (e[0] * .5, e[1] * .5, z + 1.1), e], [.07, .045, .015], 5, (0, 0), (.46, .43, .35, 1))
        n, ctr, rad, base, sz, cell = 58, np.array([0, 0, 6.1]), np.array([2.4, 2.4, 2.5]), 3.7, 1.5, 0
    else:
        m.tube([(0, 0, -.2), (.1, 0, 3), (.15, .1, 7.6)], [.17, .13, .03], 7, (0, 0), (.27, .21, .16, 1)); n, ctr, rad, base, sz, cell = 52, np.array([0, 0, 5.2]), np.array([1.9, 1.9, 3.1]), 2.2, 1.35, 1
    # foliage: many small cards gathered in irregular lobes, so the silhouette has gaps and never reads as a ball
    nl = 11; lobes = []
    for i in range(nl):
        a = i * 2.4 + r.uniform(-.4, .4); f = (i + .5) / nl; h = (f * 2 - 1) * .80; w = np.sqrt(1 - h * h) * r.uniform(.50, .82); lobes.append((ctr + np.array([np.cos(a) * w, np.sin(a) * w, h]) * rad, r.uniform(.70, 1.10) * (1.0 if kind == "plane" else .78)))
    for i in range(int(n * 2.7)):
        c, lr = lobes[i % nl]; u = r.normal(size=3); u /= np.linalg.norm(u); q = c + u * lr * r.uniform(.35, 1.) ** .5 * np.array([1.1, 1.1, .8])
        if kind == "pine": q[:2] *= np.clip(1.25 - (q[2] - 2) / 7.5, .2, 1.2)
        q[2] = max(q[2], base); X = r.normal(size=3); X /= np.linalg.norm(X); Y = np.cross(X, r.normal(size=3)); Y /= np.linalg.norm(Y); s = sz * r.uniform(.36, .66); cx, cy = (cell % 2) * .5, (cell // 2) * .5; uv = ((cx, cy + .5), (cx + .5, cy + .5), (cx + .5, cy), (cx, cy)); nn = (q - ctr) / rad * .7 + u * .5; nn = nn / (np.linalg.norm(nn) + .01) + np.array([0, 0, .35]); nn /= np.linalg.norm(nn)
        ao = np.clip(.34 + .50 * np.linalg.norm((q - ctr) / rad) + .16 * u[2] + .10 * (q[2] - ctr[2]) / rad[2], .30, 1.05); L.add([q - X * s - Y * s, q + X * s - Y * s, q + X * s + Y * s, q - X * s + Y * s], nn, uv, [[0, 1, 2], [0, 2, 3]], (1, r.random()), (ao, ao, ao, 1), orient=False)
    return m, L
def far_tree(kind):
    """Crossed cards for distance."""
    L = Mesh(); cell = 0 if kind == "plane" else 1; cx, cy = cell * .5, 0; uv = ((cx, cy + .5), (cx + .5, cy + .5), (cx + .5, cy), (cx, cy)); hx, z0, z1 = (2.7, 3.2, 8.8) if kind == "plane" else (1.9, 1.7, 8.4); m = Mesh(); m.box((0, 0, 2.2), (.13, .13, 2.2), uv2=(0, 0), col=(.46, .43, .36, 1) if kind == "plane" else (.27, .21, .16, 1), faces="XxYy")
    for k in range(5):
        a = k * np.pi / 5; X = np.array([np.cos(a), np.sin(a), 0]) * hx; o = np.array([np.cos(k * 2.5), np.sin(k * 2.5), 0]) * .4; n = np.array([-np.sin(a), np.cos(a), .9]); n /= np.linalg.norm(n); c = .80; L.add([o - X + (0, 0, z0), o + X + (0, 0, z0), o + X + (0, 0, z1), o - X + (0, 0, z1)], n, uv, [[0, 1, 2], [0, 2, 3]], (1, k / 5), [[c * .62] * 3 + [1]] * 2 + [[c * 1.12] * 3 + [1]] * 2, orient=False)
    for z, s in ((4.9, .95), (6.6, .8)): L.add([(-hx * s, -hx * s, z), (hx * s, -hx * s, z), (hx * s, hx * s, z + .5), (-hx * s, hx * s, z + .5)], (0, 0, 1), uv, [[0, 1, 2], [0, 2, 3]], (1, .3), (c, c, c, 1), orient=False)
    return m, L
def main():
    O = {}; put = lambda k, m, L=None: O.__setitem__(k, {"s": m.arrays(), **({"leaf": L.arrays()} if L else {})})
    put("plane", *tree("plane")); put("pine", *tree("pine")); put("plane_far", *far_tree("plane")); put("pine_far", *far_tree("pine"))
    m, L = Mesh(), Mesh(); 
    for i in range(9): a = i * .7; X = np.array([np.cos(a), np.sin(a), 0]) * .7; c = np.array([np.cos(i * 2.) * .3, np.sin(i * 2.) * .3, .55]); L.add([c - X - (0, 0, .6), c + X - (0, 0, .6), c + X + (0, 0, .6), c - X + (0, 0, .6)], (0, 0, 1), ((0, 1), (.5, 1), (.5, .5), (0, .5)), [[0, 1, 2], [0, 2, 3]], (1, i / 9), (.9, .9, .9, 1), orient=False)
    m.box((0, 0, .1), (.05, .05, .2), uv2=(0, 0), col=(.3, .25, .2, 1)); put("shrub", m, L)
    m = Mesh(); m.tube([(0, 0, -.1), (0, 0, .5), (0, 0, .52), (0, 0, 8.6), (.25, 0, 9.3), (1.1, 0, 9.65), (2.0, 0, 9.7)], [.13, .13, .085, .06, .05, .04, .035], 8, (4, 0), STEEL); m.box((2.25, 0, 9.7), (.38, .14, .055), uv2=(4, 0), col=(.3, .31, .32, 1)); m.quad((1.95, .11, 9.64), (2.55, .11, 9.64), (2.55, -.11, 9.64), (1.95, -.11, 9.64), uv2=(2, 0), col=(1, .86, .62, 1), n=(0, 0, -1)); put("lamp", m)
    m = Mesh(); m.tube([(0, 0, -.2), (0, 0, 8.6)], [.15, .10], 8, (0, 0), (.60, .58, .54, 1)); m.box((0, 0, 8.1), (.05, .75, .05), uv2=(4, 0), col=(.36, .35, .34, 1)); 
    for y in (-.55, 0, .55): m.tube([(0, y, 8.1), (0, y, 8.28)], .035, 6, (0, 0), (.35, .2, .15, 1))
    m.box((.2, 0, 1.6), (.09, .16, .24), uv2=(4, 0), col=(.5, .52, .5, 1)); put("pole", m)
    m = Mesh(); m.tube([(0, 0, -.1), (0, 0, 3.6)], .06, 8, (4, 0), (.85, .72, .12, 1)); m.tube([(0, 0, 3.6), (0, 0, 5.6), (0, 3.2, 5.9)], .06, 8, (4, 0), (.42, .43, .44, 1))
    for c in ((0, 0, 3.1), (0, 3.2, 5.6)):
        c = np.array(c, float); m.box(c + (-.05, .0 if c[1] else .16, 0), (.10, .15, .46), uv2=(0, 0), col=(.06, .06, .06, 1)); y = .0 if c[1] else .16
        for j, (z, k) in enumerate(((.29, 6), (0, 7), (-.29, 8))): a = np.linspace(0, 6.283, 17); p = c + np.array([-.16, y, z]); m.add(np.vstack([p, np.stack([p[0] + 0 * a, p[1] + .105 * np.cos(a), p[2] + .105 * np.sin(a)], 1)]), (-1, 0, 0), (0, 0), [[0, i + 1, i + 2] for i in range(16)], (k, 0), (1, 1, 1, 1)); m.box(p + (-.09, 0, .12), (.09, .11, .01), uv2=(0, 0), col=(.06, .06, .06, 1))
    put("signal", m)
    m = Mesh(); m.box((0, 0, .62), (.62, .40, .42), uv2=(9, 0), col=(.12, .30, .20, 1)); m.box((0, -.03, 1.08), (.66, .44, .05), uv2=(9, 0), col=(.10, .26, .18, 1)); [m.tube([(x, y - .04, .12), (x, y + .04, .12)], .11, 10, (0, 0), DARK, cap=True) for x in (-.5, .5) for y in (-.34, .34)]; put("bin", m)
    m = Mesh(); m.box((0, 0, 1.3), (1.5, .95, 1.3), uv2=(4, 0), col=(.20, .34, .36, 1)); m.box((0, 0, 2.66), (1.7, 1.25, .08), uv2=(4, 0), col=(.82, .82, .80, 1)); m.box((0, -.96, 1.55), (1.3, .02, .75), uv2=(2, 1), col=(.86, .80, .66, 1)); 
    for i in range(22): m.box((-1.2 + (i % 11) * .24, -1.0, 1.12 + (i // 11) * .55), (.10, .015, .2), uv2=(0, 0), col=(*r.uniform(.2, .85, 3), 1))
    m.box((0, -1.2, .75), (1.4, .28, .05), uv2=(0, 0), col=(.5, .5, .48, 1)); put("kiosk", m)
    m = Mesh(); 
    for x in (-1.9, 1.9): m.tube([(x, .45, 0), (x, .45, 2.45)], .05, 8, (4, 0), STEEL)
    m.box((0, .05, 2.5), (2.2, .75, .06), uv2=(4, 0), col=(.18, .38, .5, 1)); m.box((0, .45, 1.45), (1.85, .012, .85), uv2=(3, 0), col=(.5, .6, .62, 1)); m.box((0, .22, .48), (1.4, .18, .03), uv2=(0, 0), col=(.46, .32, .2, 1)); [m.box((x, .22, .24), (.04, .14, .24), uv2=(4, 0), col=STEEL) for x in (-1.1, 1.1)]; m.box((2.0, .05, 1.3), (.06, .55, .95), uv2=(2, 1), col=(.75, .85, .9, 1)); put("shelter", m)
    m = Mesh(); pr = [(-.30, 0), (-.30, .08), (-.14, .28), (-.08, .82), (.08, .82), (.14, .28), (.30, .08), (.30, 0)]
    for (a, b), (c, d) in zip(pr[:-1], pr[1:]): n = np.array([0, -(d - b), c - a]) * -1; n = np.array([0, b - d, c - a]) if False else np.array([0, (b - d), (c - a)]); n = n / np.linalg.norm(n); m.quad((-1, a, b), (1, a, b), (1, c, d), (-1, c, d), uv2=(0, 0), col=CONC, n=n if n[2] >= 0 else -n)
    for s in (-1, 1): m.add([(s, a, b) for a, b in pr], (s, 0, 0), (0, 0), [[0, i, i + 1] for i in range(1, 7)], (0, 0), CONC)
    m.box((0, -.115, .55), (.95, .012, .10), uv2=(0, 0), col=(.78, .12, .08, 1)); m.box((0, .115, .55), (.95, .012, .10), uv2=(0, 0), col=(.78, .12, .08, 1)); put("barrier", m)
    m = Mesh(); m.box((0, 0, 0), (1.1, .42, .06), uv2=(0, 0), col=(.56, .55, .52, 1)); put("slab", m)
    m = Mesh(); a = np.linspace(0, 6.283, 21); m.add(np.vstack([[0, 0, 0], np.stack([.34 * np.cos(a), .34 * np.sin(a), 0 * a], 1)]), (0, 0, 1), (0, 0), [[0, i + 1, i + 2] for i in range(20)], (4, 0), (.16, .15, .14, 1)); put("manhole", m)
    m = Mesh(); m.box((0, 0, 0), (.40, .15, .28), uv2=(4, 0), col=(.80, .79, .75, 1)); a = np.linspace(0, 6.283, 17); m.add(np.vstack([[0.08, -.155, 0], np.stack([.08 + .2 * np.cos(a), -.155 + 0 * a, .2 * np.sin(a)], 1)]), (0, -1, 0), (0, 0), [[0, i + 1, i + 2] for i in range(16)], (0, 0), (.13, .13, .13, 1)); m.box((0, .05, -.31), (.42, .2, .02), uv2=(4, 0), col=(.3, .3, .3, 1)); put("ac", m)
    m = Mesh(); m.box((0, 0, .85), (.48, .48, .5), uv2=(4, 0), col=(.72, .71, .64, 1)); m.box((0, 0, 1.38), (.51, .51, .03), uv2=(4, 0), col=(.78, .77, .70, 1)); m.box((0, 0, .32), (.5, .5, .05), uv2=(4, 0), col=(.45, .42, .38, 1)); [m.box((.485 * np.cos(q), .485 * np.sin(q), .7 + z * .14), (.012 if abs(np.cos(q)) > .5 else .4, .4 if abs(np.cos(q)) > .5 else .012, .035), uv2=(0, 0), col=(.36, .35, .32, 1)) for q in (0, 1.5708, 3.1416) for z in range(5)]; [m.box((x, y, .13), (.03, .03, .14), uv2=(4, 0), col=(.4, .36, .32, 1)) for x in (-.4, .4) for y in (-.4, .4)]; m.box((0, .75, .4), (.22, .35, .22), uv2=(4, 0), col=(.6, .6, .56, 1)); put("cooler", m)
    m = Mesh(); a = np.linspace(0, 6.283, 17); G = np.array([[(-.18 + .30 * q * q - .0 + .0, .46 * q * np.cos(b), .95 + .46 * q * np.sin(b)) for b in a] for q in (0., .35, .7, 1.)]); m.grid(G, np.zeros((4, 17, 2)), (4, 0), (.78, .78, .76, 1), out=(1, 0, 0)); m.grid(G - (.01, 0, 0), np.zeros((4, 17, 2)), (4, 0), (.6, .6, .58, 1), out=(-1, 0, 0)); m.tube([(-.2, 0, 0), (-.2, 0, .95)], .025, 6, (4, 0), STEEL); m.tube([(.1, 0, .5), (.42, 0, .95)], .012, 5, (4, 0), DARK); m.box((.42, 0, .95), (.05, .03, .03), uv2=(0, 0), col=(.85, .84, .8, 1)); put("dish", m)
    m = Mesh(); m.tube([(0, 0, .3), (0, 0, .32), (0, 0, 1.6), (0, 0, 1.75), (0, 0, 1.85)], [.02, .55, .55, .35, .15], 14, (9, 0), (.20, .32, .52, 1), cap=True); [m.box((x, y, .15), (.05, .05, .16), uv2=(4, 0), col=(.4, .35, .3, 1)) for x in (-.35, .35) for y in (-.35, .35)]; put("tank", m)
    save(OUT + "/props.bin", O); print({k: len(v["s"]["i"]) // 3 + (len(v["leaf"]["i"]) // 3 if "leaf" in v else 0) for k, v in O.items()})
main()

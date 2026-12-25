"""Street furniture and landmarks with an Iranian character. Every item has a plain surface ("s", prop shader) and an ornament surface ("art",
tile shader). Local frame: +x along the road, +y towards the road, so people use an item from its -y side. uv2.x of the ornament surface: 0 atlas, 4 solid,
10+k = tile cell k repeated; uv2.y = night glow. Sizes are estimates unless noted."""
import math, numpy as np
from meshlib import *
from make_art import layout, uv, arch
layout(); r = np.random.default_rng(11)
STEEL, DARK, CONC, STONE, WOOD, TQ, COB, WHT = (.42, .43, .44, 1), (.10, .10, .11, 1), (.62, .61, .58, 1), (.72, .68, .60, 1), (.36, .22, .12, 1), (.07, .36, .40, 1), (.05, .14, .36, 1), (.82, .81, .77, 1)
TILE = dict(girih=10, khatam=11, eslimi=12, bannai=13, dome=14, shamseh=15, gereh10=16, carpet=17)
def panel(m, c, w, h, name, yaw=0., glow=0., n2=False):
    """Atlas picture w x h centred at c, facing -y when yaw=0."""
    d, N = np.array([math.cos(yaw), math.sin(yaw), 0]) * w / 2, np.array([math.sin(yaw), -math.cos(yaw), 0]); U = np.array([0, 0, h / 2]); c = np.array(c, float); m.quad(c - d - U, c + d - U, c + d + U, c - d + U, uv(name), (0, glow), (1, 1, 1, 1), N)
    if n2: c = c - N * .02; m.quad(c + d - U, c - d - U, c - d + U, c + d + U, uv(name), (0, glow), (1, 1, 1, 1), -N)
def tbox(m, c, half, cell, sc=1., yaw=0.): m.box(c, half, yaw, sc, (TILE[cell], 0), (1, 1, 1, 1), "xXyYZ")
def lathe(m, prof, k, uv2, col, us=8., c=(0, 0, 0), vs=2.):
    """Surface of revolution from (radius, z) pairs."""
    a = np.linspace(0, 2 * np.pi, k + 1); p = np.array(prof, float); l = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(p, axis=0).T))]); P = np.stack([p[:, :1] * np.cos(a) + c[0], p[:, :1] * np.sin(a) + c[1], np.repeat(p[:, 1:], k + 1, 1) + c[2]], -1); du = np.gradient(p, axis=0); n2 = np.stack([du[:, 1], -du[:, 0]], 1); n2 /= np.linalg.norm(n2, axis=1, keepdims=True) + 1e-9
    N = np.stack([n2[:, :1] * np.cos(a), n2[:, :1] * np.sin(a), np.repeat(n2[:, 1:], k + 1, 1)], -1); h, w = P.shape[:2]; i = np.arange((h - 1) * w).reshape(h - 1, w)[:, :-1].ravel(); m.add(P.reshape(-1, 3), N.reshape(-1, 3), np.stack(np.broadcast_arrays(a[None] / (2 * np.pi) * us, -l[:, None] / vs), -1).reshape(-1, 2), np.concatenate([np.stack([i, i+1, i+w+1], 1), np.stack([i, i+w+1, i+w], 1)]), uv2, col)
def dome_profile(R, H, k=18):
    """Persian bulbous dome: slightly swelling shoulder, pointed crown."""
    t = np.linspace(0, 1, k); return [(R * (1 + .07 * math.sin(math.pi * min(1, q * 2.6))) * math.cos(q * math.pi / 2) ** .80, H * (math.sin(q * math.pi / 2) ** .95 * .93 + .07 * q ** 6)) for q in t[:-1]] + [(0.02, H)]
def niche(m, a, w, h, dep, y0=0.):
    """Pointed-arch recess on the y=y0 plane, opening towards -y."""
    sp = h * .62; o = arch(0, -sp, w, h - sp, 12); pts = [(w / 2, 0), *[(x, -y) for x, y in o[::-1]], (-w / 2, 0)]; P = np.array(pts)
    for p, q in zip(P[:-1], P[1:]): n = np.array([-(q[1] - p[1]), 0, q[0] - p[0]]); a.quad((p[0], y0, p[1]), (q[0], y0, q[1]), (q[0], y0 + dep, q[1]), (p[0], y0 + dep, p[1]), uv2=(4, 0), col=(.60, .56, .48, 1), n=-n if n[2] > 0 else n)
    c = np.array([0, h * .4]); a.add([(c[0], y0 + dep, c[1])] + [(x, y0 + dep, z) for x, z in P], (0, -1, 0), [(0, 0)] + [((x) / 1.2, -z / 1.2) for x, z in P], [[0, i, i + 1] for i in range(1, len(P))] + [[0, len(P), 1]], (TILE["eslimi"], .10)); return P
def spandrel(a, P, w, h, y0, cell, sc=1.):
    """Flat face with the arch P cut out."""
    pts = [(p[0], p[1]) for p in P]; L = []
    for p in pts:
        x, z = p; t = max(abs(x) / (w / 2), 1e-6) if z < h * .55 else None; L.append((math.copysign(w / 2, x) if abs(x) > 1e-6 else 0, z) if t else (x * (w / 2) / max(abs(pts[0][0]), 1e-6) , h))
    for p, q, s, t in zip(pts[:-1], pts[1:], L[:-1], L[1:]): V = [(p[0], y0, p[1]), (q[0], y0, q[1]), (t[0], y0, t[1]), (s[0], y0, s[1])]; a.quad(*V, [(v[0] / sc, -v[2] / sc) for v in V], (TILE[cell], 0), (1, 1, 1, 1), (0, -1, 0))
def items():
    O = {}
    def put(k, m, a=None): O[k] = {"s": m.arrays(), **({"art": a.arrays()} if a else {})}
    # --- saqqakhaneh: public drinking fountain in a tiled niche
    m, a = Mesh(), Mesh(); m.box((0, .28, 1.25), (.85, .22, 1.25), uv2=(0, 0), col=(.60, .42, .28, 1), faces="xXYZ"); P = niche(m, a, 1.0, 1.95, .34, 0.); spandrel(a, P, 1.7, 2.5, 0., "girih", 1.1); a.box((0, .28, 2.56), (.92, .30, .07), 0, 1.1, (TILE["bannai"], 0)); m.box((0, -.10, .72), (.46, .20, .06), uv2=(0, 0), col=STONE); m.box((0, -.10, .34), (.20, .13, .34), uv2=(0, 0), col=STONE); [m.tube([(x, .32, 1.05), (x, .12, 1.05), (x, .08, .96)], .022, 6, (4, 0), (.62, .44, .12, 1)) for x in (-.2, .2)]; panel(a, (0, -.012, 2.24), .90, .30, "l_water", glow=.4); lathe(a, [(p, z * 1.) for p, z in dome_profile(.62, .75, 10)], 16, (TILE["dome"], 0), (1, 1, 1, 1), 4, (0, .28, 2.62), 1.); m.tube([(0, .28, 3.35), (0, .28, 3.75)], .02, 5, (4, 0), (.7, .52, .16, 1)); put("saqqa", m, a)
    # --- tiled bench, planter, tree surround
    m, a = Mesh(), Mesh(); m.box((0, 0, .23), (1.05, .25, .23), uv2=(0, 0), col=STONE, faces="xXyY"); [m.box((0, y, .485), (1.10, .055, .03), uv2=(0, 0), col=WOOD) for y in (-.2, -.07, .07, .2)]; m.box((0, .30, .52), (1.10, .05, .52), uv2=(0, 0), col=STONE, faces="xXYZ"); a.box((0, .30, .74), (1.02, .055, .26), 0, .7, (TILE["girih"], 0), faces="yY"); put("bench", m, a)
    m, a = Mesh(), Mesh(); a.box((0, 0, .32), (.62, .36, .32), 0, .8, (TILE["eslimi"], 0), faces="xXyY"); m.box((0, 0, .66), (.68, .42, .04), uv2=(0, 0), col=STONE); m.box((0, 0, .70), (.56, .30, .02), uv2=(0, 0), col=(.16, .11, .07, 1))
    for i in range(34): p = np.array([r.uniform(-.52, .52), r.uniform(-.26, .26), .80 + r.uniform(0, .16)]); s = r.uniform(.05, .09); c = [(.70, .10, .12), (.86, .62, .10), (.78, .30, .45), (.88, .86, .80), (.10, .28, .08), (.12, .32, .10)][i % 6]; m.box(p, (s, s, s * .6), r.random() * 3, 1, (0, 0), (*c, 1), "xXyYZ")
    put("planter", m, a)
    m = Mesh(); [m.box((x, y, .03), hf, uv2=(0, 0), col=(.50, .49, .46, 1), faces="xXyYZ") for x, y, hf in ((0, .62, (.70, .08, .05)), (0, -.62, (.70, .08, .05)), (.62, 0, (.08, .54, .05)), (-.62, 0, (.08, .54, .05)))]; m.quad((-.54, -.54, .015), (.54, -.54, .015), (.54, .54, .015), (-.54, .54, .015), uv2=(0, 0), col=(.15, .11, .075, 1), n=(0, 0, 1)); put("grate", m)
    # --- pavement boxes: charity, letters, telephone; bollard; litter basket
    m, a = Mesh(), Mesh(); m.tube([(0, 0, 0), (0, 0, .85)], .05, 8, (4, 0), STEEL); m.box((0, 0, 1.12), (.20, .15, .28), uv2=(9, 0), col=(.03, .10, .36, 1)); m.box((0, 0, 1.42), (.23, .18, .03), uv2=(9, 0), col=(.86, .62, .05, 1)); m.box((0, -.155, 1.33), (.07, .01, .012), uv2=(0, 0), col=DARK); panel(a, (0, -.156, 1.12), .36, .18, "l_charity"); put("charity", m, a)
    m, a = Mesh(), Mesh(); m.box((0, 0, .75), (.26, .22, .75), uv2=(9, 0), col=(.82, .54, .03, 1)); m.box((0, 0, 1.53), (.29, .25, .04), uv2=(9, 0), col=(.72, .46, .02, 1)); m.box((0, -.225, 1.30), (.15, .01, .018), uv2=(0, 0), col=DARK); panel(a, (0, -.226, 1.02), .46, .23, "l_post"); put("postbox", m, a)
    m, a = Mesh(), Mesh(); m.box((0, .35, 1.1), (.48, .03, 1.1), uv2=(4, 0), col=TQ); [m.box((x, 0, 1.25), (.02, .36, .8), uv2=(3, 0), col=(.4, .52, .55, 1)) for x in (-.47, .47)]; m.box((0, 0, 2.2), (.52, .42, .10), uv2=(4, 0), col=TQ); m.box((0, .24, 1.35), (.17, .08, .26), uv2=(4, 0), col=(.55, .56, .57, 1)); m.box((-.12, .14, 1.38), (.035, .03, .13), uv2=(0, 0), col=DARK); panel(a, (0, -.425, 2.2), .40, .20, "l_phone", glow=.6); put("phone", m, a)
    m, a = Mesh(), Mesh(); lathe(m, [(.15, 0), (.15, .10), (.10, .14), (.10, .62), (.13, .66), (.13, .74), (.07, .84), (.01, .90)], 12, (0, 0), STONE); lathe(a, [(.103, .30), (.103, .50)], 12, (TILE["girih"], 0), (1, 1, 1, 1), 2, vs=.35); put("bollard", m, a)
    m = Mesh(); m.tube([(0, 0, 0), (0, 0, 1.05)], .035, 6, (4, 0), DARK); m.tube([(0, -.16, .42), (0, -.16, .92)], .15, 10, (9, 0), (.05, .22, .14, 1), cap=True); put("litter", m)
    m = Mesh(); m.tube([(0, 0, 0), (0, 0, 3.3)], .07, 8, (4, 0), STEEL); m.box((0, 0, 3.45), (.24, .30, .20), uv2=(4, 0), col=(.72, .73, .72, 1)); m.box((.245, 0, 3.47), (.008, .11, .09), uv2=(3, 0), col=DARK); m.box((.1, 0, 3.67), (.38, .34, .015), uv2=(4, 0), col=(.80, .80, .78, 1)); m.box((0, 0, .45), (.16, .13, .28), uv2=(4, 0), col=(.60, .61, .60, 1)); put("speedcam", m)
    m, a = Mesh(), Mesh(); m.box((0, .10, .95), (.42, .22, .95), uv2=(4, 0), col=COB); m.box((0, -.13, 1.28), (.24, .012, .17), uv2=(2, 0), col=(.10, .28, .42, 1)); m.box((0, -.20, .98), (.26, .10, .03), uv2=(4, 0), col=STEEL); m.box((0, -.13, 1.03), (.30, .012, .012), uv2=(0, 0), col=DARK); a.box((0, .10, 1.78), (.425, .225, .11), 0, .5, (TILE["girih"], 0)); put("atm", m, a)
    m = Mesh(); lathe(m, [(.16, 0), (.16, .06), (.10, .08), (.10, .58), (.13, .60), (.13, .66), (.02, .78)], 10, (9, 0), (.62, .05, .04, 1)); [m.tube([(0, 0, .45), (s * .19, 0, .45)], .055, 8, (9, 0), (.62, .05, .04, 1), cap=True) for s in (1, -1)]; put("hydrant", m)
    # --- carts and stalls
    m, a = Mesh(), Mesh(); m.box((0, 0, .78), (.80, .42, .10), uv2=(0, 0), col=(.50, .10, .08, 1)); [m.tube([(x, y - .03, .30), (x, y + .03, .30)], .30, 14, (0, 0), DARK, cap=True) for x in (-.5, .5) for y in (-.40, .40)]; lathe(m, [(.30, .88), (.34, .96), (.30, 1.04), (.02, 1.06)], 14, (4, 0), (.60, .60, .60, 1), c=(-.32, 0, 0)); lathe(m, [(.24, .88), (.27, .95), (.02, .97)], 14, (4, 0), (.60, .60, .60, 1), c=(.36, 0, 0))
    for i in range(16): b = r.uniform(0, 6.28); q = r.uniform(0, .2); m.box((-.32 + q * math.cos(b), q * math.sin(b), 1.09), (.045, .045, .04), b, uv2=(0, 0), col=(.36, .02, .10, 1))
    [m.tube([(x, y, .85), (x, y, 2.1)], .018, 5, (4, 0), STEEL) for x in (-.74, .74) for y in (-.36, .36)]
    for k in range(6): x0, x1 = -.95 + k * .3167, -.95 + (k + 1) * .3167; [m.quad((x0, s * .62, 2.02), (x1, s * .62, 2.02), (x1, 0, 2.32), (x0, 0, 2.32), uv2=(0, 0), col=((.70, .08, .07, 1), (.86, .84, .78, 1))[k % 2], n=(0, s * .5, 1)) for s in (1, -1)]
    panel(a, (0, -.425, .80), .90, .22, "l_tea"); m.box((.62, 0, 1.75), (.05, .05, .07), uv2=(2, 0), col=(1, .72, .36, 1)); put("cart", m, a)
    m, a = Mesh(), Mesh(); m.box((0, 0, .66), (1.5, .45, .03), uv2=(0, 0), col=WOOD); [m.box((x, y, .32), (.03, .03, .32), uv2=(0, 0), col=WOOD) for x in (-1.4, 1.4) for y in (-.38, .38)]; a.box((0, .36, .98), (1.45, .08, .28), uv2=(4, 0), col=(.20, .12, .07, 1), faces="xXYZ"); U = np.array(uv("books")); a.quad((-1.45, .275, .70), (1.45, .275, .70), (1.45, .275, 1.26), (-1.45, .275, 1.26), U, (0, 0), (1, 1, 1, 1), (0, -1, 0))
    for i in range(30): c = [(.55, .12, .08), (.05, .16, .40), (.08, .30, .18), (.72, .62, .40), (.05, .34, .38), (.65, .42, .10), (.80, .77, .70)][r.integers(7)]; h = r.uniform(.02, .10); m.box((-1.34 + (i % 10) * .298, -.32 + (i // 10) * .20, .69 + h), (.115, .085, h), r.normal(0, .08), 1, (0, 0), (*c, 1), "xXyYZ")
    panel(a, (0, -.46, .44), 1.0, .40, "l_books"); put("bookstall", m, a)
    # --- illuminated poster stand (a different invented poster on each face, two versions)
    for v, (p, q) in enumerate((("p_0", "p_1"), ("p_2", "p_3"), ("p_4", "p_5"), ("p_6", "p_7"))): m, a = Mesh(), Mesh(); m.box((0, 0, 1.55), (.64, .09, .97), uv2=(4, 0), col=(.14, .15, .16, 1)); m.box((0, 0, .30), (.10, .07, .30), uv2=(4, 0), col=(.14, .15, .16, 1)); m.box((0, 0, .03), (.42, .22, .03), uv2=(4, 0), col=(.14, .15, .16, 1)); panel(a, (0, -.093, 1.55), 1.20, 1.80, p, glow=.9); panel(a, (0, .093, 1.55), 1.20, 1.80, q, math.pi, .9); a.box((0, 0, 2.56), (.64, .092, .045), 0, 1, (4, 0), TQ); put(f"poster{v}", m, a)
    # --- metro entrance: parapet round a stair well, glazed vault, tiled totem
    m, a = Mesh(), Mesh(); L, Wd = 4.2, 1.7
    for s in (1, -1): m.box((0, s * Wd, .55), (L, .12, .55), uv2=(0, 0), col=STONE); a.box((0, s * (Wd + .125), .62), (L - .1, .006, .32), 0, 1.0, (TILE["girih"], 0), faces="yY")
    m.box((L, 0, .55), (.12, Wd + .12, .55), uv2=(0, 0), col=STONE)
    for i in range(12): m.box((-L + .3 + i * .56, 0, .02 - i * .02), (.28, Wd - .12, .02), uv2=(0, 0), col=tuple(v * max(.10, .75 - i * .075) for v in (.72, .68, .60)) + (1,), faces="Zx")
    m.quad((-L + 6.4, -Wd, .012), (L, -Wd, .012), (L, Wd, .012), (-L + 6.4, Wd, .012), uv2=(0, 0), col=(.02, .02, .025, 1), n=(0, 0, 1)); t = np.linspace(0, math.pi, 13); G = np.array([[(x, -(Wd + .1) * math.cos(b), 2.25 + 1.0 * math.sin(b)) for b in t] for x in (-L - .3, L + .1)]); m.grid(G, np.zeros((2, 13, 2)), (3, 0), (.34, .46, .48, 1), out=(0, 0, 1))
    for x in np.linspace(-L, L, 5): m.tube([(x, -Wd, 1.05), *[(x, -(Wd + .06) * math.cos(b), 2.22 + 1.0 * math.sin(b)) for b in t], (x, Wd, 1.05)], .045, 6, (4, 0), TQ)
    panel(a, (-L - .33, 0, 2.62), 1.7, .72, "l_metro", -math.pi / 2, 1.); m.box((-L - .28, 0, 2.62), (.04, .9, .40), uv2=(4, 0), col=COB)
    a.box((-L - .9, Wd + .3, 1.55), (.30, .12, 1.55), 0, .9, (TILE["girih"], 0)); a.box((-L - .9, Wd + .3, 3.45), (.42, .14, .36), 0, 1, (4, 0), COB); [panel(a, (-L - .9, Wd + .3 + s * .145, 3.45), .82, .66, "l_metro", 0 if s < 0 else math.pi, 1.) for s in (1, -1)]; put("metro", m, a)
    # --- BRT platform, 14 m module: low platform, glazed screen on the +y side, tiled end walls
    m, a = Mesh(), Mesh(); m.box((0, 0, .14), (7, 1.35, .16), uv2=(0, 0), col=CONC); m.box((0, -1.2, .305), (7, .12, .006), uv2=(0, 0), col=(.78, .56, .05, 1), faces="Z")
    for x in np.linspace(-6.6, 6.6, 5): m.tube([(x, .95, .3), (x, .95, 2.75), (x, -.1, 3.0)], .06, 7, (4, 0), TQ)
    G = np.array([[(x, y, 2.95 + .16 * math.cos(y * 1.1)) for y in np.linspace(-1.45, 1.35, 9)] for x in (-7.1, 7.1)]); m.grid(G, np.zeros((2, 9, 2)), (4, 0), (.74, .74, .71, 1), out=(0, 0, 1)); m.grid(G - (0, 0, .07), np.zeros((2, 9, 2)), (4, 0), (.55, .55, .53, 1), out=(0, 0, -1)); m.box((0, 1.0, 1.35), (6.5, .012, .75), uv2=(3, 0), col=(.42, .52, .54, 1))
    [a.box((x, .1, 1.45), (.10, .95, 1.15), 0, 1.15, (TILE["girih"], 0)) for x in (-6.9, 6.9)]; [m.box((x, .62, .72), (.9, .2, .035), uv2=(0, 0), col=WOOD) for x in (-3.3, 0, 3.3)]; [m.box((x, .62, .5), (.05, .16, .2), uv2=(4, 0), col=STEEL) for x in (-3.9, -2.7, -.6, .6, 2.7, 3.9)]
    for s, y in ((-1, -1.46), (1, 1.36)):
        for k in range(3): U = uv("b_star"); a.quad((-7.1 + k * 4.733, y, 2.72), (-7.1 + (k + 1) * 4.733, y, 2.72), (-7.1 + (k + 1) * 4.733, y, 3.12), (-7.1 + k * 4.733, y, 3.12), U, (0, .35), (1, 1, 1, 1), (0, s, 0))
        panel(a, (0, y + s * .02, 3.42), 1.7, .62, "l_brt", 0 if s < 0 else math.pi, .9)
    m.box((0, -.05, 3.42), (.88, 1.38, .33), uv2=(4, 0), col=(.36, .04, .05, 1), faces="xXZ"); panel(a, (3.4, .98, 1.4), .9, 1.3, "p_2", 0, .8); panel(a, (-3.4, .98, 1.4), .9, 1.3, "p_4", 0, .8); put("brt", m, a)
    # --- footbridge pier
    m = Mesh(); lathe(m, [(.34, 0), (.30, .3), (.26, 5.2), (.55, 5.62)], 14, (0, 0), (.62, .61, .58, 1)); put("fbpier", m)
    # --- mosque dome (unit radius 4 m) and minaret, placed by the pipeline on mapped mosques
    m, a = Mesh(), Mesh(); lathe(a, [(4.05, 0), (4.05, 1.5)], 32, (TILE["bannai"], 0), (1, 1, 1, 1), 16, vs=1.5); lathe(a, [(4.2, 1.5), (4.2, 1.62)], 32, (4, 0), WHT); lathe(a, [(p, z + 1.6) for p, z in dome_profile(4.0, 5.4, 16)], 32, (TILE["dome"], 0), (1, 1, 1, 1), 14, vs=1.8); m.tube([(0, 0, 6.9), (0, 0, 8.4)], .05, 6, (4, 0), (.7, .52, .16, 1)); [m.box((0, 0, z), (s, s, s), .78, uv2=(4, 0), col=(.7, .52, .16, 1)) for z, s in ((7.3, .17), (7.75, .11))]; put("mdome", m, a)
    m, a = Mesh(), Mesh(); lathe(a, [(1.05, 0), (.86, 12.)], 16, (TILE["bannai"], 0), (1, 1, 1, 1), 4, vs=1.6); lathe(a, [(.9, 12.), (1.35, 12.8), (1.35, 13.6)], 16, (TILE["girih"], 0), (1, 1, 1, 1), 5, vs=1.6); lathe(m, [(1.35, 13.6), (.1, 13.62)], 16, (0, 0), STONE); [m.tube([(1.05 * math.cos(b), 1.05 * math.sin(b), 13.6), (1.05 * math.cos(b), 1.05 * math.sin(b), 15.3)], .06, 5, (0, 0), WHT) for b in np.arange(0, 6.2, .785)]; lathe(a, [(1.25, 15.3), (1.25, 15.5)], 16, (4, 0), WHT); lathe(a, [(p, z + 15.5) for p, z in dome_profile(1.05, 1.7, 10)], 16, (TILE["dome"], 0), (1, 1, 1, 1), 5, vs=1.2); m.tube([(0, 0, 17.1), (0, 0, 18.)], .03, 5, (4, 0), (.7, .52, .16, 1)); put("minaret", m, a)
    # --- Enghelab Square centrepiece, mapped in OSM as "blue domed structure": 685 m2 round footprint (radius 14.8 m), height 6 m; the press gives 4 m for the
    # dome itself, so it stands here on a 2 m drum. Tile pattern, doors, ring bench and planting are estimated.
    m, a = Mesh(), Mesh(); lathe(m, [(18.4, 0), (18.4, .44), (17.6, .44), (17.6, .1)], 64, (0, 0), STONE); lathe(a, [(18.41, .06), (18.41, .40)], 64, (TILE["girih"], 0), (1, 1, 1, 1), 110, vs=1.); lathe(a, [(14.8, 0), (14.8, .35)], 64, (4, 0), (.60, .57, .50, 1)); lathe(a, [(14.75, .35), (14.75, 1.75)], 64, (TILE["girih"], .05), (1, 1, 1, 1), 66, vs=1.4); lathe(a, [(14.95, 1.75), (14.95, 1.98), (13.9, 2.02)], 64, (4, 0), WHT)
    lathe(a, [(p, z + 2.) for p, z in dome_profile(13.6, 4., 24)], 72, (TILE["dome"], .04), (1, 1, 1, 1), 44, vs=1.9); m.tube([(0, 0, 5.98), (0, 0, 6.9)], .05, 6, (4, 0), (.7, .52, .16, 1)); [m.box((0, 0, z), (q, q, q), .78, uv2=(4, 0), col=(.7, .52, .16, 1)) for z, q in ((6.15, .17), (6.5, .11))]
    for i in range(8):                                                       # pointed doorways round the drum
        b = i * math.pi / 4; c, s = math.cos(b), math.sin(b); o = [(-.8, 0), (-.8, 1.0), (-.45, 1.38), (0, 1.6), (.45, 1.38), (.8, 1.0), (.8, 0)]; P3 = [(c * 14.84 - s * x, s * 14.84 + c * x, z + .02) for x, z in o]; a.add([(c * 14.84, s * 14.84, .5)] + P3, (c, s, 0), [(0, 0)] * 8, [[0, k + 1, k + 2] for k in range(6)], (4, 0), (.05, .09, .14, 1)); [m.tube([P3[k], P3[k + 1]], .07, 5, (4, 0), (.8, .79, .74, 1)) for k in range(6)]
    for i in range(48): b = i * math.pi / 24; [m.box((16.9 * math.cos(b + e), 16.9 * math.sin(b + e), .28), (.24, .24, .20), b, uv2=(0, 0), col=((.72, .10, .12, 1), (.86, .60, .10, 1), (.84, .82, .76, 1), (.10, .28, .09, 1))[(i + k) % 4]) for k, e in enumerate((-.045, 0, .045))]
    put("sqdome", m, a)
    # --- University of Tehran main gate (K. Farzami, 1965): folded concrete leaves that open like books and wings. Overall height 7.5 m from a single
    # travel-site figure; number, spacing and curvature of the leaves are estimates from general knowledge.
    m = Mesh()
    def shell(x0, H, w0, w1, dep, s):
        for side in (1, -1):
            z = np.linspace(0, H, 22); wd = w0 + (w1 - w0) * (z / H) ** 2.3; t = np.linspace(0, 1, 7); zz, tt = np.meshgrid(z, t, indexing="ij"); ww = np.interp(zz, z, wd); X = x0 + side * ww * tt; Y = s * dep * (tt * ww / w1) ** 1.15; Z = zz + .10 * tt * (zz / H) ** 3 * H; P = np.stack([X, Y, Z], -1); F = P + np.array([0, .30 * s, 0]); g = np.ones(P.shape[:2] + (4,)) * (.80, .79, .75, 1); m.grid(P, np.stack([X, Z], -1), (0, 0), g, out=(0, -s, 0)); m.grid(F, np.stack([X, Z], -1), (0, 0), g, out=(0, s, 0))
            for A, B, nn in ((P[:, -1], F[:, -1], (side, 0, -.4)), (P[-1], F[-1], (0, 0, 1))):
                for i in range(len(A) - 1): m.quad(A[i], A[i + 1], B[i + 1], B[i], uv2=(0, 0), col=(.74, .73, .69, 1), n=nn)
    for x0, H, w1 in ((-3.3, 6.8, 3.25), (3.3, 6.8, 3.25), (-8.3, 5.2, 2.2), (8.3, 5.2, 2.2)): shell(x0, H, .28, w1, 1.7, 1); shell(x0, H, .28, w1, 1.7, -1)
    for s in (1, -1): m.box((s * 11.2, 0, .5), (.8, .3, .5), uv2=(0, 0), col=(.66, .64, .58, 1)); [m.tube([(s * (12.2 + i * .28), 0, 0), (s * (12.2 + i * .28), 0, 2.2)], .018, 5, (4, 0), (.05, .16, .12, 1)) for i in range(40)]; [m.tube([(s * 12., 0, z), (s * 23.4, 0, z)], .025, 5, (4, 0), (.05, .16, .12, 1)) for z in (.25, 1.95)]
    put("utgate", m); return O
if __name__ == "__main__": print({k: sum(len(v[q]["i"]) // 3 for q in v) for k, v in items().items()})

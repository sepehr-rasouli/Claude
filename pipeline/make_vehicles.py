"""Original, unbranded vehicle bodies proportioned from published overall dimensions of locally common classes.
uv2.x = material id read by vehicle.gdshader:
0 paint 1 glass 2 black trim 3 headlight 4 tail/brake 5 indicator-left 6 indicator-right 7 bright metal 8 cabin 9 reverse 10 plate 11 tyre 12 cabin light trim 13 gauge face
Vehicle frame here: +x forward, +y left, z up from the road; exported so that Godot -Z is forward."""
import numpy as np, shapely, mapbox_earcut as earcut
from shapely.geometry import Polygon, Point, box
from shapely.ops import unary_union
from meshlib import *; from config import *
PAINT, GLASS, TRIM, HEAD, TAIL, INDL, INDR, METAL, CABIN, REV, PLATE, TYRE, CAB2, GAUGE = range(14)

def tri(poly):
    for g in getattr(poly, "geoms", [poly]):
        if g.geom_type != "Polygon" or g.area < 1e-5: continue
        rings = [np.array(r.coords)[:-1] for r in [g.exterior, *g.interiors]]; v = np.vstack(rings); yield v, earcut.triangulate_float64(v, np.cumsum([len(r) for r in rings])).reshape(-1, 3)
LOD = 0
def cut(poly, sx=.16, sz=.12):
    """Subdivide a side polygon on a grid so that it can follow the curved body."""
    if LOD: sx, sz = 1.1, .42
    x0, z0, x1, z1 = poly.bounds
    for i in np.arange(np.floor(x0 / sx), np.ceil(x1 / sx)):
        for j in np.arange(np.floor(z0 / sz), np.ceil(z1 / sz)):
            c = poly.intersection(box(i * sx, j * sz, (i + 1) * sx, (j + 1) * sz))
            if c.area > 1e-6: yield from tri(c)

class Car:
    def __init__(s, L, Wd, H, wb, fo, prof, belt, win, wr=.29, gc=.17, tumble=.30, glass_top=None, doors=(), trim_z=.0):
        """prof: outline [(x,z,tag)] from front sill over the roof to the rear sill (x from front bumper, metres back)."""
        s.L, s.hw, s.H, s.wb, s.wr = L, Wd / 2, H, wb, wr; s.xf = L / 2; X = lambda d: L / 2 - d
        s.prof = [(X(x), z, t) for x, z, t in prof]; s.belt = belt; s.fx, s.rx = X(fo), X(fo + wb); s.m = Mesh(); s.gm = Mesh(); s.gc = gc; s.tumble = tumble
        s.win = [[(X(x), z) for x, z in w] for w in win]; s.doors = [X(d) for d in doors]; s.trim_z = trim_z; s.build()
    def Y(s, x, z):
        u = np.clip(np.abs(np.asarray(x, float)) / (s.L / 2), 0, 1); z = np.asarray(z, float)
        y = s.hw * (1 - .16 * u ** 5 - .02 * u ** 2) * (1 - .05 * np.clip((.55 - z) / .4, 0, 1) ** 2 - .022 * np.clip((z - .62) / .3, 0, 1) ** 2)
        return y - np.clip(z - s.belt, 0, None) * s.tumble - .035 * np.clip((z - s.belt) / .05, 0, 1)
    def side(s, poly, mat, off=0., mesh=None, col=(1, 1, 1, 1)):
        mesh = mesh or s.m
        for v, t in cut(poly):
            e = .01; y = s.Y(v[:, 0], v[:, 1]); dx = (s.Y(v[:, 0] + e, v[:, 1]) - s.Y(v[:, 0] - e, v[:, 1])) / (2 * e); dz = (s.Y(v[:, 0], v[:, 1] + e) - s.Y(v[:, 0], v[:, 1] - e)) / (2 * e)
            for sg in (1, -1):
                n = np.stack([-dx, sg * np.ones(len(v)), np.clip(-dz, -.6, .6)], 1); n /= np.linalg.norm(n, axis=1, keepdims=True); mesh.add(np.stack([v[:, 0], sg * (y + off), v[:, 1]], 1), n, v, t, (mat, 0), col)
    def outline(s, n=5):
        """Densified, corner-rounded outline."""
        p = np.array([q[:2] for q in s.prof]); t = [q[2] for q in s.prof]; out, tag = [], []
        for i in range(len(p) - 1):
            a, b = p[i], p[i + 1]; l = np.linalg.norm(b - a); r = min(.05, l * .28); d = (b - a) / l; k = 2 if LOD else max(2, int(l / .12))
            for q in np.linspace(r if i else 0, l - (r if i < len(p) - 2 else 0), k): out.append(a + d * q); tag.append(t[i])
        return np.array(out), tag
    def build(s):
        o, tag = s.outline(); s.o, s.tag = o, tag; d = np.gradient(o, axis=0); nr = np.stack([-d[:, 1], d[:, 0]], 1); nr /= np.linalg.norm(nr, axis=1, keepdims=True) + 1e-9
        if nr[len(nr) // 2][1] < 0: nr = -nr
        s.nr = nr; v = np.linspace(-1, 1, 5 if LOD else 13); y = s.Y(o[:, 0], o[:, 1])[:, None] * v[None]; bul = np.where(np.abs(nr[:, 0]) > .8, .085, np.where(np.array([t == "g" for t in tag]), .06, .035))[:, None] * (1 - v[None] ** 2)
        s.P = np.stack([o[:, 0:1] + nr[:, 0:1] * bul, y, o[:, 1:2] + nr[:, 1:2] * bul], -1); s.v = v
        ci = {"p": PAINT, "g": PAINT, "t": TRIM, "r": PAINT}
        i = 0
        while i < len(o) - 1:                       # contiguous runs share normals
            j = i
            while j < len(o) - 1 and tag[j] == tag[i]: j += 1
            for a, b in (((i, i + 1), (j - 1, j)) if tag[i] == "g" and not LOD else ((i, j),)):   # detailed bodies have a real opening behind the screen glass
                m = s.P[a:b + 1]; s.m.grid(m, np.stack([m[..., 1], m[..., 0]], -1), (ci[tag[i]], 0), out=(nr[(i + j) // 2][0], 0, nr[(i + j) // 2][1]))
            if tag[i] == "g" and not LOD: s.patch(i + 1, j - 1, -1, 1, PAINT, 0., holes=(-.9, .9))
            if tag[i] == "g": s.patch(i + 1, j - 1, -.9, .9, GLASS, .006, s.gm); s.patch(i + 1, j - 1, -.915, .915, TRIM, .003, holes=(-.885, .885))
            i = j
        sil = Polygon([*o]).buffer(0); arch = unary_union([Point(x, s.wr * .98).buffer(s.wr * 1.2, 4 if LOD else 24) for x in (s.fx, s.rx)] + [box(x - s.wr * 1.2, -1, x + s.wr * 1.2, s.wr * .9) for x in (s.fx, s.rx)])
        W = unary_union([Polygon(w).buffer(-.02).buffer(.02) for w in s.win]) if s.win else Polygon(); body = sil.difference(arch).difference(W.buffer(.0)); s.side(body, PAINT)
        if s.trim_z: s.side(body.intersection(box(-9, 0, 9, s.trim_z)), TRIM, .006)
        for w in s.win: q = Polygon(w).buffer(-.02).buffer(.02); s.side(q, GLASS, -.012, s.gm); LOD or s.side(q.difference(q.buffer(-.022)), TRIM, .002)
        for x in (() if LOD else s.doors): s.side(box(x - .004, s.gc + .1, x + .004, s.belt - .01).intersection(body), TRIM, .002, col=(.3, .3, .3, 1)); s.side(box(x + .06, s.belt - .13, x + .2, s.belt - .105).intersection(body), TRIM, .022)
        if not LOD: s.side(box(s.rx + .3, s.belt - .20, s.fx - .3, s.belt - .194).intersection(body), TRIM, .0015, col=(.35, .35, .35, 1))
        for x in (s.fx, s.rx):                      # arch liners and lips
            if LOD: break
            a = np.linspace(-.35, np.pi + .35, 22); r = s.wr * 1.2; c = np.stack([x + r * np.cos(a), s.wr * .98 + r * np.sin(a)], 1)
            for sg in (1, -1):
                yo = s.Y(c[:, 0], c[:, 1]); G = np.stack([np.stack([c[:, 0], sg * yo, c[:, 1]], 1), np.stack([c[:, 0], sg * (yo - .32), c[:, 1]], 1)], 1); s.m.grid(G, np.zeros((22, 2, 2)), (TRIM, 0), (.25, .25, .25, 1), out=(0, 0, -1))
                f = np.vstack([[x, sg * (s.hw - .36), s.wr], np.stack([c[:, 0], np.full(22, sg * (s.hw - .36)), c[:, 1]], 1)]); s.m.add(f, (0, sg, 0), (0, 0), [[0, q + 1, q + 2] for q in range(21)], (TRIM, 0), (.15, .15, .15, 1))
        s.m.box((0, 0, s.gc + .02), (s.L / 2 - .22, s.hw - .13, .02), uv2=(TRIM, 0), col=(.2, .2, .2, 1))
        for sg in (1, -1):                          # door mirrors
            x = s.win[0][0][0] - .16 if s.win else s.fx - .4; s.m.box((x, sg * (s.hw + .055), s.belt + .06), (.045, .095, .062), uv2=(PAINT, 0)); s.m.box((x - .047, sg * (s.hw + .055), s.belt + .06), (.003, .082, .05), uv2=(METAL, 1))
    def zrow(s, z, front=True):
        """Index of the outline sample at height z on the nose or the tail."""
        h = len(s.o) // 4; r = range(0, h * 2) if front else range(len(s.o) - 1, h * 2, -1); return min(r, key=lambda i: abs(s.o[i][1] - z) + 3 * abs(abs(s.o[i][0]) - s.L / 2))
    def patch(s, i0, i1, v0, v1, mat, off=.006, mesh=None, col=(1, 1, 1, 1), holes=None, uv=False):
        mesh = mesh or s.m; i0, i1 = min(i0, i1), max(i0, i1); i1 = max(i1, i0 + 1); rng = [(v0, v1)] if holes is None else [(v0, holes[0]), (holes[1], v1)]
        for a, b in rng:
            vv = np.linspace(a, b, max(2, int(abs(b - a) * 10) + 1)); Q = np.stack([[np.interp(vv, s.v, s.P[i][:, c]) for c in range(3)] for i in range(i0, i1 + 1)]).transpose(0, 2, 1); n = s.nr[i0:i1 + 1]; Q[..., 0] += n[:, 0:1] * off; Q[..., 2] += n[:, 1:2] * off
            U = np.stack(np.meshgrid(np.linspace(0, 1, len(vv)), np.linspace(1, 0, len(Q))), -1); mesh.grid(Q, U, (mat, 0), col, out=(n.mean(0)[0], 0, n.mean(0)[1]))
    def rectf(s, z0, z1, v0, v1, mat, front=True, off=.008, col=(1, 1, 1, 1)):
        """Flush panel on nose/tail between two heights: interpolated, so it is exact regardless of outline sampling."""
        idx = [i for i in range(len(s.o)) if (s.o[i][0] > 0) == front and abs(s.nr[i][0]) > (.10 if front else .45) and s.o[i][1] < s.belt + .03]; idx.sort(key=lambda i: s.o[i][1]); zs = np.array([s.o[i][1] for i in idx]); vv = np.linspace(v0, v1, 3 if LOD else max(2, int(abs(v1 - v0) * 8) + 2)); rows = []; nz = 2 if LOD else 4
        for z in np.linspace(z0, z1, nz):
            k = np.clip(np.searchsorted(zs, z), 1, len(zs) - 1); t = np.clip((z - zs[k-1]) / (zs[k] - zs[k-1] + 1e-9), 0, 1); q = s.P[idx[k-1]] * (1 - t) + s.P[idx[k]] * t; nn = s.nr[idx[k-1]] * (1 - t) + s.nr[idx[k]] * t; nn = nn / np.linalg.norm(nn); rows.append(np.stack([np.interp(vv, s.v, q[:, 0]) + nn[0] * off, np.interp(vv, s.v, q[:, 1]), np.interp(vv, s.v, q[:, 2]) + nn[1] * off], 1))
        U = np.stack(np.meshgrid(np.linspace(0, 1, len(vv)) if not front else np.linspace(0, 1, len(vv)), np.linspace(1, 0, nz)), -1); s.m.grid(np.array(rows), U, (mat, 0), col, out=(1 if front else -1, 0, 0))
    def face(s, hz, lz, grille=None, tz=None, tl=(.55, .97), hl=(.52, .96), pz=(.30, .41), rpz=(.62, .73), bumper=None, slats=3):
        """hz headlight z-range, lz lower intake range, grille (z0,z1,v), tz tail-lamp range."""
        for sg, ind in ((1, INDL), (-1, INDR)):
            R = lambda a, b: (sg * a, sg * b) if sg > 0 else (-b, -a)
            s.rectf(hz[0] - .008, hz[1] + .008, *R(hl[0] - .012, hl[1] + .008), TRIM, off=.004); s.rectf(*hz, *R(hl[0], hl[1] - .12), HEAD); s.rectf(*hz, *R(hl[1] - .115, hl[1]), ind)
            t = tz; s.rectf(t[0] - .008, t[1] + .008, *R(tl[0] - .012, tl[1] + .008), TRIM, False, .004); m = (t[0] + t[1]) / 2; s.rectf(m, t[1], *R(*tl), TAIL, False); s.rectf(t[0], m - .004, *R(tl[0] + (tl[1] - tl[0]) * .45, tl[1]), ind, False); s.rectf(t[0], m - .004, *R(tl[0], tl[0] + (tl[1] - tl[0]) * .43), REV, False)
        if grille:
            s.rectf(grille[0], grille[1], -grille[2], grille[2], TRIM, off=.004, col=(.35, .35, .35, 1))
            for z in ([] if LOD else np.linspace(grille[0], grille[1], slats + 2)[1:-1]): s.rectf(z - .006, z + .006, -grille[2], grille[2], METAL, off=.014)
        s.rectf(*lz, -.62, .62, TRIM, off=.004, col=(.25, .25, .25, 1))
        if bumper: s.rectf(*bumper, -1, 1, TRIM, off=.012); s.rectf(*bumper, -1, 1, TRIM, False, .012)
        s.rectf(*pz, -.30, .30, PLATE, off=.02); s.rectf(*rpz, -.30, .30, PLATE, False, .012)
    def cabin(s, seats=((.0, .36), (.0, -.36)), rear=True, dashx=None):
        """Detailed interior, left-hand drive. Returns driver eye, wheel centre, gauge centre."""
        m = Mesh(); hw = s.hw - .10; wx = s.win[0][0][0]; dx = dashx if dashx is not None else wx - .20; zb = s.belt; g = (.30, .29, .28, 1); dk = (.13, .13, .135, 1); hx = dx - .62; fl = s.gc + .09
        m.box((0, 0, fl), (s.L * .30, hw, .02), uv2=(CABIN, 0), col=(.12, .12, .12, 1))
        t = np.linspace(0, 1, 13); cs = np.array([(dx + .42, zb - .02), (dx + .1, zb + .015), (dx, zb - .01), (dx - .05, zb - .06), (dx - .055, zb - .16), (dx - .02, zb - .24), (dx + .02, zb - .36), (dx + .1, zb - .42)]); y = np.linspace(-hw, hw, 9); G = np.stack([np.stack([np.full(9, x), y, np.full(9, z)], 1) for x, z in cs]); m.grid(G, G[..., :2] * 2, (CABIN, 0), dk, out=(-.4, 0, 1))
        dy = .36 * s.hw / .82; b = np.array([(dx + .10, zb + .01), (dx + .06, zb + .075), (dx - .02, zb + .085), (dx - .085, zb + .06), (dx - .085, zb + .052), (dx - .02, zb + .06)]); yy = np.linspace(-.21, .21, 9); G = np.stack([np.stack([np.full(9, x), dy + yy, z - .035 * (yy / .21) ** 2 * (z - zb + .04) / .1], 1) for x, z in b]); m.grid(G, G[..., :2] * 2, (CABIN, 0), dk, out=(0, 0, 1))
        gc = np.array([dx - .035, dy, zb - .008]); m.quad(gc + (.02, .185, -.06), gc + (.02, -.185, -.06), gc + (.05, -.185, .06), gc + (.05, .185, .06), ((0, 1), (1, 1), (1, 0), (0, 0)), (GAUGE, 0), n=(-1, 0, .2))
        m.box((dx - .055, 0, zb - .20), (.012, .13, .13), uv2=(CABIN, 0), col=(.09, .09, .09, 1))         # centre stack
        for q in (-.07, 0, .07): m.tube([(dx - .066, q, zb - .285), (dx - .09, q, zb - .285)], .019, 12, (CAB2, 0), (.5, .5, .5, 1), cap=True)
        m.box((dx - .069, 0, zb - .155), (.003, .085, .026), uv2=(CAB2, 0), col=(.05, .09, .10, 1)); m.box((dx - .068, 0, zb - .215), (.003, .085, .018), uv2=(CAB2, 0), col=(.2, .2, .2, 1))
        for q in (-hw + .1, -.09, .09, hw - .1):
            for k in range(4): m.box((dx - .058, q, zb - .055 - k * .016), (.008, .062, .003), uv2=(CAB2, 0), col=(.06, .06, .06, 1))
        m.box((dx - .5, 0, fl + .12), (.42, .09, .11), uv2=(CABIN, 0), col=dk); m.tube([(dx - .32, 0, fl + .2), (dx - .36, 0, fl + .40)], .010, 8, (METAL, 0)); m.box((dx - .362, 0, fl + .42), (.022, .022, .032), uv2=(CABIN, 0), col=(.05, .05, .05, 1)); m.box((dx - .68, .0, fl + .26), (.13, .016, .014), .0, uv2=(CABIN, 0), col=dk)
        rows = [hx] + ([hx - .82] if rear else [])
        for r, x0 in enumerate(rows):
            for sy in ((dy, -dy) if r == 0 else (dy, -dy, 0)):
                w = .235 if sy or r == 0 else .16
                for (cx, cz, l, th, an) in ((x0, fl + .27, .25, .075, .10), (x0 - .31, fl + .58, .30, .065, 1.36 + .30), (x0 - .40, zb + .17, .085, .045, 1.70)):
                    ww = w if cz < zb + .1 else .125; a = np.linspace(0, 2 * np.pi, 15); e = np.stack([l * np.sign(np.cos(a)) * np.abs(np.cos(a)) ** .5, th * np.sign(np.sin(a)) * np.abs(np.sin(a)) ** .6], 1); yy = np.array([-1, -.93, -.6, 0, .6, .93, 1]); sc = np.array([.55, .9, 1.06, .96, 1.06, .9, .55])
                    G = np.zeros((7, 15, 3)); ca, sa = np.cos(an), np.sin(an); G[..., 0] = cx + (e[:, 0] * ca - e[:, 1] * sa)[None] * (1 - (1 - sc[:, None]) * .3); G[..., 2] = cz + (e[:, 0] * sa + e[:, 1] * ca)[None] * sc[:, None]; G[..., 1] = sy + yy[:, None] * ww; m.grid(G, G[..., [0, 1]] * 4, (CABIN, 1), g, flip=False); n = m.N[-1]; ctr = np.array([cx, sy, cz])
                    if ((m.P[-1] - ctr) * n).sum() < 0: m.N[-1] = -n; m.I[-1] = m.I[-1][:, [0, 2, 1]]
        for sg in (1, -1):
            m.box((dx - .75, sg * (hw + .01), fl + .28), (.95, .02, zb - fl - .29), uv2=(CABIN, 0), col=(.22, .21, .20, 1)); m.box((dx - .55, sg * (hw - .03), zb - .22), (.24, .035, .022), uv2=(CABIN, 0), col=dk); m.box((dx - .28, sg * (hw - .015), zb - .13), (.05, .01, .012), uv2=(METAL, 0))
        m.box((dx - .12, 0, s.H - .135), (.012, .115, .034), uv2=(CABIN, 0), col=(.06, .06, .06, 1)); m.tube([(dx - .06, 0, s.H - .06), (dx - .12, 0, s.H - .125)], .006, 6, (CABIN, 0), dk)
        for q in (.46, -.46): m.box((dx - .07, q * s.hw / .8, s.H - .085), (.075, .17, .008), uv2=(CABIN, 0), col=(.42, .41, .39, 1))
        st = Mesh(); a = np.linspace(0, 2 * np.pi, 41); st.tube(np.stack([0 * a, .182 * np.cos(a), .182 * np.sin(a)], 1), .0145, 10, (CABIN, 1), (.07, .07, .07, 1)); st.box((.012, 0, 0), (.02, .055, .05), uv2=(CABIN, 0), col=(.08, .08, .08, 1))
        for q in (0, np.pi, -np.pi / 2): st.tube([(.012, .04 * np.cos(q), .04 * np.sin(q)), (0, .175 * np.cos(q), .175 * np.sin(q))], [.022, .012], 8, (CABIN, 0), (.09, .09, .09, 1))
        G = lambda p: [float(p[0]), float(p[1]), float(p[2])]; return m, st, dict(eye=G((hx - .10, dy, min(s.H - .20, zb + .30))), wheel=G((dx - .22, dy, zb - .165)), gauge=G(gc), mirror=G((dx - .134, 0, s.H - .135)))
def wheel(r, w=.185, spokes=5, steel=False):
    m = Mesh(); pr = np.array([(r * .62, -w / 2 + .01), (r * .70, -w / 2), (r * .93, -w / 2), (r * .985, -w / 2 + .022), (r, -w / 4), (r, w / 4), (r * .985, w / 2 - .022), (r * .93, w / 2), (r * .70, w / 2), (r * .62, w / 2 - .01)]); a = np.linspace(0, 2 * np.pi, 33)
    G = np.stack([np.stack([p[0] * np.cos(a), np.full(33, p[1]), p[0] * np.sin(a)], 1) for p in pr]); m.grid(G, np.zeros((10, 33, 2)), (TYRE, 0), (.5, .5, .5, 1), out=None); 
    if (m.P[-1] * np.array([1, 0, 1]) * m.N[-1]).sum() < 0: m.N[-1] = -m.N[-1]; m.I[-1] = m.I[-1][:, [0, 2, 1]]
    for sg in (1, -1):
        y = sg * (w / 2 - .035); rr = r * .64; d = np.stack([rr * np.cos(a), np.full(33, y), rr * np.sin(a)], 1); m.add(np.vstack([[0, y, 0], d]), (0, sg, 0), (0, 0), [[0, i + 1, i + 2] for i in range(32)], (TRIM if not steel else METAL, 0), (.3, .3, .3, 1) if not steel else (.75, .75, .75, 1))
        o = np.stack([np.stack([q * np.cos(a), np.full(33, sg * (w / 2 - e)), q * np.sin(a)], 1) for q, e in ((r * .655, .012), (r * .60, .012), (r * .57, .035))]); m.grid(o, np.zeros((3, 33, 2)), (METAL, 0), out=(0, sg, 0)); m.tube([(0, sg * .03, 0), (0, sg * (w / 2 - .012), 0)], r * .15, 12, (METAL, 0), cap=True)
        for k in range(spokes * (1 if not steel else 0)):
            t = 2 * np.pi * k / spokes; c, q = np.cos(t), np.sin(t); u = np.array([c, 0, q]); v = np.array([-q, 0, c]); yv = np.array([0, sg * (w / 2 - .016), 0]); m.quad(u * r * .1 - v * .035 + yv, u * r * .1 + v * .035 + yv, u * r * .62 + v * .022 + yv, u * r * .62 - v * .022 + yv, uv2=(METAL, 0), n=(0, sg, 0))
    return m
P_, G_, T_ = "p", "g", "t"
def fleet():
    F = {}
    # compact sedan (1980s-derived supermini; Pride class)
    F["sedan_s"] = Car(3.94, 1.605, 1.455, 2.345, .73, [(.10, .20, P_), (.0, .30, P_), (.0, .52, P_), (.05, .70, P_), (.13, .765, P_), (.98, .90, G_), (1.62, 1.40, P_), (1.80, 1.45, P_), (2.55, 1.455, P_), (2.72, 1.42, G_), (3.18, .985, P_), (3.80, .95, P_), (3.90, .88, P_), (3.94, .52, P_), (3.94, .32, P_), (3.86, .20, P_)], .90, [[(1.10, .915), (1.68, 1.365), (2.00, 1.385), (2.00, .915)], [(2.07, .915), (2.07, 1.385), (2.52, 1.375), (2.92, 1.0), (2.92, .925)]], .273, doors=(1.12, 2.035))
    F["sedan_s"].face((.565, .69), (.24, .33), (.60, .68, .42), (.62, .82), rpz=(.42, .53), pz=(.36, .47), bumper=(.36, .50))
    # compact hatch (206 class)
    F["hatch"] = Car(3.84, 1.652, 1.432, 2.442, .75, [(.14, .19, P_), (.02, .30, P_), (.0, .48, P_), (.06, .62, P_), (.24, .74, P_), (.98, .935, G_), (1.78, 1.38, P_), (2.0, 1.43, P_), (2.95, 1.41, P_), (3.30, 1.36, G_), (3.62, .98, P_), (3.76, .90, P_), (3.84, .56, P_), (3.84, .34, P_), (3.74, .20, P_)], .93, [[(1.20, .95), (1.84, 1.345), (2.22, 1.365), (2.22, .95)], [(2.29, .95), (2.29, 1.365), (2.90, 1.35), (3.20, 1.13), (3.12, 1.0)]], .29, doors=(1.24, 2.255))
    F["hatch"].face((.60, .74), (.22, .36), (.50, .545, .34), (.72, .93), hl=(.42, .96), tl=(.70, .98), rpz=(.60, .71), pz=(.37, .48), slats=1)
    # mid-size sedans (405/Pars and Samand classes)
    F["sedan_m"] = Car(4.41, 1.714, 1.406, 2.669, .82, [(.12, .19, P_), (.0, .30, P_), (.0, .52, P_), (.04, .66, P_), (.14, .725, P_), (1.12, .885, G_), (1.92, 1.355, P_), (2.10, 1.40, P_), (2.86, 1.406, P_), (3.04, 1.37, G_), (3.62, .985, P_), (4.26, .955, P_), (4.36, .88, P_), (4.41, .54, P_), (4.41, .32, P_), (4.30, .19, P_)], .895, [[(1.28, .915), (1.98, 1.325), (2.30, 1.345), (2.30, .915)], [(2.37, .915), (2.37, 1.345), (2.86, 1.335), (3.10, 1.17), (3.10, .915)], [(3.15, .93), (3.15, 1.13), (3.38, .98)]], .30, doors=(1.36, 2.335), trim_z=.27)
    F["sedan_m"].face((.555, .66), (.22, .33), (.575, .65, .44), (.68, .83), hl=(.47, .97), tl=(.48, .97), rpz=(.42, .53), pz=(.36, .47), bumper=(.36, .47))
    F["sedan_l"] = Car(4.50, 1.72, 1.46, 2.67, .86, [(.16, .19, P_), (.02, .30, P_), (.0, .50, P_), (.06, .68, P_), (.24, .79, P_), (1.16, .945, G_), (1.90, 1.41, P_), (2.10, 1.455, P_), (2.95, 1.455, P_), (3.16, 1.41, G_), (3.74, 1.045, P_), (4.32, 1.01, P_), (4.44, .92, P_), (4.50, .56, P_), (4.50, .33, P_), (4.38, .19, P_)], .945, [[(1.32, .965), (1.97, 1.375), (2.34, 1.395), (2.34, .965)], [(2.41, .965), (2.41, 1.395), (2.95, 1.385), (3.34, 1.12), (3.34, .985)]], .305, doors=(1.40, 2.375))
    F["sedan_l"].face((.60, .75), (.22, .36), (.60, .72, .32), (.70, .90), hl=(.42, .97), tl=(.56, .98), rpz=(.60, .71), pz=(.38, .49), slats=4)
    # compact SUV
    F["suv"] = Car(4.47, 1.84, 1.68, 2.67, .88, [(.16, .24, T_), (.03, .38, P_), (.0, .62, P_), (.06, .86, P_), (.26, .985, P_), (1.10, 1.10, G_), (1.78, 1.60, P_), (2.02, 1.665, P_), (3.55, 1.655, P_), (3.95, 1.60, G_), (4.22, 1.14, P_), (4.38, 1.04, P_), (4.47, .70, P_), (4.45, .42, T_), (4.32, .25, T_)], 1.08, [[(1.32, 1.10), (1.90, 1.57), (2.34, 1.595), (2.34, 1.10)], [(2.42, 1.10), (2.42, 1.595), (3.18, 1.58), (3.24, 1.12)], [(3.31, 1.13), (3.28, 1.575), (3.62, 1.55), (3.80, 1.28), (3.70, 1.16)]], .345, gc=.21, tumble=.26, doors=(1.38, 2.38), trim_z=.42)
    F["suv"].face((.76, .89), (.30, .46), (.62, .88, .40), (.88, 1.05), hl=(.46, .97), tl=(.56, .98), rpz=(.74, .85), pz=(.48, .59), slats=6)
    # light pickup (Zamyad class) and delivery van
    F["pickup"] = Car(4.70, 1.69, 1.62, 2.65, .78, [(.06, .28, T_), (.0, .36, T_), (.0, .54, P_), (.02, .92, P_), (.12, .985, P_), (1.05, 1.06, G_), (1.42, 1.55, P_), (1.55, 1.61, P_), (2.18, 1.62, P_), (2.26, 1.57, G_), (2.32, 1.06, P_), (2.36, 1.02, P_), (4.68, 1.02, P_), (4.70, .5, T_), (4.62, .34, T_)], 1.05, [[(1.30, 1.075), (1.52, 1.52), (2.12, 1.54), (2.12, 1.075)]], .34, gc=.26, tumble=.16, doors=(1.25, 2.2))
    F["pickup"].face((.70, .87), (.40, .50), (.68, .90, .52), (.62, .88), tl=(.84, .97), rpz=(.52, .62), pz=(.40, .50), slats=4)
    F["pickup"].m.box((-1.15, 0, .80), (1.12, .72, .30), uv2=(CABIN, 0), col=(.05, .05, .05, 1), faces="Z")
    F["van"] = Car(4.9, 1.80, 2.25, 2.7, .95, [(.08, .22, T_), (.0, .40, T_), (.02, .70, P_), (.22, .98, P_), (.62, 1.14, G_), (1.30, 1.95, P_), (1.62, 2.2, P_), (4.80, 2.25, P_), (4.90, 2.1, P_), (4.90, .40, T_), (4.80, .25, T_)], 1.12, [[(.98, 1.15), (1.48, 1.80), (2.05, 1.82), (2.05, 1.15)]], .33, gc=.22, tumble=.08, doors=(1.0, 2.1, 3.3))
    F["van"].face((.72, .90), (.34, .50), (.60, .68, .4), (.95, 1.30), tl=(.88, .98), rpz=(.60, .71), pz=(.45, .56))
    # 12 m city / BRT bus
    wn = [[(.55 + i * 1.62, 1.10), (.55 + i * 1.62, 2.35), (2.05 + i * 1.62, 2.35), (2.05 + i * 1.62, 1.10)] for i in range(7)]
    F["bus"] = Car(12.0, 2.55, 3.10, 5.9, 2.7, [(.06, .28, T_), (.0, .42, P_), (.0, .98, G_), (.14, 2.50, P_), (.20, 2.95, P_), (.55, 3.10, P_), (11.7, 3.10, P_), (11.95, 2.95, P_), (12.0, 2.55, G_), (12.0, 1.6, P_), (12.0, .45, T_), (11.94, .28, T_)], 1.0, wn, .48, gc=.28, tumble=.035, doors=(.5, 5.4, 6.6))
    F["bus"].face((.58, .74), (.36, .46), None, (.75, 1.15), tl=(.86, .97), hl=(.62, .95), rpz=(.52, .62), pz=(.44, .54)); F["bus"].rectf(2.62, 2.88, -.62, .62, HEAD, off=.03, col=(.9, .45, .1, 1)); F["bus"].m.box((-1.5, 0, 3.2), (1.6, .8, .12), uv2=(PAINT, 0))
    return F
def simple_wheel(r, w):
    m = Mesh(); a = np.linspace(0, 2 * np.pi, 11); G = np.stack([np.stack([r * np.cos(a), np.full(11, y), r * np.sin(a)], 1) for y in (-w / 2, w / 2)]); m.grid(G, np.zeros((2, 11, 2)), (TYRE, 0), (.5, .5, .5, 1))
    for sg in (1, -1):
        for q, mt, e in ((1, TYRE, 0), (.62, METAL, .004)): d = np.stack([q * r * np.cos(a), np.full(11, sg * (w / 2 + e)), q * r * np.sin(a)], 1); m.add(d, (0, sg, 0), (0, 0), [[0, i, i + 1] for i in range(1, 9)], (mt, 0), (.5, .5, .5, 1))
    return m
def moto(rider=True):
    """125 cc delivery motorcycle with rider."""
    m = Mesh(); bk = (.12, .12, .12, 1); 
    for x in (.63, -.62):
        w = wheel(.29, .085, 5)
        for i in range(len(w.P)): m.add(w.P[i] + [x, 0, .29], w.N[i], w.U[i], w.I[i] - w.I[i].min(), w.V[i], w.C[i], orient=False)
    m.tube([(.63, .07, .29), (.42, .06, .98)], .02, 8, (METAL, 0)); m.tube([(.63, -.07, .29), (.42, -.06, .98)], .02, 8, (METAL, 0)); m.tube([(.38, -.34, 1.02), (.44, -.1, .99), (.44, .1, .99), (.38, .34, 1.02)], .014, 8, (TRIM, 0)); m.tube([(.4, 0, .85), (.05, 0, .38), (-.25, 0, .42), (-.62, 0, .3)], .03, 8, (TRIM, 0), bk)
    a = np.linspace(0, 2 * np.pi, 13)
    def blob(c, r, mat, col): 
        t = np.linspace(0, np.pi, 9); G = np.stack([np.stack([c[0] + r[0] * np.cos(q) * np.ones(13), c[1] + r[1] * np.sin(q) * np.cos(a), c[2] + r[2] * np.sin(q) * np.sin(a)], 1) for q in t]); m.grid(G, np.zeros((9, 13, 2)), (mat, 0), col)
        if ((m.P[-1] - np.array(c)) * m.N[-1]).sum() < 0: m.N[-1] = -m.N[-1]; m.I[-1] = m.I[-1][:, [0, 2, 1]]
    blob((.14, 0, .80), (.27, .13, .13), PAINT, (1, 1, 1, 1)); blob((-.28, 0, .78), (.36, .13, .06), TRIM, bk); m.box((.02, 0, .42), (.17, .12, .14), uv2=(METAL, 0), col=(.5, .5, .5, 1)); m.box((-.66, 0, 1.03), (.22, .23, .22), uv2=(PAINT, 0)); m.tube([(.05, -.14, .35), (-.7, -.16, .38)], .035, 8, (METAL, 0)); blob((.53, 0, .88), (.06, .09, .09), HEAD, (1, 1, 1, 1)); m.box((-.89, 0, .82), (.015, .06, .03), uv2=(TAIL, 0)); m.box((-.905, 0, .68), (.004, .09, .055), uv2=(PLATE, 0))
    if not rider: return m
    cl = (.16, .20, .28, 1); blob((-.14, 0, 1.12), (.14, .20, .33), CABIN, cl); blob((.0, 0, 1.58), (.135, .12, .145), PAINT, (.4, .4, .4, 1)); blob((.075, 0, 1.56), (.07, .09, .07), GLASS, (1, 1, 1, 1))
    for y in (1, -1): m.tube([(-.1, y * .19, 1.33), (.08, y * .27, 1.12), (.36, y * .30, 1.04)], [.06, .05, .04], 8, (CABIN, 0), cl, cap=True); m.tube([(-.2, y * .1, .84), (.2, y * .17, .80), (.06, y * .17, .36)], [.09, .075, .05], 8, (CABIN, 0), (.10, .10, .12, 1), cap=True)
    return m
def person(cloth, trs, skin=(.72, .52, .40, 1), scarf=None, stride=.22):
    m = Mesh(); a = np.linspace(0, 2 * np.pi, 11)
    def blob(c, r, col):
        t = np.linspace(0, np.pi, 8); G = np.stack([np.stack([c[0] + r[0] * np.sin(q) * np.cos(a), c[1] + r[1] * np.sin(q) * np.sin(a), c[2] + r[2] * np.cos(q) * np.ones(11)], 1) for q in t]); m.grid(G, np.zeros((8, 11, 2)), (CABIN, 0), col)
        if ((m.P[-1] - np.array(c)) * m.N[-1]).sum() < 0: m.N[-1] = -m.N[-1]; m.I[-1] = m.I[-1][:, [0, 2, 1]]
    ln = .48 if scarf else .30
    for y in (1, -1): m.tube([(0, y * .085, .92), (y * stride * .55, y * .085, .50), (y * stride, y * .085, .09)], [.085, .06, .045], 7, (CABIN, 0), trs); m.box((y * stride + .05, y * .085, .045), (.13, .045, .045), uv2=(CABIN, 0), col=(.06, .05, .05, 1)); m.tube([(0, y * .20, 1.40), (-y * .08, y * .25, 1.14), (-y * .18 + .06, y * .24, .92)], [.055, .045, .035], 7, (CABIN, 0), cloth, cap=True)
    m.tube([(0, 0, 1.46 - ln - .28), (0, 0, 1.0), (0, 0, 1.25), (0, 0, 1.42), (0, 0, 1.48)], [.19 if scarf else .16, .16, .18, .17, .06], 11, (CABIN, 0), cloth, cap=True); blob((.01, 0, 1.63), (.095, .08, .12), skin); blob((-.02, 0, 1.665), (.10, .092, .11), scarf or (.07, .055, .05, 1)); 
    if scarf: blob((-.01, 0, 1.50), (.11, .12, .10), scarf)
    return m
if __name__ == "__main__":
    out = {}; q = lambda v: [float(v[0]), float(v[1]), float(v[2])]
    for n, c in fleet().items():
        d = {"body": c.m.arrays(), "glass": c.gm.arrays(), "L": c.L, "W": c.hw * 2, "H": c.H, "wb": float(c.wb), "fx": float(c.fx), "rx": float(c.rx), "wr": c.wr, "wheel": wheel(c.wr, .28 if n == "bus" else .20 if n in ("suv", "pickup") else .175, steel=n in ("pickup", "van", "bus")).arrays()}
        if n in ("sedan_s", "hatch", "sedan_m", "sedan_l", "suv"):
            m, st, a = c.cabin(); d.update(cabin=m.arrays(), steer=st.arrays(), anchors=a)
        out[n] = d; print(n, sum(map(len, c.m.I)) + sum(map(len, c.gm.I)), "tris")
    LOD = 1
    for n, c in fleet().items():
        m = Mesh(); w = simple_wheel(c.wr, .19)
        for src, off in [(c.m, (0, 0, 0)), (c.gm, (0, 0, 0))] + [(w, (x, sg * (c.hw - .11), c.wr)) for x in (c.fx, c.rx) for sg in (1, -1)]:
            for i in range(len(src.P)): b = src.I[i].min(); m.add(src.P[i] + np.array(off), src.N[i], src.U[i], src.I[i] - b, src.V[i], src.C[i], orient=False)
        out[n]["low"] = m.arrays(); print(n, "low", sum(map(len, m.I)))
    out["moto"] = {"body": moto().arrays(), "park": moto(False).arrays()}; pp = [((.16, .18, .22, 1), (.12, .14, .2, 1), None), ((.45, .42, .36, 1), (.15, .15, .16, 1), None), ((.05, .05, .055, 1), (.06, .06, .06, 1), (.04, .04, .045, 1)), ((.28, .22, .30, 1), (.1, .1, .12, 1), (.42, .20, .24, 1)), ((.50, .52, .55, 1), (.2, .22, .3, 1), None), ((.24, .30, .26, 1), (.12, .12, .12, 1), (.55, .50, .40, 1))]
    out["people"] = [person(a, b, scarf=s).arrays() for a, b, s in pp]; save(OUT + "/vehicles.bin", out)

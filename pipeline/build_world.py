"""Compile source data into chunk meshes, props, lane graph and navigation data (game/data/*.bin)."""
import json, math, os, re, sys, collections, hashlib, numpy as np, shapely, shapely.affinity, mapbox_earcut as earcut
from multiprocessing import Pool
from shapely.geometry import LineString, Point, Polygon, MultiPolygon, box, shape
from shapely.ops import unary_union
from shapely.strtree import STRtree
from PIL import Image, ImageDraw
from meshlib import *; from config import *; from roadnet import *; from make_textures import text, FA, T as TEX
from make_art import layout, uv as auv, ART; layout()
ASPH, WALK, CONC, GRASS, EARTH, PLAZA, ROOF, PAINT, GIRIH = range(9)
TL = dict(girih=10, khatam=11, eslimi=12, bannai=13, dome=14, shamseh=15, gereh10=16, carpet=17)
CH, CELL = 200., 20.
hsh = lambda *a: int(hashlib.md5(repr(a).encode()).hexdigest()[:8], 16) / 0xffffffff
G = {}
def geoms(g): return [q for q in getattr(g, "geoms", [g]) if q.geom_type == "Polygon" and q.area > .02] if g is not None and not g.is_empty else []
def tri(g):
    rings = [np.array(r.coords)[:-1, :2] for r in [g.exterior, *g.interiors]]; v = np.vstack(rings); return v, earcut.triangulate_float64(v, np.cumsum([len(r) for r in rings])).reshape(-1, 3)
def way_poly(net, w):
    p = [net.xy[n] for n in w["nodes"] if n in net.xy]; return Polygon(p).buffer(0) if len(p) > 3 else None

SQUARES = [((0., 0.), 1.)]          # filled from OSM: patterned paving round Enghelab Square and the university gate
def prepare():
    net = Net(); E = net.edges; W = box(*WIN); big = W.buffer(30, join_style=2); T = net.T
    global EQ, EQR
    rb = [w for w in net.W.values() if w["tags"].get("junction") == "roundabout" and "انقلاب" in w["tags"].get("name", "")]; q = Polygon([net.xy[n] for w in rb for n in w["nodes"] if n in net.xy]).convex_hull; EQ = (q.centroid.x, q.centroid.y); EQR = q.exterior.distance(q.centroid) - max(e["w"] for e in E if e["way"] in {i for i, w in net.W.items() if w in rb}) / 2
    gt = next(w for w in net.W.values() if w["tags"].get("name") == "سردر دانشگاه تهران"); g = np.array([net.xy[n] for n in gt["nodes"] if n in net.xy]); print("Enghelab Square centre", np.round(EQ), "island radius", round(EQR, 1), "| gate", np.round(g, 1).tolist(), {k: v for k, v in gt["tags"].items()}, flush=True)
    gc = np.array(LineString(g).convex_hull.centroid.coords[0]); r_ = np.array(LineString(g).minimum_rotated_rectangle.exterior.coords) if LineString(g).convex_hull.area > 1 else None; d = (g[-1] - g[0]) if r_ is None else max((r_[1] - r_[0], r_[2] - r_[1]), key=lambda v: math.hypot(*v)); yaw = math.atan2(d[1], d[0]); j = min(E, key=lambda e: e["ln"].distance(Point(*gc)) if e["cls"] == "primary" else 1e9)["ln"]; j = j.interpolate(j.project(Point(*gc))); yaw += math.pi if (j.x - gc[0]) * -math.sin(yaw) + (j.y - gc[1]) * math.cos(yaw) < 0 else 0
    SQUARES[:] = [(EQ, EQR + 62), (tuple(gc), 24.)]; G["landmarks"] = {"sqdome": (EQ[0], EQ[1] + 1.4, 0., 7.), "utgate": (*gc, yaw, 7.)}; gbox = shapely.affinity.translate(shapely.affinity.rotate(box(-12.5, -3, 12.5, 3), yaw, origin=(0, 0), use_radians=True), *gc)
    print("edges", len(E), "km", round(sum(e["L"] for e in E) / 1000, 2), flush=True)
    # pieces: split every edge into at-grade and graded runs
    flat, walk, ramps = [], [], []
    deg = collections.Counter(n for e in E for n in (e["u"], e["v"]))
    for e in E:
        z = np.abs(e["off"]) > .05; p = e["p"]
        i = 0
        while i < len(p) - 1:
            s = z[i] or z[i + 1]; j = i
            while j < len(p) - 1 and (z[j] or z[j + 1]) == s: j += 1
            q = p[i:j + 1]
            if s: ramps.append(dict(e=e, a=i, b=j, p=q, z=e["z"][i:j+1], off=e["off"][i:j+1], poly=LineString(q).buffer(e["w"] / 2, cap_style=2)))
            else:
                l = LineString(q); flat.append(l.buffer(e["w"] / 2, quad_segs=6)); 
                if e["sw"]: walk.append(l.buffer(e["w"] / 2 + e["sw"], cap_style=2 if min(deg[e["u"]], deg[e["v"]]) < 2 else 1, quad_segs=4))
            i = j
    road = unary_union(flat)
    cr = [Point(net.xy[n]).buffer(13) for n, k in deg.items() if k > 2 and n > 0]; cu = unary_union(cr); road = unary_union([road, road.buffer(3.2).buffer(-3.2).intersection(cu)]).intersection(big)
    road = unary_union([Polygon(g.exterior, [h for h in g.interiors if Polygon(h).area > 5]) for g in geoms(road)])
    open_ = unary_union([r["poly"] for r in ramps if not r["e"]["tun"] and r["off"].min() < 0] or [Polygon()]); road = road.difference(open_)
    deck = unary_union([r["poly"] for r in ramps if r["off"].max() > 0] or [Polygon()])
    print("road area", round(road.area), "ramps", len(ramps), flush=True)
    # land cover from OSM
    cover = {GRASS: [], PLAZA: []}; paths = []
    for id, w in net.W.items():
        t = w["tags"]; closed = w["nodes"][0] == w["nodes"][-1]
        if closed and (t.get("leisure") in ("park", "garden", "pitch") or t.get("landuse") in ("grass", "meadow", "forest", "village_green", "flowerbed") or t.get("natural") in ("wood", "scrub", "grassland")): g = way_poly(net, w); cover[GRASS].append(g) if g is not None else 0
        elif closed and (t.get("highway") == "pedestrian" or t.get("place") == "square" or t.get("area:highway")): g = way_poly(net, w); cover[PLAZA].append(g) if g is not None else 0
        elif t.get("highway") in ("footway", "path", "pedestrian", "steps") and t.get("tunnel") in (None, "no") and t.get("bridge") in (None, "no") and t.get("footway") not in ("crossing", "sidewalk"):
            p = [net.xy[n] for n in w["nodes"] if n in net.xy]
            if len(p) > 1 and LineString(p).intersects(W): paths.append(LineString(p).buffer({"pedestrian": 3.}.get(t["highway"], 1.5 if math.hypot(*p[0]) > 330 else 1.9), cap_style=1, quad_segs=2))
    sq = [e for e in E if e["rb"] and math.hypot(*e["p"].mean(0)) < 420]; ring = unary_union([LineString(e["p"]).buffer(.5) for e in sq]); hull = ring.convex_hull; park = hull.difference(road)       # everything inside Azadi's outer ring
    grass = unary_union([g for g in cover[GRASS] if g.intersects(W)] + [park]); tower_pad = box(-27, -41, 27, 41).buffer(6); plaza = unary_union(paths + [g for g in cover[PLAZA] if g.intersects(W) and g.area < 60000] + [tower_pad])
    # buildings
    B = []; fe = json.load(open(f"{RAW}/overture_building.geojson"))["features"]; block = unary_union([gbox, road.buffer(1.0), open_.buffer(1.2), deck.buffer(1.)]); btile = {(i, j): t for i in range(int(WIN[0] // 200) - 1, int(WIN[2] // 200) + 2) for j in range(int(WIN[1] // 200) - 1, int(WIN[3] // 200) + 2) if not (t := shapely.clip_by_rect(block, i * 200 - 1, j * 200 - 1, i * 200 + 201, j * 200 + 201)).is_empty}; rl = STRtree([e["ln"] for e in E]); lost = 0
    for f in fe:
        g = shape(f["geometry"]); pr = f["properties"]
        for k, q in enumerate(getattr(g, 'geoms', [g])):
            q = Polygon([to_local(*c[:2]) for c in q.exterior.coords]).buffer(0)
            if q.is_empty: continue
            ins = q.intersects(W)
            if q.contains(Point(0, 0)): G["tower_fp"] = q; continue
            if q.contains(Point(*EQ)) or (q.area < 60 and q.distance(Point(*gc)) < 16): continue            # modelled as landmarks
            if ins:
                a0 = q.area
                if q.intersects(hull) and q.distance(ring) > 6 and a0 > 400: continue
                x0_, y0_, x1_, y1_ = q.bounds
                for t_ in ((i, j) for i in range(int(x0_ // 200), int(x1_ // 200) + 1) for j in range(int(y0_ // 200), int(y1_ // 200) + 1)): q = q.difference(btile[t_]) if t_ in btile else q
                q = max(geoms(q.buffer(-1.).buffer(1., join_style=2)), key=lambda x: x.area, default=None)
                if q is None or q.area < max(14, .3 * a0): lost += 1; continue
            q = q.simplify(.45); q = shapely.geometry.polygon.orient(Polygon(q.exterior)) if q.geom_type == "Polygon" else None
            if q is None or q.area < 12 or not q.is_valid: continue
            id = pr["id"] + (f"_{k}" if k else ""); c = q.representative_point(); hv = hsh(id, 1); h = pr.get("height"); fl = pr.get("num_floors"); est = not (h or fl); d = 99; cls = "residential"
            if ins and est and q.distance(hull) > 1 and q.area > 330 and pr["sources"][0]["dataset"] != "OpenStreetMap":      # ML footprints merge terraced plots: split to ~12 m frontages (approximation)
                r_ = np.array(q.minimum_rotated_rectangle.exterior.coords); e_ = np.diff(r_, axis=0)[:2]; ln_ = np.hypot(*e_.T); a_ = int(ln_[0] < ln_[1]); n_ = int(ln_[a_] / (10.5 + 4 * hv)); de = 1 - a_
                if n_ > 1 and q.area < 6000:
                    nd = 2 if ln_[de] > 34 else 1; o_ = r_[0]; ua, ub = e_[0], e_[1]; na, nb = (n_, nd) if a_ == 0 else (nd, n_); parts = [Polygon([o_ + ua * i / na + ub * j / nb, o_ + ua * (i + 1) / na + ub * j / nb, o_ + ua * (i + 1) / na + ub * (j + 1) / nb, o_ + ua * i / na + ub * (j + 1) / nb]).intersection(q) for i in range(na) for j in range(nb)]
                    for m_, pt in enumerate(parts):
                        pt = max(geoms(pt), key=lambda x: x.area, default=None)
                        if pt is None or pt.area < 25: continue
                        pt = shapely.geometry.polygon.orient(Polygon(pt.exterior)); cc = pt.representative_point(); near = E[rl.query_nearest(cc)[0]]; hh = hsh(id, m_, "h"); B.append(dict(q=pt, n=(3 + int(hh * 4)) if near["cls"] in ("primary", "trunk", "secondary") and near["ln"].distance(pt) < 25 else [2, 3, 4, 4, 5, 5, 5, 6][int(hh * 7.99)], id=f"{id}/{m_}", est=True, ins=True, cls=near["cls"], c=(cc.x, cc.y), z=float(T(cc.x, cc.y))))
                    continue
            if ins:
                j = rl.query_nearest(c)[0]; near = E[j]; cls = near["cls"]; d = near["ln"].distance(q)
            big_ = q.area > 1400
            if fl: n = int(fl)
            elif ins and q.distance(hull) < 1: n = 1
            elif h: n = max(1, round(h / 3.3))
            elif q.area < 45: n = 1
            elif big_: n = 2 + int(hv * 3)
            elif cls in ("primary", "trunk", "secondary") and d < 25: n = 3 + int(hv * 4)
            else: n = [2, 3, 4, 4, 5, 5, 5, 6][int(hv * 7.99)]
            B.append(dict(q=q, n=min(n, 22), id=id, est=est, ins=ins, cls=cls, c=(c.x, c.y), z=float(T(c.x, c.y))))
    print("buildings", sum(b["ins"] for b in B), "in window,", len(B), "total; dropped on roads:", lost, flush=True)
    bu = unary_union([b["q"] for b in B if b["ins"]]); G.update(net=net, E=E, road=road, open_=open_, ramps=ramps, B=B, bu=bu, deg=deg, hull=hull, deck=deck)
    swk = unary_union(walk).difference(unary_union([road, open_])).intersection(big); nb = bu.buffer(.02)
    mainr = unary_union([e["ln"].buffer(e["w"] / 2 + .1) for e in E if e["cls"] in ("tertiary", "secondary", "residential", "unclassified") and not np.any(e["off"])])
    curb = road.buffer(.16).difference(unary_union([road, open_])); ch = road.buffer(.62).difference(road.buffer(.16)).intersection(mainr.buffer(1.2)).intersection(swk).difference(nb); joob = unary_union([q for q in geoms(ch) if q.area > 2.5])
    rest = big.difference(unary_union([road, open_, curb])); walkp = swk.difference(unary_union([curb, joob, nb])); rest = rest.difference(unary_union([swk, joob, nb]))
    plz = rest.intersection(plaza); rest = rest.difference(plz); gr = rest.intersection(grass); rest = rest.difference(gr); wk2 = walkp.intersection(plaza.intersection(hull)); 
    fore = unary_union([e["ln"].buffer(e["w"] / 2 + (34 if e["cls"] == "primary" else 16), cap_style=2, quad_segs=2) for e in E if e["cls"] in ("primary", "secondary") and math.hypot(*e["p"].mean(0)) > 430]); fc = rest.intersection(fore); rest = rest.difference(fore)      # paved forecourts, not bare soil, along the main streets
    fancy = unary_union([Point(*c).buffer(r_) for c, r_ in SQUARES]); gir = unary_union([walkp, plz, fc]).intersection(fancy); fc = fc.difference(fancy).difference(Point(*EQ).buffer(EQR + 3)); walkp = walkp.difference(fancy); plz = plz.difference(fancy); isl = Point(*EQ).buffer(EQR + 3).difference(unary_union([road, open_, curb])); core = isl.intersection(Point(*EQ).buffer(22.)); gr = unary_union([gr.difference(isl), isl.difference(core)]); rest = rest.difference(isl); gir = unary_union([gir.difference(isl), core])
    G["layers"] = [("girih", gir, GIRIH, .15, (1, 1, 1)), ("road", road, ASPH, 0., (1, 1, 1)), ("walk", walkp, WALK, .15, (1, 1, 1)), ("curb", curb, CONC, .16, (1.1, 1.1, 1.08)), ("joob", joob, CONC, -.38, (.36, .35, .33)), ("plaza", plz, PLAZA, .15, (1, 1, 1)), ("fore", fc, PLAZA, .14, (.93, .92, .90)), ("grass", gr, GRASS, .13, (1, 1, 1)), ("yard", rest, EARTH, .12, (1, 1, 1))]
    G["walkp"] = G_w = unary_union([walkp, gir]); shapely.prepare(G_w); G["treeOK"] = unary_union([gr.buffer(-1.)]); G["joob"] = joob; G["walk"] = unary_union([walkp, gir]); G["raised"] = shapely.prepare(road); return net

def slab(m, col, g, layer, dz, tint, ox, oy):
    """Flat-draped polygon cut on the terrain grid."""
    T = G["net"].T; x0, y0, x1, y1 = g.bounds
    for i in range(int(math.floor(x0 / CELL)), int(math.ceil(x1 / CELL))):
        for j in range(int(math.floor(y0 / CELL)), int(math.ceil(y1 / CELL))):
            for q in geoms(shapely.clip_by_rect(g, i * CELL, j * CELL, (i + 1) * CELL, (j + 1) * CELL)):
                v, t = tri(q); 
                if not len(t): continue
                z = T(v[:, 0], v[:, 1]) + dz; p = np.column_stack([v, z]); m.add(p, (0, 0, 1), v, t, (layer, 0), tint); col.append((np.column_stack([v, z if dz >= 0 else z + .5]), t))
def walls(m, col, g, z0, z1, layer, tint, inner=False, seg=10.):
    """Vertical skirts along polygon rings, facing out of g (or into it)."""
    T = G["net"].T
    for q in geoms(g):
        for r in [q.exterior, *q.interiors]:
            c = np.array(shapely.geometry.polygon.orient(Polygon(r)).exterior.coords) if r is q.exterior else np.array(shapely.geometry.polygon.orient(Polygon(r), -1).exterior.coords)
            for a, b in zip(c[:-1], c[1:]):
                L = math.dist(a, b)
                if L < .02: continue
                n = np.array([b[1] - a[1], a[0] - b[0], 0]) / L * (-1 if inner else 1)
                for k in range(max(1, int(L / seg))):
                    s = max(1, int(L / seg)); p0, p1 = a + (b - a) * k / s, a + (b - a) * (k + 1) / s; za, zb = T(p0[0], p0[1]), T(p1[0], p1[1]); m.quad((*p0, za + z0), (*p1, zb + z0), (*p1, zb + z1), (*p0, za + z1), ((0, 0), (L / s, 0), (L / s, z1 - z0), (0, z1 - z0)), (layer, 0), tint, n)

def mark(m, p, z, off, w, dash=None, c=(1, 1, 1), lift=.015):
    """Painted line at lateral offset; dash=(on,off)."""
    l = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(p, axis=0).T))]); t = np.gradient(p, axis=0); t /= np.linalg.norm(t, axis=1, keepdims=True) + 1e-9; n = np.stack([t[:, 1], -t[:, 0]], 1); runs = [(0, l[-1])] if not dash else [(s, min(s + dash[0], l[-1])) for s in np.arange(0, l[-1], sum(dash))]
    for a, b in runs:
        q = np.unique(np.concatenate([[a], l[(l > a) & (l < b)], [b]]))
        if b - a < .3: continue
        I = lambda v: np.interp(q, l, v); cx, cy, nx, ny, zz = I(p[:, 0]), I(p[:, 1]), I(n[:, 0]), I(n[:, 1]), I(z) + lift; A = np.stack([cx + nx * (off - w / 2), cy + ny * (off - w / 2), zz], 1); Bq = np.stack([cx + nx * (off + w / 2), cy + ny * (off + w / 2), zz], 1); k = len(q); P = np.concatenate([A, Bq]); i = np.arange(k - 1); m.add(P, (0, 0, 1), P[:, :2], np.concatenate([np.stack([i, i+1, i+k+1], 1), np.stack([i, i+k+1, i+k], 1)]), (PAINT, 0), c)

SIGNS, PLATES = [], []
def stations(net):
    """Named metro entrances and fast-bus platforms from the map: [((x, y), kind, name)]. Metro stations without a mapped entrance get one at the station point."""
    out, ent = [], []; nm = lambda t: re.sub(r"\s*-?\s*سامانه.*|^تندرو\s+|^ایستگاه مترو\s+", "", t.get("name:fa") or t.get("name", "")).strip()
    inside = lambda c: WIN[0] + 20 < c[0] < WIN[2] - 20 and WIN[1] + 20 < c[1] < WIN[3] - 20
    obj = [(net.xy[i], n[2]) for i, n in net.N.items() if n[2]]; st = [(c, t) for c, t in obj if t.get("station") == "subway"] + [(tuple(np.mean([net.xy[n] for n in w["nodes"] if n in net.xy], 0)), w["tags"]) for w in net.W.values() if w["tags"].get("station") == "subway" and any(n in net.xy for n in w["nodes"])]
    for c, t in obj:
        if t.get("railway") == "subway_entrance" and inside(c):
            q = min(st, key=lambda o: math.dist(o[0], c), default=None); out.append((c, "metro", nm(q[1]) if q and math.dist(q[0], c) < 450 else nm(t))); ent.append(c)
    for c, t in st:
        if inside(c) and all(math.dist(c, q) > 140 for q in ent): out.append((c, "metro", nm(t))); ent.append(c)
    main = [e for e in net.edges if e["cls"] == "primary" and e["one"]]; ml = STRtree([e["ln"] for e in main])
    for c, t in obj:
        if not (t.get("highway") == "bus_stop" and inside(c)): continue
        i = ml.query_nearest(Point(*c))[0]; e = main[i]; s = e["ln"].project(Point(*c)); a0, a1 = e["ln"].interpolate(max(0, s - 1)), e["ln"].interpolate(s + 1); q = e["ln"].interpolate(s); left = -(a1.y - a0.y) * (c[0] - q.x) + (a1.x - a0.x) * (c[1] - q.y) > 0; d = q.distance(Point(*c))
        if "تندرو" in t.get("name", "") or (left and e["w"] / 2 - 1 < d < 24): out.append((c, "brt", nm(t)))
    return out
def sign_atlas(E):
    """Real destinations/street names from OSM tags. Tehran convention: green for expressway guidance, blue for streets."""
    en = {}
    for w in G["net"].W.values():
        t = w["tags"]
        if t.get("name:en") and t.get("name"): en[t["name"]] = t["name:en"]
        if t.get("name:en") and t.get("name:fa"): en[t["name:fa"]] = t["name:en"]
    ex = {"آزادی": "Azadi", "انقلاب": "Enghelab", "محمد علی جناح جنوب": "M. A. Jenah South", "یادگار امام شمال": "Yadegar-e Emam North", "امام خمینی": "Emam Khomeini", "نواب صفوی": "Navvab Safavi"}
    im = Image.new("RGB", (2048, 4096), (20, 60, 120)); d = ImageDraw.Draw(im); idx = {}
    def cell(k, key, arrow):
        x, y = (k % 4) * 512, (k // 4) * 192; big = key[1]; c = (0, 98, 60) if big else (12, 70, 150); d.rectangle([x, y, x + 511, y + 191], fill=c); d.rounded_rectangle([x + 6, y + 6, x + 505, y + 185], 18, outline=(255, 255, 255), width=5); parts = key[0].split(";")[:2]
        for i, s in enumerate(parts):
            h = 168 // len(parts); yy = y + 12 + i * h; e = ex.get(s) or en.get(s) or en.get("خیابان " + s) or ""; text(d, (x + 100, yy, x + 490, yy + h * (.62 if e else .9)), s, "Vazirmatn-Bold", (255, 255, 255), 76)
            if e: text(d, (x + 100, yy + h * .64, x + 490, yy + h * .95), e, "Vazirmatn-Medium", (255, 255, 255), 36)
        ax, ay = x + 54, y + 96; pts = {0: [(0, -52), (28, -14), (10, -14), (10, 52), (-10, 52), (-10, -14), (-28, -14)], 1: [(34, -44), (34, 4), (20, -9), (-20, 50), (-36, 36), (3, -26), (-12, -38)]}[abs(arrow)]; d.polygon([(ax + (px if arrow >= 0 else -px), ay + py) for px, py in pts], fill=(255, 255, 255))
    def get(key, arrow):
        k = idx.setdefault((key, arrow), len(idx))
        if k < 84: cell(k, key, arrow); return k
        return None
    G["sign_get"] = get; cnt = collections.Counter()
    for e in E:
        if e["name"]: cnt[e["name"]] += e["L"]
    pl = Image.new("RGB", (2048, 4096), (12, 74, 150)); pd = ImageDraw.Draw(pl); pi = {}
    G["stn"] = stations(G["net"]); stn = {}
    for c, k, nm in G["stn"]: stn.setdefault((k, nm), len(stn))
    for (kind, nm), k in stn.items():
        x, y = (k % 8) * 256, (k // 8) * 64; c = (16, 44, 110) if kind == "metro" else (120, 14, 18); e = en.get(nm, "").replace(" - BRT 1", ""); pi[(kind, nm)] = k; pd.rectangle([x, y, x + 255, y + 63], fill=c); pd.rectangle([x + 3, y + 3, x + 252, y + 60], outline=(255, 255, 255), width=2); text(pd, (x + 8, y + 6, x + 248, y + (40 if e else 56)), nm, "Vazirmatn-Bold", (255, 255, 255), 34)
        if e: text(pd, (x + 8, y + 41, x + 248, y + 58), e, "Vazirmatn-Medium", (255, 255, 255), 16)
    for k, (nm, _) in enumerate(cnt.most_common(512 - len(stn)), len(stn)):
        x, y = (k % 8) * 256, (k // 8) * 64; e = en.get(nm, ""); pi[nm] = k; pd.rectangle([x, y, x + 255, y + 63], fill=(12, 74, 150)); pd.rectangle([x + 3, y + 3, x + 252, y + 60], outline=(255, 255, 255), width=2); text(pd, (x + 8, y + 6, x + 248, y + (40 if e else 56)), nm, "Vazirmatn-Bold", (255, 255, 255), 34)
        if e: text(pd, (x + 8, y + 41, x + 248, y + 58), e, "Vazirmatn-Medium", (255, 255, 255), 16)
    k = get(("پایان محدوده فعلی;دور بزنید", 0), 0); G["end_sign"] = k; G["plates"] = pi; return lambda: (im.save(f"{TEX}/roadsigns.png"), pl.save(f"{TEX}/plates.png"))
def cell_uv(k, cols, w, h): x, y = (k % cols) * w, (k // cols) * h; e = .002; return ((x + e, y + h - e), (x + w - e, y + h - e), (x + w - e, y + e), (x + e, y + e))
def board(m, c, hd, w, h, uv, kind):
    """Sign panel facing direction hd (radians, map frame) with back plate."""
    f = np.array([math.cos(hd), math.sin(hd), 0]); r = np.array([-math.sin(hd), math.cos(hd), 0]); c = np.array(c, float); u = np.array([0, 0, h / 2]); r = r * w / 2; m.quad(c - r - u, c + r - u, c + r + u, c - r + u, uv, (kind, 0), n=f); b = c - f * .03; m.quad(b - r - u, b + r - u, b + r + u, b - r + u, uv2=(4, 0), col=(.45, .46, .47, 1), n=-f)

def street_life(net, P, S, A, put, along, ok, clear, wk, r):
    """Mapped amenities first, then rule-placed pavement furniture that never overlaps anything already there."""
    E = G["E"]; occ = collections.defaultdict(list); cnt = collections.Counter(); RAD = dict(plane=.4, pine=.4, kiosk=1.9, shelter=2.1, bin=.8, parked=0, motopark=1., metro=4.6, brt=7., utgate=12, sqdome=7)
    def busy(x, y, d): return any(math.dist((x, y), q[:2]) < d + q[2] for i in range(int(x // 8) - 1, int(x // 8) + 2) for j in range(int(y // 8) - 1, int(y // 8) + 2) for q in occ[(i, j)])
    def reserve(x, y, d): occ[(int(x // 8), int(y // 8))].append((x, y, min(d, 7.)))
    for k, L in P.items():
        if k in ("ac", "cooler", "dish", "tank", "slab", "manhole", "parked"): continue
        for v in L: reserve(v[0], v[1], RAD.get(k, .3))
    def add(k, x, y, a, d, s=1., v=0., dz=.15, z=None):
        put(k, x, y, a, s, v, dz, z); reserve(x, y, d); cnt[k] += 1
    def road(x, y):
        e = E[G["rt"].query_nearest(Point(x, y))[0]]; s = e["ln"].project(Point(x, y)); a0, a1 = e["ln"].interpolate(max(0, s - 1)), e["ln"].interpolate(s + 1); a = math.atan2(a1.y - a0.y, a1.x - a0.x); c = e["ln"].interpolate(s); left = (x - c.x) * -math.sin(a) + (y - c.y) * math.cos(a) > 0; return e, a + (math.pi if left else 0), c      # local +y of the result points to the road
    X = lambda w: net.xy[w] if not isinstance(w, dict) else tuple(np.mean([net.xy[n] for n in w["nodes"] if n in net.xy], 0))
    obj = [(net.xy[i], n[2]) for i, n in net.N.items() if n[2]] + [(X(w), w["tags"]) for w in net.W.values() if any(n in net.xy for n in w["nodes"])]; inside = lambda c, m=15: WIN[0] + m < c[0] < WIN[2] - m and WIN[1] + m < c[1] < WIN[3] - m; obj = [o for o in obj if inside(o[0])]; skip = collections.Counter()
    gx, gy, ga = G["landmarks"]["utgate"][:3]; loc = lambda v: (abs((v[0] - gx) * math.cos(ga) + (v[1] - gy) * math.sin(ga)), abs(-(v[0] - gx) * math.sin(ga) + (v[1] - gy) * math.cos(ga)))
    for k in P: P[k] = [v for v in P[k] if not (loc(v)[0] < 26 and loc(v)[1] < 4)]
    for u in range(-24, 25, 3): reserve(gx + math.cos(ga) * u, gy + math.sin(ga) * u, 2.)
    for k, c in G["landmarks"].items(): add(k, *c)
    def nameplate(kind, name, x, y, a, z, off, h, w=2.6, sz=1., lx=0.):
        k = G["plates"].get((kind, name))
        if k is None or not name: return
        for sd in (1, -1): board(S[(int(x // CH), int(y // CH))], (x + math.cos(a) * lx - math.sin(a) * sd * off * sz, y + math.sin(a) * lx + math.cos(a) * sd * off * sz, z + h * sz), a + sd * math.pi / 2, w, w / 4, cell_uv(k, 8, .125, .015625), 1)
    for (x, y), kd, nm in G["stn"]:                                      # metro entrances
        if kd == "metro":
            e, a, c = road(x, y); best = None
            for q_ in (1., .8, .62):
              if best: break
              for dn in (np.arange(0, 12.1, 1.) if q_ > .7 else np.arange(0, 34.1, 1.)):
                  for ds in (0, 3, -3, 6, -6, 12, -12, 20, -20, 32, -32):
                      qx, qy = x + math.sin(a) * dn + math.cos(a) * ds, y - math.cos(a) * dn + math.sin(a) * ds; R_ = box(-5.3 * q_, -2.0 * q_, 4.4 * q_, 2.0 * q_); R_ = shapely.affinity.translate(shapely.affinity.rotate(R_, a, origin=(0, 0), use_radians=True), qx, qy)
                      if not G["road"].intersects(R_) and not G["bu"].intersects(R_) and not G["open_"].intersects(R_) and all(clear(*q, 1.3) for q in list(R_.exterior.coords)[:4]): best = (qx, qy); sz = q_; break
                  if best: break
            if best: add("metro", *best, a, 4.6 * sz, sz); nameplate("metro", nm, *best, a, float(net.T(*best)) + .15, 1.86, 1.85, 2.4 * sz, sz)
            else: skip["metro"] += 1
    done = []
    for (x, y), kd, nm in sorted((o for o in G["stn"] if o[1] == "brt"), key=lambda o: ("تندرو" not in o[2], o[0])):      # median platforms of the fast-bus line, at their mapped points
        if any(math.dist((x, y), q) < 17 for q in done): continue
        cand = [e for e in E if e["cls"] == "primary" and e["one"] and e["ln"].distance(Point(x, y)) < 26]; best = None
        for e in sorted(cand, key=lambda e: e["ln"].distance(Point(x, y)))[:2]:
            s0 = e["ln"].project(Point(x, y)); d0 = e["ln"].distance(Point(x, y))
            for ds in (0, 4, -4, 8, -8, 14, -14, 22, -22, 32, -32):
                for d in sorted((e["w"] / 2 + o for o in (1.5, 1.8, 2.3, 3., 4., 5., 6.5, 8.)), key=lambda v: abs(v - d0)):
                    if best or not 3 < s0 + ds < e["L"] - 3: continue
                    c, a0, a1 = (e["ln"].interpolate(s0 + ds + v) for v in (0, -1, 1)); a = math.atan2(a1.y - a0.y, a1.x - a0.x); qx, qy = c.x - math.sin(a) * d, c.y + math.cos(a) * d; R_ = shapely.affinity.translate(shapely.affinity.rotate(box(-7.1, -1.35, 7.1, 1.35), a, origin=(0, 0), use_radians=True), qx, qy)
                    if not G["road"].intersects(R_) and not G["bu"].intersects(R_) and not G["open_"].intersects(R_) and all(math.dist((qx, qy), q) > 14.4 for q in done): best = (qx, qy, a)
        if best: add("brt", *best, 7., dz=.0); done.append(best[:2]); nameplate("brt", nm, *best, float(net.T(*best[:2])), 1.42, 3.45, 2.5, lx=3.4); nameplate("brt", nm, *best, float(net.T(*best[:2])), 1.42, 3.45, 2.5, lx=-3.4)
        else: skip["brt " + nm] += 1
    clash = lambda v: any(abs((v[0] - x) * math.cos(a) + (v[1] - y) * math.sin(a)) < 7.6 and abs((v[1] - y) * math.cos(a) - (v[0] - x) * math.sin(a)) < 2.2 for x, y, z, a, *_ in P["brt"] if abs(v[0] - x) < 9 and abs(v[1] - y) < 9)
    for k in P: P[k] = [v for v in P[k] if k == "brt" or not clash(v)]
    for (x, y), t in sorted(obj, key=lambda o: o[0]):                   # fast-bus platforms: stops that lie on or beside a bus-only carriageway
        if t.get("highway") == "bus_stop" or t.get("public_transport") in ("platform", "station") or (t.get("public_transport") == "stop_position" and t.get("bus") == "yes"):
            j = G["rt"].query(Point(x, y), predicate="dwithin", distance=16); j = [q for q in j if E[q]["bus"]]
            if not len(j) or any(math.dist((x, y), q) < 45 for q in done): continue
            e = E[min(j, key=lambda q: E[q]["ln"].distance(Point(x, y)))]; s0 = e["ln"].project(Point(x, y)); best = None
            for ds in (0, 5, -5, 10, -10, 16, -16):
                for sd in (1, -1):
                    for off in (1.5, 1.9, 2.4):
                        s = s0 + ds; a0, a1 = e["ln"].interpolate(max(0, s - 1)), e["ln"].interpolate(s + 1); a = math.atan2(a1.y - a0.y, a1.x - a0.x); c = e["ln"].interpolate(s); qx, qy = c.x + sd * math.sin(a) * (e["w"] / 2 + off), c.y - sd * math.cos(a) * (e["w"] / 2 + off); R_ = shapely.affinity.translate(shapely.affinity.rotate(box(-7.1, -1.35, 7.1, 1.35), a, origin=(0, 0), use_radians=True), qx, qy)
                        if not best and not G["road"].intersects(R_) and not G["bu"].intersects(R_) and not G["open_"].intersects(R_): best = (qx, qy, a + (math.pi if sd > 0 else 0) + math.pi * (sd > 0) * 0)
            if best: add("brt", best[0], best[1], best[2], 7., dz=.0); done.append((x, y))
            else: skip["brt"] += 1
    if done: P["shelter"] = [v for v in P["shelter"] if all(math.dist(v[:2], q) > 11 for q in done)]
    for (x, y), t in obj:                                               # small mapped amenities
        if t.get("highway") == "speed_camera":
            e, a, c = road(x, y); s_ = e["ln"].project(Point(x, y))
            for sd in (1, -1):
                for of in (.7, 1.1, 1.6):
                    if cnt["speedcam"] < 90 and not busy(x, y, .1) and ok(*(q := (c.x + math.sin(a) * sd * (e["w"] / 2 + of), c.y - math.cos(a) * sd * (e["w"] / 2 + of))), .2) and not busy(*q, .5): add("speedcam", *q, a + math.pi, .2); break
                else: continue
                break
            continue
        k = {"drinking_water": "saqqa", "bench": "bench", "waste_basket": "litter", "post_box": "postbox", "telephone": "phone", "waste_disposal": "bin", "atm": "atm"}.get(t.get("amenity")) or {"speed_camera": "speedcam"}.get(t.get("highway")) or {"fire_hydrant": "hydrant"}.get(t.get("emergency")) or {"bollard": "bollard", "block": "bollard"}.get(t.get("barrier"))
        if k and ok(x, y, .7) and not busy(x, y, .9): e, a, c = road(x, y); add(k, x, y, a + (math.pi if k == "saqqa" else 0), .9)
    WC = collections.defaultdict(list); G["wcol"] = WC; WB = box(*WIN).buffer(-3); km_ = 0.        # mapped walls and fences: line from the map, height and look estimated
    for w in net.W.values():
        t = w["tags"].get("barrier")
        if t not in ("wall", "fence", "retaining_wall", "guard_rail"): continue
        q = [net.xy[n] for n in w["nodes"] if n in net.xy]
        if len(q) < 2: continue
        for g in (lambda u: getattr(u, 'geoms', [u]))(LineString(q).intersection(WB).difference(unary_union([G["road"].intersection(LineString(q).buffer(30)).buffer(.6), G["open_"].buffer(1.)]))):
            if g.geom_type != "LineString" or g.length < 1: continue
            km_ += g.length; c = np.array(g.segmentize(24.).coords); H_ = {"wall": 2.5, "retaining_wall": 1.1, "guard_rail": .8, "fence": 2.1}[t]
            for a, b in zip(c[:-1], c[1:]):
                L = math.dist(a, b)
                if L < .3: continue
                d = (b - a) / L; N = np.array([d[1], -d[0]]); za, zb = float(net.T(*a)) + .1, float(net.T(*b)) + .1; k = (int((a[0] + b[0]) / 2 // CH), int((a[1] + b[1]) / 2 // CH)); m = A[k]; Q = lambda p, o, h: (*(p + N * o), h)
                WC[k].append((np.array([Q(a, 0, za - .3), Q(b, 0, zb - .3), Q(b, 0, zb + H_), Q(a, 0, za + H_)]), np.array([[0, 1, 2], [0, 2, 3]])))
                if t in ("wall", "retaining_wall"):
                    for s in (1, -1): m.quad(Q(a, .11 * s, za - .4), Q(b, .11 * s, zb - .4), Q(b, .11 * s, zb + H_), Q(a, .11 * s, za + H_), ((0, 0), (L / 1.2, 0), (L / 1.2, -(H_ + .4) / 1.2), (0, -(H_ + .4) / 1.2)), (TL["bannai"] if t == "wall" else 4, 0), (1, 1, 1, 1) if t == "wall" else (.55, .53, .49, 1), (*(N * s), 0))
                    m.quad(Q(a, .16, za + H_ + .02), Q(b, .16, zb + H_ + .02), Q(b, -.16, zb + H_ + .02), Q(a, -.16, za + H_ + .02), uv2=(4, 0), col=(.70, .68, .62, 1), n=(0, 0, 1))
                else:
                    for h in ((.15, H_ - .15) if t == "fence" else (.5, .68)): m.quad(Q(a, 0, za + h), Q(b, 0, zb + h), Q(b, 0, zb + h + .06), Q(a, 0, za + h + .06), uv2=(4, 0), col=(.05, .17, .13, 1), n=(*N, 0))
                    for u in np.arange(0, L, .16 if t == "fence" else 2.): p = a + d * u; z = za + (zb - za) * u / L; m.quad(Q(p, 0, z), Q(p + d * .025, 0, z), Q(p + d * .025, 0, z + H_), Q(p, 0, z + H_), uv2=(4, 0), col=(.05, .17, .13, 1), n=(*N, 0))
    print("mapped walls and fences", round(km_), "m", flush=True)
    tr = STRtree([b["q"] for b in G["B"]])                               # mosques get a dome and minarets on the mapped building
    for (x, y), t in obj:
        nm = t.get("name", "") + t.get("name:fa", "")
        if t.get("building") == "mosque" or (t.get("amenity") == "place_of_worship" and t.get("religion", "muslim") == "muslim" and ("مسجد" in nm or "مصلی" in nm)):
            i = tr.query_nearest(Point(x, y), max_distance=25.)
            if not len(i): continue
            b = G["B"][i[0]]
            if b.get("dome") or not b["ins"] or b["q"].area < 90: continue
            b["dome"] = True; b["n"] = min(b["n"], 3); c = b["q"].representative_point() if not b["q"].contains(b["q"].centroid) else b["q"].centroid; rad = min(b["q"].exterior.distance(c) * .72, 6.5); s = max(.35, rad / 4.2); top = b["z"] + b["n"] * 3.2; add("mdome", c.x, c.y, 0., 0, s, z=top); cs = sorted(list(b["q"].exterior.coords)[:-1], key=lambda q: G["rt"].geometries[G["rt"].query_nearest(Point(*q))[0]].distance(Point(*q)))[:1]; cs += [max(list(b["q"].exterior.coords)[:-1], key=lambda q: -abs(math.dist(q, cs[0]) - 9))]
            for q in cs[:2 if b["q"].area > 260 else 1]: q = np.array(q) + (np.array([c.x, c.y]) - q) / math.dist(q, (c.x, c.y)) * 1.7; add("minaret", *q, 0., 0, min(.95, .45 + s * .35), z=top)
    gate = G["landmarks"].get("utgate", (1e9, 0))
    for e in E:
        c, hw = e["cls"], e["w"] / 2
        if c not in ("primary", "secondary", "tertiary") or e["tun"] or e["bus"]: continue
        big_ = c != "tertiary"
        for side in ((1, -1) if not e["one"] else (1,)):
            f = 0 if side > 0 else math.pi
            for k, step, o, rad, pr in (("bookstall", 24, 2.6, 1.6, .75), ("planter", 26, 1.35, .8, .62), ("bench", 44, 1.65, 1.2, .72), ("litter", 62, .85, .3, .9), ("cart", 330, 2.3, 1.2, .75), ("poster", 135, 1.7, .8, .8), ("charity", 170, .95, .3, .9), ("phone", 460, 1.4, .7, .8), ("postbox", 620, 1.2, .4, .8), ("saqqa", 820, 3.4, 1.1, .8)):
                if k == "bookstall" and not (big_ and abs(e["p"][:, 0].mean() - gate[0]) < 560): continue
                if not big_ and k in ("bookstall", "planter", "poster"): continue
                off_ = hsh(e["id"], k, side) * step
                if off_ + step / 2 > e["L"] and hsh(e["id"], k, side, 5) < e["L"] / step: off_ = e["L"] * (.25 + .5 * hsh(e["id"], k, 6)) - step / 2
                for x, y, a, z, of in along(e, step, side, hw + min(o, max(.8, e["sw"] - .9)), off_):
                    if of < .05 and r.random() < pr and ok(x, y, min(rad, .8)) and wk.contains(Point(x, y)) and not busy(x, y, rad): add(f"poster{int(hsh(x, y) * 3.99)}" if k == "poster" else k, x, y, a + f, rad)
    for (x, y), a, w, z in G["cross"]:                                  # bollards keep cars off the corner at crossings
        for sd in (1, -1):
            for u in (-2.6, -1.3, 1.3, 2.6): qx, qy = x + math.sin(a) * sd * (w / 2 + .7) + math.cos(a) * u, y - math.cos(a) * sd * (w / 2 + .7) + math.sin(a) * u; ok(qx, qy, .2) and wk.contains(Point(qx, qy)) and not busy(qx, qy, .35) and add("bollard", qx, qy, a, .15)
    for v in P["plane"]:
        if v[4] > .7 and G["walkp"].contains(Point(v[0], v[1]).buffer(.75)): put("grate", v[0], v[1], 0.)
    nb = footbridges(net, A, put, clear); json.dump({k: [[round(q, 1) for q in v[:4]] for v in P[k]] for k in ("metro", "brt", "mdome", "speedcam", "utgate", "sqdome", "cart", "saqqa")}, open(HERE + "/../build/placed.json", "w")); print("street life", dict(cnt), "footbridge parts", nb, "no room for", dict(skip), flush=True)

def furnish(net):
    """Street furniture, vegetation, parked cars: {type: [x,y,z,yaw,scale,variant]} plus sign/wire meshes per chunk."""
    E, T = G["E"], net.T; P = collections.defaultdict(list); S = collections.defaultdict(Mesh); road, bu = G["road"], G["bu"]; shapely.prepare(bu); shapely.prepare(road); wk = G["walk"].buffer(.3); shapely.prepare(wk); op = G["open_"].buffer(.8); shapely.prepare(op); hull = G["hull"]
    lt = STRtree([LineString(l["p"][:, :2]) for l in G["lanes"] if len(l["p"]) > 1 and l["p"][len(l["p"]) // 2, 2] > float(T(*l["p"][len(l["p"]) // 2, :2])) - 2.])
    clear = lambda x, y, d: len(lt.query(Point(x, y), predicate="dwithin", distance=d)) == 0       # nothing solid inside a lane's swept width
    key = lambda x, y: (int(x // CH), int(y // CH)); ok = lambda x, y, r=.3: clear(x, y, 1.25 + r) and not road.intersects(Point(x, y).buffer(r)) and not op.contains(Point(x, y)) and not bu.intersects(Point(x, y).buffer(.25))
    def put(k, x, y, yaw=0., s=1., v=0., dz=.15, z=None): 
        if WIN[0] + 2 < x < WIN[2] - 2 and WIN[1] + 2 < y < WIN[3] - 2: P[k].append((x, y, float(T(x, y)) + dz if z is None else z, yaw, s, v))
    r = np.random.default_rng(57)
    def along(e, step, side, d, start=0.):
        p = e["p"]; l = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(p, axis=0).T))]); t = np.gradient(p, axis=0)
        for s in np.arange(start + step / 2, l[-1] - 3, step):
            tx, ty = np.interp(s, l, t[:, 0]), np.interp(s, l, t[:, 1]); q = math.hypot(tx, ty) + 1e-9; tx, ty = tx / q, ty / q; yield np.interp(s, l, p[:, 0]) + ty * side * d, np.interp(s, l, p[:, 1]) - tx * side * d, math.atan2(ty, tx), float(np.interp(s, l, e["z"])), abs(float(np.interp(s, l, e["off"])))
    seen = []
    def far(x, y, d, reg):
        c = (int(x // d), int(y // d))
        for i in (-1, 0, 1):
            for j in (-1, 0, 1):
                for q in reg.get((c[0] + i, c[1] + j), ()):
                    if math.dist(q, (x, y)) < d: return False
        reg.setdefault(c, []).append((x, y)); return True
    lr, tr_, pr, cr = {}, {}, {}, {}; polesq = collections.defaultdict(list)
    for e in E:
        c, hw = e["cls"], e["w"] / 2; major = c in ("trunk", "primary", "secondary", "trunk_link", "primary_link"); under = e["tun"]
        if under: continue
        for side in (1, -1):
            if major or c == "tertiary":
                for x, y, a, z, o in along(e, 32 if major else 28, side, hw + .9, hsh(e["id"]) * 6):
                    if o < .1 and ok(x, y) and far(x, y, 19, lr): put("lamp", x, y, a + side * math.pi / 2, 1. if major else .8)
            if c in ("primary", "secondary", "tertiary") and not (e["one"] and side < 0):      # keep medians open: tower axis
                for x, y, a, z, o in along(e, 9 if c != "tertiary" else 11, side, hw + 1.25, 4):
                    if o < .1 and ok(x, y, .5) and wk.contains(Point(x, y)) and r.random() < .8 and far(x, y, 6, tr_): put("plane", x, y, r.random() * 6.28, r.uniform(.75, 1.25), r.random())
            elif c in ("residential", "living_street", "unclassified"):
                for x, y, a, z, o in along(e, 13, side, hw + .75, hsh(e["id"], side) * 9):
                    if o < .1 and r.random() < .38 and ok(x, y, .35) and far(x, y, 7, tr_): put("plane", x, y, r.random() * 6.28, r.uniform(.4, .8), r.random())
            if c in ("residential", "unclassified", "tertiary", "secondary") and e["L"] > 22:
                dk = next((d for d in np.arange(hw - 1.0, hw - .25, .15) if d - e["lw"] / 2 >= 2.1 or e["one"]), None)
                for x, y, a, z, o in along(e, 5.6, side, dk or 0, 9):
                    if dk and clear(x, y, 2.1) and o < .05 and r.random() < {"residential": .5, "unclassified": .4, "tertiary": .3}.get(c, .16) and e["w"] >= 5.8 and far(x, y, 5.3, pr): put("parked", x, y, a + (0 if (side > 0 or e["one"]) else math.pi) + r.normal(0, .02), 1., r.random(), 0.)
        if c in ("residential", "living_street", "unclassified") and e["L"] > 20:
            q = []
            for x, y, a, z, o in along(e, 30, 1, hw + .45, 2):
                if ok(x, y, .1) and far(x, y, 14, cr): put("pole", x, y, a, 1.); q.append((x, y, float(T(x, y)) + 8.1, a))
            for A, Bp in zip(q[:-1], q[1:]):
                if math.dist(A[:2], Bp[:2]) > 42: continue
                for k in (-.55, 0, .55):
                    t = np.linspace(0, 1, 7); s = np.array([math.cos(A[3] + 1.57), math.sin(A[3] + 1.57)]) * k; w = np.stack([A[0] + s[0] + (Bp[0] - A[0]) * t, A[1] + s[1] + (Bp[1] - A[1]) * t, A[2] + (Bp[2] - A[2]) * t - .55 * 4 * t * (1 - t)], 1); S[key(A[0], A[1])].tube(w, .013, 3, (4, 0), (.05, .05, .05, 1))
        if c in ("primary", "secondary", "tertiary", "residential"):
            for x, y, a, z, o in along(e, 85 if c != "residential" else 70, 1, hw + 1.6, hsh(e["id"], 4) * 30):
                if ok(x, y, .6): put("bin", x, y, a, 1.)
        if c in ("primary", "secondary"):
            for x, y, a, z, o in along(e, 170, 1, hw + 2.6, hsh(e["id"], 5) * 80):
                if ok(x, y, 1.6) and wk.contains(Point(x, y)): put("kiosk", x, y, a, 1.)
            for x, y, a, z, o in along(e, 14, 1, hw + 2.4, 3):
                if r.random() < .4 and ok(x, y, .8): put("motopark", x, y, a + 1.2 + r.normal(0, .15), 1., r.random())
        if c in ("residential", "tertiary", "secondary", "unclassified"):
            for side in (1, -1):
                for x, y, a, z, o in along(e, 11, side, hw + .4, hsh(e["id"], side, 7) * 5):
                    if o < .05 and G["joob"].distance(Point(x, y)) < .1: put("slab", x, y, a, 1., 0, .14)
        for x, y, a, z, o in along(e, 47, 1, hw * .3, 11): put("manhole", x, y, a, 1., 0, .012, z + .012)
    for id, n in net.N.items():
        t = n[2]; x, y = net.xy[id]
        if t.get("natural") == "tree" and ok(x, y): put("plane", x, y, r.random() * 6, r.uniform(.8, 1.2), r.random())
        if t.get("highway") == "bus_stop" or t.get("public_transport") == "platform":
            j = G["rt"].query_nearest(Point(x, y))[0]; e = E[j]; s = e["ln"].project(Point(x, y)); a0, a1 = e["ln"].interpolate(max(0, s - 1)), e["ln"].interpolate(s + 1); a = math.atan2(a1.y - a0.y, a1.x - a0.x); c = e["ln"].interpolate(s)
            for d in (2.2, 1.4, 3.):
                qx, qy = c.x + math.sin(a) * (e["w"] / 2 + d), c.y - math.cos(a) * (e["w"] / 2 + d)
                if ok(qx, qy, .7): put("shelter", qx, qy, a, 1.); break
    for id, w in net.W.items():
        if w["tags"].get("natural") == "tree_row":
            l = LineString([net.xy[n] for n in w["nodes"] if n in net.xy])
            for s in np.arange(0, l.length, 7.): c = l.interpolate(s); ok(c.x, c.y) and put("plane", c.x, c.y, r.random() * 6, r.uniform(.8, 1.2), r.random())
    gr = G["treeOK"]; shapely.prepare(gr); x0, y0, x1, y1 = gr.bounds
    for _ in range(int(26000 * (x1 - x0) / 2200)):
        x, y = r.uniform(x0, x1), r.uniform(y0, y1); inn = math.hypot(x / 1.3, y) < 125; dt = math.hypot(x, y)
        if dt < 66 or r.random() < (.965 if inn else .72) or not gr.contains(Point(x, y)) or (abs(y) < 30 and x > 0 and dt < 330): continue        # keep the axial view of the tower open
        if clear(x, y, 1.6) and far(x, y, 7.5 if not inn else 9, tr_): put("pine" if r.random() < .55 else "plane", x, y, r.random() * 6, r.uniform(.5, 1.05), r.random(), .1)
        if inn and r.random() < .5: put("shrub", x + 1.5, y + 1, r.random() * 6, r.uniform(.6, 1.1), r.random(), .1)
    A = collections.defaultdict(Mesh); G["amesh"] = A; street_life(net, P, S, A, put, along, ok, clear, wk, r)
    # --- signage
    out = collections.defaultdict(list)
    for e in E: out[e["u"]].append(e); (not e["one"]) and out[e["v"]].append(e)
    done = {}
    for e in E:
        if e["dest"] and not e["tun"] and e["L"] > 8:
            sib = [q for q in out[e["u"]] if q is not e]; a = math.atan2(*(e["p"][1] - e["p"][0])[::-1]); ar = 0
            if sib: b = math.atan2(*(sib[0]["p"][1] - sib[0]["p"][0])[::-1]); d = (a - b + math.pi) % (2 * math.pi) - math.pi; ar = 1 if d < -.02 else -1
            k = G["sign_get"]((e["dest"], e["cls"].startswith("trunk") or e["cls"].startswith("primary")), ar)
            if k is None: continue
            x, y = e["p"][0] + np.array([math.sin(a), -math.cos(a)]) * (e["w"] / 2 + 1.1)
            for back in (0, 6, 12, 18):
                q = np.array([x, y]) - np.array([math.cos(a), math.sin(a)]) * back * -1
                if ok(q[0], q[1], .3): z = float(T(*q)); m = S[key(*q)]; m.tube([(q[0], q[1], z), (q[0], q[1], z + 6.4)], .11, 8, (4, 0), (.55, .56, .57, 1)); L = np.array([-math.sin(a), math.cos(a)]); m.tube([(q[0], q[1], z + 6.1), (*(q + L * 4.2), z + 6.1)], .07, 6, (4, 0), (.55, .56, .57, 1)); board(m, (*(q + L * 2.5 - np.array([math.cos(a), math.sin(a)]) * .12), z + 5.9), a + math.pi, 3.8, 1.42, cell_uv(k, 4, .25, .046875), 0); break
    for n, es in out.items():
        if n < 0: continue
        for e in es:
            if e["name"] in G["plates"] and done.setdefault((e["name"], int(net.xy[n][0] // 70), int(net.xy[n][1] // 70)), 1) == 1:
                done[(e["name"], int(net.xy[n][0] // 70), int(net.xy[n][1] // 70))] = 2; p = e["p"] if e["u"] == n else e["p"][::-1]; a = math.atan2(*(p[1] - p[0])[::-1]); q = p[0] + np.array([math.cos(a), math.sin(a)]) * 9 + np.array([math.sin(a), -math.cos(a)]) * (e["w"] / 2 + .8)
                if ok(q[0], q[1], .1):
                    z = float(T(*q)); m = S[key(*q)]; m.tube([(*q, z), (*q, z + 2.95)], .035, 6, (4, 0), (.5, .5, .5, 1))
                    for f in (0, math.pi): board(m, (q[0] + math.cos(a + math.pi / 2 + f) * .05, q[1] + math.sin(a + math.pi / 2 + f) * .05, z + 2.7), a + math.pi / 2 + f, 1.25, .32, cell_uv(G["plates"][e["name"]], 8, .125, .015625), 1)
    for e in E:                                   # map edge: barriers + explicit notice
        for n, p in ((e["u"], e["p"]), (e["v"], e["p"][::-1])):
            if n < 0 and not e["tun"]:
                a = math.atan2(*(p[1] - p[0])[::-1]); c = p[0] + np.array([math.cos(a), math.sin(a)]) * 4.; k = int(e["w"] / 2.1); L = np.array([-math.sin(a), math.cos(a)]); z = float(T(*c))
                for i in range(-(k // 2) - 1, k // 2 + 2): q = c + L * i * 2.05; P["barrier"].append((q[0], q[1], z, a + math.pi / 2, 1., i % 2))
                if e["cls"] != "service": board(S[key(*c)], (*c, z + 1.9), a, 3.0, 1.1, cell_uv(G["end_sign"], 4, .25, .046875), 0)
    return P, S

def shopk(ni, i, bk):
    """Sign index: the book trade gathers round the university, mixed trades elsewhere."""
    h = hsh(ni, i); return 48 + int(h / .62 * 12) if bk and h < .62 else (60 + int(hsh(ni, i, 2) * 12) if hsh(ni, i, 3) < .22 else int(hsh(ni, i, 4) * 48))
def frieze(am, a, d, N, L, z, h, name, o=.07, glow=0.):
    """Glazed band along a wall, in seamless 8:1 repeats."""
    k = max(1, round(L / (8 * h))); U = auv(name)
    for i in range(k): p, q = a + d * L * i / k + N * o, a + d * L * (i + 1) / k + N * o; am.quad((*p, z), (*q, z), (*q, z + h), (*p, z + h), U, (0, glow), (1, 1, 1, 1), (*N, 0))
def footbridges(net, A, put, clear):
    """Pedestrian overpasses at their mapped positions. Deck height, stairs, piers and dressing are estimated."""
    W = net.W; br = {i: w for i, w in W.items() if w["tags"].get("highway") in ("footway", "path", "steps", "pedestrian") and w["tags"].get("bridge") not in (None, "no")}; stairs = collections.defaultdict(list); n_ = 0; km = lambda x, y: (int(x // CH), int(y // CH)); lt = STRtree([LineString(l["p"][:, :2]) for l in G["lanes"] if len(l["p"]) > 1]); LL = [l for l in G["lanes"] if len(l["p"]) > 1]
    for i, w in W.items():
        if w["tags"].get("highway") == "steps" and i not in br:
            for n in (w["nodes"][0], w["nodes"][-1]): stairs[n].append(w)
    ends = collections.Counter(n for w in br.values() for n in (w["nodes"][0], w["nodes"][-1])); RAIL, DECK, TQ = (.10, .30, .33, 1), (.56, .55, .52, 1), (.07, .36, .40, 1)
    def flight(m, p, z, wd, stair):
        l = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(p, axis=0).T))])
        for a, b, za, zb in zip(p[:-1], p[1:], z[:-1], z[1:]):
            L = math.dist(a, b)
            if L < .05: continue
            t = (b - a) / L; n = np.array([t[1], -t[0]]) * wd; q = lambda c, s, h: (c[0] + n[0] * s, c[1] + n[1] * s, h); m.quad(q(a, -1, za), q(b, -1, zb), q(b, 1, zb), q(a, 1, za), uv2=(4, 0), col=DECK, n=(0, 0, 1)); m.quad(q(a, -1, za - .35), q(b, -1, zb - .35), q(b, 1, zb - .35), q(a, 1, za - .35), uv2=(4, 0), col=(.3, .3, .3, 1), n=(0, 0, -1))
            if stair:
                for k in range(int(L / .6)): f = (k + .5) * .6 / L; c = a + (b - a) * f; h = za + (zb - za) * f + .01; e = t * .05; m.quad(q(c - e, -1, h), q(c + e, -1, h), q(c + e, 1, h), q(c - e, 1, h), uv2=(4, 0), col=(.22, .22, .21, 1), n=(0, 0, 1))
            for s in (1, -1):
                N = n / wd * s; m.quad(q(a, s, za - .35), q(b, s, zb - .35), q(b, s, zb + .12), q(a, s, za + .12), uv2=(4, 0), col=TQ, n=(*N, 0)); m.quad(q(a, s, za + 1.02), q(b, s, zb + 1.02), q(b, s, zb + 1.10), q(a, s, za + 1.10), uv2=(4, 0), col=RAIL, n=(*N, 0))
                for k in range(int(L / .8) + 1): c = a + (b - a) * min(1, k * .8 / L); h = za + (zb - za) * min(1, k * .8 / L); m.box((c[0] + n[0] * s, c[1] + n[1] * s, h + .55), (.02, .02, .5), 0, uv2=(4, 0), col=RAIL, faces="xXyY")
                if not stair and L > 3: frieze(m, a + n * s if s > 0 else b + n * s, t if s > 0 else -t, N, L, min(za, zb) + .20, .62, ("b_star", "b_eslimi", "b_boteh")[n_ % 3], .02)
    for i, w in br.items():
        p = np.array([net.xy[n] for n in w["nodes"] if n in net.xy])
        if len(p) < 2 or not box(*WIN).buffer(-30).contains(LineString(p)): continue
        ln = LineString(p); hz = [LL[j]["p"][:, 2].max() for j in lt.query(ln, predicate="intersects")]; zd = max([float(net.T(*q)) + 5.6 for q in p] + [h + 5.3 for h in hz]); c = ln.interpolate(.5, normalized=True); m = A[km(c.x, c.y)]; stp = w["tags"]["highway"] == "steps"
        if stp: z = np.linspace(zd, float(net.T(*p[-1])) + .15, len(p)) if ends[w["nodes"][0]] > 1 else np.linspace(float(net.T(*p[0])) + .15, zd, len(p))
        else: z = np.full(len(p), zd)
        flight(m, p, z, 1.15 if stp else 1.5, stp); n_ += 1
        if stp: continue
        s = np.arange(2., ln.length, 3.); last = -99
        for q in s:
            c = ln.interpolate(q)
            if q - last > 14 and clear(c.x, c.y, 1.9): g = float(net.T(c.x, c.y)); put("fbpier", c.x, c.y, 0., (zd - g - .3) / 5.62, 0, 0., g + .05); last = q
        for k, nd in ((0, w["nodes"][0]), (-1, w["nodes"][-1])):                       # landings
            e = p[k]; t = (p[k] - p[1 if k == 0 else -2]); t = t / (np.linalg.norm(t) + 1e-9)
            if ends[nd] > 1: continue
            if stairs.get(nd):
                for w2 in stairs[nd]: q = np.array([net.xy[x] for x in (w2["nodes"] if w2["nodes"][0] == nd else w2["nodes"][::-1]) if x in net.xy]); d = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(q, axis=0).T))]); flight(m, q, zd + (float(net.T(*q[-1])) + .15 - zd) * d / d[-1], 1.15, True) if len(q) > 1 and d[-1] > 5 else None
            else:
                for sd in (1, -1):
                    v = np.array([-t[1], t[0]]) * sd; q = np.array([e + v * u for u in np.linspace(1., 11.5, 5)])
                    if all(clear(*c, 1.6) for c in q) and not G["bu"].intersects(LineString(q).buffer(1.2)): flight(m, np.vstack([e, q]), np.concatenate([[zd], np.linspace(zd, float(net.T(*q[-1])) + .15, 5)]), 1.15, True); break
    return n_
def dressing(m, a, b, z, n, st, L, bays, shop, hv, ni, bk=False):
    """Real geometry on street elevations: fascia signs, awnings, balconies, cornice."""
    d = (b - a) / L; N = np.array([d[1], -d[0]]); q = lambda s, o, h: np.array([*(a + d * s + N * o), z + h]); w = L / bays; props = []
    yaw = math.atan2(d[1], d[0]); top = n * 3.2
    m.box(q(L / 2, .10, top - .1), (L / 2, .22, .14), yaw, 3., (2, 1), (.95, .93, .88, 1)); m.box(q(L / 2, .05, 3.2), (L / 2, .13, .09), yaw, 3., (2, 1), (.8, .78, .74, 1))
    if shop:
        for i in range(bays):
            if hsh(ni, i, "s") < .93:
                k = shopk(ni, i, bk); u0, v0 = (k % 3) * 683 / 2048, (k // 3) * 128 / 4096; u1, v1 = u0 + 682 / 2048, v0 + 128 / 4096; W = min(w, 4.2) / 2 - .06; c = q((i + .5) * w, .16, 2.78); m.box(c, (W, .13, .33), yaw, 3., (4, 0), (.2, .2, .2, 1)); R = np.array([*d, 0]) * W; U = np.array([0, 0, .33]); c = c + np.array([*N, 0]) * .135; m.quad(c - R - U, c + R - U, c + R + U, c - R + U, ((u0, v1), (u1, v1), (u1, v0), (u0, v0)), (2, 0), n=(*N, 0))
            if hsh(ni, i, "a") < .22: cc = [(.62, .12, .10), (.12, .32, .22), (.75, .66, .48), (.15, .25, .45)][int(hsh(ni, i, "c") * 3.99)]; m.quad(q(i * w + .1, .1, 2.42), q((i + 1) * w - .1, .1, 2.42), q((i + 1) * w - .1, 1.35, 2.12), q(i * w + .1, 1.35, 2.12), uv2=(4, 0), col=(*cc, 1), n=(0, 0, 1)); m.quad(q(i * w + .1, .1, 2.41), q((i + 1) * w - .1, .1, 2.41), q((i + 1) * w - .1, 1.35, 2.11), q(i * w + .1, 1.35, 2.11), uv2=(4, 0), col=(*[v * .5 for v in cc], 1), n=(0, 0, -1)); m.quad(q(i * w + .1, 1.35, 1.92), q((i + 1) * w - .1, 1.35, 1.92), q((i + 1) * w - .1, 1.35, 2.12), q(i * w + .1, 1.35, 2.12), uv2=(4, 0), col=(*cc, 1), n=(*N, 0))
    for f in range(1, n):
        for i in range(bays):
            s = (i + .5) * w
            if st in (0, 3, 4, 6) and hsh(ni, i % 3, "b") < .42 and w > 2.4 and not (shop and f == 1 and hv < .4):
                m.box(q(s, .55, f * 3.2 + .06), (w * .40, .55, .07), yaw, 3., (2, 1), (.86, .84, .8, 1)); o = .5; rl = hsh(ni, "r") < .5
                if rl: m.box(q(s, 1.06, f * 3.2 + .55), (w * .40, .03, .42), yaw, 3., (2, 1), (.9, .87, .8, 1))
                else:
                    m.box(q(s, 1.07, f * 3.2 + 1.02), (w * .40, .025, .025), yaw, 3., (4, 0), (.13, .13, .13, 1))
                    for g in np.linspace(-.38, .38, 8): m.box(q(s + g * w, 1.07, f * 3.2 + .56), (.014, .0, .46), yaw, 3., (4, 0), (.13, .13, .13, 1), "y")
            elif hsh(ni, i, f, "ac") < .2: c = q(s + w * .36, .32, f * 3.2 + .45); props.append(("ac", *c, yaw, 1., 0.))
    return props

def chunk(key):
    cx, cy = key; ox, oy = cx * CH, cy * CH; b = box(ox, oy, ox + CH, oy + CH); T = G["net"].T; org = (ox + CH / 2, oy + CH / 2, 0.); gm, dm, sm, det = Mesh(), Mesh(), Mesh(), Mesh(); am = G["amesh"].get(key) or Mesh(); col = []; props = collections.defaultdict(list)
    if b.intersects(box(*WIN)):
        for name, g, layer, dz, tint in G["layers"]:
            q = shapely.clip_by_rect(g, ox, oy, ox + CH, oy + CH)
            if q.is_empty: continue
            slab(gm, col, q, layer, dz, tint, ox, oy)
            if name == "curb":
                pass
        rb = shapely.clip_by_rect(G["road"], ox - 1, oy - 1, ox + CH + 1, oy + CH + 1); bb = b.exterior.buffer(.01)
        for q in geoms(rb):                       # curb faces look at the carriageway
            for r in [q.exterior, *q.interiors]:
                c = np.array(r.coords); ar = Polygon(r).exterior.is_ccw; inner = r is not q.exterior; md = (c[:-1] + c[1:]) / 2; inb = (md[:, 0] > ox) & (md[:, 0] < ox + CH) & (md[:, 1] > oy) & (md[:, 1] < oy + CH); s = c[1:] - c[:-1]; ln = np.hypot(s[:, 0], s[:, 1]); inb &= ln > .02
                if not inb.any(): continue
                A, Bv = c[:-1][inb], c[1:][inb]; s, ln = s[inb], ln[inb]; sg = 1. if ar else -1.; nn = np.stack([-s[:, 1], s[:, 0]], 1) / ln[:, None] * sg * (-1 if inner else 1); za, zb = T(A[:, 0], A[:, 1]), T(Bv[:, 0], Bv[:, 1]); k = len(A); P = np.concatenate([np.column_stack([A, za - .03]), np.column_stack([Bv, zb - .03]), np.column_stack([Bv, zb + .16]), np.column_stack([A, za + .16])]); N = np.concatenate([np.column_stack([nn, np.zeros(k)])] * 4); i = np.arange(k); U = np.concatenate([np.column_stack([0 * ln, 0 * ln]), np.column_stack([ln, 0 * ln]), np.column_stack([ln, 0 * ln + .19]), np.column_stack([0 * ln, 0 * ln + .19])])
                yb = ((A[:, 0] + A[:, 1]) // 1.0 % 2)[:, None]; paint = np.array([1.05, 1.05, 1.02]); C = np.concatenate([np.column_stack([np.tile(paint, (k, 1)), np.ones(k)])] * 4); gm.add(P, N, U, np.concatenate([np.stack([i, i + k, i + 2 * k], 1), np.stack([i, i + 2 * k, i + 3 * k], 1)]), (CONC, 1), C); col.append((P, np.concatenate([np.stack([i, i + k, i + 2 * k], 1), np.stack([i, i + 2 * k, i + 3 * k], 1)])))
        col.extend(G["wcol"].get(key, [])); jb = shapely.clip_by_rect(G["joob"], ox, oy, ox + CH, oy + CH); walls(gm, col, jb, -.38, .15, CONC, (.5, .49, .47), True)
        for R in G["ramps"]:
            e = R["e"]; p, z = R["p"], R["z"]; c = p.mean(0)
            if not b.contains(Point(*c)): 
                if not R["poly"].intersects(b): continue
            t = np.gradient(p, axis=0); t /= np.linalg.norm(t, axis=1, keepdims=True); n = np.stack([t[:, 1], -t[:, 0]], 1); mid = (p[:-1] + p[1:]) / 2; own = (mid[:, 0] >= ox) & (mid[:, 0] < ox + CH) & (mid[:, 1] >= oy) & (mid[:, 1] < oy + CH); hw = e["w"] / 2; l = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(p, axis=0).T))]); sl = np.gradient(z, l) if len(l) > 1 else 0 * z
            for i in np.nonzero(own)[0]:
                a, d = p[i], p[i+1]; e0, e1 = (.3 if i == 0 else 0), (.3 if i == len(p) - 2 else 0); A = a - t[i] * e0; D = d + t[i+1] * e1; q = [(*(A - n[i] * hw), z[i]), (*(D - n[i+1] * hw), z[i+1]), (*(D + n[i+1] * hw), z[i+1]), (*(A + n[i] * hw), z[i])]; gm.add(q, (0, 0, 1), [(v[0], v[1]) for v in q], [[0, 1, 2], [0, 2, 3]], (ASPH, 0)); col.append((np.array(q), np.array([[0, 1, 2], [0, 2, 3]])))
                lit = R["off"][i] < 0; g0, g1 = T(*a), T(*d)
                for s in (1, -1):
                    o0, o1 = a + s * n[i] * (hw + .02), d + s * n[i+1] * (hw + .02); pm = Point(*((o0 + o1) / 2 + s * n[i] * .7)); zz = (z[i] + z[i+1]) / 2
                    if any(Q is not R and Q["poly"].contains(pm) and abs(Q["z"].mean() - zz) < 3.2 for Q in G["ramps"]) or (abs(R["off"][i]) < .9 and G["road"].contains(pm)): continue
                    if lit: h0, h1 = (z[i] + 4.9, z[i+1] + 4.9) if e["tun"] else (g0 + 1.0, g1 + 1.0); w = [(*o0, z[i] - .05), (*o1, z[i+1] - .05), (*o1, h1), (*o0, h0)]; nn = (*(-s * n[i]), 0)
                    else: w = [(*o0, z[i] - .05), (*o1, z[i+1] - .05), (*o1, z[i+1] + .95), (*o0, z[i] + .95)]; nn = (*(-s * n[i]), 0)
                    uv = ((l[i], w[0][2]), (l[i+1], w[1][2]), (l[i+1], w[2][2]), (l[i], w[3][2])); ct = (.78, .77, .75) if not e["tun"] else (.9, .88, .82); gm.quad(*w, uv, (CONC, 0), ct, nn); col.append((np.array(w), np.array([[0, 1, 2], [0, 2, 3]]))); wo = [(x + s * n[i][0] * .3, y + s * n[i][1] * .3, h) for x, y, h in w]
                    if not e["tun"]: gm.quad(wo[0], wo[1], wo[2], wo[3], uv, (CONC, 0), ct, (*(s * n[i]), 0)); gm.quad(w[3], w[2], wo[2], wo[3], uv2=(CONC, 0), col=ct, n=(0, 0, 1))
                    if not lit: gm.quad((*wo[0][:2], z[i] - 1.1), (*wo[1][:2], z[i+1] - 1.1), wo[1], wo[0], uv, (CONC, 0), ct, (*(s * n[i]), 0)); (R["off"][i] < 3.6) and gm.quad((*wo[0][:2], g0), (*wo[1][:2], g1), wo[1], wo[0], uv, (CONC, 0), ct, (*(s * n[i]), 0))
                if e["tun"]: gm.quad(*[(x, y, h + 4.9) for x, y, h in q], uv=[(x, y) for x, y, h in q], uv2=(CONC, 0), col=(.6, .6, .58), n=(0, 0, -1)); dm.quad(*[(*(a * (1 - f) + d * f + n[i] * g), (z[i] * (1 - f) + z[i+1] * f) + 4.85) for f, g in ((.2, -.15), (.6, -.15), (.6, .15), (.2, .15))], uv2=(PAINT, 2), col=(1, .93, .78), n=(0, 0, -1))
                if not lit and R["off"][i] > 3: gm.quad(*[(x, y, h - 1.1) for x, y, h in q], uv2=(CONC, 0), col=(.6, .6, .6), n=(0, 0, -1)); (i % 4 == 0) and gm.tube([(*a, g0), (*a, z[i] - 1.)], .6, 12, (CONC, 0), (.8, .8, .8, 1))
        # portal headwalls
        for R in G["ramps"]:
            e = R["e"]
            if e["tun"]:
                for i, s in ((0, -1), (len(R["p"]) - 1, 1)):
                    c = R["p"][i]
                    if ox <= c[0] < ox + CH and oy <= c[1] < oy + CH:
                        j = 1 if i == 0 else i - 1; t = (R["p"][i] - R["p"][j]); t /= np.linalg.norm(t); n = np.array([t[1], -t[0]]) * (e["w"] / 2 + .4); z0 = R["z"][i] + 4.6; z1 = float(T(*c)) + 1.0; c2 = c + t * .05
                        if z1 > z0: gm.quad((*(c2 - n), z0), (*(c2 + n), z0), (*(c2 + n), z1), (*(c2 - n), z1), ((0, 0), (8, 0), (8, 1.5), (0, 1.5)), (CONC, 0), (.85, .84, .8), (*t, 0)); 
        # markings
        jn = G["jn"]
        for e in G["E"]:
            if not b.intersects(e["ln"].buffer(1)) or e["cls"] in ("service", "living_street"): continue
            l = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(e["p"], axis=0).T))]); a = jn.get(e["u"], 0) if G["deg"][e["u"]] > 2 else 0; c = jn.get(e["v"], 0) if G["deg"][e["v"]] > 2 else 0; a, c = a, l[-1] - c
            if c - a < 5: continue
            q = np.unique(np.concatenate([[a], l[(l > a) & (l < c)], [c]])); mid = e["ln"].interpolate((a + c) / 2)
            if not (ox <= mid.x < ox + CH and oy <= mid.y < oy + CH): continue
            p = np.stack([np.interp(q, l, e["p"][:, 0]), np.interp(q, l, e["p"][:, 1])], 1); z = np.interp(q, l, e["z"]); lw = e["lw"]; tot = e["f"] + e["b"]; wht = (.82, .82, .80); yel = (.80, .58, .12)
            if e["cls"] in ("residential", "unclassified"): continue
            for i in range(1, tot):
                o = tot * lw / 2 - i * lw
                if not e["one"] and i == e["f"]: mark(dm, p, z, o - .1, .12, None, yel); mark(dm, p, z, o + .1, .12, None, yel)
                else: mark(dm, p, z, o, .13, (3., 5.), wht)
            if e["one"] and tot > 1 or e["cls"] in ("trunk", "primary", "secondary"): mark(dm, p, z, tot * lw / 2 + .05, .14, None, wht); mark(dm, p, z, -tot * lw / 2 - .05, .14, None, yel if e["one"] else wht)
            if e["cls"] in ("primary", "secondary") and not np.any(e["off"]):
                for sd in ((1, -1) if not e["one"] else (1,)):
                    o_ = sd * (e["w"] / 2 + e["sw"] * .62); l_ = LineString(p).parallel_offset(abs(o_), "right" if o_ > 0 else "left")
                    if l_.geom_type == "LineString" and l_.length > 6 and G["walkp"].contains(l_): c_ = np.array(l_.coords); mark(dm, c_, T(c_[:, 0], c_[:, 1]) + .15, 0, .32, None, (.62, .46, .12), .012)
            if e["v"] in G["sigN"]:
                t = p[-1] - p[-2]; t /= np.linalg.norm(t); n = np.array([t[1], -t[0]]); s0, s1 = (-tot * lw / 2, tot * lw / 2) if e["one"] else (0, tot * lw / 2); c0 = p[-1] - t * .5; dm.quad(*[(*(c0 + n * u + t * v), z[-1] + .016) for u, v in ((s0, 0), (s1, 0), (s1, .4), (s0, .4))], uv=((0, 0), (1, 0), (1, .1), (0, .1)), uv2=(PAINT, 0), col=wht, n=(0, 0, 1))
        for (x, y), a, w, z in G["cross"]:
            if ox <= x < ox + CH and oy <= y < oy + CH:
                t, n = np.array([math.cos(a), math.sin(a)]), np.array([math.sin(a), -math.cos(a)])
                for u in np.arange(-w / 2 + .35, w / 2 - .2, .95): c = np.array([x, y]) + n * u; dm.quad(*[(*(c + n * g + t * f), z + .017) for g, f in ((-.22, -1.7), (.22, -1.7), (.22, 1.7), (-.22, 1.7))], uv=[(c[0] + i, c[1] + j) for i, j in ((0, 0), (.4, 0), (.4, 3), (0, 3))], uv2=(PAINT, 0), col=(.82, .82, .8), n=(0, 0, 1))
    # buildings
    ff = G["front"]
    for bi in G["Bk"].get(key, ()):
        B = G["B"][bi]; q, n, z = B["q"], B["n"], B["z"] - .4; c = np.array(q.exterior.coords); hv = hsh(B["id"], 2); top = z + .4 + n * 3.2; st = int(hsh(B["id"], 3) * 7) if q.area < 1400 else [2, 5, 4, 1, 15][int(hsh(B["id"], 3) * 4.99)]; st = 0 if st == 5 and q.area < 400 else st; old = min(1., max(0., (B["c"][0] - 1200) / 2600)); hs = hsh(B["id"], 31); st = 17 if B["ins"] and q.area < 900 and hs < .05 + .17 * old else 18 if B["ins"] and q.area < 1400 and hs < .16 + .17 * old else 19 if B["ins"] and q.area > 900 and hs > .86 else st; bk = B["ins"] and B["c"][0] > 4450
        tv = .84 + .22 * hsh(B["id"], 4); tint = np.array([tv * (1 + .05 * (hv - .5)), tv, tv * (1 - .10 * hsh(B["id"], 5))]); sd = hsh(B["id"], 6); side = 7 if hsh(B["id"], 7) < .62 else 8
        for i, (a, d) in enumerate(zip(c[:-1], c[1:])):
            L = math.dist(a, d)
            if L < .05: continue
            nn = ((d[1] - a[1]) / L, (a[0] - d[0]) / L, 0); fr = ff.get((bi, i)); by = max(1, round(L / 3.2)); 
            if B["ins"] and fr is None and L > 7.5 and n > 2 and hsh(B["id"], i, 40) < .34 and hsh(B["id"], i) < .72:      # painted blind wall, only where the street can see it
                m_ = (a + d) / 2; N_ = np.array(nn[:2]); ray = LineString([m_ + N_ * .6, m_ + N_ * 13])
                if not any(G["B"][o]["q"].intersects(ray) for o in G["Bt"].query(ray) if o != bi) and len(G["rt"].query(Point(*m_), predicate="dwithin", distance=48)):
                    S_ = min(L - .8, top - z - 2.6, 13.); c_ = m_ + N_ * .07; h_ = top - .3 - S_; v_ = (d - a) / L * S_ / 2; am.quad((*(c_ - v_), h_), (*(c_ + v_), h_), (*(c_ + v_), h_ + S_), (*(c_ - v_), h_ + S_), auv(("m_damavand", "m_birds", "m_garden", "m_arcade")[int(hsh(B["id"], i, 41) * 3.99)]), (0, .06), (1, 1, 1, 1), nn)
            blind = fr is None and hsh(B["id"], i) < .72
            if blind and B["ins"] and L > 5 and hsh(B["id"], i, 43) < .8:      # walls facing open space have windows, party walls stay blind
                m_ = (a + d) / 2; N_ = np.array(nn[:2]); ray = LineString([m_ + N_ * .4, m_ + N_ * 7]); blind = any(G["B"][o]["q"].intersects(ray) for o in G["Bt"].query(ray) if o != bi)
            if L < 1.6 or (blind and B["ins"]) or (not B["ins"] and hsh(B["id"], i) < .35): sm.quad((*a, z), (*d, z), (*d, top + .7), (*a, top + .7), ((0, 0), (L / 6.4, 0), (L / 6.4, -(top + .7 - z) / 3.2), (0, -(top + .7 - z) / 3.2)), (side, sd), (*tint, 1), nn); continue
            u0 = int(hsh(B["id"], i, 8) * 2) * .5; u1 = u0 + by * .5; shop = fr is not None and hsh(B["id"], 9) < {"primary": .97, "trunk": .85, "secondary": .93, "tertiary": .72, "residential": .13}.get(fr, .06)
            gl = [9, 10, 11, 13, 14, 15, 9, 14][int(hsh(B["id"], i, 10) * 7.99)] if shop else ((20 if st == 17 else 12) if fr and L > 5 else st)
            if shop and bk and fr in ("primary", "secondary", "tertiary") and hsh(B["id"], i, 33) < .55: gl = 21
            elif shop and hsh(B["id"], i, 34) < .08: gl = 22
            sm.quad((*a, z + .4), (*d, z + .4), (*d, z + 3.6), (*a, z + 3.6), ((u0, 0), (u1, 0), (u1, -1), (u0, -1)), (gl, sd), (*tint, 1), nn); sm.quad((*a, z - .6), (*d, z - .6), (*d, z + .4), (*a, z + .4), ((0, 0), (L / 6.4, 0), (L / 6.4, -.3), (0, -.3)), (8, sd), (*(tint * .8), 1), nn)
            if n > 1: sm.quad((*a, z + 3.6), (*d, z + 3.6), (*d, top), (*a, top), ((u0, 0), (u1, 0), (u1, -(n - 1)), (u0, -(n - 1))), (st, sd), (*tint, 1), nn)
            sm.quad((*a, top), (*d, top), (*d, top + .7), (*a, top + .7), ((0, 0), (L / 6.4, 0), (L / 6.4, -.2), (0, -.2)), (side, sd), (*tint, 1), nn)
            if B["ins"] and (fr or n > 1):
                for t, *v in dressing(det, a, d, z + .4, n, st, L, by, shop, hv, (B["id"], i), bk): props[t].append(v)
                if fr and n > 1 and L > 4:
                    dv = (d - a) / L; Nn = np.array(nn[:2]); hb = hsh(B["id"], 35)
                    if st in (17, 19) or hb < .10: frieze(am, a, dv, Nn, L, top - .86, .62, f"v_{int(hb * 997) % 4}" if st == 19 or (st == 17 and hb < .25) else ("b_star", "b_eslimi", "b_brick", "b_boteh")[int(hb * 991) % 4], .10)
                    if st in (17, 18) and n > 2 and hb > .4: frieze(am, a, dv, Nn, L, z + .4 + 3.30, .40, "b_brick" if st == 18 else "b_star", .19)
                    if shop and n > 2 and L > 6 and hsh(B["id"], 36) < (.42 if fr in ("primary", "secondary") else .12):      # blade sign across the pavement
                        s_ = L * (.2 + .6 * hsh(B["id"], 37)); c_ = a + dv * s_ + Nn * .75; k_ = int(hsh(B["id"], 38) * 7.99); H_ = z + 5.6
                        for g in (1, -1): e_ = Nn * .5 * g; cc = c_ + dv * .055 * g * -1; am.quad((*(cc - e_), H_ - .75), (*(cc + e_), H_ - .75), (*(cc + e_), H_ + .75), (*(cc - e_), H_ + .75), auv(f"p_{k_}"), (0, 1.), (1, 1, 1, 1), (*(-dv * g), 0))
                        am.box((*(a + dv * s_ + Nn * .12), H_), (.03, .16, .05), math.atan2(dv[1], dv[0]), uv2=(4, 0), col=(.2, .2, .2, 1))
        v, t = tri(q); sm.add(np.column_stack([v, np.full(len(v), top + .02)]), (0, 0, 1), v / 5, t, (16, sd), (*(tint * .95), 1)); inn = q.buffer(-.18)
        if inn.geom_type == "Polygon" and not inn.is_empty:
            ic = np.array(shapely.geometry.polygon.orient(inn).exterior.coords)
            for a, d in zip(ic[:-1], ic[1:]):
                L = math.dist(a, d)
                if L > .3: sm.quad((*a, top), (*d, top), (*d, top + .7), (*a, top + .7), ((0, 0), (L / 6.4, 0), (L / 6.4, -.2), (0, -.2)), (8, sd), (*(tint * .9), 1), (-(d[1] - a[1]) / L, -(a[0] - d[0]) / L, 0))
        if B["ins"] and q.area > 40 and not B.get("dome"):
            r = np.random.default_rng(int(hv * 1e9)); x0, y0, x1, y1 = q.bounds; e0 = c[1] - c[0]; yw = math.atan2(e0[1], e0[0]); rp = q.representative_point(); iq = q.buffer(-1.6)
            if n > 2 and iq.contains(rp): det_yaw = yw; sm.box((rp.x, rp.y, top + 1.3), (1.5, 2.1, 1.3), yw, 6.4, (side, sd), (*tint, 1), "XxYyZ")
            for _ in range(min(18, 3 + int(q.area / 38))):
                x, y = r.uniform(x0, x1), r.uniform(y0, y1)
                if iq.contains(Point(x, y)) and math.dist((x, y), (rp.x, rp.y)) > 3: k = r.random(); props["cooler" if k < .5 else "dish" if k < .85 else "tank"].append((x, y, top + .02, yw + (r.integers(4) * 1.571 if k < .5 else -.9 + r.normal(0, .15) if k < .85 else 0), 1., r.random()))
        if B["ins"]:
            zs = z; k = len(c) - 1; P = np.concatenate([np.column_stack([c[:-1], np.full(k, z - .5)]), np.column_stack([c[1:], np.full(k, z - .5)]), np.column_stack([c[1:], np.full(k, z + 8)]), np.column_stack([c[:-1], np.full(k, z + 8)])]); i = np.arange(k); col.append((P, np.concatenate([np.stack([i, i+k, i+2*k], 1), np.stack([i, i+2*k, i+3*k], 1)])))
    for t, L in G["props"].items():
        for v in L:
            if ox <= v[0] < ox + CH and oy <= v[1] < oy + CH: props[t].append(v)
    if key in G["smesh"]: pass
    if col:
        pts, n = [], 0
        for p, t in col: pts.append(p[t.ravel()])
        cp = np.concatenate(pts) - np.array(org); cp = np.stack([cp[:, 0], cp[:, 2], -cp[:, 1]], 1)
    else: cp = None
    sg = G["smesh"].get(key); o = {"key": list(key), "org": [org[0], 0., -org[1]], "ground": gm.arrays(org), "marks": dm.arrays(org), "shell": sm.arrays(org), "detail": det.arrays(org), "signs": sg.arrays(org) if sg else None, "art": am.arrays(org), "col": cp, "props": {}}
    for t, L in props.items(): a = np.array([v[:6] for v in L], float); o["props"][t] = np.column_stack([a[:, 0] - org[0], a[:, 2], -(a[:, 1] - org[1]), a[:, 3], a[:, 4], a[:, 5]]).ravel()
    save(f"{OUT}/chunks/{cx}_{cy}.bin", o); return key, gm.n, sm.n, det.n, len(cp) if cp is not None else 0

SKC = 2350.                                    # centre of the long playable strip
def skyline(T):
    """Real Alborz relief from Copernicus GLO-30 in rings around the square, with Earth curvature."""
    d = np.load(f"{RAW}/dem.npz"); a, t = d["far"], d["far_t"]; az = np.linspace(0, 2 * np.pi, 361); R = np.concatenate([np.linspace(4300, 12000, 14), np.geomspace(13000, 52000, 46)]); rr, aa = np.meshgrid(R, az, indexing="ij"); x, y = SKC + rr * np.sin(aa), rr * np.cos(aa); lo, la = to_lonlat(x, y); z = map_coordinates(a, [(la - t[1]) / t[3] - .5, (lo - t[0]) / t[2] - .5], order=1, mode="nearest") - T.z0
    z = z - rr ** 2 / (2 * 7.4e6); z[0] = T(x[0], y[0]) - 8; z[1:14] -= 10; m = Mesh(); P = np.stack([x, y, z], -1); m.grid(P, np.stack([x / 1000, y / 1000], -1), out=(0, 0, 1)); return m.arrays()

def far_ground():
    """Always-resident coarse ground so that streets never end in a void beyond the streaming radius."""
    global CELL
    keep, CELL = CELL, 50.; op = G["open_"].buffer(.5); G["far"] = []; tot = 0
    for i in range(int(WIN[0] // 1000), int(WIN[2] // 1000) + 1):              # 1 km tiles so that the camera culls most of it
        m = Mesh(); o2 = shapely.clip_by_rect(op, i * 1000 - 5, -9e3, i * 1000 + 1005, 9e3)
        for name, g, layer, dz, tint in G["layers"]:
            if name in ("curb", "joob"): continue
            g = shapely.clip_by_rect(g, i * 1000, -9e3, i * 1000 + 1000, 9e3)
            if not g.is_empty: slab(m, [], g.difference(o2).buffer(.35, join_style=2).simplify(.5), layer, {"road": -.13, "walk": -.09, "plaza": -.085, "fore": -.09, "girih": -.085}.get(name, -.1), tint, 0, 0)
        if m.n: save(OUT + f"/farground_{i}.bin", m.arrays()); G["far"].append(i); tot += m.n
    CELL = keep; print("far ground verts", tot, flush=True)
def cached_prepare():
    """The polygon stage takes about a minute; its result is reused until its code or its inputs change."""
    import pickle, inspect, glob
    src = inspect.getsource(prepare) + open(HERE + "/roadnet.py").read() + open(HERE + "/config.py").read() + open(HERE + "/corrections.json").read() + "".join(f"{f}{os.path.getsize(f)}{os.path.getmtime(f)}" for f in sorted(glob.glob(RAW + "/*")))
    d = HERE + "/../build"; os.makedirs(d, exist_ok=True); f = f"{d}/geometry_{hashlib.md5(src.encode()).hexdigest()[:12]}.pkl"
    if os.path.exists(f): net, g, sq, eq = pickle.load(open(f, "rb")); G.update(g); SQUARES[:] = sq; globals().update(eq); print("geometry stage reused", flush=True); return net
    net = prepare(); [os.remove(q) for q in glob.glob(d + "/geometry_*.pkl")]; pickle.dump((net, dict(G), SQUARES, {"EQ": EQ, "EQR": EQR}), open(f, "wb")); return net
def main():
    net = cached_prepare(); E = net.edges; os.makedirs(OUT + "/chunks", exist_ok=True)
    for f in os.listdir(OUT + "/chunks"): os.remove(f"{OUT}/chunks/{f}")
    G["rt"] = STRtree([e["ln"] for e in E]); De, adj, L, first, sigc, deg = lanes(net); print("directed edges", len(De), "lanes+connectors", len(L), "signals", len(sigc), "restrictions", len(net.rel), flush=True)
    G["jn"] = {}
    for e in E:
        for n in (e["u"], e["v"]): G["jn"][n] = max(G["jn"].get(n, 0), e["w"] / 2 + 3)
    G["sigN"] = {l["node"] for l in L if l["sig"] >= 0}; G["cross"] = []
    for id, n in net.N.items():
        if n[2].get("highway") == "crossing" or n[2].get("crossing") in ("zebra", "marked", "uncontrolled", "traffic_signals"):
            x, y = net.xy[id]; js = G["rt"].query(Point(x, y), predicate="dwithin", distance=.5)
            for j in js[:1]:
                e = E[j]
                if e["cls"] != "service" and not e["tun"]: s = e["ln"].project(Point(x, y)); p, q = e["ln"].interpolate(max(0, s - .6)), e["ln"].interpolate(s + .6); G["cross"].append(((x, y), math.atan2(q.y - p.y, q.x - p.x), e["w"], float(np.interp(s, np.concatenate([[0], np.cumsum(np.hypot(*np.diff(e["p"], axis=0).T))]), e["z"]))))
    flush = sign_atlas(E); B = G["B"]; Bt = STRtree([b["q"] for b in B]); G["Bt"] = Bt; G["front"] = {}; G["Bk"] = collections.defaultdict(list)
    for i, b in enumerate(B):
        G["Bk"][(int(b["c"][0] // CH), int(b["c"][1] // CH))].append(i)
        if not b["ins"]: continue
        c = np.array(b["q"].exterior.coords)
        for k, (p, q) in enumerate(zip(c[:-1], c[1:])):
            l = math.dist(p, q)
            if l < 2: continue
            n = np.array([q[1] - p[1], p[0] - q[0]]) / l; m = (p + q) / 2; ray = LineString([m + n * .3, m + n * 36]); hit = [j for j in G["rt"].query(ray, predicate="intersects")]
            if not hit: continue
            ds = [(ray.project(ray.intersection(E[j]["ln"]).representative_point()), j) for j in hit]; d, j = min(ds); lim = E[j]["w"] / 2 + (26 if E[j]["cls"] in ("primary", "secondary") else 15)
            if d < lim and not any(o != i for o in Bt.query(LineString([m + n * .3, m + n * max(.5, d)]), predicate="intersects")): G["front"][(i, k)] = E[j]["cls"]
    G["lanes"] = L; G["props"], G["smesh"] = furnish(net); flush(); far_ground()
    slt = STRtree([LineString(l["p"][:, :2]) for l in L if len(l["p"]) > 1])
    for ci, c in enumerate(sigc):
        for l in L:
            if l["sig"] == ci and l["j"] == 0: p = l["p"]; t = p[-1] - p[-2]; a = math.atan2(t[1], t[0]); e = E[De[l["e"]]["e"]]; q = next((c for o in (1.4, 1.8, 2.4, 3.2, 4.2, 5.5, 7.) for b_ in (0., -2., 2., -4.) if not len(slt.query(Point(*(c := p[-1][:2] + np.array([math.sin(a), -math.cos(a)]) * (e["lw"] / 2 + o) + np.array([math.cos(a), math.sin(a)]) * b_)), predicate="dwithin", distance=1.45))), p[-1][:2] + np.array([math.sin(a), -math.cos(a)]) * (e["lw"] / 2 + 1.4)); G["props"]["signal"].append((q[0], q[1], float(net.T(*q)) + .15, a, 1., ci * 2 + l["ph"]))
    keys = sorted(set(G["Bk"]) | {(i, j) for i in range(int(WIN[0] // CH), int(WIN[2] // CH) + 1) for j in range(int(WIN[1] // CH), int(WIN[3] // CH) + 1)})
    with Pool(4) as p: st = p.map(chunk, keys, chunksize=2)
    print("chunks", len(st), "verts ground/shell/detail", [sum(s[i] for s in st) for i in (1, 2, 3)], "col", sum(s[4] for s in st), "props", {k: len(v) for k, v in G["props"].items()}, flush=True)
    # lane graph + nav
    g3 = lambda p: np.stack([p[:, 0], p[:, 2], -p[:, 1]], 1); ptr = np.cumsum([0] + [len(l["p"]) for l in L]); fl = lambda k: (np.cumsum([0] + [len(l[k]) for l in L]), np.array([x for l in L for x in l[k]] or [0])); np_, nx = fl("nx"); cp, cf = fl("cf")
    save(OUT + "/graph.bin", {"pts": g3(np.concatenate([l["p"] for l in L])), "ptr": ptr, "nxp": np_, "nx": nx, "cfp": cp, "cf": cf, "speed": np.array([l["sp"] for l in L], float), "edge": np.array([l["e"] for l in L]), "lane": np.array([l["j"] for l in L]), "con": np.array([int(l["con"]) for l in L]), "bus": np.array([int(l["bus"]) for l in L]), "rank": np.array([l["rank"] for l in L]), "sig": np.array([l["sig"] for l in L]), "ph": np.array([l["ph"] for l in L]), "turn": np.array([l["turn"] for l in L]),
        "first": np.array(first and [first[k] for k in range(len(De))]), "nl": np.array([d["n"] for d in De]), "way": np.array([d["e"] for d in De]), "adjp": np.cumsum([0] + [len(a) for a in adj]), "adj": np.array([x for a in adj for x in a]), "elen": np.array([E[d["e"]]["L"] for d in De], float), "espd": np.array([E[d["e"]]["sp"] for d in De], float),
        "win": [WIN[0], -WIN[3], WIN[2], -WIN[1]], "nsig": len(sigc), "ways": [{"p": g3(np.column_stack([e["p"], e["z"]])), "w": float(e["w"]), "c": RANK[e["cls"]], "n": e["name"], "en": e["en"], "id": e["id"], "tun": e["tun"]} for e in E]})
    # searchable places
    pl = []; 
    for f in json.load(open(f"{RAW}/overture_place.geojson"))["features"]: pass
    for id, w in list(net.N.items()) + list(net.W.items()):
        t = w[2] if isinstance(w, list) else w["tags"]
        if t.get("name") and (t.get("amenity") in ("hospital", "university", "library", "theatre", "place_of_worship", "bus_station", "fuel", "parking", "police", "school") or t.get("railway") == "station" or t.get("station") or t.get("leisure") == "park" or t.get("tourism")):
            x, y = net.xy[id] if isinstance(w, list) else np.mean([net.xy[n] for n in w["nodes"] if n in net.xy], 0)
            if WIN[0] < x < WIN[2] and WIN[1] < y < WIN[3]: pl.append({"n": fa(t), "en": t.get("name:en", ""), "x": float(x), "z": float(-y), "k": t.get("amenity") or t.get("railway") or t.get("leisure") or t.get("tourism") or ""})
    seen = {}
    for e in E:
        if e["name"] and e["L"] > seen.get(e["name"], (0,))[0]: seen[e["name"]] = (e["L"], e)
    for n, (l, e) in seen.items(): c = e["p"][len(e["p"]) // 2]; pl.append({"n": n, "en": e["en"], "x": float(c[0]), "z": float(-c[1]), "k": "street"})
    save(OUT + "/places.bin", pl)
    sh = next((net.xy[w["nodes"][0]] for w in net.W.values() if "دانشگاه" in w["tags"].get("name", "") and "صنعتی شریف" in w["tags"].get("name", "") and w["tags"].get("amenity") == "university" and w["nodes"][0] in net.xy), (1400, 0)); az = lambda x: min(((e["p"][len(e["p"]) // 2], abs(e["p"][:, 0].mean() - x)) for e in E if e["cls"] == "primary" and "آزادی" in e["name"] and e["L"] > 40 and e["p"][-1, 0] < e["p"][0, 0]), key=lambda q: q[1])[0]
    utx = G["landmarks"]["utgate"]; spots = [["میدان آزادی", 431., -20., -1., 0.], ["خیابان آزادی", float(az(2300)[0]), float(-az(2300)[1]), -1., 0.], ["میدان انقلاب", float(EQ[0] - 170), float(-EQ[1]), 1., 0.], ["سردر دانشگاه تهران", float(utx[0] + 60), float(-utx[1] + 16), -1., 0.]]; print("spots", spots); json.dump({"square": EQ, "gate": utx[:2]}, open("../docs/landmarks.json", "w"))
    ext = [e for e in E]; km = lambda s: round(sum(e["L"] for e in s) / 1000, 2)
    save(OUT + "/world.bin", {"win": [WIN[0], -WIN[3], WIN[2], -WIN[1]], "chunks": [list(k) for k in keys], "ch": CH, "far": G["far"], "spots": spots, "sky": skyline(net.T)})
    ground = {}; cov = {"window_m": WIN, "osm_date": PLANET_DATE, "drivable_km": km([e for e in E if not e["priv"]]), "by_class_km": {c: km([e for e in E if e["cls"] == c]) for c in DRIVE}, "buildings": sum(b["ins"] for b in B), "buildings_height_tagged": sum(b["ins"] and not b["est"] for b in B), "edges_lanes_tagged_km": km([e for e in E if e["lanes_tagged"]]), "turn_restrictions": len(net.rel), "signal_clusters": len(sigc), "chunks": len(st)}
    json.dump(cov, open(HERE + "/../docs/coverage.json", "w"), indent=1); print(cov)
    # outer ground skirt between the playable window and the skyline
    m = Mesh(); xs = np.arange(-3000, 7701, 100.); ys = np.arange(-4400, 4401, 100.); xx, yy = np.meshgrid(xs, ys); zz = net.T(xx, yy) - .35; inside = (xx > WIN[0]) & (xx < WIN[2]) & (yy > WIN[1]) & (yy < WIN[3]); zz = np.where(inside, zz - 14, zz); P = np.stack([xx, yy, zz], -1); m.grid(P, np.stack([xx, yy], -1), (CONC, 0), (.62, .6, .56, 1), out=(0, 0, 1)); save(OUT + "/outer.bin", m.arrays())
if __name__ == "__main__": main()

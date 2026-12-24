"""OSM ways -> graded road graph and lane graph for the playable window."""
import json, math, os, re, collections, heapq, numpy as np, shapely
from shapely.geometry import LineString, Point, Polygon, box
from shapely.strtree import STRtree
from scipy.ndimage import gaussian_filter, minimum_filter, map_coordinates
from config import *
WIN = (-700., -600., 1500., 700.)            # playable window, metres (W,S,E,N)
DRIVE = dict(trunk=(3.5, 3, .5, 3.0, 60), trunk_link=(3.6, 1, .8, 1.5, 40), primary=(3.35, 3, .5, 4.5, 60), primary_link=(3.6, 1, .8, 3., 40), secondary=(3.3, 2, .5, 3.6, 50), secondary_link=(3.6, 1, .6, 3., 40), tertiary=(3.2, 1, .8, 2.6, 40),
             tertiary_link=(3.4, 1, .6, 2.4, 30), unclassified=(3.1, 1, .5, 1.8, 30), residential=(3.0, 1, .4, 1.5, 30), living_street=(2.6, 1, .2, 1.0, 20), service=(2.6, 1, .1, 0., 15))
# class: lane width m, default lanes per direction, extra margin per side, sidewalk width, default km/h   (widths are estimates)
RANK = {k: i for i, k in enumerate(["trunk", "primary", "trunk_link", "secondary", "primary_link", "tertiary", "secondary_link", "tertiary_link", "unclassified", "residential", "living_street", "service"])}
CORR = os.path.join(HERE, "corrections.json")   # manual, keyed by stable OSM id; survives re-import

class Terrain:
    def __init__(s):
        d = np.load(f"{RAW}/dem.npz"); a = d["near"]; s.t = d["near_t"]; s.raw = a
        g = minimum_filter(gaussian_filter(a, .7), 5); s.g = gaussian_filter(g, 4.0); s.z0 = 0.; s.z0 = float(s(np.array([0.]), np.array([0.]))[0])
    def __call__(s, x, y):
        x, y = np.broadcast_arrays(np.asarray(x, float), np.asarray(y, float)); sh = x.shape; lo, la = to_lonlat(x.ravel(), y.ravel()); c = (lo - s.t[0]) / s.t[2] - .5; r = (la - s.t[1]) / s.t[3] - .5; return map_coordinates(s.g, [r, c], order=1, mode="nearest").reshape(sh) - s.z0
def smooth(t): t = np.clip(t, 0, 1); return t * t * (3 - 2 * t)
def dens(p, step):
    p = np.asarray(p, float); l = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(p, axis=0).T))]); q = np.unique(np.concatenate([l, np.linspace(0, l[-1], max(2, int(l[-1] / step) + 1))])); q = q[np.concatenate([[True], np.diff(q) > .05])]; return np.stack([np.interp(q, l, p[:, 0]), np.interp(q, l, p[:, 1])], 1)
def fa(t): return t.get("name:fa") or t.get("name") or ""

class Net:
    def __init__(s):
        O = json.load(open(f"{RAW}/osm.json")); s.N = {int(k): v for k, v in O["nodes"].items()}; s.W = {int(k): v for k, v in O["ways"].items()}; s.T = Terrain()
        s.rel = json.load(open(f"{RAW}/osm_relations.json")) if os.path.exists(f"{RAW}/osm_relations.json") else []; s.corr = json.load(open(CORR)) if os.path.exists(CORR) else {}
        s.xy = {k: to_local(v[0], v[1]) for k, v in s.N.items()}; s.edges = []; s.cut = {}; s.build(); s.grade()
    def build(s):
        use = collections.Counter(); keep = {}; X0, Y0, X1, Y1 = WIN
        for id, w in s.W.items():
            t = dict(w["tags"]); t.update(s.corr.get(str(id), {})); h = t.get("highway")
            if h not in DRIVE or t.get("area") == "yes" or t.get("drop"): continue
            if h == "service" and t.get("service") in ("drive-through", "emergency_access"): continue
            ns = [n for n in w["nodes"] if n in s.xy]
            if len(ns) < 2 or not any(X0 <= s.xy[n][0] <= X1 and Y0 <= s.xy[n][1] <= Y1 for n in ns): continue
            keep[id] = (ns, t)
            for i, n in enumerate(ns): use[n] += 2 if i in (0, len(ns) - 1) else 1
        inside = lambda n: X0 < s.xy[n][0] < X1 and Y0 < s.xy[n][1] < Y1; nid = -1
        for id, (ns, t) in keep.items():
            run, k = [], 0
            def flush():
                nonlocal run, k
                if len(run) > 1: s.edge(id, k, run, t); k += 1
                run = []
            for i, n in enumerate(ns):
                if inside(n):
                    if not run and i and not inside(ns[i-1]): run = [s.clip(ns[i-1], n, id)]
                    run.append(n)
                    if use[n] > 1 and len(run) > 1: flush(); run = [n]
                elif run: run.append(s.clip(n, run[-1], id)); flush()
            flush()
    def clip(s, out, inn, id):
        key = (out, inn)
        if key not in s.cut:
            g = LineString([s.xy[inn], s.xy[out]]).intersection(box(*WIN)); c = max(g.coords, key=lambda q: math.dist(q, s.xy[inn])); n = -len(s.cut) - 1; s.cut[key] = n; s.xy[n] = c
        return s.cut[key]
    def edge(s, way, k, ns, t):
        h = t["highway"]; lw, dl, mg, sw, sp = DRIVE[h]; ow = t.get("oneway"); one = ow in ("yes", "1", "-1") or t.get("junction") in ("roundabout", "circular") or (h in ("trunk", "trunk_link", "primary_link") and ow != "no")
        if ow == "-1": ns = ns[::-1]
        try: ln = int(float(t.get("lanes", 0)))
        except ValueError: ln = 0
        f, b = (ln or dl, 0) if one else (max(1, (ln or 2 * dl) - (ln or 2 * dl) // 2), max(1, (ln or 2 * dl) // 2))
        try: wd = float(re.match(r"[\d.]+", t.get("width", "")).group())
        except Exception: wd = (f + b) * lw + 2 * mg + (1.2 if one and f == 1 else 0)
        if h == "service" and t.get("service") == "parking_aisle": wd = 5.
        try: sp = float(re.match(r"\d+", t.get("maxspeed", "")).group())
        except Exception: pass
        acc = t.get("motor_vehicle") or t.get("motorcar") or t.get("access"); bus = (t.get("bus") in ("yes", "designated") or t.get("psv") in ("yes", "designated")) and acc in ("no", "private"); lay = int(float(t.get("layer", 0))) if re.fullmatch(r"-?\d+", t.get("layer", "0")) else 0
        lvl = lay if (t.get("bridge") not in (None, "no") or t.get("tunnel") not in (None, "no")) else 0
        P = [s.xy[n] for n in ns]
        if LineString(P).length < .3: return
        s.edges.append(dict(id=f"w{way}_{k}", way=way, ns=ns, u=ns[0], v=ns[-1], cls=h, f=f, b=b, one=one, w=min(max(wd, 3.2), 24), lw=lw, sw=0 if t.get("junction") == "roundabout" and False else sw, sp=sp, name=fa(t), en=t.get("name:en", ""), bus=bus, priv=acc in ("no", "private") and not bus, lvl=lvl, tun=t.get("tunnel") not in (None, "no") and lay < 0, br=lvl > 0, dest=t.get("destination", ""), rb=t.get("junction") == "roundabout", lanes_tagged=bool(ln), p=dens(P, 6.)))
    def grade(s):
        """Vertical profile = smoothed ground + offset. Tunnels/bridges are pinned; approaches ease out along the graph."""
        D = 5.5; adj = collections.defaultdict(list)
        for i, e in enumerate(s.edges):
            e["ln"] = LineString(e["p"]); e["L"] = e["ln"].length; adj[e["u"]].append((e["v"], e["L"])); adj[e["v"]].append((e["u"], e["L"]))
        tr = STRtree([e["ln"] for e in s.edges]); pin = set()
        for e in s.edges:
            if e["lvl"]:
                for j in tr.query(e["ln"], predicate="crosses"):
                    q = s.edges[j]
                    if q["lvl"] == 0 and not ({q["u"], q["v"]} & {e["u"], e["v"]}): pin |= {q["u"], q["v"]} if q["L"] < 40 else set()
        s.off = {}
        def spread(src):
            d = {n: 0. for n in src}; h = [(0., n) for n in src]
            while h:
                a, n = heapq.heappop(h)
                if a > d[n] or a > 200: continue
                for m, l in adj[n]:
                    if a + l < d.get(m, 1e9): d[m] = a + l; heapq.heappush(h, (a + l, m))
            return d
        for lv in sorted({e["lvl"] for e in s.edges if e["lvl"]}):
            src = {n for e in s.edges if e["lvl"] == lv for n in (e["u"], e["v"])}; d = spread(src); H = D * lv + (.5 if lv > 0 else 0); hit = [d[n] for n in pin if n in d and n not in src]; run = float(np.clip(min(hit, default=105), 62, 105)) * (1 if abs(lv) == 1 else 1.7)
            for n, a in d.items():
                o = H * (1 - smooth(a / run))
                if abs(o) > abs(s.off.get(n, 0)): s.off[n] = o
            for e in s.edges:        # interior profile uses true distance along the edge
                if e["lvl"] == lv: e["prof"] = np.full(len(e["p"]), H)
                elif e["u"] in d or e["v"] in d:
                    q = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(e["p"], axis=0).T))]); a = np.minimum(d.get(e["u"], 1e9) + q, d.get(e["v"], 1e9) + q[-1] - q); o = H * (1 - smooth(a / run))
                    if np.abs(o).max() > .01 and np.abs(o).max() > np.abs(e.get("prof", np.zeros(1))).max(): e["prof"] = o
            print("grade level", lv, "ramp", round(run), "m, max grade", round(1.5 * abs(H) / run * 100, 1), "%")
        for e in s.edges:
            o = e.get("prof", np.zeros(len(e["p"]))); e["off"] = np.where(np.abs(o) < .03, 0, o); e["z"] = s.T(*e["p"].T) + e["off"]

def lanes(net):
    """Directed lane graph: visible geometry and connectivity are independent."""
    E = net.edges; out, inc, deg = collections.defaultdict(list), collections.defaultdict(list), collections.Counter()
    De = []
    for i, e in enumerate(E):
        if e["priv"]: continue
        for dr in ((1,) if e["one"] else (1, -1)):
            p = np.column_stack([e["p"], e["z"]])[::dr]; k = len(De); De.append(dict(e=i, dr=dr, u=e["u"] if dr > 0 else e["v"], v=e["v"] if dr > 0 else e["u"], p=p, n=e["f"] if dr > 0 else e["b"])); out[De[k]["u"]].append(k); inc[De[k]["v"]].append(k)
        deg[e["u"]] += 1; deg[e["v"]] += 1
    ban, only = set(), {}
    for r in net.rel:
        k = r["tags"].get("restriction") or r["tags"].get("restriction:motorcar") or ""; fr = [m[1] for m in r["members"] if m[2] == "from"]; to = [m[1] for m in r["members"] if m[2] == "to"]; via = [m[1] for m in r["members"] if m[2] == "via" and m[0] == "n"]
        for f in fr:
            for v in via:
                for t in to: (ban.add((f, v, t)) if k.startswith("no_") else only.setdefault((f, v), set()).add(t) if k.startswith("only_") else None)
    L = []; first = {}
    def trim(p, a, b):
        l = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(p[:, :2], axis=0).T))]); a, b = min(a, l[-1] * .4), min(b, l[-1] * .4); q = np.concatenate([[a], l[(l > a + .3) & (l < l[-1] - b - .3)], [l[-1] - b]]); return np.stack([np.interp(q, l, p[:, c]) for c in range(3)], 1)
    def offset(p, d):
        t = np.gradient(p[:, :2], axis=0); t /= np.linalg.norm(t, axis=1, keepdims=True) + 1e-9; q = p.copy(); q[:, 0] += t[:, 1] * d; q[:, 1] -= t[:, 0] * d; return q      # d>0 = right
    rad = {}
    for n in deg:
        ws = [E[De[k]["e"]] for k in out[n] + inc[n]]; rad[n] = (max(w["w"] for w in ws) / 2 + 3.0) if deg[n] > 2 else (4. if len({w["f"] for w in ws}) > 1 else .6)
    for k, d in enumerate(De):
        e = E[d["e"]]; first[k] = len(L); p = trim(d["p"], rad[d["u"]] if len(inc[d["u"]]) else 0, rad[d["v"]] if len(out[d["v"]]) else 0)
        for j in range(d["n"]):          # lane 0 = rightmost
            o = (d["n"] * e["lw"] / 2 - e["lw"] * (j + .5)) if e["one"] else e["lw"] * (d["n"] - j - .5); L.append(dict(p=offset(p, o), sp=e["sp"] / 3.6, e=k, j=j, nx=[], node=d["v"], con=False, bus=e["bus"], rank=RANK[e["cls"]], turn=0))
    adjm = [[] for _ in De]
    for k, d in enumerate(De):
        v = d["v"]; e = E[d["e"]]; c = [q for q in out[v] if not (De[q]["e"] == d["e"] and De[q]["dr"] != d["dr"])]; o = only.get((e["way"], v)); hs = d["p"][-1, :2] - d["p"][-2, :2]; ha = math.atan2(hs[1], hs[0])
        c = [q for q in c if (e["way"], v, E[De[q]["e"]]["way"]) not in ban and (o is None or E[De[q]["e"]]["way"] in o)]; ang = {}
        for q in c: g = De[q]["p"][1, :2] - De[q]["p"][0, :2]; ang[q] = (math.atan2(g[1], g[0]) - ha + math.pi) % (2 * math.pi) - math.pi
        c = [q for q in c if abs(ang[q]) < 2.75]
        if not c and not e["one"]: c = [q for q in out[v] if De[q]["e"] == d["e"] and De[q]["dr"] != d["dr"]]; ang = {q: math.pi for q in c}
        adjm[k] = c; c.sort(key=lambda q: ang[q]); tot = sum(De[q]["n"] for q in c)
        for ci, q in enumerate(c):
            m = De[q]["n"]; n = d["n"]; a = ang[q]
            if len(c) == 1: pr = [(i, min(i, m - 1)) for i in range(n)] + [(n - 1, i) for i in range(n, m)]
            elif abs(a) < .6 and n <= m: pr = [(i, i + (m - n if a > .1 else 0)) for i in range(n)]
            else:
                pos = ci / (len(c) - 1)            # rightmost exit from right lanes, leftmost from left lanes
                r0 = 0 if a < -.6 else (n - min(n, m) if a > .6 else int(round((n - min(n, m)) * pos))); pr = [(r0 + i, i if a <= .6 else m - min(n, m) + i) for i in range(min(n, m))]
            for i, j in pr:
                A, B = L[first[k] + i], L[first[q] + j]; p0, p3 = A["p"][-1], B["p"][0]; t0 = A["p"][-1] - A["p"][-2]; t1 = B["p"][1] - B["p"][0]; dd = np.linalg.norm(p3 - p0)
                if dd > 60: continue
                x = len(L); L.append(dict(p=None, sp=min(A["sp"], B["sp"], 4. + 9. * max(0, math.cos(a)) + dd * .12 if abs(a) > .35 else 99), e=q, j=j, nx=[first[q] + j], node=v, con=True, bus=B["bus"], rank=A["rank"], turn=1 if a < -.5 else -1 if a > .5 else 0)); A["nx"].append(x)
                t = np.linspace(0, 1, 9)[:, None]; k1, k2 = p0 + t0 / np.linalg.norm(t0) * dd * .42, p3 - t1 / np.linalg.norm(t1) * dd * .42; L[x]["p"] = (1-t)**3*p0 + 3*(1-t)**2*t*k1 + 3*(1-t)*t*t*k2 + t**3*p3
    # conflicts between connectors of the same junction cluster
    con = [i for i, l in enumerate(L) if l["con"]]; G = [LineString(L[i]["p"][:, :2]) for i in con]; tr = STRtree(G)
    for l in L: l["cf"] = []
    for a, b in tr.query(G, predicate="dwithin", distance=1.6).T:
        A, B = L[con[a]], L[con[b]]
        if a == b or abs(A["p"][:, 2].mean() - B["p"][:, 2].mean()) > 3: continue
        if np.allclose(A["p"][0], B["p"][0]): continue
        same = A["nx"] == B["nx"]
        if same or G[a].crosses(G[b]): A["cf"].append(con[b])
    # signals
    sig = [n for n, v in net.N.items() if v[2].get("highway") == "traffic_signals" or v[2].get("crossing") == "traffic_signals"]; sig = [n for n in sig if WIN[0] < net.xy[n][0] < WIN[2] and WIN[1] < net.xy[n][1] < WIN[3]]; cl = []
    for n in sig:
        for c in cl:
            if any(math.dist(net.xy[n], net.xy[m]) < 45 for m in c): c.append(n); break
        else: cl.append([n])
    for l in L: l["sig"], l["ph"] = -1, 0
    for ci, c in enumerate(cl):
        for l in L:
            if l["con"] or not l["nx"]: continue
            q = l["p"][-1]; m = min(math.dist(q[:2], net.xy[n]) for n in c)
            if m < 22 and deg[l["node"]] > 2 and l["rank"] <= 9: t = l["p"][-1] - l["p"][-2]; l["sig"] = ci; l["ph"] = int(abs(t[1]) > abs(t[0]))
    return De, adjm, L, first, [np.mean([net.xy[n] for n in c], 0) for c in cl], deg

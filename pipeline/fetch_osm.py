"""Fetch raw OSM objects for BBOX straight from the official dated planet PBF on AWS Open Data.

The planet is ~96 GB and sorted by type then id, so we never download it: way ids come from the
Overture extract (which records OSM provenance), and each id is located by binary search with small
HTTP range reads. Turn restrictions come from a scan of the relation section (~1.5 GB, streamed).
Output: raw/osm.json  {nodes:{id:[lon,lat,tags]}, ways:{id:{nodes,tags}}, relations:[...]}
"""
import bisect, json, os, re, shutil, struct, subprocess, sys, tempfile, threading, urllib.request, zlib
from concurrent.futures import ThreadPoolExecutor
from config import *

def varint(b, i):
    r = s = 0
    while True:
        c = b[i]; i += 1; r |= (c & 127) << s
        if c < 128: return r, i
        s += 7
def fields(b):
    i, n = 0, len(b)
    while i < n:
        k, i = varint(b, i); t = k & 7
        if t == 0: v, i = varint(b, i)
        elif t == 2: l, i = varint(b, i); v = b[i:i + l]; i += l
        elif t == 1: v = b[i:i + 8]; i += 8
        else: v = b[i:i + 4]; i += 4
        yield k >> 3, v
def packed(b, z=False, delta=False):
    o, i, a = [], 0, 0
    while i < len(b):
        v, i = varint(b, i)
        if z: v = (v >> 1) ^ -(v & 1)
        if delta: a += v; v = a
        o.append(v)
    return o

SIZE = int(urllib.request.urlopen(urllib.request.Request(PLANET, method="HEAD")).headers["Content-Length"])
def rng(a, n):
    for k in range(6):
        try:
            return urllib.request.urlopen(urllib.request.Request(PLANET, headers={"Range": f"bytes={a}-{min(SIZE, a+n)-1}"}), timeout=60).read()
        except Exception:
            if k == 5: raise

def blob_at(buf, i):
    """Return (data, next_index) for the blob starting at buf[i], or None if truncated."""
    if i + 4 > len(buf): return None
    hl = struct.unpack(">I", buf[i:i+4])[0]
    if i + 4 + hl > len(buf): return None
    h = dict(fields(buf[i+4:i+4+hl])); j = i + 4 + hl; ds = h[3]
    if j + ds > len(buf): return None
    for f, v in fields(buf[j:j+ds]):
        if f == 3: return zlib.decompress(v), j + ds
        if f == 1: return bytes(v), j + ds
    raise ValueError("unsupported blob compression")
SIG = re.compile(rb"\x00\x00\x00[\x0a-\x20]\x0a\x07OSMData")
def first_blob(off):
    n = 1 << 18
    while True:
        b = rng(off, n); m = SIG.search(b)
        if m:
            r = blob_at(b, m.start())
            if r: return off + m.start(), r[0], off + r[1]
        n *= 2
        if n > 1 << 26: return None

def head(data):
    """(kind, first id) of a block: 0 node, 1 way, 2 relation."""
    for f, v in fields(data):
        if f == 2:
            for g, w in fields(v):
                if g == 2:
                    for h, x in fields(w):
                        if h == 1: return 0, packed(x[:12] if len(x) > 12 else x, True)[0] if len(x) <= 12 else first_z(x)
                if g in (3, 4): return g - 2, next(x for h, x in fields(w) if h == 1)
def first_z(x):
    v, _ = varint(x, 0); return (v >> 1) ^ -(v & 1)

class Index:
    """Sparse (kind,id)->offset index refined by every probe; shared by all lookups."""
    def __init__(s): s.k, s.o, s.l = [(-1, 0)], [0], threading.Lock()
    def add(s, key, off):
        with s.l:
            i = bisect.bisect_left(s.k, key)
            if i < len(s.k) and s.k[i] == key: return
            s.k.insert(i, key); s.o.insert(i, off)
    def bounds(s, key):
        with s.l:
            i = bisect.bisect_right(s.k, key) - 1
            return s.o[i], (s.o[i+1] if i + 1 < len(s.o) else SIZE), s.k[i]
IX = Index()
CACHE = os.environ.get("OSM_BLOB_CACHE", os.path.join(tempfile.gettempdir(), "osm_blobs_" + PLANET_DATE)); os.makedirs(CACHE, exist_ok=True)
class Disk:                     # raw framed blob kept on disk; len() without loading
    def __init__(s, p, n): s.p, s.n = p, n
    def __len__(s): return s.n
    def read(s): return open(s.p, "rb").read()
BLOBS = {}   # offset -> (first key, Disk)
def restore():
    for f in os.listdir(CACHE):
        m = re.fullmatch(r"(\d+)_(\d)_(\d+)", f)
        if m: k = (int(m[2]), int(m[3])); o = int(m[1]); BLOBS[o] = (k, Disk(f"{CACHE}/{f}", os.path.getsize(f"{CACHE}/{f}"))); IX.add(k, o)
def grab(off):
    """First blob starting at or after byte `off`; cached and indexed."""
    n = 1_000_000
    while True:
        b = rng(off, n); m = SIG.search(b)
        if m:
            i = m.start(); r = blob_at(b, i)
            if r:
                key = head(r[0]); p = f"{CACHE}/{off+i}_{key[0]}_{key[1]}"
                with open(p + ".tmp" + str(threading.get_ident()), "wb") as f: f.write(b[i:r[1]])
                os.replace(f.name, p); BLOBS[off + i] = (key, Disk(p, r[1] - i)); IX.add(key, off + i)
                return off + i, off + r[1]
        n *= 3
        if n > 1 << 27 or off + n > SIZE * 2: return None

def locate(key):
    """Offset of the blob that contains key (interpolation-free bisection over the shared index)."""
    while True:
        a, b, k = IX.bounds(key)
        if a in BLOBS and a + len(BLOBS[a][1]) >= b: return a
        r = grab((a + b) // 2) if b - a > 6_000_000 else None
        if r is None or r[0] >= b:
            r = grab(a + len(BLOBS[a][1]) if a in BLOBS else a + 1)
            if r is None or r[0] >= b: return a
            if BLOBS[r[0]][0] > key: return a

def osmium(offs, args, stdin_ids, name):
    """Run osmium over a mini-PBF made of the planet header + the given raw blobs."""
    d = tempfile.mkdtemp(); src = f"{d}/in.osm.pbf"; out = f"{d}/out.opl"
    h = rng(0, 200_000); hl = struct.unpack(">I", h[:4])[0]; ds = dict(fields(h[4:4+hl]))[3]
    with open(src, "wb") as f:
        f.write(h[:4 + hl + ds])
        for o in sorted(offs): f.write(BLOBS[o][1].read())
    open(f"{d}/ids", "w").write("\n".join(stdin_ids))
    p = subprocess.run(["osmium", args[0], src, *args[1:], "-i", f"{d}/ids", "-f", "opl", "-o", out, "--no-progress"], capture_output=True, text=True)
    if not os.path.exists(out): raise RuntimeError(p.stderr)
    L = open(out, encoding="utf8").read().splitlines(); shutil.rmtree(d); return L

UN = lambda s: re.sub(r"%([0-9a-f]+)%", lambda m: chr(int(m[1], 16)), s)
def opl(L):
    for l in L:
        f = {x[0]: x[1:] for x in l.split(" ")[1:] if x}
        tags = {UN(k): UN(v) for k, v in (kv.split("=", 1) for kv in f.get("T", "").split(",") if kv)}
        yield l[0], int(l.split(" ")[0][1:]), f, tags

def fetch(kind, ids):
    todo = sorted(set(ids)); offs = set()
    order, seen = [], set()
    for s in (256, 64, 16, 4, 1):     # widely spaced first so the index refines evenly
        for i in todo[::s]:
            if i not in seen: seen.add(i); order.append(i)
    with ThreadPoolExecutor(12) as ex: offs = set(ex.map(lambda i: locate((kind, i)), order))
    print(" blobs", len(offs), flush=True)
    out = {}
    for t, id, f, tags in opl(osmium(offs, ["getid"], [f"{'nwr'[kind]}{i}" for i in todo], "x")):
        if kind == 0: out[id] = [float(f["x"]), float(f["y"]), tags]
        else: out[id] = {"nodes": [int(re.match(r"n(\d+)", n)[1]) for n in f["N"].split(",")], "tags": tags}
    return out

def relations(way_ids):
    """Stream the relation section, keep turn restrictions that touch our ways."""
    a = locate((2, 0)); a = min((o for o, (k, _) in BLOBS.items() if k[0] == 2 and o >= a), default=a)
    step = 40_000_000
    def part(o):
        d = tempfile.mkdtemp(); buf = rng(o, step + 30_000_000); m = SIG.search(buf); i = m.start() if m else len(buf)
        h = rng(0, 200_000); hl = struct.unpack(">I", h[:4])[0]; ds = dict(fields(h[4:4+hl]))[3]
        with open(f"{d}/i.osm.pbf", "wb") as f:
            f.write(h[:4+hl+ds])
            while i < step:
                if i + 4 > len(buf): break
                n = struct.unpack(">I", buf[i:i+4])[0]; e = i + 4 + n + dict(fields(buf[i+4:i+4+n]))[3]
                if e > len(buf): break
                f.write(buf[i:e]); i = e
        subprocess.run(["osmium", "tags-filter", f"{d}/i.osm.pbf", "r/type=restriction", "-R", "-f", "opl", "-o", f"{d}/o.opl", "--no-progress"], capture_output=True)
        res = []
        for t, id, f, tags in opl(open(f"{d}/o.opl", encoding="utf8").read().splitlines()):
            mem = [[x[0], int(x[1:].split("@")[0]), x.split("@", 1)[1]] for x in f.get("M", "").split(",") if x]
            if any(k == "w" and r in way_ids for k, r, _ in mem): res.append({"id": id, "tags": tags, "members": mem})
        shutil.rmtree(d); return res
    with ThreadPoolExecutor(4) as ex: return [r for q in ex.map(part, range(a, SIZE, step)) for r in q]

if __name__ == "__main__":
    restore()
    ways, nodes = set(), set()
    for n in ("segment", "building", "land_use", "infrastructure", "land"):
        for f in json.load(open(f"{RAW}/overture_{n}.geojson"))["features"]:
            for s in f["properties"].get("sources") or []:
                m = re.match(r"([wn])(\d+)", s.get("record_id") or "")
                if m and s["dataset"] == "OpenStreetMap": (ways if m[1] == "w" else nodes).add(int(m[2]))
    print("ids", len(ways), len(nodes), flush=True)
    wf = f"{CACHE}/ways.json"
    if os.path.exists(wf): W = {int(k): v for k, v in json.load(open(wf)).items()}
    else: W = fetch(1, ways); json.dump(W, open(wf, "w"))
    print("ways", len(W), flush=True)
    for w in W.values(): nodes |= set(w["nodes"])
    N = fetch(0, nodes); print("nodes", len(N), "/", len(nodes), flush=True)
    json.dump({"source": PLANET, "date": PLANET_DATE, "license": "ODbL 1.0 (c) OpenStreetMap contributors",
               "nodes": N, "ways": W, "relations": []}, open(f"{RAW}/osm.json", "w"), ensure_ascii=False)
    if "--no-relations" not in sys.argv:
        hw = {i for i, w in W.items() if "highway" in w["tags"]}
        R = relations(hw); print("relations", len(R), flush=True)
        json.dump(R, open(f"{RAW}/osm_relations.json", "w"), ensure_ascii=False)

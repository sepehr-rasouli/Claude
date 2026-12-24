"""Download the Overture features that intersect BBOX (HTTP range reads; no full download)."""
import io, json, re, sys, os, urllib.request, urllib.parse
from concurrent.futures import ThreadPoolExecutor
import pyarrow.parquet as pq, shapely
from config import *

class Http(io.RawIOBase):
    def __init__(s, url):
        s.url, s.pos = url, 0
        r = urllib.request.urlopen(urllib.request.Request(url, method="HEAD"), timeout=60)
        s.size = int(r.headers["Content-Length"])
    def seekable(s): return True
    def readable(s): return True
    def tell(s): return s.pos
    def seek(s, o, w=0):
        s.pos = o if w == 0 else (s.pos + o if w == 1 else s.size + o); return s.pos
    def read(s, n=-1):
        if n is None or n < 0: n = s.size - s.pos
        if n == 0: return b""
        for k in range(5):
            try:
                q = urllib.request.Request(s.url, headers={"Range": f"bytes={s.pos}-{s.pos+n-1}"})
                d = urllib.request.urlopen(q, timeout=120).read(); break
            except Exception:
                if k == 4: raise
        s.pos += len(d); return d
    def readinto(s, b):
        d = s.read(len(b)); b[:len(d)] = d; return len(d)

def files(theme, typ):
    p, tok, out = f"release/{OVERTURE_RELEASE}/theme={theme}/type={typ}/", "", []
    while True:
        u = f"{OVERTURE}/?list-type=2&prefix={urllib.parse.quote(p)}" + (f"&continuation-token={urllib.parse.quote(tok,safe='')}" if tok else "")
        x = urllib.request.urlopen(u, timeout=60).read().decode()
        out += re.findall(r"<Key>([^<]+)</Key>", x)
        m = re.search(r"<NextContinuationToken>([^<]+)", x)
        if not m: return out
        tok = m.group(1)

def scan(key):
    W, S, E, N = BBOX
    f = pq.ParquetFile(Http(f"{OVERTURE}/{key}"), pre_buffer=False)
    md, rows = f.metadata, []
    idx = {md.schema.column(i).path: i for i in range(md.num_columns)}
    for g in range(md.num_row_groups):
        st = {k: md.row_group(g).column(idx["bbox." + k]).statistics for k in ("xmin", "xmax", "ymin", "ymax")}
        if all(v is not None and v.has_min_max for v in st.values()):
            if st["xmin"].min > E or st["xmax"].max < W or st["ymin"].min > N or st["ymax"].max < S: continue
        for r in f.read_row_group(g).to_pylist():
            b = r["bbox"]
            if b["xmin"] <= E and b["xmax"] >= W and b["ymin"] <= N and b["ymax"] >= S:
                geom = shapely.from_wkb(r.pop("geometry")); r.pop("bbox")
                rows.append({"type": "Feature", "geometry": json.loads(shapely.to_geojson(geom)), "properties": r})
    return rows

if __name__ == "__main__":
    os.makedirs(RAW, exist_ok=True)
    for theme, typ in [("transportation", "segment"), ("buildings", "building"), ("base", "land_use"),
                       ("base", "infrastructure"), ("base", "land"), ("places", "place")]:
        with ThreadPoolExecutor(16) as ex: feats = [x for r in ex.map(scan, files(theme, typ)) for x in r]
        json.dump({"type": "FeatureCollection", "features": feats},
                  open(f"{RAW}/overture_{typ}.geojson", "w"), ensure_ascii=False, default=str)
        print(typ, len(feats), flush=True)

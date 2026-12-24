"""Tiny mesh builder + Godot Variant binary writer (read in-engine with bytes_to_var)."""
import struct, numpy as np
def _s(s): b = s.encode(); return struct.pack("<I", len(b)) + b + b"\0" * (-len(b) % 4)
def var(v):
    if v is None: return struct.pack("<I", 0)
    if isinstance(v, (bool, np.bool_)): return struct.pack("<II", 1, int(v))
    if isinstance(v, (int, np.integer)): return struct.pack("<Iq", 2 | 1 << 16, int(v))
    if isinstance(v, (float, np.floating)): return struct.pack("<Id", 3 | 1 << 16, float(v))
    if isinstance(v, str): return struct.pack("<I", 4) + _s(v)
    if isinstance(v, bytes): return struct.pack("<II", 29, len(v)) + v + b"\0" * (-len(v) % 4)
    if isinstance(v, dict): return struct.pack("<II", 27, len(v)) + b"".join(var(k) + var(x) for k, x in v.items())
    if isinstance(v, np.ndarray):
        if v.dtype.kind in "iu" and v.ndim == 1: return struct.pack("<II", 30, len(v)) + v.astype("<i4").tobytes()
        if v.ndim == 1: return struct.pack("<II", 32, len(v)) + v.astype("<f4").tobytes()
        return struct.pack("<II", {2: 35, 3: 36, 4: 37}[v.shape[1]], len(v)) + v.astype("<f4").tobytes()
    if isinstance(v, (list, tuple)): return struct.pack("<II", 28, len(v)) + b"".join(map(var, v))
    raise TypeError(type(v))
def save(path, v): open(path, "wb").write(var(v))

class Mesh:
    """Map space in (east, north, up); written as Godot (x, y up, -north). Faces are oriented by the supplied normal."""
    def __init__(s): s.P, s.N, s.U, s.V, s.C, s.I, s.n = [], [], [], [], [], [], 0
    def add(s, p, n, uv, idx, uv2=(0, 0), c=(1, 1, 1, 1), orient=True):
        p = np.asarray(p, float).reshape(-1, 3); k = len(p); n = np.broadcast_to(np.asarray(n, float), (k, 3)); l = np.linalg.norm(n, axis=1, keepdims=True); n = np.where(l > 1e-6, n / np.maximum(l, 1e-9), [0, 0, 1.]); idx = np.asarray(idx, int).reshape(-1, 3)
        if not len(idx): return
        if orient:      # Godot front faces are clockwise
            a, b, d = p[idx[:, 0]], p[idx[:, 1]], p[idx[:, 2]]; flip = np.einsum("ij,ij->i", np.cross(b - a, d - a), n[idx[:, 0]]) > 0
            idx = np.where(flip[:, None], idx[:, [0, 2, 1]], idx)
        s.P.append(p); s.N.append(n); s.U.append(np.broadcast_to(np.asarray(uv, float), (k, 2))); s.V.append(np.broadcast_to(np.asarray(uv2, float), (k, 2)))
        c = np.asarray(c, float); c = np.concatenate([c, [1.]]) if c.shape == (3,) else c
        s.C.append(np.broadcast_to(c, (k, 4))); s.I.append(idx + s.n); s.n += k
    def quad(s, a, b, c, d, uv=((0, 0), (1, 0), (1, 1), (0, 1)), uv2=(0, 0), col=(1, 1, 1, 1), n=None):
        p = np.array([a, b, c, d], float)
        if n is None: n = np.cross(p[1] - p[0], p[3] - p[0]); n = n / (np.linalg.norm(n) + 1e-9)
        s.add(p, n, uv, [[0, 1, 2], [0, 2, 3]], uv2, col)
    def box(s, c, half, yaw=0., uvs=1., uv2=(0, 0), col=(1, 1, 1, 1), faces="xXyYzZ"):
        ca, sa = np.cos(yaw), np.sin(yaw); ex, ey, ez = np.array([ca, sa, 0]) * half[0], np.array([-sa, ca, 0]) * half[1], np.array([0, 0, half[2]]); c = np.array(c, float)
        un = dict(X=(ca, sa, 0), x=(-ca, -sa, 0), Y=(-sa, ca, 0), y=(sa, -ca, 0), Z=(0, 0, 1), z=(0, 0, -1))
        for f, (n, u, v) in dict(X=(ex, ey, ez), x=(-ex, -ey, ez), Y=(ey, -ex, ez), y=(-ey, ex, ez), Z=(ez, ex, ey), z=(-ez, ex, -ey)).items():
            if f not in faces: continue
            w, h = 2 * np.linalg.norm(u) / uvs, 2 * np.linalg.norm(v) / uvs
            s.quad(c+n-u-v, c+n+u-v, c+n+u+v, c+n-u+v, ((0, h), (w, h), (w, 0), (0, 0)), uv2, col, un[f])
    def grid(s, P, uv, uv2=(0, 0), col=(1, 1, 1, 1), out=None, flip=False):
        """Smooth-shaded lattice P[i,j,3]; `out` = rough outward direction (vector) to orient by."""
        P = np.asarray(P, float); h, w = P.shape[:2]; du = np.gradient(P, axis=1); dv = np.gradient(P, axis=0); n = np.cross(du, dv); l = np.linalg.norm(n, axis=-1, keepdims=True); n = n / np.maximum(l, 1e-9)
        if out is not None and (n * np.asarray(out)).sum() < 0: n = -n
        if flip: n = -n
        i = np.arange((h - 1) * w).reshape(h - 1, w)[:, :-1].ravel(); idx = np.concatenate([np.stack([i, i+1, i+w+1], 1), np.stack([i, i+w+1, i+w], 1)])
        c = np.asarray(col, float); c = c.reshape(-1, c.shape[-1]) if c.ndim == 3 else c
        s.add(P.reshape(-1, 3), n.reshape(-1, 3), np.asarray(uv, float).reshape(-1, 2), idx, uv2, c)
    def tube(s, pts, r, k=8, uv2=(0, 0), col=(1, 1, 1, 1), uvs=1., cap=False):
        pts = np.asarray(pts, float); r = np.broadcast_to(np.asarray(r, float), (len(pts),)); t = np.gradient(pts, axis=0); t /= np.linalg.norm(t, axis=1, keepdims=True) + 1e-9
        up = np.array([0, 0, 1.]) if abs(t[0][2]) < .9 else np.array([1., 0, 0]); a = np.linspace(0, 2 * np.pi, k + 1); l = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(pts, axis=0), axis=1))])
        u = np.cross(t, up); u /= np.linalg.norm(u, axis=1, keepdims=True) + 1e-9; v = np.cross(u, t); d = np.cos(a)[None, :, None] * u[:, None] + np.sin(a)[None, :, None] * v[:, None]
        P = pts[:, None] + d * r[:, None, None]; h, w = P.shape[:2]; i = np.arange((h - 1) * w).reshape(h - 1, w)[:, :-1].ravel(); idx = np.concatenate([np.stack([i, i+1, i+w+1], 1), np.stack([i, i+w+1, i+w], 1)])
        uv = np.stack(np.broadcast_arrays(np.linspace(0, 1, k + 1)[None], l[:, None] / uvs), -1); s.add(P.reshape(-1, 3), d.reshape(-1, 3), uv.reshape(-1, 2), idx, uv2, col)
        if cap:
            for e in (0, -1): s.add(np.vstack([pts[e], P[e]]), t[e] * (1 if e else -1), (0, 0), [[0, j + 1, j + 2] for j in range(k)], uv2, col)
    def arrays(s, origin=(0, 0, 0)):
        if not s.n: return None
        P, N = np.concatenate(s.P) - np.array(origin), np.concatenate(s.N); g = lambda a: np.stack([a[:, 0], a[:, 2], -a[:, 1]], 1)
        return {"p": g(P), "n": g(N), "uv": np.concatenate(s.U), "uv2": np.concatenate(s.V), "c": np.concatenate(s.C), "i": np.concatenate(s.I).ravel()}

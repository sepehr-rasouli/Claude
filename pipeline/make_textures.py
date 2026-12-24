"""Original procedural PBR textures. No photographs are used.
Each surface is painted simultaneously into albedo, height, roughness and window-mask canvases;
normals are derived from height. Output: vertical strips imported by Godot as Texture2DArray."""
import os, sys, numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter
from scipy.ndimage import gaussian_filter
from config import HERE
T = os.path.join(HERE, "..", "game", "textures"); F = os.path.join(HERE, "fonts")
R = np.random.default_rng(1350)

def noise(h, w, beta=1.6, lo=1, seed=None):
    """Tileable fractal noise in 0..1 with a 1/f^beta spectrum."""
    r = np.random.default_rng(seed) if seed is not None else R
    fy, fx = np.fft.fftfreq(h)[:, None] * h, np.fft.fftfreq(w)[None] * w
    f = np.hypot(fy, fx); f[f < lo] = np.inf
    a = np.fft.ifft2(np.fft.fft2(r.standard_normal((h, w))) * f ** (-beta)).real
    a = (a - a.mean()) / a.std(); return np.clip(a * .22 + .5, 0, 1)
def col(c): return np.array(c, float) / 255
def normal(h, k):
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * k; dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * k
    l = np.sqrt(dx * dx + dy * dy + 1); return np.stack([-dx / l * .5 + .5, dy / l * .5 + .5], -1)

class Canvas:
    def __init__(s, w, h, base, rough=.8):
        s.w, s.h = w, h
        s.a = Image.fromarray((np.clip(base, 0, 1) * 255).astype("uint8")); s.z = Image.new("F", (w, h), 0.); s.r = Image.new("L", (w, h), int(rough * 255)); s.m = Image.new("L", (w, h), 0)
        s.up()
    def up(s): s.da, s.dz, s.dr, s.dm = map(ImageDraw.Draw, (s.a, s.z, s.r, s.m))
    def rect(s, x0, y0, x1, y1, c=None, z=None, r=None, m=None):
        b = [x0, y0, x1 - 1, y1 - 1]
        if x1 - 1 < x0 or y1 - 1 < y0: return
        if c is not None: s.da.rectangle(b, fill=tuple(int(v) for v in c))
        if z is not None: s.dz.rectangle(b, fill=float(z))
        if r is not None: s.dr.rectangle(b, fill=int(r * 255))
        if m is not None: s.dm.rectangle(b, fill=int(m * 255))
    def paste(s, img, x, y): s.a.paste(img, (int(x), int(y))); s.up()
    def out(s, grime=.12, k=1.0, seed=0, fine=.05):
        a = np.asarray(s.a, float) / 255; z = np.asarray(s.z); h, w = z.shape
        n = noise(h, w, 1.5, 2, seed); f = noise(h, w, .5, 8, seed + 1)
        mask = np.asarray(s.m, float) / 255
        solid = 1 - (mask > .2)[..., None]
        cav = np.clip(gaussian_filter(z, 7, mode="wrap") - z, 0, 9)          # baked cavity occlusion
        a = a * (1 - np.clip(cav * .045, 0, .55))[..., None]
        a = a * (1 + ((n - .5) * grime * 2 + (f - .5) * fine * 2)[..., None] * solid)
        z = z + (f - .5) * .5 * solid[..., 0]
        return np.clip(a, 0, 1), normal(z, .5 * k), np.clip(np.asarray(s.r, float) / 255 + (n - .5) * .15 * solid[..., 0], .04, 1), mask

W, H = 1024, 512       # 6.4 m x 3.2 m  -> 160 px/m
def shade(c, d): return [max(0, min(255, v + d)) for v in c]
def blocks(cv, c, bw, bh, var, joint, off=.5, z=2., r=.7):
    row = 0
    for y in range(0, cv.h, bh):
        x0 = int(bw * off) * (row % 2); row += 1
        for x in range(-x0, cv.w, bw):
            d = R.normal(0, var); t = R.normal(0, var * .3, 3)
            cv.rect(max(x, 0), y, min(x + bw - joint, cv.w), y + bh - joint, [v + d + t[i] for i, v in enumerate(c)], z, r)
            if x < 0: cv.rect(cv.w + x, y, cv.w, y + bh - joint, [v + d for v in c], z, r)
def window(cv, x0, y0, x1, y1, frame=(225, 225, 220), panes=2, curtain=True, sill=True, reveal=-14, bars=False, tr=.0):
    cv.rect(x0 - 7, y0 - 7, x1 + 7, y1 + 7, shade(frame, -38), 5, .6)
    if sill: cv.rect(x0 - 16, y1 + 5, x1 + 16, y1 + 18, (206, 199, 184), 11, .6)
    cv.rect(x0, y0, x1, y1, (24, 30, 36), reveal, .07, 1)
    if curtain:
        cc = [(150, 140, 122), (120, 124, 128), (168, 158, 146), (132, 108, 92)][R.integers(4)]; k = int((x1 - x0) * R.uniform(.16, .4))
        for a, b in ((x0, x0 + k), (x1 - k, x1)):
            for x in range(a, b, 5): cv.rect(x, y0, min(x + 5, b), y1, [v * .42 + 16 * np.sin(x * .8) for v in cc], reveal, .1, .72)
    pw = (x1 - x0) / panes
    for i in range(panes + 1):
        x = int(x0 + i * pw); cv.rect(max(x0, x - 4), y0, min(x1, x + 4), y1, frame, reveal + 7, .45, 0)
    cv.rect(x0, y0, x1, y0 + 6, frame, reveal + 7, .45, 0); cv.rect(x0, y1 - 6, x1, y1, frame, reveal + 7, .45, 0)
    if tr: cv.rect(x0, y0 + int((y1 - y0) * tr), x1, y0 + int((y1 - y0) * tr) + 6, frame, reveal + 7, .45, 0)
    if bars:
        for x in range(x0 + 10, x1, 17): cv.rect(x, y0 - 4, x + 4, y1 + 4, (52, 50, 48), 9, .5, 0)
        for y in (y0 + 40, y1 - 40): cv.rect(x0 - 4, y, x1 + 4, y + 4, (52, 50, 48), 10, .5, 0)
def streaks(cv, n=24, amt=.12):
    a = np.asarray(cv.a, float).copy(); mk = np.asarray(cv.m) < 40
    for _ in range(n):
        x, w = R.integers(0, cv.w - 30), R.integers(3, 22); y0 = R.integers(0, cv.h // 2); L = R.integers(80, cv.h - y0)
        g = np.linspace(1, 0, L)[:, None] * np.hanning(w)[None]; a[y0:y0+L, x:x+w] *= (1 - amt * g * mk[y0:y0+L, x:x+w])[..., None]
    cv.a = Image.fromarray(a.astype("uint8")); cv.up()
def base(c, w=W, h=H): return np.ones((h, w, 3)) * col(c)

def facades():
    L = []
    def add(cv, **k): L.append(cv.out(seed=len(L) * 7 + 3, **k))
    # 0 travertine slabs, two-pane windows
    c = Canvas(W, H, base((172, 160, 140))); blocks(c, (205, 192, 168), 128, 64, 5, 2, 0, 2, .5)
    c.rect(0, 0, W, 22, (188, 176, 154), 8, .55)
    for x in (120, 632): window(c, x, 110, x + 272, 350, panes=2, tr=.28)
    streaks(c); add(c)
    # 1 cream brick
    c = Canvas(W, H, base((150, 134, 108)), .92); blocks(c, (196, 172, 128), 34, 11, 9, 2, .5, 1.6, .9)
    c.rect(0, 0, W, 34, (166, 160, 150), 5, .85)
    for x in (150, 662): window(c, x, 120, x + 212, 350, (238, 236, 228), 2)
    streaks(c); add(c)
    # 2 dark granite and wide aluminium windows
    c = Canvas(W, H, base((62, 62, 64))); blocks(c, (112, 110, 108), 160, 80, 5, 2, 0, 2, .32)
    for x in (60, 572): window(c, x, 90, x + 392, 372, (60, 60, 62), 3, sill=False, tr=.24)
    c.rect(0, 420, W, 440, (176, 170, 158), 7, .5); add(c, grime=.06)
    # 3 red-brown brick, barred windows
    c = Canvas(W, H, base((112, 88, 72)), .92); blocks(c, (152, 98, 70), 34, 11, 11, 2, .5, 1.6, .9)
    c.rect(0, 470, W, 512, (158, 150, 138), 6, .85)
    for x in (120, 632): window(c, x, 130, x + 240, 340, (120, 118, 112), 2, bars=True)
    streaks(c, 30, .18); add(c, grime=.1)
    # 4 older cement render
    c = Canvas(W, H, base((178, 170, 154)), .95)
    for x in (100, 612): window(c, x, 116, x + 300, 344, (150, 146, 136), 3)
    c.rect(0, 440, W, 456, (150, 142, 128), 5, .95); streaks(c, 60, .3); add(c, grime=.13)
    # 5 curtain wall
    c = Canvas(W, H, base((44, 60, 70)), .06); c.rect(0, 0, W, H, None, -4, .05, .8)
    for i in range(8):
        d = R.integers(-9, 9); c.rect(i*128, 0, i*128+128, 360, (40+d, 58+d, 70+d), -4, .05, .8); c.rect(i*128, 360, i*128+128, 512, (66+d, 82+d, 92+d), -4, .12, 0)
        c.rect(i*128, 0, i*128+7, 512, (134, 138, 140), 5, .35, 0)
    for y in (0, 360): c.rect(0, y, W, y + 7, (134, 138, 140), 5, .35, 0)
    add(c, grime=.03)
    # 6 white classical stone
    c = Canvas(W, H, base((176, 172, 160))); blocks(c, (222, 216, 202), 256, 64, 4, 2, .5, 2, .45)
    c.rect(0, 0, W, 16, (232, 226, 212), 12, .45); c.rect(0, 16, W, 32, (206, 200, 186), 7, .45)
    for x in (150, 662):
        c.rect(x-36, 82, x-16, 384, (234, 228, 214), 12, .45); c.rect(x+228, 82, x+248, 384, (234, 228, 214), 12, .45); c.rect(x-46, 62, x+258, 84, (234, 228, 214), 15, .45)
        window(c, x, 104, x + 212, 372, (96, 70, 48), 2, tr=.25)
    streaks(c, 14); add(c)
    # 7 blank party-wall brick   8 blank cement/insulated party wall
    c = Canvas(W, H, base((158, 138, 108)), .95); blocks(c, (188, 158, 114), 34, 11, 14, 2, .5, 2, .95); streaks(c, 30, .2); add(c, grime=.12)
    c = Canvas(W, H, base((160, 156, 148)), .95); streaks(c, 70, .28)
    c.rect(0, 250, W, 253, (120, 116, 110), -3, .95); add(c, grime=.13)
    # ---- ground floors (two 3.2 m shop bays). Sign fascia (top 0.75 m) is covered by sign geometry.
    def shop(kind):
        c = Canvas(W, H, base((120, 114, 106)), .6)
        for b in range(2):
            x0, x1 = b * 512 + 14, b * 512 + 498
            c.rect(b * 512, 0, b * 512 + 512, H, (142, 136, 126), 6, .5); c.rect(x0, 122, x1, 476, (226, 214, 188), -26, .1, .95)
            for y in range(122, 476): c.da.line([x0, y, x1, y], fill=tuple(int(v * (.82 - .4 * (y - 122) / 354)) for v in (224, 214, 192)))
            if kind == "market":
                for s in range(5):
                    y = 160 + s * 58; c.rect(x0, y + 44, x1, y + 50, (90, 82, 74)); x = x0 + 4
                    while x < x1 - 20:
                        w, h = R.integers(9, 26), R.integers(20, 42); c.rect(x, y + 44 - h, x + w, y + 44, R.integers(40, 235, 3) * .8); c.rect(x + 2, y + 34 - h // 2, x + w - 2, y + 40 - h // 2, (228, 224, 214)); x += w + 2
            elif kind == "pharm":
                c.rect(x0, 122, x1, 476, (232, 236, 234))
                for s in range(6):
                    y = 140 + s * 40; c.rect(x0 + 120, y + 32, x1, y + 36, (190, 196, 196)); x = x0 + 124
                    while x < x1 - 14:
                        w = R.integers(8, 18); c.rect(x, y + 32 - R.integers(12, 26), x + w, y + 32, [(240, 240, 240), (120, 170, 200), (200, 90, 90), (110, 170, 120)][R.integers(4)]); x += w + 2
                c.rect(x0 + 100, 390, x1, 476, (206, 214, 214))
            elif kind == "fruit":
                for s in range(4):
                    y = 250 + s * 56
                    for q in range(5):
                        cc = [(206, 60, 40), (232, 142, 32), (120, 160, 50), (222, 196, 60), (140, 40, 64), (196, 120, 60)][R.integers(6)]; xx = x0 + 6 + q * 95; c.rect(xx, y + 10, xx + 90, y + 54, (120, 88, 54))
                        for _ in range(46):
                            px, py = xx + R.integers(2, 80), y + R.integers(0, 36); e = R.integers(-24, 24); c.da.ellipse([px, py, px + 11, py + 11], fill=tuple(int(v) for v in shade(cc, e)))
            elif kind == "cloth":
                for q in range(6):
                    xx = x0 + 20 + q * 78; cc = R.integers(40, 150) + R.integers(-22, 22, 3); c.da.ellipse([xx + 20, 180, xx + 40, 206], fill=(206, 180, 156)); c.da.polygon([(xx, 220), (xx + 60, 220), (xx + 50, 330), (xx + 10, 330)], fill=tuple(int(v) for v in cc)); c.rect(xx + 14, 330, xx + 46, 440, cc * .5)
            c.rect(x0, 118, x1, 128, (176, 178, 178), 2, .3, 0); c.rect(x0, 468, x1, 512, (104, 98, 92), 8, .5, 0)
            for x in (x0, x0 + 160, x0 + 320, x1 - 8): c.rect(x, 122, x + 8, 470, (176, 178, 178), 2, .3, 0)
            c.rect(x0 + 300, 300, x0 + 306, 352, (220, 220, 220), 6, .2, 0)
        c.rect(0, 0, W, 118, (90, 88, 84), 6, .6, 0); return c
    for k in ("market", "pharm"): add(shop(k), grime=.05)
    # 11 rolled shutters
    c = Canvas(W, H, base((130, 126, 118)), .6)
    for b in range(2):
        cc = [(142, 146, 146), (112, 126, 134)][b]
        for y in range(118, 500, 12): c.rect(b*512+18, y, b*512+494, y + 9, shade(cc, R.integers(-6, 6)), -8, .45); c.rect(b*512+18, y + 9, b*512+494, y + 12, shade(cc, -46), -12, .6)
        c.rect(b*512+18, 486, b*512+494, 504, (70, 70, 70), 0, .5)
    streaks(c, 40, .25); add(c, grime=.1)
    # 12 residential entrance and garage
    c = Canvas(W, H, base((150, 142, 128))); blocks(c, (190, 180, 160), 128, 64, 5, 2, .5, 2, .5)
    c.rect(60, 120, 560, 506, (84, 74, 62), -12, .5)
    for i in range(10): c.rect(64 + i * 50, 126, 108 + i * 50, 500, (112, 98, 82), -8, .5); c.rect(70 + i * 50, 150, 102 + i * 50, 300, (92, 80, 66), -11, .5)
    c.rect(690, 110, 900, 506, (62, 46, 34), -12, .4)
    for x in (700, 800): c.rect(x, 124, x + 90, 330, (32, 38, 42), -14, .08, .9); c.rect(x, 346, x + 90, 496, (86, 62, 44), -8, .4)
    c.rect(930, 210, 962, 270, (176, 178, 180), 4, .3); streaks(c, 20); add(c)
    for k in ("fruit", "cloth"): add(shop(k), grime=.05)
    # 15 bank / office ground floor
    c = Canvas(W, H, base((92, 94, 98))); blocks(c, (128, 130, 134), 256, 128, 4, 2, 0, 2, .25)
    for b in range(2): window(c, b*512+40, 122, b*512+472, 480, (180, 184, 188), 3, curtain=False, sill=False, tr=.2)
    add(c, grime=.05); return L

def crack(d, w, x, y, n, a, width=1):
    for _ in range(n):
        a += R.normal(0, .45); nx, ny = x + np.cos(a) * 14, y + np.sin(a) * 14
        for ox in (-w, 0, w):
            for oy in (-w, 0, w): d.line([x + ox, y + oy, nx + ox, ny + oy], fill=255, width=width)
        if R.random() < .06: crack(d, w, nx, ny, n // 3, a + R.choice([-1, 1]) * 1.1)
        x, y = nx, ny
def grounds():
    N = 1024; L = []
    # 0 asphalt, 5 m tile
    g = noise(N, N, .25, 60, 1); m = noise(N, N, 1.8, 1, 2); st = noise(N, N, .1, 200, 3)
    v = .245 + (g - .5) * .16 + (m - .5) * .07; v += np.where(st > .82, .12, 0)
    a = np.stack([v * 1.02, v, v * .97], -1); z = g * 3.0; r = .86 + (g - .5) * .2
    im = Image.new("L", (N, N)); d = ImageDraw.Draw(im)
    for _ in range(4): crack(d, N, *R.integers(0, N, 2), R.integers(16, 40), R.uniform(0, 6.3))
    ck = gaussian_filter(np.asarray(im, float) / 255, .7, mode="wrap"); a *= (1 - .55 * ck)[..., None]; z -= ck * 4
    L.append((a, normal(z, .4), r, m))
    # 1 sidewalk: 40 cm terrazzo tiles, 4 m tile
    c = Canvas(N, N, base((112, 106, 98), N, N), .9)
    for y in range(0, N, 102):
        for x in range(0, N, 102):
            red = (x // 102) % 5 == 2; b = (152, 134, 122) if red else (160, 155, 146); e = R.normal(0, 7); c.rect(x, y, x + 99, y + 99, shade(b, e), 3 + R.normal(0, .5), .8)
            if not red:
                for q in range(1, 4): c.rect(x + q * 25, y + 4, x + q * 25 + 3, y + 95, shade(b, e - 22), 1.6, .85)
    q = c.out(.09, 1, 40, .06); L.append((q[0], q[1], q[2], noise(N, N, 1.6, 1, 41)))
    # 2 concrete (curbs, barriers, walls)
    m = noise(N, N, 1.7, 2, 5); g = noise(N, N, .5, 20, 6); a = base((168, 164, 156), N, N) * (1 + (m - .5) * .16 + (g - .5) * .16)[..., None]; L.append((a, normal(g * 2, .4), .88 + 0 * g, m))
    # 3 grass
    g = noise(N, N, .7, 30, 7); m = noise(N, N, 1.6, 2, 8); g2 = noise(N, N, .35, 80, 9)
    a = col((72, 88, 40)) * (1 - m[..., None] * .5) + col((116, 118, 62)) * (m[..., None] * .55); a = a * (.55 + .9 * g2[..., None]) * (.75 + .5 * g[..., None]); L.append((a, normal(g2 * 5, .5), .95 + 0 * g, m))
    # 4 packed earth / yards
    m = noise(N, N, 1.5, 2, 10); g = noise(N, N, .5, 30, 11); a = base((146, 130, 106), N, N) * (.8 + .22 * m + .22 * g)[..., None]; L.append((a, normal(g * 3, .4), .96 + 0 * g, m))
    # 5 plaza stone, 1 m slabs
    c = Canvas(N, N, base((150, 144, 132), N, N), .7)
    for y in range(0, N, 256):
        for x in range(0, N, 256): c.rect(x + 2, y + 2, x + 254, y + 254, shade((192, 186, 172), R.normal(0, 6)), 2, .6)
    q = c.out(.08, 1, 50); L.append((q[0], q[1], q[2], noise(N, N, 1.6, 1, 51)))
    # 6 flat roof: bitumen felt
    c = Canvas(N, N, base((112, 110, 108), N, N), .95)
    for y in range(0, N, 204): c.rect(0, y, N, y + 199, shade((132, 130, 126), R.normal(0, 7)), 1, .9); c.rect(0, y + 199, N, y + 204, (92, 90, 88), 2, .9)
    q = c.out(.13, 1, 60, .08); L.append((q[0], q[1], q[2], noise(N, N, 1.6, 1, 61)))
    # 7 paint (tinted by vertex colour), worn
    m = noise(N, N, 1.2, 4, 12); g = noise(N, N, .3, 50, 13); a = np.ones((N, N, 3)) * (.86 + .14 * g)[..., None]; L.append((a, normal(g * 2, .4), .7 + 0 * g, np.clip((m * .55 + g * .45 - .33) * 6, 0, 1)))
    return L
def strip(L, name):
    al = np.concatenate([np.concatenate([a, m[..., None]], -1) for a, n, r, m in L]); no = np.concatenate([np.concatenate([n, r[..., None]], -1) for a, n, r, m in L])
    Image.fromarray((al.clip(0, 1) * 255).astype("uint8")).save(f"{T}/{name}_a.png"); Image.fromarray((no.clip(0, 1) * 255).astype("uint8")).save(f"{T}/{name}_n.png"); print(name, len(L), al.shape)

def font(n, s): return ImageFont.truetype(f"{F}/{n}.ttf", s, layout_engine=ImageFont.Layout.RAQM)
def text(d, box, s, fn, fill, maxs=200, stroke=0, sf=None):
    x0, y0, x1, y1 = box; z = maxs; fa = any("\u0600" <= ch <= "\u06ff" for ch in s); kw = dict(direction="rtl", language="fa") if fa else {}
    while z > 8:
        f = font(fn, z); b = d.textbbox((0, 0), s, font=f, stroke_width=stroke, **kw)
        if b[2] - b[0] <= x1 - x0 and b[3] - b[1] <= y1 - y0: break
        z -= 2
    d.text(((x0 + x1 - b[0] - b[2]) / 2, (y0 + y1 - b[1] - b[3]) / 2), s, font=f, fill=fill, stroke_width=stroke, stroke_fill=sf, **kw)
# Invented businesses: (name, trade line, fictional phone)
# Phone numbers start with 0000, which no Tehran subscriber number can.
SHOPS = """سوپرمارکت نارون|لبنیات • خشکبار|m
نانوایی سنگک گندم‌زار|پخت سنتی|b
داروخانه دکتر سپیدار|شبانه‌روزی|p
میوه و تره‌بار باغچه|تازه، هر روز|f
قصابی سهند|گوشت تازه گوسفندی|r
خشکشویی برفین|اتو بخار|c
کبابی چنار|چلوکباب • جوجه|r
آبمیوه و بستنی یخ‌دربهشت|بستنی سنتی|f
تعمیرات موبایل پژواک|لوازم جانبی|t
لوازم یدکی چرخ‌آبی|موتور • جلوبندی • برق|t
تعویض روغن شتاب|فیلتر • روغن|t
لاستیک‌فروشی راهوار|بالانس • پنچرگیری|t
املاک خانه‌نو|خرید • فروش • اجاره|g
کتاب‌فروشی ورق|کتاب • نوشت‌افزار|b
چای و قهوه دم‌نوش|Dam-Noosh Café|b
ساندویچ شب‌تاب|فلافل • بندری|y
پوشاک ترمه‌پوش|مردانه • زنانه|c
کفش گام آرام|چرم طبیعی|b
طلا و جواهر مهرآذین|Mehrazin|k
عینک نگاه نو|طبی • آفتابی|c
آرایشگاه مردانه تیغه|با وقت قبلی|k
شیرینی‌سرای قندک|شیرینی تر و خشک|p
آجیل و خشکبار پسته‌کوه|سوغات|g
ابزار و یراق پتک|رنگ • ابزار|y
الکتریکی روشنا|لوستر • سیم و کابل|y
فرش دستباف گره|Gereh Carpets|r
عطاری ریحان‌بو|گیاهان دارویی|g
لوازم خانگی سامانه|فروش اقساطی|c
گل‌فروشی شقایق سرخ|سبد گل • تاج گل|p
مرغ و ماهی دریاکنار|پاک‌شده|c
رستوران سفره‌خانه ایوان|غذای ایرانی|r
پیتزا تنور داغ|Tanoor Pizza|y
عکاسی قاب نقره|عکس فوری|k
دندانپزشکی لبخند|طبقه اول|c
آموزشگاه زبان واژه|English • Deutsch|t
بیمه راه امن|شخص ثالث • بدنه|t
پرده‌سرای حریر|نصب رایگان|p
مبلمان نشیمن|سفارش پذیرفته می‌شود|b
اسباب‌بازی بادبادک|Badbadak|y
چاپ و کپی سرعت نور|پرینت • صحافی|t
کلیدسازی شاه‌کلید|سیار|k
لبنیات سنتی بره|ماست • کره • پنیر|c
آش و حلیم سحرخیز|از ساعت ۵ صبح|r
صرافی تراز|Taraz Exchange|g
باشگاه ورزشی پهلوان|بدنسازی|k
دوچرخه رکاب|فروش و تعمیر|f
ظروف یکبارمصرف برگ|عمده • جزئی|f
کابینت چوب‌نما|MDF • چوب|b""".split("\n")
PAL = dict(m=((184, 26, 30), (255, 255, 255)), b=((92, 54, 28), (250, 226, 170)), p=((18, 122, 92), (255, 255, 255)), f=((52, 128, 44), (255, 240, 120)), r=((140, 20, 24), (255, 214, 96)), c=((24, 84, 150), (255, 255, 255)),
           t=((28, 40, 62), (255, 176, 46)), g=((22, 92, 62), (246, 226, 150)), y=((240, 184, 30), (150, 20, 20)), k=((26, 26, 28), (222, 186, 110)))
FA = str.maketrans("0123456789", "۰۱۲۳۴۵۶۷۸۹")
def signs():
    im = Image.new("RGB", (2048, 2048), (40, 40, 40)); fn = ["Lalezar", "Vazirmatn-Black", "Katibeh", "Vazirmatn-Bold"]
    for i, s in enumerate(SHOPS):                       # 3 x 16 cells of 682 x 128  (3.2 m x 0.6 m)
        n, sub, p = s.split("|"); bg, fg = PAL[p]; e = R.integers(-14, 14); cell = Image.new("RGB", (682, 128), tuple(int(v) for v in shade(bg, e))); d = ImageDraw.Draw(cell)
        if i % 3 == 0:
            for y in range(128): d.line([0, y, 682, y], fill=tuple(int(v * (1.12 - .35 * y / 128)) for v in shade(bg, e)))
        if i % 4 == 1: d.rectangle([5, 5, 676, 122], outline=fg, width=3)
        text(d, (24, 6, 658, 86), n, fn[i % 4], fg, 84); text(d, (30, 88, 430, 122), sub, "Vazirmatn-Bold", fg, 28)
        text(d, (460, 90, 660, 120), "۰۰۰۰ " + str(1000 + i * 137).translate(FA), "Vazirmatn-Medium", fg, 24); im.paste(cell, ((i % 3) * 683, (i // 3) * 128))
    im.save(f"{T}/signs.png"); print("signs", len(SHOPS))
def alpha_cards():
    """Leaf cluster cards: 0 plane-tree, 1 pine, 2 shrub, 3 autumn plane."""
    N = 512; out = Image.new("RGBA", (N * 2, N * 2))
    for k in range(4):
        big = Image.new("RGBA", (N * 2, N * 2), (0, 0, 0, 0)); d = ImageDraw.Draw(big)
        NQ = {1: 1500}.get(k, 1500)
        for q in range(NQ):
            r = np.sqrt(R.random()) * N * .84; a = R.uniform(0, 6.283); x, y = N + r * np.cos(a), N + r * np.sin(a); lit = .5 + .5 * q / NQ
            cc = {0: (96, 118, 48), 1: (52, 76, 44), 2: (78, 100, 46), 3: (176, 124, 44)}[k]; cc = [v * lit * R.uniform(.7, 1.15) for v in cc]
            t = R.uniform(0, 6.283)
            if k == 1: L = R.uniform(40, 90); d.line([x, y, x + L * np.cos(t), y + L * np.sin(t)], fill=tuple(int(v) for v in cc) + (255,), width=5)
            else:
                s = R.uniform(19, 34); pts = []
                for i in range(10): rr = s * (1 if i % 2 == 0 else .52); pts.append((x + rr * np.cos(t + i * .628), y + rr * np.sin(t + i * .628)))
                d.polygon(pts, fill=tuple(int(min(255, v)) for v in cc) + (255,)); d.line([x, y, *pts[0]], fill=tuple(int(v * .7) for v in cc) + (255,), width=3)
        a = np.asarray(big.resize((N, N), Image.LANCZOS)).copy(); al = a[..., 3]; bg = np.array([(84, 104, 42), (46, 68, 40), (70, 92, 42), (160, 112, 42)][k])  # bleed colour under alpha
        a[..., :3] = np.where(al[..., None] > 8, a[..., :3], bg); out.paste(Image.fromarray(a), ((k % 2) * N, (k // 2) * N))
    out.save(f"{T}/leaves.png")
def misc():
    n = noise(512, 512, 1.5, 1, 77); f = noise(512, 512, 1.9, 2, 78); c = noise(512, 512, 1.35, 2, 79); Image.fromarray((np.stack([n, f, c], -1) * 255).astype("uint8")).save(f"{T}/noise.png")
    # tower marble: diagonal-lattice relief strip
    N = 1024; cv = Canvas(N, N, base((196, 190, 176), N, N), .5); 
    for y in range(0, N, 128):
        for x in range(-128, N, 256): cv.rect(x + (y // 128 % 2) * 128, y, x + (y // 128 % 2) * 128 + 254, y + 126, shade((226, 219, 203), R.normal(0, 4)), 2, .48)
    a, nn, r, m = cv.out(.1, 1, 91, .03); Image.fromarray((a * 255).astype("uint8")).save(f"{T}/marble_a.png"); Image.fromarray((np.concatenate([nn, r[..., None]], -1) * 255).astype("uint8")).save(f"{T}/marble_n.png")
if __name__ == "__main__":
    os.makedirs(T, exist_ok=True); strip(facades(), "facade"); strip(grounds(), "ground"); signs(); alpha_cards(); misc()

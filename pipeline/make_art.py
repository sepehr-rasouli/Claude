"""Original ornament atlas (game/textures/art.png): star-and-cross and rosette tilework, boteh and arabesque bands, murals,
verse panels, street-furniture labels and invented posters. Geometry follows traditional Iranian constructions; nothing is copied from
a photograph or an existing mural. Verses are by Saadi, Hafez and Ferdowsi (public domain). Cells are listed in ART."""
import math, numpy as np
from PIL import Image, ImageDraw, ImageFilter
from make_textures import text, noise, FA, T
AW, AH = 4096, 3072
R = np.random.default_rng(1404)
TURQ, COB, LAP, CREAM, GOLD, BRICK, WHITE, NIGHT = (28, 150, 160), (24, 62, 140), (14, 34, 88), (238, 226, 196), (214, 164, 52), (176, 112, 72), (244, 242, 234), (12, 22, 52)
PERS, GREEN, ROSE = (190, 62, 40), (38, 110, 78), (200, 92, 110)
ART = {}                                    # name -> (x0, y0, x1, y1) in pixels
SS = 2
def cell(name, x, y, w, h):
    ART[name] = (x, y, x + w, y + h); im = Image.new("RGB", (w * SS, h * SS), CREAM); return im, ImageDraw.Draw(im)
def star(cx, cy, r, n=8, k=2, rot=0.):
    """{n/k} star polygon outline."""
    ri = r * math.cos(math.pi * k / n) / math.cos(math.pi * (k - 1) / n); return [(cx + (r if i % 2 == 0 else ri) * math.cos(rot + i * math.pi / n), cy + (r if i % 2 == 0 else ri) * math.sin(rot + i * math.pi / n)) for i in range(2 * n)]
def rosette(d, cx, cy, r, n, cols, rot=0.):
    for j, c in enumerate(cols):
        q = r * (1 - j / (len(cols) + .6))
        for i in range(n):
            a = rot + (i + .5 * (j % 2)) * 2 * math.pi / n; w = math.pi / n * .92
            d.polygon([(cx, cy), (cx + q * .72 * math.cos(a - w), cy + q * .72 * math.sin(a - w)), (cx + q * math.cos(a), cy + q * math.sin(a)), (cx + q * .72 * math.cos(a + w), cy + q * .72 * math.sin(a + w))], fill=c)
def boteh(d, cx, cy, s, c1, c2, flip=1):
    """Paisley (boteh): a cypress bent by the wind."""
    p = [];
    for t in np.linspace(0, 1, 40): a = t * 2 * math.pi; rr = s * (.52 + .02 * math.cos(3 * a)); x, y = rr * math.sin(a) * .72, rr * math.cos(a); up = max(0, -y / s); p.append((cx + flip * (x + s * 1.5 * up ** 2.2), cy + y - s * .75 * up ** 1.4 * (1 - abs(math.sin(a)) * .55)))
    d.polygon(p, fill=c1); q = [(cx + (x - cx) * .62, cy + (y - cy) * .62 + s * .05) for x, y in p]; d.polygon(q, fill=c2); rosette(d, cx, cy + s * .12, s * .26, 8, [c1, GOLD])
def arch(cx, y0, w, h, n=26):
    """Four-centred Persian arch outline (closed, springing from y0 downwards coordinates grow)."""
    t = np.linspace(0, 1, n); x = w / 2 * np.cos(t * math.pi / 2) ** .82; y = h * np.sin(t * math.pi / 2) ** .92 * (1 - .0 * t); L = [(cx - a, y0 - b) for a, b in zip(x, y)]; return L + [(2 * cx - a, b) for a, b in L[::-1]]
def leaf(d, x, y, a, s, c):
    d.polygon([(x, y), (x + s * .5 * math.cos(a - .5), y + s * .5 * math.sin(a - .5)), (x + s * math.cos(a), y + s * math.sin(a)), (x + s * .5 * math.cos(a + .5), y + s * .5 * math.sin(a + .5))], fill=c)
def spiral(d, cx, cy, r, sgn, c, w, leafc):
    p = [(cx + r * (1 - t) ** .8 * math.cos(sgn * t * 9.4), cy + r * (1 - t) ** .8 * math.sin(sgn * t * 9.4)) for t in np.linspace(0, .92, 60)]; d.line(p, fill=c, width=w, joint="curve")
    for i in range(4, 56, 6): x, y = p[i]; a = math.atan2(p[i + 1][1] - y, p[i + 1][0] - x); leaf(d, x, y, a + (1 if i % 12 else -1) * 1.0, r * .30, leafc)
    rosette(d, *p[-1], r * .2, 6, [WHITE, GOLD])
def cypress(d, x, y, h, c, c2):
    p = [(x + math.sin(t * math.pi) ** .8 * h * .13 * (1.25 - t) * s, y - t * h) for s in (1, -1) for t in (np.linspace(0, 1, 24) if s > 0 else np.linspace(1, 0, 24))]; d.polygon(p, fill=c); d.rectangle([x - h * .015, y, x + h * .015, y + h * .07], fill=(92, 64, 44))
    for t in np.linspace(.12, .86, 9): w = math.sin(t * math.pi) ** .8 * h * .13 * (1.25 - t) * .7; d.arc([x - w, y - t * h - w * .5, x + w, y - t * h + w * .7], 20, 160, fill=c2, width=max(2, int(h * .008)))
def bird(d, x, y, s, a, c, c2):
    ca, sa = math.cos(a), math.sin(a); f = lambda u, v: (x + s * (u * ca - v * sa), y + s * (u * sa + v * ca))
    d.polygon([f(-.9, .10), f(-.2, -.10), f(.45, -.08), f(.75, .02), f(.45, .10), f(-.2, .13)], fill=c); d.polygon([f(-.1, -.02), f(.25, -.02), f(-.05, -1.0), f(-.45, -.9)], fill=c); d.polygon([f(-.1, .05), f(.2, .05), f(-.25, .85), f(-.55, .75)], fill=c2)
    for k in range(3): d.polygon([f(-.8, .08), f(-1.35 - .12 * k, -.12 + .16 * k), f(-1.25 - .12 * k, .0 + .16 * k)], fill=(c, c2, GOLD)[k])
def grad(w, h, stops):
    y = np.linspace(0, 1, h); k = [s[0] for s in stops]; a = np.stack([np.interp(y, k, [s[1][i] for s in stops]) for i in range(3)], -1); return Image.fromarray(np.broadcast_to(a[:, None], (h, w, 3)).astype("uint8"))

def tiles(P):
    S = 512 * SS; Y = 1024
    im, d = cell("girih", 0, Y, 512, 512); a = S / 4                     # star and cross (Kashan type)
    d.rectangle([0, 0, S, S], fill=TURQ)
    for i in range(-1, 5):
        for j in range(-1, 5): x, y = (i + .5) * a, (j + .5) * a; d.polygon(star(x, y, a * .485), fill=COB, outline=WHITE); rosette(d, x, y, a * .33, 8, [WHITE, GOLD, LAP]); rosette(d, x + a / 2, y + a / 2, a * .15, 4, [WHITE, COB], math.pi / 4)
    P("girih", im)
    im, d = cell("khatam", 512, Y, 512, 512); a = S / 8; d.rectangle([0, 0, S, S], fill=(108, 62, 34))
    for i in range(-1, 9):
        for j in range(-1, 9): x, y = (i + .5) * a, (j + .5) * a; d.polygon(star(x, y, a * .5, 6, 2, math.pi / 6), fill=(226, 196, 138)); d.polygon(star(x, y, a * .33, 6, 2), fill=(44, 62, 44) if (i + j) % 2 else (150, 44, 34)); d.ellipse([x - a * .1, y - a * .1, x + a * .1, y + a * .1], fill=GOLD)
    P("khatam", im)
    im, d = cell("eslimi", 1024, Y, 512, 512); d.rectangle([0, 0, S, S], fill=(222, 172, 62))                 # Qajar-yellow haft-rang ground
    for sx in (1, 3):
        for sy in (1, 3): spiral(d, S * sx / 4, S * sy / 4, S * .22, 1 if sx == sy else -1, COB, 9, TURQ if sx == sy else PERS)
    for x, y in ((0, 0), (S, 0), (0, S), (S, S), (S / 2, S / 2)): rosette(d, x, y, S * .15, 12, [COB, WHITE, TURQ, GOLD])
    P("eslimi", im)
    im, d = cell("bannai", 1536, Y, 512, 512); n = 32; u = S / n                                      # glazed bricks in plain brickwork
    for j in range(n):
        for i in range(n // 2): x = i * 2 * u + (j % 2) * u; b = R.integers(-12, 12); m = (i * 2 + (j % 2)) % 16; k = min((m + j) % 16, (m - j) % 16); c = (tuple(int(v) for v in np.array(TURQ) + b) if k in (0, 1) else tuple(int(v) for v in np.array(COB) + b) if abs(m - 8) + abs(j % 16 - 8) < 4 else tuple(int(v) for v in np.array((196, 150, 104)) + b)); [d.rectangle([x + o + 1, j * u + 1, x + o + 2 * u - 3, (j + 1) * u - 3], fill=c) for o in (0, -S)]
    P("bannai", im)
    im, d = cell("dome", 2048, Y, 512, 512); d.rectangle([0, 0, S, S], fill=TURQ); a = S / 4                 # turquoise dome skin
    for i in range(-1, 5):
        for j in range(-1, 5): x, y = (i + .5 * (j % 2)) * a + a / 2, (j + .5) * a; d.polygon([(x, y - a * .5), (x + a * .5, y), (x, y + a * .5), (x - a * .5, y)], outline=COB, width=9); d.polygon(star(x, y, a * .2, 8, 3), fill=WHITE); d.ellipse([x - 9, y - 9, x + 9, y + 9], fill=GOLD)
    P("dome", im)
    im, d = cell("shamseh", 2560, Y, 512, 512); d.rectangle([0, 0, S, S], fill=LAP); rosette(d, S / 2, S / 2, S * .48, 16, [GOLD, COB, WHITE, TURQ, GOLD, LAP, WHITE]); [rosette(d, x, y, S * .17, 8, [TURQ, WHITE, GOLD]) for x in (0, S) for y in (0, S)]; P("shamseh", im)
    im, d = cell("gereh10", 3072, Y, 512, 512); d.rectangle([0, 0, S, S], fill=CREAM)                    # interlaced strapwork by Hankin's polygons-in-contact method
    a = S / 4
    for i in range(-1, 5):
        for j in range(-1, 5):
            cx, cy = (i + .5) * a, (j + .5) * a; r = a / 2
            pts = [(cx + r / math.cos(math.pi / 8) * math.cos(math.pi / 8 + q * math.pi / 4), cy + r / math.cos(math.pi / 8) * math.sin(math.pi / 8 + q * math.pi / 4)) for q in range(8)]; d.polygon(pts, fill=(222, 206, 166)); mids = [((pts[q][0] + pts[q - 1][0]) / 2, (pts[q][1] + pts[q - 1][1]) / 2) for q in range(8)]; d.polygon(star(cx, cy, r * .62, 8, 3, math.pi / 8), fill=TURQ)
            for w, c in ((17, (92, 58, 34)), (9, (206, 158, 86))):
                for q in range(8): d.line([mids[q], mids[(q + 3) % 8]], fill=c, width=w)
    P("gereh10", im)
    im, d = cell("carpet", 3584, Y, 512, 512); d.rectangle([0, 0, S, S], fill=(142, 32, 30)); [d.rectangle([k, k, S - k, S - k], outline=c, width=w) for k, c, w in ((0, NIGHT, 60), (70, GOLD, 10), (90, CREAM, 6))]
    for k in range(8): [rosette(d, *q, 24, 6, [GOLD, PERS]) for q in ((30 + k * (S - 60) / 7, 30), (30 + k * (S - 60) / 7, S - 30), (30, 30 + k * (S - 60) / 7), (S - 30, 30 + k * (S - 60) / 7))]
    rosette(d, S / 2, S / 2, S * .3, 16, [NIGHT, GOLD, (142, 32, 30), CREAM, TURQ]); [boteh(d, S / 2 + sx * S * .28, S / 2 + sy * S * .27, S * .08, GOLD, NIGHT, sx) for sx in (1, -1) for sy in (1, -1)]; P("carpet", im)
def bands(P):
    """1024 x 128 friezes, seamless left to right."""
    W, H = 1024 * SS, 128 * SS; Y = 1536
    def frame(d, c=COB): d.rectangle([0, 0, W, 14], fill=c); d.rectangle([0, H - 14, W, H], fill=c); d.rectangle([0, 14, W, 20], fill=GOLD); d.rectangle([0, H - 20, W, H - 14], fill=GOLD)
    im, d = cell("b_star", 0, Y, 1024, 128); d.rectangle([0, 0, W, H], fill=TURQ); a = W / 8
    for i in range(9): d.polygon(star(i * a, H / 2, H * .44), fill=COB); rosette(d, i * a, H / 2, H * .30, 8, [WHITE, GOLD, COB]); rosette(d, (i + .5) * a, H / 2, H * .2, 4, [WHITE, COB])
    frame(d); P("b_star", im)
    im, d = cell("b_boteh", 1024, Y, 1024, 128); d.rectangle([0, 0, W, H], fill=(150, 36, 34)); [boteh(d, (i + .5) * W / 10, H * .60, H * .30, GOLD, NIGHT, 1 if i % 2 else -1) for i in range(10)]; frame(d, NIGHT); P("b_boteh", im)
    im, d = cell("b_eslimi", 2048, Y, 1024, 128); d.rectangle([0, 0, W, H], fill=COB); n = 8
    d.line([(x, H / 2 + H * .20 * math.sin(x / W * n * math.pi)) for x in range(0, W + 8, 8)], fill=GOLD, width=9)
    for i in range(n): x = (i + .5) * W / n; s = 1 if i % 2 == 0 else -1; spiral(d, x, H / 2 - s * H * .08, H * .26, s, TURQ, 7, WHITE)
    for i in range(n + 1): rosette(d, i * W / n, H / 2, H * .15, 8, [WHITE, PERS, GOLD])
    frame(d, LAP); P("b_eslimi", im)
    im, d = cell("b_brick", 3072, Y, 1024, 128); d.rectangle([0, 0, W, H], fill=(120, 84, 58)); u = H / 8
    for j in range(8):
        for i in range(-1, int(W / u) + 1):
            if (i + j) % 2 == 0: x = i * u; e = R.integers(-14, 14); k = (i + (j if (i // 8) % 2 else -j)) % 8; d.rectangle([x + 2, j * u + 2, x + 2 * u - 3, (j + 1) * u - 3], fill=tuple(int(v) for v in (np.array(TURQ if k == 0 else (200, 156, 112)) + e)))
    P("b_brick", im)
    V = ["بنی‌آدم اعضای یک پیکرند  ✦  که در آفرینش ز یک گوهرند", "توانا بود هر که دانا بود  ✦  ز دانش دل پیر برنا بود", "درخت دوستی بنشان که کام دل به بار آرد  ✦  نهال دشمنی برکن که رنج بی‌شمار آرد", "تهران  ✦  شهر چنارها و جوی‌ها  ✦  دامنه‌ی البرز"]
    for i, v in enumerate(V):
        im, d = cell(f"v_{i}", (i % 4) * 1024, Y + 128, 1024, 128); d.rectangle([0, 0, W, H], fill=(LAP, (10, 96, 104), COB, NIGHT)[i])
        for x in range(0, W + 1, W // 16): rosette(d, x, H * .5, H * .5, 8, [tuple(int(v * .82) for v in (LAP, (10, 96, 104), COB, NIGHT)[i])])
        frame(d, TURQ if i != 1 else COB); parts = v.split("  ✦  "); w = (W - 120) / len(parts)
        for k, s in enumerate(parts): x1 = W - 60 - k * w; text(d, (x1 - w + 40, 34, x1 - 40, H - 34), s, "Katibeh", WHITE, 170)
        for k in range(1, len(parts)): d.polygon(star(W - 60 - k * w, H / 2, 34), fill=GOLD)
        P(f"v_{i}", im)
def murals(P):
    S = 1024 * SS
    # 1 Damavand at dawn behind cypresses
    im = grad(S, S, [(0, (24, 56, 110)), (.42, (120, 170, 196)), (.62, (246, 200, 142)), (1, (242, 170, 110))]); ART["m_damavand"] = (0, 0, 1024, 1024); d = ImageDraw.Draw(im); rosette(d, S * .73, S * .24, S * .15, 16, [(250, 214, 120), (255, 236, 180), (250, 200, 90)])
    ys = lambda x: S * .70 - S * .47 * math.exp(-((x / S - .42) / .20) ** 2) - S * .05 * abs(math.sin(x / S * 9)); d.polygon([(x, ys(x)) for x in range(0, S + 1, 16)] + [(S, S), (0, S)], fill=(70, 92, 140))
    for k in range(17): x = S * (.30 + .24 * k / 16); y = ys(x); d.polygon([(x - S * .012, ys(x - S * .012)), (x + S * .012, ys(x + S * .012)), (x + R.uniform(-.01, .01) * S, y + S * R.uniform(.08, .20))], fill=(244, 246, 250))
    for l, (b, c) in enumerate(((.70, (44, 110, 120)), (.78, (30, 126, 122)), (.86, (24, 88, 92)))): d.polygon([(x, S * b + S * .03 * math.sin(x / S * (7 + 3 * l) + l * 2)) for x in range(0, S + 1, 16)] + [(S, S), (0, S)], fill=c)
    for x, h in ((.10, .44), (.20, .33), (.80, .40), (.91, .50), (.70, .27)): cypress(d, x * S, S * .93, h * S, (16, 62, 58), (52, 140, 118))
    for k in range(26): rosette(d, R.uniform(0, S), R.uniform(.92, .99) * S, S * .018, 6, [(ROSE, GOLD, WHITE)[k % 3], GOLD])
    P("m_damavand", im)
    # 2 flight of thirty birds (after the theme of Attar's Conference of the Birds)
    im = grad(S, S, [(0, (244, 224, 184)), (.5, (150, 204, 198)), (1, (20, 104, 126))]); ART["m_birds"] = (1024, 0, 2048, 1024); d = ImageDraw.Draw(im)
    for k in range(9): d.arc([S * (.5 - .09 * k - .05), S * (.30 - .09 * k), S * (.5 + .09 * k + .05), S * (.40 + .09 * k)], 180, 360, fill=(255, 246, 220) if k % 2 else (236, 190, 96), width=14)
    for k in range(30): t = k / 29; a = t * 9.2; rr = S * (.10 + .40 * t); bird(d, S * .5 + rr * math.cos(a) * .95, S * .52 + rr * math.sin(a) * .80, S * (.035 + .05 * t), a + 1.9, (PERS, COB, GREEN, (222, 140, 40), LAP)[k % 5], (TURQ, GOLD, ROSE)[k % 3])
    P("m_birds", im)
    # 3 pomegranate garden and boteh
    im = Image.new("RGB", (S, S), (18, 64, 84)); ART["m_garden"] = (2048, 0, 3072, 1024); d = ImageDraw.Draw(im); br = [(S * .5, S)] + [(S * (.5 + .10 * math.sin(t * 5)), S * (1 - .82 * t)) for t in np.linspace(.05, 1, 14)]; d.line(br, fill=(122, 84, 54), width=44, joint="curve")
    for k in range(34):
        x0, y0 = br[2 + k % 12]; s = 1 if k % 2 else -1; L = S * R.uniform(.14, .40); a = -math.pi / 2 + s * R.uniform(.5, 1.5); x1, y1 = x0 + L * math.cos(a), y0 + L * math.sin(a) * .75; d.line([(x0, y0), ((x0 + x1) / 2, (y0 + y1) / 2 - 30), (x1, y1)], fill=(122, 84, 54), width=12, joint="curve")
        for q in range(7): leaf(d, x0 + (x1 - x0) * (q + 1) / 7, y0 + (y1 - y0) * (q + 1) / 7, a + (1 if q % 2 else -1) * .9, S * .05, (GREEN, (70, 156, 110), TURQ)[q % 3])
        if k % 2 == 0: r = S * R.uniform(.030, .046); d.ellipse([x1 - r, y1 - r, x1 + r, y1 + r], fill=(196, 38, 44)); d.polygon([(x1 - r * .4, y1 - r * .9), (x1 - r * .5, y1 - r * 1.6), (x1, y1 - r * 1.2), (x1 + r * .5, y1 - r * 1.6), (x1 + r * .4, y1 - r * .9)], fill=(196, 38, 44)); d.ellipse([x1 - r * .55, y1 - r * .6, x1 - r * .1, y1 - r * .15], fill=(236, 120, 104))
    [boteh(d, sx, S * .84, S * .10, GOLD, PERS, f) for sx, f in ((S * .16, 1), (S * .84, -1))]; d.rectangle([20, 20, S - 20, S - 20], outline=GOLD, width=16); d.rectangle([52, 52, S - 52, S - 52], outline=TURQ, width=8); P("m_garden", im)
    # 4 arcade opening on a Persian garden (painted illusion on a blank wall)
    im = Image.new("RGB", (S, S), (206, 164, 116)); ART["m_arcade"] = (3072, 0, 4096, 1024); d = ImageDraw.Draw(im)
    for j in range(0, S, 26):
        for i in range(-1, S // 80 + 1): x = i * 80 + (j // 26 % 2) * 40; e = R.integers(-12, 12); d.rectangle([x, j, x + 77, j + 23], fill=(202 + e, 158 + e, 108 + e))
    for k in range(2):
        cx = S * (.27 + .46 * k); w, y0, h = S * .37, S * .52, S * .30; o = arch(cx, y0, w * 1.16, h * 1.16); d.polygon([*o, (cx + w * .58, S * .96), (cx - w * .58, S * .96)], fill=COB); o = arch(cx, y0, w * 1.08, h * 1.08); d.polygon([*o, (cx + w * .54, S * .95), (cx - w * .54, S * .95)], fill=GOLD); mk = Image.new("L", (S, S)); ImageDraw.Draw(mk).polygon([*arch(cx, y0, w, h), (cx + w / 2, S * .94), (cx - w / 2, S * .94)], fill=255)
        g = grad(S, S, [(0, (90, 160, 210)), (.55, (214, 234, 240)), (.56, (60, 120, 70)), (1, (110, 160, 84))]); e = ImageDraw.Draw(g); e.polygon([(cx - S * .02, S * .60), (cx + S * .02, S * .60), (cx + S * .10, S), (cx - S * .10, S)], fill=(80, 176, 196)); [e.ellipse([cx - 8 - q * 9, S * (.62 + q * .05), cx + 8 + q * 9, S * (.625 + q * .055)], fill=(236, 248, 250)) for q in range(6)]
        for q in range(4): [cypress(e, cx + s * S * (.045 + .045 * q), S * (.61 + .075 * q), S * (.12 + .07 * q), (20, 78, 58), (70, 150, 104)) for s in (1, -1)]
        im.paste(g, (0, 0), mk)
        for s in (1, -1): rosette(d, cx + s * w * .42, y0 - h * .92, S * .035, 8, [TURQ, WHITE, GOLD])
    for i in range(12): rosette(d, S * (i + .5) / 12, S * .09, S * .038, 8, [COB, TURQ, WHITE, GOLD])
    P("m_arcade", im)
def panels(P):
    """Small labels: (512 x 256) from y=1792, posters (512 x 768) from y=2048."""
    Y = 1792; B = "Vazirmatn-Black"; M = "Vazirmatn-Bold"; w, h = 512 * SS, 256 * SS
    def lab(n, i, bg, L, bd=None):
        im, d = cell(n, i * 512, Y, 512, 256); d.rectangle([0, 0, w, h], fill=bg)
        if bd: d.rectangle([14, 14, w - 14, h - 14], outline=bd, width=10)
        for s, y0, y1, f, c in L: text(d, (50, h * y0, w - 50, h * y1), s, f, c, 300)
        P(n, im)
    lab("l_metro", 0, (14, 60, 120), [("مترو", .06, .66, B, WHITE), ("METRO", .68, .92, M, GOLD)], TURQ)
    lab("l_brt", 1, (150, 26, 30), [("ایستگاه اتوبوس تندرو", .10, .56, B, WHITE), ("BRT", .60, .92, M, GOLD)])
    lab("l_charity", 2, (22, 84, 160), [("صندوق نیکوکاری", .14, .60, B, (250, 214, 60)), ("سپاس از شما", .64, .88, M, WHITE)], (250, 214, 60))
    lab("l_post", 3, (240, 190, 30), [("صندوق نامه", .16, .66, B, (30, 40, 90)), ("LETTERS", .68, .90, M, (30, 40, 90))])
    lab("l_phone", 4, (24, 120, 120), [("تلفن همگانی", .16, .66, B, WHITE), ("TELEPHONE", .68, .90, M, WHITE)])
    lab("l_books", 5, (92, 28, 30), [("کتاب دست‌دوم", .12, .62, B, CREAM), ("خرید و فروش", .64, .90, M, GOLD)], GOLD)
    lab("l_tea", 6, (40, 74, 52), [("لبو • باقالی داغ", .14, .62, B, (255, 226, 150)), ("نوش جان", .64, .90, M, WHITE)])
    lab("l_water", 7, (18, 110, 126), [("آب آشامیدنی", .20, .70, B, WHITE), ("DRINKING WATER", .72, .90, M, WHITE)], WHITE)
    Y = 2048; w, h = 512 * SS, 768 * SS
    def post(n, i, bg, fn):
        im, d = cell(n, i * 512, Y, 512, 768); d.rectangle([0, 0, w, h], fill=bg); fn(im, d); P(n, im)
    def p0(im, d): rosette(d, w / 2, h * .36, w * .40, 16, [GOLD, PERS, WHITE, TURQ, GOLD]); text(d, (60, h * .64, w - 60, h * .78), "جشنواره موسیقی نواحی", B, WHITE, 200); text(d, (60, h * .80, w - 60, h * .87), "تالار خیالی سروستان", M, GOLD, 120)
    def p1(im, d): [cypress(d, w * x, h * .60, h * s, (18, 74, 60), (90, 170, 130)) for x, s in ((.5, .50), (.24, .34), (.76, .34))]; text(d, (60, h * .66, w - 60, h * .80), "هر خانه، یک درخت", B, NIGHT, 220); text(d, (60, h * .82, w - 60, h * .89), "پویش سبز شهر", M, GREEN, 120)
    def p2(im, d):
        for k in range(9): x0 = w * (.12 + .085 * k); d.rectangle([x0, h * (.20 + .04 * (k % 3)), x0 + w * .075, h * .56], fill=(PERS, TURQ, GOLD, COB, GREEN)[k % 5]); d.rectangle([x0 + 10, h * .30, x0 + w * .075 - 10, h * .32], fill=CREAM)
        text(d, (60, h * .62, w - 60, h * .78), "هفته کتاب‌خوانی", B, CREAM, 220); text(d, (60, h * .80, w - 60, h * .87), "کتاب، هم‌سفر خوب", M, GOLD, 120)
    def p3(im, d): d.pieslice([w * .18, h * .14, w * .82, h * .57], 0, 360, fill=(196, 36, 42)); [d.ellipse([w * .5 + r * math.cos(a) - 24, h * .355 + r * math.sin(a) - 30, w * .5 + r * math.cos(a) + 24, h * .355 + r * math.sin(a) + 30], fill=(236, 84, 84)) for r in (60, 130, 200, 262) for a in np.arange(0, 6.2, 70 / r)]; text(d, (60, h * .64, w - 60, h * .78), "آب انار یاقوت", B, WHITE, 220); text(d, (60, h * .80, w - 60, h * .87), "Yaghoot Juice", M, GOLD, 120)
    def p4(im, d): d.rectangle([w * .3, h * .16, w * .7, h * .56], fill=(244, 222, 170)); d.polygon(arch(w * .5, h * .36, w * .30, h * .14) + [(w * .65, h * .56), (w * .35, h * .56)], fill=COB); text(d, (60, h * .64, w - 60, h * .78), "نمایش: شب یلدا", B, WHITE, 220); text(d, (60, h * .80, w - 60, h * .87), "تماشاخانه انار", M, GOLD, 120)
    def p5(im, d): [boteh(d, w * x, h * y, w * .13, GOLD, NIGHT, f) for x, y, f in ((.3, .22, 1), (.7, .22, -1), (.3, .46, 1), (.7, .46, -1))]; text(d, (60, h * .64, w - 60, h * .78), "نمایشگاه ترمه و گلیم", B, WHITE, 200); text(d, (60, h * .80, w - 60, h * .87), "نگارخانه نقش", M, GOLD, 120)
    def p6(im, d): [rosette(d, w * R.uniform(.1, .9), h * R.uniform(.08, .56), w * R.uniform(.05, .11), 6, [(ROSE, WHITE, GOLD)[k % 3], GOLD]) for k in range(26)]; text(d, (60, h * .64, w - 60, h * .78), "گلاب ناب گلستانه", B, (120, 30, 60), 220); text(d, (60, h * .80, w - 60, h * .87), "Golestaneh Rosewater", M, (120, 30, 60), 100)
    def p7(im, d): d.ellipse([w * .16, h * .12, w * .84, h * .57], fill=(250, 240, 214)); [d.ellipse([w * .5 - r, h * .345 - r, w * .5 + r, h * .345 + r], outline=(196, 150, 90), width=8) for r in (100, 180, 250)]; d.ellipse([w * .36, h * .26, w * .64, h * .44], fill=(150, 70, 24)); text(d, (60, h * .64, w - 60, h * .78), "چای لاهیجان‌زار", B, WHITE, 220); text(d, (60, h * .80, w - 60, h * .87), "عطر صبح", M, GOLD, 120)
    for i, (c, f) in enumerate(((LAP, p0), (CREAM, p1), ((80, 30, 44), p2), ((60, 14, 24), p3), (NIGHT, p4), ((142, 34, 34), p5), ((250, 224, 226), p6), ((36, 84, 66), p7))): post(f"p_{i}", i, c, f)
def books(P):
    """Stacks of second-hand books: 2048 x 256 strip."""
    im, d = cell("books", 0, 2816, 2048, 256); W, H = im.size; d.rectangle([0, 0, W, H], fill=(54, 40, 30)); x = 0
    while x < W:
        w = R.integers(14, 40); h = int(H * R.uniform(.66, .97)); c = [PERS, COB, GREEN, (222, 200, 150), (130, 30, 40), TURQ, (60, 60, 66), GOLD, (232, 226, 210)][R.integers(9)]; e = R.integers(-22, 22); d.rectangle([x, H - h, x + w - 3, H], fill=tuple(int(np.clip(v + e, 0, 255)) for v in c)); d.rectangle([x + 4, H - h + 40, x + w - 8, H - h + 52], fill=(240, 226, 180)); d.rectangle([x + 4, H - 60, x + w - 8, H - 54], fill=(240, 226, 180)); x += w
    P("books", im)
def layout():
    if not ART:
        for f in (tiles, bands, murals, panels, books): f(lambda n, im: None)
    return ART
def uv(name, flip=False):
    """Corner UVs for quads given as bottom-left, bottom-right, top-right, top-left."""
    x0, y0, x1, y1 = ART[name]; e = 2.; u0, v0, u1, v1 = (x0 + e) / AW, (y0 + e) / AH, (x1 - e) / AW, (y1 - e) / AH; return ((u0, v1), (u1, v1), (u1, v0), (u0, v0))
if __name__ == "__main__":
    A = Image.new("RGB", (AW, AH), CREAM); P = lambda n, im: A.paste(im.resize((ART[n][2] - ART[n][0], ART[n][3] - ART[n][1]), Image.LANCZOS), ART[n][:2])
    for f in (tiles, bands, murals, panels, books): f(P)
    a = np.asarray(A, float); n = noise(AH // 2, AW // 2, 1.5, 2, 5); n = np.kron(n, np.ones((2, 2))); a = a * (.90 + .16 * n)[..., None]; Image.fromarray(a.clip(0, 255).astype("uint8")).save(f"{T}/art.png"); print("art", len(ART), "cells")

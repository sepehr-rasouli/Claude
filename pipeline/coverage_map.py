"""Draws docs/coverage-map.png from the same edges the game uses, so it cannot drift from the build."""
import sys, numpy as np
from PIL import Image, ImageDraw, ImageFont
from roadnet import *; import roadnet
net = roadnet.Net(); S = 1.0; W, H = int((WIN[2] - WIN[0]) * S) + 80, int((WIN[3] - WIN[1]) * S) + 190
im = Image.new("RGB", (W * 2, H * 2), "white"); d = ImageDraw.Draw(im); f = lambda s: ImageFont.truetype("../game/fonts/Vazirmatn-Medium.ttf", s * 2)
P = lambda p: [((x - WIN[0]) * S * 2 + 80, (WIN[3] - y) * S * 2 + 160) for x, y in np.asarray(p)[:, :2]]
C = {"trunk": "#b3420c", "trunk_link": "#b3420c", "primary": "#b3420c", "primary_link": "#b3420c", "secondary": "#c98500", "secondary_link": "#c98500", "tertiary": "#c98500", "tertiary_link": "#c98500", "service": "#9aa3ad"}
for e in sorted(net.edges, key=lambda e: -RANK[e["cls"]]):
    if e["priv"]: continue
    c = "#1f6f8b" if e["tun"] else C.get(e["cls"], "#55606c"); d.line(P(e["p"]), fill=c, width=max(3, int(e["w"] * 1.1 * S)))
d.rectangle([80, 160, 80 + (WIN[2] - WIN[0]) * 2, 160 + (WIN[3] - WIN[1]) * 2], outline="#111111", width=4); x, y = P([(0, 0)])[0]; d.ellipse([x - 16, y - 16, x + 16, y + 16], fill="#111111"); d.text((x + 24, y - 26), "Azadi Tower", font=f(15), fill="#111111")
d.text((80, 40), "Drivable area of version 0.1.0", font=f(24), fill="#111111"); d.text((80, 100), "2.2 × 1.3 km, 70.3 km of drivable carriageway centreline. North is up.", font=f(14), fill="#333333"); y = 160 + (WIN[3] - WIN[1]) * 2 + 24; x = 80
for c, t in (("#b3420c", "Highway and main street"), ("#c98500", "Secondary and tertiary"), ("#55606c", "Residential"), ("#9aa3ad", "Service"), ("#1f6f8b", "Underpass")): d.rectangle([x, y + 10, x + 50, y + 20], fill=c); d.text((x + 64, y - 6), t, font=f(13), fill="#222222"); x += 110 + d.textlength(t, font=f(13))
d.text((80, y + 50), "Map data © OpenStreetMap contributors (ODbL), 21 December 2026", font=f(12), fill="#333333"); im.resize((W, H), Image.LANCZOS).save("../docs/coverage-map.png")

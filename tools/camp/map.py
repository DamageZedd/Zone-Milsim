"""The Boot Camp's map sheet for F19. Run after camp.py and pack.py: python map.py <level folder> <gamedata of the mod> [preview.png]
Drawn from the collision mesh (heights, buildings) and plan.py (roads, tracks). Own drawing, square like the game's own sheets: 1 pixel = 0.83 m."""
import io, os, struct, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from plan import *
LEVEL, MOD = sys.argv[1:3]
W, H = 2048, 1024                                       # stretched over the ground's outline
SX, SY = W / (X1 - X0), H / (Y1 - Y0)

d = open(os.path.join(LEVEL, "level.cform"), "rb").read()
_, nv, nt = struct.unpack_from("<3I", d)
V = np.frombuffer(d, "<f4", nv * 3, 36).reshape(-1, 3).astype(np.float64)
T = np.frombuffer(d, "<u4", nt * 4, 36 + nv * 12).reshape(-1, 4)[:, :3]
px, py, h = (V[:, 0] - X0) * SX, (Y1 - V[:, 2]) * SY, V[:, 1]
top, low = np.full((H, W), -9.0), np.full((H, W), 999.0)
for a, b, c in T:
    x, y, z = px[[a, b, c]], py[[a, b, c]], h[[a, b, c]]
    i0, i1, j0, j1 = max(0, int(x.min())), min(W - 1, int(x.max()) + 1), max(0, int(y.min())), min(H - 1, int(y.max()) + 1)
    det = (y[1] - y[2]) * (x[0] - x[2]) + (x[2] - x[1]) * (y[0] - y[2])
    if abs(det) < 1e-9 or i1 < i0 or j1 < j0: continue
    X, Y = np.meshgrid(np.arange(i0, i1 + 1), np.arange(j0, j1 + 1))
    u = ((y[1] - y[2]) * (X - x[2]) + (x[2] - x[1]) * (Y - y[2])) / det; v = ((y[2] - y[0]) * (X - x[2]) + (x[0] - x[2]) * (Y - y[2])) / det
    m = (u >= -1e-6) & (v >= -1e-6) & (u + v <= 1 + 1e-6)
    if not m.any(): continue
    q = u * z[0] + v * z[1] + (1 - u - v) * z[2]
    t, l = top[j0:j1 + 1, i0:i1 + 1], low[j0:j1 + 1, i0:i1 + 1]
    t[m] = np.maximum(t[m], q[m]); l[m] = np.minimum(l[m], q[m])
low[low > 900] = 0
ground = np.asarray(Image.fromarray(low.astype(np.float32)).resize((W // 6, H // 6), Image.BOX).resize((W, H), Image.BICUBIC))
built = (top - low > 1.9)

S = 2; im = Image.new("RGB", (W * S, H * S), (206, 203, 166)); D = ImageDraw.Draw(im)
P = lambda x, y: ((x - X0) * SX * S, (Y1 - y) * SY * S)
R = lambda x0, y0, x1, y1, **k: D.rectangle([*P(x0, y1), *P(x1, y0)], **k)
for x0, y0, x1, y1, s in EARTH: R(x0, y0, x1, y1, fill=(220, 210, 176))
for t in TRACKS:
    D.line([P(*p) for p in t], fill=(140, 104, 66), width=6, joint="curve")
for a, b, w in PATHS: D.line([P(*a), P(*b)], fill=(158, 124, 84), width=4)
for r in ROADS: R(r[0] - .8, r[1] - .8, r[2] + .8, r[3] + .8, fill=(96, 84, 70))
for r in ROADS: R(*r, fill=(236, 226, 196))
a = np.asarray(im.resize((W, H), Image.LANCZOS)).astype(np.float32)
gy, gx = np.gradient(ground); shade = np.clip(1 + (gx * SX - gy * SY) * .9, .72, 1.18)      # light from the north-west
a *= shade[..., None]
for step, dark in ((2, .25), (10, .5)):                 # contour lines every 2 m, bold every 10 m
    n = np.floor(ground / step); e = np.zeros((H, W), bool); e[:, 1:] |= n[:, 1:] != n[:, :-1]; e[1:] |= n[1:] != n[:-1]; e &= ground > .5
    a[e] = a[e] * (1 - dark) + np.array([150, 92, 48]) * dark
a[built] = (58, 50, 44)
pic = Image.fromarray(np.clip(a, 0, 255).astype(np.uint8)); D = ImageDraw.Draw(pic)
def word(x, y, t, size=15, anchor="lm"):
    f = ImageFont.truetype("ariali.ttf", size); f2 = Image.new("L", (int(f.getlength(t)) + 6, size + 8)); ImageDraw.Draw(f2).text((3, 2), t, fill=255, font=f)
    f2 = f2.resize((int(f2.size[0] * SX / SY * 1.0) or 1, f2.size[1]), Image.LANCZOS); px, py = int((x - X0) * SX), int((Y1 - y) * SY)      # the sheet is stretched: letters keep their shape
    pic.paste((44, 38, 32), (px if anchor == "lm" else px - f2.size[0] // 2, py - f2.size[1] // 2), f2)
def sign(x, y, r=5): px, py = (x - X0) * SX, (Y1 - y) * SY; D.ellipse([px - r * SX / SY, py - r, px + r * SX / SY, py + r], outline=(44, 38, 32), width=2); D.point([px, py], fill=(44, 38, 32))
sign(-108, 98); word(-103, 98, "Water tower"); sign(-20, 30, 4); sign(-20, -30, 4); word(11, 30, "Watchtower"); word(11, -30, "Watchtower"); word(-176, -10, "Gate", anchor="mm"); word(-118, -75, "Kill house", 13, "mm")
word(-146, 68, "Barracks", 13, "mm"); word(500, 12, "Firing range 1000 m", 18, "mm"); word(-150, 180, "Boot Camp", 26)
a = np.asarray(pic).astype(np.float32)
rng = np.random.default_rng(4); a = np.clip(a + rng.normal(0, 2.2, (H, W, 1)), 0, 255).astype(np.uint8)
out = Image.fromarray(a)
if len(sys.argv) > 3: out.resize((1700, 660), Image.LANCZOS).save(sys.argv[3])
f = os.path.join(MOD, "textures", "ui", "zm", "f19"); os.makedirs(f, exist_ok=True)
# One size only: with smaller copies in it the engine takes one of those for a picture on the screen, and it blurs.
b = io.BytesIO(); out.convert("RGBA").save(b, "DDS", pixel_format="DXT1"); w, hh = out.size
open(os.path.join(f, "camp_map.dds"), "wb").write(b"DDS " + struct.pack("<7I44x", 124, 0x81007, hh, w, w * hh // 2, 0, 0) + struct.pack("<2I4s5I", 32, 4, b"DXT1", 0, 0, 0, 0, 0) + struct.pack("<5I", 0x1000, 0, 0, 0, 0) + b.getvalue()[128:])

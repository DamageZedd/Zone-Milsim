# Builds the F05 turret knobs: python assets/tools/make_turret.py   (needs Pillow)
# One knob, axis +Y, base at the origin, 1 cm radius and 1 cm high; the script scales it to the scope.
import io, math, os, struct
from PIL import Image, ImageDraw, ImageFont, ImageFilter

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "00_Core", "gamedata")
TEX = "item\\zm\\zm_turret"
SIZE = 1024
BAND = (0, 0, 1024, 192)             # skirt: 100 clicks = 10 mil per turn
CAP = {"elev": (0, 256, 384, 640), "wind": (384, 256, 768, 640)}
METAL = (800, 300, 1000, 1000)

def font(px):
    for f in ("arialbd.ttf", "DejaVuSans-Bold.ttf"):
        try: return ImageFont.truetype(f, px)
        except OSError: pass
    return ImageFont.load_default()

def texture():
    im = Image.effect_noise((SIZE, SIZE), 14).convert("L").point(lambda v: 62 + (v - 128) // 5)
    im = Image.merge("RGB", (im, im, im.point(lambda v: v + 2)))
    d = ImageDraw.Draw(im); white = (255, 255, 250)
    for i in range(100):
        x = (i + 0.5) * SIZE / 100
        h = 90 if i % 10 == 0 else 62 if i % 5 == 0 else 40
        d.rectangle((x - 2.5, 190 - h, x + 2.5, 190), fill=white)
        if i % 10 == 0:
            d.text((x, 50), str(i // 10), font=font(92), fill=white, anchor="mm")
    for k, (a, b, c, e) in CAP.items():
        m, n = (a + c) // 2, (b + e) // 2
        d.ellipse((a + 14, b + 14, c - 14, e - 14), outline=(120, 120, 122), width=6)
        d.text((m, n - 42), "UP" if k == "elev" else "R", font=font(96), fill=white, anchor="mm")
        d.line((m - 90, n + 50, m + 70, n + 50), fill=white, width=12)
        d.polygon(((m + 60, n + 22), (m + 60, n + 78), (m + 112, n + 50)), fill=white)
    return im

def save_dds(im, path):
    data, n, w = b"", 0, im.size[0]
    while w >= 1:
        b = io.BytesIO(); im.resize((max(w, 4),) * 2, Image.LANCZOS).save(b, "DDS", pixel_format="DXT1")
        data += b.getvalue()[128:]; n += 1; w //= 2
    hdr = struct.pack("<4s7I44x", b"DDS ", 124, 0xA1007, SIZE, SIZE, SIZE * SIZE // 2, 0, n)
    hdr += struct.pack("<2I4s5I", 32, 4, b"DXT1", 0, 0, 0, 0, 0) + struct.pack("<5I", 0x401008, 0, 0, 0, 0)
    assert len(hdr) == 128
    open(path, "wb").write(hdr + data)

def uv(rect, u, v): return ((rect[0] + (rect[2] - rect[0]) * u) / SIZE, (rect[1] + (rect[3] - rect[1]) * v) / SIZE)

def knob(kind, n=100):
    V, I = [], []
    def ring_quad(r0, y0, r1, y1, uvf, ridge=0.0):
        s = len(V); dr, dy = r1 - r0, y1 - y0; L = math.hypot(dr, dy) or 1
        for i in range(n + 1):
            a = 2 * math.pi * i / n; c, si = math.sin(a), math.cos(a)
            k = 1 - (ridge if i % 4 in (0, 1) else 0)
            for r, y, q in ((r0, y0, 1), (r1, y1, 0)):
                V.append(((c * r * k, y, si * r * k), (c * dy / L, -dr / L, si * dy / L), uvf(i / n, q)))
        for i in range(n):
            p = s + i * 2; I.extend((p, p + 2, p + 1, p + 2, p + 3, p + 1))
    m = lambda u, q: uv(METAL, (u * 6) % 1 if u < 1 else 1, q)
    ring_quad(.0100, 0, .0100, .0056, lambda u, q: uv(BAND, 1.505 - u, q))  # skirt with the scale, 0 towards the shooter
    ring_quad(.0100, .0056, .0091, .0060, m)
    ring_quad(.0091, .0060, .0091, .0092, m, 0.055)                         # knurled grip
    ring_quad(.0091, .0092, .0082, .0100, m)
    s = len(V); V.append(((0, .01, 0), (0, 1, 0), uv(CAP[kind], .5, .5)))
    for i in range(n + 1):
        a = 2 * math.pi * i / n
        V.append(((math.sin(a) * .0082, .01, math.cos(a) * .0082), (0, 1, 0), uv(CAP[kind], .5 + .49 * math.sin(a), .5 - .49 * math.cos(a))))
    for i in range(n): I.extend((s, s + 1 + i, s + 2 + i))
    return V, I

def z(s): return s.encode() + b"\0"
def chunk(t, b): return struct.pack("<II", t, len(b)) + b

def save_ogf(kind, path):
    V, I = knob(kind)
    lo, hi = (-.01, 0, -.01), (.01, .01, .01); cen, rad = (0, .005, 0), .0151
    head = lambda ty: struct.pack("<BBH10f", 4, ty, 0, *lo, *hi, *cen, rad)
    vb = struct.pack("<II", 1, len(V))
    for p, nn, t in V:
        tg = (nn[2], 0, -nn[0]) if abs(nn[1]) < .99 else (1, 0, 0)
        bn = (nn[1] * tg[2] - nn[2] * tg[1], nn[2] * tg[0] - nn[0] * tg[2], nn[0] * tg[1] - nn[1] * tg[0])
        vb += struct.pack("<14fI", *p, *nn, *tg, *bn, *t, 0)
    mesh = chunk(1, head(5)) + chunk(2, z(TEX) + z("models\\model")) + chunk(3, vb) + chunk(4, struct.pack("<I%dH" % len(I), len(I), *I))
    bone = z("link") + z("") + struct.pack("<15f", 1, 0, 0, 0, 1, 0, 0, 0, 1, *cen, .01, .005, .01)
    ik = struct.pack("<I", 1) + z("default_object") + b"\0" * 112 + struct.pack("<I", 0) + b"\0" * 48 + struct.pack("<2f", 0, 0)
    ik += struct.pack("<I3f", 0, 0, 0, 0) + b"\0" * 24 + struct.pack("<4f", 1, *cen)
    open(path, "wb").write(chunk(1, head(10)) + chunk(9, chunk(0, mesh)) + chunk(13, struct.pack("<I", 1) + bone) + chunk(16, ik))

if __name__ == "__main__":
    im = texture(); im.save(os.path.join(ROOT, "..", "..", "assets", "textures", "zm_turret_v1.png"))
    save_dds(im, os.path.join(ROOT, "textures", "item", "zm", "zm_turret.dds"))
    for k in CAP: save_ogf(k, os.path.join(ROOT, "meshes", "dynamics", "zm", "zm_turret_%s.ogf" % k))

"""Ground pictures and grass of the Boot Camp. Run after camp.py: python land.py <work folder> <level folder> <gamedata of the mod> [level.details]
The last one is a level.details the player's game uses (any level): its plants are then taken instead of the own ones, so that the camp
has the same grass as the rest of the game. For local builds only: such a file is somebody else's work and must not be shipped.
Own drawings. Writes the ground colour (sky light in alpha), sun map, material mask (R grass, G asphalt, B earth, A mud), grass picture, grass."""
import io, json, math, os, struct, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from plan import *
WORK, LEVEL, MOD = sys.argv[1:4]
GAME = sys.argv[4] if len(sys.argv) > 4 else None
W, H = 4096, round(4096 * (Y1 - Y0) / (X1 - X0))           # the picture is square in the world; the part above the ground is filler
R = np.random.default_rng(11)
px, py = (X1 - X0) / W, (Y1 - Y0) / H
gx = X0 + (np.arange(W) + .5) * px; gy = Y1 - (np.arange(H) + .5) * py              # picture rows go from north to south
GX, GY = np.meshgrid(gx, gy)


def noise(metres, seed, octaves=3):
    out, amp, r = np.zeros((H, W), np.float32), 1.0, np.random.default_rng(seed)
    for o in range(octaves):
        m = metres / 2 ** o; a = r.random((max(2, int((Y1 - Y0) / m)) + 1, max(2, int((X1 - X0) / m)) + 1)).astype(np.float32)
        out += amp * (np.asarray(Image.fromarray(a).resize((W, H), Image.BICUBIC)) - .5); amp *= .5
    return out / 1.1                                                                # about -0.5 .. 0.5


def step(a, b, v): t = np.clip((v - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def rect(x0, y0, x1, y1): return np.maximum(np.maximum(x0 - GX, GX - x1), np.maximum(y0 - GY, GY - y1))          # below 0 inside
def seg(a, b):
    ax, ay, bx, by = *a, *b; L = (bx - ax) ** 2 + (by - ay) ** 2; t = np.clip(((GX - ax) * (bx - ax) + (GY - ay) * (by - ay)) / L, 0, 1)
    return np.hypot(GX - ax - t * (bx - ax), GY - ay - t * (by - ay)), t


def paint():
    n1, n2, n3, n4 = noise(3, 1), noise(9, 2), noise(38, 3), noise(1.6, 4, 2)
    road = np.full((H, W), 9e9, np.float32); [np.minimum(road, rect(*r), out=road) for r in ROADS]
    asphalt = 1 - step(-.7, .55, road + n1 * 1.5 + n4 * .8)
    holes = step(.27, .36, n2 + n1 * .5) * asphalt * .65; asphalt = np.clip(asphalt - holes, 0, 1)
    earth = np.zeros((H, W), np.float32)
    for x0, y0, x1, y1, s in EARTH: earth = np.maximum(earth, s * (1 - step(-3, 4, rect(x0, y0, x1, y1) + n2 * 9 + n1 * 3)) * (.75 + .9 * np.clip(n1 + n2 + .25, 0, .5)))
    earth = np.maximum(earth, .95 * (1 - step(.3, 2.6, road + n1 * 2)))                  # verge beside the roads
    for a, b, w in PATHS: d, _ = seg(a, b); earth = np.maximum(earth, 1 - step(w * .35, w * .8, d + n1 * 1.0))
    earth = np.maximum(earth, step(.16, .34, n3 + n2 * .6) * .75)                        # bare places in the grass
    mud, wear = np.zeros((H, W), np.float32), np.zeros((H, W), np.float32)
    for T in TRACKS:
        c = np.array(T, float); p = [c[0]]
        for i in range(len(c) - 1):                                                        # smooth curve through the points
            q0, q1, q2, q3 = c[max(i - 1, 0)], c[i], c[i + 1], c[min(i + 2, len(c) - 1)]
            for t in np.linspace(0, 1, 9)[1:]: p.append(.5 * (2 * q1 + (q2 - q0) * t + (2 * q0 - 5 * q1 + 4 * q2 - q3) * t * t + (3 * q1 - q0 - 3 * q2 + q3) * t ** 3))
        d = np.full((H, W), 9e9, np.float32)
        for a, b in zip(p, p[1:]): np.minimum(d, seg(a, b)[0], out=d)
        rut = np.exp(-((d - .95) / .3) ** 2); earth = np.maximum(earth, 1 - step(1.2, 2.4, d + n1)); mud = np.maximum(mud, rut * np.clip(.55 + n2 * 1.4, 0, .9)); wear = np.maximum(wear, rut)
    mud = np.maximum(mud, step(.36, .5, n2 + n3 * .5 + n1 * .3) * step(.35, .7, earth) * .7)
    mud *= 1 - asphalt; earth *= (1 - asphalt) * (1 - mud); grass = np.clip(1 - asphalt - earth - mud, 0, 1)
    return grass, asphalt, earth, mud, wear, road, n1, n2, n3


def walk_chunks(b):
    q = 0
    while q + 8 <= len(b): t, n = struct.unpack_from("<II", b, q); yield t; q += 8 + n


def square(a): return np.concatenate([np.repeat(a[:1], W - H, 0), a])


def thm(path, detail, scale, fmt, size, mask=False):
    """The engine's descriptor of a picture: here only for how often the close-up materials repeat."""
    ck = lambda t, b: struct.pack("<II", t, len(b)) + b
    open(path, "wb").write(ck(0x810, struct.pack("<H", 18)) + ck(0x813, struct.pack("<I", 1)) + ck(0x812, struct.pack("<8I", 3, 0x2000000 if mask else 0x3800000, 0, 0, 0, 5 if mask else 0, size, size))
                           + ck(0x814, struct.pack("<I", 0 if mask else 4)) + ck(0x815, detail.encode() + b"\0" + struct.pack("<f", scale)) + ck(0x816, struct.pack("<If", 1, 0)) + ck(0x817, struct.pack("<fIB", .05, 1, 0)) + ck(0x818, b"\0") + ck(0x819, b"\0"))


def half(im):
    """Each channel by itself: Pillow weighs the colours of an RGBA picture with its alpha, and alpha is data here."""
    return Image.merge("RGBA", [c.resize((im.size[0] // 2, im.size[1] // 2), Image.BOX) for c in im.split()])


def dds(path, a, fmt="DXT5", most=2048):
    im = Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), "RGBA")
    while im.size[0] > most: im = half(im)      # small files: 5 MB a picture
    w, h = im.size; body, n = b"", 0
    while min(im.size) >= 4: f = io.BytesIO(); im.save(f, "DDS", pixel_format=fmt); body += f.getvalue()[128:]; n += 1; im = half(im)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    open(path, "wb").write(b"DDS " + struct.pack("<7I44x", 124, 0xA1007, h, w, w * h, 0, n) + struct.pack("<2I4s5I", 32, 4, fmt.encode(), 0, 0, 0, 0, 0) + struct.pack("<5I", 0x401008, 0, 0, 0, 0) + body)


def blades():
    """Four tufts side by side: short grass, tall grass, dry grass with ears, low weed."""
    S = 2048; col = Image.new("RGB", (S, S), (70, 74, 40)); al = Image.new("L", (S, S), 0); c, m = ImageDraw.Draw(col), ImageDraw.Draw(al); r = np.random.default_rng(4)
    def blade(x, y, h, w, lean, a, b):
        L, Q = [], []
        for i in range(9): t = i / 8; q = x + lean * t ** 2 * h; k = w * (1 - t) ** .7 / 2 + .6; L.append((q - k, y - h * t)); Q.append((q + k, y - h * t))
        for i in range(8): t = i / 8; f = tuple(int(a[j] + (b[j] - a[j]) * t) for j in range(3)); s = [L[i], Q[i], Q[i + 1], L[i + 1]]; c.polygon(s, fill=f); m.polygon(s, fill=255)
        c.line([((p[0] + q[0]) / 2, p[1]) for p, q in zip(L, Q)], fill=tuple(int(v * .82) for v in a), width=2)
    for k, (n, h0, h1, w, d, p) in enumerate(((95, 330, 760, 17, .45, ((44, 50, 24), (112, 122, 60))), (80, 560, 990, 15, .35, ((48, 50, 26), (132, 130, 74))), (60, 520, 985, 11, .3, ((86, 72, 42), (176, 154, 100))))):
        ox, oy = k % 2 * 1024, (k // 2 + 1) * 1024
        for i in range(n):
            x = ox + 512 + r.normal(0, 150); l = r.normal(0, d) + (x - ox - 512) / 900; h = r.uniform(h0, h1); g = r.uniform(.8, 1.2); a, b = [tuple(int(min(255, v * g)) for v in q) for q in p]
            x = min(max(x, ox + 90), ox + 934); l = min(max(l, (ox + 60 - x) / h), (ox + 964 - x) / h); blade(x, oy - 2, h, w * r.uniform(.7, 1.3), l, a, b)
            if k == 2 and i % 3 == 0:
                for j in range(14): e = (x + l * h * .97 + r.normal(0, 7), oy - h * (.86 + .009 * j)); c.ellipse([e[0] - 6, e[1] - 11, e[0] + 6, e[1] + 11], fill=(170, 146, 96)); m.ellipse([e[0] - 6, e[1] - 11, e[0] + 6, e[1] + 11], fill=255)
    for i in range(26):                                                                    # weed: leaves on short stalks
        x, y = 1536 + r.normal(0, 60), 2046; a = r.uniform(-1.2, 1.2); l = r.uniform(260, 620); tip = (min(max(x + math.sin(a) * l, 1090), 1990), y - math.cos(a) * l * .8); w = r.uniform(40, 75); g = r.uniform(.8, 1.15)
        n = np.array([-(tip[1] - y), tip[0] - x]) / l; P = [(x + (tip[0] - x) * t + s * n[0] * w * math.sin(math.pi * t ** .8), y + (tip[1] - y) * t + s * n[1] * w * math.sin(math.pi * t ** .8)) for s, T in ((1, np.linspace(0, 1, 12)), (-1, np.linspace(1, 0, 12))) for t in T]
        c.polygon(P, fill=(int(66 * g), int(80 * g), int(38 * g))); m.polygon(P, fill=255); c.line([(x, y), tip], fill=(104, 112, 64), width=5)
    sp = col.filter(ImageFilter.GaussianBlur(3)); k = al.filter(ImageFilter.MaxFilter(7)); base = Image.composite(col, sp, al)      # colour runs past the edge: no dark rim
    return np.dstack([np.asarray(base), np.asarray(al)])


def game_plants(path):
    """The plants of a level.details as they are, sorted by what the level uses them for: (raw data, short, tall, rare, low)."""
    d = open(path, "rb").read(); C, q = {}, 0
    while q + 8 <= len(d): t, n = struct.unpack_from("<II", d, q); C[t] = d[q + 8:q + 8 + n]; q += 8 + n
    use, P, q = np.zeros(64), [], 0; s = np.frombuffer(C[2], np.dtype([("a", "<u4"), ("b", "<u4"), ("p", "<u2", 4)]))
    for l, i in enumerate((s["a"] >> 20 & 63, s["a"] >> 26 & 63, s["b"] & 63, s["b"] >> 6 & 63)): np.add.at(use, i, ((s["p"] >> 4 * l) & 15).sum(1) / 15)
    while q + 8 <= len(C[1]):
        t, n = struct.unpack_from("<II", C[1], q); m = C[1][q + 8:q + 8 + n]; q += 8 + n; e = m.index(b"\0", m.index(b"\0") + 1) + 1; _, a, b, k, _ = struct.unpack_from("<IffII", m, e)
        P.append((t, max(struct.unpack_from("<5f", m, e + 20 + 20 * i)[1] for i in range(k)) * (a + b) / 2, use[t], max(struct.unpack_from("<5f", m, e + 20 + 20 * i)[1] for i in range(k)) * b))
    P.sort(key=lambda p: -p[2]); top = P[0][2]
    short = [p[0] for p in P if p[1] < .8 and p[2] > top * .1][:4]; tall = [p[0] for p in P if .8 <= p[1] < 1.6 and p[2] > top * .02][:4]; rare = [p[0] for p in P if p[1] < 1.3 and top * .001 < p[2] <= top * .1][:8]
    low = [p[0] for p in P if p[3] <= .65 and p[2] > top * .001][:8]                          # never above the knee, for the range
    print("plants of the game: short", short, "tall", tall, "rare", rare, "low", low); return C[1], short, tall or short, rare or short, low or short


def grass_file(grass, earth, asphalt, road, n1, n2):
    """level.details: slots of 2 m, four kinds, thickness at the four corners of each."""
    hg = np.load(os.path.join(WORK, "h.npy")); sky = np.load(os.path.join(WORK, "sky.npy")); T = np.loadtxt(os.path.join(WORK, "keepout.txt"), ndmin=2)
    M = b""
    for i, (u, v, w, h, s0, s1) in enumerate(((0, 0, .42, .34, .8, 1.35), (.5, 0, .5, .62, .75, 1.3), (0, .5, .46, .66, .8, 1.35), (.5, .5, .36, .28, .7, 1.3))):
        V, I = [], []
        for a in (0, 1.05, 2.1):
            c, s = math.cos(a) * w / 2, math.sin(a) * w / 2; b = len(V)
            V += [(-c, 0, -s, u, v + .5), (c, 0, s, u + .5, v + .5), (c * 1.06, h, s * 1.06, u + .5, v + .002), (-c * 1.06, h, -s * 1.06, u, v + .002)]; I += [b, b + 1, b + 2, b, b + 2, b + 3]
        q = b"details\\blend\0build_details\0" + struct.pack("<IffII", 0, s0, s1, len(V), len(I)) + b"".join(struct.pack("<5f", *x) for x in V) + struct.pack("<%dH" % len(I), *I); M += struct.pack("<II", i, len(q)) + q
    kinds = ([0], [1], [2], [3]); cut = ([0], [0], [3], [3])
    if GAME: M, a, b, c, l = game_plants(GAME); kinds = (a, b, a[1:] + a[:1], c); cut = (l[:1], l[1:4], l[:2], l[3:] or l)
    pick = np.random.default_rng(21).integers(0, 1 << 16, (200, 400, 4)); count = struct.unpack_from("<I", M, 0)[0] * 0 + sum(1 for _ in walk_chunks(M))
    nx, nz = (X1 - X0) // 2, (Y1 - Y0) // 2; block = np.zeros((nz * 2 + 1, nx * 2 + 1), bool)                             # 1 m grid of places without grass
    for x0, y0, x1, y1 in T: block[max(0, int(y0 - Y0 - .3)):max(0, int(y1 - Y0 + 1.4)), max(0, int(x0 - X0 - .3)):max(0, int(x1 - X0 + 1.4))] = True
    at = lambda a, x, y: a[min(H - 1, max(0, int((Y1 - y) / py))), min(W - 1, max(0, int((x - X0) / px)))]
    out = bytearray()
    for j in range(nz):
        for i in range(nx):
            x, y = X0 + i * 2, Y0 + j * 2; hh = hg[j * 2:j * 2 + 3, i * 2:i * 2 + 3]; lo, hi = float(hh.min()), float(hh.max())
            yb = int((lo + 200) / .2) - 1; yh = min(255, int((hi - (yb * .2 - 200)) / .1) + 4); near = -200 < x < 1030 and abs(y) < 170; lane = 4 < x < 1010 and abs(y) < 82; al = [[0] * 4 for _ in range(4)]; any_ = False
            for k, (a, b) in enumerate(((.5, .5), (1.5, .5), (.5, 1.5), (1.5, 1.5))):
                X, Y = x + a, y + b
                if block[int(Y - Y0), int(X - X0)]: continue
                g = float(at(grass, X, Y)); e = float(at(earth, X, Y)); f = float(at(n2, X, Y)); q = float(at(n1, X, Y)); mown = 14 < X < 1010 and abs(Y) < 78 or X > -178 and X < -14 and abs(Y) < 114
                if g < .3: al[3][k] = int(4 * max(0, .5 + q)) if e > .4 and g > .08 else 0; any_ |= al[3][k] > 0; continue
                t = min(1, (g - .25) * 1.5); al[0][k] = int((13 if mown else 9) * t); al[1][k] = 0 if mown else int(12 * t * max(0, min(1, .55 + f * 2))); al[2][k] = int((2 if mown else 10) * t * max(0, min(1, .4 - f * 2 + q))); al[3][k] = int(6 * t * max(0, .4 + q)); any_ = True
                if lane: al[1][k] = int(6 * t * max(0, .5 + f)); al[2][k] = int(8 * t * max(0, min(1, .5 + q)))      # mown short: nothing between the shooter and the plates
            K = cut if lane else kinds; ids = [K[k][pick[j // 3 % 200, i // 3 % 400, k] % len(K[k])] for k in range(4)] if any_ else (63,) * 4; s = int(np.clip(float(sky[min(sky.shape[0] - 1, j), min(sky.shape[1] - 1, i)]) * 13, 2, 14))
            out += struct.pack("<II4H", yb & 4095 | yh << 12 | ids[0] << 20 | ids[1] << 26, ids[2] | ids[3] << 6 | 13 << 12 | s << 16, *[a[0] | a[1] << 4 | a[2] << 8 | a[3] << 12 for a in al])
    ck = lambda t, b: struct.pack("<II", t, len(b)) + b
    open(os.path.join(LEVEL, "level.details"), "wb").write(ck(1, M) + ck(2, bytes(out)) + ck(0, struct.pack("<2I2i2I", 3, count, -X0 // 2, -Y0 // 2, nx, nz)))
    print("grass slots", nx * nz)


if __name__ == "__main__":
    grass, asphalt, earth, mud, wear, road, n1, n2, n3 = paint()
    sky = np.load(os.path.join(WORK, "sky.npy")); S = np.asarray(Image.fromarray(np.flipud(sky).astype(np.float32)).resize((W, H), Image.BICUBIC))
    v = 50 + 16 * n3 + 12 * n2 + 7 * n1; col = np.dstack([v * (.98 * grass + 1.04 * asphalt + 1.10 * earth + .8 * mud), v * (1.06 * grass + 1.04 * asphalt + 1.0 * earth + .78 * mud), v * (.86 * grass + 1.04 * asphalt + .88 * earth + .76 * mud)])
    col *= (1 - .22 * wear)[..., None]; col *= (1 - .25 * np.exp(-((road + .4) / .5) ** 2))[..., None]
    lv = lambda f: os.path.join(LEVEL, "terrain", f)
    dds(lv("zm_camp.dds"), square(np.dstack([col, np.clip(S * 118, 14, 125)]))); [dds(f, np.dstack([np.zeros((256, 256, 3)), np.full((256, 256), 128)])) for f in (lv("zm_camp_lm.dds"), os.path.join(LEVEL, "zm_camp_lm.dds"))]
    dds(os.path.join(MOD, "textures", "terrain", "zm_camp_mask.dds"), 255 * square(np.dstack([grass, asphalt, earth, mud])))
    tx = lambda f: os.path.join(MOD, "textures", "terrain", f); thm(tx("zm_camp.thm"), "detail\\ground_grass_01", (X1 - X0) / 9, 0, 2048); thm(tx("zm_camp_mask.thm"), "", 1, 0, 2048, True)
    b = blades(); dds(os.path.join(LEVEL, "build_details.dds"), b); grass_file(grass, earth, asphalt, road, n1, n2)
    pv = np.dstack([grass * 70 + asphalt * 130 + earth * 120 + mud * 60, grass * 95 + asphalt * 130 + earth * 95 + mud * 46, grass * 45 + asphalt * 128 + earth * 62 + mud * 34])[150:1450, 380:1500] * np.clip(S[150:1450, 380:1500, None] * 1.1, .3, 1)
    p = Image.fromarray(pv.clip(0, 255).astype(np.uint8)); g = Image.new("RGB", (p.size[0] + 700, max(p.size[1], 700)), (120, 140, 170)); g.paste(p, (0, 0)); t = Image.fromarray(b.astype(np.uint8), "RGBA").resize((700, 700)); g.paste(t, (p.size[0], 0), t); g.save(os.path.join(WORK, "land.png"))

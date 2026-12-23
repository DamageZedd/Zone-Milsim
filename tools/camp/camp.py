"""Milsim Boot Camp: builds the level's geometry in Blender and exports it for the game.

blender -b --factory-startup -P tools/camp/camp.py -- <work folder> <folder of the exported level>
The work folder needs gamemtl.xr (game's own, unpacked). Metres; x = down range, y = the game's z, z = up.
Textures are the game's own, used by name; nothing of them is stored here. Needs the add-on io_scene_xray.
"""
import bpy, math, os, random, struct, sys
from collections import defaultdict
from mathutils import Vector as V, noise
from mathutils.bvhtree import BVHTree
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from signs import cell

WORK, OUT = [os.path.abspath(a) for a in sys.argv[sys.argv.index("--") + 1:][:2]]
random.seed(7)

# name: texture, game material, metres per picture, shader (default: solid, vertex light)
SOLID, CUT, GLASS, LAMP = "def_shaders\\def_vertex", "def_shaders\\def_aref_v", "def_shaders\\def_trans_v", "selflight"
MATS = {
    "grass": ("detail\\ground_grass_01", "grass", 9, SOLID), "dirt": ("detail\\ground_earth_04", "earth", 9, SOLID), "range": ("detail\\ground_grass_03", "grass", 9, SOLID),
    "pine": ("lfo\\lfo_trees\\pine\\trees_atp_pine", "bush", 1, CUT), "bark": ("lfo\\lfo_trees\\bark\\trees_atp_pine_bark", "tree_trunk", 1.5, SOLID), "bush": ("lfo\\lfo_trees\\bushes\\trees_bushes_01", "bush", 1, CUT),
    "gravel": ("detail\\detail_grnd_pebbles", "gravel", 2.6, SOLID), "asphalt": ("detail\\ground_asphalt_01", "asphalt", 7, SOLID),
    "pad": ("detail\\detail_grnd_plates", "concrete", 4, SOLID), "concrete": ("crete\\crete_beton_1", "concrete", 3, SOLID),
    "conc_wall": ("crete\\crete_beton_4", "concrete", 3, SOLID), "block": ("ston\\ston_bricks3", "bricks", 2, SOLID),
    "stucco": ("wall\\wall_stucco_05", "concrete", 3, SOLID), "steel": ("mtl\\mtl_balka_ch_01", "metal", 1.5, SOLID),
    "corr": ("mtl\\mtl_gofra_1_color", "metal_pipe", 2, SOLID), "corr2": ("mtl\\mtl_angar_a", "metal_pipe", 3, SOLID),
    "roof": ("roof\\roof_metal_01", "metal_pipe", 3, SOLID), "cont": ("mtl\\mtl_big_containers_a", "metal", 6, SOLID),
    "ply": ("wood\\wood_chipboard1", "wood", 2.4, SOLID), "board": ("wood\\wood_plank2", "wood", 1.5, SOLID),
    "sand": ("prop\\prop_bag", "earth", .9, SOLID), "hesco": ("prop\\prop_brezent", "earth", 1.4, SOLID),
    "canvas": ("prop\\prop_brezent", "cloth", 2, SOLID), "door": ("door\\door_metal_01", "metal", 2.2, SOLID),
    "fence": ("mtl\\mtl_fence2", "setka_rabica", 2, CUT), "wire": ("prop\\prop_barbwire2", "setka_rabica", 2, CUT),
    "glass": ("glas\\glas_dirt", "glass", 2, GLASS), "lamp": ("prop\\prop_lampa_galogen", "metal", 1, LAMP),
    "sign": ("zm\\zm_camp_signs", "metal", 1, SOLID), "rubber": ("mtl\\mtl_bochka_02", "wood", 1, SOLID), "drum": ("mtl\\mtl_barrel_01", "metal", 1, SOLID), "line": ("wood\\wood_white_painted_01", "asphalt", 3, SOLID),
    "white": ("wood\\wood_white_painted_01", "wood", 2, SOLID), "red": ("wall\\wall_red_01", "wood", 2, SOLID),
}
FACES = []                                           # (corners, material, uv or None, solid for walking)
BLOCKED = []                                         # x0, z0, x1, z1 on the ground: no walk map there


def quad(a, b, c, d, m, uv=None, solid=True): FACES.append(([V(q) for q in (a, b, c, d)], m, uv, solid))


def slab(a, b, c, d, m, step=3.0, solid=True):
    """A flat piece cut into parts of at most step metres, so that light can vary over it."""
    a, b, c, d = map(V, (a, b, c, d))
    n, k = max(1, math.ceil((b - a).length / step)), max(1, math.ceil((d - a).length / step))
    at = lambda i, j: a.lerp(b, i / n).lerp(d.lerp(c, i / n), j / k)
    for i in range(n):
        for j in range(k): quad(at(i, j), at(i + 1, j), at(i + 1, j + 1), at(i, j + 1), m, None, solid)


def box(x, y, z, w, d, h, m, turn=0, top=None, block=True, step=3.0, bottom=False):
    """Centre of the foot, width along x, depth along y, height."""
    c, s = math.cos(turn), math.sin(turn)
    P = [V((x + a * w / 2 * c - b * d / 2 * s, y + a * w / 2 * s + b * d / 2 * c, z + t * h)) for t in (0, 1) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    for i in range(4):
        j = (i + 1) % 4
        slab(P[i], P[j], P[j + 4], P[i + 4], m, step)
    slab(*P[4:], top or m, step)
    if bottom or z > .3: slab(P[3], P[2], P[1], P[0], m, step)
    if block and z < 1.5 and h + z > .4:
        r = max(abs(w * c) + abs(d * s), 0) / 2, max(abs(w * s) + abs(d * c), 0) / 2
        BLOCKED.append((x - r[0], y - r[1], x + r[0], y + r[1]))


def beam(a, b, t, m):
    a, b = V(a), V(b)
    f = (b - a).normalized()
    s = f.cross(V((0, 0, 1)) if abs(f.z) < .9 else V((1, 0, 0))).normalized() * t / 2
    u = s.cross(f).normalized() * t / 2
    P = [q + i * s + j * u for q in (a, b) for i, j in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    for i in range(4):
        j = (i + 1) % 4
        quad(P[j], P[i], P[i + 4], P[j + 4], m)
    quad(*P[:4], m); quad(P[7], P[6], P[5], P[4], m)


def wall(x0, y0, x1, y1, h, t, m, holes=(), z=0):
    """Wall with openings: (from, width, sill, head) along its length."""
    a, b = V((x0, y0, 0)), V((x1, y1, 0))
    L, turn = (b - a).length, math.atan2(y1 - y0, x1 - x0)
    def part(p, q, lo, hi):
        if q - p < .01 or hi - lo < .01: return
        c = a.lerp(b, (p + q) / 2 / L)
        box(c.x, c.y, z + lo, q - p, t, hi - lo, m, turn, block=lo < 1 and z < 1)
    p = 0
    for s, w, lo, hi in sorted(holes) if m in ("stucco", "block", "conc_wall") and t > .2 else ():
        g = lambda o, l, zz, hh, th, mm, wide=.0: (lambda c: box(c.x, c.y, z + zz, l, t + wide, hh, mm, turn, block=False))(a.lerp(b, o / L))
        for o in (s + .04, s + w - .04): g(o, .08, lo, hi - lo, .1, "board", .04)
        g(s + w / 2, w, hi - .08, .08, .1, "board", .04); g(s + w / 2, w + .3, hi, .2, .1, "concrete", .06)
        if lo > .3: g(s + w / 2, w + .2, lo - .07, .07, .1, "concrete", .16); g(s + w / 2, .05, lo, hi - lo, .1, "board", -.2); g(s + w / 2, w, (lo + hi) / 2, .05, .1, "board", -.2)
    for s, w, lo, hi in sorted(holes):
        part(p, s, 0, h); part(s, s + w, 0, lo); part(s, s + w, hi, h); p = s + w
    part(p, L, 0, h)


def sign(c, across, up, name):
    """A board seen from the side that across x up points to; c = its middle."""
    c, a, u = V(c), V(across) / 2, V(up) / 2
    u0, v0, u1, v1 = cell(name)
    quad(c - a - u, c + a - u, c + a + u, c - a + u, "sign", [(u0, v0), (u1, v0), (u1, v1), (u0, v1)])


def tube(x, y, z, r, h, m, n=12, uv=1.0):
    for i in range(n):
        a, b = 6.2832 * i / n, 6.2832 * (i + 1) / n
        p, q = V((x + r * math.cos(a), y + r * math.sin(a), z)), V((x + r * math.cos(b), y + r * math.sin(b), z)); up = V((0, 0, h))
        quad(p, q, q + up, p + up, m, [(i / n * uv, 0), ((i + 1) / n * uv, 0), ((i + 1) / n * uv, .5), (i / n * uv, .5)])
        c = V((x, y, z + h)); quad(p + up, q + up, c, c, m, [(.5 + .4 * math.cos(a), .75 + .2 * math.sin(a)), (.5 + .4 * math.cos(b), .75 + .2 * math.sin(b)), (.5, .75), (.5, .75)], False)


def tyres(x, y, layers=6):
    for k in range(layers):
        X, Y, z = x + random.uniform(-.04, .04), y + random.uniform(-.04, .04), k * .2
        n = 10
        for (r0, z0), (r1, z1) in zip(((.2, .16), (.33, .2), (.36, .1), (.33, 0)), ((.33, .2), (.36, .1), (.33, 0), (.2, .03))):
            for i in range(n):
                a, b = 6.2832 * i / n, 6.2832 * (i + 1) / n
                q = lambda t, r, h: V((X + r * math.cos(t), Y + r * math.sin(t), z + h))
                quad(q(a, r1, z1), q(b, r1, z1), q(b, r0, z0), q(a, r0, z0), "rubber", None, k in (0, layers - 1))
    BLOCKED.append((x - .36, y - .36, x + .36, y + .36))


def jersey(x0, y0, x1, y1):
    L = math.hypot(x1 - x0, y1 - y0); f = V((x1 - x0, y1 - y0, 0)) / L; s = V((-f.y, f.x, 0)); n = max(1, round(L / 3.05))
    pr = [(-.3, 0), (-.3, .08), (-.17, .32), (-.09, .81), (.09, .81), (.17, .32), (.3, .08), (.3, 0)]
    for i in range(n):
        a, b = V((x0, y0, 0)) + f * (i * L / n + .02), V((x0, y0, 0)) + f * ((i + 1) * L / n - .02)
        for (u, z), (v, w) in zip(pr, pr[1:]): quad(b + s * u + V((0, 0, z)), a + s * u + V((0, 0, z)), a + s * v + V((0, 0, w)), b + s * v + V((0, 0, w)), "concrete")
        for e, k in ((a, 1), (b, -1)):
            for (u, z), (v, w) in zip(pr[:3], pr[1:4]): q = [e + s * u + V((0, 0, z)), e - s * u + V((0, 0, z)), e - s * v + V((0, 0, w)), e + s * v + V((0, 0, w))]; quad(*(q[::k]), "concrete", None, False)
    BLOCKED.append((min(x0, x1) - .4, min(y0, y1) - .4, max(x0, x1) + .4, max(y0, y1) + .4))


def concertina(x0, y0, x1, y1, r=.45, z=0):
    L = math.hypot(x1 - x0, y1 - y0); f = V((x1 - x0, y1 - y0, 0)) / L; s = V((-f.y, f.x, 0)); n = int(L * 9); q = []
    for i in range(n + 1): t = i / n; a = t * L * 7.5; q.append(V((x0, y0, z + r)) + f * t * L + s * r * math.cos(a) + V((0, 0, r * math.sin(a))))
    for a, b in zip(q, q[1:]): d = (b - a).cross(f).normalized() * .012 if (b - a).cross(f).length > .001 else s * .012; quad(a - d, b - d, b + d, a + d, "steel", None, False); quad(a + d, b + d, b - d, a - d, "steel", None, False)


def pallet(x, y, turn=0, load=None):
    c, s = math.cos(turn), math.sin(turn); at = lambda a, b: (x + a * c - b * s, y + a * s + b * c)
    for a in (-.5, 0, .5): box(*at(a, 0), 0, .1, 1.2, .1, "board", turn, block=a == 0)
    for b in (-.5, -.25, 0, .25, .5): box(*at(0, b), .1, 1.2, .14, .025, "board", turn, block=False)
    for i in range(load or 0): box(*at(random.uniform(-.06, .06), random.uniform(-.06, .06)), .13 + i * .42, 1.05, 1.0, .4, "ply", turn + random.uniform(-.08, .08), block=False)


def cable(a, b, sag=1.0):
    a, b = V(a), V(b); q = [a.lerp(b, i / 10) - V((0, 0, sag * 4 * (i / 10) * (1 - i / 10))) for i in range(11)]
    for p, w in zip(q, q[1:]): beam(p, w, .03, "rubber")


# ------------------------------------------------------------------ ground

def height(x, y):
    """Flat camp and range, hills round them, a high backstop behind 1000 m."""
    ox = max(-190 - x, 0, x - 1015)
    oy = max(abs(y) - (95 if x > 0 else 150), 0)
    o = math.hypot(ox, oy)
    if o <= 0: return 0.0
    n = noise.noise(V((x / 90, y / 90, 0))) * 5 + noise.noise(V((x / 28, y / 28, 3))) * 1.3
    rise = 26 * (1 - math.exp(-o / 95))
    if x > 1015 and abs(y) < 130: rise = max(rise, min(ox * .62, 24))
    return max(0, rise + n * min(1, o / 40))


def ground():
    X = [-420 + 10 * i for i in range(171)]
    Y = [-330 + 10 * i for i in range(67)]
    for x in X[:-1]:
        for y in Y[:-1]:
            c = V((x + 5, y + 5, 0))
            m = "gravel" if -170 < c.x < -4 and abs(c.y) < 120 else "dirt" if 0 < c.x < 1015 and (abs(c.y + 50) < 14 and c.x < 100 or abs(c.y) < 10 and c.x < 300 or abs(c.y - 50) < 12) or -4 <= c.x < 12 and abs(c.y) < 80 else "range" if 0 < c.x < 1015 and abs(c.y) < 95 else "grass"
            quad(*[(a, b, height(a, b)) for a, b in ((x, y), (x + 10, y), (x + 10, y + 10), (x, y + 10))], m)


def strip(x0, y0, x1, y1, m, z=.03):
    slab((x0, y0, z), (x1, y0, z), (x1, y1, z), (x0, y1, z), m, 6)


def berm(x, y0, y1, h=2.2, w=7):
    n = int((y1 - y0) / 5)
    pr = lambda y: [(-w / 2, 0), (-w * .16, h), (w * .16, h), (w / 2, 0)]
    for i in range(n):
        a, b = y0 + i * (y1 - y0) / n, y0 + (i + 1) * (y1 - y0) / n
        j = lambda y, k: V((x + pr(y)[k][0] + noise.noise(V((x, y / 6, k))) * .5, y, pr(y)[k][1] * (1 + noise.noise(V((x, y / 9, 7))) * .15)))
        for k in range(3): quad(j(b, k), j(a, k), j(a, k + 1), j(b, k + 1), "dirt" if k != 1 else "grass")
    BLOCKED.append((x - w / 2, y0, x + w / 2, y1))


def pine(x, y, tall, cards):
    """Trunk and whorls of branch cards, wide at the bottom of the crown, narrow at the top."""
    z, n = height(x, y) - .2, 6
    a0, lean = random.uniform(0, 6.28), V((random.uniform(-.03, .03), random.uniform(-.03, .03), 1))
    at = lambda h: V((x, y, z)) + lean * h
    rad = lambda h: .24 * tall / 15 * (1 - h / tall * .85)
    for i in range(n):
        a, b = 6.2832 * i / n, 6.2832 * (i + 1) / n
        for h0, h1 in ((0, tall * .5), (tall * .5, tall * .97)):
            q = lambda t, h: at(h) + V((math.cos(t), math.sin(t), 0)) * rad(h)
            quad(q(a, h0), q(b, h0), q(b, h1), q(a, h1), "bark", [(i / 3, h0 / 2 % 4), ((i + 1) / 3, h0 / 2 % 4), ((i + 1) / 3, h0 / 2 % 4 + (h1 - h0) / 2), (i / 3, h0 / 2 % 4 + (h1 - h0) / 2)], x < 1015)
    for i in range(cards):
        t = (i + .5) / cards
        h, l = tall * (.34 + .62 * t), tall * (.30 - .17 * t) * random.uniform(.85, 1.15)
        a = a0 + i * 2.4 + random.uniform(-.3, .3); e = random.uniform(-.05, .35) + t * .7
        d = V((math.cos(a) * math.cos(e), math.sin(a) * math.cos(e), math.sin(e))); s = V((-math.sin(a), math.cos(a), random.uniform(-.5, .5))).normalized() * l * .5
        b = at(h) - d * l * .04; card(b, d * l, s, "pine")
    b = at(tall * .82); card(b, V((0, 0, tall * .22)), V((math.cos(a0), math.sin(a0), 0)) * tall * .09, "pine"); card(b, V((0, 0, tall * .22)), V((-math.sin(a0), math.cos(a0), 0)) * tall * .09, "pine")


def card(b, d, s, m):
    q, uv = [b - s, b + s, b + s + d, b - s + d], [(0, 0), (1, 0), (1, 1), (0, 1)]
    quad(*q, m, uv, False); quad(*q[::-1], m, uv[::-1], False)


def forest():
    n = 0
    while n < 1100:
        x, y = random.uniform(-400, 1270), random.uniform(-320, 320)
        h = height(x, y); near = max(-190 - x, abs(y) - (100 if x > 0 else 152), x - 1040)
        if near < 6 or noise.noise(V((x / 70, y / 70, 9))) < -.18 or random.random() > (1.15 - near / 260): continue
        n += 1
        pine(x, y, random.uniform(11, 19), 22 if near < 60 else 13)
    for _ in range(420):
        x, y = random.uniform(-250, 1040), random.choice((-1, 1)) * random.uniform(97, 170)
        if x < 0 and abs(y) < 150: continue
        k, a = random.uniform(1.2, 2.6), random.uniform(0, 3)
        for i in range(4): t = a + i * .8; card(V((x, y, height(x, y) - .1)), V((math.cos(t) * .3, math.sin(t) * .3, .95)) * k, V((-math.sin(t), math.cos(t), 0)) * k * .6, "bush")


# ------------------------------------------------------------------ parts of the camp

def firing_line():
    slab((-14, -72, .16), (4, -72, .16), (4, 72, .16), (-14, 72, .16), "pad", 4)
    for a, b in (((4, -72), (4, 72)), ((-14, 72), (-14, -72))): slab((*a, 0), (*b, 0), (*b, .16), (*a, .16), "concrete", 4)
    for i in range(13):                              # steel frames each 12 m, 4.4 m clear in front
        y = -72 + 12 * i
        for x, h in ((-12.5, 3.4), (2.5, 4.4)): box(x, y, .16, .22, .22, h - .16, "steel")
        beam((-13.5, y, 3.35), (4.5, y, 4.55), .26, "steel")
    for x, z in ((-12.8, 3.45), (-7, 3.84), (-1.5, 4.2), (4, 4.58)): beam((x, -73, z), (x, 73, z), .16, "steel")
    slab((-14, -73.5, 3.5), (5, -73.5, 4.75), (5, 73.5, 4.75), (-14, 73.5, 3.5), "roof", 3)
    slab((-14, 73.5, 3.46), (5, 73.5, 4.71), (5, -73.5, 4.71), (-14, -73.5, 3.46), "corr", 3)
    for i in range(24):                              # lanes: divider, bench, number board
        y = -69 + 6 * i
        box(-1.2, y, .16, 1.8, 1.0, .06, "ply", block=False); box(-1.2, y, .85, 1.7, .8, .06, "board")
        for a in (-.7, .7):
            for b in (-.3, .3): box(-1.2 + a, y + b, .16, .08, .08, .7, "board", block=False)
        box(4.9, y, 4.15, .05, .9, .6, "white", block=False); sign((4.86, y, 4.45), (0, -.86, 0), (0, 0, .56), str(i + 1))
        if i % 4 == 3: wall(-6, y + 3, 2.2, y + 3, 2.0, .12, "ply", z=.16)
    for y in (-30, 30): tower(-20, y)


def tower(x, y):
    for a in (-1.4, 1.4):
        for b in (-1.4, 1.4): box(x + a, y + b, 0, .2, .2, 8.2, "steel")
        beam((x + a, y - 1.4, .3), (x + a, y + 1.4, 4.8), .08, "steel"); beam((x + a, y + 1.4, .3), (x + a, y - 1.4, 4.8), .08, "steel")
    box(x, y, 5, 3.8, 3.8, .14, "steel", bottom=True)
    for q in ((-1.8, -1.8, 1.8, -1.8), (1.8, -1.8, 1.8, 1.8), (1.8, 1.8, -1.8, 1.8), (-1.8, 1.8, -1.8, -1.8)):
        wall(x + q[0], y + q[1], x + q[2], y + q[3], 1.1, .08, "corr", z=5.14)
    box(x, y, 8.2, 4.6, 4.6, .16, "roof", bottom=True)
    for i in range(18): beam((x - 1.4 - .0, y - 2.0, .3 * i + .2), (x - .8, y - 2.0, .3 * i + .2), .04, "steel")
    for a in (-1.4, -.8): beam((x + a, y - 2.0, 0), (x + a, y - 2.0, 6), .06, "steel")


# sector: y from, y to, distances, frames in a row. Only the last row has a high berm; the others a lip of 0.45 m in
# front of the frames, so that every target is in sight from the line (checked by ray in the game).
SECTORS = ((-72, -27, (25, 50, 100), 7), (-22, 22, (100, 200, 300), 6), (27, 74, (400, 500, 600, 700, 800, 900, 1000), 4))


def targets():
    for y0, y1, D, n in SECTORS:
        for k, d in enumerate(D):
            last = d == D[-1] and d < 1000
            if last: berm(d + 6, y0 - 3, y1 + 3, 4.2, 12)
            if d >= 100: berm(d - 2.2, y0, y1, .45, 2.6)
            step = (y1 - y0 - 6) / (n - 1 + (len(D) - 1) / len(D))
            for i in range(n):                       # rows are set off sideways: none stands behind another
                y = y0 + 3 + (i + k / len(D)) * step; h = .75 + d / 2500
                for q in (-.35, .35): box(d, y + q, 0, .06, .06, h + 1.15, "board", block=False)
                box(d, y, h, .03, .62, 1.05, "ply", block=False)
            y, k = y1 + 1.5 if d < 400 else y1 + 2.5, 1 + d / 500
            for q in (-.6, .6): box(d, y + q * k, 0, .12 * k, .12 * k, 2.2 * k, "board", block=False)
            box(d - .05, y, 1.0 * k, .06, 1.8 * k, 1.2 * k, "white", block=False); sign((d - .1, y, 1.6 * k), (0, -1.74 * k, 0), (0, 0, 1.14 * k), str(d))
    for y in (-24.5, 24.5):                          # low banks between the sectors
        for x in range(14, 320, 6):
            q = lambda k, X: V((X, y + (-1.8, -.5, .5, 1.8)[k], (0, 1.1, 1.1, 0)[k] * (1 + noise.noise(V((X / 9, k, y))) * .2)))
            for k in range(3): quad(q(k, x), q(k, x + 6), q(k + 1, x + 6), q(k + 1, x), "range")
        BLOCKED.append((14, y - 1.8, 320, y + 1.8))
    for d in (200, 500, 800):                        # wind flags
        for s in (-1, 1): box(d, s * 78, 0, .12, .12, 7, "steel"); quad((d, s * 78, 5.9), (d, s * 78 + 1.8, 5.7), (d, s * 78 + 1.8, 6.6), (d, s * 78, 6.9), "red", solid=False)
    for s in (-1, 1):                                # side berms along the first 300 m
        for x in range(20, 300, 12): BLOCKED.append((x, s * 86 - 4, x + 12, s * 86 + 4))
        for x in range(20, 300, 6):
            y = lambda k, q: V((q, s * (82 + k * 3) , (0, 3, 3, 0)[k] * (1 + noise.noise(V((q / 9, k, s))) * .15)))
            for k in range(3): quad(*([y(k, x), y(k, x + 6), y(k + 1, x + 6), y(k + 1, x)][::s]), "grass")


def hut(x, y, L=24, r=4.6):
    """Arched steel hut (K-span), door end towards +x."""
    n = 12
    P = lambda i, q: V((q, y - r * math.cos(math.pi * i / n), r * .92 * math.sin(math.pi * i / n) + .15))
    for i in range(n):
        for k in range(int(L / 3)):
            a, b = x - L / 2 + 3 * k, x - L / 2 + 3 * k + 3
            quad(P(i + 1, a), P(i + 1, b), P(i, b), P(i, a), "corr2"); 
            quad(P(i, a + .01) * 1.0, P(i, b), P(i + 1, b), P(i + 1, a), "corr")
    for q, f in ((x - L / 2 + .1, -1), (x + L / 2 - .1, 1)):
        for i in range(n):
            a, b = P(i, q), P(i + 1, q)
            y0, y1 = a.y, b.y
            lo = 2.35 if f > 0 and abs((y0 + y1) / 2 - y) < 1.25 else .15
            if max(a.z, b.z) <= lo: continue
            for g in ((1,), (-1,)):
                c = [V((q, y0, lo)), V((q, y1, lo)), V((q, y1, max(lo, b.z))), V((q, y0, max(lo, a.z)))]
                quad(*(c if g[0] * f > 0 else c[::-1]), "corr2")
    slab((x - L / 2 - .6, y - r - .4, .15), (x + L / 2 + 1.6, y - r - .4, .15), (x + L / 2 + 1.6, y + r + .4, .15), (x - L / 2 - .6, y + r + .4, .15), "pad", 3)
    for a, b in (((x - L / 2 - .6, y - r - .4), (x + L / 2 + 1.6, y - r - .4)), ((x + L / 2 + 1.6, y - r - .4), (x + L / 2 + 1.6, y + r + .4)), ((x + L / 2 + 1.6, y + r + .4), (x - L / 2 - .6, y + r + .4)), ((x - L / 2 - .6, y + r + .4), (x - L / 2 - .6, y - r - .4))):
        slab((*a, 0), (*b, 0), (*b, .15), (*a, .15), "concrete", 4)
    for s in (-1, 1): BLOCKED.append((x - L / 2, y + s * r - .5, x + L / 2, y + s * r + .5))
    BLOCKED.append((x - L / 2 - .3, y - r, x - L / 2 + .3, y + r))
    for k in range(4):                               # bunks
        for s in (-1, 1):
            q = x - L / 2 + 3 + k * 5
            for z in (.5, 1.45): box(q, y + s * 2.9, z, 2, .9, .12, "canvas", block=z < 1)
            for a in (-1, 1):
                for b in (-.42, .42): box(q + a, y + s * 2.9 + b, .15, .05, .05, 1.75, "steel", block=False)


def house(x, y, w, d, floors, m, doors="s"):
    t = .3
    for f in range(floors):
        z = f * 3.1
        def holes(L, door):
            o = [(q, 1.2, .95, 2.2) for q in [L * (i + .5) / max(1, int(L // 3)) - .6 for i in range(max(1, int(L // 3)))]]
            if door and f == 0: o[len(o) // 2] = (o[len(o) // 2][0], 1.2, 0, 2.2)
            return o
        X, Y = w / 2, d / 2
        wall(x - X, y - Y, x + X, y - Y, 3.0, t, m, holes(w, True), z); wall(x + X, y + Y, x - X, y + Y, 3.0, t, m, holes(w, f == 0 and doors == "sn"), z)
        wall(x + X, y - Y, x + X, y + Y, 3.0, t, m, holes(d, False), z); wall(x - X, y + Y, x - X, y - Y, 3.0, t, m, holes(d, True), z)
        wall(x, y - Y, x, y + Y, 3.0, .16, "conc_wall", [(d * .3, 1.1, 0, 2.2)], z)
        box(x, y, z + 3.0, w + .3, d + .3, .14, "concrete", bottom=True)
    z = floors * 3.1 + .04
    for q in ((-w / 2, -d / 2, w / 2, -d / 2), (w / 2, -d / 2, w / 2, d / 2), (w / 2, d / 2, -w / 2, d / 2), (-w / 2, d / 2, -w / 2, -d / 2)): wall(x + q[0], y + q[1], x + q[2], y + q[3], .55, .22, m, z=z); wall(x + q[0], y + q[1], x + q[2], y + q[3], .08, .34, "concrete", z=z + .55)
    slab((x - w / 2, y - d / 2, z + .03), (x + w / 2, y - d / 2, z + .03), (x + w / 2, y + d / 2, z + .03), (x - w / 2, y + d / 2, z + .03), "asphalt")
    for a in (-1, 1): beam((x + a * (w / 2 + .1), y - d / 2 - .24, .1), (x + a * (w / 2 + .1), y - d / 2 - .24, z + .3), .1, "steel")


def kill_house(x, y):
    """Roofless, plywood and tyres in the real thing; a gallery above for the instructor."""
    slab((x - 16, y - 12, .1), (x + 16, y - 12, .1), (x + 16, y + 12, .1), (x - 16, y + 12, .1), "pad", 3)
    W = lambda a, b, c, d, *h: wall(x + a, y + b, x + c, y + d, 2.6, .2, "ply", h, .1)
    W(-14, -10, 14, -10, (2, 1.2, 0, 2.1), (18, 1.4, .9, 1.9)); W(14, -10, 14, 10, (13, 1.2, 0, 2.1)); W(14, 10, -14, 10, (6, 1.2, 0, 2.1), (16, 1.4, .9, 1.9)); W(-14, 10, -14, -10, (8, 1.4, .9, 1.9))
    W(-14, -2, 14, -2, (3, 1, 0, 2.1), (12, 1, 0, 2.1), (22, 1, 0, 2.1)); W(-14, 1.6, 14, 1.6, (6, 1, 0, 2.1), (15, 1, 0, 2.1), (24, 1, 0, 2.1))
    W(-6, -10, -6, -2, (5, 1, 0, 2.1)); W(4, -10, 4, -2, (2, 1, 0, 2.1)); W(-3, 1.6, -3, 10); W(6, 1.6, 6, 10, (5, 1, 0, 2.1))
    for q in (-14.6, 0, 14.6):
        for s in (-11, 11): box(x + q, y + s, 0, .16, .16, 4.3, "steel")
    box(x, y, 3.3, 30, 1.3, .08, "steel", bottom=True)
    for s in (-.65, .65): beam((x - 15, y + s, 4.35), (x + 15, y + s, 4.35), .05, "steel"); [beam((x - 15 + 3 * i, y + s, 3.35), (x - 15 + 3 * i, y + s, 4.35), .05, "steel") for i in range(11)]
    for q in (-14.6, 0, 14.6): beam((x + q, y - 11, 3.25), (x + q, y + 11, 3.25), .16, "steel")


def tent(x, y, w=8, d=14, m="canvas"):
    for s in (-1, 1):
        for k in range(int(d / 2)):
            a, b = y - d / 2 + 2 * k, y - d / 2 + 2 * k + 2
            q = [V((x + s * w / 2, a, 1.7)), V((x + s * w / 2, b, 1.7)), V((x, b, 3.4)), V((x, a, 3.4))]
            for r in (q, q[::-1]): quad(*r, m)
            q = [V((x + s * w / 2, a, 0)), V((x + s * w / 2, b, 0)), V((x + s * w / 2, b, 1.7)), V((x + s * w / 2, a, 1.7))]
            for r in (q, q[::-1]): quad(*r, m)
        BLOCKED.append((x + s * w / 2 - .2, y - d / 2, x + s * w / 2 + .2, y + d / 2))
    for k in range(4):
        q = y - d / 2 + k * d / 3
        for a, h in ((-w / 2, 1.7), (0, 3.35), (w / 2, 1.7)):
            if a or k in (0, 3): box(x + a, q, 0, .08, .08, h, "steel", block=False)
        beam((x - w / 2, q, 1.68), (x, q, 3.36), .06, "steel"); beam((x + w / 2, q, 1.68), (x, q, 3.36), .06, "steel")
    beam((x, y - d / 2, 3.36), (x, y + d / 2, 3.36), .07, "steel")
    for k in range(3):
        for s in (-1, 1): box(x + s * 2.4, y - 4 + 4 * k, .45, .8, 2, .1, "white"); [box(x + s * 2.4 + a, y - 4 + 4 * k + b, 0, .05, .05, .45, "steel", block=False) for a in (-.35, .35) for b in (-.9, .9)]


def hesco(x0, y0, x1, y1, h=1.4, rows=1):
    n = max(1, round(math.hypot(x1 - x0, y1 - y0) / 1.12))
    for r in range(rows):
        for i in range(n):
            t = (i + .5) / n
            box(x0 + (x1 - x0) * t, y0 + (y1 - y0) * t, r * h, 1.06, 1.06, h + random.uniform(-.05, .05), "hesco", random.uniform(-.03, .03), "dirt")


def sandbags(x0, y0, x1, y1, layers=5):
    L, turn = math.hypot(x1 - x0, y1 - y0), math.atan2(y1 - y0, x1 - x0)
    n = int(L / .55)
    for k in range(layers):
        for i in range(n - k % 2):
            t = (i + .5 + .5 * (k % 2)) / n
            box(x0 + (x1 - x0) * t, y0 + (y1 - y0) * t, k * .17, .54, .34, .18, "sand", turn + random.uniform(-.06, .06), block=k == 0)


def fence(pts, h=2.6):
    for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
        L = math.hypot(x1 - x0, y1 - y0)
        n = max(1, round(L / 3))
        at = lambda i, z: V((x0 + (x1 - x0) * i / n, y0 + (y1 - y0) * i / n, z))
        for i in range(n + 1):
            p = at(i, 0)
            beam(p, p + V((0, 0, h + .1)), .07, "steel"); beam(p + V((0, 0, h)), p + V((-.3, 0, h + .45)), .04, "steel")
        for i in range(n):
            q = [at(i, .03), at(i + 1, .03), at(i + 1, h), at(i, h)]
            uv = [(3 * i / 2 % 8, 0), (3 * i / 2 % 8 + 1.5, 0), (3 * i / 2 % 8 + 1.5, h / 2), (3 * i / 2 % 8, h / 2)]
            quad(*q, "fence", uv); quad(*q[::-1], "fence", uv[::-1])
            q = [at(i, h), at(i + 1, h), at(i + 1, h + .5), at(i, h + .5)]
            uv = [(0, .3), (1.5, .3), (1.5, .8), (0, .8)]
            quad(*q, "wire", uv, False); quad(*q[::-1], "wire", uv[::-1], False)
        BLOCKED.append((min(x0, x1) - .3, min(y0, y1) - .3, max(x0, x1) + .3, max(y0, y1) + .3))


def container(x, y, turn=0, z=0): box(x, y, z + .1, 6.06, 2.44, 2.5, "cont", turn, block=z < 1)


def mast(x, y, h=11):
    box(x, y, 0, .5, .5, .5, "concrete"); beam((x, y, .4), (x, y, h), .16, "steel")
    beam((x - .9, y, h), (x + .9, y, h), .1, "steel")
    for q in (-.7, 0, .7): box(x + q, y, h - .28, .45, .3, .28, "lamp", block=False, bottom=True)


def board(x, y, turn=0, w=2.6, name=None):
    c, s = math.cos(turn), math.sin(turn)
    for q in (-w / 2 + .1, w / 2 - .1): box(x + q * c, y + q * s, 0, .1, .1, 2.35, "board", turn, block=False)
    if name:
        for k in (-1, 1): sign((x + s * k * .04, y - c * k * .04, 1.95), (c * k * (w - .1), s * k * (w - .1), 0), (0, 0, .5), name)
    box(x, y, .95, w, .06, 1.35, "ply", turn); box(x, y, 2.3, w + .4, .5, .06, "roof", turn, block=False, bottom=True)


def camp():
    ground(); forest(); firing_line(); targets()
    # roads and the square
    strip(-190, -5, -14, 5, "asphalt"); strip(-60, 5, -50, 110, "asphalt"); strip(-60, -110, -50, -5, "asphalt"); strip(-120, 14, -72, 56, "asphalt", .04)
    # 1 barracks and square with the flag
    for i in range(3): hut(-146, 18 + 15 * i)
    box(-76, 35, 0, 1.6, 1.6, .4, "concrete"); beam((-76, 35, .3), (-76, 35, 12), .14, "steel"); quad((-76, 35, 10.1), (-76, 37.6, 9.9), (-76, 37.6, 11.4), (-76, 35, 11.7), "red", solid=False)
    # 2 scopes bench under a small roof, 4 devices, 5 spotters behind the line
    for y, n in ((-52, "4 SPOTTER"), (-18, "2 FIRING RANGE"), (18, "1 SCOPES"), (52, "3 DEVICES")): board(-17.5, y, math.pi / 2, name=n)
    for x, y, t, n in ((-126, 12, 0, "BARRACKS"), (-88, -45, math.pi / 2, "6 SQUAD LANE"), (-101, -84, math.pi / 2, "7 KILL HOUSE"), (-46.5, -35, math.pi / 2, "8 AID POST"), (-17.5, -64, math.pi / 2, "5 MOVING TARGETS"), (-17.5, 5, math.pi / 2, "EYES AND EARS")): board(x, y, t, name=n)
    for s in (-1, 1): box(-184, s * 6.6, 0, .35, .35, 5.6, "steel")
    beam((-184, -6.6, 5.4), (-184, 6.6, 5.4), .3, "steel"); box(-184, 0, 4.0, .14, 8, 1.3, "ply", bottom=True); sign((-184.09, 0, 4.65), (0, -7.8, 0), (0, 0, 1.2), "MILSIM BOOT CAMP"); sign((-183.91, 0, 4.65), (0, 7.8, 0), (0, 0, 1.2), "MILSIM BOOT CAMP")
    # 7 city block
    for i, (x, y, w, d, f, m) in enumerate(((-140, -30, 12, 9, 2, "stucco"), (-122, -32, 10, 12, 1, "block"), (-104, -29, 12, 9, 2, "conc_wall"), (-140, -58, 11, 10, 1, "block"), (-120, -60, 13, 9, 3, "stucco"), (-100, -58, 10, 12, 1, "conc_wall"))): house(x, y, w, d, f, m)
    strip(-150, -49, -92, -41, "asphalt"); container(-112, -45, .2); container(-131, -46, 1.4); sandbags(-126, -41.5, -121, -41.5); sandbags(-107, -48, -103, -48)
    # 8 kill house, 9 aid post
    kill_house(-120, -92); tent(-36, -26); tent(-36, -44); hesco(-43, -54, -29, -54); hesco(-43, -54, -43, -16)
    # stores, gate, outer line
    for i in range(4): container(-90 + 7 * i, 92)
    container(-86.5, 92, 0, 2.6); container(-79.5, 92, 0, 2.6)
    hesco(-176, 6, -166, 6, rows=2); hesco(-176, -6, -166, -6, rows=2); box(-168, 10, 0, 3, 3, 2.7, "ply", top="roof")
    beam((-172, -4.6, 1.1), (-172, 5, 1.1), .12, "red")
    fence([(-180, 6), (-180, 118), (-24, 118), (-24, 82), (8, 82)]); fence([(-180, -6), (-180, -118), (-24, -118), (-24, -82), (8, -82)])
    for q in ((-64, 8), (-64, -8), (-130, 8), (-130, -8), (-24, 62), (-24, -62), (-90, -72), (-90, 66)): mast(*q)
    for y in (-60, -36, -12, 12, 36, 60): sandbags(9, y - 1.4, 9, y + 1.4, 4)
    # what a camp collects: barriers, tyres, wire, drums, pallets, cables, road lines
    for x in range(-164, -20, 6): strip(x, -.07, x + 3, .07, "line", .045)
    for s in (-1, 1): strip(-178, s * 4.7 - .06, -62, s * 4.7 + .06, "line", .045)
    for i in range(8): strip(-118 + i * 6, 16, -117.88 + i * 6, 30, "line", .055)
    jersey(-164, -3.4, -158, -3.4); jersey(-158, 3.4, -152, 3.4); jersey(-151, -46.5, -151, -43.5); jersey(-92, -41, -86, -41); jersey(-40, 8, -28, 8); jersey(-40, -8, -28, -8)
    for i in range(12): tyres(-134 + i * .74, -78.9, 5 + i % 2); tyres(-114 + i * .74, -78.9, 6)
    for i in range(6): tyres(-117.5, -50 + i * .74, 4)
    concertina(-178.6, 8, -178.6, 116); concertina(-178.6, -116, -178.6, -8); concertina(-140, -37.5, -128, -38.5); concertina(-115, -50.5, -108, -52)
    for x, y in ((-70, 88), (-69.2, 88.3), (-69.6, 89), (-44, -14), (-43.3, -14.4), (-135, -52), (-24, 40), (-24.8, 40.2), (-150, 10.5), (-106, -75)): tube(x, y, 0, .29, .88, "drum"); BLOCKED.append((x - .3, y - .3, x + .3, y + .3))
    for i, (x, y, k) in enumerate(((-66, 84, 2), (-64.4, 84.2, 3), (-66.2, 86, 0), (-62.6, 84, 1), (-48, -20, 2), (-27, -34, 1), (-22, 46, 2), (-22, 47.6, 1))): pallet(x, y, i * .13, k)
    M = [(-130, 8), (-64, 8), (-24, 62)]; [cable((*a, 10.6), (*b, 10.6), 1.6) for a, b in zip(M, M[1:])]; cable((-130, -8, 10.6), (-64, -8, 10.6), 1.6); cable((-64, -8, 10.6), (-24, -62, 10.6), 1.6)


# ------------------------------------------------------------------ light, meshes, export

def uv_of(P, size):
    n = (P[1] - P[0]).cross(P[2] - P[0])
    a = max(range(3), key=lambda i: abs(n[i]))
    if abs(n.z) < .7 * n.length: a = 0 if abs(n.x) > abs(n.y) else 1
    f = (lambda p: (p.y, p.z)) if a == 0 else (lambda p: (p.x, p.z)) if a == 1 else (lambda p: (p.x, p.y))
    Q = [(f(p)[0] / size, f(p)[1] / size) for p in P]
    o = [math.floor(min(q[i] for q in Q)) for i in (0, 1)]
    return [(q[0] - o[0], q[1] - o[1]) for q in Q]


def light():
    """Share of open sky at every corner, from rays: soft shade under roofs and in corners."""
    T, I = [], []
    for P, m, _, _ in FACES:
        if MATS[m][3] in (SOLID, LAMP): b = len(T); T.extend(P); I.append((b, b + 1, b + 2, b + 3))
    tree = BVHTree.FromPolygons(T, I)
    D = []
    for i in range(40):
        z = (i + .5) / 40; a = i * 2.39996; r = math.sqrt(1 - z * z); D.append(V((r * math.cos(a), r * math.sin(a), z)))
    memo, out = {}, []
    for P, m, _, _ in FACES:
        n = (P[1] - P[0]).cross(P[2] - P[0]).normalized(); c = (P[0] + P[1] + P[2] + P[3]) / 4; row = []
        for p in P:
            q = p.lerp(c, .06) + n * .04
            k = (round(q.x, 1), round(q.y, 1), round(q.z, 1), round(n.x), round(n.y), round(n.z))
            if k not in memo:
                s = t = 0.0
                for d in D:
                    w = d.dot(n) * .7 + .3
                    if w <= .02: continue
                    t += w
                    if tree.ray_cast(q, d, 45)[0] is None: s += w
                full = max(t, 8.0)
                memo[k] = .12 + .88 * (s / full) ** .8
            g = memo[k]
            if m in ("grass", "range", "dirt", "gravel", "asphalt"): g *= {"asphalt": .55, "gravel": .72}.get(m, .86) + .30 * noise.noise(V((p.x / 23, p.y / 23, 1))) + .14 * noise.noise(V((p.x / 7, p.y / 7, 5)))      # hides the tiling
            if m in ("pine", "bush"): g = .42 + .3 * random.random()
            row.append(max(.05, min(1, g)))
        out.append(row)
    return out


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.preferences.addon_enable(module="io_scene_xray")
    import io_scene_xray.rw as rw
    from io_scene_xray.formats.level import fmt
    from io_scene_xray.formats.level.exp import glow
    glow.write_glows = lambda w, o, l: w.put(fmt.Chunks13.GLOWS, rw.write.PackedWriter())     # none needed
    P = bpy.context.preferences.addons["io_scene_xray"].preferences
    for k, v in (("textures_folder", os.path.join(WORK, "tex")), ("gamemtl_file", os.path.join(WORK, "gm", "gamemtl.xr"))): setattr(P, k + "_auto", v); setattr(P, k, v)
    camp(); L = light()
    mats = {}
    for n, (tex, gm, _, sh) in MATS.items():
        p = os.path.join(WORK, "tex", *tex.split("\\")) + ".dds"; os.makedirs(os.path.dirname(p), exist_ok=True)     # stand-in: only the name counts
        open(p, "wb").write(b"DDS " + struct.pack("<7I44x", 124, 0x100F, 4, 4, 16, 0, 0) + struct.pack("<8I", 32, 0x41, 0, 32, 0xFF0000, 0xFF00, 0xFF, 0xFF000000) + struct.pack("<5I", 0x1000, 0, 0, 0, 0) + b"\x80" * 64)
        m = bpy.data.materials.new(n); m.use_nodes = True; t = m.node_tree.nodes.new("ShaderNodeTexImage"); t.name = t.label = tex; t.image = bpy.data.images.load(p)
        b = next(x for x in m.node_tree.nodes if x.type == "BSDF_PRINCIPLED"); m.node_tree.links.new(t.outputs["Color"], b.inputs["Base Color"])
        x = m.xray; x.eshader = sh; x.cshader = "default"; x.gamemtl = "materials\\" + gm; x.uv_texture = "Texture"; x.light_vert_color, x.sun_vert_color, x.hemi_vert_color = "Light", "Sun", "Hemi"; mats[n] = m
    link = bpy.context.scene.collection.objects.link
    def ob(n, data, par, typ, vis=None):
        o = bpy.data.objects.new(n, data); link(o); o.parent = par; o.xray.is_level = True; o.xray.level.object_type = typ
        if vis: o.xray.level.visual_type = vis
        return o
    root = ob("zm_bootcamp", None, None, "LEVEL"); R = {k: ob(k, None, root, "VISUAL") for k in ("sectors", "portals", "lights", "glows")}
    for k in R: setattr(root.xray.level, k + "_obj", R[k].name)
    sec = ob("sector_000", None, R["sectors"], "VISUAL"); top = ob("hier", None, sec, "VISUAL", "HIERRARHY")
    G = defaultdict(list)
    for (Q, m, uv, _), h in zip(FACES, L):
        c = (Q[0] + Q[2]) / 2; G[(m, int(c.x // 60), int(c.y // 60))].append((Q, uv or uv_of(Q, MATS[m][2]), h))
    for (m, i, j), F in G.items():
        for part in range(0, len(F), 12000):
            f = F[part:part + 12000]; me = bpy.data.meshes.new(m); me.from_pydata([p for q in f for p in q[0]], [], [tuple(range(4 * k, 4 * k + 4)) for k in range(len(f))]); me.update()
            u = me.uv_layers.new(name="Texture"); A = {}
            for c in ("Light", "Sun", "Hemi"): A[c] = me.color_attributes.new(name=c, type="BYTE_COLOR", domain="CORNER")
            for k, (_, uv, h) in enumerate(f):
                for e in range(4): l = 4 * k + e; u.data[l].uv = uv[e]; A["Light"].data[l].color_srgb = (0, 0, 0, 1); A["Sun"].data[l].color_srgb = (1, 1, 1, 1); A["Hemi"].data[l].color_srgb = (h[e],) * 3 + (1,)
            me.materials.append(mats[m]); ob("v", me, top, "VISUAL", "NORMAL")
    F = [(q, m) for q, m, _, s in FACES if s]; me = bpy.data.meshes.new("cform"); me.from_pydata([p for q, _ in F for p in q], [], [tuple(range(4 * k, 4 * k + 4)) for k in range(len(F))])
    names = sorted({m for _, m in F}); [me.materials.append(mats[n]) for n in names]
    for p, (_, m) in zip(me.polygons, F): p.material_index = names.index(m)
    ob("cform_000", me, sec, "CFORM")
    sun = ob("light_000", bpy.data.lights.new("sun", "SUN"), R["lights"], "LIGHT_DYNAMIC"); x = sun.xray.level; x.controller_id, x.light_type = 1, 3; x.diffuse = x.specular = (1, 1, 1, 1); sun.rotation_euler = (.7, .3, 0)
    bpy.context.view_layer.update(); bpy.ops.object.select_all(action="DESELECT"); root.select_set(True); bpy.context.view_layer.objects.active = root
    print("faces", len(FACES), "meshes", len(G), bpy.ops.xray_export.level(directory=OUT))
    open(os.path.join(WORK, "blocked.txt"), "w").write("\n".join("%.2f %.2f %.2f %.2f" % b for b in BLOCKED))


main()

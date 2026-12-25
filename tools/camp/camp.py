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
import numpy as np
from signs import cell
from plan import X0, Y0, X1, Y1

WORK, OUT = [os.path.abspath(a) for a in sys.argv[sys.argv.index("--") + 1:][:2]]
random.seed(7)

# name: texture, game material, metres per picture, shader (default: solid, vertex light)
SOLID, CUT, GLASS, LAMP = "def_shaders\\def_vertex", "def_shaders\\def_aref_v", "def_shaders\\def_trans_v", "selflight"
MATS = {
    # ground pieces
    "land": ("terrain\\zm_camp", "grass", 1, "levels\\escape_grass"), "land_road": ("terrain\\zm_camp", "asphalt", 1, "levels\\escape_asfalt"), "land_earth": ("terrain\\zm_camp", "earth", 1, "levels\\escape_sand"),
    "grass": ("detail\\ground_grass_01", "grass", 9, SOLID), "dirt": ("crete\\crete_beton_lom", "earth", 3, SOLID), "asphalt": ("ston\\ston_asfalt_a_gray", "asphalt", 4, SOLID),
    "pine": ("lfo\\lfo_trees\\pine\\trees_atp_pine", "bush", 1, CUT), "bark": ("lfo\\lfo_trees\\bark\\trees_atp_pine_bark", "tree_trunk", 1.5, SOLID), "bush": ("lfo\\lfo_trees\\bushes\\trees_bushes_01", "bush", 1, CUT),
    # concrete and walls
    "pad": ("ston\\ston_beton_ch_09", "concrete", 4, SOLID), "concrete": ("ston\\ston_beton04", "concrete", 3, SOLID), "block_c": ("prop\\prop_roadblock1", "concrete", 1.6, SOLID),
    "conc_wall": ("crete\\crete_beton_4", "concrete", 3, SOLID), "block": ("ston\\ston_bricks3", "bricks", 2, SOLID), "stucco": ("wall\\wall_stucco_05", "concrete", 3, SOLID),
    # metal
    "steel": ("mtl\\mtl_walls9a", "metal", 1.5, SOLID), "grey": ("mtl\\mtl_stena_ch", "metal", 1.5, SOLID), "tan": ("mtl\\mtl_wall_02", "metal", 2, SOLID), "olive": ("mtl\\mtl_rja_green", "metal", 2, SOLID),
    "corr": ("mtl\\mtl_gofra_1_color", "metal_pipe", 2.4, SOLID), "corr2": ("mtl\\mtl_walls14", "metal_pipe", 3, SOLID), "roof": ("mtl\\mtl_walls14", "metal_pipe", 4, SOLID),
    "cont": ("mtl\\mtl_green_rja_iov", "metal", 2.6, SOLID), "cont2": ("mtl\\mtl_stena_ch_06", "metal", 2.6, SOLID), "cont3": ("mtl\\mtl_walls13", "metal", 2.6, SOLID),
    "drum": ("mtl\\mtl_barrel_03", "metal", 1, SOLID), "drum_r": ("mtl\\mtl_barrel_05", "metal", 1, SOLID), "locker": ("mtl\\mtl_shkaf", "metal", 1.8, SOLID), "stripes": ("mtl\\mtl_stripes", "metal", .5, SOLID),
    "vent": ("prop\\prop_electricalunit2", "metal", 1.2, SOLID), "redsteel": ("mtl\\mtl_red_painted", "metal", 2, SOLID), "tread": ("mtl\\mtl_steps1", "metal", 1, SOLID),
    # wood, cloth, rubber
    "ply": ("wood\\wood_chipboard1", "wood", 2.4, SOLID), "board": ("wood\\wood_board_01", "wood", 1.2, SOLID), "log": ("wood\\wood_stolb_iov", "wood", 1, SOLID), "crate": ("wood\\wood_jasik", "wood", 1.2, SOLID),
    "sand": ("prop\\prop_brezent", "earth", .7, SOLID), "hesco": ("prop\\prop_brezent", "earth", 1.4, SOLID), "mesh": ("mtl\\mtl_krolik_resh", "metal", .75, CUT), "canvas": ("prop\\prop_brezent", "cloth", 1.6, SOLID), "camo": ("prop\\prop_tarp", "cloth", 2.4, SOLID),
    "net": ("prop\\prop_mask_setka", "cloth", 2.2, CUT), "mattress": ("prop\\prop_mattress1", "cloth", 1, SOLID), "blanket": ("prop\\prop_blanket", "cloth", 1.2, SOLID), "rubber": ("veh\\veh_kamazwheel1", "wood", .6, SOLID), "flag": ("mtl\\mtl_red_painted", "cloth", 2, SOLID),
    # fence, glass, light, boards
    "fence": ("mtl\\mtl_fence_01", "setka_rabica", .32, CUT), "wire": ("prop\\prop_barbwire2", "setka_rabica", 2, CUT), "glass": ("glas\\glas_dirt", "glass", 2, GLASS), "lamp": ("prop\\prop_lampa_g", "metal", 1, LAMP),
    "white": ("mtl\\mtl_control_center_01", "metal", 2, SOLID), "line": ("prop\\prop_led_04", "asphalt", 1, SOLID), "sign": ("zm\\zm_camp_signs", "metal", 1, SOLID), "target": ("prop\\prop_target", "wood", 1, SOLID),
    "poster1": ("prop\\prop_poster_01", "wood", 1, SOLID), "poster2": ("prop\\prop_poster_03", "wood", 1, SOLID), "map": ("prop\\prop_map_2", "wood", 1, SOLID),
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
        for (u, z), (v, w) in zip(pr, pr[1:]): e = (b - a).length / 1.6; quad(b + s * u + V((0, 0, z)), a + s * u + V((0, 0, z)), a + s * v + V((0, 0, w)), b + s * v + V((0, 0, w)), "block_c", [(0, z / .84), (e, z / .84), (e, w / .84 if w != z else .1), (0, w / .84 if w != z else .1)])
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


def camo_net(x, y, w, d, h):
    """Net on poles, sagging between them, down to the ground at the edges."""
    n = 8; z = lambda i, j: h * (1 - .22 * abs(math.sin(math.pi * i / n * 2)) * abs(math.sin(math.pi * j / n * 2)) - (.45 if i in (0, n) or j in (0, n) else 0)) + random.uniform(-.08, .08)
    G = {(i, j): V((x - w / 2 + w * i / n, y - d / 2 + d * j / n, z(i, j))) for i in range(n + 1) for j in range(n + 1)}
    for i in range(n):
        for j in range(n): q = [G[i, j], G[i + 1, j], G[i + 1, j + 1], G[i, j + 1]]; uv = [(w * a / n / 2.2, d * b / n / 2.2) for a, b in ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1))]; quad(*q, "net", uv, False); quad(*q[::-1], "net", uv[::-1], False)
    for i in (1, n // 2, n - 1):
        for j in (1, n - 1): p = G[i, j]; beam((p.x, p.y, 0), p, .06, "log")
    for i, j in ((0, 0), (0, n), (n, 0), (n, n), (0, n // 2), (n, n // 2)): p = G[i, j]; beam(p, (p.x + (p.x - x) * .22, p.y + (p.y - y) * .22, .02), .015, "grey")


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
    """One picture over the whole ground; what it is made of there comes from land.py's mask. Steps sound by material."""
    from plan import ROADS, EARTH
    inside = lambda c, R: any(q[0] < c.x < q[2] and q[1] < c.y < q[3] for q in R)
    uv = lambda p: ((p[0] - X0) / (X1 - X0), (p[1] - Y0) / (X1 - X0))
    X = [X0 + 5 * i for i in range((X1 - X0) // 5 + 1)]; Y = [Y0 + 5 * i for i in range((Y1 - Y0) // 5 + 1)]
    Z = {(a, b): height(a, b) for a in X for b in Y}
    for x in X[:-1]:
        for y in Y[:-1]:
            c = V((x + 2.5, y + 2.5, 0)); P = [(a, b, Z[a, b]) for a, b in ((x, y), (x + 5, y), (x + 5, y + 5), (x, y + 5))]
            quad(*P, "land_road" if inside(c, ROADS) else "land_earth" if inside(c, EARTH) else "land", [uv(p) for p in P])


TREES = []
FLOORS = [(-152.5, 62.5, -100.5, 79.5), (-172.5, -104.5, -141.5, -73.5)]   # pads and tents: no grass
LAMPS = []                                           # x, y, z, colour, reach: for zm_bootcamp.script: the game ignores lights inside a level


def strip(x0, y0, x1, y1, m, z=.03):
    slab((x0, y0, z), (x1, y0, z), (x1, y1, z), (x0, y1, z), m, 6)


def berm(x, y0, y1, h=2.2, w=7):
    n = int((y1 - y0) / 5)
    pr = lambda y: [(-w / 2, 0), (-w * .16, h), (w * .16, h), (w / 2, 0)]
    for i in range(n):
        a, b = y0 + i * (y1 - y0) / n, y0 + (i + 1) * (y1 - y0) / n
        j = lambda y, k: V((x + pr(y)[k][0] + noise.noise(V((x, y / 6, k))) * .5, y, pr(y)[k][1] * (1 + noise.noise(V((x, y / 9, 7))) * .15)))
        for k in range(3): quad(j(b, k), j(a, k), j(a, k + 1), j(b, k + 1), "grass")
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
        n += 1; TREES.append((x, y))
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
    slab((3.2, -72, .165), (3.45, -72, .165), (3.45, 72, .165), (3.2, 72, .165), "stripes", 4)
    for i in range(24):
        y = -69 + 6 * i
        if i % 2: slab((-.4, y - .45, .175), (1.9, y - .45, .175), (1.9, y + .45, .175), (-.4, y + .45, .175), "rubber"); bag(1.75, y - .05, .17, 1.57); bag(1.72, y + .04, .32, 1.5)
        else: bag(-.6, y - .1, .91, 1.6, .5, .3, .14); bag(-.62, y + .12, .91, 1.5, .5, .3, .14)
        for k in range(1 + i % 3): box(-1.6 + .17 * k, y + (-.2 if i % 2 == 0 else 1.0), .91 if i % 2 == 0 else .16, .1, .29, .19, "steel", random.uniform(-.2, .2), block=False)
        if i % 3 == 0: tube(-3.4, y + 1.6, .16, .29, .6, "drum"); BLOCKED.append((-3.7, y + 1.3, -3.1, y + 1.9))
        if i % 2 == 0: LAMPS.append((-5.2, y, 3.1, (.86, .92, 1), 15))
        if i % 2 == 0: box(-5.2, y, 3.7, 1.25, .16, .09, "lamp", block=False, bottom=True); beam((-5.7, y, 3.78), (-5.7, y, 4.02), .02, "grey"); beam((-4.7, y, 3.78), (-4.7, y, 4.06), .02, "grey")
    for y in range(-66, 70, 12):                     # benches to wait on, racks behind
        box(-9.5, y, .55, .4, 3.4, .06, "board"); [box(-9.5, y + k, .16, .34, .08, .4, "steel", block=False) for k in (-1.4, 1.4)]
        for k in (-1.2, 1.2): box(-12.2, y + 6 + k, .16, .5, .06, 1.25, "ply", block=False)
        box(-12.2, y + 6, .7, .5, 2.4, .05, "ply"); box(-12.2, y + 6, 1.36, .5, 2.4, .05, "ply", block=False)
    beam((-13.95, -73.4, 3.42), (-13.95, 73.4, 3.42), .13, "grey"); [beam((-13.95, y, 3.4), (-13.95, y, .1), .09, "grey") for y in (-72, -36, 0, 36, 72)]
    for y in (-74.5, 74.5): beam((2, y, 0), (2, y, 7.5), .1, "grey"); quad((2, y, 6.1), (2.3, y + 1.7, 5.9), (2.3, y + 1.7, 7.0), (2, y, 7.3), "flag", solid=False); quad((2, y, 7.3), (2.3, y + 1.7, 7.0), (2.3, y + 1.7, 5.9), (2, y, 6.1), "flag", solid=False)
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
PAPERS = []                                          # x, y, height of the middle: paper targets, part of the level
POPUPS = []                                          # x, y, height: pop-up targets, placed by zm_bootcamp.script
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
                if (y0, d) != (SECTORS[0][0], d): top = round(h - .3, 2); box(d + .06, y, 0, .4, .8, top, "concrete", block=False); POPUPS.append((d, y, top)); continue
                for q in (-.35, .35): box(d, y + q, 0, .06, .06, h + 1.15, "board", block=False)
                box(d, y, h, .03, .62, 1.05, "ply", block=False)
                PAPERS.append((d, y, h + .52))
                if d <= 100: a = V((d - .02, y, h + .52)); quad(a + V((0, .3, -.3)), a + V((0, -.3, -.3)), a + V((0, -.3, .3)), a + V((0, .3, .3)), "target", [(0, 0), (1, 0), (1, 1), (0, 1)])
            y, k = y1 + 1.5 if d < 400 else y1 + 2.5, 1 + d / 500
            for q in (-.6, .6): box(d, y + q * k, 0, .12 * k, .12 * k, 2.2 * k, "board", block=False)
            box(d - .05, y, 1.0 * k, .06, 1.8 * k, 1.2 * k, "white", block=False); sign((d - .1, y, 1.6 * k), (0, -1.74 * k, 0), (0, 0, 1.14 * k), str(d))
    for y in (-24.5, 24.5):                          # low banks between the sectors
        for x in range(14, 320, 6):
            q = lambda k, X: V((X, y + (-1.8, -.5, .5, 1.8)[k], (0, 1.1, 1.1, 0)[k] * (1 + noise.noise(V((X / 9, k, y))) * .2)))
            for k in range(3): quad(q(k, x), q(k, x + 6), q(k + 1, x + 6), q(k + 1, x), "grass")
        BLOCKED.append((14, y - 1.8, 320, y + 1.8))
    for d in (200, 500, 800):                        # wind flags
        for s in (-1, 1): box(d, s * 78, 0, .12, .12, 7, "steel"); quad((d, s * 78, 5.9), (d, s * 78 + 1.8, 5.7), (d, s * 78 + 1.8, 6.6), (d, s * 78, 6.9), "flag", solid=False)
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
    for k in range(int(L / 3) + 1):
        q = x - L / 2 + 3 * k
        for i in range(n): a, b = P(i, q), P(i + 1, q); o = V((0, y, .15)); beam(a + (a - V((q, y, .15))).normalized() * .05, b + (b - V((q, y, .15))).normalized() * .05, .09, "steel")
    e = x + L / 2
    for a in (-1.28, 1.28): box(e, y + a, .15, .22, .12, 2.25, "tan", block=False)
    box(e, y, 2.38, .24, 2.7, .14, "tan", block=False, bottom=True)
    for a in (-1, 1): box(e + .55, y + a * 1.75, .17, 1.0, .06, 2.15, "olive", a * .5)
    box(e + .22, y, 2.75, .3, .5, .1, "grey", block=False, bottom=True); box(e + .26, y, 2.68, .16, .34, .06, "lamp", block=False, bottom=True)
    for q in (x - 6, x + 6): tube(q, y, 4.3, .22, .55, "grey", 10); tube(q, y, 4.88, .34, .06, "grey", 10)
    for a in (-1, 1): sandbags(x - L / 2 + 1, y + a * (r + .42), x + L / 2 - 1, y + a * (r + .42), 4)
    for k in range(7):
        for a in (-1, 1): box(x + L / 2 - 2.2 - k * .5, y + a * 3.3, .15, .46, .5, 1.8, "locker")
    for k, (a, m) in enumerate(((-1.7, "poster1"), (0, "map"), (1.7, "poster2"))): c = V((x - L / 2 + .13, y + a, 1.75)); quad(c + V((0, .6, -.6)), c + V((0, -.6, -.6)), c + V((0, -.6, .6)), c + V((0, .6, .6)), m, [(0, 0), (1, 0), (1, 1), (0, 1)], False)
    for q in range(3): LAMPS.append((x - 6 + q * 6, y, 3.3, (1, .86, .62), 9)); box(x - 6 + q * 6, y, 3.6, 1.2, .16, .08, "lamp", block=False, bottom=True); beam((x - 6 + q * 6, y, 3.66), (x - 6 + q * 6, y, 4.3), .02, "grey")
    for k in range(4):                               # bunks
        for s in (-1, 1):
            q = x - L / 2 + 3 + k * 5
            for z in (.5, 1.45): box(q, y + s * 2.9, z, 2, .86, .14, "mattress", block=z < 1, bottom=True); box(q + .35, y + s * 2.9, z + .14, 1.25, .9, .03, "blanket", block=False); box(q - .78, y + s * 2.9, z + .14, .34, .6, .1, "white", block=False)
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
    box(x, y, 0, w - .3, d - .2, .1, "board", block=False); FLOORS.append((x - w / 2 - .5, y - d / 2 - .5, x + w / 2 + .5, y + d / 2 + .5))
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
    for q in (-3.5, 3.5): LAMPS.append((x, y + q, 2.8, (1, .9, .7), 7)); beam((x, y + q, 3.34), (x, y + q, 3.0), .015, "rubber"); tube(x, y + q, 2.86, .09, .14, "lamp", 8)
    box(x + w / 2 - .9, y - d / 2 + 1.2, 0, .6, 1.6, .8, "locker"); box(x - w / 2 + .9, y + d / 2 - 1.4, 0, 1.1, .7, .75, "ply")
    for k in range(3):
        for s in (-1, 1): box(x + s * 2.4, y - 4 + 4 * k, .45, .8, 2, .08, "canvas", bottom=True); [box(x + s * 2.4 + a, y - 4 + 4 * k + b, 0, .05, .05, .45, "steel", block=False) for a in (-.35, .35) for b in (-.9, .9)]


def hesco(x0, y0, x1, y1, h=1.4, rows=1):
    n = max(1, round(math.hypot(x1 - x0, y1 - y0) / 1.12)); turn = math.atan2(y1 - y0, x1 - x0); c, q = math.cos(turn), math.sin(turn)
    for r in range(rows):
        for i in range(n):
            t = (i + .5) / n; X, Y, hh = x0 + (x1 - x0) * t, y0 + (y1 - y0) * t, h + random.uniform(-.05, .05); z = r * h; b = .5
            P = [(-b, -b), (0, -b - .09), (b, -b), (b + (.09 if i == n - 1 else 0), 0), (b, b), (0, b + .09), (-b, b), (-b - (.09 if i == 0 else 0), 0)]; at = lambda k, u, o=1.0: V((X + (P[k % 8][0] * c - P[k % 8][1] * q) * o, Y + (P[k % 8][0] * q + P[k % 8][1] * c) * o, z + u))
            for k in range(8):
                for u, v, o, w in ((0, hh * .5, 1, 1.05), (hh * .5, hh, 1.05, 1)): quad(at(k, u, o), at(k + 1, u, o), at(k + 1, v, w), at(k, v, w), "hesco")
                L = (at(k, 0) - at(k + 1, 0)).length / .75; quad(at(k, 0, 1.09), at(k + 1, 0, 1.09), at(k + 1, hh + .04, 1.09), at(k, hh + .04, 1.09), "mesh", [(0, 0), (L, 0), (L, (hh + .04) / .75), (0, (hh + .04) / .75)], False)
            m = V((X, Y, z + hh - .02 + random.uniform(0, .1)))
            for k in range(0, 8, 2): quad(at(k, hh - .06), at(k + 1, hh - .06), at(k + 2, hh - .06), m, "dirt", [(p.x / 2.5, p.y / 2.5) for p in (at(k, 0), at(k + 1, 0), at(k + 2, 0), m)])
    BLOCKED.append((min(x0, x1) - .6, min(y0, y1) - .6, max(x0, x1) + .6, max(y0, y1) + .6))


def bag(x, y, z, turn, l=.58, w=.36, h=.17):
    c, q = math.cos(turn), math.sin(turn); k = random.uniform(.92, 1.08)
    at = lambda a, b, u: V((x + a * l / 2 * k * c - b * w / 2 * q, y + a * l / 2 * k * q + b * w / 2 * c, z + u * h))
    ring = lambda a, f: [at(a, -f, .30), at(a, -f * .82, .0), at(a, f * .82, .0), at(a, f, .30), at(a, f, .68), at(a, f * .7, 1.02), at(a, -f * .7, 1.02), at(a, -f, .68)]
    R = [ring(-1, .55), ring(-.72, 1), ring(.72, 1), ring(1, .55)]
    for m in range(3):
        for i in range(8):
            if i == 1: continue
            j = (i + 1) % 8; u0, u1, v0, v1 = m / 3, (m + 1) / 3, i / 8, (i + 1) / 8
            quad(R[m][j], R[m][i], R[m + 1][i], R[m + 1][j], "sand", [(u0, v1), (u0, v0), (u1, v0), (u1, v1)], i in (3, 4, 5, 6, 7) and m == 1)
    for e, f in ((R[0], 1), (R[3], -1)):
        for a, b, d, g in ((0, 1, 2, 3), (7, 0, 3, 4), (6, 7, 4, 5)): q4 = [e[a], e[b], e[d], e[g]]; quad(*(q4[::-1] if f > 0 else q4), "sand", [(0, 0), (.3, 0), (.3, .3), (0, .3)], False)


def sandbags(x0, y0, x1, y1, layers=5):
    L, turn = math.hypot(x1 - x0, y1 - y0), math.atan2(y1 - y0, x1 - x0); n = max(1, int(L / .54))
    for k in range(layers):
        for i in range(n - k % 2):
            t = (i + .5 + .5 * (k % 2)) / n; bag(x0 + (x1 - x0) * t, y0 + (y1 - y0) * t, k * .155, turn + random.uniform(-.08, .08))
    BLOCKED.append((min(x0, x1) - .25, min(y0, y1) - .25, max(x0, x1) + .25, max(y0, y1) + .25))


def fence(pts, h=2.6):
    for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
        L = math.hypot(x1 - x0, y1 - y0)
        n = max(1, round(L / 3))
        at = lambda i, z: V((x0 + (x1 - x0) * i / n, y0 + (y1 - y0) * i / n, z))
        for i in range(n + 1):
            p = at(i, 0)
            beam(p, p + V((0, 0, h + .1)), .07, "grey"); beam(p + V((0, 0, h)), p + V((-.3, 0, h + .45)), .04, "grey")
        for z in (.06, h / 2, h): beam(at(0, z), at(n, z), .035, "grey")
        for i in range(n):
            q = [at(i, .03), at(i + 1, .03), at(i + 1, h), at(i, h)]
            k = 1 / .32; uv = [(0, 0), (L / n * k, 0), (L / n * k, h * k), (0, h * k)]
            quad(*q, "fence", uv); quad(*q[::-1], "fence", uv[::-1])
            q = [at(i, h), at(i + 1, h), at(i + 1, h + .5), at(i, h + .5)]
            uv = [(0, .3), (1.5, .3), (1.5, .8), (0, .8)]
            quad(*q, "wire", uv, False); quad(*q[::-1], "wire", uv[::-1], False)
        BLOCKED.append((min(x0, x1) - .3, min(y0, y1) - .3, max(x0, x1) + .3, max(y0, y1) + .3))


def container(x, y, turn=0, z=0):
    m, e = random.choice((("cont", "steel"), ("cont3", "steel"), ("cont2", "grey"), ("tan", "tan"))); c, q = math.cos(turn), math.sin(turn); at = lambda a, b: (x + a * c - b * q, y + a * q + b * c)
    box(x, y, z + .16, 5.9, 2.32, 2.3, m, turn, block=z < 1); 
    for a in (-2.96, 2.96):
        for b in (-1.15, 1.15): box(*at(a, b), z, .16, .16, 2.59, e, turn, block=False)
    for b in (-1.16, 1.16):
        for h in (.02, 2.45): box(*at(0, b), z + h, 5.8, .12, .14, e, turn, block=False, bottom=True)
    for a in (-2.97, 2.97):
        for h in (.02, 2.45): box(*at(a, 0), z + h, .12, 2.2, .14, e, turn, block=False, bottom=True)
    for b in (-.85, -.3, .3, .85): beam((*at(2.99, b), z + .2), (*at(2.99, b), z + 2.45), .045, "grey"); box(*at(3.02, b), z + 1.1, .05, .22, .04, "grey", turn, block=False)
    for b in (-1.05, 0, 1.05): box(*at(2.965, b), z + .16, .03, .04, 2.3, "rubber", turn, block=False)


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


def water_tower(x, y):
    for a in (-1.5, 1.5):
        for b in (-1.5, 1.5): box(x + a, y + b, 0, .5, .5, .3, "concrete"); beam((x + a * 1.25, y + b * 1.25, .2), (x + a, y + b, 8), .18, "steel")
    for z0, z1 in ((.4, 4), (4, 7.8)):
        k0, k1 = 1.5 * (1.25 - .25 * z0 / 8), 1.5 * (1.25 - .25 * z1 / 8)
        for a, b, c, d in ((-1, -1, 1, -1), (1, -1, 1, 1), (1, 1, -1, 1), (-1, 1, -1, -1)): beam((x + a * k0, y + b * k0, z0), (x + c * k1, y + d * k1, z1), .05, "steel"); beam((x + c * k0, y + d * k0, z0), (x + a * k1, y + b * k1, z1), .05, "steel"); beam((x + a * k1, y + b * k1, z1), (x + c * k1, y + d * k1, z1), .08, "steel")
    tube(x, y, 8, 2.3, .12, "steel", 20); tube(x, y, 8.12, 2.0, 3.0, "tan", 20, 6)
    for i in range(20): a, b = 6.2832 * i / 20, 6.2832 * (i + 1) / 20; f = lambda t, k, z: V((x + k * math.cos(t), y + k * math.sin(t), z)); quad(f(a, 2.12, 11.1), f(b, 2.12, 11.1), f(b, .05, 11.9), f(a, .05, 11.9), "roof")
    beam((x, y, 0), (x, y, 8), .14, "grey")


def aerial(x, y, h=22):
    k = .28
    for i in range(3): a = 2.0944 * i; beam((x + k * math.cos(a), y + k * math.sin(a), 0), (x + k * .5 * math.cos(a), y + k * .5 * math.sin(a), h), .045, "grey")
    for j in range(int(h)):
        f = 1 - .5 * j / h; g = 1 - .5 * (j + 1) / h
        for i in range(3): a, b = 2.0944 * i, 2.0944 * (i + 1); beam((x + k * f * math.cos(a), y + k * f * math.sin(a), j), (x + k * g * math.cos(b), y + k * g * math.sin(b), j + 1), .022, "grey")
    for i in range(3): a = 2.0944 * i + 1; [beam((x + 9 * math.cos(a), y + 9 * math.sin(a), .1), (x, y, z), .018, "grey") for z in (h * .55, h * .95)]; box(x + 9 * math.cos(a), y + 9 * math.sin(a), 0, .5, .5, .3, "concrete")
    for z in (h - 1, h - 3): beam((x - .8, y, z), (x + .8, y, z), .04, "grey"); [beam((x + q, y, z - .5), (x + q, y, z + .5), .03, "grey") for q in (-.8, .8)]


def generator(x, y, turn=0):
    c, q = math.cos(turn), math.sin(turn); at = lambda a, b: (x + a * c - b * q, y + a * q + b * c)
    box(x, y, 0, 2.6, 1.2, .16, "steel", turn); box(x, y, .16, 2.4, 1.05, 1.15, "olive", turn); [box(*at(.55, b), .3, 1.1, .02, .9, "vent", turn, block=False) for b in (-.535, .535)]
    for k in range(7): box(*at(-1.0 + .12 * k, -.54), .45, .07, .03, .6, "rubber", turn, block=False); box(*at(-1.0 + .12 * k, .54), .45, .07, .03, .6, "rubber", turn, block=False)
    tube(*at(.8, .2), 1.31, .06, .45, "grey", 8)


def guard_post(x, y):
    box(x, y, 0, 2.6, 2.6, .15, "pad")
    for q in ((-1.2, -1.2, 1.2, -1.2, ((.5, 1.4, 1.0, 2.0),)), (1.2, -1.2, 1.2, 1.2, ((.5, 1.4, 1.0, 2.0),)), (1.2, 1.2, -1.2, 1.2, ((.8, .85, 0, 2.05),)), (-1.2, 1.2, -1.2, -1.2, ((.5, 1.4, 1.0, 2.0),))): wall(x + q[0], y + q[1], x + q[2], y + q[3], 2.4, .1, "ply", q[4], .15)
    box(x, y, 2.55, 3.4, 3.4, .1, "roof", bottom=True); box(x, y, 2.48, .9, .14, .07, "lamp", block=False, bottom=True); LAMPS.append((x, y, 2.2, (1, .84, .58), 5))
    for a, b, c, d in ((-1.9, -1.9, 1.9, -1.9), (-1.9, -1.9, -1.9, 1.6)): sandbags(x + a, y + b, x + c, y + d, 6)


def obstacle_course(x, y):
    """Two lanes side by side, 34 m, run towards +y."""
    for l in (0, 5.5):
        X = x + l
        for k in range(12): tyre_flat(X - .4 + .8 * (k % 2), y + 1.5 + .62 * (k // 2))
        for i in range(3): box(X, y + 7.5 + 1.8 * i, .55 + .15 * i, 3.6, .12, .12, "log", block=False); [box(X + a, y + 7.5 + 1.8 * i, 0, .14, .14, .8 + .15 * i, "log", block=False) for a in (-1.8, 1.8)]; BLOCKED.append((X - 1.9, y + 7.3 + 1.8 * i, X + 1.9, y + 7.7 + 1.8 * i))
        wall(X - 1.8, y + 14, X + 1.8, y + 14, 1.3, .18, "log")
        for q in range(16, 22, 1):                      # crawl under wire
            for a in (-1.8, 1.8): box(X + a, y + q, 0, .07, .07, .62, "log", block=False)
            beam((X - 1.8, y + q, .55), (X + 1.8, y + q, .55), .012, "grey"); 
            if q < 21: beam((X - 1.8, y + q, .55), (X + 1.8, y + q + 1, .55), .012, "grey"); beam((X + 1.8, y + q, .55), (X - 1.8, y + q + 1, .55), .012, "grey")
        BLOCKED.append((X - 1.9, y + 15.8, X + 1.9, y + 21.2))
        for a in (-1.6, 1.6):                           # wall with ropes
            box(X + a, y + 24, 0, .2, .2, 3.4, "log"); beam((X + a, y + 26, .1), (X + a, y + 24, 2.7), .14, "log")
        wall(X - 1.8, y + 24, X + 1.8, y + 24, 2.5, .12, "log"); [beam((X + a, y + 23.92, 2.5), (X + a, y + 23.8, .3), .035, "sand") for a in (-.8, 0, .8)]
        for a in (-.5, .5): box(X + a, y + 28, .7, .16, 5, .16, "log", block=False, bottom=True); [box(X + a, y + 28 + b, 0, .16, .16, .7, "log", block=False) for b in (-2.3, 0, 2.3)]
        BLOCKED.append((X - .7, y + 25.4, X + .7, y + 30.6))
    X, Y = x + 2.7, y + 34                              # climbing frame with a net over both lanes
    for a in (-4.8, 0, 4.8):
        for b in (-1.6, 1.6): beam((X + a, Y + b * 1.35, 0), (X + a, Y + b * .06, 4.6), .18, "log")
    beam((X - 5.2, Y, 4.6), (X + 5.2, Y, 4.6), .2, "log")
    for b in (-1, 1):
        q = [V((X - 4.8, Y + b * 2.1, .05)), V((X + 4.8, Y + b * 2.1, .05)), V((X + 4.8, Y + b * .1, 4.5)), V((X - 4.8, Y + b * .1, 4.5))]
        for i in range(25): beam(q[0].lerp(q[1], i / 24), q[3].lerp(q[2], i / 24), .025, "sand")
        for i in range(12): beam(q[0].lerp(q[3], i / 11), q[1].lerp(q[2], i / 11), .025, "sand")
    BLOCKED.append((X - 5, Y - 2.2, X + 5, Y + 2.2))


def tyre_flat(x, y):
    n = 12
    for (r0, z0), (r1, z1) in zip(((.2, .03), (.24, .18), (.36, .18), (.39, .05)), ((.24, .18), (.36, .18), (.39, .05), (.39, 0))):
        for i in range(n): a, b = 6.2832 * i / n, 6.2832 * (i + 1) / n; q = lambda t, r, h: V((x + r * math.cos(t), y + r * math.sin(t), h)); quad(q(b, r0, z0), q(a, r0, z0), q(a, r1, z1), q(b, r1, z1), "rubber", None, False)


def camp():
    ground(); forest(); firing_line(); targets()
    # roads and the square
    # 1 barracks and square with the flag
    for i in range(3): hut(-146, 18 + 15 * i)
    box(-76, 35, 0, 1.6, 1.6, .4, "concrete"); beam((-76, 35, .3), (-76, 35, 12), .14, "steel"); quad((-76, 35, 10.1), (-76, 37.6, 9.9), (-76, 37.6, 11.4), (-76, 35, 11.7), "flag", solid=False)
    # 2 scopes bench under a small roof, 4 devices, 5 spotters behind the line
    for y, n in ((-52, "4 SPOTTER"), (-18, "2 FIRING RANGE"), (18, "1 SCOPES"), (35, "11 FIRE AND SMOKE"), (52, "3 DEVICES")): board(-17.5, y, math.pi / 2, name=n)
    for x, y, t, n in ((-126, 12, 0, "BARRACKS"), (-88, -45, math.pi / 2, "6 SQUAD LANE"), (-88, -53, math.pi / 2, "10 NIGHT PATROL"), (-70, -14, math.pi / 2, "12 FINAL EXERCISE"), (-101, -84, math.pi / 2, "7 KILL HOUSE"), (-46.5, -35, math.pi / 2, "8 AID POST"), (-17.5, -64, math.pi / 2, "5 MOVING TARGETS"), (-17.5, 5, math.pi / 2, "9 EYES AND EARS")): board(x, y, t, name=n)
    for s in (-1, 1): box(-184, s * 6.6, 0, .35, .35, 5.6, "steel")
    beam((-184, -6.6, 5.4), (-184, 6.6, 5.4), .3, "steel"); box(-184, 0, 4.0, .14, 8, 1.3, "ply", bottom=True); sign((-184.09, 0, 4.65), (0, -7.8, 0), (0, 0, 1.2), "MILSIM BOOT CAMP"); sign((-183.91, 0, 4.65), (0, 7.8, 0), (0, 0, 1.2), "MILSIM BOOT CAMP")
    # 7 city block
    for i, (x, y, w, d, f, m) in enumerate(((-140, -30, 12, 9, 2, "stucco"), (-122, -32, 10, 12, 1, "block"), (-104, -29, 12, 9, 2, "conc_wall"), (-140, -58, 11, 10, 1, "block"), (-120, -60, 13, 9, 3, "stucco"), (-100, -58, 10, 12, 1, "conc_wall"))): house(x, y, w, d, f, m)
    container(-112, -45, .2); container(-131, -46, 1.4); sandbags(-126, -41.5, -121, -41.5); sandbags(-107, -48, -103, -48)
    # 8 kill house, 9 aid post
    kill_house(-120, -92); tent(-36, -26); tent(-36, -44); hesco(-43, -54, -29, -54); hesco(-43, -54, -43, -16)
    # stores, gate, outer line
    for i in range(4): container(-90 + 7 * i, 92)
    container(-86.5, 92, 0, 2.6); container(-79.5, 92, 0, 2.6)
    hesco(-176, 6, -166, 6, rows=2); hesco(-176, -6, -166, -6, rows=2); guard_post(-169, 11.5)
    beam((-172, -4.6, 1.1), (-172, 5, 1.1), .12, "stripes")
    fence([(-180, 6), (-180, 118), (-24, 118), (-24, 82), (8, 82)]); fence([(-180, -6), (-180, -118), (-24, -118), (-24, -82), (8, -82)])
    for q in ((-64, 8), (-64, -8), (-130, 8), (-130, -8), (-24, 62), (-24, -62), (-90, -72), (-90, 66)): mast(*q)
    for y in (-60, -36, -12, 12, 36, 60): sandbags(9, y - 1.4, 9, y + 1.4, 4)
    camo_net(-79, 84, 16, 11, 4.2); camo_net(-38.6, -62, 8, 6, 3.4); camo_net(-101, -36.5, 7, 5, 3.0)
    # motor pool and helipad: concrete, parking lines, the letter; the vehicles come by script (zm_bootcamp.script)
    slab((-152, 63, .06), (-101, 63, .06), (-101, 79, .06), (-152, 79, .06), "pad", 4)
    for x in range(-150, -100, 7): strip(x, 65, x + .12, 78, "line", .075)
    slab((-172, -104, .06), (-142, -104, .06), (-142, -74, .06), (-172, -74, .06), "pad", 4)
    for a, b, c, d in ((-160.2, -93, -159.2, -85), (-154.8, -93, -153.8, -85), (-159.2, -89.5, -154.8, -88.5)): strip(a, b, c, d, "line", .08)
    for i in range(48):
        t, u = 6.2832 * i / 48, 6.2832 * (i + .7) / 48; f = lambda k, w: (-157 + k * math.cos(w), -89 + k * math.sin(w), .08); quad(f(11, t), f(11.45, t), f(11.45, u), f(11, u), "line")
    for a in (-171.5, -142.5):
        for b in (-103.5, -89, -74.5): tube(a, b, .06, .1, .16, "lamp", 8)
    for x in (-153, -100): jersey(x, 64, x, 70)
    # what a camp collects: barriers, tyres, wire, drums, pallets, cables, road lines
    for x in range(-164, -20, 6): strip(x, -.07, x + 3, .07, "line", .045)
    for s in (-1, 1): strip(-178, s * 4.7 - .06, -62, s * 4.7 + .06, "line", .045)
    for i in range(8): strip(-118 + i * 6, 16, -117.88 + i * 6, 30, "line", .055)
    jersey(-164, -3.4, -158, -3.4); jersey(-158, 3.4, -152, 3.4); jersey(-151, -46.5, -151, -43.5); jersey(-92, -41, -86, -41); jersey(-40, 8, -28, 8); jersey(-40, -8, -28, -8)
    for i in range(12): tyres(-134 + i * .74, -78.9, 5 + i % 2); tyres(-114 + i * .74, -78.9, 6)
    for i in range(6): tyres(-117.5, -50 + i * .74, 4)
    concertina(-178.6, 8, -178.6, 116); concertina(-178.6, -116, -178.6, -8); concertina(-140, -37.5, -128, -38.5); concertina(-115, -50.5, -108, -52)
    for x, y in ((-70, 88), (-69.2, 88.3), (-69.6, 89), (-44, -14), (-43.3, -14.4), (-135, -52), (-24, 40), (-24.8, 40.2), (-150, 10.5), (-106, -75)): tube(x, y, 0, .29, .88, random.choice(("drum", "drum", "drum_r"))); BLOCKED.append((x - .3, y - .3, x + .3, y + .3))
    for i, (x, y, k) in enumerate(((-66, 84, 2), (-64.4, 84.2, 3), (-66.2, 86, 0), (-62.6, 84, 1), (-48, -20, 2), (-27, -34, 1), (-22, 46, 2), (-22, 47.6, 1))): pallet(x, y, i * .13, k)
    water_tower(-108, 98); aerial(-40, 96); generator(-40, -62, .1); generator(-36.6, -62.2, .05); generator(-128, 98)
    for i in range(5): box(-150 + 1.5 * i, 92, 0, 1.25, 1.35, 2.2, "tan"); box(-150 + 1.5 * i, 91.3, .1, .8, .04, 1.95, "grey", block=False); box(-150 + 1.5 * i, 92, 2.2, 1.35, 1.45, .12, "grey", block=False)
    obstacle_course(-92, -114.5); board(-94, -76.5, 0, name="OBSTACLE COURSE"); board(-46, 12, math.pi / 2, name="14 MAP AND COMPASS"); board(-46, 22, math.pi / 2, name="15 MISSION ORDERS"); board(-46, -10, math.pi / 2, name="16 VEST AND PACK"); board(-46, -21, math.pi / 2, name="17 PRISONERS")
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
        if MATS[m][3] in (SOLID, LAMP) or m.startswith("land"): b = len(T); T.extend(P); I.append((b, b + 1, b + 2, b + 3))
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
    nx, ny = (X1 - X0) // 2, (Y1 - Y0) // 2; sky = np.ones((ny, nx), np.float32)               # the ground itself, each 2 m
    for j in range(ny):
        for i in range(nx):
            x, y = X0 + 2 * i + 1, Y0 + 2 * j + 1
            if -200 < x < 30 and abs(y) < 130: p = V((x, y, height(x, y) + .12)); sky[j, i] = .1 + .9 * sum(tree.ray_cast(p, d, 40)[0] is None for d in D[::2]) / 20
    yy, xx = np.mgrid[0:ny, 0:nx]
    for x, y in TREES:
        a, b = int((x - X0) / 2), int((y - Y0) / 2); q = np.s_[max(0, b - 4):b + 5, max(0, a - 4):a + 5]; sky[q] *= 1 - .5 * np.exp(-((xx[q] - a) ** 2 + (yy[q] - b) ** 2) / 5)
    np.save(os.path.join(WORK, "sky.npy"), sky)
    np.save(os.path.join(WORK, "h.npy"), np.array([[height(X0 + i, Y0 + j) for i in range(X1 - X0 + 1)] for j in range(Y1 - Y0 + 1)], np.float32))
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
        x = m.xray
        if n.startswith("land"):
            f = os.path.join(OUT, "terrain", "zm_camp_lm.dds"); os.makedirs(os.path.dirname(f), exist_ok=True)
            if not os.path.exists(f): open(f, "wb").write(open(p, "rb").read())
            im = bpy.data.images.load(f, check_existing=True); x.lmap_0 = im.name; x.uv_light_map = "Light Map"
        x.eshader = sh; x.cshader = "default"; x.gamemtl = "materials\\" + gm; x.uv_texture = "Texture"; x.light_vert_color, x.sun_vert_color, x.hemi_vert_color = ("", "", "Hemi") if n.startswith("land") else ("Light", "Sun", "Hemi"); mats[n] = m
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
        for part in range(0, len(F), 8000):
            f = F[part:part + 8000]; me = bpy.data.meshes.new(m); me.from_pydata([p for q in f for p in q[0]], [], [tuple(range(4 * k, 4 * k + 4)) for k in range(len(f))]); me.update()
            u = me.uv_layers.new(name="Texture"); A = {}
            for c in ("Light", "Sun", "Hemi"): A[c] = me.color_attributes.new(name=c, type="BYTE_COLOR", domain="CORNER")
            lm = me.uv_layers.new(name="Light Map") if m.startswith("land") else None; u = me.uv_layers["Texture"]
            for k, (_, uv, h) in enumerate(f):
                for e in range(4):
                    l = 4 * k + e; u.data[l].uv = uv[e]
                    if lm: lm.data[l].uv = uv[e]
                    A["Light"].data[l].color_srgb = (0, 0, 0, 1); A["Sun"].data[l].color_srgb = (1, 1, 1, 1); A["Hemi"].data[l].color_srgb = (h[e],) * 3 + (1,)
            me.materials.append(mats[m]); ob("v", me, top, "VISUAL", "NORMAL")
    F = [(q, m) for q, m, _, s in FACES if s]; me = bpy.data.meshes.new("cform"); me.from_pydata([p for q, _ in F for p in q], [], [tuple(range(4 * k, 4 * k + 4)) for k in range(len(F))])
    names = sorted({m for _, m in F}); [me.materials.append(mats[n]) for n in names]
    for p, (_, m) in zip(me.polygons, F): p.material_index = names.index(m)
    ob("cform_000", me, sec, "CFORM")
    sun = ob("light_000", bpy.data.lights.new("sun", "SUN"), R["lights"], "LIGHT_DYNAMIC"); x = sun.xray.level; x.controller_id, x.light_type = 1, 3; x.diffuse = x.specular = (1, 1, 1, 1); sun.rotation_euler = (.7, .3, 0)
    open(os.path.join(WORK, "keepout.txt"), "w").write("\n".join("%.1f %.1f %.1f %.1f" % b for b in BLOCKED + FLOORS + [(-15, -74, 5, 74), (-136, -105, -104, -79)] + [(-161, 13 + 15 * i, -131, 23 + 15 * i) for i in range(3)] + [(-147, -35, -133, -25), (-128, -39, -116, -25), (-111, -34, -97, -24), (-146, -64, -134, -52), (-127, -65, -113, -55), (-106, -65, -94, -51)]))
    open(os.path.join(WORK, "blocked.txt"), "w").write("\n".join("%.2f %.2f %.2f %.2f" % b for b in BLOCKED))
    open(os.path.join(WORK, "papers.txt"), "w").write("\n".join("\t{ %d, %.2f, %.2f }," % (x, y, h) for x, y, h in PAPERS))
    open(os.path.join(WORK, "popups.txt"), "w").write("\n".join("\t{ %d, %.2f, %.2f }," % (x, y, h) for x, y, h in POPUPS))
    open(os.path.join(WORK, "lamps.txt"), "w").write("\n".join("\t{ %.1f, %.1f, %.1f, %.2f, %.2f, %.2f, %.1f }," % (a, c, b, *col, reach) for a, b, c, col, reach in LAMPS))
    bpy.context.view_layer.update(); bpy.ops.object.select_all(action="DESELECT"); root.select_set(True); bpy.context.view_layer.objects.active = root
    print("faces", len(FACES), "meshes", len(G), bpy.ops.xray_export.level(directory=OUT))


main()

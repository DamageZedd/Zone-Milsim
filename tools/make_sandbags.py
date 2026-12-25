"""Sandbags of the forward base (F32): python tools/make_sandbags.py
A wall of filled bags, 1.7 m long and 0.8 m high: cover for one who kneels. Texture of the base game by name (prop\\prop_bag).
Model space: X along the wall, Y up, the ground at 0. One bone with one box, fixed by the section (fixed_bones = link).
The material has to be one of the movable kind (objects\\...): a ground material ends the game. This one lets no bullet through."""
import math, os, random, struct

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "00_Core", "gamedata", "meshes", "zm", "zm_sandbags.ogf")
LONG, LAYERS, STEP = 1.7, 5, .155
TEXTURE, MATERIAL = "prop\\prop_bag", b"objects\\concrete_box\0"
z = lambda s: s.encode() + b"\0"
chunk = lambda t, b: struct.pack("<II", t, len(b)) + b
V, I = [], []
# The picture shows whole bags in strips, the seam along the middle: one strip goes over a bag from side to side.
ROUND = (0, .02, .98, 1, .87, .73, .27, .13)


def quad(P, uv, N):                                      # clockwise as seen from outside; N: a normal for each corner
    b = len(V)
    for p, t, n in zip(P, uv, N):
        q = max(1e-6, math.hypot(n[0], n[2])); a = (n[2] / q, 0, -n[0] / q); c = (n[1] * a[2] - n[2] * a[1], n[2] * a[0] - n[0] * a[2], n[0] * a[1] - n[1] * a[0])
        V.append(struct.pack("<14fI", *p, *n, *a, *c, *t, 0))
    I.extend((b, b + 1, b + 2, b, b + 2, b + 3))


def bag(x, y, turn, l=.58, w=.36, h=.17):
    c, s, k = math.cos(turn), math.sin(turn), random.uniform(.94, 1.06); row = random.choice((.03, .345))
    at = lambda a, b, u: (x + a * l / 2 * k * c - b * w / 2 * s, y + u * h, a * l / 2 * k * s + b * w / 2 * c)
    form = [(-1, .30), (-.80, .04), (.80, .04), (1, .30), (1, .68), (.68, 1.02), (-.68, 1.02), (-1, .68)]            # section across the bag
    rows = [(-1, .42, .55), (-.86, .86, .9), (-.5, 1, 1), (0, 1, 1.02), (.5, 1, 1), (.86, .86, .9), (1, .42, .55)]   # along it: place, width, height
    R = [[at(a, b * f, .5 + (u - .5) * g) for b, u in form] for a, f, g in rows]
    turned = lambda b, u: (lambda n: [q / math.hypot(*n) for q in n])((-b * s * .8, (u - .52) * 1.9, b * c * .8))
    N = [turned(b, u) for b, u in form]
    for m in range(len(rows) - 1):
        for i in range(8):
            j = (i + 1) % 8; u0, u1 = .5 + rows[m][0] * .47, .5 + rows[m + 1][0] * .47; v0, v1 = (row + .26 * ROUND[q] for q in (i, j))
            quad([R[m][i], R[m][j], R[m + 1][j], R[m + 1][i]], [(u0, v0), (u0, v1), (u1, v1), (u1, v0)], [N[i], N[j], N[j], N[i]])
    for e, d in ((R[0], -1), (R[-1], 1)):                   # the tied ends
        n = (d * c, 0, d * s)
        for a, b, g, f in ((0, 1, 2, 3), (7, 0, 3, 4), (6, 7, 4, 5)):
            P = [e[a], e[b], e[g], e[f]]; quad(P if d < 0 else P[::-1], [(.1, row), (.3, row), (.3, row + .11), (.1, row + .11)], [n] * 4)


def outside():                                           # every face towards the outside, whatever order its corners were given in
    for k in range(0, len(I), 3):
        A, B, C = (struct.unpack_from("<6f", V[i]) for i in I[k:k + 3]); a, b = [B[i] - A[i] for i in range(3)], [C[i] - A[i] for i in range(3)]
        n = (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])
        if sum(n[i] * (A[3 + i] + B[3 + i] + C[3 + i]) for i in range(3)) < 0: I[k + 1], I[k + 2] = I[k + 2], I[k + 1]


def ogf():
    P = [struct.unpack_from("<3f", v) for v in V]; lo, hi = [min(c) for c in zip(*P)], [max(c) for c in zip(*P)]
    mid = [(a + b) / 2 for a, b in zip(lo, hi)]; half = [(b - a) / 2 for a, b in zip(lo, hi)]; r = math.dist(lo, hi) / 2
    head = lambda t: struct.pack("<BBH10f", 4, t, 0, *lo, *hi, *mid, r); one = (1, 0, 0, 0, 1, 0, 0, 0, 1)
    solid = (half[0] - .04, half[1] - .01, half[2] - .05); obb = struct.pack("<15f", *one, *mid, *solid)
    kid = chunk(0, chunk(1, head(5)) + chunk(2, z(TEXTURE) + z("models\\model")) + chunk(3, struct.pack("<II", 0x12071980, len(V)) + b"".join(V)) + chunk(4, struct.pack("<I%dH" % len(I), len(I), *I)))
    bone = struct.pack("<I", 1) + z("link") + z("") + obb
    ik = struct.pack("<I", 1) + MATERIAL + struct.pack("<HH", 1, 0) + obb + struct.pack("<12f", *(0,) * 12) + struct.pack("<I12f2fI3f", 0, *(0, 0, 1, 1) * 3, 1, 1, 0, 0, 0, 0) + struct.pack("<6ff3f", *(0,) * 6, 400, *mid)
    return chunk(1, head(10)) + chunk(9, kid) + chunk(13, bone) + chunk(16, ik), lo, hi


if __name__ == "__main__":
    random.seed(4); n = int(LONG / .56)
    for k in range(LAYERS):
        for i in range(n - k % 2 + (k % 2)):
            x = (i + .5) / n * LONG - LONG / 2 + (.14 if k % 2 else -.0)
            bag(min(x, LONG / 2 - .29), k * STEP, random.uniform(-.09, .09))
    outside(); b, lo, hi = ogf(); open(OUT, "wb").write(b); print(len(b), "bytes", len(I) // 3, "faces", [round(q, 2) for q in lo], [round(q, 2) for q in hi])

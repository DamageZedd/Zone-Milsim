"""Pop-up target of the Boot Camp: python tools/camp/make_target.py
US army E-type silhouette (19.5 x 40 in) on a lifter. The plate hangs on a hinge that a script drives, the way the game drives its doors
(zm_bootcamp_range.script); torso and head are bones of their own, so a hit says which it was. Vanilla textures by name, no picture of ours.
Model space: the face looks to +Z, the plate falls to -Z, the ground is at 0."""
import os, struct

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "00_Core", "gamedata", "meshes", "zm", "zm_camp_target.ogf")
W, H, NECK, HEAD, T = .495, 1.016, .76, .25, .02          # metres
AXLE = .16                                               # height of the hinge
MATERIAL = b"objects\\large_metal_trash\0"
z = lambda s: s.encode() + b"\0"
chunk = lambda t, b: struct.pack("<II", t, len(b)) + b
PAINT, STEEL = "mtl\\mtl_stena_ch", "mtl\\mtl_walls9a"
BONES = [("link", "", (0, 0, 0)), ("plate", "link", (0, AXLE, 0)), ("head", "plate", (0, NECK, 0))]
SHAPE = [((0, .07, -.06), (.3, .07, .14)), ((0, NECK / 2, 0), (W / 2, NECK / 2, T / 2)), ((0, (H - NECK) / 2, 0), (HEAD / 2, (H - NECK) / 2, T / 2))]
MASS = (60, 6, 1.5)
meshes = {PAINT: ([], []), STEEL: ([], [])}


def face(tex, bone, P, n, metres=1.0):
    """Flat many-cornered face, corners clockwise as seen from outside."""
    V, I = meshes[tex]; b = len(V); a = 0 if abs(n[0]) < .7 else 2
    t = (1, 0, 0) if a == 0 else (0, 0, 1); q = (0, 1, 0) if abs(n[1]) < .7 else (0, 0, 1); v = 1 if abs(n[1]) < .7 else 2
    for p in P: V.append(struct.pack("<14fI", *p, *n, *t, *q, p[a] / metres, -p[v] / metres, bone))
    for k in range(1, len(P) - 1): I.extend((b, b + k, b + k + 1))


def prism(tex, bone, outline, z0, z1, metres=1.0):
    """outline: corners x, y, clockwise as seen from the front (-Z)."""
    face(tex, bone, [(x, y, z0) for x, y in outline], (0, 0, -1), metres); face(tex, bone, [(x, y, z1) for x, y in outline[::-1]], (0, 0, 1), metres)
    for (x, y), (u, w) in zip(outline, outline[1:] + outline[:1]):
        dx, dy = u - x, w - y; k = (dx * dx + dy * dy) ** .5; face(tex, bone, [(u, w, z0), (x, y, z0), (x, y, z1), (u, w, z1)], (-dy / k, dx / k, 0), metres)


def model():
    a, w, e = AXLE, W / 2, HEAD / 2
    prism(PAINT, 1, [(-w, a), (-w, a + NECK - .1), (-w + .06, a + NECK - .02), (-e, a + NECK), (e, a + NECK), (w - .06, a + NECK - .02), (w, a + NECK - .1), (w, a)], -T / 2, T / 2, 2)
    prism(PAINT, 2, [(-e, a + NECK), (-e, a + H - .07), (-e + .06, a + H), (e - .06, a + H), (e, a + H - .07), (e, a + NECK)], -T / 2, T / 2, 2)
    prism(STEEL, 1, [(-.2, a - .02), (-.2, a + .1), (.2, a + .1), (.2, a - .02)], -T / 2 - .03, -T / 2)
    box = lambda x0, y0, z0, x1, y1, z1: prism(STEEL, 0, [(x0, y0), (x0, y1), (x1, y1), (x1, y0)], z0, z1)
    box(-.3, 0, -.2, .3, .035, .08); box(-.3, .035, -.03, -.26, a + .03, .03); box(.26, .035, -.03, .3, a + .03, .03); box(-.12, .035, -.19, .16, .13, -.06)


def ogf():
    model(); P = [struct.unpack_from("<3f", v) for V, _ in meshes.values() for v in V]; lo, hi = [min(c) for c in zip(*P)], [max(c) for c in zip(*P)]
    mid = [(a + b) / 2 for a, b in zip(lo, hi)]; r = sum((b - a) ** 2 for a, b in zip(lo, hi)) ** .5 / 2
    head = lambda t: struct.pack("<BBH10f", 4, t, 0, *lo, *hi, *mid, r)
    kids = b"".join(chunk(i, chunk(1, head(5)) + chunk(2, z(t) + z("models\\model")) + chunk(3, struct.pack("<II", 0x12071980, len(V)) + b"".join(V)) + chunk(4, struct.pack("<I%dH" % len(I), len(I), *I))) for i, (t, (V, I)) in enumerate(meshes.items()))
    one = (1, 0, 0, 0, 1, 0, 0, 0, 1); names, ik = struct.pack("<I", len(BONES)), b""
    for i, (n, parent, pos) in enumerate(BONES):
        obb = struct.pack("<15f", *one, *SHAPE[i][0], *SHAPE[i][1]); names += z(n) + z(parent) + obb
        # shape 1 = box; joint 2 = hinge round X from upright to flat, 0 = rigid
        limits = ((0, 1.5, 1, 1) if i == 1 else (0, 0, 1, 1)) + (0, 0, 1, 1) * 2
        ik += struct.pack("<I", 1) + MATERIAL + struct.pack("<HH", 1, 0) + obb + struct.pack("<12f", *(0,) * 12) + struct.pack("<I12f2fI3f", 2 if i == 1 else 0, *limits, 1, 1, 0, 0, 0, 0)
        ik += struct.pack("<6ff3f", 0, 0, 0, *pos, MASS[i], *SHAPE[i][0])
    return chunk(1, head(10)) + chunk(9, kids) + chunk(13, names) + chunk(16, ik)


if __name__ == "__main__":
    b = ogf(); os.makedirs(os.path.dirname(OUT), exist_ok=True); open(OUT, "wb").write(b); print(len(b), "bytes")

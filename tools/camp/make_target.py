"""Targets of the Boot Camp: python tools/camp/make_target.py. Three models: pop-up, the same in green (a friend, kill house), and one on a rail.
US army E-type silhouette (19.5 x 40 in) on a lifter. The plate hangs on a hinge that a script drives, the way the game drives its doors
(zm_bootcamp_range.script); torso and head are bones of their own, so a hit says which it was. Vanilla textures by name, no picture of ours.
Model space: the face looks to +Z, the plate falls to -Z, the ground is at 0."""
import math, os, struct

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "00_Core", "gamedata", "meshes", "zm")
W, H, NECK, HEAD, T = .495, 1.016, .76, .25, .02          # metres
AXLE = .16                                               # height of the hinge
MATERIAL = b"objects\\large_metal_trash\0"
z = lambda s: s.encode() + b"\0"
chunk = lambda t, b: struct.pack("<II", t, len(b)) + b
PAINT, GREEN, STEEL = "mtl\\mtl_stena_ch", "prop\\prop_color_g", "mtl\\mtl_walls9a"
RAIL, ROLL = 7.0, .12                                     # the carriage runs this far to either side, at this height
RIGID, HINGE, SLIDER = 0, 2, 5
meshes = {}


def face(tex, bone, P, n, metres=1.0):
    """Flat many-cornered face, corners clockwise as seen from outside."""
    V, I = meshes.setdefault(tex, ([], [])); b = len(V); a = 0 if abs(n[0]) < .7 else 2
    t = (1, 0, 0) if a == 0 else (0, 0, 1); q = (0, 1, 0) if abs(n[1]) < .7 else (0, 0, 1); v = 1 if abs(n[1]) < .7 else 2
    for p in P: V.append(struct.pack("<14fI", *p, *n, *t, *q, p[a] / metres, -p[v] / metres, bone))
    for k in range(1, len(P) - 1): I.extend((b, b + k, b + k + 1))


def prism(tex, bone, outline, z0, z1, metres=1.0):
    """outline: corners x, y, clockwise as seen from the front (-Z)."""
    face(tex, bone, [(x, y, z0) for x, y in outline], (0, 0, -1), metres); face(tex, bone, [(x, y, z1) for x, y in outline[::-1]], (0, 0, 1), metres)
    for (x, y), (u, w) in zip(outline, outline[1:] + outline[:1]):
        dx, dy = u - x, w - y; k = (dx * dx + dy * dy) ** .5; face(tex, bone, [(u, w, z0), (x, y, z0), (x, y, z1), (u, w, z1)], (-dy / k, dx / k, 0), metres)


def figure(paint, a, plate, head):
    """The silhouette, its hinge at height a."""
    w, e = W / 2, HEAD / 2
    prism(paint, plate, [(-w, a), (-w, a + NECK - .1), (-w + .06, a + NECK - .02), (-e, a + NECK), (e, a + NECK), (w - .06, a + NECK - .02), (w, a + NECK - .1), (w, a)], -T / 2, T / 2, 2)
    prism(paint, head, [(-e, a + NECK), (-e, a + H - .07), (-e + .06, a + H), (e - .06, a + H), (e, a + H - .07), (e, a + NECK)], -T / 2, T / 2, 2)
    prism(STEEL, plate, [(-.2, a - .02), (-.2, a + .1), (.2, a + .1), (.2, a - .02)], -T / 2 - .03, -T / 2)


def box(bone, x0, y0, z0, x1, y1, z1): prism(STEEL, bone, [(x0, y0), (x0, y1), (x1, y1), (x1, y0)], z0, z1)


# bones: name, parent, place from the parent, turn, box (middle, half size), mass, joint, limits of the joint's axes
PLATE = ((0, NECK / 2, 0), (W / 2, NECK / 2, T / 2)); SKULL = ((0, (H - NECK) / 2, 0), (HEAD / 2, (H - NECK) / 2, T / 2))


def popup(paint):
    meshes.clear(); a = AXLE; figure(paint, a, 1, 2)
    box(0, -.3, 0, -.2, .3, .035, .08); box(0, -.3, .035, -.03, -.26, a + .03, .03); box(0, .26, .035, -.03, .3, a + .03, .03); box(0, -.12, .035, -.19, .16, .13, -.06)
    return ogf([("link", "", (0, 0, 0), (0, 0, 0), ((0, .07, -.06), (.3, .07, .14)), 60, RIGID, ()), ("plate", "link", (0, a, 0), (0, 0, 0), PLATE, 6, HINGE, ((0, 1.5),)),
                ("head", "plate", (0, NECK, 0), (0, 0, 0), SKULL, 1.5, RIGID, ())])


def mover():
    """Two rails on sleepers; the carriage slides. The game's slider always runs along the model's Z, however the bone is turned, so
    everything is built along X like the pop-up and turned a quarter at the end: the face looks to -X, the plate falls to +X."""
    meshes.clear(); a = ROLL + .16; L = RAIL + .6; figure(PAINT, a, 2, 3)
    for s in (-.16, .16): box(0, -L, .05, s - .02, L, .1, s + .02)
    for i in range(9): x = -L + .15 + i * (2 * L - .3) / 8; box(0, x - .09, 0, -.28, x + .09, .05, .28)
    box(1, -.32, ROLL - .02, -.2, .32, ROLL + .04, .2); box(1, -.3, ROLL + .04, -.03, -.26, a + .03, .03); box(1, .26, ROLL + .04, -.03, .3, a + .03, .03); box(1, -.14, ROLL + .04, -.19, .16, a - .03, -.06)
    spin = lambda x, y, w: (-w, y, x)
    for V, _ in meshes.values():
        for k, v in enumerate(V): f = struct.unpack("<14fI", v); V[k] = struct.pack("<14fI", *spin(*f[:3]), *spin(*f[3:6]), *spin(*f[6:9]), *spin(*f[9:12]), *f[12:])
    shape = lambda m, h: (spin(*m), (h[2], h[1], h[0])); fall = ((0, 0), (0, 0), (0, 1.5))
    return ogf([("link", "", (0, 0, 0), (0, 0, 0), shape((0, .04, 0), (L, .04, .28)), 400, RIGID, ()), ("carriage", "link", (0, ROLL, 0), (0, 0, 0), shape((0, .05, 0), (.32, .06, .2)), 25, SLIDER, ((-RAIL, RAIL),)),
                ("plate", "carriage", (0, a - ROLL, 0), (0, 0, 0), shape(*PLATE), 6, HINGE, fall), ("head", "plate", (0, NECK, 0), (0, 0, 0), shape(*SKULL), 1.5, RIGID, ())])


def ogf(bones):
    P = [struct.unpack_from("<3f", v) for V, _ in meshes.values() for v in V]; lo, hi = [min(c) for c in zip(*P)], [max(c) for c in zip(*P)]
    mid = [(a + b) / 2 for a, b in zip(lo, hi)]; r = sum((b - a) ** 2 for a, b in zip(lo, hi)) ** .5 / 2
    head = lambda t: struct.pack("<BBH10f", 4, t, 0, *lo, *hi, *mid, r)
    kids = b"".join(chunk(i, chunk(1, head(5)) + chunk(2, z(t) + z("models\\model")) + chunk(3, struct.pack("<II", 0x12071980, len(V)) + b"".join(V)) + chunk(4, struct.pack("<I%dH" % len(I), len(I), *I))) for i, (t, (V, I)) in enumerate(meshes.items()))
    one = (1, 0, 0, 0, 1, 0, 0, 0, 1); names, ik = struct.pack("<I", len(bones)), b""
    for n, parent, pos, turn, shape, mass, joint, axes in bones:
        obb = struct.pack("<15f", *one, *shape[0], *shape[1]); names += z(n) + z(parent) + obb; limits = ()
        for k in range(3): limits += (*(axes[k] if k < len(axes) else (0, 0)), 1, 1)
        ik += struct.pack("<I", 1) + MATERIAL + struct.pack("<HH", 1, 0) + obb + struct.pack("<12f", *(0,) * 12) + struct.pack("<I12f2fI3f", joint, *limits, 1, 1, 0, 0, 0, 0)
        ik += struct.pack("<6ff3f", *turn, *pos, mass, *shape[0])
    return chunk(1, head(10)) + chunk(9, kids) + chunk(13, names) + chunk(16, ik)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for name, b in (("target", popup(PAINT)), ("friend", popup(GREEN)), ("mover", mover())): open(os.path.join(OUT, "zm_camp_%s.ogf" % name), "wb").write(b); print(name, len(b), "bytes")

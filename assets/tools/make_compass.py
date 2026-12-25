"""The hand-held compass (F31): the US lensatic compass, open, after the maker's photograph and manual.
blender -b --factory-startup -P assets/tools/make_compass.py -- [preview folder]
Millimetres here, metres in the game. x right, y towards the sight, z up; the middle of the dial is the origin of x and y.
Case with lid and lens, bezel, dial and the light tubes are models of their own: zm_f31_compass turns them.
Paint and rubber are the materials of our other devices; only the printed dial has a picture of its own (make_compass_dial.py)."""
import bpy, bmesh, math, os, struct, sys
from mathutils import Matrix, Vector as V
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "00_Core", "gamedata")
OUT = os.path.join(ROOT, "meshes", "dynamics", "zm")
ARG = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
MAT = {"green": ("item\\zm\\zm_mat_od_green", "models\\model", 40), "black": ("item\\zm\\zm_mat_black_rubber", "models\\model", 40), "metal": ("item\\zm\\zm_mat_gunmetal", "models\\model", 40),
       "dial": ("item\\zm\\zm_compass_dial", "models\\model", 0), "glow": ("item\\zm\\zm_compass_dial", "models\\selflight_det", 0)}
PREVIEW = {"green": (.075, .10, .035), "black": (.012, .012, .012), "metal": (.12, .12, .125), "dial": (.8, .8, .75), "glow": (.6, 1, .6)}
CELL = {"white": (.80, .47), "grey": (.80, .60), "clear": (.80, .73), "ink": (.80, .20), "glow": (.80, .33)}        # places of plain colours in the dial's picture
bpy.ops.wm.read_factory_settings(use_empty=True)
for n, c in PREVIEW.items():
    m = bpy.data.materials.new(n); m.use_nodes = True; p = next(x for x in m.node_tree.nodes if x.type == "BSDF_PRINCIPLED"); p.inputs["Base Color"].default_value = (*c, 1); p.inputs["Roughness"].default_value = .38 if n == "green" else .5
coll = bpy.context.scene.collection


def obj(name, bm, mat, bevel=0, seg=2, cell=None, smooth=40):
    me = bpy.data.meshes.new(name); bm.normal_update(); bm.to_mesh(me); bm.free(); me.materials.append(bpy.data.materials[mat]); o = bpy.data.objects.new(name, me); coll.objects.link(o)
    if bevel: b = o.modifiers.new("b", "BEVEL"); b.width = bevel; b.segments = seg; b.limit_method = "ANGLE"; b.angle_limit = math.radians(35); b.harden_normals = False
    o["cell"] = cell or ""; o["smooth"] = smooth
    return o
def prism(pts, z0, z1):                                       # a flat outline, given counter-clockwise, raised from z0 to z1
    bm = bmesh.new(); a = [bm.verts.new((x, y, z0)) for x, y in pts]; b = [bm.verts.new((x, y, z1)) for x, y in pts]; n = len(pts)
    bm.faces.new(a[::-1]); bm.faces.new(b)
    for i in range(n): bm.faces.new((a[i], a[(i + 1) % n], b[(i + 1) % n], b[i]))
    return bm
def box(x, y, z, w, d, h):  return prism([(x - w / 2, y - d / 2), (x + w / 2, y - d / 2), (x + w / 2, y + d / 2), (x - w / 2, y + d / 2)], z, z + h)
def arc(cx, cy, r, a, b, n=24): return [(cx + r * math.cos(math.radians(a + (b - a) * i / n)), cy + r * math.sin(math.radians(a + (b - a) * i / n))) for i in range(n + 1)]
def lathe(prof, n=96, closed=True):                           # (r, z) round the z axis, the outline counter-clockwise in (r, z)
    bm = bmesh.new(); rows = []
    for r, z in prof: rows.append([bm.verts.new((0, 0, z))] if r < 1e-6 else [bm.verts.new((r * math.cos(6.283185307 * i / n), r * math.sin(6.283185307 * i / n), z)) for i in range(n)])
    pairs = list(zip(rows, rows[1:])) + ([(rows[-1], rows[0])] if closed else [])
    for a, b in pairs:
        if len(a) == len(b) == 1: continue
        for i in range(n):
            j = (i + 1) % n; q = [a[i % len(a)], a[j % len(a)], b[j % len(b)], b[i % len(b)]]; q = [v for k, v in enumerate(q) if v not in q[:k]]
            if len(q) > 2: bm.faces.new(q)
    return bm
def rod(pts, r, n=12):                                        # a round wire along points
    bm = bmesh.new(); P = [V(p) for p in pts]; rows = []; up = V((0, 0, 1))
    for i, p in enumerate(P):
        t = (P[min(i + 1, len(P) - 1)] - P[max(i - 1, 0)]).normalized(); s = t.cross(up if abs(t.dot(up)) < .95 else V((0, 1, 0))).normalized(); w = s.cross(t)
        if rows and s.dot(ls) < 0: s, w = -s, -w
        ls = s; rows.append([bm.verts.new(p + r * (math.cos(6.2831853 * k / n) * s + math.sin(6.2831853 * k / n) * w)) for k in range(n)])
    for a, b in zip(rows, rows[1:]):
        for k in range(n): bm.faces.new((a[k], a[(k + 1) % n], b[(k + 1) % n], b[k]))
    bm.faces.new(rows[0][::-1]); bm.faces.new(rows[-1]); bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm
def smooth_path(pts, k=6):                                    # Catmull-Rom
    P = [V(p) for p in pts]; P = [2 * P[0] - P[1]] + P + [2 * P[-1] - P[-2]]; o = []
    for a, b, c, d in zip(P, P[1:], P[2:], P[3:]):
        for i in range(k): t = i / k; o.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    return o + [P[-2]]
def text(name, s, size, h, mat, m):                           # raised letters
    c = bpy.data.curves.new(name, "FONT"); c.body = s; c.size = size; c.extrude = h; c.align_x = "CENTER"; c.align_y = "CENTER"; c.resolution_u = 3
    o = bpy.data.objects.new(name, c); coll.objects.link(o); bpy.context.view_layer.update(); me = bpy.data.meshes.new_from_object(o); bpy.data.objects.remove(o); bm = bmesh.new(); bm.from_mesh(me); bm.transform(m)
    return obj(name, bm, mat, smooth=30)
def cut(o, *tools):
    for t in tools: b = o.modifiers.new("c", "BOOLEAN"); b.operation = "DIFFERENCE"; b.solver = "EXACT"; b.object = t; t.hide_render = True; t["tool"] = 1
    if any(m.type == "BEVEL" for m in o.modifiers):           # the rounding comes last
        bpy.context.view_layer.objects.active = o
        with bpy.context.temp_override(object=o, active_object=o): bpy.ops.object.modifier_move_to_index(modifier="b", index=len(o.modifiers) - 1)
    return o
def move(o, m): o.data.transform(m); return o


def scale_flange(sign, y0, y1, first, labels, m):
    """The map ruler down one side: a sloping edge with raised strokes, 1:50 000, one stroke = 100 m = 2 mm."""
    bm = bmesh.new(); pr = [(-22, 0), (-33.2, 0), (-33.2, 1.5), (-29.2, 5.0), (-22, 5.0)]
    a, b = [[bm.verts.new((x, y, z)) for x, z in pr] for y in (y0, y1)]
    bm.faces.new(a); bm.faces.new(b[::-1])
    for i in range(len(pr)): j = (i + 1) % len(pr); bm.faces.new((a[j], a[i], b[i], b[j]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.transform(m); out = [obj("flange", bm, "green", .5, 3)]
    s = V((4.0, 0, 3.5)).normalized(); st = bmesh.new(); k = first; y = y0 + 1.6
    while y < y1 - .8:
        L = 4.2 if k % 10 == 0 else 3.4 if k % 5 == 0 else 2.6; q = box(0, 0, 0, .5, L, .42); q.transform(Matrix.Rotation(math.radians(90), 4, "Z")); q.transform(Matrix.Translation((L / 2, 0, 0))); q.transform(Matrix.Rotation(-math.atan2(s.z, s.x), 4, "Y")); q.transform(Matrix.Translation((-33.0, y, 1.62)))
        me = bpy.data.meshes.new("t"); q.to_mesh(me); q.free(); st.from_mesh(me); k += 1; y += 2
    st.transform(m); out.append(obj("strokes", st, "green", smooth=30))
    for t, yy, xx, size in labels: out.append(text("n" + t, t, size, .3, "green", m @ Matrix.Translation((xx, yy, 5.08)) @ Matrix.Rotation(math.radians(-90 if sign > 0 else 90), 4, "Z")))
    return out


def lugs(y, z, m, xs, w, r=3.1):                              # ears of a hinge round an x axis
    out = []
    for x in xs:
        bm = lathe([(0, -w / 2), (r, -w / 2), (r, w / 2), (0, w / 2)], 28, False); bm.transform(Matrix.Rotation(math.radians(90), 4, "Y")); bm.transform(m @ Matrix.Translation((x, y, z))); out.append(obj("lug", bm, "green", .35))
    return out


# Lid and lens plate are models of their own with the origin in their hinge. 0 degrees: the lid lies flat in front, in one line with
# the base; the lens plate lies on the crystal. The script turns them up from there. HINGE, REAR: where the hinges are in the case.
HINGE, REAR = (0, 33.0, 11.6), (0, -33.0, 12.4)
DROP = Matrix.Translation((0, 0, -10.4))                       # the lid hangs this far below its hinge when open, above it when closed
LID = Matrix.Identity(4) @ DROP


def case():
    I = Matrix.Identity(4); P = []
    plate = [(-24, -29), (24.5, -29)] + arc(16, -18, 11, -50, 0, 8)[1:] + arc(16, 18, 11, 0, 50, 8) + [(20, 30.5), (-24, 30.5)]
    P.append(obj("plate", prism(plate, 0, 3.2), "green", .8, 3)); P += scale_flange(1, -30.5, 31, 0, [("0", -28.0, -26.6, 3.4), ("2000", 9.6, -27.75, 2.5), ("1:50000", 23.5, -23.4, 2.9)], I)
    P.append(obj("body", lathe([(0, 0), (25.6, 0), (26.6, 1.2), (26.6, 7.6), (25.9, 8.6), (25.2, 9.4), (25.2, 11.4), (22.9, 11.4), (22.9, 8.2), (0, 8.2)], 96, False), "green", smooth=35))
    for a in (-128, -52, 40, 140): bm = box(0, 0, 2.2, 5.2, 4.4, 4.6); bm.transform(Matrix.Translation((26.6 * math.cos(math.radians(a)), 26.6 * math.sin(math.radians(a)), 0)) @ Matrix.Rotation(math.radians(a + 90), 4, "Z")); P.append(obj("boss", bm, "green", 1.2, 3))
    P.append(obj("well", lathe([(22.9, 8.3), (22.9, 11.4), (22.6, 11.6), (22.6, 8.3), (0, 8.3)], 72, False), "dial", cell="white", smooth=35))
    # front hinge: two arms of the case, the lid's arms inside them, the pin
    for x in (-14.6, 14.6): P.append(obj("arm", prism([(x - 2, 24), (x + 2, 24), (x + 2, 33), (x - 2, 33)], 1, 12), "green", .8, 3))
    P += lugs(33, 11.6, I, (-14.6, 14.6), 4.0, 3.3)
    pin = lathe([(0, -17.4), (1.35, -17.4), (1.35, 17.4), (0, 17.4)], 20, False); pin.transform(Matrix.Translation((0, 33, 11.6)) @ Matrix.Rotation(math.radians(90), 4, "Y")); P.append(obj("pin", pin, "green", .2))
    for x in (-17.2, 17.2): bm = lathe([(0, -.5), (1.9, -.5), (1.9, .5), (.9, .8), (0, .8)], 20, False); bm.transform(Matrix.Translation((x, 33, 11.6)) @ Matrix.Rotation(math.radians(90 if x > 0 else -90), 4, "Y")); P.append(obj("rivet", bm, "metal", smooth=30))
    # rear block, lens plate, thumb loop
    P.append(obj("block", prism([(-12, -36.5), (12, -36.5), (12, -26), (-12, -26)], .4, 7.4), "green", .9, 3))
    for x in (-12.8, 12.8):
        bm = lathe([(0, -1.4), (2.3, -1.4), (2.3, 1.1), (1.7, 1.6), (0, 1.6)], 24, False); bm.transform(Matrix.Translation((x, -33.2, 4.4)) @ Matrix.Rotation(math.radians(90 if x > 0 else -90), 4, "Y")); P.append(obj("pivot", bm, "black", smooth=30))
    for x in (-9.6, 9.6): P.append(obj("ear", prism([(x - 1.6, -36), (x + 1.6, -36), (x + 1.6, -30), (x - 1.6, -30)], 7, 13.8), "green", .7, 3))
    ax = lathe([(0, -12), (.95, -12), (.95, 12), (0, 12)], 18, False); ax.transform(Matrix.Translation(REAR) @ Matrix.Rotation(math.radians(90), 4, "Y")); P.append(obj("axle", ax, "metal", .2))
    half = [(12.6, -33.2, 4.4), (13.6, -41, 3.2), (14.2, -50, 1.6), (13.4, -56, .4), (10.4, -60.4, -.6), (5.6, -62.8, -1.2), (0, -63.4, -1.4)]      # swung back and open: the thumb goes through it
    P.append(obj("thumb loop", rod(smooth_path(half + [(-x, y, z) for x, y, z in half[-2::-1]]), .85, 12), "black", smooth=60))
    # index line, etched into the crystal: from the edge to the middle
    P.append(obj("index", box(0, 11.3, 17.32, .24, 21.6, .05), "dial", cell="ink"))
    return P


def lens():                                                     # flat on the crystal: y runs along the plate, z up
    P = []; Z = 6.6
    P.append(obj("foot", prism([(-7.6, -1.6), (7.6, -1.6), (7.6, 1.6), (-7.6, 1.6)], -1.2, Z + .5), "black", .5, 3)); P += [obj("roll", move_bm(lathe([(0, -7.6), (2.0, -7.6), (2.0, 7.6), (0, 7.6)], 24, False), Matrix.Rotation(math.radians(90), 4, "Y")), "black", .3)]
    out = [(-6.6, -1.4), (6.6, -1.4), (6.6, 6), (9.0, 9)] + arc(0, 16.7, 11.2, -28, 208, 40) + [(-9.0, 9), (-6.6, 6)]; T = Matrix.Translation((0, 0, Z))
    p = obj("lens plate", move_bm(prism(out, -.55, .55), T), "black", .16); hole = obj("t", move_bm(lathe([(0, -4), (5.3, -4), (5.3, 4), (0, 4)], 40, False), T @ Matrix.Translation((0, 16.1, 0))), "black"); groove = obj("t", move_bm(box(0, 26.3, -3, .9, 7.6, 6), T), "black"); P.append(cut(p, hole, groove))
    P.append(obj("lens ring", move_bm(lathe([(5.3, -.7), (6.1, -.7), (6.1, .7), (5.3, .7)], 40), T @ Matrix.Translation((0, 16.1, 0))), "black", .15)); return P


def move_bm(bm, m): bm.transform(m); return bm


def lid():
    P = []; R, D = 26.4, 9.0; cy = 30.4                        # the dish: open towards the eye
    dish = lathe([(0, 0), (R - 1.6, 0), (R, 1.8), (R, D), (R - 1.5, D), (R - 1.5, 2.6), (R - 2.6, 1.6), (0, 1.6)], 96, False); o = obj("dish", move_bm(dish, LID @ Matrix.Translation((0, cy, -1.2))), "green", smooth=35)
    slot = obj("t", move_bm(prism(arc(0, cy + 10.6, 2.7, 0, 180, 10) + arc(0, cy - 8.4, 2.7, 180, 360, 10), -9, 9), LID), "green"); gap = obj("t", move_bm(box(0, cy + 27, -.2, 16.4, 14, 14), LID), "green"); P.append(cut(o, slot, gap))
    # the square head round the upper light tube
    head = obj("head", move_bm(box(0, cy + 25.0, -1.45, 20, 17, D + 1.25), LID), "green", .9, 3); inside = obj("t", move_bm(box(0, cy + 22.6, .5, 16.6, 18.4, 20), LID), "green"); notch = obj("t", move_bm(box(0, cy + 33.6, D - 1.4, .9, 5, 4), LID), "green"); P.append(cut(head, inside, notch, slot))
    P.append(obj("frame", move_bm(prism(arc(0, cy + 10.6, 3.6, 0, 180, 12) + arc(0, cy - 8.4, 3.6, 180, 360, 12), .2, 1.1), LID), "green", .3)); cut(P[-1], slot)
    P.append(obj("wire", move_bm(rod([(0, cy - 13.5, .9), (0, cy + 15.5, .9)], .14, 8), LID), "black"))
    for y in (cy - 14.6, cy + 16.8): P.append(obj("tube bed", move_bm(prism(arc(0, y + 2.6, 2.2, 0, 180, 10) + arc(0, y - 2.6, 2.2, 180, 360, 10), .2, .95), LID), "black", .25))
    # ruler, 4000 and 5000; the lower corner plate; arms to the hinge
    P += scale_flange(-1, 5.5, 58.5, 32, [("4000", 21.5, -27.75, 2.5), ("5000", 41.5, -27.75, 2.5), ("METERS", 11.0, -27.75, 2.3)], LID @ Matrix.Translation((0, 0, -1.2)))
    cut(P[-5], obj("t", move_bm(lathe([(0, -20), (R - .7, -20), (R - .7, 20), (0, 20)], 96, False), LID @ Matrix.Translation((0, cy, 0))), "green"))      # the ruler ends in the wall of the dish
    P.append(obj("corner", move_bm(prism([(-24, 6.4), (21, 6.4), (24.2, 18), (-24, 24)], -1.0, .2), LID), "green", .5)); cut(P[-1], slot)
    for x in (-10.4, 10.4): P.append(obj("lid arm", move_bm(prism([(x - 2, 0), (x + 2, 0), (x + 2.6, 5.4), (x - 2.6, 5.4)], -1.2, 12.0), LID), "green", .7, 3))
    P += lugs(0, 0, Matrix.Identity(4), (-10.4, 10.4), 4.0, 3.0)
    return P


def bezel():
    P = [obj("bezel", lathe([(22.7, 11.5), (26.3, 11.5), (26.3, 15.2), (25.9, 15.9), (24.2, 18.4), (23.4, 18.8), (22.7, 18.5)], 120), "black", smooth=38)]
    kn = bmesh.new()
    for i in range(120):                                       # 120 teeth: 3 degrees each
        t = box(0, 0, 11.9, .72, .7, 3.0); t.transform(Matrix.Rotation(math.radians(i * 3), 4, "Z") @ Matrix.Translation((0, 26.45, 0))); me = bpy.data.meshes.new("k"); t.to_mesh(me); t.free(); kn.from_mesh(me)
    P.append(obj("teeth", kn, "black", smooth=20)); return P


def dial():                                                    # nothing on it may reach the red numbers: they begin 13.4 from the middle
    P = [obj("card", lathe([(0, 12.0), (21.4, 12.0), (21.4, 12.5), (0, 12.5)], 96, False), "dial", cell="dial", smooth=30)]
    P.append(obj("magnet", prism([(-2.2, -12.4), (2.2, -12.4), (2.2, -4), (3.6, 0), (2.2, 4), (2.2, 7), (-2.2, 7), (-2.2, 4), (-3.6, 0), (-2.2, -4)], 12.5, 13.1), "dial", .15, cell="grey"))
    P.append(obj("north", prism([(0, 12.8), (-3.6, 5.0), (3.6, 5.0)], 13.1, 13.4), "dial", cell="ink"))
    for x in (-9.6, 9.6): P.append(obj("tile", box(x, 0, 12.5, 6.4, 6.4, .7), "dial", .2, cell="letter"))
    P.append(obj("hub", lathe([(0, 12.6), (4.2, 12.6), (4.2, 13.9), (3.4, 14.5), (2.4, 14.6), (2.2, 15.7), (1.4, 16.2), (0, 16.4)], 40, False), "dial", cell="clear", smooth=35)); return P


def tube(x, y, z, L, m, along="y", r=.42):
    a, b = ((x, y - L / 2, z), (x, y + L / 2, z)) if along == "y" else ((x - L / 2, y, z), (x + L / 2, y, z)); return obj("light", move_bm(rod([a, b], r, 10), m), "glow", cell="glow", smooth=60)
def lights():                                                  # seven: arrow, E, W, bezel, two in the lid, and one beside the dial
    I = Matrix.Identity(4); cy = 30.4
    return {"lid_light": [tube(0, cy - 14.6, 1.25, 3.6, LID), tube(0, cy + 16.8, 1.25, 3.6, LID)], "case_light": [tube(-15.7, 15.7, 9.2, 3.0, I)], "bezel_light": [tube(0, 20.6, 17.5, 4.0, I)],
            "dial_light": [tube(0, 7.9, 13.55, 4.2, I), tube(-9.6, -2.5, 13.25, 4.2, I, "x", .3), tube(9.6, -2.5, 13.25, 4.2, I, "x", .3)]}


# ---------------------------------------------------------------- export
def z(s): return s.encode() + b"\0"
def chunk(t, b): return struct.pack("<II", t, len(b)) + b
def uvs(o, mat, co, no):
    c = o["cell"]
    if c == "dial": return (.375 + co.x / 21.4 * .372, .375 - co.y / 21.4 * .372) if no.z > .9 else CELL["white"]
    if c == "letter":
        k = .905 if co.x < 0 else .80
        return (k + ((co.x + 9.6) if co.x < 0 else (co.x - 9.6)) / 6.4 * .09, .90 - co.y / 6.4 * .09) if no.z > .9 else CELL["glow"]
    if c: return CELL[c]
    s = MAT[mat][2]; a = max(range(3), key=lambda i: abs(no[i])); p = [co[i] / s for i in range(3) if i != a]; return p[0], 1 - p[1]
def gather(objs):
    dg = bpy.context.evaluated_depsgraph_get(); by = {}
    for o in objs:
        e = o.evaluated_get(dg); me = e.to_mesh(); bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.triangulate(bm, faces=bm.faces); lim = math.cos(math.radians(o["smooth"])); mat = o.data.materials[0].name; Vs, Is, seen = by.setdefault(mat, ([], [], {})); bm.normal_update()
        for f in bm.faces:
            if f.calc_area() < 1e-7: continue
            idx = []
            for v in f.verts:
                n = V((0, 0, 0))
                for g in v.link_faces:
                    if g.normal.dot(f.normal) >= lim: n += g.normal * g.calc_area()
                n = n.normalized() if n.length > 0 else f.normal; u = uvs(o, mat, v.co, f.normal); key = (o.name, *(round(x, 4) for x in v.co), *(round(x, 2) for x in n), round(u[0], 4), round(u[1], 4))
                if key not in seen: seen[key] = len(Vs); Vs.append(((v.co.x / 1000, v.co.z / 1000, v.co.y / 1000), (n.x, n.z, n.y), u))
                idx.append(seen[key])
            Is += [idx[0], idx[2], idx[1]]
        bm.free(); e.to_mesh_clear()
    return by
def save(name, objs):
    by = gather(objs); allv = [v[0] for Vs, _, _ in by.values() for v in Vs]; lo = [min(p[i] for p in allv) for i in range(3)]; hi = [max(p[i] for p in allv) for i in range(3)]; cen = [(a + b) / 2 for a, b in zip(lo, hi)]; rad = max(math.dist(cen, p) for p in allv) + .0005
    head = lambda ty: struct.pack("<BBH10f", 4, ty, 0, *lo, *hi, *cen, rad); kids = b""; tri = 0
    for n, (mat, (Vs, Is, _)) in enumerate(by.items()):
        assert len(Vs) < 65535, (name, mat, len(Vs)); tri += len(Is) // 3; vb = [struct.pack("<II", 1, len(Vs))]
        for p, nn, t in Vs:
            tg = V((nn[2], 0, -nn[0])).normalized() if abs(nn[1]) < .99 else V((1, 0, 0)); bn = V(nn).cross(tg); vb.append(struct.pack("<14fI", *p, *nn, *tg, *bn, *t, 0))
        kids += chunk(n, chunk(1, head(5)) + chunk(2, z(MAT[mat][0]) + z(MAT[mat][1])) + chunk(3, b"".join(vb)) + chunk(4, struct.pack("<I%dH" % len(Is), len(Is), *Is)))
    half = [(b - a) / 2 for a, b in zip(lo, hi)]; bone = z("link") + z("") + struct.pack("<15f", 1, 0, 0, 0, 1, 0, 0, 0, 1, *cen, *half)
    ik = struct.pack("<I", 1) + z("default_object") + b"\0" * 112 + struct.pack("<I", 0) + b"\0" * 48 + struct.pack("<2f", 0, 0) + struct.pack("<I3f", 0, 0, 0, 0) + b"\0" * 24 + struct.pack("<4f", 1, *cen)
    open(os.path.join(OUT, "zm_compass_%s.ogf" % name), "wb").write(chunk(1, head(10)) + chunk(9, kids) + chunk(13, struct.pack("<I", 1) + bone) + chunk(16, ik)); print("MODEL", name, tri, "faces", [round((b - a) * 1000, 1) for a, b in zip(lo, hi)], "mm")


parts = {"case": case(), "lid": lid(), "lens": lens(), "bezel": bezel(), "dial": dial(), **lights()}
bpy.context.view_layer.update()
for n, o in parts.items(): save(n, o)
for L in parts.values():                                      # shapes as they are now: the cutters stay behind when a part turns
    for o in L: me = bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get())); o.modifiers.clear(); o.data = me
if ARG:
    sc = bpy.context.scene; img = os.path.join(ROOT, "textures", "item", "zm", "zm_compass_dial.dds"); m = bpy.data.materials["dial"]; nt = m.node_tree; p = next(x for x in nt.nodes if x.type == "BSDF_PRINCIPLED")
    t = nt.nodes.new("ShaderNodeTexImage"); t.image = bpy.data.images.load(os.path.join(ARG[0], "dial.png")); nt.links.new(t.outputs["Color"], p.inputs["Base Color"])
    for L in parts.values():
        for o in L:
            if o.data.materials[0].name != "dial": continue
            me = o.data; u = me.uv_layers.new(name="u")
            for f in me.polygons:
                for li in f.loop_indices: a = uvs(o, "dial", me.vertices[me.loops[li].vertex_index].co, f.normal); u.data[li].uv = (a[0], 1 - a[1])
    for o in coll.objects:
        if o.get("tool"): o.hide_viewport = True; o.hide_render = True
        elif o.type == "MESH": o.data.polygons.foreach_set("use_smooth", [False] * len(o.data.polygons))
    w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (.75, .78, .82, 1); w.node_tree.nodes["Background"].inputs[1].default_value = .7
    l = bpy.data.lights.new("s", "AREA"); l.energy = 260000; l.size = 120; lo = bpy.data.objects.new("s", l); lo.location = (-160, -120, 260); coll.objects.link(lo); lo.rotation_euler = (V((0, 0, 0)) - lo.location).to_track_quat("-Z", "Y").to_euler()
    sc.render.engine = "CYCLES"; sc.cycles.samples = 20; sc.cycles.use_denoising = True; sc.render.resolution_x, sc.render.resolution_y = 960, 720; sc.view_settings.view_transform = "Standard"
    cam = bpy.data.cameras.new("c"); co = bpy.data.objects.new("c", cam); coll.objects.link(co); sc.camera = co; cam.clip_end = 5000; cam.lens = 70
    def pose(lid_up, lens_up):
        for names, at, up in ((("lid", "lid_light"), HINGE, lid_up), (("lens",), REAR, lens_up)):
            for n in names:
                for o in parts[n]: o.matrix_world = Matrix.Translation(at) @ Matrix.Rotation(math.radians(up), 4, "X")
    for n, up, le, loc, at in (("a", 85, 118, (-175, -190, 170), (-2, 2, 18)), ("b", 0, 125, (-60, -170, 210), (0, 24, 5)), ("c", 180, 0, (-150, -170, 120), (0, 0, 8)), ("d", 180, 60, (230, -60, 40), (0, 0, 12))):
        pose(up, le)
        co.location = loc; co.rotation_euler = (V(at) - V(loc)).to_track_quat("-Z", "Y").to_euler(); sc.render.filepath = os.path.join(ARG[0], "compass_%s.png" % n); bpy.ops.render.render(write_still=True)

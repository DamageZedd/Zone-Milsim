# Measures the lens every scope draws its reticle on and writes zm_f05_lens_data.script
# python assets/tools/find_lenses.py C:/GAMMA "profile name"   (needs numpy; reads models only)
# Row: bone, centre of the reticle x y z (metres, bone space), metres per lens-width of the reticle picture.
import os, struct, sys
import numpy as np
A = sys.argv; HERE = os.path.dirname(os.path.abspath(__file__))
src = open(os.path.join(HERE, "find_turrets.py"), encoding="utf-8").read()
exec(src[:src.index("def job(a):")])
UV = {60: 48, 64: 56, 70: 62, 76: 68}
STRIDE = {0x12071980: 60, 1: 60, 0x240e3300: 64, 2: 64, 3: 70, 4: 76}


def uvs(p):
    """Texture coordinates of each mesh, in the order load() gives them."""
    d = open(p, "rb").read(); out = []
    for t, a, b in chunks(d):
        if t != 9: continue
        for _, x, y in chunks(d, a, b):
            uv = None
            for t2, x2, y2 in chunks(d, x, y):
                if t2 == 3:
                    f, n = struct.unpack_from("<II", d, x2); st = STRIDE[f]
                    uv = np.frombuffer(d, np.uint8, n * st, x2 + 8).reshape(n, st)[:, UV[st]:UV[st] + 8].copy().view("<f4")
            out.append(uv)
    return out


def lens(p):
    o = load(p); U = uvs(p); names = [b[0] for b in o["bones"]]; W = world(o["bones"], binds(p, o["bones"]))
    for m, uv in zip(o["meshes"], U):
        if "v" not in m or uv is None or "scope_reticle" not in m["sh"].lower(): continue
        P = m["v"][:, :3]
        M, *_ = np.linalg.lstsq(np.c_[uv, np.ones(len(uv))], P, rcond=None)      # place on the lens for each u, v
        if np.abs(np.c_[uv, np.ones(len(uv))] @ M - P).max() > 0.004: continue
        size = (np.linalg.norm(M[0]) + np.linalg.norm(M[1])) / 2
        bone = int(np.bincount(m["v"][:, 3].astype(int)).argmax())
        c = np.append(np.array([.5, .5, 1]) @ M, 1) @ np.linalg.inv(W[bone])
        if 0.004 < size < 0.2: return names[bone], [round(float(q), 4) for q in c[:3]], round(float(size), 5)


if __name__ == "__main__":
    rows, bad = [], 0
    for k, p in sorted(index().items()):
        try: r = lens(p)
        except Exception: bad += 1; continue
        if r: rows.append('\t["%s"] = "%s %s %s %s %s",' % (k[:-8].replace("\\", "/"), r[0], *r[1], r[2]))
    out = os.path.join(HERE, "../../00_Core/gamedata/scripts/zm_f05_lens_data.script")
    head = '''--[[
	Zone Milsim - F05 lens sizes (zm_f05_lens_data)
	The lens each weapon model draws its reticle on, measured by assets/tools/find_lenses.py.
	Generated, do not edit by hand. Key: HUD model without "_hud.ogf". Value: bone, centre
	x y z (metres, bone space), width of the lens picture (metres).
--]]

D = {
'''
    open(out, "w", encoding="ascii", newline="\r\n").write(head + "\n".join(rows) + "\n}\n")
    print(len(rows), "lenses,", bad, "models not readable")

"""Draws the bullet holes of zm_f05_impacts: a dark hole, a chipped rim, a few cracks.
Own drawings, nothing taken from the game. Run from the repo root: python tools/make_holes.py"""
import struct
import numpy as np

N, OUT = 128, "00_Core/gamedata/textures/wm/"
# name: hole colour, rim colour, rim strength, crack strength, how ragged
# The engine lays them over the wall as wall * texture * 2: 128 leaves it as it is, less darkens it.
KINDS = {
    "concrete": ((8, 8, 9), (222, 220, 214), 0.95, 0.7, 0.30),
    "brick": ((10, 6, 5), (225, 178, 152), 0.95, 0.5, 0.32),
    "asphalt": ((5, 5, 6), (222, 222, 222), 0.90, 0.6, 0.28),
    "ground": ((6, 5, 4), (74, 62, 50), 0.90, 0.0, 0.45),
    "wood": ((8, 6, 4), (228, 198, 148), 0.95, 0.6, 0.38),
    "metal": ((5, 5, 6), (226, 229, 235), 0.90, 0.0, 0.10),
}


def ring_noise(rng, a, octaves):
    v = np.zeros_like(a)
    for k in octaves:
        v += rng.normal() / np.sqrt(k) * np.cos(k * a + rng.uniform(0, 6.28))
    return v


def step(x, lo, hi):
    t = np.clip((x - lo) / (hi - lo), 0, 1)
    return t * t * (3 - 2 * t)


def draw(kind, seed):
    hole, rim, rim_a, crack_a, ragged = KINDS[kind]
    rng = np.random.default_rng(seed)
    y, x = np.mgrid[0:N, 0:N]
    x, y = (x - N / 2 + 0.5) / (N / 2), (y - N / 2 + 0.5) / (N / 2)
    if kind == "wood":
        x = x * 1.7                        # splinters run along the grain
    r, a = np.hypot(x, y), np.arctan2(y, x)
    r_hole = 0.32 * (1 + 0.35 * ragged * ring_noise(rng, a, (3, 5, 8, 13)))
    r_rim = 0.64 * (1 + 0.45 * ragged * ring_noise(rng, a, (2, 3, 5, 7, 11, 17)))
    core = 1 - step(r, r_hole * 0.85, r_hole * 1.1)
    chip = 1 - step(r, r_rim * 0.88, r_rim)
    grain = rng.normal(0, 1, (N // 4, N // 4)).repeat(4, 0).repeat(4, 1) * 9 + rng.normal(0, 7, (N, N))
    shade = 1 - 0.35 * step(-(x * 0.6 + y), -0.1, 0.5) * chip          # lit from above
    col = np.stack([np.clip(rim[c] * shade + grain, 0, 255) for c in range(3)], -1)
    alpha = chip * rim_a
    if crack_a:
        for _ in range(6):
            ang, bend = rng.uniform(-3.14, 3.14), rng.normal(0, 0.5)
            d = np.abs((a - ang - bend * r + 3.14159) % 6.28318 - 3.14159) * r
            c = (1 - step(d, 0.004, 0.022)) * (1 - step(r, 0.6, rng.uniform(0.75, 0.97))) * (r > 0.2) * crack_a
            dark = c > alpha * (r > r_rim * 0.95)
            for k in range(3):
                col[..., k] = np.where(dark & (r > r_rim * 0.9), 30, col[..., k])
            alpha = np.maximum(alpha, c)
    for k in range(3):
        col[..., k] = col[..., k] * (1 - core) + hole[k] * core
    alpha = np.maximum(alpha, core)
    alpha *= 1 - step(np.hypot(*np.mgrid[-1:1:N * 1j, -1:1:N * 1j]), 0.93, 0.99)
    col = 128 + (col - 128) * alpha[..., None]
    return np.dstack([col, alpha * 255]).astype(np.float32)


def save_dds(path, img, levels=99):
    """levels: how many smaller copies at most. The exe picks one by the size on the screen, and in the
    small copies of a wide sheet the hole is gone."""
    mips, m = [], img
    while True:
        mips.append(np.clip(m, 0, 255).astype(np.uint8)[..., [2, 1, 0, 3]].tobytes())
        if m.shape[0] == 1 or len(mips) == levels:
            break
        p = m.copy()
        w = p[..., 3:4] / 255 + 1e-4       # colours weighted by alpha, else the edge turns grey
        s = lambda q: q[0::2, 0::2] + q[1::2, 0::2] + q[0::2, 1::2] + q[1::2, 1::2]
        m = np.dstack([s(p[..., :3] * w) / s(w), s(p[..., 3:4]) / 4])
    size = img.shape[0]
    head = struct.pack("<7I44x", 124, 0x2100F, size, size, size * 4, 0, len(mips))
    head += struct.pack("<8I", 32, 0x41, 0, 32, 0xFF0000, 0xFF00, 0xFF, 0xFF000000)
    head += struct.pack("<5I", 0x401008, 0, 0, 0, 0)
    with open(path, "wb") as f:
        f.write(b"DDS " + head + b"".join(mips))


def pad(img, times, size):
    """The same hole in the middle of an empty sheet `times` as wide, scaled to size pixels."""
    n = size // times
    while img.shape[0] > n:
        img = (img[0::2, 0::2] + img[1::2, 0::2] + img[0::2, 1::2] + img[1::2, 1::2]) / 4
    out = np.zeros((size, size, 4), np.float32)
    out[..., :3] = 128
    o = (size - n) // 2
    out[o:o + n, o:o + n] = img
    return out


if __name__ == "__main__":
    # The engine leaves out marks that are small on the screen: farther away the hole sits in an
    # empty sheet 4 or 16 times as wide.
    for i, kind in enumerate(KINDS):
        for n in (1, 2, 3):
            img = draw(kind, 100 * i + n)
            save_dds(OUT + "zm_hole_%s_%d.dds" % (kind, n), img)
            if n < 3:
                save_dds(OUT + "zm_hole_%s_x4_%d.dds" % (kind, n), pad(img, 4, 256), 3)
        save_dds(OUT + "zm_hole_%s_x16_1.dds" % kind, pad(draw(kind, 100 * i + 1), 16, 512), 3)

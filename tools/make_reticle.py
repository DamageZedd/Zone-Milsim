"""Draws the reticles of zm_f05_reticle, each after the real scope's published drawing, true to scale.

Own drawings; figures and sources: docs/superpowers/specs/2026-12-23-reticles-design.md.
Run from the repo root: python tools/make_reticle.py [folder for previews]

Units are mil (1 mil = 10 clicks of our dials), x right, y down, 0 = the zero. Layers of a picture:
"black" is etched black (red channel), "lit" takes the colour of the mark switch (green channel).
The Giperon has its own: "black" = the reticle, "lit" = fixed marks at the rim, "ring" = the range
ring that turns with the zoom (blue channel), the last two in shares of the picture's half width.
"""
import io
import math
import os
import struct
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFont

SIZE, SS = 2048, 2
W = SIZE * SS
MOA = 1 / 3.4377                                     # mil per MOA
OUT = "00_Core/gamedata/textures/wpn"


class Pic:
    def __init__(self, span):
        self.span, self.p, self.im, self.on = span, W / span, {}, "black"
        self.layer("black")

    def layer(self, name):
        if name not in self.im:
            i = Image.new("L", (W, W), 0)
            self.im[name] = (i, ImageDraw.Draw(i))
        self.on = name
        return self

    @property
    def d(self):
        return self.im[self.on][1]

    def xy(self, x, y):
        return W / 2 + x * self.p, W / 2 + y * self.p

    def line(self, x1, y1, x2, y2, w, fill=255):
        n = math.hypot(x2 - x1, y2 - y1) or 1
        a, b = -(y2 - y1) / n * w / 2, (x2 - x1) / n * w / 2
        self.d.polygon([self.xy(x1 + a, y1 + b), self.xy(x2 + a, y2 + b), self.xy(x2 - a, y2 - b), self.xy(x1 - a, y1 - b)], fill=fill)

    def h(self, x1, x2, y, w): self.line(x1, y, x2, y, w)
    def v(self, x, y1, y2, w): self.line(x, y1, x, y2, w)

    def path(self, pts, w):
        for a, b in zip(pts, pts[1:]):
            self.line(*a, *b, w)
        for q in pts[1:-1]:
            self.dot(*q, w)

    def poly(self, pts): self.d.polygon([self.xy(*q) for q in pts], fill=255)

    def dot(self, x, y, dia, fill=255):
        a, b = self.xy(x, y)
        r = dia * self.p / 2
        self.d.ellipse([a - r, b - r, a + r, b + r], fill=fill)

    def ring(self, inner, outer, a0=0, a1=360):
        """Angles clockwise from the right."""
        a, b = self.xy(0, 0)
        r = outer / 2 * self.p
        self.d.arc([a - r, b - r, a + r, b + r], a0, a1, 255, max(1, round((outer - inner) / 2 * self.p)))

    def text(self, x, y, s, high, anchor="mm", turn=0):
        """high = height of a figure in mil."""
        f = ImageFont.truetype("arial.ttf", max(8, int(high * self.p / 0.716)))
        if not turn:
            self.d.text(self.xy(x, y), s, 255, font=f, anchor=anchor)
            return
        n = int(high * self.p * 4)
        t = Image.new("L", (n, n), 0)
        ImageDraw.Draw(t).text((n / 2, n / 2), s, 255, font=f, anchor="mm")
        t = t.rotate(turn, Image.BICUBIC)
        a, b = self.xy(x, y)
        self.im[self.on][0].paste(255, (int(a - n / 2), int(b - n / 2)), t)


def chevron(g, y, wide, high, w):
    g.path([(-wide / 2, y + high), (0, y), (wide / 2, y + high)], w)


# ---------------------------------------------------------------- Russian

DROPS = (3.36, 7.22, 11.44)                          # 1100, 1200, 1300 m below the 1000 m chevron, SVD


def pso1():
    g = Pic(66)
    w = 0.16
    for s in (-1, 1):
        g.h(s * 12, s * 31.9, 0, w)
        for m in range(2 if s < 0 else 1, 11):
            g.v(s * m, 0, 2 if m % 5 == 0 else 1, w)
        g.text(s * 10, 3.05, "10", 1.9)
    g.v(-1, 0, 1, w)
    chevron(g, 0, 1.2, 1, w)
    for y in DROPS:
        chevron(g, y, 0.6, 0.9, w)
    g.v(0, 12.8, 32.7, w)
    # range curve for a man of 1.7 m: the line below him, his height over it at each distance
    base = 19.9
    g.h(-31.8, -5.3, base, w)
    top = {}
    x_of = {2: -31.8, 4: -25.1, 6: -18.4, 8: -11.9, 10: -5.3}
    x_of.update({k: (x_of[k - 1] + x_of[k + 1]) / 2 for k in (3, 5, 7, 9)})
    for k in range(2, 11):
        top[k] = base - 1.7 / (k * 100) * 1000
    pts = []
    for i in range(0, 81):
        k = 2 + i / 10
        a = int(min(k, 9))
        x = x_of[a] + (x_of[a + 1] - x_of[a]) * (k - a)
        pts.append((x, base - 1.7 / (k * 100) * 1000))
    for i in range(0, 80, 5):                        # broken line
        g.path(pts[i:i + 4], w)
    for k in range(2, 11):
        g.v(x_of[k], top[k] - (1.8 if k % 2 == 0 else 0.9), top[k], w)
        if k % 2 == 0:
            g.text(x_of[k] + 0.2, top[k] - 3.0, str(k), 1.9)
    g.text(-5.2, 22, "1,7", 1.9)
    return g


def giperon():
    g = Pic(190)
    w = 0.2
    for s in (-1, 1):
        g.h(s * 12, s * 21, 0, w)
        for m in range(1, 11):
            g.v(s * m, 0, 2 if m % 5 == 0 else 1.2, w)
        for m in (5, 10):
            g.text(s * m, 3.5, str(m), 1.9)
    chevron(g, 0, 1.2, 1.2, w)
    for y in DROPS:
        chevron(g, y, 0.9, 1.1, w)
    g.text(2.2, DROPS[1] + 0.6, "12", 1.5)
    for y, a, b in ((-17.1, -2.2, 2.2), (-18.0, -2.4, 0.1), (-19.0, 0.1, 2.4)):   # height of a man, broken
        x = a
        while x < b - 0.3:
            g.h(x, min(b, x + 0.65), y, 0.3)
            x += 0.92
    return g


def giperon_ring(g, angle_of, r=0.86):
    """Range ring and its pointer. angle_of(magnification) = where the shader has turned the ring to."""
    half = g.span / 2
    g.layer("lit")
    a = math.radians(158)                            # the pointer, lower left
    for q in (-3.2, 3.2):
        b = a + math.radians(q)
        g.line(math.cos(a) * r * half, math.sin(a) * r * half, math.cos(b) * (r + .07) * half, math.sin(b) * (r + .07) * half, 0.5)
    g.layer("ring")
    for k in range(20, 101, 5):                      # hundreds of metres x 10: the zoom that fits a man
        dist = k / 10
        if dist % 1 and dist > 9.5: continue
        turn = angle_of(max(3, min(10, dist)))
        b = a - turn
        ln = 0.06 if dist % 1 == 0 else 0.045
        c, s = math.cos(b), math.sin(b)
        if dist < 3: b += math.radians((3 - dist) * 5); c, s = math.cos(b), math.sin(b)
        g.line(c * r * half, s * r * half, c * (r - ln) * half, s * (r - ln) * half, 0.45)
        if dist % 1 == 0:
            g.text(c * (r - .1) * half, s * (r - .1) * half, str(int(dist)), 3.2, turn=-math.degrees(b) - 90)


def kashtan():
    g = Pic(44)
    w = 0.2
    for m, high in ((2.5, 2.1), (5, 2.4), (7.5, 2.9), (10, 3.6)):
        for s in (-1, 1):
            g.v(s * m, 0, high, w)
    for s in (-1, 1):
        g.h(s * 12, s * 18, 0, 0.3)
    chevron(g, 0, 2.6, 2.3, 0.3)
    g.dot(0, 1.9, 0.45)
    chevron(g, 3.7, 2.2, 1.9, 0.3)
    chevron(g, 7.1, 2.2, 1.9, 0.3)
    g.text(2.7, 8.1, "7", 2.0)
    g.text(11.1, 0.4, "4", 2.0)
    g.v(0, 11.2, 18.4, 0.25)
    return g


# ---------------------------------------------------------------- March

def fml1():
    g = Pic(70)
    w = 0.07
    g.layer("lit").dot(0, 0, 0.1)
    for dx, dy, end in ((-1, 0, 4), (1, 0, 4), (0, -1, 4), (0, 1, 15)):
        g.layer("lit")
        g.line(dx * 0.5, dy * 0.5, dx * end, dy * end, w)
        for i in range(1, end * 2 + 1):
            m = i / 2
            q = 0.5 if (m in (5, 10, 15) or m == end) else 0.25 if i % 2 == 0 else 0.125
            g.line(dx * m - dy * q, dy * m - dx * q, dx * m + dy * q, dy * m + dx * q, w)
        for m in range(2, end + 1, 2):
            if dx: g.text(dx * m, -0.85, str(m), 0.5)
            elif dy > 0: g.text(1.0, m, str(m), 0.5)
        g.layer("black")
        if dy <= 0:
            g.line(dx * (end + 1), dy * (end + 1), dx * (end + 2), dy * (end + 2), 0.04)
            for i in range(6):
                m = end + 1 + i * 0.2
                g.line(dx * m - dy * .2, dy * m - dx * .2, dx * m + dy * .2, dy * m + dx * .2, 0.04)
        a = end + (2 if dy <= 0 else 1)
        b = 35
        wa, wb = 0.25, 0.25 + 0.25 * (b - a) / 12
        g.poly([(dx * a - dy * wa, dy * a - dx * wa), (dx * b - dy * wb, dy * b - dx * wb),
                (dx * b + dy * wb, dy * b + dx * wb), (dx * a + dy * wa, dy * a + dx * wa)])
    return g


def fmc3():
    g = Pic(120)
    w = 0.15
    g.layer("lit").dot(0, 0, 0.2)
    g.ring(6 - .25, 6 + .25)
    for dx, dy, end in ((-1, 0, 9), (1, 0, 9), (0, -1, 9), (0, 1, 19)):
        g.layer("lit")
        g.line(dx * 0.6, dy * 0.6, dx * end, dy * end, w)
        for m in range(1, end + 1):
            q = 0.75 if m % 5 == 0 else 0.375
            if m == end and dy > 0: q = 0
            if dy > 0 and m > 10 and m % 5: q = 0.5
            g.line(dx * m - dy * q, dy * m - dx * q, dx * m + dy * q, dy * m + dx * q, w)
            if m % 5 == 0:
                if dx: g.text(dx * m, -2, str(m), 1.2)
                else: g.text(2, dy * m, str(m), 1.2)
        g.layer("black")
        a, b = (10, 60) if dy <= 0 else (20, 60)
        wa, wb = 0.25, 0.25 + 0.25 * (b - a) / 12
        g.poly([(dx * a - dy * wa, dy * a - dx * wa), (dx * b - dy * wb, dy * b - dx * wb),
                (dx * b + dy * wb, dy * b + dx * wb), (dx * a + dy * wa, dy * a + dx * wa)])
    return g


# ---------------------------------------------------------------- Leupold

def mtmr():
    g = Pic(100)
    for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
        def tick(m, long, w): g.line(dx * m - dy * long / 2, dy * m - dx * long / 2, dx * m + dy * long / 2, dy * m + dx * long / 2, w)
        g.layer("lit")
        g.line(dx * .25, dy * .25, dx * 2.5, dy * 2.5, 0.10)
        for i in range(1, 6): tick(i / 2, 0.5 if i % 2 == 0 else 0.25, 0.10)
        g.line(dx * 2.5, dy * 2.5, dx * 17, dy * 17, 0.5)
        for m in range(3, 18): tick(m, 1.0 if m % 5 else 2.0, 0.15)
        for m in range(4, 17, 2):
            if dx: g.text(dx * m, 1.3, str(m), 0.6)
            else: g.text(1.4, dy * m, str(m), 0.6)
        g.layer("black")
        g.line(dx * 17, dy * 17, dx * 50, dy * 50, 2.0)
        tick(17, 3.0, 0.2)
        for m in range(20, 50, 5): tick(m, 4.0, 0.25)
    g.layer("black")
    inch = 0.0254 * 1000
    for name, x, y in (("7", -3.9, 1.0), ("8", -1.9, 1.0), ("9", 1.9, 1.0), ("10", 3.9, 1.0), ("11", -1.9, 2.0), ("12", 1.9, 2.0)):
        k = inch / (int(name) * 100)                 # mil per inch at that distance
        g.h(x - 48 * k, x - 19 * k, y, .04); g.h(x + 19 * k, x + 48 * k, y, .04)
        g.h(x - 9.5 * k, x + 9.5 * k, y - 19 * k, .04); g.h(x - 9.5 * k, x + 9.5 * k, y + 19 * k, .04)
        g.dot(x, y, 4 * k)
        g.text(x - 34 * k if x < 0 else x + 34 * k, y + .4, name, .4)
    return g


def tmr():
    g = Pic(60)
    for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
        g.line(0, 0, dx * 5, dy * 5, 0.04)
        for i in range(1, 11):
            q = (0.4 if i % 2 == 0 else 0.3) / 2
            m = i / 2
            g.line(dx * m - dy * q, dy * m - dx * q, dx * m + dy * q, dy * m + dx * q, 0.04)
        g.line(dx * 5, dy * 5, dx * 30, dy * 30, 0.12)
        g.line(dx * 10 - dy * .2, dy * 10 - dx * .2, dx * 10 + dy * .2, dy * 10 + dx * .2, 0.06)
    return g


def cmr2():
    g = Pic(44)
    g.layer("lit").dot(0, 0, 0.15)
    g.ring(1.5, 1.77, 108, 432)
    g.layer("black")
    for s in (-1, 1):
        g.h(s * 1.05, s * 7.65, 0, 0.15)
        for m in (2.65, 5.0, 7.65): g.v(s * m, -.45, .45, 0.28)
    g.v(0, .87, 12.51, 0.15)
    for y, wd, n in ((1.89, 1.25, "4"), (3.2, 1.0, ""), (4.95, .83, "6"), (6.98, .71, ""), (9.6, .63, "8"), (12.51, .56, "")):
        g.h(-wd / 2, wd / 2, y, 0.15)
        if n: g.text(1.6, y, n, 1.1)
    return g


# ---------------------------------------------------------------- Trijicon, Burris, Vortex

def acog():
    g = Pic(112)
    k = MOA
    g.layer("lit").path([(-5.53 / 2 * k, 4.6 * k), (0, .9 * k), (5.53 / 2 * k, 4.6 * k)], 1.2 * k)
    g.poly([(-.6 * k, 1.2 * k), (0, 0), (.6 * k, 1.2 * k)])
    g.v(0, 4.9 * k, 11.6 * k, .45 * k)
    g.h(-2.1 * k, 2.1 * k, 7.6 * k, .45 * k)
    g.text(3.9 * k, 7.6 * k, "4", 4 * k)
    g.layer("black")
    g.v(0, 11.6 * k, 31.9 * k, .45 * k)
    for y, wd in ((11.6, 3.3), (16.7, 2.8), (23.4, 2.4), (31.9, 2.1)): g.h(-wd / 2 * k, wd / 2 * k, y * k, .45 * k)
    g.text(3.9 * k, 16.7 * k, "6", 4 * k)
    y0 = 4.6 * k
    for s in (-1, 1):
        g.h(s * 10, s * (10 + 152.3 * k), y0, .45 * k)
        for m in range(10, 55, 5):
            q = (13.8 if m % 10 == 0 else 6.9) / 2 * k
            g.v(s * m, y0 - q, y0 + q, .45 * k)
    return g


def ballistic_cq():
    g = Pic(40)
    g.layer("lit").ring(7, 9)
    g.dot(0, 0, .66)
    for y, dia in ((1.0, .33), (1.8, .25), (2.8, .2)): g.dot(0, y, dia)
    g.dot(0, 3.9, .55, fill=0)
    for s in (-1, 1):
        g.h(s * 1, s * 2.5, 0, .2)
        g.v(s * 2.4, -.375, .375, .2)
    g.v(0, -2.5, -1, .2)
    g.h(-.375, .375, -2.4, .2)
    return g


def jm1():
    g = Pic(80)
    k = MOA
    g.layer("lit").dot(0, 0, .5 * k)
    g.layer("black")
    for s in (-1, 1):
        g.h(s * .4 * k, s * 15 * k, 0, .5 * k)
        g.h(s * 15 * k, s * 40, 0, 1.5 * k)
    g.v(0, -40, -.4 * k, .5 * k)
    g.v(0, .4 * k, 35 * k, .5 * k)
    g.v(0, 35 * k, 40, 1.5 * k)
    for y, wd in ((2.4, 2.865), (5.6, 2.15), (9.5, 1.7), (14.6, 1.435)): g.h(-wd / 2 * k, wd / 2 * k, y * k, .5 * k)
    return g


ALL = {"pso1": pso1, "1p59": giperon, "1p78": kashtan, "fml1": fml1, "fmc3": fmc3, "mtmr": mtmr, "tmr": tmr, "cmr2": cmr2,
       "acog": acog, "bcq": ballistic_cq, "jm1": jm1}


def save(path, layers):
    """R, G, B layers, DXT5 with smaller copies; alpha = any line."""
    a = [np.asarray(i.resize((SIZE, SIZE), Image.BOX)).astype(np.float32) for i in layers]
    body, n = b"", 0
    while a[0].shape[0] >= 64:
        ch = [Image.fromarray(np.clip(q, 0, 255).astype(np.uint8)) for q in a]
        m = Image.merge("RGBA", ch + [Image.fromarray(np.clip(np.max(a, 0), 0, 255).astype(np.uint8))])
        f = io.BytesIO(); m.save(f, "DDS", pixel_format="DXT5"); body += f.getvalue()[128:]; n += 1
        a = [(q[0::2, 0::2] + q[1::2, 0::2] + q[0::2, 1::2] + q[1::2, 1::2]) / 4 for q in a]
    head = struct.pack("<7I44x", 124, 0xA1007, SIZE, SIZE, SIZE * SIZE, 0, n)
    head += struct.pack("<2I4s5I", 32, 4, b"DXT5", 0, 0, 0, 0, 0) + struct.pack("<5I", 0x401008, 0, 0, 0, 0)
    open(path, "wb").write(b"DDS " + head + body)


def ring_test(g):
    """Marks each 10 degrees, clockwise from the right: shows how far the shader turns the ring."""
    half = g.span / 2
    g.layer("ring")
    for q in range(0, 360, 10):
        c, s = math.cos(math.radians(q)), math.sin(math.radians(q))
        g.line(c * .86 * half, s * .86 * half, c * .8 * half, s * .8 * half, .5)
        if q % 30 == 0: g.text(c * .72 * half, s * .72 * half, str(q), 5)


if __name__ == "__main__":
    shots = []
    for name, f in ALL.items():
        g = f()
        if name == "1p59" and "ringtest" in sys.argv: ring_test(g)
        no = Image.new("L", (W, W), 0)
        L = [g.im[k][0] if k in g.im else no for k in ("black", "lit", "ring")]
        save("%s/zm_ret_%s.dds" % (OUT, name), L)
        print(name, g.span)
        if len(sys.argv) > 1:
            r, l, b = (255 - np.asarray(i.resize((1000, 1000), Image.BOX)).astype(int) for i in L)
            im = Image.fromarray(np.stack([r, np.minimum(np.minimum(r, l), b), np.minimum(np.minimum(r, l), b)], 2).astype(np.uint8))
            ImageDraw.Draw(im).text((8, 8), "%s  %g mil" % (name, g.span), fill=(0, 0, 200), font=ImageFont.truetype("arial.ttf", 30))
            shots.append(im)
    if shots:
        c = 4
        m = Image.new("RGB", (c * 500, -(-len(shots) // c) * 500), "white")
        for i, s in enumerate(shots): m.paste(s.resize((500, 500), Image.LANCZOS), (i % c * 500, i // c * 500))
        m.save(os.path.join(sys.argv[1], "reticles.png"))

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
    giperon_ring(g)
    return g


TURN = ((1, -45), (2, -14), (3, 16), (5, 85), (7.5, 149), (10, 180))      # where the shader turns the ring to, by zoom


def giperon_ring(g, r=0.9):
    """Range ring: turn the zoom until a man fits the broken lines, the pointer at the left shows the
    range in hundreds of metres (3x fits him at 300 m, 10x at 1000 m), as in photos through a 1P59."""
    half = g.span / 2
    turn = lambda d: float(np.interp(d, [q[0] for q in TURN], [q[1] for q in TURN]))
    g.layer("lit")
    for q in (-3.0, 3.0):
        b = math.radians(180 + q)
        g.line(-r * half, 0, math.cos(b) * (r + .09) * half, math.sin(b) * (r + .09) * half, 0.5)
    g.layer("ring")
    for d2 in [2, 4, 6] + list(range(7, 21)):
        d = d2 / 2
        b = math.radians(180 - turn(d))
        ln = 0.07 if d2 % 2 == 0 else 0.05
        c, s = math.cos(b), math.sin(b)
        g.line(c * (r + .07) * half, s * (r + .07) * half, c * (r + .07 - ln) * half, s * (r + .07 - ln) * half, 0.45)
        if d2 % 2 == 0:
            g.text(c * (r - .055) * half, s * (r - .055) * half, str(int(d)), 3.4, turn=180 - math.degrees(b))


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
    g = Pic(170)
    k = MOA
    g.layer("lit").dot(0, 0, .5 * k)
    g.layer("black")
    for s in (-1, 1):
        g.h(s * .4 * k, s * 15 * k, 0, .5 * k)
        g.h(s * 15 * k, s * 85, 0, 1.5 * k)
    g.v(0, -85, -.4 * k, .5 * k)
    g.v(0, .4 * k, 35 * k, .5 * k)
    g.v(0, 35 * k, 85, 1.5 * k)
    for y, wd in ((2.4, 2.865), (5.6, 2.15), (9.5, 1.7), (14.6, 1.435)): g.h(-wd / 2 * k, wd / 2 * k, y * k, .5 * k)
    return g


# ---------------------------------------------------------------- second round

def pso1m21():
    """PSO-1M2-1 of the VSS and AS, measured on a photo through a real one (12.65 pixels a mil)."""
    g = Pic(84)
    w = 0.16
    for s in (-1, 1):
        g.h(s * 12.1, s * 41.5, 0, w)
        for m in range(1, 11): g.v(s * m, 0, 1.8 if m % 5 == 0 else 0.9, w)
        g.text(s * 10, 4.0, "10", 2.1)
    chevron(g, 0, 3.2, 2.8, w)
    base = 24.2
    at = lambda d: (d - 2.5) * 19.8                   # 1..4 hundred metres
    g.h(at(1), at(4), base, w)
    high = lambda d: base - 1.7 / (d * 100) * 1000
    for i in range(0, 13):
        d = 1 + i / 4
        if i % 2 == 0: g.v(at(d), high(d), base + 1.8, w)
        else: g.v(at(d), base - .9, base + .9, w)
    for a, b in ((1, 1.25), (1.4, 1.6), (1.77, 2.23), (2.4, 2.6), (2.77, 3.23), (3.4, 3.6), (3.77, 4)):
        g.path([(at(a + (b - a) * i / 12), high(a + (b - a) * i / 12)) for i in range(13)], w)
    for d in range(1, 5): g.text(at(d), base + 4.0, str(d), 2.1)
    g.text(-36.7, 16.5, "1,7", 2.1)
    return g


def mildot():
    """PN23-5 with the maker's mil-dot reticle; figures of the standard mil-dot (Leupold sheet)."""
    g = Pic(180)
    g.line(-5, 0, 5, 0, .1); g.line(0, -5, 0, 5, .1)
    for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
        for m in range(1, 5): g.dot(dx * m, dy * m, .25)
        g.line(dx * 5, dy * 5, dx * 90, dy * 90, .5)
    return g


def ebr9():
    g = Pic(90)
    g.layer("lit").dot(0, 0, .2)
    for a in (0, 90, 180, 270): g.ring(1, 1.5, a + 14, a + 76)
    g.layer("black")
    for s in (-1, 1):
        g.h(s * .85, s * 8.5, 0, .05)
        g.h(s * 8.5, s * 30, 0, .15)
        for i in range(2, 21):
            m = i / 2
            if m <= 8.5 or m == 10: g.v(s * m, 0 if i % 2 else -.25, .25 if i % 2 else .25, .05)
        for m in range(2, 11, 2): g.text(s * m, -.75, str(m), .5)
        g.poly([(s * 30, 0), (s * 45, -2), (s * 45, 2)])
    g.v(0, .85, 11.5, .05)
    for i in range(2, 56):
        y = i / 5
        g.h(-.25 if i % 5 == 0 else -.1, .25 if i % 5 == 0 else .1, y, .04)
    for y, n in zip(range(1, 12), (2, 2, 3, 3, 4, 4, 5, 5, 5, 5, 5)):
        for x in range(1, n + 1):
            for s in (-1, 1): g.dot(s * x, y, .12)
        if y % 2 == 0:
            for s in (-1, 1): g.text(s * (n + .9), y, str(y), .5)
    g.v(0, 11.5, 30, .15)
    g.poly([(0, 30), (-2, 45), (2, 45)])
    foot = -7.6                                       # height of a man's upper body at 300 to 600 yards
    g.h(-.5, .5, foot, .1)
    g.v(0, foot - 3.33, foot - 1.67, .06)
    for d in (3, 4, 5, 6):
        y, half = foot - 10 / d, 2.5 / d
        g.h(-half, half, y, .08)
        g.text((1.3 if d % 2 else -1.3), y, str(d), .5)
    return g


def tmr10():
    """Mark 4 3.5-10x with the TMR: the wide column of Leupold's sheet."""
    g = Pic(110)
    for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
        g.line(0, 0, dx * 5, dy * 5, .12)
        for i in range(1, 11):
            m, q = i / 2, .2 if i % 2 == 0 else .15
            g.line(dx * m - dy * q, dy * m - dx * q, dx * m + dy * q, dy * m + dx * q, .06)
        g.line(dx * 5, dy * 5, dx * 55, dy * 55, .4)
        g.line(dx * 10 - dy * .36, dy * 10 - dx * .36, dx * 10 + dy * .36, dy * 10 + dx * .36, .1)
    return g


def pu():
    """Posts 2 mil thick, 7 mil between the side bars (Kalinka Optics' guide to the PU)."""
    g = Pic(170)
    for s in (-1, 1): g.h(s * 3.5, s * 85, 0, 2)
    g.poly([(0, -1), (1, .4), (1, 85), (-1, 85), (-1, .4)])
    return g


def circle_dot():
    """Monstrum's circle dot: 2 MOA dot, 60 MOA ring (figures of its 3x sight)."""
    g = Pic(24)
    g.layer("lit").dot(0, 0, 2 * MOA)
    g.ring(58 * MOA, 62 * MOA)
    return g


def trident():
    k = MOA
    g = Pic(170)
    g.layer("lit")
    for a, b in ((8, 82), (98, 172), (188, 262), (278, 352)):
        lo, hi = (a, b - 13) if a == 8 else (a + 13, b) if a == 98 else (a, b)
        g.ring(37 * k, 44.2 * k, lo, hi)
    g.v(0, -28 * k, -18 * k, .8 * k)
    for s in (-1, 1): g.h(s * 9.5 * k, s * 31.5 * k, 0, .8 * k)
    g.path([(-3.2 * k, 3.6 * k), (0, .5 * k), (3.2 * k, 3.6 * k)], 1 * k)
    g.poly([(-.6 * k, 1.2 * k), (0, 0), (.6 * k, 1.2 * k)])
    g.v(0, .8 * k, 36 * k, 1 * k)
    for i in range(2, 10): g.h(-(4 if i % 2 else 2) * k, (4 if i % 2 else 2) * k, i * 4 * k, .8 * k)
    g.layer("black")
    for s in (-1, 1): g.h(s * 31.5 * k, s * 85, 0, 1.2 * k)
    g.v(0, 38 * k, 85, 1.2 * k)
    return g


def susat():
    """The pointer: tip at the zero, lit at night, dark pillar with a clear centre. Widths estimated."""
    g = Pic(180)
    g.layer("lit").poly([(0, 0), (2.6, 7), (-2.6, 7)])
    g.layer("black")
    for s in (-1, 1): g.poly([(s * 2.6, 7), (s * 3.2, 10), (s * 11, 90), (s * 4.4, 90), (s * 1.0, 10), (0, 10), (0, 7)])
    return g


ALL = {"vss": pso1m21, "mildot": mildot, "ebr9": ebr9, "tmr10": tmr10, "pu": pu, "cdot": circle_dot, "trident": trident, "susat": susat,
       "pso1": pso1, "1p59": giperon, "1p78": kashtan, "fml1": fml1, "fmc3": fmc3, "mtmr": mtmr, "cmr2": cmr2,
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


if __name__ == "__main__":
    shots = []
    for name, f in ALL.items():
        g = f()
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

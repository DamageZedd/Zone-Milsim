# The printed dial of the compass (F31): python assets/tools/make_compass_dial.py [picture.png]   (needs Pillow)
import math, os, sys
from PIL import Image, ImageDraw
import make_turret as T
S, C, R = 2048, 768, 762
RED, INK, CARD = (170, 20, 28), (18, 18, 17), (176, 174, 160)
im = Image.new("RGB", (S, S), CARD); d = ImageDraw.Draw(im)
at = lambda g, r: (C + r * math.sin(math.radians(g)), C - r * math.cos(math.radians(g)))
def tick(g, a, b, w, c): d.line((*at(g, a), *at(g, b)), fill=c, width=w)
def text(p, s, size, c, turn=0):
    f = T.font(size); w = int(d.textlength(s, font=f)) + 40; t = Image.new("L", (w, size + 50), 0); ImageDraw.Draw(t).text((w / 2, size / 2 + 25), s, font=f, fill=255, anchor="mm"); t = t.rotate(-turn, expand=True, resample=Image.BICUBIC); im.paste(Image.new("RGB", t.size, c), (int(p[0] - t.size[0] / 2), int(p[1] - t.size[1] / 2)), t)
for m in range(0, 6400, 20): tick(m * .05625, R - 4, R - (60 if m % 100 == 0 else 38), 6 if m % 100 == 0 else 4, INK)      # outside: mils, a stroke every 20
for m in range(200, 6401, 200): text(at(m * .05625, R - 92), str(m // 100), 54, INK, m * .05625)
for g in range(0, 360, 5): tick(g, R - 134, R - (196 if g % 10 == 0 else 176), 10 if g % 10 == 0 else 7, RED)              # inside: degrees, a stroke every 5
for g in range(0, 360, 20): text(at(g, R - 244), str(g), 84, RED, g)
def cell(x, y, c, r=70): d.rectangle((x * S - r, y * S - r, x * S + r, y * S + r), fill=c)
cell(.80, .20, INK, 110); cell(.80, .33, (48, 125, 58), 110); cell(.80, .47, (188, 187, 176), 110); cell(.80, .60, (128, 132, 130), 110); cell(.80, .73, (226, 230, 226), 110)
for x, s in ((.80, "E"), (.905, "W")): d.rectangle(((x - .05) * S, .85 * S, (x + .05) * S, .95 * S), fill=(214, 226, 178)); text((x * S, .90 * S), s, 150, INK)
# for the lens (zm_f31_lens_ui): red digits, red, ink and card, in a row for each brightness, as its shader takes no colour
for row, k in enumerate((1, .6, .32, .14)):
    y = 1610 + row * 105; dim = lambda c: tuple(int(v * k) for v in c); d.rectangle((0, y, 1480, y + 104), fill=dim(CARD))
    for i in range(10): text((50 + i * 100, y + 50), str(i), 100, dim(RED))
    for x, c in ((1100, RED), (1200, INK)): d.rectangle((x, y + 8, x + 80, y + 92), fill=dim(c))
T.SIZE = S; T.save_dds(im, os.path.join(T.ROOT, "textures", "item", "zm", "zm_compass_dial.dds"))
if len(sys.argv) > 1: im.save(sys.argv[1])

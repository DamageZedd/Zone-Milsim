"""Draws the mil reticle of zm_f05_reticle: one mark = 1 mil = 10 clicks of the dials.
Own drawing. Run from the repo root: python tools/make_reticle.py"""
import io
import struct
import numpy as np
from PIL import Image, ImageDraw, ImageFont

SIZE, SPAN, SS = 2048, 120, 2                     # pixels, mil across, supersampling
W = SIZE * SS
P = W / SPAN                                      # pixels per mil
C = W / 2


def draw():
    im = Image.new("L", (W, W), 0)
    d = ImageDraw.Draw(im)
    font = ImageFont.truetype("arialbd.ttf", int(P * 1.5))

    def line(x1, y1, x2, y2, w):
        d.rectangle([C + min(x1, x2) * P - (w * P / 2 if x1 == x2 else 0), C + min(y1, y2) * P - (w * P / 2 if y1 == y2 else 0),
                     C + max(x1, x2) * P + (w * P / 2 if x1 == x2 else 0), C + max(y1, y2) * P + (w * P / 2 if y1 == y2 else 0)], fill=255)

    thin = 0.12
    for s in (-1, 1):
        line(s * 0.5, 0, s * 30, 0, thin); line(0, s * 0.5, 0, s * 30, thin)
        line(s * 30, 0, s * 60, 0, 0.9); line(0, s * 30, 0, s * 60, 0.9)      # thick posts: seen at low zoom
        for m in range(1, 31):
            h = 1.1 if m % 10 == 0 else 0.8 if m % 5 == 0 else 0.4
            line(s * m, -h, s * m, h, thin); line(-h, s * m, h, s * m, thin)
        for m in range(1, 11):                                                # half marks near the middle
            line(s * (m - 0.5), -0.2, s * (m - 0.5), 0.2, 0.08); line(-0.2, s * (m - 0.5), 0.2, s * (m - 0.5), 0.08)
        for m in range(5, 31, 5):
            d.text((C + s * m * P, C + 2.1 * P), str(m), 255, font=font, anchor="mm")
            d.text((C + 2.2 * P, C + s * m * P), str(m), 255, font=font, anchor="mm")
    d.ellipse([C - 0.1 * P, C - 0.1 * P, C + 0.1 * P, C + 0.1 * P], fill=255)
    return np.asarray(im.resize((SIZE, SIZE), Image.BOX)).astype(np.float32)


def save(path, a):
    """White, the lines in the alpha channel, DXT5 with smaller copies."""
    body, n = b"", 0
    while a.shape[0] >= 64:
        m = Image.new("RGBA", a.shape, (255, 255, 255, 0)); m.putalpha(Image.fromarray(np.clip(a, 0, 255).astype(np.uint8)))
        f = io.BytesIO(); m.save(f, "DDS", pixel_format="DXT5"); body += f.getvalue()[128:]; n += 1
        a = (a[0::2, 0::2] + a[1::2, 0::2] + a[0::2, 1::2] + a[1::2, 1::2]) / 4
    head = struct.pack("<7I44x", 124, 0xA1007, SIZE, SIZE, SIZE * SIZE, 0, n)
    head += struct.pack("<2I4s5I", 32, 4, b"DXT5", 0, 0, 0, 0, 0) + struct.pack("<5I", 0x401008, 0, 0, 0, 0)
    open(path, "wb").write(b"DDS " + head + body)


if __name__ == "__main__":
    a = draw(); save("00_Core/gamedata/textures/wpn/zm_reticle_mil.dds", a)
    import sys
    if len(sys.argv) > 1: Image.fromarray((255 - a).astype(np.uint8)).resize((900, 900)).save(sys.argv[1])

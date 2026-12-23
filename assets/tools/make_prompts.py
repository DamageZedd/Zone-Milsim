# Builds the prompt texture: python assets/tools/make_prompts.py   (needs Pillow)
# Left: white dot with a dark rim. Right: a plain white field for strips. The script tints both.
import os, struct
from PIL import Image, ImageDraw

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "00_Core", "gamedata", "textures", "ui", "ui_zm_prompts.dds")
W, H, K = 128, 64, 8

im = Image.new("RGBA", (W * K, H * K), (0, 0, 0, 0))
d = ImageDraw.Draw(im)
d.ellipse((3 * K, 3 * K, 61 * K, 61 * K), fill=(0, 0, 0, 200))
d.ellipse((12 * K, 12 * K, 52 * K, 52 * K), fill=(255, 255, 255, 255))
d.rectangle((68 * K, 0, W * K, H * K), fill=(255, 255, 255, 255))
im = im.resize((W, H), Image.LANCZOS)

hdr = struct.pack("<4s7I44x", b"DDS ", 124, 0x100F, H, W, W * 4, 0, 0)
hdr += struct.pack("<8I", 32, 0x41, 0, 32, 0xFF0000, 0xFF00, 0xFF, 0xFF000000) + struct.pack("<5I", 0x1000, 0, 0, 0, 0)
assert len(hdr) == 128
open(OUT, "wb").write(hdr + im.tobytes("raw", "BGRA"))

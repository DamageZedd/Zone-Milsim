"""Own signs of the Boot Camp: one picture with all boards. Run from the repo root: python tools/camp/signs.py [preview.png]
Cells of 256 x 256 (numbers) and 1024 x 256 (names); camp.py asks cell() for the place of a sign."""
import io, random, struct, sys
SIZE = 2048
NUMBERS = [str(i) for i in range(1, 25)] + [str(i) for i in (25, 50)] + [str(i) for i in range(100, 1001, 100)]
NAMES = ["BARRACKS", "1 SCOPES", "2 FIRING RANGE", "3 DEVICES", "4 SPOTTER", "5 MOVING TARGETS", "6 SQUAD LANE", "7 KILL HOUSE", "8 AID POST",
         "MILSIM BOOT CAMP", "9 EYES AND EARS", "OBSTACLE COURSE", "10 NIGHT PATROL", "11 FIRE AND SMOKE", "14 MAP AND COMPASS", "15 MISSION ORDERS", "16 VEST AND PACK", "17 PRISONERS", "12 FINAL EXERCISE"]


def cell(name):
    """u0, v0, u1, v1 of a sign, v up from the bottom."""
    if name in NUMBERS: i = NUMBERS.index(name); x, y, w = i % 8 * 256, i // 8 * 170, 256; h = 170
    elif name == NAMES[-1]: x, y, w, h = 1024, 680, 1024, 170      # the free end of the last row of numbers
    else: i = NAMES.index(name); x, y, w, h = i % 2 * 1024, 852 + i // 2 * 132, 1024, 132
    return x / SIZE, 1 - (y + h) / SIZE, (x + w) / SIZE, 1 - y / SIZE


if __name__ == "__main__":
    import numpy as np
    from PIL import Image, ImageDraw, ImageFont
    im = Image.new("RGB", (SIZE, SIZE), (205, 200, 185)); d = ImageDraw.Draw(im); random.seed(3)
    for n in NUMBERS + NAMES:
        u0, v0, u1, v1 = cell(n); x0, y0, x1, y1 = u0 * SIZE, (1 - v1) * SIZE, u1 * SIZE, (1 - v0) * SIZE
        num = n in NUMBERS; warn = n == "9 EYES AND EARS"
        bg, fg = ((214, 208, 190), (28, 28, 26)) if num else ((150, 28, 22), (232, 226, 210)) if warn else ((62, 70, 48), (226, 218, 190))
        d.rectangle([x0, y0, x1, y1], fill=bg); d.rectangle([x0 + 9, y0 + 9, x1 - 9, y1 - 9], outline=fg, width=5)
        s = int((y1 - y0) * (.62 if num else .5)); f = ImageFont.truetype("arialbd.ttf", s)
        while d.textlength(n, font=f) > (x1 - x0) * .84: s -= 3; f = ImageFont.truetype("arialbd.ttf", s)
        d.text(((x0 + x1) / 2, (y0 + y1) / 2), n, fill=fg, font=f, anchor="mm")
    a = np.asarray(im).astype(float); r = np.random.default_rng(5)
    for k, amp in ((8, 10), (64, 12), (256, 8)):                    # weather: stains, runs, chips
        q = Image.fromarray((r.random((SIZE // k, SIZE // (k * 3) + 1)) * 255).astype("uint8")).resize((SIZE, SIZE), Image.BICUBIC); a += (np.asarray(q)[..., None] / 255 - .5) * 2 * amp
    chips = np.asarray(Image.fromarray((r.random((512, 512)) * 255).astype("uint8")).resize((SIZE, SIZE), Image.BICUBIC)) > 232
    a[chips] = a[chips] * .55 + np.array((92, 66, 44)) * .45
    im = Image.fromarray(a.clip(0, 255).astype("uint8")); body, n, q = b"", 0, im
    while q.size[0] >= 4: f = io.BytesIO(); q.convert("RGBA").save(f, "DDS", pixel_format="DXT1"); body += f.getvalue()[128:]; n += 1; q = q.resize((q.size[0] // 2, q.size[1] // 2), Image.BOX)
    head = struct.pack("<7I44x", 124, 0xA1007, SIZE, SIZE, SIZE * SIZE // 2, 0, n) + struct.pack("<2I4s5I", 32, 4, b"DXT1", 0, 0, 0, 0, 0) + struct.pack("<5I", 0x401008, 0, 0, 0, 0)
    import os; os.makedirs("00_Core/gamedata/textures/zm", exist_ok=True); open("00_Core/gamedata/textures/zm/zm_camp_signs.dds", "wb").write(b"DDS " + head + body)
    if len(sys.argv) > 1: im.resize((1024, 1024)).save(sys.argv[1])

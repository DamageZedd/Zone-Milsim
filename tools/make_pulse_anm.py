"""Camera motions of F17: one heartbeat and one breath. Run from the repo root: python tools/make_pulse_anm.py
Both start and end at rest, so one can follow the other without a jump. The size is one mil; the script scales it."""
import math, os, struct
OUT = "00_Core/gamedata/anims/camera_effects/zm"; FPS = 30


def write(name, seconds, heading, pitch):
    n = round(seconds * FPS); b = b"\0" + struct.pack("<IIfH", 0, n, FPS, 5)
    for f in (None, None, None, heading, pitch, None):                    # x, y, z, heading, pitch, bank
        K = [(0, 0)] if f is None else [(f(i / n) * .001, i / FPS) for i in range(n + 1)]
        b += struct.pack("<BBH", 1, 1, len(K)) + b"".join(struct.pack("<ffB", v, t, 3) + struct.pack("<7H", *[32768] * 7) if i else struct.pack("<ffB", v, t, 4) for i, (v, t) in enumerate(K))
    os.makedirs(OUT, exist_ok=True); open(os.path.join(OUT, name), "wb").write(struct.pack("<II", 0x1100, len(b)) + b)


def beat(t): return math.sin(math.pi * min(1, t / .45)) ** 2 - .35 * math.sin(math.pi * max(0, (t - .45) / .55)) ** 2       # a knock and a small rebound


if __name__ == "__main__":
    write("beat.anm", .4, lambda t: .3 * beat(t), beat)
    write("breath.anm", 3, lambda t: .45 * math.sin(2 * math.pi * t) * math.sin(math.pi * t) ** 2, lambda t: (1 - math.cos(2 * math.pi * t)) / 2)

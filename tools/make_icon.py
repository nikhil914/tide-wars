"""Draws the Tide Wars launcher icons into icon/: icon_192.png plus adaptive foreground and background at 432."""
import math
import os
from PIL import Image, ImageDraw

ACCENT = (43, 143, 214, 255)
WHITE = (246, 248, 252, 255)
SAND = (240, 211, 150, 255)
SAND_EDGE = (196, 152, 88, 255)
FLAG = (255, 122, 89, 255)
POLE = (60, 48, 40, 255)
OUT_DIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "icon")
BIG = 864


def _arc(cx, cy, r, a0, a1, steps=40):
    pts = []
    for i in range(steps + 1):
        a = math.radians(a0 + (a1 - a0) * i / steps)
        pts.append((cx + r * math.cos(a), cy + r * math.sin(a)))
    return pts


def _mark(img, s):
    """Draws a wave curling over a small sand island with a flag, centred in a square of size s."""
    d = ImageDraw.Draw(img)
    u = s / 12.0
    d.chord([6.0 * u, 7.4 * u, 11.8 * u, 11.0 * u], 180, 360, fill=SAND_EDGE)
    d.chord([6.0 * u, 7.1 * u, 11.8 * u, 10.5 * u], 180, 360, fill=SAND)
    d.rectangle([8.75 * u, 3.9 * u, 9.15 * u, 7.6 * u], fill=POLE)
    d.polygon([(9.15 * u, 3.9 * u), (11.0 * u, 4.6 * u), (9.15 * u, 5.3 * u)], fill=FLAG)
    outer = _arc(4.2, 5.4, 3.3, 180, 385)
    inner = _arc(5.0, 5.5, 1.5, 385, 160)
    pts = [(0.9, 10.6)] + outer + inner + [(5.9, 10.6)]
    d.polygon([(x * u, y * u) for x, y in pts], fill=WHITE)
    d.ellipse([6.3 * u, 5.95 * u, 7.25 * u, 6.9 * u], fill=WHITE)
    d.ellipse([7.3 * u, 7.0 * u, 7.8 * u, 7.5 * u], fill=WHITE)
    d.ellipse([7.0 * u, 7.8 * u, 7.35 * u, 8.15 * u], fill=WHITE)


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    icon = Image.new("RGBA", (BIG, BIG), (0, 0, 0, 0))
    ImageDraw.Draw(icon).rounded_rectangle([0, 0, BIG - 1, BIG - 1], radius=BIG // 5, fill=ACCENT)
    _mark(icon, BIG)
    icon.resize((192, 192), Image.LANCZOS).save(os.path.join(OUT_DIR, "icon_192.png"))
    Image.new("RGBA", (432, 432), ACCENT).save(os.path.join(OUT_DIR, "background.png"))
    fg = Image.new("RGBA", (BIG, BIG), (0, 0, 0, 0))
    inner = Image.new("RGBA", (int(BIG * 0.62), int(BIG * 0.62)), (0, 0, 0, 0))
    _mark(inner, inner.size[0])
    fg.paste(inner, ((BIG - inner.size[0]) // 2, (BIG - inner.size[1]) // 2), inner)
    fg.resize((432, 432), Image.LANCZOS).save(os.path.join(OUT_DIR, "foreground.png"))


if __name__ == "__main__":
    main()

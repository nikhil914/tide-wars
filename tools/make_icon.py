"""Makes the launcher icons in icon/ and the store icon from art/source/icon-otter.png.

icon/monochrome.png, for themed icons, is the plain wave mark and is not made here.
"""
import os
from PIL import Image, ImageDraw

ACCENT = (43, 143, 214, 255)
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
OUT_DIR = os.path.join(ROOT, "icon")
STORE = os.path.join(ROOT, "docs", "store", "graphics", "icon-512.png")
# The part of the picture a launcher shows: the face, the hat and the top of the wave.
CENTRE = (512, 430)
SHOWN = 620
# Adaptive layers are 108 dp wide and launchers show the middle 72 dp.
LAYER = SHOWN * 108 // 72


def _crop(img, side):
    x, y = CENTRE[0] - side // 2, CENTRE[1] - side // 2
    return img.crop((x, y, x + side, y + side))


def main():
    otter = Image.open(os.path.join(ROOT, "art", "source", "icon-otter.png")).convert("RGBA")
    tile = Image.new("RGBA", (SHOWN, SHOWN), ACCENT)
    tile.alpha_composite(_crop(otter, SHOWN))
    tile.resize((512, 512), Image.LANCZOS).save(STORE)
    mask = Image.new("L", (SHOWN, SHOWN), 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, SHOWN - 1, SHOWN - 1], radius=SHOWN // 5, fill=255)
    tile.putalpha(mask)
    tile.resize((192, 192), Image.LANCZOS).save(os.path.join(OUT_DIR, "icon_192.png"))
    layer = _crop(otter, LAYER)
    layer.resize((432, 432), Image.LANCZOS).save(os.path.join(OUT_DIR, "foreground.png"))
    Image.new("RGBA", (432, 432), ACCENT).save(os.path.join(OUT_DIR, "background.png"))


if __name__ == "__main__":
    main()

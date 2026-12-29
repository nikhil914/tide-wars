"""Exports the pictures in art/source/ into the sizes and formats the game and the store use.

Sprites are trimmed and centred in a square, so they line up at any size. Run with no arguments.
"""
import os
from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
SRC = os.path.join(ROOT, "art", "source")
OUT = os.path.join(ROOT, "art")
FONT = os.path.join(ROOT, "kit", "Fredoka.ttf")
SMALL = ["power-surge", "power-ebb", "power-sandbag", "power-riptide", "power-shield", "shell", "badge-daily", "badge-rising"]
LARGE = ["result-win", "result-lose", "help-shove", "help-tide"]
TEXT = (244, 241, 234)
SHADOW = (8, 30, 48)


def _open(name):
    return Image.open(os.path.join(SRC, name + ".png"))


def _square(name, size, pad=0.02):
    img = _open(name).convert("RGBA")
    img = img.crop(img.getchannel("A").point(lambda a: 255 if a > 8 else 0).getbbox())
    side = round(max(img.size) * (1 + pad * 2))
    out = Image.new("RGBA", (side, side), (0, 0, 0, 0))
    out.paste(img, ((side - img.width) // 2, (side - img.height) // 2))
    return out.resize((size, size), Image.LANCZOS)


def _banner():
    """Crops the banner to the Play size and sets the game name in its empty left side."""
    img = _open("feature-graphic").convert("RGB")
    h = round(img.width * 500 / 1024)
    top = (img.height - h) // 2
    img = img.crop((0, top, img.width, top + h)).resize((1024, 500), Image.LANCZOS)
    d = ImageDraw.Draw(img)
    lines = [("Tide Wars", 88, 650, 196), ("Shove the enemy into the sea", 27, 500, 312), ("before the tide takes you.", 27, 500, 348)]
    for text, size, weight, y in lines:
        font = ImageFont.truetype(FONT, size)
        font.set_variation_by_axes([weight if a["name"] in (b"Weight", "Weight") else a["default"] for a in font.get_variation_axes()])
        d.text((48, y + 3), text, font=font, fill=SHADOW)
        d.text((48, y), text, font=font, fill=TEXT)
    img.save(os.path.join(ROOT, "docs", "store", "graphics", "feature-graphic.png"))


def main():
    for name in SMALL:
        _square(name, 256).save(os.path.join(OUT, name + ".webp"), lossless=True)
    for name in LARGE:
        _square(name, 432).save(os.path.join(OUT, name + ".webp"), lossless=True)
    _open("title-scene").convert("RGB").save(os.path.join(OUT, "title-scene.webp"), quality=95)
    _banner()


if __name__ == "__main__":
    main()

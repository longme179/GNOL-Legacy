#!/usr/bin/env python3
"""GNOL Legacy v4.9.0 world polish art: stepped-alpha contact shadow & lava shoreline rows."""
import os
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SPRITES = os.path.join(ROOT, "assets", "v4_sprites")
TILES = os.path.join(ROOT, "assets", "tilesets")


def make_shadow():
    im = Image.new("RGBA", (16, 8), (0, 0, 0, 0))
    for y in range(8):
        for x in range(16):
            d = ((x - 7.5) / 7.6) ** 2 + ((y - 3.5) / 3.4) ** 2
            if d <= 1.0:
                a = 92 if d < 0.35 else (64 if d < 0.7 else 36)
                im.putpixel((x, y), (16, 12, 18, a))
    im.save(os.path.join(SPRITES, "v4_soft_shadow.png"))


if __name__ == "__main__":
    make_shadow()
    print("v4.9.0 world polish art generated.")

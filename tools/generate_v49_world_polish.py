#!/usr/bin/env python3
"""GNOL Legacy v4.9.0 world polish art: stepped-alpha contact shadow & lava shoreline rows."""
import os
import sys
from PIL import Image

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "art_v482"))
from canvas import PixelCanvas, PAL, rgba  # noqa: E402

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


def make_slime():
    c = PixelCanvas(32, 32)
    c.ellipse(16, 21, 11, 8.5, PAL["leaf"][3], "leaf")
    c.rect(6, 21, 26, 28, PAL["leaf"][3], "leaf")
    c.ellipse(16, 28, 10, 2, PAL["leaf"][3], "leaf")
    c.shade_material("leaf")
    for x, y in [(11, 15), (12, 14), (19, 13), (20, 14), (15, 13)]:
        c.px(x, y, rgba(PAL["emerald"][4]))
    c.rect(11, 20, 12, 22, (24, 20, 30, 255))
    c.rect(19, 20, 20, 22, (24, 20, 30, 255))
    c.px(11, 20, (240, 255, 240, 255))
    c.px(19, 20, (240, 255, 240, 255))
    c.line(14, 25, 17, 25, (40, 70, 40, 255))
    c.px(9, 16, rgba(PAL["leaf"][5]))
    c.px(10, 15, rgba(PAL["leaf"][5]))
    c.apply_sel_out()
    c.save(os.path.join(SPRITES, "v4_enemy_moss_slime.png"))


def make_jelly():
    c = PixelCanvas(32, 32)
    c.ellipse(16, 13, 10, 8, PAL["teal"][3], "teal")
    c.rect(6, 13, 26, 17, PAL["teal"][3], "teal")
    c.shade_material("teal")
    for i, x in enumerate([8, 12, 16, 20, 24]):
        for y in range(18, 27 + (i % 2) * 2):
            c.px(x + (1 if (y // 3) % 2 else 0), y, rgba(PAL["teal"][2 + (y % 2)]))
    c.ellipse(16, 12, 4, 3, rgba(PAL["teal"][5], 255))
    c.px(13, 9, (255, 255, 255, 255))
    c.apply_sel_out()
    im = c.to_image()
    px = im.load()
    for y in range(32):
        for x in range(32):
            r, g, b, a = px[x, y]
            if a > 0 and y > 9:
                px[x, y] = (r, g, b, 210)
    im.save(os.path.join(SPRITES, "v4_enemy_mist_jelly.png"))


def make_bat():
    c = PixelCanvas(32, 32)
    c.poly([(16, 15), (3, 9), (5, 14), (2, 18), (8, 17), (11, 21), (15, 19)], PAL["astral"][2], "astral")
    c.poly([(16, 15), (29, 9), (27, 14), (30, 18), (24, 17), (21, 21), (17, 19)], PAL["astral"][2], "astral")
    c.shade_material("astral")
    c.ellipse(16, 17, 3.5, 4.5, PAL["basalt"][3], "basalt")
    c.poly([(13, 13), (14, 9), (15, 13)], PAL["basalt"][3], "basalt")
    c.poly([(17, 13), (18, 9), (19, 13)], PAL["basalt"][3], "basalt")
    c.shade_material("basalt")
    c.px(15, 16, (255, 220, 90, 255))
    c.px(17, 16, (255, 220, 90, 255))
    c.px(16, 19, (240, 240, 230, 255))
    c.apply_sel_out()
    c.save(os.path.join(SPRITES, "v4_enemy_cave_bat.png"))


def make_ember_tree():
    src = Image.open(os.path.join(SPRITES, "v4_tree_frost_tall.png")).convert("RGBA")
    out = src.copy()
    px, sp = out.load(), src.load()
    w, h = src.size
    ramp = PAL["basalt"]
    for y in range(h):
        for x in range(w):
            r, g, b, a = sp[x, y]
            if a == 0:
                continue
            lum = (r * 0.3 + g * 0.59 + b * 0.11) / 255.0
            if r > b:  # trunk
                px[x, y] = (int(r * 0.45), int(g * 0.35), int(b * 0.35), a)
                continue
            col = ramp[min(5, int(lum * 6.2))]
            below = sp[x, y + 1][3] if y + 1 < h else 0
            if below == 0 or (lum > 0.8 and (x + y) % 3 == 0):
                col = (255, 120 + (x * 7) % 60, 40)
            px[x, y] = (col[0], col[1], col[2], a)
    out.save(os.path.join(SPRITES, "v4_tree_ember_tall.png"))


def extend_lava_shores():
    """Rows 0-1: water shores (untouched). Rows 2-3: same masks recolored as cooling basalt crust + molten glow."""
    path = os.path.join(TILES, "gnol_v4_shores.png")
    src = Image.open(path).convert("RGBA")
    water = src.crop((0, 0, 128, 32))
    lava = water.copy()
    px = lava.load()
    for y in range(32):
        for x in range(128):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            if b > r:
                px[x, y] = (255, 170, 60, a)
            else:
                lum = (r + g + b) / 765.0
                c = PAL["basalt"][min(5, 1 + int(lum * 4))]
                px[x, y] = (c[0], c[1], c[2], a)
    out = Image.new("RGBA", (128, 64), (0, 0, 0, 0))
    out.paste(water, (0, 0))
    out.paste(lava, (0, 32))
    out.save(path)


if __name__ == "__main__":
    make_shadow()
    make_slime()
    make_jelly()
    make_bat()
    make_ember_tree()
    extend_lava_shores()
    print("v4.9.0 world polish art generated.")

#!/usr/bin/env python3
"""Master runner for GNOL Legacy v4.8.2 Native 32x32 Pixel Art Overhaul + Contact Sheet QA."""
import os
import sys
from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "tools", "art_v482"))

from gear import GEAR_GENERATORS
from items_and_sprites import OTHER_ITEM_GENERATORS, WORLD_SPRITE_GENERATORS

ITEMS_DIR = os.path.join(ROOT, "assets", "v4_items")
SPRITES_DIR = os.path.join(ROOT, "assets", "v4_sprites")


def make_contact_sheet(files, base_dir, out_path, cols=8, cell=84, scale=2):
    rows = (len(files) + cols - 1) // cols
    sheet = Image.new("RGBA", (cols * cell, rows * cell), (32, 24, 19, 255))
    draw = ImageDraw.Draw(sheet)
    for idx, fn in enumerate(files):
        im = Image.open(os.path.join(base_dir, fn)).convert("RGBA")
        cx = (idx % cols) * cell
        cy = (idx // cols) * cell
        draw.rectangle([cx + 2, cy + 2, cx + cell - 3, cy + cell - 3], outline=(76, 61, 47, 255))
        w, h = im.size
        if w == 256 and h == 256:
            im = im.crop((0, 0, 64, 64))
            w, h = im.size
        if scale is None:
            sc = min((cell - 18) / w, (cell - 24) / h)
            if sc >= 1:
                sc = int(sc)
            nw, nh = max(1, int(w * sc)), max(1, int(h * sc))
        else:
            nw, nh = w * scale, h * scale
        resized = im.resize((nw, nh), Image.NEAREST)
        sheet.alpha_composite(resized, (cx + (cell - nw) // 2, cy + 5 + (cell - 20 - nh) // 2))
        label = fn.replace(".png", "")
        if len(label) > 13:
            label = label[:13]
        draw.text((cx + 4, cy + cell - 14), label, fill=(225, 206, 180, 255))
    sheet.save(out_path)


def main():
    existing_items = sorted(f for f in os.listdir(ITEMS_DIR) if f.endswith(".png"))
    all_gens = {}
    all_gens.update(GEAR_GENERATORS)
    all_gens.update(OTHER_ITEM_GENERATORS)

    missing = [f for f in existing_items if f not in all_gens]
    extra = [f for f in all_gens if f not in existing_items]
    print(f"Existing v4_items PNGs: {len(existing_items)} | Generators: {len(all_gens)}")
    if missing:
        print("WARNING missing generators:", missing)
    if extra:
        print("WARNING extra generators:", extra)

    color_counts = []
    for fn, fn_gen in all_gens.items():
        canvas = fn_gen()
        out_path = os.path.join(ITEMS_DIR, fn)
        canvas.save(out_path)
        im = canvas.to_image()
        cols = len(set(p for p in im.getdata() if p[3] > 0))
        color_counts.append((fn, im.size, cols))

    for fn, fn_gen in WORLD_SPRITE_GENERATORS.items():
        canvas = fn_gen()
        out_path = os.path.join(SPRITES_DIR, fn)
        canvas.save(out_path)
        im = canvas.to_image()
        cols = len(set(p for p in im.getdata() if p[3] > 0))
        print(f"  [WORLD SPRITE] {fn:26s} {im.size[0]}x{im.size[1]} ({cols} colors)")

    min_c = min(c[2] for c in color_counts)
    avg_c = sum(c[2] for c in color_counts) / len(color_counts)
    max_c = max(c[2] for c in color_counts)
    print(f"Generated {len(color_counts)} native 32x32 item icons | colors: min={min_c}, avg={avg_c:.1f}, max={max_c}")

    # Generate contact sheets for visual QA
    make_contact_sheet(list(GEAR_GENERATORS.keys()), ITEMS_DIR, "/tmp/audit_v482_gear.png", cols=8, cell=84, scale=2)
    make_contact_sheet(list(OTHER_ITEM_GENERATORS.keys()), ITEMS_DIR, "/tmp/audit_v482_other.png", cols=8, cell=84, scale=2)
    all_sprites = sorted(f for f in os.listdir(SPRITES_DIR) if f.endswith(".png"))
    make_contact_sheet(all_sprites, SPRITES_DIR, "/tmp/audit_v482_sprites.png", cols=5, cell=112, scale=None)
    print("Contact sheets saved to /tmp/audit_v482_*.png")


if __name__ == "__main__":
    main()

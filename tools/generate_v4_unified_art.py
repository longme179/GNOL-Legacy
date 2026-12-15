#!/usr/bin/env python3
"""generate_v4_unified_art.py — Unified Storybook 16-bit Pixel Art Generator for GNOL Legacy v4.1.0.
Generates cohesive 16x16 tilesets (Terrain, Walls, Objects) and all 68 bespoke 16x16 item icons
sharing the exact #1a1420 ink outline and material ramps of PaperDoll2D.
"""
from __future__ import annotations
import os, random
from pathlib import Path
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent

# --- MASTER UNIFIED STORYBOOK PALETTE (matches PaperDoll2D #1a1420 ink outline) ---
INK = (26, 20, 32, 255)        # #1a1420
SHADOW = (26, 20, 32, 110)
CLEAR = (0, 0, 0, 0)

RAMPS = {
    "grass":      [(52, 86, 62), (76, 122, 74), (108, 158, 88), (154, 196, 112)],
    "lush":       [(44, 78, 56), (66, 112, 68), (96, 148, 82), (144, 188, 104)],
    "dirt":       [(68, 45, 36), (102, 68, 50), (136, 95, 68), (172, 128, 94)],
    "tilled":     [(48, 30, 24), (74, 48, 36), (98, 66, 48), (124, 86, 64)],
    "watered":    [(32, 20, 18), (50, 32, 26), (68, 46, 36), (92, 66, 52)],
    "wood":       [(66, 40, 29), (108, 68, 44), (150, 102, 66), (194, 144, 96)],
    "stone":      [(54, 52, 68), (86, 84, 104), (124, 122, 144), (168, 166, 188)],
    "brick":      [(82, 46, 48), (124, 68, 64), (164, 96, 84), (202, 134, 114)],
    "water":      [(34, 70, 104), (50, 106, 144), (78, 150, 184), (142, 210, 228)],
    "deep_water": [(24, 48, 78), (36, 76, 114), (56, 112, 150), (102, 168, 196)],
    "sand":       [(130, 102, 70), (176, 144, 98), (212, 182, 128), (240, 218, 168)],
    "frost":      [(56, 86, 118), (92, 138, 176), (142, 194, 224), (214, 242, 255)],
    "basalt":     [(36, 32, 46), (56, 50, 72), (82, 74, 102), (118, 108, 144)],
    "obsidian":   [(28, 22, 42), (52, 38, 78), (88, 62, 126), (146, 112, 194)],
    "copper":     [(108, 50, 34), (168, 84, 50), (214, 126, 72), (245, 186, 122)],
    "iron":       [(68, 74, 90), (114, 124, 144), (168, 178, 196), (222, 230, 242)],
    "gold":       [(132, 82, 24), (196, 134, 36), (240, 190, 62), (255, 240, 156)],
    "ember":      [(118, 28, 34), (190, 52, 40), (236, 108, 46), (255, 210, 92)],
    "astral":     [(62, 38, 110), (108, 64, 176), (158, 110, 230), (218, 188, 255)],
    "crimson":    [(104, 28, 44), (164, 46, 62), (214, 82, 88), (248, 148, 138)],
    "berry":      [(64, 34, 96), (104, 54, 152), (152, 92, 204), (206, 160, 244)],
    "gel":        [(44, 128, 114), (72, 178, 154), (118, 222, 192), (196, 250, 232)],
}


def c(ramp: str, idx: int, a: int = 255) -> tuple[int, int, int, int]:
    r, g, b = RAMPS[ramp][idx]
    return (r, g, b, a)


def px(im: Image.Image, x: int, y: int, col: tuple[int, int, int, int]) -> None:
    if 0 <= x < im.width and 0 <= y < im.height:
        im.putpixel((x, y), col)


def rect(im: Image.Image, x0: int, y0: int, x1: int, y1: int, col: tuple[int, int, int, int]) -> None:
    for y in range(max(0, y0), min(im.height, y1 + 1)):
        for x in range(max(0, x0), min(im.width, x1 + 1)):
            im.putpixel((x, y), col)


def outline_sprite(im: Image.Image) -> Image.Image:
    out = im.copy()
    w, h = im.size
    for y in range(h):
        for x in range(w):
            if im.getpixel((x, y))[3] == 0:
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    nx, ny = x + dx, y + dy
                    if 0 <= nx < w and 0 <= ny < h and im.getpixel((nx, ny))[3] > 200:
                        out.putpixel((x, y), INK)
                        break
    return out


def make_ground_tile(tid: int) -> Image.Image:
    im = Image.new("RGBA", (16, 16), CLEAR)
    rng = random.Random(1000 + tid * 37)
    if tid in (0, 1):  # Grass / Lush Grass
        rmp = "grass" if tid == 0 else "lush"
        rect(im, 0, 0, 15, 15, c(rmp, 1))
        for y in range(16):
            for x in range(16):
                r = rng.random()
                if r < 0.16: px(im, x, y, c(rmp, 0))
                elif r < 0.34: px(im, x, y, c(rmp, 2))
        # Soft grass tufts
        for tx, ty in ((3, 4), (11, 6), (6, 12), (13, 13)):
            px(im, tx, ty, c(rmp, 2)); px(im, tx, ty - 1, c(rmp, 3))
            if tid == 1 and tx == 11:
                px(im, tx + 1, ty - 1, c("gold", 3))  # tiny wildflower
    elif tid == 2:  # Dirt
        rect(im, 0, 0, 15, 15, c("dirt", 1))
        for y in range(16):
            for x in range(16):
                r = rng.random()
                if r < 0.18: px(im, x, y, c("dirt", 0))
                elif r < 0.34: px(im, x, y, c("dirt", 2))
        for tx, ty in ((4, 5), (11, 11)):
            px(im, tx, ty, c("dirt", 3)); px(im, tx + 1, ty, c("dirt", 0))
    elif tid in (3, 4):  # Tilled / Watered Soil
        rmp = "tilled" if tid == 3 else "watered"
        rect(im, 0, 0, 15, 15, c(rmp, 1))
        for y in (2, 6, 10, 14):
            rect(im, 1, y, 14, y, c(rmp, 0))
            rect(im, 1, y - 1, 14, y - 1, c(rmp, 2))
        if tid == 4:
            for tx, ty in ((4, 3), (10, 7), (6, 11)):
                px(im, tx, ty, c("water", 2))
    elif tid in (5, 6):  # Shallow / Deep Water
        rmp = "water" if tid == 5 else "deep_water"
        rect(im, 0, 0, 15, 15, c(rmp, 1))
        for y in range(0, 16, 4):
            off = (y // 4) * 3 % 8
            rect(im, off, y, off + 4, y, c(rmp, 2))
            px(im, off + 1, y, c(rmp, 3))
            rect(im, (off + 7) % 13, y + 2, (off + 9) % 13, y + 2, c(rmp, 0))
    elif tid == 7:  # Sand
        rect(im, 0, 0, 15, 15, c("sand", 1))
        for y in range(16):
            for x in range(16):
                r = rng.random()
                if r < 0.15: px(im, x, y, c("sand", 0))
                elif r < 0.35: px(im, x, y, c("sand", 2))
                elif r < 0.40: px(im, x, y, c("sand", 3))
    elif tid == 8:  # Stone Floor
        rect(im, 0, 0, 15, 15, c("stone", 1))
        rect(im, 0, 0, 15, 0, c("stone", 0)); rect(im, 0, 8, 15, 8, c("stone", 0))
        rect(im, 7, 0, 7, 7, c("stone", 0)); rect(im, 15, 8, 15, 15, c("stone", 0))
        rect(im, 1, 1, 6, 1, c("stone", 2)); rect(im, 1, 9, 14, 9, c("stone", 2))
    elif tid == 9:  # Wood Planks
        rect(im, 0, 0, 15, 15, c("wood", 1))
        for y in (0, 4, 8, 12):
            rect(im, 0, y, 15, y, c("wood", 0))
            rect(im, 0, y + 1, 15, y + 1, c("wood", 2))
        px(im, 5, 2, c("wood", 0)); px(im, 12, 6, c("wood", 0)); px(im, 3, 10, c("wood", 0))
    elif tid == 10:  # Timber Bridge
        rect(im, 0, 0, 15, 15, c("water", 0))
        for x in range(1, 15, 3):
            rect(im, x, 1, x + 1, 14, c("wood", 2))
            px(im, x, 2, c("wood", 3)); px(im, x + 1, 13, c("wood", 0))
        rect(im, 0, 0, 15, 1, c("wood", 0)); rect(im, 0, 14, 15, 15, c("wood", 0))
    elif tid == 11:  # Frost Floor
        rect(im, 0, 0, 15, 15, c("frost", 1))
        for y in range(16):
            for x in range(16):
                if (x + y) % 5 == 0: px(im, x, y, c("frost", 2))
                elif (x * 3 + y) % 11 == 0: px(im, x, y, c("frost", 3))
                elif (x + y * 2) % 9 == 0: px(im, x, y, c("frost", 0))
    elif tid == 12:  # Basalt Floor
        rect(im, 0, 0, 15, 15, c("basalt", 1))
        for x, y in ((2, 3), (3, 4), (4, 4), (10, 9), (11, 10), (12, 10)):
            px(im, x, y, c("basalt", 0))
        for x, y in ((2, 2), (10, 8), (6, 13)):
            px(im, x, y, c("basalt", 2))
    elif tid == 13:  # Lava
        rect(im, 0, 0, 15, 15, c("ember", 1))
        for y in range(16):
            for x in range(16):
                if (x + y * 2) % 7 == 0: px(im, x, y, c("ember", 2))
                elif (x * 2 + y) % 11 == 0: px(im, x, y, c("ember", 3))
                elif (x + y) % 9 == 0: px(im, x, y, c("ember", 0))
    elif tid == 14:  # Cave Floor
        rect(im, 0, 0, 15, 15, c("basalt", 1))
        for y in range(16):
            for x in range(16):
                r = rng.random()
                if r < 0.20: px(im, x, y, c("basalt", 0))
                elif r < 0.34: px(im, x, y, c("stone", 1))
    else:  # 15: Mine Mat
        rect(im, 0, 0, 15, 15, c("stone", 0))
        rect(im, 1, 1, 14, 14, c("crimson", 1))
        rect(im, 2, 2, 13, 13, c("gold", 2))
        rect(im, 3, 3, 12, 12, c("crimson", 2))
    return im


def make_wall_tile(tid: int) -> Image.Image:
    im = Image.new("RGBA", (16, 16), CLEAR)
    if tid in (0, 1, 2, 3, 4, 5, 6, 7, 8, 9):
        base_map = {
            0: "dirt", 1: "stone", 2: "wood", 3: "brick",
            4: "stone", 5: "stone", 6: "stone", 7: "frost", 8: "basalt", 9: "obsidian"
        }
        ore_map = {4: "copper", 5: "iron", 6: "gold", 7: "frost", 8: "ember", 9: "obsidian"}
        b = base_map[tid]
        # Top-down 3/4 block: dark ink frame, lit top cap (y 1..6), shaded front face (y 7..14)
        rect(im, 0, 0, 15, 15, INK)
        rect(im, 1, 1, 14, 6, c(b, 2))
        rect(im, 1, 1, 14, 2, c(b, 3))
        rect(im, 1, 7, 14, 14, c(b, 1))
        rect(im, 1, 13, 14, 14, c(b, 0))
        rect(im, 1, 6, 14, 6, c(b, 0))
        if tid == 1:  # Mossy stone tufts
            rect(im, 2, 1, 6, 2, c("grass", 2)); px(im, 4, 3, c("grass", 1))
            rect(im, 10, 2, 13, 3, c("grass", 2))
        elif tid == 2:  # Wood vertical planks
            for x in (4, 8, 12):
                rect(im, x, 1, x, 14, c("wood", 0))
        elif tid == 3:  # Brick mortar
            rect(im, 1, 10, 14, 10, c("brick", 0))
            rect(im, 6, 7, 6, 10, c("brick", 0)); rect(im, 11, 10, 11, 14, c("brick", 0))
        if tid in ore_map:
            o = ore_map[tid]
            for ox, oy in ((3, 3), (10, 2), (4, 9), (10, 10), (7, 12)):
                rect(im, ox, oy, ox + 2, oy + 1, c(o, 2))
                px(im, ox, oy, c(o, 3))
                px(im, ox + 2, oy + 1, c(o, 0))
    elif tid == 10:  # Door Closed
        rect(im, 2, 0, 13, 15, INK)
        rect(im, 3, 1, 12, 14, c("wood", 2))
        rect(im, 4, 2, 11, 6, c("wood", 1)); rect(im, 4, 8, 11, 13, c("wood", 1))
        rect(im, 10, 8, 11, 9, c("gold", 3))  # knob
    elif tid == 11:  # Door Open
        rect(im, 2, 0, 5, 15, INK)
        rect(im, 3, 1, 4, 14, c("wood", 2))
        px(im, 4, 8, c("gold", 3))
    elif tid == 12:  # Wooden Fence
        rect(im, 2, 3, 5, 14, c("wood", 2)); rect(im, 10, 3, 13, 14, c("wood", 2))
        rect(im, 1, 6, 14, 7, c("wood", 3)); rect(im, 1, 10, 14, 11, c("wood", 1))
        im = outline_sprite(im)
    elif tid == 13:  # Wall Torch
        rect(im, 7, 6, 8, 13, c("wood", 1))
        rect(im, 6, 3, 9, 6, c("ember", 2)); rect(im, 7, 2, 8, 5, c("ember", 3))
        im = outline_sprite(im)
    elif tid == 14:  # Mine Ladder Down (dark pit + wooden ladder)
        rect(im, 1, 1, 14, 14, INK)
        rect(im, 2, 2, 13, 13, c("basalt", 0))
        rect(im, 4, 2, 5, 13, c("wood", 2)); rect(im, 10, 2, 11, 13, c("wood", 2))
        for y in (4, 7, 10, 12):
            rect(im, 5, y, 10, y, c("wood", 3))
    else:  # 15: Mine Ladder Up (warm light + ladder)
        rect(im, 1, 1, 14, 14, INK)
        rect(im, 2, 2, 13, 13, c("gold", 1))
        rect(im, 3, 2, 12, 5, c("gold", 3))
        rect(im, 4, 2, 5, 13, c("wood", 2)); rect(im, 10, 2, 11, 13, c("wood", 2))
        for y in (4, 7, 10, 12):
            rect(im, 5, y, 10, y, c("wood", 3))
    return im


def make_object_tile(tid: int) -> Image.Image:
    im = Image.new("RGBA", (16, 16), CLEAR)
    if tid in (0, 1):  # Oak Tree / Frost Pine
        rmp = "grass" if tid == 0 else "frost"
        rect(im, 6, 10, 9, 14, c("wood", 1)); px(im, 7, 11, c("wood", 2))
        if tid == 0:
            rect(im, 3, 3, 12, 10, c(rmp, 1))
            rect(im, 4, 2, 11, 8, c(rmp, 2))
            rect(im, 5, 2, 9, 4, c(rmp, 3))
        else:
            rect(im, 6, 1, 9, 3, c(rmp, 3))
            rect(im, 4, 4, 11, 6, c(rmp, 2))
            rect(im, 2, 7, 13, 10, c(rmp, 1))
        im = outline_sprite(im)
    elif tid == 2:  # Workbench
        rect(im, 2, 5, 13, 8, c("wood", 3)); rect(im, 2, 8, 13, 10, c("wood", 2))
        rect(im, 3, 10, 4, 14, c("wood", 1)); rect(im, 11, 10, 12, 14, c("wood", 1))
        rect(im, 4, 6, 7, 7, c("iron", 2))  # tools on top
        im = outline_sprite(im)
    elif tid == 3:  # Stone Furnace
        rect(im, 3, 3, 12, 14, c("stone", 1)); rect(im, 4, 2, 11, 5, c("stone", 2))
        rect(im, 5, 9, 10, 13, c("ember", 2)); rect(im, 6, 10, 9, 12, c("ember", 3))
        im = outline_sprite(im)
    elif tid == 4:  # Iron Anvil
        rect(im, 2, 5, 13, 7, c("iron", 3)); rect(im, 4, 7, 11, 9, c("iron", 2))
        rect(im, 6, 9, 9, 12, c("iron", 1)); rect(im, 3, 12, 12, 14, c("iron", 0))
        im = outline_sprite(im)
    elif tid == 5:  # Alchemist Cauldron
        rect(im, 3, 6, 12, 13, c("basalt", 1)); rect(im, 4, 5, 11, 7, c("gel", 2))
        px(im, 6, 4, c("gel", 3)); px(im, 9, 3, c("gel", 3))
        im = outline_sprite(im)
    elif tid == 6:  # Wooden Chest
        rect(im, 2, 4, 13, 13, c("wood", 2)); rect(im, 2, 4, 13, 7, c("wood", 3))
        rect(im, 2, 8, 13, 8, c("iron", 1)); rect(im, 7, 7, 8, 10, c("gold", 3))
        im = outline_sprite(im)
    elif tid == 7:  # Guild Bed
        rect(im, 2, 3, 13, 14, c("wood", 1))
        rect(im, 3, 4, 12, 6, c("iron", 3))  # pillow
        rect(im, 3, 7, 12, 13, c("crimson", 2)); rect(im, 3, 7, 12, 8, c("crimson", 3))
        im = outline_sprite(im)
    elif tid == 8:  # Standing Torch
        rect(im, 7, 7, 8, 14, c("wood", 2))
        rect(im, 6, 3, 9, 7, c("ember", 2)); rect(im, 7, 2, 8, 5, c("ember", 3))
        im = outline_sprite(im)
    elif tid == 9:  # Lantern Post
        rect(im, 7, 5, 8, 14, c("iron", 1)); rect(im, 5, 3, 10, 4, c("iron", 2))
        rect(im, 6, 5, 9, 8, c("gold", 3))
        im = outline_sprite(im)
    elif tid == 10:  # Boss Altar
        rect(im, 2, 9, 13, 14, c("stone", 1)); rect(im, 3, 7, 12, 9, c("stone", 2))
        rect(im, 6, 3, 9, 7, c("astral", 2)); rect(im, 7, 4, 8, 6, c("astral", 3))
        im = outline_sprite(im)
    elif tid == 11:  # Wild Herb
        rect(im, 5, 9, 10, 13, c("grass", 2)); px(im, 7, 7, c("gold", 3)); px(im, 9, 8, c("crimson", 3))
        im = outline_sprite(im)
    elif tid == 12:  # Crop Stage 1 (Sprout)
        rect(im, 7, 10, 8, 13, c("grass", 2)); px(im, 6, 9, c("grass", 3)); px(im, 9, 9, c("grass", 3))
        im = outline_sprite(im)
    elif tid == 13:  # Crop Stage 2 (Growing)
        rect(im, 6, 8, 9, 13, c("grass", 1)); rect(im, 5, 6, 10, 9, c("grass", 2))
        px(im, 7, 5, c("grass", 3)); px(im, 9, 6, c("grass", 3))
        im = outline_sprite(im)
    else:  # 14+: Crop Stage 3 (Ready Golden Harvest)
        rect(im, 5, 7, 10, 13, c("grass", 1)); rect(im, 4, 5, 11, 9, c("grass", 2))
        rect(im, 6, 3, 9, 6, c("gold", 2)); px(im, 7, 3, c("gold", 3)); px(im, 8, 4, c("gold", 3))
        im = outline_sprite(im)
    return im


def draw_item_icon(item_id: str) -> Image.Image:
    im = Image.new("RGBA", (16, 16), CLEAR)

    def pick_ramp(iid: str) -> str:
        for k in ("wood", "copper", "iron", "gold", "frost", "ember", "basalt", "obsidian", "astral"):
            if k in iid: return k
        return "iron"

    # 1. Pickaxes
    if "pick" in item_id:
        r = pick_ramp(item_id)
        for i in range(4, 13):
            px(im, i, 15 - i, c("wood", 1)); px(im, i + 1, 15 - i, c("wood", 2))
        rect(im, 5, 2, 12, 4, c(r, 2)); rect(im, 6, 2, 11, 3, c(r, 3))
        rect(im, 11, 4, 13, 8, c(r, 1)); px(im, 12, 9, c(r, 0))
    # 2. Axes
    elif "axe" in item_id:
        r = pick_ramp(item_id)
        for i in range(3, 12):
            px(im, i, 15 - i, c("wood", 1)); px(im, i + 1, 15 - i, c("wood", 2))
        rect(im, 8, 2, 13, 7, c(r, 2)); rect(im, 9, 3, 13, 6, c(r, 3))
        px(im, 13, 4, c(r, 3)); px(im, 8, 7, c(r, 0))
    # 3. Hoe
    elif item_id == "tool_hoe":
        for i in range(3, 12):
            px(im, i, 15 - i, c("wood", 1)); px(im, i + 1, 15 - i, c("wood", 2))
        rect(im, 9, 2, 13, 4, c("iron", 3)); rect(im, 12, 4, 13, 7, c("iron", 2))
    # 4. Watering Can
    elif item_id == "tool_watering_can":
        rect(im, 5, 6, 12, 12, c("copper", 2)); rect(im, 6, 7, 11, 8, c("copper", 3))
        rect(im, 2, 8, 5, 9, c("copper", 1)); px(im, 2, 7, c("water", 3))
        rect(im, 7, 4, 11, 5, c("copper", 1))
    # 5. Fishing Rod
    elif item_id == "tool_fishing_rod":
        for i in range(2, 12):
            px(im, i, 14 - i, c("wood", 2))
        rect(im, 12, 3, 12, 11, c("frost", 3))
        px(im, 12, 12, c("crimson", 3)); px(im, 11, 12, c("iron", 3))
    # 6. Melee Weapons
    elif item_id in ("wpn_copper_blade", "wpn_iron_halberd", "wpn_ember_hammer"):
        r = pick_ramp(item_id)
        if "hammer" in item_id:
            for i in range(3, 11): px(im, i, 14 - i, c("wood", 1))
            rect(im, 7, 2, 13, 7, c(r, 2)); rect(im, 8, 3, 12, 5, c(r, 3))
        else:
            for i in range(4, 13):
                px(im, i, 15 - i, c(r, 2)); px(im, i, 14 - i, c(r, 3))
            rect(im, 3, 10, 6, 11, c("gold", 2)); px(im, 3, 12, c("wood", 1))
    # 7. Bows / Crossbows
    elif "bow" in item_id:
        r = "frost" if "frost" in item_id else "wood"
        for y in range(3, 13):
            x = 5 if y in (3, 12) else (4 if y in (4, 11) else 3)
            rect(im, x, y, x + 1, y, c(r, 2))
        rect(im, 6, 3, 6, 12, c("iron", 3))
        rect(im, 4, 7, 13, 8, c("gold", 2)); px(im, 13, 7, c(r, 3))
    # 8. Magic Staff / Summon Rod
    elif "staff" in item_id or "tome" in item_id:
        r = "astral" if "astral" in item_id else "gel"
        for i in range(3, 12): px(im, i, 15 - i, c("wood", 2))
        rect(im, 9, 2, 13, 6, c(r, 2)); rect(im, 10, 3, 12, 5, c(r, 3))
    # 9. Armor
    elif item_id.startswith("arm_"):
        r = pick_ramp(item_id)
        if "helm" in item_id or "tiara" in item_id:
            rect(im, 4, 4, 11, 11, c(r, 2)); rect(im, 5, 4, 10, 6, c(r, 3))
            rect(im, 6, 9, 9, 11, INK)
        else:
            rect(im, 4, 3, 11, 12, c(r, 2)); rect(im, 2, 4, 4, 8, c(r, 1)); rect(im, 11, 4, 13, 8, c(r, 1))
            rect(im, 5, 4, 10, 6, c(r, 3)); rect(im, 7, 7, 8, 11, c("gold", 2))
    # 10. Accessories
    elif item_id.startswith("acc_"):
        r = "gold" if "signet" in item_id else ("copper" if "compass" in item_id else "water")
        rect(im, 4, 4, 11, 11, c(r, 2)); rect(im, 6, 6, 9, 9, c(r, 3))
        px(im, 7, 7, c("crimson", 3) if "compass" in item_id else c("astral", 3))
    # 11. Ores
    elif item_id.startswith("ore_") or item_id in ("mat_stone", "mat_obsidian"):
        r = pick_ramp(item_id) if not item_id == "mat_stone" else "stone"
        rect(im, 3, 5, 12, 12, c("stone", 1)); rect(im, 4, 4, 11, 10, c("stone", 2))
        for ox, oy in ((5, 6), (9, 7), (6, 9)):
            rect(im, ox, oy, ox + 2, oy + 1, c(r, 2)); px(im, ox, oy, c(r, 3))
    # 12. Bars
    elif item_id.startswith("bar_"):
        r = pick_ramp(item_id)
        rect(im, 3, 6, 12, 11, c(r, 1)); rect(im, 4, 5, 11, 9, c(r, 2)); rect(im, 5, 5, 10, 6, c(r, 3))
    # 13. Wood / Gel / Blocks
    elif item_id == "mat_wood":
        rect(im, 2, 6, 13, 11, c("wood", 2)); rect(im, 3, 6, 12, 7, c("wood", 3))
        rect(im, 11, 7, 13, 10, c("sand", 2))
    elif item_id == "mat_gel":
        rect(im, 4, 6, 11, 12, c("gel", 2)); rect(im, 5, 5, 10, 8, c("gel", 3)); px(im, 6, 6, (255, 255, 255, 255))
    elif item_id in ("mat_dirt_block", "mat_wood_wall", "place_wood_floor"):
        tid = 0 if "dirt" in item_id else 2
        tile = make_wall_tile(tid) if "floor" not in item_id else make_ground_tile(9)
        return tile.resize((16, 16), Image.NEAREST)
    # 14. Placeable Objects (reuse exact redesigned object/wall tile for 100% style parity!)
    elif item_id.startswith("place_"):
        obj_map = {
            "place_torch": 8, "place_lantern": 9, "place_workbench": 2, "place_furnace": 3,
            "place_anvil": 4, "place_cauldron": 5, "place_chest": 6, "place_bed": 7,
        }
        if item_id == "place_door":
            return make_wall_tile(10)
        return make_object_tile(obj_map.get(item_id, 2))
    # 15. Seeds
    elif item_id.startswith("seed_"):
        r = "gold" if "sun" in item_id else ("berry" if "moon" in item_id else ("frost" if "frost" in item_id else "ember"))
        rect(im, 4, 4, 11, 13, c("sand", 2)); rect(im, 5, 4, 10, 5, c("sand", 3))
        rect(im, 6, 7, 9, 10, c(r, 2)); px(im, 7, 8, c(r, 3))
    # 16. Crops / Herbs
    elif item_id.startswith("herb_"):
        r = "gold" if "sun" in item_id else ("berry" if "moon" in item_id else ("frost" if "frost" in item_id else "ember"))
        rect(im, 7, 8, 8, 13, c("grass", 2)); px(im, 5, 10, c("grass", 3)); px(im, 10, 10, c("grass", 3))
        rect(im, 5, 3, 10, 8, c(r, 2)); rect(im, 6, 4, 9, 6, c(r, 3))
    # 17. Fish
    elif item_id.startswith("fish_"):
        r = "frost" if "frost" in item_id else "water"
        rect(im, 4, 6, 11, 10, c(r, 2)); rect(im, 5, 6, 10, 7, c(r, 3))
        rect(im, 11, 5, 13, 11, c(r, 1)); px(im, 6, 7, INK)
    # 18. Potions & Food
    elif item_id.startswith("pot_") or item_id.startswith("food_"):
        if item_id.startswith("pot_"):
            r = "ember" if "ember" in item_id else "crimson"
            rect(im, 6, 3, 9, 5, c("wood", 2)); rect(im, 4, 6, 11, 13, c(r, 2))
            rect(im, 5, 7, 9, 9, c(r, 3)); px(im, 6, 8, (255, 255, 255, 255))
        else:
            r = "berry" if "berry" in item_id else "frost"
            rect(im, 3, 7, 12, 12, c("sand", 2)); rect(im, 4, 5, 11, 8, c(r, 2)); rect(im, 5, 5, 10, 6, c(r, 3))
    # 19. Boss Summoners
    elif item_id.startswith("sum_"):
        r = "grass" if "briar" in item_id else ("water" if "tide" in item_id else ("frost" if "frost" in item_id else ("ember" if "ember" in item_id else "astral")))
        rect(im, 4, 3, 11, 12, c(r, 1)); rect(im, 5, 4, 10, 11, c(r, 2)); rect(im, 6, 5, 9, 8, c(r, 3))
        px(im, 7, 6, (255, 255, 255, 255))
    return outline_sprite(im)


def write_import(png_path: Path) -> None:
    imp = png_path.with_suffix(png_path.suffix + ".import")
    rel = "res://" + png_path.relative_to(ROOT).as_posix()
    imp.write_text(
        f'[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n'
        f'path="res://.godot/imported/{png_path.name}.ctex"\n\n'
        f'[deps]\n\nsource_file="{rel}"\n\n'
        f'[params]\n\ncompress/mode=0\nmipmaps/generate=false\n',
        encoding="utf-8",
    )


def main() -> None:
    # 1. Regenerate 3 unified 16x16 tileset atlases (128x32)
    ts_dir = ROOT / "assets/tilesets"
    ts_dir.mkdir(parents=True, exist_ok=True)
    for fname, fn in (
        ("gnol_v4_terrain.png", make_ground_tile),
        ("gnol_v4_walls.png", make_wall_tile),
        ("gnol_v4_objects.png", make_object_tile),
    ):
        atlas = Image.new("RGBA", (128, 32), CLEAR)
        for tid in range(16):
            atlas.alpha_composite(fn(tid), ((tid % 8) * 16, (tid // 8) * 16))
        out = ts_dir / fname
        atlas.save(out)
        write_import(out)

    # 2. Generate all 68 unified 16x16 item icons
    import json
    items = json.loads((ROOT / "data/v4/items_v4.json").read_text(encoding="utf-8"))["items"]
    icon_dir = ROOT / "assets/v4_items"
    icon_dir.mkdir(parents=True, exist_ok=True)
    icons_rendered: list[tuple[str, Image.Image]] = []
    for it in items:
        iid = it["id"]
        ic = draw_item_icon(iid)
        out = icon_dir / f"{iid}.png"
        ic.save(out)
        write_import(out)
        it["icon"] = f"res://assets/v4_items/{iid}.png"
        icons_rendered.append((iid, ic))
    (ROOT / "data/v4/items_v4.json").write_text(json.dumps({"schema_version": 4, "items": items}, indent=2) + "\n", encoding="utf-8")

    # 3. Render unified visual art showcase (4x zoom)
    out_dir = Path("/working_dir/c_e6bde2eff8861db7/artifacts/file_generation/ttl=63d/output")
    out_dir.mkdir(parents=True, exist_ok=True)
    scale = 3
    cols = 12
    rows = (len(icons_rendered) + cols - 1) // cols
    W = max(128 * scale + 40, cols * (16 * scale + 8) + 40)
    H = 3 * (32 * scale + 34) + rows * (16 * scale + 8) + 96
    canvas = Image.new("RGBA", (W, H), (22, 18, 30, 255))
    dr = ImageDraw.Draw(canvas)
    dr.text((20, 12), "GNOL Legacy v4.1.0 — Unified Storybook 16-bit Pixel Art (Map Tilesets + 68 Item Icons)", fill=(250, 224, 132, 255))
    y = 38
    for title, fn in (
        ("Terrain Tileset (16x16 Ground)", "gnol_v4_terrain.png"),
        ("Walls Tileset (16x16 3/4 Walls, Ores, Doors & Mine Ladders)", "gnol_v4_walls.png"),
        ("Objects Tileset (16x16 Trees, Stations, Chest, Bed, Crops)", "gnol_v4_objects.png"),
    ):
        dr.text((20, y), title, fill=(204, 222, 242, 255))
        y += 16
        im = Image.open(ts_dir / fn).convert("RGBA")
        big = im.resize((im.width * scale, im.height * scale), Image.NEAREST)
        dr.rectangle([18, y - 2, 22 + big.width, y + big.height + 2], fill=(34, 28, 46, 255), outline=(92, 82, 118, 255))
        canvas.alpha_composite(big, (20, y))
        y += big.height + 18

    dr.text((20, y), f"Unified Item Icons ({len(icons_rendered)} bespoke 16x16 sprites, #1a1420 outline)", fill=(204, 222, 242, 255))
    y += 18
    for idx, (_iid, ic) in enumerate(icons_rendered):
        r, col_i = divmod(idx, cols)
        ix = 20 + col_i * (16 * scale + 8)
        iy = y + r * (16 * scale + 8)
        dr.rectangle([ix - 2, iy - 2, ix + 16 * scale + 2, iy + 16 * scale + 2], fill=(34, 28, 46, 255), outline=(72, 64, 96, 255))
        canvas.alpha_composite(ic.resize((16 * scale, 16 * scale), Image.NEAREST), (ix, iy))
    showcase = out_dir / "gnol_v4_1_unified_art_showcase.png"
    canvas.save(showcase)
    print(f"Generated 3 unified tilesets + {len(icons_rendered)} item icons -> {showcase}")


if __name__ == "__main__":
    main()

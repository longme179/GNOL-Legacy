#!/usr/bin/env python3
"""
GNOL Legacy v4.6.0 — Seamless Macro-Tile Painterly Dark-Fantasy Art Generator.
- Uses 32x32 toroidal macro-textures sliced into 2x2 (4 seamless 16x16 tiles indexed by
  (cell.x & 1) + (cell.y & 1) * 2) so adjacent tiles connect with ZERO grid seams!
- Uses color-matched painterly dark shading (no harsh black outlines) harmonized directly
  with Archive Golem, Ruin Beetle, and Conduit Wisp.
"""
import math
import pathlib
from PIL import Image, ImageDraw

ROOT = pathlib.Path(__file__).resolve().parent.parent
TILES_DIR = ROOT / "assets" / "tilesets"
SPRITES_DIR = ROOT / "assets" / "v4_sprites"
ITEMS_DIR = ROOT / "assets" / "v4_items"
TILES_DIR.mkdir(parents=True, exist_ok=True)
SPRITES_DIR.mkdir(parents=True, exist_ok=True)
ITEMS_DIR.mkdir(parents=True, exist_ok=True)


def _hash2(x: int, y: int, seed: int) -> float:
    n = (x * 374761393 + y * 668265263 + seed * 1442695041) & 0xFFFFFFFF
    n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
    return ((n ^ (n >> 16)) & 0xFFFF) / 65535.0


def _lerp(a: float, b: float, t: float) -> float:
    return a + (b - a) * t


def _lerp_rgb(c1, c2, t: float):
    t = max(0.0, min(1.0, t))
    return (
        int(c1[0] + (c2[0] - c1[0]) * t),
        int(c1[1] + (c2[1] - c1[1]) * t),
        int(c1[2] + (c2[2] - c1[2]) * t),
        255,
    )


def _toroidal_noise(x: int, y: int, period: int, freq: int, seed: int) -> float:
    fx = (x * freq) / float(period)
    fy = (y * freq) / float(period)
    x0 = int(math.floor(fx)) % freq
    y0 = int(math.floor(fy)) % freq
    x1 = (x0 + 1) % freq
    y1 = (y0 + 1) % freq
    tx = fx - math.floor(fx)
    ty = fy - math.floor(fy)
    tx = tx * tx * (3.0 - 2.0 * tx)
    ty = ty * ty * (3.0 - 2.0 * ty)
    return _lerp(
        _lerp(_hash2(x0, y0, seed), _hash2(x1, y0, seed), tx),
        _lerp(_hash2(x0, y1, seed), _hash2(x1, y1, seed), tx),
        ty,
    )


def _macro_fbm(x: int, y: int, period: int, seed: int) -> float:
    n1 = _toroidal_noise(x, y, period, 2, seed)
    n2 = _toroidal_noise(x, y, period, 4, seed + 31)
    n3 = _toroidal_noise(x, y, period, 8, seed + 97)
    n4 = _toroidal_noise(x, y, period, 16, seed + 193)
    return n1 * 0.44 + n2 * 0.30 + n3 * 0.18 + n4 * 0.08


def _smooth_palette(palette, v: float):
    """Smooth continuous color blend across palette stops (no harsh stepping)."""
    v = max(0.0, min(0.999, v))
    scaled = v * (len(palette) - 1)
    i = int(scaled)
    t = scaled - i
    return _lerp_rgb(palette[i], palette[min(i + 1, len(palette) - 1)], t)


def build_seamless_terrain() -> None:
    """
    128x128 atlas: For each tile_id 0..15, generates ONE seamless 32x32 toroidal macro-texture
    and slices it into 4 quadrants (variant = (cx & 1) + (cy & 1) * 2) stored at rows 0-1, 2-3, 4-5, 6-7.
    Result: 100% continuous seamless ground with ZERO tile edges!
    """
    img = Image.new("RGBA", (128, 128), (0, 0, 0, 0))
    px = img.load()

    palettes = {
        0: [(56, 72, 48), (66, 84, 54), (76, 97, 61), (88, 110, 68)],      # Mossy Guild Grass
        1: [(62, 79, 51), (74, 94, 58), (87, 108, 65), (99, 120, 72)],     # Meadow Grass
        2: [(78, 58, 45), (90, 68, 52), (102, 78, 59), (112, 87, 66)],     # Rich Earth Dirt
        3: [(72, 52, 39), (84, 61, 46), (94, 69, 52), (64, 46, 35)],       # Tilled Soil
        4: [(50, 36, 30), (60, 44, 36), (68, 51, 42), (44, 32, 27)],       # Watered Soil
        5: [(38, 76, 98), (46, 90, 114), (56, 104, 128), (68, 122, 144)],  # Shallow Water
        6: [(28, 54, 78), (34, 64, 90), (42, 76, 102), (50, 88, 114)],     # Deep Water
        7: [(138, 120, 90), (152, 134, 102), (164, 145, 112), (128, 111, 82)],  # Aqueduct Sand
        8: [(74, 76, 82), (84, 86, 92), (94, 96, 102), (66, 68, 74)],      # Weathered Flagstone
        9: [(96, 72, 50), (108, 82, 57), (120, 92, 64), (86, 64, 44)],     # Aged Wood Floor
        10: [(88, 66, 46), (102, 77, 54), (114, 88, 62), (78, 58, 40)],    # Timber Bridge
        11: [(98, 126, 146), (112, 142, 162), (126, 156, 176), (86, 114, 134)], # Frostglass Floor
        12: [(48, 43, 52), (58, 52, 62), (68, 61, 72), (42, 38, 46)],      # Basalt Ground
        13: [(136, 42, 24), (176, 64, 26), (212, 98, 34), (240, 148, 54)], # Caldera Lava
        14: [(54, 52, 60), (64, 62, 70), (74, 72, 80), (46, 45, 52)],      # Cavern Slate
        15: [(112, 50, 56), (128, 60, 64), (146, 72, 72), (170, 128, 70)], # Guild Woven Rug
    }

    for tid in range(16):
        pal = palettes[tid]
        seed = 2000 + tid * 131
        # Render 32x32 seamless macro-tile
        macro = Image.new("RGBA", (32, 32))
        mpx = macro.load()
        for y in range(32):
            for x in range(32):
                n = _macro_fbm(x, y, 32, seed)
                if tid in (0, 1):
                    col = _smooth_palette(pal, n)
                    # Subtle organic grass blades & rare tiny moss highlights (no noisy speckles)
                    if _hash2(x, y, seed + 17) > 0.965:
                        col = _lerp_rgb(col, (108, 130, 76), 0.55)
                    elif tid == 1 and _hash2(x, y, seed + 29) > 0.985:
                        col = (182, 162, 98, 255)
                elif tid in (3, 4):
                    furrow = 0.28 if (y % 4 == 0) else (0.76 if (y % 4 == 2) else 0.50)
                    col = _smooth_palette(pal, furrow * 0.6 + n * 0.4)
                elif tid in (5, 6):
                    wave = math.sin((y * 2.0 + x * 0.392) * 0.785) * 0.16
                    col = _smooth_palette(pal, n * 0.78 + 0.12 + wave)
                    if _hash2(x, y, seed + 41) > 0.975 and y % 4 == 1:
                        col = _lerp_rgb(col, (158, 202, 218), 0.42)
                elif tid == 8:
                    # Organic staggered weathered flagstones across 32x32
                    row = y // 8
                    mortar = (y % 8 == 0) or ((x + (row % 2) * 8) % 16 == 0)
                    col = _smooth_palette(pal, n * 0.85 + 0.08)
                    if mortar:
                        col = _lerp_rgb(col, (48, 50, 56), 0.35)
                elif tid == 9:
                    row = y // 4
                    seam = (y % 4 == 0) or ((x + row * 7) % 16 == 0)
                    col = _smooth_palette(pal, n * 0.8 + 0.1)
                    if seam:
                        col = _lerp_rgb(col, (56, 40, 28), 0.32)
                elif tid == 10:
                    seam = (x % 4 == 0)
                    col = _smooth_palette(pal, n * 0.78 + 0.12)
                    if seam:
                        col = _lerp_rgb(col, (48, 35, 25), 0.38)
                elif tid == 13:
                    magma = math.sin((x + y) * 0.392) * 0.18 + n * 0.82
                    col = _smooth_palette(pal, magma)
                elif tid == 15:
                    lx, ly = x % 16, y % 16
                    border = (lx == 1 or lx == 14 or ly == 1 or ly == 14)
                    col = (172, 130, 70, 255) if border else _smooth_palette(pal[:3], n)
                else:
                    col = _smooth_palette(pal, n)
                mpx[x, y] = col

        # Slice 32x32 macro-tile into 4 quadrants: qx in (0,1), qy in (0,1) -> variant = qx + qy*2
        for qy in range(2):
            for qx in range(2):
                variant = qx + qy * 2
                ox = (tid % 8) * 16
                oy = (tid // 8 + variant * 2) * 16
                for py in range(16):
                    for px0 in range(16):
                        px[ox + px0, oy + py] = mpx[qx * 16 + px0, qy * 16 + py]

    img.save(TILES_DIR / "gnol_v4_terrain.png")


def _draw_wall_macro(px, tid: int, top_pal, face_pal, seed: int, ore_cols=None, moss=False, bricks=False) -> None:
    """Generates a 32x16 horizontally seamless wall strip split into 2 variants (left/right)."""
    macro = Image.new("RGBA", (32, 16))
    mpx = macro.load()
    for y in range(16):
        for x in range(32):
            n = _macro_fbm(x, y, 32, seed)
            if y < 6:
                col = _smooth_palette(top_pal, n * 0.82 + (0.14 if y <= 1 else 0.0))
                if moss and y < 5 and n > 0.52:
                    col = _lerp_rgb(col, (82, 108, 62), 0.72)
                if y == 5:
                    col = _lerp_rgb(col, (26, 22, 26), 0.30)
            else:
                depth_t = (y - 6) / 10.0
                col = _smooth_palette(face_pal, n * 0.72 + (1.0 - depth_t) * 0.28)
                if bricks:
                    row = (y - 6) // 4
                    if (y - 6) % 4 == 0 or (x + row * 5) % 10 == 0:
                        col = _lerp_rgb(col, (32, 26, 28), 0.38)
                elif y in (9, 10) and n < 0.34:
                    col = _lerp_rgb(col, (30, 26, 32), 0.32)  # Natural rock fissure
                if y >= 14:
                    col = _lerp_rgb(col, (24, 20, 26), 0.36)
            mpx[x, y] = col

    if ore_cols:
        dark_o, mid_o, hi_o = ore_cols
        clusters = [(4, 4), (11, 9), (6, 12), (20, 5), (27, 10), (22, 12)]
        for cx, cy in clusters:
            for dy in range(-1, 2):
                for dx in range(-1, 2):
                    tx, ty = (cx + dx) % 32, cy + dy
                    if 1 <= ty <= 14:
                        if dx == -1 and dy == -1:
                            mpx[tx, ty] = hi_o + (255,)
                        elif abs(dx) + abs(dy) <= 1:
                            mpx[tx, ty] = mid_o + (255,)
                        elif dx == 1 and dy == 1:
                            mpx[tx, ty] = dark_o + (255,)

    for v in range(2):
        ox = (tid % 8) * 16
        oy = (tid // 8 + v * 2) * 16
        for py in range(16):
            for px0 in range(16):
                px[ox + px0, oy + py] = mpx[v * 16 + px0, py]


def build_painterly_walls() -> None:
    img = Image.new("RGBA", (128, 64), (0, 0, 0, 0))
    px = img.load()
    draw = ImageDraw.Draw(img)

    stone_top = [(94, 92, 96), (108, 105, 108), (120, 116, 118)]
    stone_face = [(62, 61, 66), (72, 70, 76), (82, 80, 86)]

    _draw_wall_macro(px, 0, [(114, 86, 62), (128, 98, 72), (140, 110, 80)], [(78, 56, 42), (90, 66, 49), (100, 74, 56)], 3001)
    _draw_wall_macro(px, 1, stone_top, stone_face, 3002, moss=True)
    _draw_wall_macro(px, 2, [(128, 94, 62), (142, 106, 70), (154, 116, 78)], [(88, 62, 42), (100, 72, 48), (112, 82, 56)], 3003, bricks=True)
    _draw_wall_macro(px, 3, [(114, 92, 82), (128, 104, 92), (140, 114, 100)], [(78, 60, 54), (90, 70, 64), (100, 80, 72)], 3004, bricks=True, moss=True)
    _draw_wall_macro(px, 4, stone_top, stone_face, 3005, ore_cols=((128, 64, 34), (192, 112, 58), (242, 174, 104)))
    _draw_wall_macro(px, 5, stone_top, stone_face, 3006, ore_cols=((96, 104, 118), (154, 166, 182), (218, 228, 238)))
    _draw_wall_macro(px, 6, stone_top, stone_face, 3007, ore_cols=((142, 102, 28), (218, 172, 54), (255, 232, 134)))
    _draw_wall_macro(px, 7, [(114, 148, 168), (132, 168, 188), (150, 188, 206)], [(68, 98, 122), (82, 114, 138), (96, 132, 156)], 3008, ore_cols=((72, 148, 186), (128, 212, 238), (218, 250, 255)))
    _draw_wall_macro(px, 8, [(72, 56, 66), (84, 66, 76), (96, 76, 86)], [(46, 36, 44), (56, 44, 54), (66, 52, 62)], 3009, ore_cols=((156, 42, 24), (228, 92, 34), (255, 192, 86)))
    _draw_wall_macro(px, 9, [(60, 48, 74), (72, 58, 88), (84, 68, 102)], [(36, 28, 48), (46, 36, 60), (56, 44, 72)], 3010, ore_cols=((88, 56, 132), (134, 92, 184), (196, 162, 238)))

    soft_wood = (62, 44, 30, 255)
    for v in range(2):
        for tid in range(10, 16):
            ox = (tid % 8) * 16
            oy = (tid // 8 + v * 2) * 16
            if tid == 10:
                draw.rectangle([ox + 2, oy + 1, ox + 13, oy + 14], fill=(116, 82, 52, 255), outline=soft_wood)
                draw.rectangle([ox + 4, oy + 3, ox + 11, oy + 12], fill=(134, 96, 62, 255), outline=(84, 58, 38, 255))
                draw.rectangle([ox + 10, oy + 7, ox + 11, oy + 8], fill=(232, 194, 86, 255))
            elif tid == 11:
                draw.rectangle([ox + 2, oy + 1, ox + 4, oy + 14], fill=(116, 82, 52, 255), outline=soft_wood)
            elif tid == 12:
                draw.rectangle([ox + 2, oy + 3, ox + 5, oy + 14], fill=(124, 88, 56, 255), outline=soft_wood)
                draw.rectangle([ox + 10, oy + 3, ox + 13, oy + 14], fill=(124, 88, 56, 255), outline=soft_wood)
                draw.rectangle([ox + 1, oy + 6, ox + 14, oy + 8], fill=(144, 106, 68, 255), outline=soft_wood)
                draw.rectangle([ox + 1, oy + 11, ox + 14, oy + 12], fill=(108, 76, 48, 255))
            elif tid == 13:
                draw.rectangle([ox + 7, oy + 7, ox + 8, oy + 14], fill=(118, 82, 48, 255), outline=soft_wood)
                draw.ellipse([ox + 5, oy + 2, ox + 10, oy + 8], fill=(238, 126, 38, 255))
                draw.ellipse([ox + 6, oy + 3, ox + 9, oy + 7], fill=(255, 224, 118, 255))
            elif tid == 14:
                draw.rectangle([ox + 2, oy + 1, ox + 13, oy + 14], fill=(28, 24, 32, 255), outline=(74, 70, 80, 255))
                draw.rectangle([ox + 4, oy + 2, ox + 5, oy + 13], fill=(142, 104, 66, 255))
                draw.rectangle([ox + 10, oy + 2, ox + 11, oy + 13], fill=(142, 104, 66, 255))
                for ry in (4, 8, 11):
                    draw.rectangle([ox + 5, oy + ry, ox + 10, oy + ry + 1], fill=(172, 132, 86, 255))
            elif tid == 15:
                draw.rectangle([ox + 2, oy + 1, ox + 13, oy + 14], fill=(168, 144, 96, 255), outline=(88, 72, 52, 255))
                draw.rectangle([ox + 4, oy + 2, ox + 5, oy + 13], fill=(118, 82, 48, 255))
                draw.rectangle([ox + 10, oy + 2, ox + 11, oy + 13], fill=(118, 82, 48, 255))
                for ry in (4, 8, 11):
                    draw.rectangle([ox + 5, oy + ry, ox + 10, oy + ry + 1], fill=(234, 206, 136, 255))

    img.save(TILES_DIR / "gnol_v4_walls.png")


def build_painterly_objects() -> None:
    """128x32 painterly objects atlas with soft color-matched shadows (no harsh black outlines)."""
    img = Image.new("RGBA", (128, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)

    w_out = (60, 42, 30, 255)
    s_out = (48, 46, 54, 255)
    g_out = (36, 54, 34, 255)

    # 0: Oak Tree (organic multi-cluster canopy)
    d.ellipse([2, 11, 14, 15], fill=(24, 28, 24, 95))
    d.rectangle([6, 9, 9, 14], fill=(92, 64, 44, 255), outline=w_out)
    d.ellipse([1, 2, 14, 11], fill=(50, 76, 46, 255), outline=g_out)
    d.ellipse([2, 1, 12, 9], fill=(68, 98, 56, 255))
    d.ellipse([4, 2, 11, 7], fill=(88, 122, 68, 255))
    d.ellipse([6, 2, 10, 5], fill=(108, 142, 82, 255))

    # 1: Frost Pine
    ox = 16
    d.ellipse([ox + 2, 11, ox + 14, 15], fill=(22, 26, 36, 95))
    d.rectangle([ox + 6, 10, ox + 9, 14], fill=(78, 58, 48, 255), outline=w_out)
    d.polygon([(ox + 8, 1), (ox + 1, 11), (ox + 15, 11)], fill=(64, 102, 126, 255), outline=(42, 64, 82, 255))
    d.polygon([(ox + 8, 2), (ox + 3, 8), (ox + 13, 8)], fill=(112, 158, 182, 255))
    d.polygon([(ox + 8, 2), (ox + 6, 5), (ox + 10, 5)], fill=(178, 214, 232, 255))

    # 2: Workbench
    ox = 32
    d.ellipse([ox + 2, 12, ox + 14, 15], fill=(22, 18, 24, 95))
    d.rectangle([ox + 2, 4, ox + 13, 9], fill=(138, 98, 62, 255), outline=w_out)
    d.rectangle([ox + 3, 5, ox + 12, 7], fill=(166, 122, 78, 255))
    d.rectangle([ox + 3, 9, ox + 5, 14], fill=(98, 68, 42, 255), outline=w_out)
    d.rectangle([ox + 10, 9, ox + 12, 14], fill=(98, 68, 42, 255), outline=w_out)

    # 3: Stone Furnace
    ox = 48
    d.ellipse([ox + 2, 12, ox + 14, 15], fill=(22, 18, 24, 95))
    d.rectangle([ox + 2, 2, ox + 13, 14], fill=(90, 88, 96, 255), outline=s_out)
    d.rectangle([ox + 3, 3, ox + 12, 5], fill=(118, 114, 122, 255))
    d.rectangle([ox + 5, 8, ox + 10, 13], fill=(214, 86, 32, 255), outline=(88, 36, 22, 255))
    d.rectangle([ox + 6, 9, ox + 9, 12], fill=(255, 198, 78, 255))

    # 4: Iron Anvil
    ox = 64
    d.ellipse([ox + 3, 12, ox + 13, 15], fill=(22, 18, 24, 95))
    d.rectangle([ox + 2, 5, ox + 13, 9], fill=(124, 132, 144, 255), outline=s_out)
    d.rectangle([ox + 3, 5, ox + 12, 6], fill=(172, 182, 194, 255))
    d.rectangle([ox + 5, 9, ox + 10, 14], fill=(80, 86, 96, 255), outline=s_out)

    # 5: Alchemist Cauldron
    ox = 80
    d.ellipse([ox + 2, 5, ox + 13, 14], fill=(56, 52, 66, 255), outline=s_out)
    d.ellipse([ox + 4, 4, ox + 11, 8], fill=(92, 194, 158, 255))
    d.point((ox + 6, 3), fill=(168, 242, 208, 255))
    d.point((ox + 9, 2), fill=(168, 242, 208, 255))

    # 6: Wooden Chest
    ox = 96
    d.ellipse([ox + 2, 12, ox + 14, 15], fill=(22, 18, 24, 95))
    d.rectangle([ox + 2, 4, ox + 13, 14], fill=(134, 94, 56, 255), outline=w_out)
    d.rectangle([ox + 3, 5, ox + 12, 8], fill=(162, 116, 70, 255))
    d.rectangle([ox + 2, 8, ox + 13, 9], fill=(78, 76, 84, 255))
    d.rectangle([ox + 7, 7, ox + 8, 10], fill=(232, 190, 82, 255))

    # 7: Guild Bed
    ox = 112
    d.rectangle([ox + 2, 2, ox + 13, 14], fill=(154, 66, 66, 255), outline=(82, 38, 38, 255))
    d.rectangle([ox + 3, 3, ox + 12, 6], fill=(234, 222, 200, 255))
    d.rectangle([ox + 3, 7, ox + 12, 12], fill=(178, 82, 76, 255))

    # Row 2 (y=16..31)
    d.rectangle([7, 23, 8, 30], fill=(114, 78, 46, 255), outline=w_out)
    d.ellipse([5, 18, 10, 24], fill=(238, 124, 36, 255))
    d.ellipse([6, 19, 9, 23], fill=(255, 226, 124, 255))

    ox = 16
    d.rectangle([ox + 7, 23, ox + 8, 30], fill=(80, 84, 94, 255), outline=s_out)
    d.rectangle([ox + 5, 18, ox + 10, 24], fill=(252, 214, 118, 255), outline=(128, 92, 46, 255))

    ox = 32
    d.rectangle([ox + 2, 20, ox + 13, 30], fill=(82, 76, 94, 255), outline=s_out)
    d.polygon([(ox + 8, 17), (ox + 5, 22), (ox + 8, 26), (ox + 11, 22)], fill=(176, 122, 232, 255), outline=(86, 54, 122, 255))

    ox = 48
    d.ellipse([ox + 3, 22, ox + 12, 30], fill=(60, 96, 54, 255), outline=g_out)
    d.ellipse([ox + 5, 23, ox + 10, 27], fill=(88, 130, 72, 255))
    d.point((ox + 6, 24), fill=(240, 194, 96, 255))
    d.point((ox + 9, 25), fill=(220, 116, 128, 255))

    for stage, ox in [(0, 64), (1, 80), (2, 96)]:
        d.ellipse([ox + 5, 27, ox + 10, 30], fill=(56, 44, 34, 110))
        if stage == 0:
            d.line([(ox + 8, 29), (ox + 8, 25)], fill=(86, 132, 68, 255))
            d.point((ox + 7, 25), fill=(118, 166, 88, 255))
        elif stage == 1:
            d.ellipse([ox + 4, 22, ox + 11, 29], fill=(70, 112, 58, 255), outline=g_out)
            d.ellipse([ox + 6, 23, ox + 9, 26], fill=(104, 150, 78, 255))
        else:
            d.ellipse([ox + 3, 21, ox + 12, 29], fill=(68, 112, 56, 255), outline=g_out)
            d.ellipse([ox + 5, 18, ox + 10, 24], fill=(242, 196, 76, 255), outline=(146, 108, 36, 255))

    # 15: Powered Automaton Drill (warm weathered bronze + steel auger + cyan core)
    ox = 112
    d.ellipse([ox + 2, 27, ox + 14, 30], fill=(22, 18, 24, 110))
    d.rectangle([ox + 3, 19, ox + 12, 27], fill=(152, 104, 58, 255), outline=(82, 54, 32, 255))
    d.rectangle([ox + 4, 20, ox + 11, 22], fill=(204, 154, 92, 255))
    d.polygon([(ox + 5, 27), (ox + 10, 27), (ox + 8, 30)], fill=(178, 190, 204, 255), outline=s_out)
    d.rectangle([ox + 6, 23, ox + 9, 25], fill=(92, 224, 242, 255))

    img.save(TILES_DIR / "gnol_v4_objects.png")


def _draw_hero_frame(img: Image.Image, fx: int, fy: int, facing: int, col_idx: int) -> None:
    """Painterly 64x64 Archivist-Explorer using soft color-matched shading (no black outlines)."""
    d = ImageDraw.Draw(img)
    cx = fx + 32
    bob = -2 if col_idx in (1, 3) else (-1 if col_idx == 2 else 0)
    stride = 3 if col_idx == 1 else (-3 if col_idx == 3 else 0)
    cy = fy + 38 + bob

    # Soft shadow
    d.ellipse([cx - 12, fy + 51, cx + 12, fy + 58], fill=(22, 18, 24, 105))

    # Painterly bronze / moss-cloak / warm-leather palette (color-matched outlines!)
    c_out = (34, 44, 48, 255)
    c_dk = (48, 64, 68, 255)
    c_md = (68, 90, 92, 255)
    c_hi = (98, 124, 120, 255)
    t_out = (52, 38, 30, 255)
    t_dk = (74, 54, 42, 255)
    t_md = (108, 80, 60, 255)
    t_hi = (138, 104, 76, 255)
    b_out = (84, 56, 32, 255)
    b_md = (168, 120, 64, 255)
    b_hi = (224, 182, 114, 255)
    s_md = (218, 174, 140, 255)
    s_dk = (172, 126, 98, 255)

    # Flowing cloak with shaded folds
    d.polygon([(cx - 11, cy - 10), (cx + 11, cy - 10), (cx + 15, cy + 12), (cx - 15, cy + 12)], fill=c_dk, outline=c_out)
    d.polygon([(cx - 9, cy - 8), (cx + 9, cy - 8), (cx + 12, cy + 10), (cx - 12, cy + 10)], fill=c_md)
    d.line([(cx - 7, cy - 6), (cx - 10, cy + 10)], fill=c_hi, width=2)
    d.line([(cx + 7, cy - 6), (cx + 10, cy + 10)], fill=c_dk, width=2)

    # Boots
    lx = cx - 5 + (stride if facing in (1, 2) else 0)
    ly = cy + 11 + (stride // 2 if facing in (0, 3) else 0)
    rx = cx + 5 - (stride if facing in (1, 2) else 0)
    ry = cy + 11 - (stride // 2 if facing in (0, 3) else 0)
    d.rounded_rectangle([lx - 4, ly - 2, lx + 3, ly + 6], radius=2, fill=t_dk, outline=t_out)
    d.rounded_rectangle([rx - 3, ry - 2, rx + 4, ry + 6], radius=2, fill=t_dk, outline=t_out)
    d.point((lx - 2, ly), fill=t_hi); d.point((rx, ry), fill=t_hi)

    # Shaded leather tunic + cross-strap + bronze buckle
    d.rounded_rectangle([cx - 9, cy - 9, cx + 9, cy + 9], radius=4, fill=t_md, outline=t_out)
    d.rectangle([cx - 7, cy - 7, cx + 5, cy], fill=t_hi)
    d.line([(cx - 8, cy - 7), (cx + 7, cy + 4)], fill=t_dk, width=2)
    d.rectangle([cx - 8, cy + 2, cx + 8, cy + 5], fill=t_dk)
    d.rectangle([cx - 2, cy + 2, cx + 2, cy + 5], fill=b_md, outline=b_out)
    d.point((cx - 1, cy + 3), fill=b_hi)

    # Warm glowing hip lantern
    lan_x = cx + 8 if facing != 1 else cx - 9
    d.ellipse([lan_x - 4, cy + 1, lan_x + 4, cy + 9], fill=(255, 198, 92, 75))
    d.rectangle([lan_x - 2, cy + 3, lan_x + 2, cy + 7], fill=(255, 224, 132, 255), outline=b_out)

    # Bronze pauldrons + draped mantle scarf
    d.ellipse([cx - 13, cy - 11, cx - 5, cy - 3], fill=b_md, outline=b_out)
    d.ellipse([cx - 11, cy - 10, cx - 7, cy - 6], fill=b_hi)
    d.ellipse([cx + 5, cy - 11, cx + 13, cy - 3], fill=b_md, outline=b_out)
    d.ellipse([cx + 7, cy - 10, cx + 11, cy - 6], fill=b_hi)
    d.rounded_rectangle([cx - 9, cy - 11, cx + 9, cy - 5], radius=3, fill=c_hi, outline=c_out)

    # Hooded head (painterly shading)
    hy = cy - 18
    d.ellipse([cx - 10, hy - 10, cx + 10, hy + 9], fill=c_md, outline=c_out)
    d.arc([cx - 9, hy - 9, cx + 9, hy + 7], 200, 340, fill=c_hi, width=2)
    d.polygon([(cx - 5, hy - 9), (cx, hy - 15), (cx + 5, hy - 9)], fill=c_md, outline=c_out)
    d.line([(cx - 1, hy - 13), (cx + 2, hy - 9)], fill=c_hi)

    if facing == 0:
        d.ellipse([cx - 6, hy - 4, cx + 6, hy + 6], fill=s_md, outline=s_dk)
        d.rectangle([cx - 4, hy - 1, cx - 2, hy + 1], fill=(42, 34, 38, 255))
        d.rectangle([cx + 2, hy - 1, cx + 4, hy + 1], fill=(42, 34, 38, 255))
        d.point((cx - 3, hy - 1), fill=(246, 242, 234, 255))
        d.point((cx + 3, hy - 1), fill=(246, 242, 234, 255))
    elif facing == 1:
        d.ellipse([cx - 7, hy - 4, cx + 2, hy + 6], fill=s_md, outline=s_dk)
        d.rectangle([cx - 5, hy - 1, cx - 3, hy + 1], fill=(42, 34, 38, 255))
    elif facing == 2:
        d.ellipse([cx - 2, hy - 4, cx + 7, hy + 6], fill=s_md, outline=s_dk)
        d.rectangle([cx + 3, hy - 1, cx + 5, hy + 1], fill=(42, 34, 38, 255))
    else:
        d.rounded_rectangle([cx - 10, cy - 9, cx + 10, cy + 10], radius=4, fill=c_md, outline=c_out)
        d.line([(cx - 6, cy - 6), (cx - 4, cy + 8)], fill=c_dk, width=2)
        d.line([(cx + 6, cy - 6), (cx + 4, cy + 8)], fill=c_hi, width=2)
        d.line([(cx - 8, cy + 8), (cx + 8, cy + 8)], fill=b_md, width=2)

    if col_idx == 2:
        sx = cx + (13 if facing != 1 else -13)
        d.arc([sx - 8, cy - 10, sx + 8, cy + 10], 290 if facing != 1 else 110, 70 if facing != 1 else 250, fill=b_hi, width=3)


def build_painterly_hero() -> None:
    img = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
    for facing in range(4):
        for col in range(4):
            _draw_hero_frame(img, col * 64, facing * 64, facing, col)
    img.save(SPRITES_DIR / "v4_player_hero.png")


def build_new_item_icons() -> None:
    out_c = (42, 34, 36, 255)
    specs = {
        "mat_scrap_parts": ("gear", (158, 148, 134), (218, 198, 156)),
        "place_powered_drill": ("drill", (166, 114, 62), (96, 224, 242)),
        "off_dash_feather": ("feather", (112, 204, 228), (222, 248, 255)),
        "off_aegis_shield": ("shield", (134, 142, 158), (228, 184, 92)),
        "off_flare_lantern": ("lantern", (156, 108, 60), (255, 222, 116)),
    }
    for name, (kind, c1, c2) in specs.items():
        im = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
        d = ImageDraw.Draw(im)
        if kind == "gear":
            d.ellipse([3, 3, 12, 12], fill=c1 + (255,), outline=out_c)
            d.ellipse([6, 6, 9, 9], fill=(28, 22, 26, 255))
            for px0, py0 in [(7, 1), (7, 13), (1, 7), (13, 7)]:
                d.rectangle([px0, py0, px0 + 1, py0 + 1], fill=c2 + (255,), outline=out_c)
        elif kind == "drill":
            d.rectangle([3, 2, 12, 9], fill=c1 + (255,), outline=out_c)
            d.polygon([(4, 9), (11, 9), (8, 14)], fill=(186, 198, 212, 255), outline=out_c)
            d.rectangle([6, 4, 9, 7], fill=c2 + (255,))
        elif kind == "feather":
            d.polygon([(3, 12), (6, 4), (13, 2), (10, 9)], fill=c1 + (255,), outline=out_c)
            d.line([(4, 11), (12, 3)], fill=c2 + (255,))
        elif kind == "shield":
            d.polygon([(3, 2), (12, 2), (12, 9), (8, 14), (3, 9)], fill=c1 + (255,), outline=out_c)
            d.polygon([(5, 4), (10, 4), (10, 8), (8, 11), (5, 8)], fill=c2 + (255,))
        elif kind == "lantern":
            d.rectangle([5, 2, 10, 4], fill=c1 + (255,), outline=out_c)
            d.rectangle([4, 4, 11, 13], fill=c2 + (255,), outline=out_c)
            d.rectangle([6, 6, 9, 10], fill=(255, 248, 206, 255))
        im.save(ITEMS_DIR / f"{name}.png")


if __name__ == "__main__":
    build_seamless_terrain()
    build_painterly_walls()
    build_painterly_objects()
    build_painterly_hero()
    build_new_item_icons()
    print("Generated seamless 32x32 macro-tile terrain, walls, objects, painterly hero & 5 icons.")

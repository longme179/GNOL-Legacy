#!/usr/bin/env python3
"""
GNOL Legacy v4.7.0 — Painterly Dark-Fantasy Art Overhaul Wave 2.
- High-detail 32x32 seamless toroidal terrain (rich grass blades, leaf litter, weathered stone cracks, wavelets).
- Auto-connected vertical + horizontal walls (v=0 South-Exposed 3D Face, v=1 South-Connected Seamless Top/Roof).
- 16-bitmask Water Shoreline & Bank atlas (gnol_v4_shores.png) with sandy/muddy banks & soft foam lips.
- Detailed 1x1 choppable Tree Stumps in objects atlas + Tall 48x80 Painterly Oak & Frost Pine Canopies.
- High-detail Painterly Hero (v4_player_hero.png) matching Mortar Sentinel & Lyra micro-shading.
- New v4.7 sprites: Tombstone, 2x2 Bulk Ore Boulder, 4-Dir Conveyor, Core Conduit.
- Redesigned painterly Tool & Weapon icons (18 upgraded + 5 new v4.7 icons).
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


def _lerp_rgb(c1, c2, t: float, alpha: int = 255):
    t = max(0.0, min(1.0, t))
    return (
        int(c1[0] + (c2[0] - c1[0]) * t),
        int(c1[1] + (c2[1] - c1[1]) * t),
        int(c1[2] + (c2[2] - c1[2]) * t),
        alpha,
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
    return n1 * 0.42 + n2 * 0.30 + n3 * 0.18 + n4 * 0.10


def _smooth_palette(palette, v: float):
    v = max(0.0, min(0.999, v))
    scaled = v * (len(palette) - 1)
    i = int(scaled)
    return _lerp_rgb(palette[i], palette[min(i + 1, len(palette) - 1)], scaled - i)


def build_seamless_terrain() -> None:
    """128x128 seamless 32x32 toroidal macro-terrain with painterly grass tufts, pebbles, stone fissures & water ripples."""
    img = Image.new("RGBA", (128, 128), (0, 0, 0, 0))
    px = img.load()

    palettes = {
        0: [(48, 66, 42), (58, 80, 49), (72, 95, 56), (86, 110, 64)],      # Mossy Guild Grass
        1: [(56, 74, 46), (68, 90, 54), (82, 106, 62), (98, 120, 70)],     # Meadow Grass
        2: [(72, 52, 40), (86, 63, 48), (100, 75, 56), (114, 86, 65)],     # Rich Earth Dirt
        3: [(66, 47, 36), (80, 58, 43), (92, 67, 50), (58, 41, 31)],       # Tilled Soil
        4: [(44, 32, 26), (54, 40, 32), (64, 48, 39), (38, 28, 23)],       # Watered Soil
        5: [(32, 74, 98), (42, 90, 116), (54, 108, 134), (72, 132, 154)],  # Shallow Water
        6: [(22, 48, 74), (30, 60, 88), (38, 74, 104), (48, 88, 118)],     # Deep Water
        7: [(136, 116, 86), (154, 134, 100), (168, 148, 112), (124, 105, 78)],  # Aqueduct Sand
        8: [(68, 70, 76), (80, 82, 88), (94, 95, 100), (60, 62, 68)],      # Weathered Flagstone
        9: [(92, 68, 46), (106, 79, 54), (122, 92, 63), (80, 58, 39)],     # Aged Wood Floor
        10: [(84, 62, 42), (98, 74, 51), (114, 86, 60), (74, 54, 36)],     # Timber Bridge
        11: [(92, 122, 144), (108, 140, 162), (126, 158, 180), (80, 108, 130)], # Frostglass Floor
        12: [(44, 40, 48), (54, 49, 58), (66, 60, 70), (38, 34, 42)],      # Basalt Ground
        13: [(132, 38, 22), (178, 62, 24), (218, 98, 34), (246, 156, 58)], # Caldera Lava
        14: [(48, 47, 54), (58, 57, 65), (70, 69, 78), (40, 39, 46)],      # Cavern Slate
        15: [(108, 46, 52), (126, 56, 60), (146, 68, 68), (176, 132, 72)], # Guild Woven Rug
    }

    for tid in range(16):
        pal = palettes[tid]
        seed = 4000 + tid * 137
        macro = Image.new("RGBA", (32, 32))
        mpx = macro.load()
        for y in range(32):
            for x in range(32):
                n = _macro_fbm(x, y, 32, seed)
                if tid in (0, 1):
                    # Rich dappled moss & soil undertones
                    col = _smooth_palette(pal, n)
                    if n < 0.28:
                        col = _lerp_rgb(col, (54, 50, 38), 0.35)
                elif tid in (3, 4):
                    furrow = 0.24 if (y % 4 == 0) else (0.78 if (y % 4 == 2) else 0.50)
                    col = _smooth_palette(pal, furrow * 0.62 + n * 0.38)
                elif tid in (5, 6):
                    wave = math.sin((y * 1.8 + math.sin(x * 0.392) * 1.4) * 0.785) * 0.16
                    col = _smooth_palette(pal, n * 0.76 + 0.14 + wave)
                elif tid == 8:
                    row = y // 8
                    sx = (x + (row % 2) * 8) % 16
                    sy = y % 8
                    mortar = (sy == 0) or (sx == 0)
                    bevel = (sy == 1) or (sx == 1)
                    col = _smooth_palette(pal, n * 0.80 + (0.14 if bevel else 0.04))
                    if mortar:
                        col = _lerp_rgb(col, (38, 42, 44), 0.55)
                        if n > 0.56:
                            col = _lerp_rgb(col, (66, 88, 52), 0.45)  # Moss in cracks
                elif tid == 9:
                    row = y // 4
                    sx = (x + row * 7) % 16
                    sy = y % 4
                    col = _smooth_palette(pal, n * 0.75 + (0.14 if sy == 1 else 0.06))
                    if sy == 0 or sx == 0:
                        col = _lerp_rgb(col, (46, 32, 22), 0.48)
                elif tid == 10:
                    col = _smooth_palette(pal, n * 0.76 + (0.14 if (x % 4 == 1) else 0.06))
                    if x % 4 == 0:
                        col = _lerp_rgb(col, (42, 30, 20), 0.48)
                elif tid == 13:
                    magma = math.sin((x + y) * 0.392) * 0.18 + n * 0.82
                    col = _smooth_palette(pal, magma)
                elif tid == 14:
                    # Weathered cavern slate with diagonal strata fractures
                    crack = abs(((x + y * 2) % 16) - 8) == 0 and n < 0.48
                    col = _smooth_palette(pal, n * 0.86 + 0.06)
                    if crack:
                        col = _lerp_rgb(col, (28, 26, 34), 0.45)
                elif tid == 15:
                    lx, ly = x % 16, y % 16
                    border = (lx == 1 or lx == 14 or ly == 1 or ly == 14)
                    col = (182, 138, 74, 255) if border else _smooth_palette(pal[:3], n)
                else:
                    col = _smooth_palette(pal, n)
                mpx[x, y] = col

        # Organic multi-pixel painterly details (grass blades, fallen leaves, water glints, pebbles)
        if tid in (0, 1):
            tufts = [(4, 5), (14, 3), (23, 8), (8, 15), (27, 14), (3, 24), (17, 22), (26, 28), (11, 29)]
            for tx, ty in tufts:
                base_c = mpx[tx % 32, ty % 32]
                dk = _lerp_rgb(base_c, (32, 46, 28), 0.55)
                hi = _lerp_rgb(base_c, (116, 140, 78), 0.62)
                mpx[tx % 32, ty % 32] = dk
                mpx[(tx - 1) % 32, (ty - 1) % 32] = hi
                mpx[(tx + 1) % 32, (ty - 1) % 32] = hi
                mpx[tx % 32, (ty - 2) % 32] = _lerp_rgb(hi, (136, 158, 92), 0.45)
            # Subtle warm fallen leaf / wildflower accents
            if tid == 1:
                for fx, fy, fc in [(6, 11, (194, 170, 96)), (21, 19, (186, 132, 92)), (13, 26, (206, 188, 122))]:
                    mpx[fx, fy] = fc + (255,)
                    mpx[(fx + 1) % 32, fy] = _lerp_rgb(fc, (110, 92, 54), 0.45)
            else:
                for px0, py0 in [(19, 6), (10, 21)]:
                    mpx[px0, py0] = (92, 94, 86, 255)
                    mpx[(px0 + 1) % 32, py0] = (64, 66, 62, 255)
        elif tid in (5, 6):
            # Curved painterly wave sparkles
            glints = [(4, 5), (18, 9), (9, 19), (24, 25)]
            for gx, gy in glints:
                c_hi = (164, 214, 228, 255) if tid == 5 else (112, 162, 188, 255)
                for dx in range(3):
                    mpx[(gx + dx) % 32, gy % 32] = _lerp_rgb(mpx[(gx + dx) % 32, gy % 32], c_hi, 0.55 if dx == 1 else 0.30)

        for qy in range(2):
            for qx in range(2):
                variant = qx + qy * 2
                ox = (tid % 8) * 16
                oy = (tid // 8 + variant * 2) * 16
                for py in range(16):
                    for px0 in range(16):
                        px[ox + px0, oy + py] = mpx[qx * 16 + px0, qy * 16 + py]

    img.save(TILES_DIR / "gnol_v4_terrain.png")


def build_water_shores() -> None:
    """
    128x32 atlas (16 tiles in 8x2 grid): Bitmask N=1, E=2, S=4, W=8.
    Each bit=1 means that cardinal neighbor is LAND (non-water), so we render an organic
    warm sandy/mossy sloped bank + soft pale-aqua water foam lip along that border!
    """
    img = Image.new("RGBA", (128, 32), (0, 0, 0, 0))
    px = img.load()

    bank_outer = (118, 102, 74)
    bank_inner = (144, 126, 92)
    wet_mud = (74, 68, 56)
    foam_c = (176, 222, 232)

    for mask in range(16):
        ox = (mask % 8) * 16
        oy = (mask // 8) * 16
        has_n = bool(mask & 1)
        has_e = bool(mask & 2)
        has_s = bool(mask & 4)
        has_w = bool(mask & 8)
        if mask == 0:
            continue
        for y in range(16):
            for x in range(16):
                # Distance to nearest land edge with subtle organic wobble
                wob = int(round((_hash2(x, y, 7100 + mask * 17) - 0.5) * 1.4))
                dists = []
                if has_n: dists.append(y + wob)
                if has_s: dists.append((15 - y) + wob)
                if has_w: dists.append(x + wob)
                if has_e: dists.append((15 - x) + wob)
                d_edge = min(dists)
                if d_edge <= 0:
                    px[ox + x, oy + y] = _lerp_rgb(bank_outer, bank_inner, _hash2(x, y, 7200), 235)
                elif d_edge == 1:
                    px[ox + x, oy + y] = _lerp_rgb(bank_inner, wet_mud, 0.35 + _hash2(x, y, 7210) * 0.3, 215)
                elif d_edge == 2:
                    px[ox + x, oy + y] = _lerp_rgb(wet_mud, (46, 86, 106), 0.45, 165)
                elif d_edge == 3:
                    # Delicate broken foam lip
                    if _hash2(x, y, 7220) > 0.36:
                        px[ox + x, oy + y] = (foam_c[0], foam_c[1], foam_c[2], 120)
                elif d_edge == 4 and _hash2(x, y, 7230) > 0.72:
                    px[ox + x, oy + y] = (foam_c[0], foam_c[1], foam_c[2], 65)

    img.save(TILES_DIR / "gnol_v4_shores.png")


def _draw_wall_pair(px, tid: int, top_pal, face_pal, seed: int, ore_cols=None, moss=False, bricks=False, stone_detail=False) -> None:
    """
    v=0 (rows 0-1): South-EXPOSED 3D wall (top cap y=0..6 + detailed bevelled vertical face y=7..15).
    v=1 (rows 2-3): South-CONNECTED continuous roof/top (16x16 seamless top surface — ZERO horizontal break!).
    """
    ox = (tid % 8) * 16
    oy_exp = (tid // 8) * 16
    oy_con = (tid // 8 + 2) * 16

    for y in range(16):
        for x in range(16):
            n = _macro_fbm(x, y, 16, seed)
            n2 = _macro_fbm(x + 7, y + 5, 16, seed + 53)

            # --- v=1: South-CONNECTED continuous roof/top ---
            col_top = _smooth_palette(top_pal, n * 0.84 + 0.08)
            if bricks:
                row_b = y // 4
                if (y % 4 == 0) or ((x + row_b * 5) % 8 == 0):
                    col_top = _lerp_rgb(col_top, (36, 26, 22), 0.38)
                elif y % 4 == 1:
                    col_top = _lerp_rgb(col_top, (235, 210, 175), 0.14)
            elif stone_detail:
                # Painterly rock facets & hairline cracks
                if abs(n - 0.48) < 0.035 and n2 > 0.45:
                    col_top = _lerp_rgb(col_top, (28, 26, 34), 0.48)
                elif n > 0.68:
                    col_top = _lerp_rgb(col_top, (172, 168, 174), 0.24)
            if moss and n2 > 0.58:
                col_top = _lerp_rgb(col_top, (74, 102, 56), 0.62)
            px[ox + x, oy_con + y] = col_top

            # --- v=0: South-EXPOSED 3D wall (top cap + sculpted vertical face) ---
            if y < 6:
                col_e = col_top
                if y == 5:
                    col_e = _lerp_rgb(col_e, (230, 224, 210), 0.16)  # Crisp upper rim highlight
            else:
                depth_t = (y - 6) / 10.0
                col_e = _smooth_palette(face_pal, n * 0.74 + (1.0 - depth_t) * 0.26)
                if y == 6:
                    col_e = _lerp_rgb(col_e, (22, 18, 24), 0.42)  # Under-lip cast shadow
                if bricks:
                    row_f = (y - 6) // 3
                    if (y - 6) % 3 == 0 or (x + row_f * 4) % 8 == 0:
                        col_e = _lerp_rgb(col_e, (28, 20, 18), 0.45)
                elif stone_detail:
                    # Sculpted cliff strata, vertical fissures & subtle pebbles
                    if (y in (9, 12) and n < 0.42) or (abs(n2 - 0.5) < 0.04 and y > 7):
                        col_e = _lerp_rgb(col_e, (24, 22, 30), 0.48)
                    elif y in (8, 11) and n > 0.62:
                        col_e = _lerp_rgb(col_e, (148, 146, 156), 0.22)
                if moss and y in (6, 7) and n2 > 0.56:
                    col_e = _lerp_rgb(col_e, (68, 96, 52), 0.58)
                if y >= 14:
                    col_e = _lerp_rgb(col_e, (18, 16, 22), 0.42)  # Ground ambient occlusion
            px[ox + x, oy_exp + y] = col_e

    if ore_cols:
        dark_o, mid_o, hi_o = ore_cols
        # Faceted crystalline ore clusters on BOTH exposed and connected tiles
        for oy_target, clusters in [
            (oy_exp, [(4, 3), (11, 9), (5, 12), (12, 4)]),
            (oy_con, [(4, 4), (11, 6), (6, 11), (12, 12)]),
        ]:
            for cx, cy in clusters:
                for dy in range(-1, 2):
                    for dx in range(-1, 2):
                        tx, ty = cx + dx, cy + dy
                        if 1 <= tx <= 14 and 1 <= ty <= 14:
                            if dx == -1 and dy == -1:
                                px[ox + tx, oy_target + ty] = hi_o + (255,)
                            elif abs(dx) + abs(dy) <= 1:
                                px[ox + tx, oy_target + ty] = mid_o + (255,)
                            elif dx == 1 and dy == 1:
                                px[ox + tx, oy_target + ty] = dark_o + (255,)


def build_painterly_walls() -> None:
    img = Image.new("RGBA", (128, 64), (0, 0, 0, 0))
    px = img.load()
    draw = ImageDraw.Draw(img)

    stone_top = [(86, 85, 92), (102, 100, 108), (118, 115, 122)]
    stone_face = [(54, 53, 62), (68, 66, 76), (82, 80, 90)]

    _draw_wall_pair(px, 0, [(112, 84, 60), (128, 98, 70), (142, 110, 80)], [(74, 52, 38), (88, 64, 47), (102, 74, 55)], 3001, stone_detail=True)
    _draw_wall_pair(px, 1, stone_top, stone_face, 3002, moss=True, stone_detail=True)
    _draw_wall_pair(px, 2, [(126, 92, 60), (144, 106, 70), (158, 118, 78)], [(84, 58, 38), (98, 70, 46), (114, 82, 54)], 3003, bricks=True)
    _draw_wall_pair(px, 3, [(110, 88, 78), (126, 102, 90), (140, 114, 100)], [(74, 56, 50), (88, 68, 62), (102, 80, 72)], 3004, bricks=True, moss=True)
    _draw_wall_pair(px, 4, stone_top, stone_face, 3005, ore_cols=((128, 62, 30), (198, 114, 56), (248, 182, 108)), stone_detail=True)
    _draw_wall_pair(px, 5, stone_top, stone_face, 3006, ore_cols=((92, 102, 118), (156, 168, 186), (224, 234, 244)), stone_detail=True)
    _draw_wall_pair(px, 6, stone_top, stone_face, 3007, ore_cols=((142, 100, 26), (222, 174, 52), (255, 236, 138)), stone_detail=True)
    _draw_wall_pair(px, 7, [(110, 146, 168), (130, 168, 190), (150, 190, 210)], [(64, 96, 122), (80, 114, 140), (96, 134, 158)], 3008, ore_cols=((68, 148, 188), (126, 216, 242), (222, 252, 255)), stone_detail=True)
    _draw_wall_pair(px, 8, [(70, 54, 64), (84, 64, 76), (98, 76, 88)], [(42, 32, 42), (54, 42, 52), (66, 52, 62)], 3009, ore_cols=((156, 40, 22), (232, 92, 32), (255, 196, 88)), stone_detail=True)
    _draw_wall_pair(px, 9, [(58, 46, 72), (72, 58, 88), (86, 68, 104)], [(34, 26, 46), (44, 34, 58), (56, 44, 72)], 3010, ore_cols=((88, 56, 134), (138, 94, 188), (202, 166, 242)), stone_detail=True)

    soft_wood = (58, 40, 28, 255)
    for v in range(2):
        for tid in range(10, 16):
            ox = (tid % 8) * 16
            oy = (tid // 8 + v * 2) * 16
            if tid == 10:
                draw.rectangle([ox + 2, oy + 1, ox + 13, oy + 14], fill=(116, 82, 52, 255), outline=soft_wood)
                draw.rectangle([ox + 4, oy + 3, ox + 11, oy + 12], fill=(136, 98, 62, 255), outline=(82, 56, 36, 255))
                draw.rectangle([ox + 10, oy + 7, ox + 11, oy + 8], fill=(236, 196, 86, 255))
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
                draw.rectangle([ox + 2, oy + 1, ox + 13, oy + 14], fill=(24, 20, 28, 255), outline=(76, 70, 80, 255))
                draw.rectangle([ox + 4, oy + 2, ox + 5, oy + 13], fill=(144, 106, 66, 255))
                draw.rectangle([ox + 10, oy + 2, ox + 11, oy + 13], fill=(144, 106, 66, 255))
                for ry in (4, 8, 11):
                    draw.rectangle([ox + 5, oy + ry, ox + 10, oy + ry + 1], fill=(176, 134, 86, 255))
            elif tid == 15:
                draw.rectangle([ox + 2, oy + 1, ox + 13, oy + 14], fill=(168, 144, 96, 255), outline=(88, 72, 52, 255))
                draw.rectangle([ox + 4, oy + 2, ox + 5, oy + 13], fill=(118, 82, 48, 255))
                draw.rectangle([ox + 10, oy + 2, ox + 11, oy + 13], fill=(118, 82, 48, 255))
                for ry in (4, 8, 11):
                    draw.rectangle([ox + 5, oy + ry, ox + 10, oy + ry + 1], fill=(236, 208, 136, 255))

    img.save(TILES_DIR / "gnol_v4_walls.png")


def build_painterly_objects() -> None:
    """128x32 painterly objects atlas. Tiles 0 & 1 are detailed 1x1 choppable Tree Stumps (tall canopies render above!)."""
    img = Image.new("RGBA", (128, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)

    w_out = (56, 38, 26, 255)
    s_out = (44, 42, 50, 255)
    g_out = (34, 52, 32, 255)

    # 0: Oak Tree 1x1 Choppable Rooted Stump (always opaque so player sees exact chop tile)
    d.ellipse([1, 10, 15, 15], fill=(22, 26, 20, 125))
    d.polygon([(3, 13), (5, 7), (11, 7), (13, 13)], fill=(86, 58, 38, 255), outline=w_out)
    d.polygon([(5, 13), (6, 8), (10, 8), (11, 13)], fill=(112, 78, 52, 255))
    d.line([(7, 8), (6, 13)], fill=(138, 98, 66, 255))
    d.ellipse([5, 6, 11, 9], fill=(166, 130, 88, 255), outline=w_out)
    d.point((8, 7), fill=(116, 82, 54, 255))
    d.rectangle([2, 12, 4, 14], fill=(74, 50, 34, 255))
    d.rectangle([12, 12, 14, 14], fill=(74, 50, 34, 255))
    d.point((4, 11), fill=(72, 104, 56, 255))
    d.point((11, 12), fill=(72, 104, 56, 255))

    # 1: Frost Pine 1x1 Choppable Rooted Stump (snow-dusted dark cedar)
    ox = 16
    d.ellipse([ox + 1, 10, ox + 15, 15], fill=(20, 24, 34, 125))
    d.polygon([(ox + 3, 13), (ox + 5, 7), (ox + 11, 7), (ox + 13, 13)], fill=(70, 52, 46, 255), outline=(44, 34, 32, 255))
    d.polygon([(ox + 5, 13), (ox + 6, 8), (ox + 10, 8), (ox + 11, 13)], fill=(96, 74, 66, 255))
    d.ellipse([ox + 5, 6, ox + 11, 9], fill=(176, 198, 212, 255), outline=(56, 68, 82, 255))
    d.point((ox + 4, 11), fill=(198, 224, 238, 255))
    d.point((ox + 11, 12), fill=(198, 224, 238, 255))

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

    # 15: Powered Automaton Drill
    ox = 112
    d.ellipse([ox + 2, 27, ox + 14, 30], fill=(22, 18, 24, 110))
    d.rectangle([ox + 3, 19, ox + 12, 27], fill=(152, 104, 58, 255), outline=(82, 54, 32, 255))
    d.rectangle([ox + 4, 20, ox + 11, 22], fill=(204, 154, 92, 255))
    d.polygon([(ox + 5, 27), (ox + 10, 27), (ox + 8, 30)], fill=(178, 190, 204, 255), outline=s_out)
    d.rectangle([ox + 6, 23, ox + 9, 25], fill=(92, 224, 242, 255))

    img.save(TILES_DIR / "gnol_v4_objects.png")


def build_tall_trees() -> None:
    """Tall 48x80 (3x5 tiles) painterly Oak & Frost Pine canopies + trunks that fade when player walks behind!"""
    # --- 1. Tall Ancient Oak (48x80) ---
    oak = Image.new("RGBA", (48, 80), (0, 0, 0, 0))
    d = ImageDraw.Draw(oak)
    # Gnarled textured trunk rising from y=76 up to y=36
    d.polygon([(19, 76), (21, 38), (27, 38), (29, 76)], fill=(76, 52, 34, 255), outline=(44, 30, 20, 255))
    d.polygon([(21, 74), (22, 40), (26, 40), (27, 74)], fill=(104, 72, 48, 255))
    for by in range(42, 74, 4):
        d.line([(22, by), (23, by + 2)], fill=(134, 96, 64, 255))
        d.line([(26, by + 1), (27, by + 3)], fill=(62, 42, 28, 255))
    # Forking limbs under canopy
    d.line([(23, 44), (15, 36)], fill=(74, 50, 34, 255), width=3)
    d.line([(25, 44), (33, 36)], fill=(74, 50, 34, 255), width=3)

    # Multi-layered painterly foliage clusters (back shadow -> mid -> lit -> sunlit tips)
    clusters = [
        # Deep underside shadow puffs
        (14, 38, 13, 10, (34, 54, 34, 255), (24, 38, 26, 255)),
        (34, 38, 13, 10, (34, 54, 34, 255), (24, 38, 26, 255)),
        (24, 40, 15, 10, (36, 58, 36, 255), (24, 38, 26, 255)),
        # Mid-canopy volume
        (11, 29, 11, 10, (48, 76, 44, 255), (30, 48, 30, 255)),
        (37, 29, 11, 10, (48, 76, 44, 255), (30, 48, 30, 255)),
        (24, 26, 16, 13, (56, 88, 48, 255), (32, 52, 32, 255)),
        (17, 17, 12, 10, (62, 96, 52, 255), (36, 58, 34, 255)),
        (31, 18, 11, 10, (58, 90, 50, 255), (34, 54, 32, 255)),
        (24, 12, 12, 9, (74, 110, 58, 255), (40, 64, 36, 255)),
        # Sunlit top-left highlights
        (16, 14, 8, 6, (94, 132, 68, 255), None),
        (24, 9, 8, 5, (112, 150, 78, 255), None),
        (30, 16, 6, 5, (92, 128, 66, 255), None),
        (13, 25, 6, 5, (86, 122, 62, 255), None),
        (23, 21, 7, 5, (104, 142, 74, 255), None),
    ]
    for cx, cy, rx, ry, fill_c, out_c in clusters:
        d.ellipse([cx - rx, cy - ry, cx + rx, cy + ry], fill=fill_c, outline=out_c)
    # Dappled leaf-tip highlights & warm autumn flecks
    px_o = oak.load()
    for y in range(4, 48):
        for x in range(4, 44):
            if px_o[x, y][3] > 200:
                h = _hash2(x, y, 8111)
                if h > 0.92 and y < 28:
                    px_o[x, y] = (142, 176, 94, 255)
                elif h < 0.08 and y > 24:
                    px_o[x, y] = (28, 46, 28, 255)
    oak.save(SPRITES_DIR / "v4_tree_oak_tall.png")

    # --- 2. Tall Frost Pine (48x80) ---
    pine = Image.new("RGBA", (48, 80), (0, 0, 0, 0))
    dp = ImageDraw.Draw(pine)
    dp.polygon([(20, 76), (22, 46), (26, 46), (28, 76)], fill=(66, 48, 42, 255), outline=(38, 28, 26, 255))
    dp.line([(23, 48), (23, 74)], fill=(96, 72, 62, 255), width=2)
    tiers = [
        (56, 22, (38, 66, 86, 255), (56, 94, 118, 255), (164, 206, 226, 255)),
        (44, 19, (44, 76, 98, 255), (68, 112, 138, 255), (182, 218, 236, 255)),
        (32, 15, (52, 88, 112, 255), (82, 130, 156, 255), (202, 232, 246, 255)),
        (20, 11, (62, 102, 128, 255), (98, 148, 174, 255), (220, 242, 252, 255)),
        (10, 7, (76, 118, 146, 255), (124, 174, 198, 255), (236, 250, 255, 255)),
    ]
    for base_y, hw, dk_c, md_c, snow_c in tiers:
        top_y = base_y - int(hw * 1.15)
        dp.polygon([(24, top_y), (24 - hw, base_y), (24 + hw, base_y)], fill=dk_c, outline=(28, 44, 58, 255))
        dp.polygon([(24, top_y + 1), (24 - hw + 4, base_y - 2), (24 + hw - 6, base_y - 2)], fill=md_c)
        # Snow-laden upper boughs
        dp.polygon([(24, top_y + 1), (24 - int(hw * 0.55), top_y + int(hw * 0.62)), (24 + int(hw * 0.45), top_y + int(hw * 0.55))], fill=snow_c)
    pine.save(SPRITES_DIR / "v4_tree_frost_tall.png")


def _draw_hero_frame(img: Image.Image, fx: int, fy: int, facing: int, col_idx: int) -> None:
    """High-detail painterly 64x64 Archivist-Explorer matching Mortar Sentinel & Lyra micro-detailing."""
    d = ImageDraw.Draw(img)
    cx = fx + 32
    bob = -2 if col_idx in (1, 3) else (-1 if col_idx == 2 else 0)
    stride = 3 if col_idx == 1 else (-3 if col_idx == 3 else 0)
    cy = fy + 38 + bob

    # Soft ground shadow
    d.ellipse([cx - 13, fy + 51, cx + 13, fy + 58], fill=(18, 14, 20, 115))

    c_out = (28, 36, 42, 255)
    c_dk = (42, 56, 62, 255)
    c_md = (62, 84, 88, 255)
    c_hi = (92, 118, 118, 255)
    c_rim = (124, 152, 146, 255)
    t_out = (44, 30, 24, 255)
    t_dk = (68, 48, 36, 255)
    t_md = (102, 74, 54, 255)
    t_hi = (138, 102, 74, 255)
    b_out = (74, 48, 26, 255)
    b_dk = (126, 86, 44, 255)
    b_md = (176, 128, 66, 255)
    b_hi = (234, 194, 122, 255)
    s_md = (222, 178, 142, 255)
    s_dk = (168, 122, 92, 255)

    # Flowing multi-fold traveler's cloak with gilded bronze hem
    d.polygon([(cx - 12, cy - 10), (cx + 12, cy - 10), (cx + 16, cy + 13), (cx - 16, cy + 13)], fill=c_dk, outline=c_out)
    d.polygon([(cx - 10, cy - 8), (cx + 10, cy - 8), (cx + 13, cy + 11), (cx - 13, cy + 11)], fill=c_md)
    d.line([(cx - 8, cy - 6), (cx - 12, cy + 11)], fill=c_hi, width=2)
    d.line([(cx - 2, cy - 6), (cx - 4, cy + 11)], fill=c_dk, width=2)
    d.line([(cx + 6, cy - 6), (cx + 10, cy + 11)], fill=c_dk, width=2)
    d.line([(cx - 14, cy + 11), (cx + 14, cy + 11)], fill=b_md, width=2)
    d.line([(cx - 13, cy + 10), (cx + 13, cy + 10)], fill=b_out, width=1)

    # Buckled leather boots with highlight & sole
    lx = cx - 5 + (stride if facing in (1, 2) else 0)
    ly = cy + 11 + (stride // 2 if facing in (0, 3) else 0)
    rx = cx + 5 - (stride if facing in (1, 2) else 0)
    ry = cy + 11 - (stride // 2 if facing in (0, 3) else 0)
    for bx, by in [(lx, ly), (rx, ry)]:
        d.rounded_rectangle([bx - 4, by - 2, bx + 4, by + 6], radius=2, fill=t_dk, outline=t_out)
        d.rectangle([bx - 3, by - 1, bx + 2, by + 2], fill=t_md)
        d.rectangle([bx - 3, by + 4, bx + 3, by + 5], fill=(38, 28, 24, 255))
        d.point((bx - 2, by), fill=t_hi)
        d.point((bx + 1, by + 1), fill=b_md)  # Boot buckle

    # Brigandine leather tunic, riveted chestplate trim, sash & belt
    d.rounded_rectangle([cx - 9, cy - 9, cx + 9, cy + 9], radius=4, fill=t_md, outline=t_out)
    d.rectangle([cx - 7, cy - 7, cx + 6, cy + 1], fill=t_hi)
    d.rectangle([cx - 5, cy - 6, cx + 5, cy], fill=b_dk, outline=b_out)  # Bronze chest brigandine
    d.line([(cx - 4, cy - 5), (cx + 4, cy - 5)], fill=b_hi)
    d.line([(cx - 8, cy - 7), (cx + 7, cy + 4)], fill=t_dk, width=2)  # Baldric strap
    d.point((cx - 4, cy - 4), fill=b_hi); d.point((cx + 3, cy - 4), fill=b_hi)
    d.rectangle([cx - 9, cy + 2, cx + 9, cy + 5], fill=t_dk, outline=t_out)
    d.rectangle([cx - 2, cy + 2, cx + 2, cy + 5], fill=b_md, outline=b_out)
    d.point((cx - 1, cy + 3), fill=b_hi)

    # Warm brass hip lantern + aura
    lan_x = cx + 9 if facing != 1 else cx - 9
    d.ellipse([lan_x - 5, cy, lan_x + 5, cy + 10], fill=(255, 202, 98, 72))
    d.rectangle([lan_x - 2, cy + 2, lan_x + 2, cy + 8], fill=(255, 228, 138, 255), outline=b_out)
    d.point((lan_x, cy + 4), fill=(255, 252, 226, 255))

    # Riveted bronze pauldrons + layered cowl scarf
    for px0 in (cx - 13, cx + 5):
        d.ellipse([px0, cy - 11, px0 + 8, cy - 3], fill=b_md, outline=b_out)
        d.arc([px0 + 1, cy - 10, px0 + 7, cy - 5], 190, 350, fill=b_hi, width=2)
        d.point((px0 + 4, cy - 5), fill=b_out)
    d.rounded_rectangle([cx - 10, cy - 11, cx + 10, cy - 5], radius=3, fill=c_hi, outline=c_out)
    d.line([(cx - 8, cy - 9), (cx + 8, cy - 9)], fill=c_rim)

    # Sculpted Archivist Hood with inner shadow & pointed crest
    hy = cy - 18
    d.ellipse([cx - 10, hy - 10, cx + 10, hy + 9], fill=c_md, outline=c_out)
    d.arc([cx - 9, hy - 9, cx + 9, hy + 7], 195, 345, fill=c_hi, width=2)
    d.arc([cx - 7, hy - 8, cx + 7, hy + 4], 210, 310, fill=c_rim, width=1)
    d.polygon([(cx - 5, hy - 9), (cx, hy - 16), (cx + 5, hy - 9)], fill=c_md, outline=c_out)
    d.line([(cx - 1, hy - 14), (cx + 2, hy - 9)], fill=c_rim)
    # Bronze hood brooch
    d.rectangle([cx - 1, hy + 6, cx + 1, hy + 8], fill=b_hi, outline=b_out)

    if facing == 0:
        d.ellipse([cx - 7, hy - 5, cx + 7, hy + 6], fill=(26, 30, 36, 255))  # Hood cowl shadow
        d.ellipse([cx - 6, hy - 3, cx + 6, hy + 6], fill=s_md, outline=s_dk)
        d.rectangle([cx - 4, hy - 1, cx - 2, hy + 1], fill=(38, 30, 34, 255))
        d.rectangle([cx + 2, hy - 1, cx + 4, hy + 1], fill=(38, 30, 34, 255))
        d.point((cx - 3, hy - 1), fill=(252, 246, 236, 255))
        d.point((cx + 3, hy - 1), fill=(252, 246, 236, 255))
    elif facing == 1:
        d.ellipse([cx - 7, hy - 4, cx + 2, hy + 6], fill=s_md, outline=s_dk)
        d.rectangle([cx - 5, hy - 1, cx - 3, hy + 1], fill=(38, 30, 34, 255))
        d.point((cx - 4, hy - 1), fill=(252, 246, 236, 255))
    elif facing == 2:
        d.ellipse([cx - 2, hy - 4, cx + 7, hy + 6], fill=s_md, outline=s_dk)
        d.rectangle([cx + 3, hy - 1, cx + 5, hy + 1], fill=(38, 30, 34, 255))
        d.point((cx + 4, hy - 1), fill=(252, 246, 236, 255))
    else:
        # Detailed back view: traveler's satchel + cloak folds + gilded hem + backpack bedroll
        d.rounded_rectangle([cx - 11, cy - 9, cx + 11, cy + 11], radius=4, fill=c_md, outline=c_out)
        d.line([(cx - 7, cy - 7), (cx - 5, cy + 9)], fill=c_dk, width=2)
        d.line([(cx, cy - 7), (cx, cy + 9)], fill=c_hi, width=2)
        d.line([(cx + 6, cy - 7), (cx + 5, cy + 9)], fill=c_dk, width=2)
        # Rolled leather bedroll & satchel across upper back
        d.rounded_rectangle([cx - 8, cy - 8, cx + 8, cy - 3], radius=2, fill=t_md, outline=t_out)
        d.line([(cx - 6, cy - 7), (cx + 6, cy - 7)], fill=t_hi)
        d.rectangle([cx - 5, cy - 8, cx - 4, cy - 3], fill=b_md)
        d.rectangle([cx + 4, cy - 8, cx + 5, cy - 3], fill=b_md)
        d.line([(cx - 9, cy + 9), (cx + 9, cy + 9)], fill=b_md, width=2)

    if col_idx == 2:
        sx = cx + (13 if facing != 1 else -13)
        d.arc([sx - 8, cy - 10, sx + 8, cy + 10], 290 if facing != 1 else 110, 70 if facing != 1 else 250, fill=b_hi, width=3)


def build_painterly_hero() -> None:
    img = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
    for facing in range(4):
        for col in range(4):
            _draw_hero_frame(img, col * 64, facing * 64, facing, col)
    img.save(SPRITES_DIR / "v4_player_hero.png")


def build_v47_world_sprites() -> None:
    """Build Tombstone, 2x2 Bulk Ore Boulder, 4-Dir Conveyor Belt & Core Conduit sprites."""
    # 1. Carved Rune Tombstone (32x32)
    ts = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(ts)
    d.ellipse([4, 24, 28, 30], fill=(16, 18, 24, 145))
    d.rounded_rectangle([6, 22, 26, 28], radius=2, fill=(76, 78, 86, 255), outline=(36, 38, 44, 255))
    d.rounded_rectangle([8, 6, 24, 24], radius=6, fill=(102, 106, 116, 255), outline=(42, 44, 52, 255))
    d.rounded_rectangle([10, 8, 22, 22], radius=4, fill=(124, 128, 138, 255))
    d.line([(10, 12), (14, 15)], fill=(58, 60, 68, 255))  # Weathered crack
    # Glowing cyan soul-sigil cross/rune
    d.line([(16, 10), (16, 20)], fill=(116, 236, 252, 255), width=2)
    d.line([(12, 14), (20, 14)], fill=(116, 236, 252, 255), width=2)
    d.point((16, 14), fill=(236, 254, 255, 255))
    # Moss tufts at base
    d.ellipse([6, 23, 12, 27], fill=(64, 96, 54, 255))
    d.ellipse([20, 24, 26, 28], fill=(56, 86, 48, 255))
    ts.save(SPRITES_DIR / "v4_tombstone.png")

    # 2. 2x2 Bulk Ore Boulder (32x32)
    bd = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    db = ImageDraw.Draw(bd)
    db.ellipse([2, 22, 30, 30], fill=(18, 16, 22, 135))
    db.polygon([(4, 24), (2, 14), (8, 5), (22, 4), (29, 13), (27, 25), (16, 28)], fill=(78, 76, 86, 255), outline=(36, 34, 42, 255))
    db.polygon([(6, 20), (5, 13), (10, 7), (20, 6), (25, 12), (22, 21)], fill=(104, 102, 114, 255))
    db.polygon([(9, 14), (11, 8), (19, 7), (22, 12)], fill=(128, 126, 138, 255))
    # Rich sparkling metallic/amber ore crystals protruding
    for cx, cy in [(10, 12), (20, 10), (15, 19), (23, 18), (8, 20)]:
        db.polygon([(cx, cy - 3), (cx + 3, cy), (cx, cy + 3), (cx - 3, cy)], fill=(224, 152, 62, 255), outline=(108, 60, 24, 255))
        db.point((cx - 1, cy - 1), fill=(255, 232, 146, 255))
    bd.save(SPRITES_DIR / "v4_ore_boulder.png")

    # 3. 4-Dir Conveyor Belt (64x16: 0=Right, 1=Down, 2=Left, 3=Up)
    cv = Image.new("RGBA", (64, 16), (0, 0, 0, 0))
    dc = ImageDraw.Draw(cv)
    for d_idx in range(4):
        ox = d_idx * 16
        dc.rectangle([ox + 1, 1, ox + 14, 14], fill=(64, 62, 70, 255), outline=(38, 34, 40, 255))
        dc.rectangle([ox + 2, 2, ox + 13, 13], fill=(138, 98, 56, 255))  # Brass rails
        dc.rectangle([ox + 3, 3, ox + 12, 12], fill=(50, 52, 60, 255))   # Belt surface
        if d_idx == 0:  # Right
            dc.line([(ox + 6, 5), (ox + 10, 8), (ox + 6, 11)], fill=(232, 188, 92, 255), width=2)
        elif d_idx == 1:  # Down
            dc.line([(ox + 5, 6), (ox + 8, 10), (ox + 11, 6)], fill=(232, 188, 92, 255), width=2)
        elif d_idx == 2:  # Left
            dc.line([(ox + 10, 5), (ox + 6, 8), (ox + 10, 11)], fill=(232, 188, 92, 255), width=2)
        else:  # Up
            dc.line([(ox + 5, 10), (ox + 8, 6), (ox + 11, 10)], fill=(232, 188, 92, 255), width=2)
    cv.save(SPRITES_DIR / "v4_conveyor.png")

    # 4. Core Conduit (32x32)
    cc = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    dcc = ImageDraw.Draw(cc)
    dcc.ellipse([4, 23, 28, 30], fill=(18, 16, 24, 135))
    dcc.rectangle([6, 18, 26, 27], fill=(132, 92, 52, 255), outline=(58, 38, 22, 255))
    dcc.rectangle([9, 10, 23, 20], fill=(168, 120, 66, 255), outline=(66, 44, 24, 255))
    dcc.polygon([(16, 2), (22, 10), (16, 18), (10, 10)], fill=(88, 218, 242, 255), outline=(36, 98, 124, 255))
    dcc.polygon([(16, 4), (19, 10), (16, 14), (13, 10)], fill=(214, 250, 255, 255))
    cc.save(SPRITES_DIR / "v4_core_conduit.png")


def _draw_painterly_tool_or_weapon(kind: str, pal_head, pal_handle=((88, 56, 34), (136, 92, 56))) -> Image.Image:
    """Draws rich painterly 16x16 icons with bevel shading, metallic gleams & wrapped hilts."""
    im = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    dk, md, hi = pal_head
    h_dk, h_md = pal_handle
    out = (34, 26, 28, 255)

    if kind == "pick":
        # Diagonal wrapped handle
        for i in range(9):
            x, y = 3 + i, 12 - i
            d.rectangle([x, y, x + 1, y + 1], fill=h_dk + (255,))
            d.point((x, y), fill=h_md + (255,))
        # Curved bevelled pickaxe head
        d.line([(4, 2), (10, 2), (13, 5), (13, 11)], fill=out, width=3)
        d.line([(5, 3), (10, 3), (12, 5), (12, 10)], fill=dk + (255,), width=2)
        d.line([(5, 2), (10, 2), (12, 4), (12, 9)], fill=md + (255,), width=1)
        for hx, hy in [(6, 2), (9, 2), (12, 5), (12, 8)]:
            d.point((hx, hy), fill=hi + (255,))
        d.rectangle([9, 4, 11, 6], fill=(176, 134, 72, 255))  # Brass collar
    elif kind == "axe":
        for i in range(10):
            x, y = 3 + i, 13 - i
            d.rectangle([x, y, x + 1, y + 1], fill=h_dk + (255,))
            d.point((x, y), fill=h_md + (255,))
        d.polygon([(7, 2), (13, 2), (14, 7), (10, 10), (7, 6)], fill=md + (255,), outline=out)
        d.polygon([(8, 3), (12, 3), (13, 6), (10, 8)], fill=hi + (255,))
        d.line([(12, 3), (13, 7)], fill=(252, 248, 240, 255))
        d.line([(8, 6), (10, 9)], fill=dk + (255,))
    elif kind == "hoe":
        for i in range(10):
            x, y = 3 + i, 13 - i
            d.rectangle([x, y, x + 1, y + 1], fill=h_dk + (255,))
            d.point((x, y), fill=h_md + (255,))
        d.polygon([(5, 2), (13, 2), (12, 6), (7, 5)], fill=md + (255,), outline=out)
        d.line([(6, 2), (12, 2)], fill=hi + (255,))
        d.line([(7, 5), (11, 5)], fill=dk + (255,))
    elif kind == "watering_can":
        d.rounded_rectangle([4, 6, 12, 13], radius=2, fill=md + (255,), outline=out)
        d.rectangle([5, 7, 10, 9], fill=hi + (255,))
        d.arc([9, 5, 14, 11], 270, 90, fill=dk + (255,), width=2)
        d.line([(4, 10), (1, 6)], fill=md + (255,), width=2)
        d.rectangle([0, 4, 2, 6], fill=hi + (255,), outline=out)
    elif kind == "fishing_rod":
        d.line([(2, 13), (11, 2)], fill=h_md + (255,), width=2)
        d.line([(3, 13), (11, 3)], fill=h_dk + (255,), width=1)
        d.line([(11, 2), (12, 11)], fill=(214, 230, 242, 255), width=1)
        d.ellipse([10, 10, 13, 13], fill=(224, 72, 64, 255), outline=out)
        d.point((11, 11), fill=(252, 246, 240, 255))
    elif kind == "sword":
        # Sculpted double-edged broadsword with fuller & crossguard
        d.polygon([(13, 1), (14, 2), (7, 11), (5, 9)], fill=md + (255,), outline=out)
        d.line([(13, 2), (6, 9)], fill=hi + (255,), width=1)
        d.line([(13, 3), (7, 10)], fill=dk + (255,), width=1)
        d.line([(3, 8), (8, 13)], fill=(198, 154, 74, 255), width=2)  # Crossguard
        d.line([(2, 13), (5, 10)], fill=h_md + (255,), width=2)
        d.rectangle([1, 13, 3, 14], fill=(238, 198, 102, 255), outline=out)  # Pommel
    elif kind == "halberd":
        d.line([(2, 14), (12, 4)], fill=h_md + (255,), width=2)
        d.polygon([(11, 1), (14, 1), (13, 5)], fill=hi + (255,), outline=out)
        d.polygon([(7, 3), (11, 4), (12, 9), (8, 8)], fill=md + (255,), outline=out)
        d.line([(8, 4), (10, 7)], fill=hi + (255,))
    elif kind == "hammer":
        d.line([(2, 13), (10, 5)], fill=h_md + (255,), width=2)
        d.polygon([(6, 2), (11, 1), (14, 6), (10, 9)], fill=md + (255,), outline=out)
        d.line([(7, 3), (11, 2)], fill=hi + (255,), width=2)
        d.line([(9, 7), (13, 5)], fill=dk + (255,), width=2)
    elif kind == "bow":
        d.arc([3, 1, 13, 14], 290, 70, fill=md + (255,), width=3)
        d.arc([4, 2, 12, 13], 300, 60, fill=hi + (255,), width=1)
        d.line([(7, 2), (7, 13)], fill=(230, 222, 206, 255), width=1)
        d.line([(3, 8), (13, 8)], fill=(196, 152, 82, 255), width=1)
        d.polygon([(12, 6), (15, 8), (12, 10)], fill=hi + (255,))
    elif kind == "crossbow":
        d.line([(2, 12), (12, 4)], fill=h_md + (255,), width=2)
        d.line([(5, 2), (13, 10)], fill=md + (255,), width=2)
        d.line([(6, 2), (12, 8)], fill=hi + (255,), width=1)
        d.line([(5, 3), (12, 10)], fill=(214, 238, 250, 255), width=1)
        d.point((12, 4), fill=(240, 252, 255, 255))
    elif kind == "staff":
        d.line([(3, 14), (11, 5)], fill=h_md + (255,), width=2)
        d.ellipse([8, 1, 14, 7], fill=md + (255,), outline=out)
        d.ellipse([10, 2, 13, 5], fill=hi + (255,))
        d.point((11, 3), fill=(255, 255, 255, 255))
    elif kind == "tome":
        d.rounded_rectangle([3, 2, 13, 14], radius=2, fill=dk + (255,), outline=out)
        d.rectangle([5, 3, 12, 13], fill=md + (255,))
        d.line([(4, 3), (4, 13)], fill=(224, 184, 86, 255))
        d.polygon([(8, 5), (10, 8), (8, 11), (6, 8)], fill=hi + (255,))
    return im


def build_upgraded_tools_weapons_and_v47_icons() -> None:
    """Redesign all 18 tool/weapon icons + generate 5 new v4.7 logistics/infusion icons."""
    tool_weapon_specs = {
        "tool_wood_pick": ("pick", ((96, 66, 40), (144, 102, 62), (188, 144, 96))),
        "tool_copper_pick": ("pick", ((136, 68, 34), (206, 122, 64), (252, 194, 128))),
        "tool_iron_pick": ("pick", ((96, 106, 122), (164, 178, 196), (232, 240, 250))),
        "tool_frost_pick": ("pick", ((68, 138, 174), (126, 212, 240), (222, 250, 255))),
        "tool_ember_pick": ("pick", ((158, 44, 24), (234, 96, 36), (255, 206, 98))),
        "tool_wood_axe": ("axe", ((96, 66, 40), (144, 102, 62), (188, 144, 96))),
        "tool_iron_axe": ("axe", ((96, 106, 122), (164, 178, 196), (232, 240, 250))),
        "tool_hoe": ("hoe", ((104, 110, 122), (166, 174, 188), (228, 234, 244))),
        "tool_watering_can": ("watering_can", ((118, 74, 42), (182, 120, 68), (236, 178, 114))),
        "tool_fishing_rod": ("fishing_rod", ((118, 82, 48), (166, 122, 74), (222, 182, 124))),
        "wpn_copper_blade": ("sword", ((136, 68, 34), (206, 122, 64), (252, 198, 132))),
        "wpn_iron_halberd": ("halberd", ((96, 106, 122), (168, 182, 200), (236, 244, 252))),
        "wpn_ember_hammer": ("hammer", ((156, 42, 24), (232, 92, 34), (255, 202, 92))),
        "wpn_eclipse_blade": ("sword", ((96, 52, 146), (164, 98, 224), (236, 194, 255))),
        "wpn_hunter_bow": ("bow", ((96, 64, 38), (154, 108, 62), (212, 166, 102))),
        "wpn_frost_crossbow": ("crossbow", ((68, 138, 174), (128, 212, 240), (224, 250, 255))),
        "wpn_astral_staff": ("staff", ((104, 62, 162), (168, 116, 238), (236, 212, 255))),
        "wpn_wisp_tome": ("tome", ((54, 82, 122), (82, 138, 186), (178, 242, 255))),
    }
    for name, (kind, pal) in tool_weapon_specs.items():
        _draw_painterly_tool_or_weapon(kind, pal).save(ITEMS_DIR / f"{name}.png")

    # 5 new v4.7 logistics, infusion & fracture icons
    out_c = (38, 30, 32, 255)
    v47_icons = {
        "place_conveyor": "conveyor",
        "place_core_conduit": "conduit",
        "item_infusion_core": "infusion",
        "item_overclock_head": "overclock",
        "item_fracture_detonator": "detonator",
    }
    for name, kind in v47_icons.items():
        im = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
        d = ImageDraw.Draw(im)
        if kind == "conveyor":
            d.rectangle([2, 3, 13, 12], fill=(142, 100, 56, 255), outline=out_c)
            d.rectangle([3, 4, 12, 11], fill=(54, 56, 66, 255))
            d.line([(6, 5), (10, 8), (6, 11)], fill=(238, 192, 92, 255), width=2)
        elif kind == "conduit":
            d.rectangle([3, 9, 12, 14], fill=(146, 102, 58, 255), outline=out_c)
            d.polygon([(8, 1), (12, 6), (8, 11), (4, 6)], fill=(92, 222, 244, 255), outline=(36, 94, 120, 255))
            d.point((8, 5), fill=(236, 254, 255, 255))
        elif kind == "infusion":
            d.ellipse([2, 2, 13, 13], fill=(154, 94, 212, 255), outline=out_c)
            d.ellipse([4, 4, 11, 11], fill=(214, 164, 252, 255))
            d.point((7, 6), fill=(255, 250, 255, 255))
        elif kind == "overclock":
            d.polygon([(3, 3), (12, 3), (8, 14)], fill=(232, 124, 46, 255), outline=out_c)
            d.line([(5, 5), (10, 5)], fill=(255, 222, 118, 255), width=2)
        elif kind == "detonator":
            d.rounded_rectangle([3, 5, 12, 14], radius=2, fill=(168, 46, 42, 255), outline=out_c)
            d.rectangle([6, 2, 9, 5], fill=(186, 194, 206, 255), outline=out_c)
            d.line([(4, 2), (11, 2)], fill=(236, 196, 86, 255), width=2)
            d.rectangle([6, 8, 9, 11], fill=(255, 212, 96, 255))
        im.save(ITEMS_DIR / f"{name}.png")


if __name__ == "__main__":
    build_seamless_terrain()
    build_water_shores()
    build_painterly_walls()
    build_painterly_objects()
    build_tall_trees()
    build_painterly_hero()
    build_v47_world_sprites()
    build_upgraded_tools_weapons_and_v47_icons()
    print("Generated v4.7 Painterly Art Wave 2 (connected walls, shores, tall trees, hero, world sprites & 23 icons).")

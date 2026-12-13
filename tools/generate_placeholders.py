#!/usr/bin/env python3
"""GNOL Legacy - deterministic hand-drawn-grade sprite & tile generator (P4-T1).

Pure Python 3 standard library. Uses ``pixel_art_primitives`` and
``generate_p3_sprites`` to generate all 93 RGBA PNGs under ``assets/sprites/``:

* Six 64x64 Paper-Doll layer sprites into ``assets/sprites/placeholders/``
  (bottom-center aligned at y=63, x=31..32; ``spr_body_base.png`` preserves
  R/G/B dye masks for ``EnemyActor``).
* Nine 32x32 periodic seamless environment tiles into ``placeholders/``.
* 78 Phase 3/4 sheets, pets, title frames, and hideout props via
  ``generate_p3_sprites.generate_phase3_assets``.

Usage:
    python3 tools/generate_placeholders.py           # generate all 93 PNGs
    python3 tools/generate_placeholders.py --check   # generate + self-verify
"""
from __future__ import annotations

import math
import sys
from pathlib import Path
from typing import Callable, Dict, List, Sequence, Tuple

sys.path.insert(0, str(Path(__file__).resolve().parent))
import generate_p3_sprites  # noqa: E402
from pixel_art_primitives import (  # noqa: E402
    OUTLINE,
    ArtCanvas,
    Color,
    hue_jitter,
    read_png_size,
    wrap_delta,
    wrap_hash,
    wrap_noise,
    write_rgba_png,
)

ROOT: Path = Path(__file__).resolve().parent.parent
OUT_DIR: Path = ROOT / "assets" / "sprites" / "placeholders"
FRAME_PX: int = 64
TILE_PX: int = 32


# --------------------------------------------------------------------------- #
# 64x64 Placeholder Paper-Doll layers (reusing hand-drawn South-Idle painters)
# --------------------------------------------------------------------------- #
def draw_body_base() -> ArtCanvas:
    return generate_p3_sprites.draw_body_cell("base", 0, 0, dye_mask=True)


def draw_armor_guild() -> ArtCanvas:
    return generate_p3_sprites.draw_armor_cell("guild", 0, 0)


def draw_hair_archivist() -> ArtCanvas:
    return generate_p3_sprites.draw_hair_cell("archivist", 0, 0)


def draw_hat_beret() -> ArtCanvas:
    return generate_p3_sprites.draw_hat_cell("beret", 0, 0)


def draw_cloak_traveler() -> ArtCanvas:
    return generate_p3_sprites.draw_cloak_cell("traveler", 0, 0)


def draw_weapon_relic_staff() -> ArtCanvas:
    return generate_p3_sprites.draw_weapon_cell("relic_staff", 0, 0)


# --------------------------------------------------------------------------- #
# 32x32 Seamless Periodic Environment Tiles (100% opaque, modulo-32 wrap)
# --------------------------------------------------------------------------- #
def draw_tile_stone_floor() -> ArtCanvas:
    c = ArtCanvas(TILE_PX, TILE_PX)
    mortar: Color = (68, 64, 76, 255)
    for y in range(TILE_PX):
        sy: int = (y + 8) % TILE_PX
        row: int = sy // 16
        ly: int = sy % 16
        for x in range(TILE_PX):
            lx: int = (x + 4 + (8 if row % 2 else 0)) % 16
            # Beveled rounded stone corners
            is_corner = (ly in (1, 15) and lx in (1, 15))
            if ly == 0 or lx == 0 or is_corner:
                c.set(x, y, hue_jitter(mortar, 4, x, y, 13))
                continue
            n: float = wrap_noise(x, y, 8, 11)
            base: Color = (140, 134, 130, 255) if n > 0.45 else (130, 124, 122, 255)
            if ly == 1 or lx == 1:
                base = (166, 158, 150, 255)
            elif ly == 15 or lx == 15:
                base = (104, 98, 106, 255)
            c.set(x, y, hue_jitter(base, 5, x, y, 17))
    # Subtle mortar moss flecks & stone pits (wrapped)
    for i in range(6):
        mx = wrap_hash(i, 1, 19) % 32
        my = ((wrap_hash(i, 2, 19) % 2) * 16 + 8) % 32
        c.set(mx, my, (84, 116, 68, 255))
    return c


def draw_tile_moss_grass() -> ArtCanvas:
    c = ArtCanvas(TILE_PX, TILE_PX)
    for y in range(TILE_PX):
        for x in range(TILE_PX):
            n: float = wrap_noise(x, y, 8, 21)
            if n > 0.65:
                base = (104, 146, 72, 255)
            elif n < 0.32:
                base = (68, 108, 52, 255)
            else:
                base = (86, 128, 62, 255)
            c.set(x, y, hue_jitter(base, 5, x, y, 23))
    for i in range(28):
        bx = wrap_hash(i, 7, 25) % 32
        by = wrap_hash(i, 9, 25) % 32
        c.set(bx % 32, by % 32, (136, 178, 86, 255))
        c.set((bx + 1) % 32, by % 32, (124, 166, 80, 255))
        c.set(bx % 32, (by + 1) % 32, (56, 88, 44, 255))
    for i in range(3):
        fx = wrap_hash(i, 13, 29) % 32
        fy = wrap_hash(i, 17, 29) % 32
        c.set(fx, fy, (242, 224, 132, 255))
        c.set((fx + 1) % 32, fy, (252, 246, 212, 255))
    return c


def draw_tile_shallow_water() -> ArtCanvas:
    c = ArtCanvas(TILE_PX, TILE_PX)
    for y in range(TILE_PX):
        for x in range(TILE_PX):
            wave: float = math.sin((x * 2.0 * math.pi) / 16.0 + math.cos((y * 2.0 * math.pi) / 16.0))
            n: float = wrap_noise(x, y, 8, 31)
            v: float = n * 0.65 + (wave * 0.5 + 0.5) * 0.35
            if v > 0.68:
                base = (96, 168, 198, 255)
            elif v < 0.34:
                base = (48, 112, 152, 255)
            else:
                base = (66, 136, 174, 255)
            c.set(x, y, hue_jitter(base, 3, x, y, 33))
    for i in range(7):
        wx = wrap_hash(i, 3, 41) % 32
        wy = (i * 5 + wrap_hash(i, 5, 41) % 3) % 32
        for k in range(4):
            c.set((wx + k) % 32, wy, (176, 226, 242, 255))
        c.set((wx + 1) % 32, wy, (238, 250, 254, 255))
    return c


def draw_tile_ruin_pillar() -> ArtCanvas:
    c = ArtCanvas(TILE_PX, TILE_PX)
    mortar: Color = (54, 50, 64, 255)
    for y in range(TILE_PX):
        row: int = y // 8
        ly: int = y % 8
        for x in range(TILE_PX):
            lx: int = (x + (8 if row % 2 else 0)) % 16
            if ly == 0 or lx == 0:
                c.set(x, y, mortar)
                continue
            base: Color = (116, 110, 122, 255)
            if ly == 1 or lx == 1:
                base = (140, 134, 146, 255)
            elif ly == 7 or lx == 15:
                base = (84, 80, 94, 255)
            if 13 <= y <= 18:
                base = (128, 118, 98, 255) if ly == 3 else (96, 88, 96, 255)
            c.set(x, y, hue_jitter(base, 4, x, y, 61))
    x = 20
    for y in range(3, 22):
        c.set(x % 32, y, OUTLINE)
        if y % 3 == 0:
            x += 1 if wrap_hash(y, 0, 71) % 2 else -1
    for i in range(24):
        mx = wrap_hash(i, 4, 81) % 32
        my = 24 + (wrap_hash(i, 6, 81) % 8)
        c.set(mx, my, (86, 132, 64, 255) if i % 2 == 0 else (64, 102, 50, 255))
    return c


def draw_tile_burning_ember() -> ArtCanvas:
    c = ArtCanvas(TILE_PX, TILE_PX)
    for y in range(TILE_PX):
        for x in range(TILE_PX):
            n: float = wrap_noise(x, y, 8, 91)
            crack: float = abs(math.sin((x * 2.0 * math.pi) / 32.0 + n * 3.0) + math.cos((y * 2.0 * math.pi) / 32.0 - n * 2.0))
            if crack < 0.22:
                base = (254, 214, 92, 255)
            elif crack < 0.42:
                base = (232, 108, 36, 255)
            elif crack < 0.62:
                base = (138, 46, 32, 255)
            else:
                base = (48, 34, 40, 255) if n > 0.4 else (38, 28, 34, 255)
            c.set(x, y, hue_jitter(base, 4, x, y, 93))
    for i in range(8):
        sx = wrap_hash(i, 3, 97) % 32
        sy = wrap_hash(i, 4, 97) % 32
        c.set(sx, sy, (255, 240, 160, 255))
    return c


def draw_tile_oil_slick() -> ArtCanvas:
    c = ArtCanvas(TILE_PX, TILE_PX)
    for y in range(TILE_PX):
        for x in range(TILE_PX):
            n: float = wrap_noise(x, y, 8, 101)
            dx = wrap_delta(x, 16, 32)
            dy = wrap_delta(y, 16, 32)
            in_pool: bool = (dx * dx + dy * dy <= 185 + int(n * 45)) or (n > 0.62)
            if in_pool:
                swirl: float = (math.sin((x + y) * math.pi / 8.0) + n * 2.0)
                if swirl > 1.85:
                    base = (96, 64, 134, 255)
                elif swirl < 0.35:
                    base = (46, 98, 106, 255)
                else:
                    base = (26, 22, 34, 255)
            else:
                base = (88, 84, 92, 255) if n > 0.3 else (74, 70, 80, 255)
            c.set(x, y, hue_jitter(base, 3, x, y, 103))
    for i in range(6):
        hx = wrap_hash(i, 5, 107) % 32
        hy = wrap_hash(i, 6, 107) % 32
        if wrap_delta(hx, 16) ** 2 + wrap_delta(hy, 16) ** 2 < 140:
            c.set(hx, hy, (176, 148, 222, 255))
            c.set((hx + 1) % 32, hy, (152, 204, 212, 255))
    return c


def draw_tile_sheet_ice() -> ArtCanvas:
    c = ArtCanvas(TILE_PX, TILE_PX)
    for y in range(TILE_PX):
        for x in range(TILE_PX):
            diag: int = ((x + y) % 16)
            n: float = wrap_noise(x, y, 8, 111)
            if diag in (0, 1) or (x - y) % 32 == 8:
                base = (218, 246, 255, 255)
            elif diag < 6 or n > 0.62:
                base = (168, 226, 246, 255)
            elif diag > 11 or n < 0.30:
                base = (118, 192, 224, 255)
            else:
                base = (142, 212, 238, 255)
            c.set(x, y, hue_jitter(base, 3, x, y, 113))
    # Periodic specular crystal glints
    for i in range(6):
        gx = wrap_hash(i, 1, 117) % 32
        gy = wrap_hash(i, 2, 117) % 32
        c.set(gx, gy, (246, 253, 255, 255))
        c.set((gx + 1) % 32, (gy + 1) % 32, (230, 249, 255, 255))
    return c


def draw_tile_chasm_pit() -> ArtCanvas:
    c = ArtCanvas(TILE_PX, TILE_PX)
    for y in range(TILE_PX):
        for x in range(TILE_PX):
            n: float = wrap_noise(x, y, 8, 121)
            if y < 3 or x < 2 or x > 29:
                base = (76, 70, 84, 255) if y == 0 else (56, 50, 64, 255)
            elif y < 6 or x == 2 or x == 29:
                base = (34, 28, 44, 255)
            elif n > 0.72:
                base = (24, 18, 34, 255)
            else:
                base = (14, 10, 22, 255)
            c.set(x, y, hue_jitter(base, 2, x, y, 123))
    c.rect(2, 3, 29, 3, OUTLINE)
    return c


def draw_tile_resonance_rune() -> ArtCanvas:
    c = ArtCanvas(TILE_PX, TILE_PX)
    for y in range(TILE_PX):
        for x in range(TILE_PX):
            n: float = wrap_noise(x, y, 8, 131)
            base: Color = (84, 86, 102, 255) if n > 0.4 else (74, 76, 92, 255)
            if x % 16 == 0 or y % 16 == 0:
                base = (62, 64, 78, 255)
            c.set(x, y, hue_jitter(base, 3, x, y, 133))
    rune_glow: Color = (72, 228, 214, 255)
    rune_soft: Color = (54, 164, 168, 255)
    rune_core: Color = (204, 255, 246, 255)
    for y in range(TILE_PX):
        for x in range(TILE_PX):
            dx = x - 15.5
            dy = y - 15.5
            dist_sq = dx * dx + dy * dy
            if 78 <= dist_sq <= 108:
                c.set(x, y, rune_glow)
            elif 64 <= dist_sq < 78:
                c.set(x, y, rune_soft)
    # Cardinal rune conduits reaching tile edges periodically so adjacent runes link
    for k in range(32):
        if abs(k - 15.5) > 3.5:
            c.set(15, k, rune_soft if (k < 5 or k > 26) else rune_glow)
            c.set(16, k, rune_soft if (k < 5 or k > 26) else rune_glow)
            c.set(k, 15, rune_soft if (k < 5 or k > 26) else rune_glow)
            c.set(k, 16, rune_soft if (k < 5 or k > 26) else rune_glow)
    c.shaded_polygon([(15.5, 11), (20, 15.5), (15.5, 20), (11, 15.5)], (rune_core, rune_glow, rune_soft))
    c.rect(15, 15, 16, 16, rune_core)
    return c


# --------------------------------------------------------------------------- #
# Manifest
# --------------------------------------------------------------------------- #
SPRITES: Dict[str, Callable[[], ArtCanvas]] = {
    "spr_body_base.png": draw_body_base,
    "spr_armor_guild.png": draw_armor_guild,
    "spr_hair_archivist.png": draw_hair_archivist,
    "spr_hat_beret.png": draw_hat_beret,
    "spr_cloak_traveler.png": draw_cloak_traveler,
    "spr_weapon_relic_staff.png": draw_weapon_relic_staff,
}
TILES: Dict[str, Callable[[], ArtCanvas]] = {
    "tile_stone_floor.png": draw_tile_stone_floor,
    "tile_moss_grass.png": draw_tile_moss_grass,
    "tile_shallow_water.png": draw_tile_shallow_water,
    "tile_ruin_pillar.png": draw_tile_ruin_pillar,
    "tile_burning_ember.png": draw_tile_burning_ember,
    "tile_oil_slick.png": draw_tile_oil_slick,
    "tile_sheet_ice.png": draw_tile_sheet_ice,
    "tile_chasm_pit.png": draw_tile_chasm_pit,
    "tile_resonance_rune.png": draw_tile_resonance_rune,
}


def self_check(body: ArtCanvas) -> List[str]:
    errors: List[str] = []
    for name in list(SPRITES) + list(TILES):
        expected: int = FRAME_PX if name.startswith("spr_") else TILE_PX
        size = read_png_size(OUT_DIR / name)
        if size != (expected, expected):
            errors.append(f"{name}: expected {expected}x{expected}, got {size[0]}x{size[1]}")
    for x in (31, 32):
        if body.get(x, FRAME_PX - 1)[3] == 0:
            errors.append(f"spr_body_base.png: pivot pixel ({x}, 63) is transparent")
    for filename, _slot, _variant in generate_p3_sprites.SHEET_MANIFEST:
        size = read_png_size(ROOT / "assets" / "sprites" / "sheets" / filename)
        if size != (256, 256):
            errors.append(f"sheets/{filename}: expected 256x256, got {size[0]}x{size[1]}")
    for filename, _variant in generate_p3_sprites.PET_MANIFEST:
        size = read_png_size(ROOT / "assets" / "sprites" / "pets" / filename)
        if size != (128, 128):
            errors.append(f"pets/{filename}: expected 128x128, got {size[0]}x{size[1]}")
    for filename, _variant in generate_p3_sprites.FRAME_MANIFEST:
        size = read_png_size(ROOT / "assets" / "sprites" / "frames" / filename)
        if size != (32, 32):
            errors.append(f"frames/{filename}: expected 32x32, got {size[0]}x{size[1]}")
    for filename, _layer, _variant in generate_p3_sprites.PROP_MANIFEST:
        size = read_png_size(ROOT / "assets" / "sprites" / "props" / filename)
        if size != (64, 64):
            errors.append(f"props/{filename}: expected 64x64, got {size[0]}x{size[1]}")
    return errors


def main(argv: Sequence[str]) -> int:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    body_canvas: ArtCanvas = ArtCanvas(1, 1)
    for name, painter in list(SPRITES.items()) + list(TILES.items()):
        canvas: ArtCanvas = painter()
        if name == "spr_body_base.png":
            body_canvas = canvas
        write_rgba_png(OUT_DIR / name, canvas.w, canvas.h, canvas.buf)
        print(f"[placeholders] wrote {name} ({canvas.w}x{canvas.h})")
    p3_count, p3_errors = generate_p3_sprites.generate_phase3_assets(ROOT)
    print(f"[placeholders] generated {p3_count} Phase 3/4 sheets/pets/frames/props")
    if "--check" in argv:
        errors: List[str] = self_check(body_canvas) + p3_errors
        for err in errors:
            print(f"[placeholders][FAIL] {err}")
        if errors:
            return 1
        print("[placeholders] self-check OK")
    print(f"[placeholders] {len(SPRITES) + len(TILES)} placeholders + {p3_count} Phase 3/4 PNGs ready")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))

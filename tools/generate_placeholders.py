#!/usr/bin/env python3
"""GNOL Legacy - deterministic Phase 0 placeholder sprite generator.

Pure Python 3 standard library (struct, zlib, pathlib). No Pillow required.

Generates crisp RGBA pixel-art PNGs into ``assets/sprites/placeholders/``:

* Six 64x64 Paper-Doll layers, bottom-center aligned (feet/sole row at y=63,
  pivot columns x=31..32), painted with pure dye masks so that
  ``assets/shaders/paper_doll_dye.gdshader`` can recolor them:
    - R-dominant pixels -> ``dye_primary``
    - G-dominant pixels -> ``dye_secondary``
    - B-dominant pixels -> ``dye_accent``
    - outline / skin / metal / wood pixels are neutral and preserved.
* Four 32x32 environment tiles (stone floor, moss grass, shallow water, ruin pillar).

The output is byte-for-byte deterministic: running the script twice yields
identical files, so CI (`python3 tools/generate_placeholders.py && python3
tools/verify_phase0.py`) never produces noisy diffs.

Usage:
    python3 tools/generate_placeholders.py           # generate all PNGs
    python3 tools/generate_placeholders.py --check   # generate + self-verify
"""
from __future__ import annotations

import struct
import sys
import zlib
from pathlib import Path
from typing import Callable, Dict, List, Sequence, Tuple

Color = Tuple[int, int, int, int]
Ramp = Tuple[Color, Color, Color]  # (highlight, mid, shadow)

ROOT: Path = Path(__file__).resolve().parent.parent
OUT_DIR: Path = ROOT / "assets" / "sprites" / "placeholders"
FRAME_PX: int = 64
TILE_PX: int = 32
PNG_SIGNATURE: bytes = b"\x89PNG\r\n\x1a\n"

# --------------------------------------------------------------------------- #
# Palette contract (see docs/04_SPRITE_SHADER_CONTRACT.md section 4)
# --------------------------------------------------------------------------- #
TRANSPARENT: Color = (0, 0, 0, 0)
OUTLINE: Color = (26, 20, 32, 255)
WHITE: Color = (250, 250, 246, 255)
MOUTH: Color = (150, 95, 85, 255)
BLUSH: Color = (240, 165, 150, 255)

MASK_R: Ramp = ((240, 64, 64, 255), (200, 40, 40, 255), (150, 28, 28, 255))
MASK_G: Ramp = ((64, 240, 64, 255), (40, 200, 40, 255), (28, 150, 28, 255))
MASK_B: Ramp = ((64, 64, 240, 255), (40, 40, 200, 255), (28, 28, 150, 255))
SKIN: Ramp = ((252, 214, 180, 255), (240, 190, 150, 255), (205, 148, 115, 255))
METAL: Ramp = ((196, 198, 208, 255), (150, 152, 164, 255), (104, 106, 120, 255))
WOOD: Ramp = ((150, 112, 76, 255), (120, 90, 60, 255), (88, 64, 44, 255))


# --------------------------------------------------------------------------- #
# PNG writer
# --------------------------------------------------------------------------- #
def _chunk(tag: bytes, data: bytes) -> bytes:
    crc: int = zlib.crc32(tag + data) & 0xFFFFFFFF
    return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", crc)


def write_png(path: Path, width: int, height: int, rows: Sequence[Sequence[Color]]) -> None:
    """Write an 8-bit RGBA, non-interlaced PNG (filter type 0 on every scanline)."""
    raw = bytearray()
    for row in rows:
        raw.append(0)
        for px in row:
            raw.extend(px)
    ihdr: bytes = struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0)
    payload: bytes = (
        PNG_SIGNATURE
        + _chunk(b"IHDR", ihdr)
        + _chunk(b"IDAT", zlib.compress(bytes(raw), 9))
        + _chunk(b"IEND", b"")
    )
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(payload)


def read_png_size(path: Path) -> Tuple[int, int]:
    data: bytes = path.read_bytes()[:33]
    if data[:8] != PNG_SIGNATURE or data[12:16] != b"IHDR":
        raise ValueError(f"{path} is not a valid PNG")
    width, height = struct.unpack(">II", data[16:24])
    return int(width), int(height)


# --------------------------------------------------------------------------- #
# Deterministic noise
# --------------------------------------------------------------------------- #
def hash2(x: int, y: int, seed: int) -> int:
    h: int = (x * 374761393 + y * 668265263 + seed * 982451653) & 0xFFFFFFFF
    h = ((h ^ (h >> 13)) * 1274126177) & 0xFFFFFFFF
    return (h ^ (h >> 16)) & 0xFFFF


def jitter(base: Color, amount: int, x: int, y: int, seed: int) -> Color:
    d: int = (hash2(x, y, seed) % (amount * 2 + 1)) - amount
    return (
        max(0, min(255, base[0] + d)),
        max(0, min(255, base[1] + d)),
        max(0, min(255, base[2] + d)),
        base[3],
    )


# --------------------------------------------------------------------------- #
# Canvas
# --------------------------------------------------------------------------- #
class Canvas:
    def __init__(self, width: int, height: int, fill: Color = TRANSPARENT) -> None:
        self.w: int = width
        self.h: int = height
        self.px: List[List[Color]] = [[fill] * width for _ in range(height)]

    def set(self, x: int, y: int, c: Color) -> None:
        if 0 <= x < self.w and 0 <= y < self.h:
            self.px[y][x] = c

    def get(self, x: int, y: int) -> Color:
        if 0 <= x < self.w and 0 <= y < self.h:
            return self.px[y][x]
        return TRANSPARENT

    def rect(self, x0: int, y0: int, x1: int, y1: int, c: Color) -> None:
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                self.set(x, y, c)

    def shaded_rect(self, x0: int, y0: int, x1: int, y1: int, ramp: Ramp, corner: int = 0) -> None:
        """Fill with a 3-tone ramp: top/left = highlight, bottom/right = shadow.

        ``corner`` trims a triangular radius off each corner for rounded shapes.
        """
        hi, mid, sh = ramp
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                dx: int = min(x - x0, x1 - x)
                dy: int = min(y - y0, y1 - y)
                if corner > 0 and dx + dy < corner:
                    continue
                if y == y1 or x == x1 or (x == x1 - 1 and x1 - x0 >= 4):
                    c = sh
                elif y == y0 or x == x0:
                    c = hi
                else:
                    c = mid
                self.set(x, y, c)

    def outline(self, color: Color = OUTLINE) -> None:
        """Add a 1px 4-connected dark outline around every opaque pixel."""
        targets: List[Tuple[int, int]] = []
        for y in range(self.h):
            for x in range(self.w):
                if self.px[y][x][3] != 0:
                    continue
                for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
                    n = self.get(nx, ny)
                    if n[3] != 0 and n != color:
                        targets.append((x, y))
                        break
        for x, y in targets:
            self.px[y][x] = color


# --------------------------------------------------------------------------- #
# 64x64 Paper-Doll layers (all share the same bottom-center pivot)
# --------------------------------------------------------------------------- #
def draw_body_base() -> Canvas:
    c = Canvas(FRAME_PX, FRAME_PX)
    # Head + neck (warm skin, preserved by the shader)
    c.shaded_rect(24, 16, 39, 31, SKIN, corner=3)
    c.rect(30, 32, 33, 33, SKIN[2])
    # Face
    c.rect(28, 24, 29, 26, OUTLINE)
    c.rect(34, 24, 35, 26, OUTLINE)
    c.set(28, 24, WHITE)
    c.set(34, 24, WHITE)
    for bx in (26, 27, 36, 37):
        c.set(bx, 27, BLUSH)
    c.rect(31, 28, 32, 28, MOUTH)
    # Tunic (primary R) + sleeves + hands
    c.shaded_rect(26, 34, 37, 44, MASK_R)
    c.shaded_rect(23, 35, 25, 43, MASK_R)
    c.shaded_rect(38, 35, 40, 43, MASK_R)
    c.shaded_rect(23, 44, 25, 46, SKIN)
    c.shaded_rect(38, 44, 40, 46, SKIN)
    # Belt (accent B) with neutral metal buckle
    c.shaded_rect(26, 45, 37, 46, MASK_B)
    c.rect(31, 45, 32, 46, METAL[0])
    # Trousers (secondary G)
    c.shaded_rect(27, 47, 36, 51, MASK_G)
    c.shaded_rect(27, 52, 30, 57, MASK_G)
    c.shaded_rect(33, 52, 36, 57, MASK_G)
    # Boots (accent B)
    c.shaded_rect(26, 58, 30, 62, MASK_B)
    c.shaded_rect(33, 58, 37, 62, MASK_B)
    c.outline()
    # Ground-contact sole line: guarantees the pivot pixels (x=31..32, y=63).
    c.rect(26, 63, 37, 63, OUTLINE)
    return c


def draw_armor_guild() -> Canvas:
    c = Canvas(FRAME_PX, FRAME_PX)
    c.shaded_rect(21, 33, 27, 37, MASK_G, corner=2)  # pauldrons (secondary)
    c.shaded_rect(36, 33, 42, 37, MASK_G, corner=2)
    c.shaded_rect(28, 35, 35, 49, MASK_R)            # guild tabard (primary)
    c.rect(27, 38, 27, 46, METAL[1])                 # neutral steel edges
    c.rect(36, 38, 36, 46, METAL[2])
    c.rect(31, 39, 32, 42, MASK_B[1])                # guild emblem (accent)
    c.set(30, 40, MASK_B[0])
    c.set(33, 40, MASK_B[2])
    c.outline()
    return c


def draw_hair_archivist() -> Canvas:
    c = Canvas(FRAME_PX, FRAME_PX)
    c.shaded_rect(22, 13, 41, 20, MASK_G, corner=3)  # crown
    c.shaded_rect(22, 21, 25, 32, MASK_G)            # side locks
    c.shaded_rect(38, 21, 41, 32, MASK_G)
    for x in range(26, 38):                          # jagged bangs
        length: int = 21 + (x * 7 % 3)
        c.rect(x, 21, x, length, MASK_G[1] if x % 2 == 0 else MASK_G[2])
    c.shaded_rect(19, 28, 21, 39, MASK_G)            # archivist braid
    c.rect(19, 37, 21, 38, MASK_B[1])                # braid tie (accent)
    c.rect(37, 16, 39, 17, MASK_B[0])                # hair clip (accent)
    c.outline()
    return c


def draw_hat_beret() -> Canvas:
    c = Canvas(FRAME_PX, FRAME_PX)
    c.shaded_rect(19, 8, 40, 14, MASK_R, corner=3)   # beret (primary)
    c.rect(28, 6, 29, 7, MASK_R[1])                   # stem nub
    c.shaded_rect(22, 15, 39, 16, MASK_G)            # band (secondary)
    c.rect(35, 11, 36, 12, MASK_B[0])                # relic gem pin (accent)
    c.set(36, 12, MASK_B[2])
    c.outline()
    return c


def draw_cloak_traveler() -> Canvas:
    c = Canvas(FRAME_PX, FRAME_PX)
    for y in range(33, 61):
        hw: int = 9 + (y - 33) // 4
        x0: int = 32 - hw
        x1: int = 31 + hw
        for x in range(x0, x1 + 1):
            if x <= x0:
                col = MASK_R[0]
            elif x >= x1 - 1 or (x - x0) % 6 == 5:
                col = MASK_R[2]
            else:
                col = MASK_R[1]
            if y >= 59:
                col = MASK_G[1] if y == 59 else MASK_G[2]  # lining hem (secondary)
            c.set(x, y, col)
    c.shaded_rect(24, 31, 39, 33, MASK_G)                  # collar (secondary)
    c.rect(24, 32, 25, 33, MASK_B[1])                      # shoulder clasps (accent)
    c.rect(38, 32, 39, 33, MASK_B[1])
    c.outline()
    return c


def draw_weapon_relic_staff() -> Canvas:
    c = Canvas(FRAME_PX, FRAME_PX)
    c.rect(41, 14, 41, 60, WOOD[0])                  # shaft (neutral wood)
    c.rect(42, 14, 42, 60, WOOD[2])
    c.rect(41, 57, 42, 60, METAL[1])                 # ferrule
    c.rect(41, 40, 42, 43, MASK_G[1])                # grip wrap (secondary)
    c.rect(39, 12, 44, 13, MASK_G[1])                # orb cradle (secondary)
    c.rect(39, 8, 39, 11, MASK_G[0])
    c.rect(44, 8, 44, 11, MASK_G[2])
    c.shaded_rect(40, 5, 43, 11, MASK_B, corner=1)   # relic orb (accent, glows)
    c.set(40, 6, WHITE)
    c.outline()
    return c


# --------------------------------------------------------------------------- #
# 32x32 environment tiles
# --------------------------------------------------------------------------- #
def draw_tile_stone_floor() -> Canvas:
    c = Canvas(TILE_PX, TILE_PX)
    mortar: Color = (70, 66, 74, 255)
    for y in range(TILE_PX):
        row: int = y // 16
        ly: int = y % 16
        for x in range(TILE_PX):
            lx: int = (x + (8 if row % 2 else 0)) % 16
            if ly == 0 or lx == 0:
                c.set(x, y, mortar)
                continue
            base: Color = (138, 132, 128, 255)
            if ly == 1 or lx == 1:
                base = (162, 156, 150, 255)
            elif ly == 15 or lx == 15:
                base = (108, 102, 104, 255)
            c.set(x, y, jitter(base, 6, x, y, 11))
    for i in range(6):  # wear speckles
        c.set(hash2(i, 1, 3) % 32, hash2(i, 2, 3) % 32, (96, 92, 98, 255))
    return c


def draw_tile_moss_grass() -> Canvas:
    c = Canvas(TILE_PX, TILE_PX)
    for y in range(TILE_PX):
        for x in range(TILE_PX):
            c.set(x, y, jitter((86, 128, 62, 255), 10, x, y, 21))
    for i in range(48):  # grass blades
        x: int = hash2(i, 7, 5) % 32
        y: int = hash2(i, 9, 5) % 31
        c.set(x, y, (128, 170, 84, 255))
        c.set(x, y + 1, (58, 92, 46, 255))
    for i in range(4):  # tiny archive-meadow flowers
        x = hash2(i, 13, 8) % 30 + 1
        y = hash2(i, 17, 8) % 30 + 1
        c.set(x, y, (236, 216, 124, 255))
        c.set(x + 1, y, (250, 242, 200, 255))
    return c


def draw_tile_shallow_water() -> Canvas:
    c = Canvas(TILE_PX, TILE_PX)
    for y in range(TILE_PX):
        for x in range(TILE_PX):
            depth: int = (hash2(x // 4, y // 4, 31) % 3) * 6
            c.set(x, y, jitter((64 - depth, 132 - depth, 170 - depth // 2, 255), 4, x, y, 33))
    for i in range(9):  # wave crest dashes
        x0: int = hash2(i, 3, 41) % 28
        y0: int = (i * 7 + hash2(i, 5, 41) % 3) % 32
        for k in range(4):
            c.set(x0 + k, y0, (150, 205, 225, 255))
    for i in range(5):  # sparkles
        c.set(hash2(i, 1, 51) % 32, hash2(i, 2, 51) % 32, (236, 248, 252, 255))
    return c


def draw_tile_ruin_pillar() -> Canvas:
    c = Canvas(TILE_PX, TILE_PX)
    mortar: Color = (58, 54, 66, 255)
    for y in range(TILE_PX):
        row: int = y // 8
        ly: int = y % 8
        for x in range(TILE_PX):
            lx: int = (x + (8 if row % 2 else 0)) % 16
            if ly == 0 or lx == 0:
                c.set(x, y, mortar)
                continue
            base: Color = (112, 108, 118, 255)
            if ly == 1:
                base = (134, 130, 140, 255)
            elif ly == 7 or lx == 15:
                base = (88, 84, 96, 255)
            c.set(x, y, jitter(base, 5, x, y, 61))
    x = 20  # diagonal crack
    for y in range(3, 22):
        c.set(x, y, OUTLINE)
        if y % 3 == 0:
            x += 1 if hash2(y, 0, 71) % 2 else -1
    for i in range(22):  # creeping moss near the base
        mx: int = hash2(i, 4, 81) % 32
        my: int = 24 + hash2(i, 6, 81) % 8
        c.set(mx, my, (82, 124, 60, 255))
    return c


def draw_tile_burning_ember() -> Canvas:
    c = Canvas(TILE_PX, TILE_PX)
    for y in range(TILE_PX):
        for x in range(TILE_PX):
            c.set(x, y, jitter((48, 34, 38, 255), 6, x, y, 91))
    for i in range(18):
        cx: int = 3 + (hash2(i, 1, 93) % 26)
        cy: int = 3 + (hash2(i, 2, 93) % 26)
        c.rect(cx - 1, cy, cx + 1, cy, (216, 74, 28, 255))
        c.set(cx, cy - 1, (242, 134, 36, 255))
        c.set(cx, cy, (254, 212, 86, 255))
    for i in range(10):
        sx: int = hash2(i, 3, 97) % 32
        sy: int = hash2(i, 4, 97) % 32
        c.set(sx, sy, (255, 240, 160, 255))
    return c


def draw_tile_oil_slick() -> Canvas:
    c = Canvas(TILE_PX, TILE_PX)
    for y in range(TILE_PX):
        for x in range(TILE_PX):
            dx: int = x - 16
            dy: int = y - 16
            if dx * dx + dy * dy <= 196 + (hash2(x, y, 101) % 28):
                sheen: int = (x + y * 2) % 12
                if sheen == 0:
                    c.set(x, y, (84, 54, 118, 255))
                elif sheen == 6:
                    c.set(x, y, (44, 88, 96, 255))
                else:
                    c.set(x, y, jitter((24, 20, 30, 255), 4, x, y, 103))
            else:
                c.set(x, y, jitter((98, 94, 96, 255), 5, x, y, 105))
    for i in range(8):
        hx: int = 8 + (hash2(i, 5, 107) % 16)
        hy: int = 8 + (hash2(i, 6, 107) % 16)
        c.rect(hx, hy, hx + 1, hy, (164, 136, 208, 255))
    return c


def draw_tile_sheet_ice() -> Canvas:
    c = Canvas(TILE_PX, TILE_PX)
    for y in range(TILE_PX):
        for x in range(TILE_PX):
            band: int = ((x + y) // 6) % 3
            base: Color = (176, 232, 248, 255) if band == 0 else (142, 212, 238, 255)
            if band == 2:
                base = (118, 192, 224, 255)
            c.set(x, y, jitter(base, 4, x, y, 111))
    for k in range(3, 28):
        c.set(k, (k * 3) // 4 + 2, (238, 252, 255, 255))
        if k % 4 == 0:
            c.set(31 - k, k, (218, 246, 255, 255))
    c.rect(0, 0, 31, 0, (206, 242, 252, 255))
    c.rect(0, 31, 31, 31, (92, 160, 196, 255))
    return c


def draw_tile_chasm_pit() -> Canvas:
    c = Canvas(TILE_PX, TILE_PX)
    for y in range(TILE_PX):
        for x in range(TILE_PX):
            if y < 3 or x < 2 or x > 29:
                c.set(x, y, jitter((76, 70, 82, 255), 5, x, y, 121))
            elif y < 6 or x == 2 or x == 29:
                c.set(x, y, jitter((40, 34, 48, 255), 3, x, y, 123))
            else:
                c.set(x, y, jitter((14, 10, 20, 255), 2, x, y, 125))
    c.rect(2, 3, 29, 3, OUTLINE)
    return c


def draw_tile_resonance_rune() -> Canvas:
    c = Canvas(TILE_PX, TILE_PX)
    for y in range(TILE_PX):
        for x in range(TILE_PX):
            c.set(x, y, jitter((84, 86, 100, 255), 5, x, y, 131))
    rune_glow: Color = (72, 228, 214, 255)
    rune_core: Color = (196, 255, 246, 255)
    for y in range(5, 27):
        for x in range(5, 27):
            dist_sq: int = (x - 16) * (x - 16) + (y - 16) * (y - 16)
            if 82 <= dist_sq <= 110:
                c.set(x, y, rune_glow)
    c.rect(15, 6, 16, 25, rune_glow)
    c.rect(6, 15, 25, 16, rune_glow)
    c.rect(14, 14, 17, 17, rune_core)
    return c


# --------------------------------------------------------------------------- #
# Manifest
# --------------------------------------------------------------------------- #
SPRITES: Dict[str, Callable[[], Canvas]] = {
    "spr_body_base.png": draw_body_base,
    "spr_armor_guild.png": draw_armor_guild,
    "spr_hair_archivist.png": draw_hair_archivist,
    "spr_hat_beret.png": draw_hat_beret,
    "spr_cloak_traveler.png": draw_cloak_traveler,
    "spr_weapon_relic_staff.png": draw_weapon_relic_staff,
}
TILES: Dict[str, Callable[[], Canvas]] = {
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


import generate_p3_sprites


def self_check(body: Canvas) -> List[str]:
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
    body_canvas: Canvas = Canvas(1, 1)
    for name, painter in list(SPRITES.items()) + list(TILES.items()):
        canvas: Canvas = painter()
        if name == "spr_body_base.png":
            body_canvas = canvas
        write_png(OUT_DIR / name, canvas.w, canvas.h, canvas.px)
        print(f"[placeholders] wrote {name} ({canvas.w}x{canvas.h})")
    p3_count, p3_errors = generate_p3_sprites.generate_phase3_assets(ROOT)
    print(f"[placeholders] generated {p3_count} Phase 3 sheets/pets/frames")
    if "--check" in argv:
        errors: List[str] = self_check(body_canvas) + p3_errors
        for err in errors:
            print(f"[placeholders][FAIL] {err}")
        if errors:
            return 1
        print("[placeholders] self-check OK")
    print(f"[placeholders] {len(SPRITES) + len(TILES)} placeholders + {p3_count} Phase 3 PNGs ready")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))

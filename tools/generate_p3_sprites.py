#!/usr/bin/env python3
"""GNOL Legacy - Phase 3 4x4 spritesheet, pet, and title-frame generators.

Pure Python 3 standard library only. Imported by ``tools/generate_placeholders.py``.
Generates:
  * 36 x 256x256 RGBA 4x4 Paper-Doll sheets into ``assets/sprites/sheets/``
    (4 cols: idle, walk, action, hit; 4 rows: S, W, E, N; 64x64 px per cell)
  * 5  x 128x128 RGBA 4x4 Pet follower sheets into ``assets/sprites/pets/``
    (4 cols x 4 rows; 32x32 px per cell, feet/base touching y=31)
  * 5  x 32x32 RGBA Title Frame emblems into ``assets/sprites/frames/``
"""
from __future__ import annotations

import struct
import zlib
from pathlib import Path
from typing import Dict, List, Sequence, Tuple

Color = Tuple[int, int, int, int]
Ramp = Tuple[Color, Color, Color]

PNG_SIGNATURE: bytes = b"\x89PNG\r\n\x1a\n"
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

# Muted natural body cloth/leather ramps (preserved regardless of enable_dye)
BODY_PALETTES: Dict[str, Tuple[Ramp, Ramp, Ramp]] = {
    "base": (
        ((96, 118, 152, 255), (72, 92, 124, 255), (52, 68, 94, 255)),
        ((108, 96, 86, 255), (84, 74, 68, 255), (62, 54, 50, 255)),
        ((134, 96, 68, 255), (104, 72, 50, 255), (78, 52, 36, 255)),
    ),
    "scholar_robe": (
        ((122, 86, 140, 255), (96, 66, 114, 255), (72, 48, 88, 255)),
        ((90, 82, 108, 255), (68, 62, 84, 255), (50, 44, 64, 255)),
        ((118, 86, 72, 255), (92, 64, 52, 255), (68, 46, 38, 255)),
    ),
    "ranger_garb": (
        ((88, 128, 90, 255), (66, 102, 68, 255), (48, 76, 50, 255)),
        ((112, 94, 74, 255), (88, 72, 56, 255), (66, 52, 40, 255)),
        ((120, 82, 56, 255), (94, 62, 42, 255), (70, 44, 30, 255)),
    ),
    "lantern_keeper": (
        ((154, 108, 72, 255), (124, 84, 54, 255), (94, 62, 40, 255)),
        ((86, 82, 94, 255), (66, 62, 74, 255), (48, 44, 56, 255)),
        ((108, 78, 60, 255), (84, 58, 44, 255), (62, 42, 32, 255)),
    ),
    "astral_novice": (
        ((82, 98, 148, 255), (62, 76, 120, 255), (46, 56, 92, 255)),
        ((108, 104, 132, 255), (84, 80, 106, 255), (62, 58, 82, 255)),
        ((104, 96, 136, 255), (80, 74, 108, 255), (58, 52, 82, 255)),
    ),
}


def _chunk(tag: bytes, data: bytes) -> bytes:
    crc: int = zlib.crc32(tag + data) & 0xFFFFFFFF
    return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", crc)


def write_rgba_png(path: Path, width: int, height: int, buf: bytearray) -> None:
    stride: int = width * 4
    raw = bytearray((stride + 1) * height)
    for y in range(height):
        dst: int = y * (stride + 1)
        src: int = y * stride
        raw[dst] = 0
        raw[dst + 1 : dst + 1 + stride] = buf[src : src + stride]
    ihdr: bytes = struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0)
    payload: bytes = (
        PNG_SIGNATURE
        + _chunk(b"IHDR", ihdr)
        + _chunk(b"IDAT", zlib.compress(bytes(raw), 6))
        + _chunk(b"IEND", b"")
    )
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(payload)


class GridCanvas:
    def __init__(self, width: int, height: int) -> None:
        self.w: int = width
        self.h: int = height
        self.buf: bytearray = bytearray(width * height * 4)

    def set(self, x: int, y: int, c: Color) -> None:
        if 0 <= x < self.w and 0 <= y < self.h:
            i: int = (y * self.w + x) * 4
            self.buf[i] = c[0]
            self.buf[i + 1] = c[1]
            self.buf[i + 2] = c[2]
            self.buf[i + 3] = c[3]

    def get(self, x: int, y: int) -> Color:
        if 0 <= x < self.w and 0 <= y < self.h:
            i: int = (y * self.w + x) * 4
            return (self.buf[i], self.buf[i + 1], self.buf[i + 2], self.buf[i + 3])
        return TRANSPARENT

    def rect(self, x0: int, y0: int, x1: int, y1: int, c: Color) -> None:
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                self.set(x, y, c)

    def shaded_rect(self, x0: int, y0: int, x1: int, y1: int, ramp: Ramp, corner: int = 0) -> None:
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
        targets: List[Tuple[int, int]] = []
        w, h, buf = self.w, self.h, self.buf
        for y in range(h):
            for x in range(w):
                if buf[(y * w + x) * 4 + 3] != 0:
                    continue
                for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
                    if 0 <= nx < w and 0 <= ny < h:
                        ni: int = (ny * w + nx) * 4
                        if buf[ni + 3] != 0 and (buf[ni], buf[ni + 1], buf[ni + 2], buf[ni + 3]) != color:
                            targets.append((x, y))
                            break
        for x, y in targets:
            self.set(x, y, color)

    def blit_cell(self, cell: "GridCanvas", col: int, row: int) -> None:
        ox: int = col * cell.w
        oy: int = row * cell.h
        for y in range(cell.h):
            src: int = y * cell.w * 4
            dst: int = ((oy + y) * self.w + ox) * 4
            self.buf[dst : dst + cell.w * 4] = cell.buf[src : src + cell.w * 4]


def _anim_offsets(row: int, col: int) -> Tuple[int, int, int, int]:
    """Return (dx_body, dy_body, stride_px, arm_raise) for row S/W/E/N & col idle/walk/action/hit."""
    dx: int = -1 if row == 1 else (1 if row == 2 else 0)
    dy: int = -1 if col == 1 else 0
    stride: int = 2 if col == 1 else 0
    arm_raise: int = -4 if col == 2 else (-2 if col == 3 else 0)
    if col == 3:
        dx -= 2 if row == 2 else (-2 if row == 1 else 0)
    return dx, dy, stride, arm_raise


def _draw_body_cell(variant: str, row: int, col: int) -> GridCanvas:
    c = GridCanvas(64, 64)
    tunic, pants, boots = BODY_PALETTES[variant]
    dx, dy, stride, arm_raise = _anim_offsets(row, col)
    hx: int = 24 + dx
    hy: int = 16 + dy
    c.shaded_rect(hx, hy, hx + 15, hy + 15, SKIN, corner=3)
    c.rect(30 + dx, hy + 16, 33 + dx, hy + 17, SKIN[2])
    if row == 0:
        c.rect(28 + dx, hy + 8, 29 + dx, hy + 10, OUTLINE)
        c.rect(34 + dx, hy + 8, 35 + dx, hy + 10, OUTLINE)
        c.set(28 + dx, hy + 8, WHITE)
        c.set(34 + dx, hy + 8, WHITE)
        c.rect(31 + dx, hy + 12, 32 + dx, hy + 12, MOUTH)
    elif row == 1:
        c.rect(27 + dx, hy + 8, 28 + dx, hy + 10, OUTLINE)
        c.set(27 + dx, hy + 8, WHITE)
        c.rect(26 + dx, hy + 12, 27 + dx, hy + 12, MOUTH)
    elif row == 2:
        c.rect(35 + dx, hy + 8, 36 + dx, hy + 10, OUTLINE)
        c.set(36 + dx, hy + 8, WHITE)
        c.rect(36 + dx, hy + 12, 37 + dx, hy + 12, MOUTH)
    else:
        c.shaded_rect(hx + 2, hy + 2, hx + 13, hy + 13, tunic, corner=2)

    tx0: int = 26 + dx
    ty0: int = 34 + dy
    c.shaded_rect(tx0, ty0, tx0 + 11, ty0 + 10, tunic)
    c.shaded_rect(tx0 - 3, ty0 + 1 + arm_raise, tx0 - 1, ty0 + 9 + arm_raise, tunic)
    c.shaded_rect(tx0 + 12, ty0 + 1 + arm_raise, tx0 + 14, ty0 + 9 + arm_raise, tunic)
    c.shaded_rect(tx0 - 3, ty0 + 10 + arm_raise, tx0 - 1, ty0 + 12 + arm_raise, SKIN)
    c.shaded_rect(tx0 + 12, ty0 + 10 + arm_raise, tx0 + 14, ty0 + 12 + arm_raise, SKIN)
    c.shaded_rect(tx0, ty0 + 11, tx0 + 11, ty0 + 12, boots)
    c.rect(31 + dx, ty0 + 11, 32 + dx, ty0 + 12, METAL[0])

    c.shaded_rect(27 + dx, 47 + dy, 36 + dx, 51 + dy, pants)
    l_leg_y: int = 52 + dy - (1 if stride > 0 else 0)
    r_leg_y: int = 52 + dy + (1 if stride > 0 else 0)
    c.shaded_rect(27 + dx - stride // 2, l_leg_y, 30 + dx - stride // 2, 57, pants)
    c.shaded_rect(33 + dx + stride // 2, r_leg_y, 36 + dx + stride // 2, 57, pants)
    c.shaded_rect(26 + dx - stride // 2, 58, 30 + dx - stride // 2, 62, boots)
    c.shaded_rect(33 + dx + stride // 2, 58, 37 + dx + stride // 2, 62, boots)
    c.outline()
    c.rect(26, 63, 37, 63, OUTLINE)
    return c


def _draw_armor_cell(variant: str, row: int, col: int) -> GridCanvas:
    c = GridCanvas(64, 64)
    dx, dy, _, arm_raise = _anim_offsets(row, col)
    pauldron_w: int = 7 if variant in ("bastion_plate", "frostglass_mail") else 6
    c.shaded_rect(27 - pauldron_w + dx, 33 + dy + arm_raise // 2, 27 + dx, 37 + dy + arm_raise // 2, MASK_G, corner=2)
    c.shaded_rect(36 + dx, 33 + dy + arm_raise // 2, 36 + pauldron_w + dx, 37 + dy + arm_raise // 2, MASK_G, corner=2)
    chest_h: int = 51 if variant in ("aqueduct_coat", "starlight_mantle") else 49
    c.shaded_rect(28 + dx, 35 + dy, 35 + dx, chest_h + dy, MASK_R)
    if variant == "bastion_plate":
        c.rect(27 + dx, 36 + dy, 36 + dx, 42 + dy, METAL[0])
        c.rect(29 + dx, 38 + dy, 34 + dx, 41 + dy, MASK_R[1])
    elif variant == "frostglass_mail":
        c.rect(29 + dx, 37 + dy, 34 + dx, 44 + dy, METAL[1])
        c.rect(31 + dx, 36 + dy, 32 + dx, 46 + dy, MASK_B[0])
    elif variant == "aqueduct_coat":
        c.rect(27 + dx, 44 + dy, 28 + dx, 52 + dy, MASK_G[1])
        c.rect(35 + dx, 44 + dy, 36 + dx, 52 + dy, MASK_G[1])
    elif variant == "starlight_mantle":
        c.rect(27 + dx, 35 + dy, 36 + dx, 37 + dy, MASK_B[0])
        c.rect(28 + dx, 46 + dy, 35 + dx, 48 + dy, MASK_G[0])
    else:
        c.rect(27 + dx, 38 + dy, 27 + dx, 46 + dy, METAL[1])
        c.rect(36 + dx, 38 + dy, 36 + dx, 46 + dy, METAL[2])
    if row != 3:
        c.rect(31 + dx, 39 + dy, 32 + dx, 42 + dy, MASK_B[1])
        c.set(30 + dx, 40 + dy, MASK_B[0])
    c.outline()
    return c


def _draw_hair_cell(variant: str, row: int, col: int) -> GridCanvas:
    c = GridCanvas(64, 64)
    dx, dy, _, _ = _anim_offsets(row, col)
    c.shaded_rect(22 + dx, 13 + dy, 41 + dx, 20 + dy, MASK_G, corner=3)
    if row == 3:
        back_bottom: int = 38 if variant in ("silver_cascade", "twin_ribbons") else 32
        c.shaded_rect(22 + dx, 16 + dy, 41 + dx, back_bottom + dy, MASK_G, corner=2)
    else:
        if row != 2:
            c.shaded_rect(22 + dx, 21 + dy, 25 + dx, 32 + dy, MASK_G)
        if row != 1:
            c.shaded_rect(38 + dx, 21 + dy, 41 + dx, 32 + dy, MASK_G)
        for x in range(26 + dx, 38 + dx):
            ln: int = 21 + dy + ((x * 5) % 3)
            c.rect(x, 21 + dy, x, ln, MASK_G[1] if x % 2 == 0 else MASK_G[2])
    if variant == "archivist":
        c.shaded_rect(19 + dx, 28 + dy, 21 + dx, 39 + dy, MASK_G)
        c.rect(19 + dx, 37 + dy, 21 + dx, 38 + dy, MASK_B[1])
    elif variant == "braided_crown":
        c.shaded_rect(21 + dx, 12 + dy, 42 + dx, 15 + dy, MASK_G)
        c.rect(24 + dx, 13 + dy, 39 + dx, 14 + dy, MASK_B[0])
    elif variant == "windswept_crop":
        c.shaded_rect(20 + dx, 14 + dy, 43 + dx, 18 + dy, MASK_G, corner=1)
        c.rect(41 + dx, 15 + dy, 44 + dx, 17 + dy, MASK_G[0])
    elif variant == "twin_ribbons":
        c.shaded_rect(19 + dx, 22 + dy, 21 + dx, 37 + dy, MASK_G)
        c.shaded_rect(42 + dx, 22 + dy, 44 + dx, 37 + dy, MASK_G)
        c.rect(19 + dx, 23 + dy, 21 + dx, 25 + dy, MASK_B[0])
        c.rect(42 + dx, 23 + dy, 44 + dx, 25 + dy, MASK_B[0])
    elif variant == "silver_cascade":
        c.shaded_rect(20 + dx, 21 + dy, 23 + dx, 41 + dy, MASK_G)
        c.shaded_rect(40 + dx, 21 + dy, 43 + dx, 41 + dy, MASK_G)
        c.rect(30 + dx, 15 + dy, 33 + dx, 17 + dy, MASK_B[0])
    c.outline()
    return c


def _draw_hat_cell(variant: str, row: int, col: int) -> GridCanvas:
    c = GridCanvas(64, 64)
    dx, dy, _, _ = _anim_offsets(row, col)
    if variant == "beret":
        c.shaded_rect(19 + dx, 8 + dy, 40 + dx, 14 + dy, MASK_R, corner=3)
        c.rect(28 + dx, 6 + dy, 29 + dx, 7 + dy, MASK_R[1])
        c.shaded_rect(22 + dx, 15 + dy, 39 + dx, 16 + dy, MASK_G)
        c.rect(35 + dx, 11 + dy, 36 + dx, 12 + dy, MASK_B[0])
    elif variant == "witch_brim":
        c.shaded_rect(16 + dx, 14 + dy, 47 + dx, 16 + dy, MASK_R, corner=1)
        c.shaded_rect(24 + dx, 7 + dy, 39 + dx, 14 + dy, MASK_R, corner=2)
        c.shaded_rect(28 + dx, 3 + dy, 35 + dx, 7 + dy, MASK_R, corner=1)
        c.rect(24 + dx, 12 + dy, 39 + dx, 13 + dy, MASK_G[1])
        c.rect(31 + dx, 12 + dy, 32 + dx, 13 + dy, MASK_B[0])
    elif variant == "brass_goggles":
        c.rect(22 + dx, 15 + dy, 41 + dx, 17 + dy, MASK_G[1])
        c.shaded_rect(24 + dx, 12 + dy, 30 + dx, 16 + dy, METAL, corner=1)
        c.shaded_rect(33 + dx, 12 + dy, 39 + dx, 16 + dy, METAL, corner=1)
        c.rect(26 + dx, 13 + dy, 28 + dx, 15 + dy, MASK_B[0])
        c.rect(35 + dx, 13 + dy, 37 + dx, 15 + dy, MASK_B[0])
    elif variant == "laurel_circlet":
        c.rect(22 + dx, 14 + dy, 41 + dx, 16 + dy, MASK_G[1])
        c.rect(20 + dx, 11 + dy, 23 + dx, 15 + dy, MASK_G[0])
        c.rect(40 + dx, 11 + dy, 43 + dx, 15 + dy, MASK_G[0])
        c.rect(30 + dx, 12 + dy, 33 + dx, 15 + dy, MASK_B[0])
    elif variant == "lantern_hood":
        c.shaded_rect(20 + dx, 10 + dy, 43 + dx, 20 + dy, MASK_R, corner=3)
        c.rect(20 + dx, 18 + dy, 43 + dx, 21 + dy, MASK_G[1])
        c.rect(30 + dx, 12 + dy, 33 + dx, 14 + dy, MASK_B[0])
    else:  # archivist_crown
        c.shaded_rect(23 + dx, 10 + dy, 40 + dx, 16 + dy, MASK_G)
        c.rect(24 + dx, 6 + dy, 26 + dx, 10 + dy, MASK_G[0])
        c.rect(30 + dx, 5 + dy, 33 + dx, 10 + dy, MASK_G[0])
        c.rect(37 + dx, 6 + dy, 39 + dx, 10 + dy, MASK_G[0])
        c.rect(31 + dx, 11 + dy, 32 + dx, 14 + dy, MASK_B[0])
    c.outline()
    return c


def _draw_cloak_cell(variant: str, row: int, col: int) -> GridCanvas:
    c = GridCanvas(64, 64)
    dx, dy, stride, arm_raise = _anim_offsets(row, col)
    sway: int = (1 if col == 1 else (-2 if col == 3 else 0))
    if variant == "wisp_wings":
        for side in (-1, 1):
            for y in range(26 + dy, 48 + dy):
                wing_x: int = 32 + dx + side * (8 + (48 - y) // 2 + (1 if col == 2 else 0))
                x0: int = min(32 + dx + side * 6, wing_x)
                x1: int = max(32 + dx + side * 6, wing_x)
                for x in range(x0, x1 + 1):
                    col_px: Color = MASK_B[0] if (x + y) % 5 == 0 else MASK_G[1]
                    c.set(x, y, col_px)
        c.shaded_rect(26 + dx, 33 + dy, 37 + dx, 36 + dy, MASK_R)
    else:
        max_y: int = 56 if variant == "ember_shawl" else 61
        for y in range(33 + dy, max_y + dy):
            hw: int = 9 + (y - 33) // 4 + (stride // 2)
            x0: int = 32 + dx - hw + sway
            x1: int = 31 + dx + hw + sway
            for x in range(x0, x1 + 1):
                if x <= x0:
                    col_px = MASK_R[0]
                elif x >= x1 - 1 or (x - x0) % 6 == 5:
                    col_px = MASK_R[2]
                else:
                    col_px = MASK_R[1]
                if y >= max_y + dy - 2:
                    col_px = MASK_G[1] if y == max_y + dy - 2 else MASK_G[2]
                if variant == "star_cape" and (x * 3 + y * 5) % 19 == 0:
                    col_px = MASK_B[0]
                elif variant == "phase_veil" and (x + y) % 8 == 0:
                    col_px = MASK_G[0]
                c.set(x, y, col_px)
        c.shaded_rect(24 + dx, 31 + dy + arm_raise // 4, 39 + dx, 33 + dy + arm_raise // 4, MASK_G)
        c.rect(24 + dx, 32 + dy, 25 + dx, 33 + dy, MASK_B[1])
        c.rect(38 + dx, 32 + dy, 39 + dx, 33 + dy, MASK_B[1])
    c.outline()
    return c


def _draw_weapon_cell(variant: str, row: int, col: int) -> GridCanvas:
    c = GridCanvas(64, 64)
    dx, dy, _, arm_raise = _anim_offsets(row, col)
    wx: int = 20 if row == 1 else (42 if row in (0, 2) else 40)
    wx += dx
    top_y: int = 12 + dy + arm_raise
    bot_y: int = 58 + dy + arm_raise // 2
    if variant == "quarry_maul":
        c.rect(wx, top_y + 4, wx + 2, bot_y, WOOD[0])
        c.shaded_rect(wx - 4, top_y, wx + 6, top_y + 8, METAL)
        c.rect(wx - 2, top_y + 2, wx + 4, top_y + 5, MASK_R[1])
        c.rect(wx, top_y + 3, wx + 2, top_y + 4, MASK_B[0])
    elif variant == "chronicle_hook":
        c.rect(wx, top_y + 6, wx + 1, bot_y, METAL[1])
        c.rect(wx - 4, top_y + 2, wx + 4, top_y + 5, MASK_G[1])
        c.rect(wx - 5, top_y + 5, wx - 3, top_y + 9, MASK_B[0])
    elif variant == "storm_rod":
        c.rect(wx, top_y + 6, wx + 1, bot_y, METAL[0])
        c.rect(wx - 2, top_y + 2, wx + 3, top_y + 7, MASK_G[1])
        c.shaded_rect(wx - 1, top_y - 3, wx + 2, top_y + 2, MASK_B, corner=1)
    elif variant == "gust_wand":
        c.rect(wx, top_y + 6, wx + 1, bot_y, WOOD[1])
        c.rect(wx - 3, top_y + 4, wx + 4, top_y + 6, MASK_G[0])
        c.shaded_rect(wx - 2, top_y, wx + 3, top_y + 4, MASK_B, corner=1)
    else:  # relic_staff
        c.rect(wx, top_y + 4, wx + 1, bot_y, WOOD[0])
        c.rect(wx, bot_y - 3, wx + 1, bot_y, METAL[1])
        c.rect(wx, top_y + 26, wx + 1, top_y + 29, MASK_G[1])
        c.rect(wx - 2, top_y, wx + 3, top_y + 2, MASK_G[1])
        c.shaded_rect(wx - 1, top_y - 6, wx + 2, top_y, MASK_B, corner=1)
        c.set(wx - 1, top_y - 5, WHITE)
    c.outline()
    return c


def _draw_aura_cell(variant: str, row: int, col: int) -> GridCanvas:
    c = GridCanvas(64, 64)
    dx, dy, _, _ = _anim_offsets(row, col)
    spread: int = 3 if col == 2 else (4 if col == 3 else 0)
    pts: List[Tuple[int, int, Color]] = []
    if variant == "fireflies":
        pts = [(16, 26, MASK_B[0]), (47, 22, MASK_G[0]), (14, 46, MASK_G[1]), (49, 44, MASK_B[1]), (31, 10, MASK_B[0])]
    elif variant == "storm_sparks":
        pts = [(15, 24, MASK_B[0]), (48, 28, MASK_B[0]), (18, 44, MASK_G[0]), (46, 48, MASK_B[0]), (32, 8, MASK_B[1])]
    elif variant == "frost_halo":
        for a in range(8):
            px: int = 32 + int([0, 12, 16, 12, 0, -12, -16, -12][a])
            py: int = 34 + int([-24, -18, 0, 18, 22, 18, 0, -18][a])
            pts.append((px, py, MASK_B[0] if a % 2 == 0 else MASK_G[0]))
    elif variant == "ember_ring":
        pts = [(17, 52, MASK_R[0]), (24, 56, MASK_B[0]), (40, 56, MASK_R[0]), (47, 52, MASK_B[0]), (16, 36, MASK_R[1]), (48, 36, MASK_R[1])]
    else:  # astral_sigil
        pts = [(14, 18, MASK_B[0]), (50, 18, MASK_B[0]), (14, 50, MASK_G[0]), (50, 50, MASK_G[0]), (32, 7, MASK_R[0])]
    for px, py, col_px in pts:
        sx: int = px + dx + (-spread if px < 32 else spread)
        sy: int = py + dy - (1 if col == 1 else 0)
        c.rect(sx - 1, sy, sx + 1, sy, col_px)
        c.rect(sx, sy - 1, sx, sy + 1, col_px)
        c.set(sx, sy, WHITE if col == 2 else col_px)
    c.outline()
    return c


def _draw_pet_cell(variant: str, row: int, col: int) -> GridCanvas:
    c = GridCanvas(32, 32)
    hop_y: int = -2 if col == 1 else (-1 if col == 2 else 0)
    dx: int = -1 if row == 1 else (1 if row == 2 else 0)
    bx: int = 11 + dx
    by: int = 16 + hop_y
    if variant == "lantern_wisp":
        c.shaded_rect(bx, by, bx + 9, by + 10, MASK_B, corner=3)
        c.rect(bx + 2, by + 2, bx + 7, by + 8, MASK_G[0])
        c.rect(bx + 3, by - 2, bx + 6, by, METAL[0])
    elif variant == "moss_beetle":
        c.shaded_rect(bx - 1, by + 4, bx + 10, by + 13, MASK_G, corner=2)
        c.rect(bx + 2, by + 5, bx + 7, by + 7, MASK_B[0])
        c.rect(bx, by + 13, bx + 2, by + 14, OUTLINE)
        c.rect(bx + 7, by + 13, bx + 9, by + 14, OUTLINE)
    elif variant == "ember_fox":
        c.shaded_rect(bx, by + 4, bx + 9, by + 13, MASK_R, corner=2)
        c.rect(bx, by + 1, bx + 2, by + 4, MASK_R[0])
        c.rect(bx + 7, by + 1, bx + 9, by + 4, MASK_R[0])
        c.rect(bx + 9, by + 8, bx + 13, by + 11, MASK_G[0])
    elif variant == "frost_owl":
        c.shaded_rect(bx + 1, by + 2, bx + 8, by + 13, MASK_G, corner=2)
        c.rect(bx + 2, by + 6, bx + 7, by + 10, MASK_B[0])
        c.rect(bx, by + 1, bx + 2, by + 2, MASK_B[0])
        c.rect(bx + 7, by + 1, bx + 9, by + 2, MASK_B[0])
    else:  # astral_cat
        c.shaded_rect(bx + 1, by + 3, bx + 8, by + 13, MASK_R, corner=2)
        c.rect(bx + 1, by, bx + 2, by + 3, MASK_R[0])
        c.rect(bx + 7, by, bx + 8, by + 3, MASK_R[0])
        c.rect(bx + 9, by + 6, bx + 12, by + 11, MASK_B[0])
    if row == 0:
        c.set(bx + 3, by + 5, WHITE)
        c.set(bx + 6, by + 5, WHITE)
    elif row == 1:
        c.set(bx + 2, by + 5, WHITE)
    elif row == 2:
        c.set(bx + 7, by + 5, WHITE)
    c.outline()
    c.rect(bx + 2, 31, bx + 7, 31, OUTLINE)
    return c


def _draw_frame_emblem(variant: str) -> GridCanvas:
    c = GridCanvas(32, 32)
    palettes: Dict[str, Tuple[Color, Color, Color]] = {
        "guild_oak": ((166, 122, 68, 255), (218, 178, 108, 255), (68, 108, 158, 255)),
        "brass_astrolabe": ((196, 152, 66, 255), (242, 212, 120, 255), (96, 198, 186, 255)),
        "storm_crest": ((72, 134, 188, 255), (168, 232, 248, 255), (246, 218, 104, 255)),
        "frostglass": ((124, 196, 228, 255), (222, 248, 255, 255), (164, 138, 224, 255)),
        "twilight_crown": ((104, 72, 158, 255), (244, 184, 98, 255), (252, 236, 168, 255)),
    }
    border, hi, gem = palettes[variant]
    c.rect(2, 2, 29, 29, border)
    c.rect(4, 4, 27, 27, (30, 26, 40, 255))
    c.rect(2, 2, 29, 3, hi)
    c.rect(2, 2, 3, 29, hi)
    c.rect(1, 1, 5, 5, hi)
    c.rect(26, 1, 30, 5, hi)
    c.rect(1, 26, 5, 30, hi)
    c.rect(26, 26, 30, 30, hi)
    c.rect(11, 10, 20, 21, border)
    c.rect(13, 12, 18, 19, gem)
    c.set(14, 13, WHITE)
    c.outline()
    return c


SHEET_MANIFEST: List[Tuple[str, str, str]] = [
    ("spr_body_base.png", "body", "base"),
    ("spr_body_scholar_robe.png", "body", "scholar_robe"),
    ("spr_body_ranger_garb.png", "body", "ranger_garb"),
    ("spr_body_lantern_keeper.png", "body", "lantern_keeper"),
    ("spr_body_astral_novice.png", "body", "astral_novice"),
    ("spr_armor_guild.png", "armor", "guild"),
    ("spr_armor_bastion_plate.png", "armor", "bastion_plate"),
    ("spr_armor_aqueduct_coat.png", "armor", "aqueduct_coat"),
    ("spr_armor_frostglass_mail.png", "armor", "frostglass_mail"),
    ("spr_armor_starlight_mantle.png", "armor", "starlight_mantle"),
    ("spr_hair_archivist.png", "hair", "archivist"),
    ("spr_hair_braided_crown.png", "hair", "braided_crown"),
    ("spr_hair_windswept_crop.png", "hair", "windswept_crop"),
    ("spr_hair_twin_ribbons.png", "hair", "twin_ribbons"),
    ("spr_hair_silver_cascade.png", "hair", "silver_cascade"),
    ("spr_hat_beret.png", "hat", "beret"),
    ("spr_hat_witch_brim.png", "hat", "witch_brim"),
    ("spr_hat_brass_goggles.png", "hat", "brass_goggles"),
    ("spr_hat_laurel_circlet.png", "hat", "laurel_circlet"),
    ("spr_hat_lantern_hood.png", "hat", "lantern_hood"),
    ("spr_hat_archivist_crown.png", "hat", "archivist_crown"),
    ("spr_cloak_traveler.png", "cloak", "traveler"),
    ("spr_cloak_phase_veil.png", "cloak", "phase_veil"),
    ("spr_cloak_ember_shawl.png", "cloak", "ember_shawl"),
    ("spr_cloak_wisp_wings.png", "cloak", "wisp_wings"),
    ("spr_cloak_star_cape.png", "cloak", "star_cape"),
    ("spr_weapon_relic_staff.png", "weapon", "relic_staff"),
    ("spr_weapon_gust_wand.png", "weapon", "gust_wand"),
    ("spr_weapon_chronicle_hook.png", "weapon", "chronicle_hook"),
    ("spr_weapon_storm_rod.png", "weapon", "storm_rod"),
    ("spr_weapon_quarry_maul.png", "weapon", "quarry_maul"),
    ("spr_aura_fireflies.png", "aura", "fireflies"),
    ("spr_aura_storm_sparks.png", "aura", "storm_sparks"),
    ("spr_aura_frost_halo.png", "aura", "frost_halo"),
    ("spr_aura_ember_ring.png", "aura", "ember_ring"),
    ("spr_aura_astral_sigil.png", "aura", "astral_sigil"),
]

PET_MANIFEST: List[Tuple[str, str]] = [
    ("pet_lantern_wisp.png", "lantern_wisp"),
    ("pet_moss_beetle.png", "moss_beetle"),
    ("pet_ember_fox.png", "ember_fox"),
    ("pet_frost_owl.png", "frost_owl"),
    ("pet_astral_cat.png", "astral_cat"),
]

FRAME_MANIFEST: List[Tuple[str, str]] = [
    ("frame_guild_oak.png", "guild_oak"),
    ("frame_brass_astrolabe.png", "brass_astrolabe"),
    ("frame_storm_crest.png", "storm_crest"),
    ("frame_frostglass.png", "frostglass"),
    ("frame_twilight_crown.png", "twilight_crown"),
]

PROP_MANIFEST: List[Tuple[str, str, str]] = [
    ("prop_woven_guild_rug.png", "FLOOR_RUG", "woven_guild_rug"),
    ("prop_archive_rug_crimson.png", "FLOOR_RUG", "archive_rug_crimson"),
    ("prop_conservatory_moss_mat.png", "FLOOR_RUG", "conservatory_moss_mat"),
    ("prop_astral_runner_indigo.png", "FLOOR_RUG", "astral_runner_indigo"),
    ("prop_hearthside_braided_rug.png", "FLOOR_RUG", "hearthside_braided_rug"),
    ("prop_frostglass_weave_carpet.png", "FLOOR_RUG", "frostglass_weave_carpet"),
    ("prop_surveyor_compass_mat.png", "FLOOR_RUG", "surveyor_compass_mat"),
    ("prop_velvet_reading_runner.png", "FLOOR_RUG", "velvet_reading_runner"),
    ("prop_oak_study_desk.png", "SOLID_FURNITURE", "oak_study_desk"),
    ("prop_relic_bookshelf.png", "SOLID_FURNITURE", "relic_bookshelf"),
    ("prop_guild_oak_chair.png", "SOLID_FURNITURE", "guild_oak_chair"),
    ("prop_cartographer_table.png", "SOLID_FURNITURE", "cartographer_table"),
    ("prop_tea_side_table.png", "SOLID_FURNITURE", "tea_side_table"),
    ("prop_scroll_cubby_rack.png", "SOLID_FURNITURE", "scroll_cubby_rack"),
    ("prop_alchemist_apothecary.png", "SOLID_FURNITURE", "alchemist_apothecary"),
    ("prop_padded_reading_bench.png", "SOLID_FURNITURE", "padded_reading_bench"),
    ("prop_potted_fern_planter.png", "SOLID_FURNITURE", "potted_fern_planter"),
    ("prop_archive_supply_chest.png", "SOLID_FURNITURE", "archive_supply_chest"),
    ("prop_guild_crest_banner.png", "WALL_DECOR", "guild_crest_banner"),
    ("prop_framed_rift_map.png", "WALL_DECOR", "framed_rift_map"),
    ("prop_botanical_herb_rack.png", "WALL_DECOR", "botanical_herb_rack"),
    ("prop_astrolabe_wall_clock.png", "WALL_DECOR", "astrolabe_wall_clock"),
    ("prop_frostglass_mirror.png", "WALL_DECOR", "frostglass_mirror"),
    ("prop_pressed_leaf_frame.png", "WALL_DECOR", "pressed_leaf_frame"),
    ("prop_chronicle_tapestry.png", "WALL_DECOR", "chronicle_tapestry"),
    ("prop_hearth_brazier.png", "WARM_LIGHT", "hearth_brazier"),
    ("prop_brass_wall_lantern.png", "WARM_LIGHT", "brass_wall_lantern"),
    ("prop_conservatory_lamp.png", "WARM_LIGHT", "conservatory_lamp"),
    ("prop_amber_candelabra.png", "WARM_LIGHT", "amber_candelabra"),
    ("prop_starlight_orrery_orb.png", "WARM_LIGHT", "starlight_orrery_orb"),
    ("prop_copper_desk_candle.png", "WARM_LIGHT", "copper_desk_candle"),
    ("prop_hearth_stone_fireplace.png", "WARM_LIGHT", "hearth_stone_fireplace"),
]


def _prop_palette(variant: str) -> Tuple[Ramp, Ramp, Color]:
    palettes: Dict[str, Tuple[Ramp, Ramp, Color]] = {
        "woven_guild_rug": (((148, 86, 62, 255), (120, 66, 46, 255), (90, 48, 34, 255)), ((220, 184, 112, 255), (186, 148, 84, 255), (144, 110, 62, 255)), (76, 128, 168, 255)),
        "archive_rug_crimson": (((174, 58, 56, 255), (138, 40, 42, 255), (98, 26, 30, 255)), ((236, 198, 118, 255), (196, 158, 88, 255), (150, 118, 62, 255)), (250, 230, 170, 255)),
        "conservatory_moss_mat": (((94, 148, 92, 255), (70, 118, 70, 255), (48, 86, 50, 255)), ((164, 198, 124, 255), (130, 164, 96, 255), (96, 124, 70, 255)), (222, 240, 174, 255)),
        "astral_runner_indigo": (((74, 72, 138, 255), (54, 52, 110, 255), (38, 36, 82, 255)), ((178, 152, 224, 255), (138, 114, 186, 255), (102, 82, 146, 255)), (248, 226, 138, 255)),
        "hearthside_braided_rug": (((184, 112, 68, 255), (146, 86, 50, 255), (110, 62, 36, 255)), ((228, 180, 126, 255), (192, 144, 96, 255), (150, 108, 70, 255)), (204, 78, 54, 255)),
        "frostglass_weave_carpet": (((104, 166, 198, 255), (78, 132, 164, 255), (56, 98, 128, 255)), ((206, 238, 248, 255), (168, 208, 226, 255), (132, 172, 194, 255)), (178, 156, 228, 255)),
        "surveyor_compass_mat": (((92, 118, 148, 255), (68, 92, 118, 255), (48, 68, 90, 255)), ((216, 178, 104, 255), (180, 144, 80, 255), (140, 108, 58, 255)), (118, 214, 202, 255)),
        "velvet_reading_runner": (((126, 68, 112, 255), (96, 48, 86, 255), (68, 34, 62, 255)), ((218, 184, 122, 255), (180, 146, 92, 255), (138, 108, 66, 255)), (246, 216, 156, 255)),
    }
    return palettes.get(variant, (WOOD, METAL, (242, 198, 108, 255)))


def _draw_prop_cell(layer: str, variant: str) -> GridCanvas:
    c = GridCanvas(64, 64)
    if layer == "FLOOR_RUG":
        main_r, trim_r, gem = _prop_palette(variant)
        c.shaded_rect(6, 14, 57, 50, main_r, corner=2)
        c.shaded_rect(10, 18, 53, 46, trim_r, corner=1)
        c.shaded_rect(13, 21, 50, 43, main_r, corner=1)
        c.rect(28, 28, 35, 35, gem)
        for fx in range(8, 56, 4):
            c.rect(fx, 12, fx + 1, 13, trim_r[0])
            c.rect(fx, 51, fx + 1, 52, trim_r[1])
        c.outline()
        return c

    if layer == "WALL_DECOR":
        brass: Ramp = ((222, 186, 106, 255), (186, 148, 76, 255), (138, 104, 52, 255))
        if variant in ("guild_crest_banner", "chronicle_tapestry"):
            cloth: Ramp = ((156, 56, 58, 255), (122, 40, 44, 255), (86, 26, 30, 255)) if variant == "guild_crest_banner" else ((68, 92, 138, 255), (50, 70, 110, 255), (36, 50, 82, 255))
            c.shaded_rect(14, 8, 49, 12, brass)
            c.shaded_rect(18, 13, 45, 48, cloth)
            c.rect(26, 22, 37, 34, brass[0])
            c.rect(29, 25, 34, 31, (108, 206, 196, 255))
        elif variant in ("astrolabe_wall_clock", "frostglass_mirror"):
            rim: Ramp = brass if variant == "astrolabe_wall_clock" else ((136, 198, 224, 255), (96, 158, 188, 255), (68, 118, 146, 255))
            face: Color = (238, 226, 198, 255) if variant == "astrolabe_wall_clock" else (194, 240, 252, 255)
            c.shaded_rect(18, 12, 45, 42, rim, corner=6)
            c.rect(22, 16, 41, 38, face)
            c.rect(31, 20, 32, 28, OUTLINE)
            c.rect(31, 27, 38, 28, OUTLINE)
        else:
            frame_c: Ramp = WOOD
            c.shaded_rect(12, 12, 51, 42, frame_c, corner=1)
            c.rect(16, 16, 47, 38, (226, 212, 182, 255))
            leaf: Color = (76, 146, 82, 255) if variant != "framed_rift_map" else (186, 88, 62, 255)
            c.rect(22, 22, 41, 32, leaf)
            c.rect(28, 24, 35, 30, (108, 196, 184, 255))
        c.outline()
        return c

    if layer == "WARM_LIGHT":
        flame_hi: Color = (255, 242, 168, 255)
        flame_mid: Color = (252, 168, 68, 255)
        if variant == "conservatory_lamp":
            flame_mid = (118, 238, 198, 255)
        elif variant == "starlight_orrery_orb":
            flame_mid = (144, 188, 255, 255)
        brass = ((222, 186, 106, 255), (186, 148, 76, 255), (138, 104, 52, 255))
        if variant == "hearth_stone_fireplace":
            stone: Ramp = ((132, 128, 138, 255), (102, 98, 108, 255), (72, 68, 78, 255))
            c.shaded_rect(10, 18, 53, 62, stone, corner=2)
            c.shaded_rect(8, 14, 55, 20, WOOD)
            c.rect(20, 36, 43, 58, (34, 24, 28, 255))
            c.rect(24, 44, 39, 55, flame_mid)
            c.rect(28, 40, 35, 52, flame_hi)
        elif variant == "brass_wall_lantern":
            c.shaded_rect(26, 10, 37, 16, brass)
            c.shaded_rect(22, 16, 41, 38, brass, corner=2)
            c.rect(25, 20, 38, 34, flame_mid)
            c.rect(28, 23, 35, 31, flame_hi)
        else:
            c.shaded_rect(26, 42, 37, 62, METAL)
            c.shaded_rect(20, 34, 43, 44, brass, corner=2)
            c.rect(24, 22, 39, 35, flame_mid)
            c.rect(28, 18, 35, 31, flame_hi)
        c.outline()
        c.rect(24, 63, 39, 63, OUTLINE)
        return c

    # SOLID_FURNITURE
    fabric: Ramp = ((136, 62, 62, 255), (104, 44, 46, 255), (76, 30, 34, 255))
    if variant in ("relic_bookshelf", "scroll_cubby_rack", "alchemist_apothecary"):
        c.shaded_rect(14, 10, 49, 62, WOOD, corner=1)
        for sy in (18, 32, 46):
            c.rect(18, sy, 45, sy + 2, WOOD[2])
            for bx in range(19, 44, 5):
                col_bk: Color = (168, 72, 66, 255) if bx % 2 == 1 else (76, 142, 152, 255)
                if variant == "scroll_cubby_rack":
                    col_bk = (232, 214, 174, 255)
                elif variant == "alchemist_apothecary":
                    col_bk = (98, 212, 176, 255) if bx % 2 == 1 else (178, 126, 224, 255)
                c.rect(bx, sy - 6, bx + 3, sy - 1, col_bk)
    elif variant == "potted_fern_planter":
        pot: Ramp = ((176, 98, 66, 255), (142, 74, 48, 255), (106, 52, 34, 255))
        fern: Ramp = ((96, 178, 92, 255), (68, 142, 68, 255), (46, 104, 48, 255))
        c.shaded_rect(22, 42, 41, 62, pot, corner=2)
        c.shaded_rect(16, 20, 47, 42, fern, corner=4)
        c.shaded_rect(22, 12, 41, 32, fern, corner=3)
    elif variant in ("guild_oak_chair", "padded_reading_bench"):
        x0, x1 = (20, 43) if variant == "guild_oak_chair" else (12, 51)
        c.shaded_rect(x0, 22, x1, 42, WOOD, corner=1)
        c.shaded_rect(x0 - 1, 40, x1 + 1, 50, fabric, corner=1)
        c.rect(x0 + 2, 50, x0 + 5, 62, WOOD[2])
        c.rect(x1 - 5, 50, x1 - 2, 62, WOOD[2])
    elif variant == "archive_supply_chest":
        c.shaded_rect(16, 30, 47, 60, WOOD, corner=2)
        c.shaded_rect(16, 30, 47, 36, METAL)
        c.rect(29, 36, 34, 44, (226, 188, 96, 255))
    else:  # oak_study_desk, cartographer_table, tea_side_table
        x0, x1 = (20, 43) if variant == "tea_side_table" else (12, 51)
        c.shaded_rect(x0, 28, x1, 42, WOOD, corner=1)
        c.rect(x0 + 2, 42, x0 + 6, 62, WOOD[2])
        c.rect(x1 - 6, 42, x1 - 2, 62, WOOD[2])
        c.rect(x0 + 6, 30, x0 + 14, 37, (236, 224, 194, 255))
        c.rect(x1 - 12, 29, x1 - 8, 36, (108, 192, 182, 255))
    c.outline()
    c.rect(24, 63, 39, 63, OUTLINE)
    return c


def _draw_sheet_cell(slot: str, variant: str, row: int, col: int) -> GridCanvas:
    if slot == "body":
        return _draw_body_cell(variant, row, col)
    if slot == "armor":
        return _draw_armor_cell(variant, row, col)
    if slot == "hair":
        return _draw_hair_cell(variant, row, col)
    if slot == "hat":
        return _draw_hat_cell(variant, row, col)
    if slot == "cloak":
        return _draw_cloak_cell(variant, row, col)
    if slot == "weapon":
        return _draw_weapon_cell(variant, row, col)
    return _draw_aura_cell(variant, row, col)


def generate_phase3_assets(root: Path) -> Tuple[int, List[str]]:
    sheets_dir: Path = root / "assets" / "sprites" / "sheets"
    pets_dir: Path = root / "assets" / "sprites" / "pets"
    frames_dir: Path = root / "assets" / "sprites" / "frames"
    count: int = 0
    errors: List[str] = []

    for filename, slot, variant in SHEET_MANIFEST:
        sheet = GridCanvas(256, 256)
        for row in range(4):
            for col in range(4):
                cell = _draw_sheet_cell(slot, variant, row, col)
                if slot == "body" and (cell.get(31, 63)[3] == 0 or cell.get(32, 63)[3] == 0):
                    errors.append(f"{filename}: row {row} col {col} missing foot pivot at y=63")
                sheet.blit_cell(cell, col, row)
        write_rgba_png(sheets_dir / filename, 256, 256, sheet.buf)
        count += 1

    for filename, variant in PET_MANIFEST:
        sheet = GridCanvas(128, 128)
        for row in range(4):
            for col in range(4):
                cell = _draw_pet_cell(variant, row, col)
                sheet.blit_cell(cell, col, row)
        write_rgba_png(pets_dir / filename, 128, 128, sheet.buf)
        count += 1

    for filename, variant in FRAME_MANIFEST:
        emblem = _draw_frame_emblem(variant)
        write_rgba_png(frames_dir / filename, 32, 32, emblem.buf)
        count += 1

    props_dir: Path = root / "assets" / "sprites" / "props"
    for filename, layer, variant in PROP_MANIFEST:
        prop_canvas = _draw_prop_cell(layer, variant)
        write_rgba_png(props_dir / filename, 64, 64, prop_canvas.buf)
        count += 1

    return count, errors

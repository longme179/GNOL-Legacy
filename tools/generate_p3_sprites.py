#!/usr/bin/env python3
"""GNOL Legacy - Phase 3/4 hand-drawn-grade spritesheet, pet, frame & prop generator.

Pure Python 3 standard library only. Uses ``pixel_art_primitives.ArtCanvas``
and is imported by ``tools/generate_placeholders.py``.
Generates:
  * 36 x 256x256 RGBA 4x4 Paper-Doll sheets into ``assets/sprites/sheets/``
  * 5  x 128x128 RGBA 4x4 Pet follower sheets into ``assets/sprites/pets/``
  * 5  x 32x32   RGBA Title Frame emblems into ``assets/sprites/frames/``
  * 32 x 64x64   RGBA Hideout Furniture/Decor/Light props into ``assets/sprites/props/``
"""
from __future__ import annotations

import math
from pathlib import Path
from typing import Dict, List, Sequence, Tuple

from pixel_art_primitives import (
    BLUSH,
    BRASS_4,
    CREAM,
    MASK_B,
    MASK_B4,
    MASK_G,
    MASK_G4,
    MASK_R,
    MASK_R4,
    METAL,
    METAL_4,
    MOUTH,
    OUTLINE,
    OUTLINE_SOFT,
    SKIN,
    SKIN_4,
    TRANSPARENT,
    WHITE,
    WOOD,
    WOOD_4,
    ArtCanvas,
    Color,
    Ramp3,
    Ramp4,
    write_rgba_png,
)

# Muted natural body cloth/leather ramps (0 dyed pixels under shader)
BODY_PALETTES: Dict[str, Tuple[Ramp3, Ramp3, Ramp3]] = {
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


def _pose_params(row: int, col: int) -> Tuple[int, int, int, int, int]:
    """Return (dx, dy, stride, arm_raise, sway) for S/W/E/N x idle/walk/action/hit."""
    dx: int = -1 if row == 1 else (1 if row == 2 else 0)
    dy: int = -1 if col == 1 else (1 if col == 3 else 0)
    stride: int = 2 if col == 1 else (1 if col == 2 else 0)
    arm_raise: int = -5 if col == 2 else (-2 if col == 3 else (-1 if col == 1 else 0))
    sway: int = 0
    if col == 1:
        sway = 1 if row != 2 else -1
    elif col == 2:
        dx += -1 if row == 1 else (1 if row == 2 else 0)
        sway = 2 if row != 2 else -2
    elif col == 3:
        dx += 2 if row == 1 else (-2 if row == 2 else 0)
        sway = -2 if row != 2 else 2
    return dx, dy, stride, arm_raise, sway


# --------------------------------------------------------------------------- #
# Paper-Doll 64x64 Cell Painters
# --------------------------------------------------------------------------- #
def draw_body_cell(variant: str, row: int, col: int, dye_mask: bool = False) -> ArtCanvas:
    c = ArtCanvas(64, 64)
    if dye_mask:
        tunic: Sequence[Color] = MASK_R4
        pants: Sequence[Color] = MASK_G4
        boots: Sequence[Color] = MASK_B4
    else:
        tunic, pants, boots = BODY_PALETTES[variant]

    dx, dy, stride, arm_raise, _ = _pose_params(row, col)
    cx: float = 31.5 + dx
    cy: float = 23.0 + dy

    # Back-to-front: boots & legs (planted on y=63!)
    leg_l_x: float = 28.5 + dx - stride * 0.7
    leg_r_x: float = 34.5 + dx + stride * 0.7
    c.shaded_capsule(leg_l_x, 48 + dy, leg_l_x, 58, 2.3, pants)
    c.shaded_capsule(leg_r_x, 48 + dy, leg_r_x, 58, 2.3, pants)
    # Boots with cuffed top & sturdy sole
    c.shaded_capsule(leg_l_x, 57, leg_l_x - 0.5, 62, 2.5, boots)
    c.shaded_capsule(leg_r_x, 57, leg_r_x + 0.5, 62, 2.5, boots)
    c.rect(int(round(leg_l_x)) - 2, 57, int(round(leg_l_x)) + 2, 57, OUTLINE_SOFT)
    c.rect(int(round(leg_r_x)) - 2, 57, int(round(leg_r_x)) + 2, 57, OUTLINE_SOFT)

    # Torso & variant silhouette details
    hip_y: int = 47 + dy
    if variant == "scholar_robe":
        c.shaded_polygon([(cx - 5, 34 + dy), (cx + 5, 34 + dy), (cx + 8, 55 + dy // 2), (cx - 8, 55 + dy // 2)], tunic)
        c.line(int(cx), 36 + dy, int(cx), 53 + dy // 2, pants[0])
    elif variant == "astral_novice":
        c.shaded_polygon([(cx - 5, 34 + dy), (cx + 5, 34 + dy), (cx + 7, 52 + dy // 2), (cx - 7, 52 + dy // 2)], tunic)
        c.rect(int(cx) - 4, 49 + dy // 2, int(cx) + 4, 50 + dy // 2, boots[0])
    else:
        c.shaded_polygon([(cx - 5.5, 34 + dy), (cx + 5.5, 34 + dy), (cx + 6.5, hip_y), (cx - 6.5, hip_y)], tunic)
    if variant == "ranger_garb":
        c.line(int(cx) - 3, 35 + dy, int(cx) + 2, 43 + dy, pants[0])
    elif variant == "lantern_keeper":
        c.rect(int(cx) - 3, 36 + dy, int(cx) + 3, 42 + dy, pants[1])

    # Belt + metal buckle
    c.shaded_rect(int(cx) - 6, 44 + dy, int(cx) + 6, 46 + dy, boots)
    c.shaded_rect(int(cx) - 1, 44 + dy, int(cx) + 1, 46 + dy, METAL_4)

    # Arms + hands
    l_hand_y: float = 44 + dy + arm_raise * (0.4 if row == 2 else 1.0)
    r_hand_y: float = 44 + dy + arm_raise * (0.4 if row == 1 else 1.0)
    c.shaded_capsule(cx - 5.5, 35 + dy, cx - 7.5 - (1 if col == 2 else 0), l_hand_y - 2, 1.8, tunic)
    c.shaded_capsule(cx + 5.5, 35 + dy, cx + 7.5 + (1 if col == 2 else 0), r_hand_y - 2, 1.8, tunic)
    c.shaded_ellipse(cx - 7.5 - (1 if col == 2 else 0), l_hand_y, 1.8, 1.8, SKIN_4)
    c.shaded_ellipse(cx + 7.5 + (1 if col == 2 else 0), r_hand_y, 1.8, 1.8, SKIN_4)

    # Neck & cozy chibi head
    c.rect(int(cx) - 2, 31 + dy, int(cx) + 2, 34 + dy, SKIN_4[3])
    if row in (0, 3):
        c.shaded_ellipse(cx - 8.0, cy + 1, 1.8, 2.2, SKIN_4)
        c.shaded_ellipse(cx + 8.0, cy + 1, 1.8, 2.2, SKIN_4)
    c.shaded_ellipse(cx, cy, 8.0, 7.6, SKIN_4)

    # Facial features (or back-of-head hair/cap when North row == 3)
    if row == 0:
        ey: int = int(round(cy)) + 1
        ex_l, ex_r = int(round(cx - 3)), int(round(cx + 3))
        c.rect(ex_l, ey - 1, ex_l + 1, ey + 1, OUTLINE)
        c.rect(ex_r - 1, ey - 1, ex_r, ey + 1, OUTLINE)
        c.set(ex_l, ey - 1, WHITE)
        c.set(ex_r - 1, ey - 1, WHITE)
        c.rect(ex_l - 2, ey + 2, ex_l - 1, ey + 2, BLUSH)
        c.rect(ex_r + 1, ey + 2, ex_r + 2, ey + 2, BLUSH)
        if col == 3:
            c.rect(int(cx), ey + 3, int(cx) + 1, ey + 4, MOUTH)
        else:
            c.rect(int(cx) - 1, ey + 3, int(cx) + 1, ey + 3, MOUTH)
    elif row == 1:
        ey = int(round(cy)) + 1
        ex = int(round(cx - 4))
        c.rect(ex, ey - 1, ex + 1, ey + 1, OUTLINE)
        c.set(ex, ey - 1, WHITE)
        c.set(ex + 2, ey + 2, BLUSH)
        c.rect(ex - 1, ey + 3, ex, ey + 3, MOUTH)
    elif row == 2:
        ey = int(round(cy)) + 1
        ex = int(round(cx + 4))
        c.rect(ex - 1, ey - 1, ex, ey + 1, OUTLINE)
        c.set(ex - 1, ey - 1, WHITE)
        c.set(ex - 2, ey + 2, BLUSH)
        c.rect(ex, ey + 3, ex + 1, ey + 3, MOUTH)
    else:
        c.shaded_ellipse(cx, cy - 0.5, 7.2, 6.6, tunic)
        c.line(int(cx) - 4, int(cy) + 2, int(cx) + 4, int(cy) + 2, OUTLINE_SOFT)

    c.outline()
    # Ground-contact sole connecting boots cleanly through pivot x=31..32, y=63
    c.rect(int(round(leg_l_x)) - 2, 63, int(round(leg_r_x)) + 2, 63, OUTLINE)
    c.rect(30, 63, 33, 63, OUTLINE)
    return c


def draw_armor_cell(variant: str, row: int, col: int) -> ArtCanvas:
    c = ArtCanvas(64, 64)
    dx, dy, _, arm_raise, sway = _pose_params(row, col)
    cx: float = 31.5 + dx
    py: float = 34.5 + dy + arm_raise * 0.35

    # Sculpted layered pauldrons (secondary G)
    pw: float = 4.6 if variant in ("bastion_plate", "frostglass_mail") else 3.8
    c.shaded_ellipse(cx - 7.5, py, pw, 2.8, MASK_G4)
    c.shaded_ellipse(cx + 7.5, py, pw, 2.8, MASK_G4)
    c.set(int(cx - 8), int(py), METAL_4[0])
    c.set(int(cx + 8), int(py), METAL_4[0])

    # Chestplate / coat silhouette (primary R)
    bot_y: float = 52.0 if variant in ("aqueduct_coat", "starlight_mantle") else 48.0
    c.shaded_polygon([(cx - 5.5, 34 + dy), (cx + 5.5, 34 + dy), (cx + 6.5 + sway * 0.3, bot_y + dy), (cx - 6.5 + sway * 0.3, bot_y + dy)], MASK_R4)

    if variant == "bastion_plate":
        c.shaded_polygon([(cx - 5, 35 + dy), (cx + 5, 35 + dy), (cx + 4, 43 + dy), (cx - 4, 43 + dy)], METAL_4)
        c.line(int(cx) - 3, 39 + dy, int(cx) + 3, 39 + dy, OUTLINE_SOFT)
        c.rect(int(cx) - 4, 44 + dy, int(cx) + 4, 46 + dy, MASK_G4[1])
    elif variant == "frostglass_mail":
        for sy in range(36 + dy, 46 + dy, 3):
            c.line(int(cx) - 4, sy, int(cx) + 4, sy, METAL_4[1])
        c.shaded_polygon([(cx, 35 + dy), (cx + 2.5, 40 + dy), (cx, 45 + dy), (cx - 2.5, 40 + dy)], MASK_B4)
    elif variant == "aqueduct_coat":
        c.shaded_polygon([(cx - 6, 42 + dy), (cx - 1, 42 + dy), (cx - 2 + sway * 0.4, 54 + dy), (cx - 7 + sway * 0.4, 54 + dy)], MASK_G4)
        c.shaded_polygon([(cx + 1, 42 + dy), (cx + 6, 42 + dy), (cx + 7 + sway * 0.4, 54 + dy), (cx + 2 + sway * 0.4, 54 + dy)], MASK_G4)
        c.set(int(cx) - 2, 37 + dy, BRASS_4[0])
        c.set(int(cx) - 2, 40 + dy, BRASS_4[0])
    elif variant == "starlight_mantle":
        c.shaded_polygon([(cx - 6, 33 + dy), (cx + 6, 33 + dy), (cx + 4, 38 + dy), (cx - 4, 38 + dy)], MASK_B4)
        c.line(int(cx) - 5, 48 + dy, int(cx) + 5, 48 + dy, MASK_G4[0])
    else:  # guild
        c.line(int(cx) - 5, 36 + dy, int(cx) - 5, 47 + dy, METAL_4[1])
        c.line(int(cx) + 5, 36 + dy, int(cx) + 5, 47 + dy, METAL_4[2])
        c.rect(int(cx) - 5, 44 + dy, int(cx) + 5, 45 + dy, MASK_G4[1])

    if row != 3:
        # Chest crest gem (accent B)
        c.rect(int(cx) - 1, 38 + dy, int(cx) + 1, 40 + dy, MASK_B4[1])
        c.set(int(cx), 39 + dy, MASK_B4[0])
    c.outline()
    return c


def draw_hair_cell(variant: str, row: int, col: int) -> ArtCanvas:
    c = ArtCanvas(64, 64)
    dx, dy, _, _, sway = _pose_params(row, col)
    cx: float = 31.5 + dx
    cy: float = 20.5 + dy

    # Crown hair volume (secondary G)
    c.shaded_ellipse(cx, cy - 3.0, 9.2, 5.2, MASK_G4)

    if row == 3:
        bot: float = 40.0 if variant in ("silver_cascade", "twin_ribbons") else 33.0
        back_ramp = (MASK_G4[1], MASK_G4[2], MASK_G4[2], MASK_G4[3])
        c.shaded_polygon([(cx - 8.5, 16 + dy), (cx + 8.5, 16 + dy), (cx + 9.2 + sway * 0.5, bot + dy), (cx - 9.2 + sway * 0.5, bot + dy)], back_ramp)
        for sx in range(-5, 6, 4):
            c.line(int(cx) + sx, 20 + dy, int(cx) + sx + sway // 2, int(bot) - 3 + dy, MASK_G4[3])
    else:
        if row != 2:
            c.shaded_capsule(cx - 8.0, 18 + dy, cx - 8.5 + sway * 0.4, 31 + dy, 2.3, MASK_G4, r_end=1.4)
        if row != 1:
            c.shaded_capsule(cx + 8.0, 18 + dy, cx + 8.5 + sway * 0.4, 31 + dy, 2.3, MASK_G4, r_end=1.4)
        # Sculpted bangs framing forehead
        for bx in range(-6, 7, 2):
            tip_y: float = 21.5 + dy + ((abs(bx) + (1 if col == 2 else 0)) % 3)
            c.shaded_capsule(cx + bx, 16.5 + dy, cx + bx + sway * 0.25, tip_y, 1.3, MASK_G4, r_end=0.7)

    # Variant signature hair silhouettes + accent ribbons/pins
    if variant == "archivist":
        c.shaded_bezier((cx - 8, 22 + dy), (cx - 11 + sway, 30 + dy), (cx - 9 + sway * 1.4, 39 + dy), 2.1, 1.0, MASK_G4)
        c.rect(int(cx) - 10 + sway, 36 + dy, int(cx) - 8 + sway, 37 + dy, MASK_B4[1])
        c.rect(int(cx) + 5, 15 + dy, int(cx) + 7, 16 + dy, MASK_R4[0])
    elif variant == "braided_crown":
        c.shaded_capsule(cx - 7, 13.5 + dy, cx + 7, 13.5 + dy, 2.0, MASK_G4)
        for bx in range(-5, 6, 3):
            c.set(int(cx) + bx, 13 + dy, MASK_B4[0])
        c.set(int(cx) + 7 + sway // 2, 15 + dy, MASK_R4[0])
    elif variant == "windswept_crop":
        c.shaded_polygon([(cx + 3, 13 + dy), (cx + 12 + sway, 14 + dy), (cx + 8 + sway, 18 + dy)], MASK_G4)
        c.shaded_polygon([(cx - 4, 12 + dy), (cx - 11 + sway // 2, 14 + dy), (cx - 7, 18 + dy)], MASK_G4)
        c.line(int(cx) - 7, 16 + dy, int(cx) + 7, 16 + dy, MASK_R4[1])
        c.set(int(cx) + 5, 16 + dy, MASK_B4[0])
    elif variant == "twin_ribbons":
        c.shaded_bezier((cx - 8, 21 + dy), (cx - 12 + sway, 29 + dy), (cx - 11 + sway * 1.3, 38 + dy), 2.2, 1.1, MASK_G4)
        c.shaded_bezier((cx + 8, 21 + dy), (cx + 12 + sway, 29 + dy), (cx + 11 + sway * 1.3, 38 + dy), 2.2, 1.1, MASK_G4)
        c.rect(int(cx) - 10, 21 + dy, int(cx) - 8, 23 + dy, MASK_B4[0])
        c.rect(int(cx) + 8, 21 + dy, int(cx) + 10, 23 + dy, MASK_B4[0])
        c.line(int(cx) - 6, 15 + dy, int(cx) + 6, 15 + dy, MASK_R4[1])
    else:  # silver_cascade
        c.shaded_bezier((cx - 8, 20 + dy), (cx - 11 + sway * 0.7, 31 + dy), (cx - 9 + sway, 42 + dy), 2.5, 1.3, MASK_G4)
        c.shaded_bezier((cx + 8, 20 + dy), (cx + 11 + sway * 0.7, 31 + dy), (cx + 9 + sway, 42 + dy), 2.5, 1.3, MASK_G4)
        c.rect(int(cx) - 2, 14 + dy, int(cx) + 2, 15 + dy, MASK_B4[0])
        c.set(int(cx), 13 + dy, MASK_R4[0])

    c.outline()
    return c


def draw_hat_cell(variant: str, row: int, col: int) -> ArtCanvas:
    c = ArtCanvas(64, 64)
    dx, dy, _, _, sway = _pose_params(row, col)
    cx: float = 31.5 + dx
    tilt: float = -1.0 if col == 2 else (1.2 if col == 3 else 0.0)

    if variant == "beret":
        c.shaded_ellipse(cx - 1.0 + sway * 0.4, 11.5 + dy + tilt * 0.5, 10.5, 4.2, MASK_R4)
        c.line(int(cx) - 2, 7 + dy, int(cx) - 1, 6 + dy, MASK_R4[2])
        c.shaded_capsule(cx - 8, 15 + dy, cx + 8, 15 + dy, 1.4, MASK_G4)
        c.shaded_bezier((cx + 4, 12 + dy), (cx + 9 + sway, 9 + dy), (cx + 11 + sway, 7 + dy), 1.1, 0.6, MASK_B4)
        c.set(int(cx) + 4, 12 + dy, WHITE)
    elif variant == "witch_brim":
        c.shaded_ellipse(cx, 15.0 + dy, 15.5, 2.8, MASK_R4)
        c.shaded_polygon([(cx - 7.5, 14 + dy), (cx + 7.5, 14 + dy), (cx + 2.5 + sway, 3 + dy + tilt), (cx - 2.0 + sway, 5 + dy + tilt)], MASK_R4)
        c.rect(int(cx) - 7, 13 + dy, int(cx) + 7, 14 + dy, MASK_G4[1])
        c.rect(int(cx) - 1, 13 + dy, int(cx) + 1, 14 + dy, MASK_B4[0])
    elif variant == "brass_goggles":
        c.shaded_ellipse(cx, 14.0 + dy, 9.0, 4.2, MASK_R4)
        c.rect(int(cx) - 9, 15 + dy, int(cx) + 9, 16 + dy, MASK_G4[1])
        c.shaded_ellipse(cx - 3.5, 14.0 + dy + tilt * 0.4, 3.2, 2.6, BRASS_4)
        c.shaded_ellipse(cx + 3.5, 14.0 + dy + tilt * 0.4, 3.2, 2.6, BRASS_4)
        c.ellipse(cx - 3.5, 14.0 + dy + tilt * 0.4, 1.8, 1.4, MASK_B4[0])
        c.ellipse(cx + 3.5, 14.0 + dy + tilt * 0.4, 1.8, 1.4, MASK_B4[0])
        c.set(int(cx - 4), int(13 + dy), WHITE)
        c.set(int(cx + 3), int(13 + dy), WHITE)
    elif variant == "laurel_circlet":
        c.shaded_capsule(cx - 8, 15 + dy, cx + 8, 15 + dy, 1.3, MASK_G4)
        for side in (-1, 1):
            for k in range(3):
                lx: float = cx + side * (5 + k * 2.5)
                ly: float = 14.5 + dy - k * 1.4 + tilt * 0.3
                c.shaded_ellipse(lx + sway * 0.2, ly, 2.2, 1.3, MASK_G4)
        c.shaded_ellipse(cx, 13.5 + dy, 2.0, 2.2, MASK_B4)
        c.set(int(cx), int(13 + dy), WHITE)
    elif variant == "lantern_hood":
        c.shaded_ellipse(cx, 15.0 + dy, 11.2, 6.2, MASK_R4)
        c.shaded_capsule(cx - 9, 19 + dy, cx + 9, 19 + dy, 1.8, MASK_G4)
        c.shaded_polygon([(cx - 1.5, 12 + dy), (cx + 1.5, 12 + dy), (cx + sway * 0.3, 15 + dy)], MASK_B4)
        c.set(int(cx), int(13 + dy), WHITE)
    else:  # archivist_crown
        c.shaded_capsule(cx - 7.5, 14.5 + dy, cx + 7.5, 14.5 + dy, 1.8, MASK_G4)
        for sx, sh in ((-6, 5), (0, 8), (6, 5)):
            c.shaded_polygon([(cx + sx - 2, 13 + dy), (cx + sx + 2, 13 + dy), (cx + sx + sway * 0.25, 13 - sh + dy + tilt * 0.4)], MASK_G4)
        c.shaded_ellipse(cx, 12.0 + dy, 2.0, 2.4, MASK_B4)
        c.set(int(cx), int(11 + dy), WHITE)
        c.set(int(cx) - 6, int(13 + dy), MASK_R4[0])
        c.set(int(cx) + 6, int(13 + dy), MASK_R4[0])

    c.outline()
    return c


def draw_cloak_cell(variant: str, row: int, col: int) -> ArtCanvas:
    c = ArtCanvas(64, 64)
    dx, dy, stride, arm_raise, sway = _pose_params(row, col)
    cx: float = 31.5 + dx

    if variant == "wisp_wings":
        spread: float = 2.5 if col == 2 else (-2.0 if col == 3 else (1.0 if col == 1 else 0.0))
        lift: float = -2.0 if col == 2 else (2.0 if col == 3 else (-1.0 if col == 1 else 0.0))
        for side in (-1, 1):
            # Upper wing lobe
            c.shaded_polygon(
                [
                    (cx + side * 4, 34 + dy),
                    (cx + side * (16 + spread), 24 + dy + lift),
                    (cx + side * (19 + spread), 33 + dy + lift * 0.5),
                    (cx + side * 7, 40 + dy),
                ],
                MASK_G4,
            )
            # Lower wing lobe
            c.shaded_polygon(
                [
                    (cx + side * 5, 39 + dy),
                    (cx + side * (15 + spread * 0.7), 42 + dy + lift * 0.4),
                    (cx + side * (12 + spread * 0.5), 49 + dy),
                    (cx + side * 4, 44 + dy),
                ],
                MASK_B4,
            )
            c.set(int(cx + side * (13 + spread * 0.6)), int(30 + dy + lift * 0.5), WHITE)
        c.shaded_capsule(cx - 5, 34 + dy, cx + 5, 34 + dy, 1.8, MASK_R4)
    else:
        max_y: float = 54.0 if variant == "ember_shawl" else 60.0
        top_w: float = 8.0
        bot_w: float = 15.0 + stride * 1.2 + (2.0 if col == 2 else 0.0)
        pts = [
            (cx - top_w, 33 + dy),
            (cx + top_w, 33 + dy),
            (cx + bot_w + sway, max_y + dy),
            (cx + sway * 0.6, max_y + 1.5 + dy),
            (cx - bot_w + sway, max_y + dy),
        ]
        c.shaded_polygon(pts, MASK_R4)
        # Vertical cloth fold creases
        for f in (-6, 0, 6):
            c.line(int(cx) + f // 2, 36 + dy, int(cx) + f + sway, int(max_y) - 3 + dy, MASK_R4[3])
        if variant == "ember_shawl":
            for sx in range(-12, 13, 4):
                c.shaded_polygon([(cx + sx - 2 + sway, max_y - 2 + dy), (cx + sx + 2 + sway, max_y - 2 + dy), (cx + sx + sway, max_y + 3 + dy)], MASK_G4)
        elif variant == "phase_veil":
            for sy in range(42 + dy, int(max_y) + dy, 5):
                c.line(int(cx - 10 + sway), sy, int(cx + 10 + sway), sy + 2, MASK_B4[0])
        elif variant == "star_cape":
            for sx, sy in ((-6, 42), (5, 45), (-3, 52), (7, 54), (0, 48)):
                c.set(int(cx + sx + sway * 0.5), sy + dy, MASK_B4[0])
        else:
            c.line(int(cx - bot_w + sway + 1), int(max_y - 1 + dy), int(cx + bot_w + sway - 1), int(max_y - 1 + dy), MASK_G4[1])

        # Rolled collar + twin clasps
        c.shaded_capsule(cx - 7.5, 32.5 + dy + arm_raise * 0.2, cx + 7.5, 32.5 + dy + arm_raise * 0.2, 2.0, MASK_G4)
        c.shaded_ellipse(cx - 6.0, 33.5 + dy, 1.5, 1.5, MASK_B4)
        c.shaded_ellipse(cx + 6.0, 33.5 + dy, 1.5, 1.5, MASK_B4)

    c.outline()
    return c


def draw_weapon_cell(variant: str, row: int, col: int) -> ArtCanvas:
    c = ArtCanvas(64, 64)
    dx, dy, _, arm_raise, _ = _pose_params(row, col)
    wx: float = (19.0 if row == 1 else (43.0 if row in (0, 2) else 41.0)) + dx
    tilt_x: float = (3.0 if row != 1 else -3.0) if col == 2 else ((-2.0 if row != 1 else 2.0) if col == 3 else 0.0)
    top_x: float = wx + tilt_x
    top_y: float = 12.0 + dy + arm_raise
    bot_y: float = 57.0 + dy + arm_raise * 0.4

    if variant == "quarry_maul":
        c.shaded_capsule(wx, bot_y, top_x, top_y + 4, 1.4, WOOD_4)
        c.shaded_polygon([(top_x - 6, top_y), (top_x + 6, top_y), (top_x + 5, top_y + 8), (top_x - 5, top_y + 8)], METAL_4)
        c.rect(int(top_x) - 3, int(top_y) + 2, int(top_x) + 3, int(top_y) + 5, MASK_R4[1])
        c.rect(int(top_x) - 1, int(top_y) + 3, int(top_x) + 1, int(top_y) + 4, MASK_B4[0])
    elif variant == "chronicle_hook":
        c.shaded_capsule(wx, bot_y, top_x, top_y + 5, 1.2, METAL_4)
        c.shaded_bezier((top_x, top_y + 5), (top_x + 4, top_y - 2), (top_x - 5, top_y + 3), 1.3, 0.9, MASK_G4)
        c.shaded_ellipse(top_x - 5, top_y + 7, 2.2, 2.6, MASK_B4)
        c.set(int(top_x) - 5, int(top_y) + 6, WHITE)
    elif variant == "storm_rod":
        c.shaded_capsule(wx, bot_y, top_x, top_y + 6, 1.2, METAL_4)
        c.shaded_capsule(top_x - 3, top_y + 5, top_x + 3, top_y + 5, 1.3, MASK_G4)
        c.line(int(top_x) - 2, int(top_y) + 4, int(top_x) - 3, int(top_y), MASK_G4[0])
        c.line(int(top_x) + 2, int(top_y) + 4, int(top_x) + 3, int(top_y), MASK_G4[0])
        c.shaded_polygon([(top_x, top_y - 4), (top_x + 2.5, top_y + 1), (top_x, top_y + 4), (top_x - 2.5, top_y + 1)], MASK_B4)
        c.set(int(top_x), int(top_y), WHITE)
    elif variant == "gust_wand":
        c.shaded_capsule(wx, bot_y - 4, top_x, top_y + 6, 1.1, WOOD_4)
        c.shaded_polygon([(top_x, top_y + 5), (top_x - 5, top_y + 2), (top_x - 2, top_y + 8)], MASK_G4)
        c.shaded_polygon([(top_x, top_y + 5), (top_x + 5, top_y + 2), (top_x + 2, top_y + 8)], MASK_G4)
        c.shaded_ellipse(top_x, top_y + 2, 2.4, 2.6, MASK_B4)
        c.set(int(top_x) - 1, int(top_y) + 1, WHITE)
    else:  # relic_staff
        c.shaded_bezier((wx, bot_y), (wx - 1.5, (bot_y + top_y) * 0.5), (top_x, top_y + 6), 1.3, 1.2, WOOD_4)
        c.rect(int(wx) - 1, int(bot_y) - 3, int(wx) + 1, int(bot_y), METAL_4[2])
        c.rect(int(wx) - 1, int((bot_y + top_y) * 0.5), int(wx) + 1, int((bot_y + top_y) * 0.5) + 3, MASK_G4[1])
        c.shaded_bezier((top_x - 3, top_y + 1), (top_x, top_y + 8), (top_x + 3, top_y + 1), 1.2, 1.2, MASK_G4)
        c.shaded_ellipse(top_x, top_y - 1.5, 2.7, 3.0, MASK_B4)
        c.set(int(top_x) - 1, int(top_y) - 3, WHITE)

    c.outline()
    return c


def draw_aura_cell(variant: str, row: int, col: int) -> ArtCanvas:
    c = ArtCanvas(64, 64)
    dx, dy, _, _, _ = _pose_params(row, col)
    cx: float = 31.5 + dx
    cy: float = 34.0 + dy
    angle_off: float = col * 0.55 + row * 0.2
    rad_scale: float = 1.15 if col == 2 else (1.25 if col == 3 else (0.95 if col == 1 else 1.0))

    if variant == "fireflies":
        for i in range(6):
            a = angle_off + i * (math.pi * 2.0 / 6.0)
            px = int(round(cx + math.cos(a) * 16.0 * rad_scale))
            py = int(round(cy + math.sin(a) * 20.0 * rad_scale - (2 if col == 1 else 0)))
            col_p: Color = MASK_B4[0] if i % 2 == 0 else MASK_G4[0]
            c.rect(px - 1, py, px + 1, py, col_p)
            c.rect(px, py - 1, px, py + 1, col_p)
            if col == 2 or i % 2 == 0:
                c.set(px, py, WHITE)
    elif variant == "storm_sparks":
        for i in range(4):
            a = angle_off + i * (math.pi * 0.5)
            x0 = int(round(cx + math.cos(a) * 14.0 * rad_scale))
            y0 = int(round(cy + math.sin(a) * 17.0 * rad_scale))
            x1 = int(round(cx + math.cos(a + 0.35) * 19.0 * rad_scale))
            y1 = int(round(cy + math.sin(a + 0.35) * 22.0 * rad_scale))
            c.line(x0, y0, (x0 + x1) // 2 + 2, (y0 + y1) // 2 - 2, MASK_B4[0])
            c.line((x0 + x1) // 2 + 2, (y0 + y1) // 2 - 2, x1, y1, MASK_G4[0])
            c.set(x0, y0, WHITE)
    elif variant == "frost_halo":
        for i in range(6):
            a = angle_off + i * (math.pi / 3.0)
            px = int(round(cx + math.cos(a) * 16.5 * rad_scale))
            py = int(round(cy + math.sin(a) * 21.0 * rad_scale))
            c.shaded_polygon([(px, py - 2), (px + 2, py), (px, py + 2), (px - 2, py)], MASK_B4)
            c.set(px, py, WHITE)
    elif variant == "ember_ring":
        for i in range(6):
            a = angle_off + i * (math.pi / 3.0)
            px = int(round(cx + math.cos(a) * 15.0 * rad_scale))
            py = int(round(48 + dy + math.sin(a) * 8.0))
            c.shaded_polygon([(px - 2, py + 1), (px + 2, py + 1), (px, py - 4 - (col % 2))], MASK_R4)
            c.set(px, py - 1, MASK_B4[0] if col == 2 else MASK_R4[0])
    else:  # astral_sigil
        for i in range(5):
            a = angle_off + i * (math.pi * 2.0 / 5.0)
            px = int(round(cx + math.cos(a) * 17.0 * rad_scale))
            py = int(round(cy + math.sin(a) * 21.0 * rad_scale))
            c.rect(px - 1, py - 1, px + 1, py + 1, MASK_B4[1])
            c.set(px, py, WHITE if (i + col) % 2 == 0 else MASK_R4[0])
            c.set(px + 2, py, MASK_G4[0])

    c.outline()
    return c


# --------------------------------------------------------------------------- #
# 32x32 Pet Cell Painters (base grounded at y=31, x=15..16)
# --------------------------------------------------------------------------- #
def _draw_pet_cell(variant: str, row: int, col: int) -> ArtCanvas:
    c = ArtCanvas(32, 32)
    dx: int = -1 if row == 1 else (1 if row == 2 else 0)
    cx: float = 15.5 + dx
    hop_y: int = -2 if col == 1 else (-3 if col == 2 else (1 if col == 3 else 0))
    dy_p: int = -1 if col == 1 else (-2 if col == 2 else (1 if col == 3 else 0))

    if variant == "lantern_wisp":
        # Wisp tail grounded cleanly at y=31 covering x=15..16
        c.shaded_bezier((cx, 25 + hop_y), (cx + (2 if col == 1 else -2), 28), (cx, 30), 2.0, 1.2, MASK_B4)
        c.shaded_ellipse(cx, 19 + hop_y, 5.2, 5.6, MASK_B4)
        c.shaded_ellipse(cx, 19 + hop_y, 3.2, 3.8, MASK_G4)
        c.shaded_capsule(cx - 2.5, 13.5 + hop_y, cx + 2.5, 13.5 + hop_y, 1.3, BRASS_4)
        c.line(int(cx), 10 + hop_y, int(cx), 12 + hop_y, BRASS_4[1])
    elif variant == "moss_beetle":
        sc: int = 1 if col == 1 else (0 if col == 0 else (-1 if col == 2 else 2))
        c.shaded_ellipse(cx, 23 + dy_p, 6.2, 4.4, MASK_G4)
        c.shaded_ellipse(cx, 20 + dy_p, 3.5, 2.0, MASK_B4)
        # Leaf sprout on shell
        c.shaded_ellipse(cx + (1 if col == 2 else 0), 16 + dy_p, 2.4, 1.4, MASK_G4)
        # 4 little legs touching ground
        for lx in (-4, -1, 1, 4):
            c.line(int(cx + lx), 27, int(cx + lx + (sc if lx < 0 else -sc)), 30, OUTLINE)
        c.rect(int(cx) - 1, 29, int(cx) + 1, 30, MASK_G4[3])
    elif variant == "ember_fox":
        tail_lift: float = -3.0 if col == 2 else (2.0 if col == 3 else (-1.0 if col == 1 else 0.0))
        c.shaded_bezier((cx + 3, 25 + dy_p), (cx + 8, 22 + tail_lift), (cx + 9, 17 + tail_lift), 2.2, 2.8, MASK_R4)
        c.shaded_ellipse(cx + 9, 17 + tail_lift, 2.2, 2.2, MASK_G4)
        c.shaded_ellipse(cx - 0.5, 24 + dy_p, 4.4, 4.0, MASK_R4)
        c.shaded_ellipse(cx - 0.5, 18 + dy_p, 4.2, 3.4, MASK_R4)
        # Pointed fox ears
        c.shaded_polygon([(cx - 4, 16 + dy_p), (cx - 1, 15 + dy_p), (cx - 4, 11 + dy_p)], MASK_R4)
        c.shaded_polygon([(cx + 1, 15 + dy_p), (cx + 4, 16 + dy_p), (cx + 3, 11 + dy_p)], MASK_R4)
        c.rect(int(cx) - 2, 27, int(cx) - 1, 30, MASK_R4[3])
        c.rect(int(cx) + 1, 27, int(cx) + 2, 30, MASK_R4[3])
    elif variant == "frost_owl":
        wing_spread: float = 3.5 if col == 2 else (2.0 if col == 1 else (-0.8 if col == 3 else 0.0))
        c.shaded_ellipse(cx, 22 + dy_p, 5.2 if col == 3 else 4.6, 4.8 if col == 3 else 5.4, MASK_G4)
        c.shaded_ellipse(cx, 23 + dy_p, 2.8, 3.2, MASK_B4)
        c.shaded_ellipse(cx - 4.5 - wing_spread * 0.4, 22 + dy_p - wing_spread * 0.4, 1.8 + abs(wing_spread) * 0.3, 3.4, MASK_G4)
        c.shaded_ellipse(cx + 4.5 + wing_spread * 0.4, 22 + dy_p - wing_spread * 0.4, 1.8 + abs(wing_spread) * 0.3, 3.4, MASK_G4)
        # Ear tufts + perch claws
        c.set(int(cx) - 4, 15 + dy_p, MASK_B4[0])
        c.set(int(cx) + 4, 15 + dy_p, MASK_B4[0])
        c.rect(int(cx) - 2, 28, int(cx) + 2, 30, BRASS_4[2])
    else:  # astral_cat
        tail_x: float = cx + (7 if row != 2 else -7)
        c.shaded_bezier((cx + 2, 26 + dy_p), (tail_x, 22), (tail_x - (1 if col == 2 else 0), 15 + hop_y), 1.6, 1.4, MASK_B4)
        c.shaded_ellipse(cx, 24 + dy_p, 4.0, 4.2, MASK_R4)
        c.shaded_ellipse(cx, 18 + dy_p, 4.0, 3.4, MASK_R4)
        c.shaded_polygon([(cx - 4, 16 + dy_p), (cx - 1, 15 + dy_p), (cx - 3, 11 + dy_p)], MASK_R4)
        c.shaded_polygon([(cx + 1, 15 + dy_p), (cx + 4, 16 + dy_p), (cx + 3, 11 + dy_p)], MASK_R4)
        c.set(int(cx), 17 + dy_p, MASK_B4[0])
        c.rect(int(cx) - 2, 27, int(cx) + 2, 30, MASK_R4[2])

    # Expressive eyes (except North facing row == 3)
    ey: int = 19 + dy_p
    if row == 0:
        if col == 3:
            c.line(int(cx) - 3, ey, int(cx) - 1, ey, OUTLINE)
            c.line(int(cx) + 1, ey, int(cx) + 3, ey, OUTLINE)
        else:
            c.set(int(cx) - 2, ey, WHITE)
            c.set(int(cx) + 2, ey, WHITE)
    elif row == 1:
        c.set(int(cx) - 2, ey, WHITE)
    elif row == 2:
        c.set(int(cx) + 2, ey, WHITE)

    c.outline()
    c.rect(14, 31, 17, 31, OUTLINE)
    return c


# --------------------------------------------------------------------------- #
# 32x32 Title Frame Emblems (5 distinct silhouettes)
# --------------------------------------------------------------------------- #
def _draw_frame_emblem(variant: str) -> ArtCanvas:
    c = ArtCanvas(32, 32)
    oak: Ramp4 = WOOD_4
    brass: Ramp4 = BRASS_4
    frost: Ramp4 = ((226, 248, 255, 255), (168, 224, 246, 255), (112, 174, 212, 255), (72, 124, 168, 255))
    twilight: Ramp4 = ((246, 206, 128, 255), (168, 118, 206, 255), (108, 72, 158, 255), (66, 42, 108, 255))

    if variant == "guild_oak":
        # Shield-crest frame
        c.shaded_polygon([(4, 4), (27, 4), (27, 19), (15.5, 29), (4, 19)], oak)
        c.polygon([(7, 7), (24, 7), (24, 18), (15.5, 25), (7, 18)], (44, 38, 56, 255))
        c.shaded_polygon([(15.5, 9), (21, 14), (15.5, 22), (10, 14)], ((126, 198, 236, 255), (68, 128, 188, 255), (42, 82, 134, 255)))
        c.set(14, 13, WHITE)
        for rx, ry in ((5, 5), (26, 5), (5, 18), (26, 18)):
            c.set(rx, ry, brass[0])
    elif variant == "brass_astrolabe":
        c.shaded_ellipse(15.5, 15.5, 13.0, 13.0, brass)
        c.ellipse(15.5, 15.5, 9.2, 9.2, (34, 30, 48, 255))
        for px, py in ((15, 2), (15, 29), (2, 15), (29, 15)):
            c.rect(px, py, px + 1, py + 1, brass[0])
        c.shaded_ellipse(15.5, 15.5, 4.6, 4.6, ((148, 242, 228, 255), (76, 196, 184, 255), (44, 132, 134, 255)))
        c.set(14, 14, WHITE)
    elif variant == "storm_crest":
        # Winged storm diamond
        c.shaded_polygon([(15, 10), (4, 5), (2, 13), (8, 18)], frost)
        c.shaded_polygon([(16, 10), (27, 5), (29, 13), (23, 18)], frost)
        c.shaded_polygon([(15.5, 4), (24, 15.5), (15.5, 28), (7, 15.5)], ((148, 212, 246, 255), (72, 134, 188, 255), (46, 86, 136, 255)))
        c.shaded_polygon([(17, 9), (12, 16), (16, 16), (14, 23), (20, 15), (16, 15)], ((254, 244, 178, 255), (246, 206, 88, 255), (196, 142, 46, 255)))
    elif variant == "frostglass":
        # Octagonal faceted crystal rosette
        pts = [(11, 3), (20, 3), (28, 11), (28, 20), (20, 28), (11, 28), (3, 20), (3, 11)]
        c.shaded_polygon(pts, frost)
        c.polygon([(12, 7), (19, 7), (24, 12), (24, 19), (19, 24), (12, 24), (7, 19), (7, 12)], (42, 48, 78, 255))
        c.shaded_polygon([(15.5, 9), (21, 15.5), (15.5, 22), (10, 15.5)], ((222, 196, 252, 255), (164, 128, 224, 255), (110, 82, 168, 255)))
        c.set(14, 13, WHITE)
    else:  # twilight_crown
        c.shaded_polygon([(4, 24), (27, 24), (28, 10), (21, 16), (15.5, 5), (10, 16), (3, 10)], twilight)
        c.rect(6, 21, 25, 24, brass[1])
        c.shaded_ellipse(15.5, 16.5, 3.2, 3.6, ((255, 242, 176, 255), (244, 168, 86, 255), (186, 104, 48, 255)))
        c.set(14, 15, WHITE)
        c.set(15, 4, brass[0])
        c.set(3, 9, brass[0])
        c.set(28, 9, brass[0])

    c.outline()
    return c


# --------------------------------------------------------------------------- #
# 64x64 Hideout Props (32 unique silhouettes)
# --------------------------------------------------------------------------- #
def _prop_palette(variant: str) -> Tuple[Ramp4, Ramp4, Color]:
    palettes: Dict[str, Tuple[Ramp4, Ramp4, Color]] = {
        "woven_guild_rug": (((172, 104, 76, 255), (148, 86, 62, 255), (120, 66, 46, 255), (90, 48, 34, 255)), ((236, 204, 134, 255), (220, 184, 112, 255), (186, 148, 84, 255), (144, 110, 62, 255)), (76, 128, 168, 255)),
        "archive_rug_crimson": (((198, 76, 72, 255), (174, 58, 56, 255), (138, 40, 42, 255), (98, 26, 30, 255)), ((248, 214, 138, 255), (236, 198, 118, 255), (196, 158, 88, 255), (150, 118, 62, 255)), (250, 230, 170, 255)),
        "conservatory_moss_mat": (((116, 172, 110, 255), (94, 148, 92, 255), (70, 118, 70, 255), (48, 86, 50, 255)), ((186, 218, 146, 255), (164, 198, 124, 255), (130, 164, 96, 255), (96, 124, 70, 255)), (246, 224, 132, 255)),
        "astral_runner_indigo": (((96, 94, 166, 255), (74, 72, 138, 255), (54, 52, 110, 255), (38, 36, 82, 255)), ((204, 178, 242, 255), (178, 152, 224, 255), (138, 114, 186, 255), (102, 82, 146, 255)), (248, 226, 138, 255)),
        "hearthside_braided_rug": (((204, 132, 86, 255), (184, 112, 68, 255), (146, 86, 50, 255), (110, 62, 36, 255)), ((242, 198, 148, 255), (228, 180, 126, 255), (192, 144, 96, 255), (150, 108, 70, 255)), (204, 78, 54, 255)),
        "frostglass_weave_carpet": (((128, 192, 222, 255), (104, 166, 198, 255), (78, 132, 164, 255), (56, 98, 128, 255)), ((224, 246, 252, 255), (206, 238, 248, 255), (168, 208, 226, 255), (132, 172, 194, 255)), (178, 156, 228, 255)),
        "surveyor_compass_mat": (((116, 142, 172, 255), (92, 118, 148, 255), (68, 92, 118, 255), (48, 68, 90, 255)), ((234, 198, 126, 255), (216, 178, 104, 255), (180, 144, 80, 255), (140, 108, 58, 255)), (118, 214, 202, 255)),
        "velvet_reading_runner": (((148, 86, 132, 255), (126, 68, 112, 255), (96, 48, 86, 255), (68, 34, 62, 255)), ((234, 204, 142, 255), (218, 184, 122, 255), (180, 146, 92, 255), (138, 108, 66, 255)), (246, 216, 156, 255)),
    }
    return palettes.get(variant, (WOOD_4, METAL_4, (242, 198, 108, 255)))


def _draw_rug_prop(variant: str) -> ArtCanvas:
    c = ArtCanvas(64, 64)
    main_r, trim_r, gem = _prop_palette(variant)

    if variant == "hearthside_braided_rug":
        c.shaded_ellipse(31.5, 31.5, 25.0, 18.0, main_r)
        c.ellipse(31.5, 31.5, 19.5, 13.5, trim_r[1])
        c.ellipse(31.5, 31.5, 14.0, 9.0, main_r[1])
        c.ellipse(31.5, 31.5, 7.0, 4.5, gem)
    elif variant == "surveyor_compass_mat":
        c.shaded_ellipse(31.5, 31.5, 23.0, 23.0, main_r)
        c.ellipse(31.5, 31.5, 18.0, 18.0, trim_r[2])
        c.ellipse(31.5, 31.5, 15.0, 15.0, main_r[1])
        c.polygon([(31.5, 13), (35, 31.5), (31.5, 50), (28, 31.5)], trim_r[0])
        c.polygon([(13, 31.5), (31.5, 28), (50, 31.5), (31.5, 35)], trim_r[1])
        c.ellipse(31.5, 31.5, 4.0, 4.0, gem)
    elif variant == "conservatory_moss_mat":
        c.shaded_ellipse(24, 32, 16, 17, main_r)
        c.shaded_ellipse(39, 32, 16, 17, main_r)
        c.shaded_ellipse(31.5, 24, 15, 13, main_r)
        c.ellipse(31.5, 32, 14, 11, trim_r[1])
        for fx, fy in ((20, 26), (42, 26), (22, 38), (41, 38)):
            c.rect(fx, fy, fx + 1, fy + 1, gem)
        c.ellipse(31.5, 32, 4.0, 4.0, gem)
    elif variant == "astral_runner_indigo":
        c.shaded_rect(18, 6, 45, 57, main_r, corner=2)
        c.shaded_rect(21, 9, 42, 54, trim_r, corner=1)
        c.shaded_rect(23, 11, 40, 52, main_r, corner=1)
        c.ellipse(31.5, 31.5, 6.0, 6.0, gem)
        c.ellipse(33.5, 30.0, 5.0, 5.0, main_r[1])
        for sx, sy in ((26, 16), (37, 16), (26, 46), (37, 46)):
            c.set(sx, sy, gem)
    elif variant == "velvet_reading_runner":
        c.shaded_rect(6, 19, 57, 44, main_r, corner=3)
        c.shaded_rect(10, 22, 53, 41, trim_r, corner=2)
        c.shaded_rect(13, 24, 50, 39, main_r, corner=1)
        c.shaded_polygon([(31.5, 25), (38, 31.5), (31.5, 38), (25, 31.5)], (WHITE, gem, trim_r[2]))
        for fy in range(21, 43, 4):
            c.rect(4, fy, 5, fy + 1, trim_r[0])
            c.rect(58, fy, 59, fy + 1, trim_r[0])
    elif variant == "archive_rug_crimson":
        c.shaded_polygon([(12, 12), (51, 12), (57, 18), (57, 45), (51, 51), (12, 51), (6, 45), (6, 18)], main_r)
        c.polygon([(14, 16), (49, 16), (52, 20), (52, 43), (49, 47), (14, 47), (11, 43), (11, 20)], trim_r[1])
        c.polygon([(17, 19), (46, 19), (48, 22), (48, 41), (46, 44), (17, 44), (15, 41), (15, 22)], main_r[1])
        c.polygon([(31.5, 23), (40, 31.5), (31.5, 40), (23, 31.5)], gem)
    elif variant == "frostglass_weave_carpet":
        c.shaded_rect(7, 13, 56, 50, main_r, corner=2)
        c.shaded_rect(11, 17, 52, 46, trim_r, corner=1)
        for dx in (-10, 0, 10):
            c.polygon([(31.5 + dx, 23), (36.5 + dx, 31.5), (31.5 + dx, 40), (26.5 + dx, 31.5)], gem if dx == 0 else main_r[0])
        for fx in range(9, 55, 4):
            c.rect(fx, 11, fx + 1, 12, trim_r[0])
            c.rect(fx, 51, fx + 1, 52, trim_r[1])
    else:  # woven_guild_rug
        c.shaded_rect(6, 14, 57, 49, main_r, corner=1)
        c.shaded_rect(10, 18, 53, 45, trim_r)
        c.shaded_rect(13, 21, 50, 42, main_r)
        c.polygon([(31.5, 23), (41, 31.5), (31.5, 40), (22, 31.5)], trim_r[0])
        c.polygon([(31.5, 26), (37, 31.5), (31.5, 37), (26, 31.5)], gem)
        for fx in range(8, 56, 3):
            c.rect(fx, 12, fx, 13, CREAM)
            c.rect(fx, 50, fx, 51, CREAM)

    c.outline()
    return c


def _draw_wall_decor_prop(variant: str) -> ArtCanvas:
    c = ArtCanvas(64, 64)
    if variant == "guild_crest_banner":
        cloth: Ramp4 = ((186, 70, 72, 255), (156, 56, 58, 255), (122, 40, 44, 255), (86, 26, 30, 255))
        c.shaded_capsule(14, 10, 49, 10, 2.0, BRASS_4)
        c.shaded_polygon([(18, 12), (45, 12), (45, 49), (31.5, 41), (18, 49)], cloth)
        c.shaded_polygon([(31.5, 19), (39, 27), (31.5, 36), (24, 27)], BRASS_4)
        c.shaded_ellipse(31.5, 27.5, 3.2, 3.6, ((124, 218, 212, 255), (72, 168, 174, 255), (42, 114, 128, 255)))
    elif variant == "chronicle_tapestry":
        indigo: Ramp4 = ((88, 114, 164, 255), (68, 92, 138, 255), (50, 70, 110, 255), (36, 50, 82, 255))
        c.shaded_capsule(10, 10, 53, 10, 1.8, WOOD_4)
        c.shaded_rect(13, 12, 50, 46, indigo, corner=1)
        c.rect(16, 15, 47, 43, BRASS_4[1])
        c.rect(18, 17, 45, 41, indigo[2])
        c.polygon([(19, 41), (28, 26), (36, 35), (41, 24), (45, 41)], ((126, 144, 184, 255)))
        for sx, sy in ((24, 21), (32, 19), (42, 20)):
            c.set(sx, sy, BRASS_4[0])
    elif variant == "astrolabe_wall_clock":
        c.shaded_ellipse(31.5, 28.0, 14.5, 14.5, BRASS_4)
        c.ellipse(31.5, 28.0, 10.5, 10.5, CREAM)
        for a in range(12):
            ang = a * math.pi / 6.0
            c.set(int(round(31.5 + math.cos(ang) * 8.5)), int(round(28.0 + math.sin(ang) * 8.5)), OUTLINE)
        c.line(31, 28, 31, 20, OUTLINE)
        c.line(31, 28, 38, 28, OUTLINE)
        # Pendulum below
        c.line(31, 42, 31, 50, BRASS_4[2])
        c.shaded_ellipse(31.5, 52.0, 3.2, 3.2, BRASS_4)
    elif variant == "frostglass_mirror":
        silver: Ramp4 = METAL_4
        c.shaded_ellipse(31.5, 22.0, 12.5, 11.5, silver)
        c.shaded_rect(19, 22, 44, 48, silver)
        c.ellipse(31.5, 22.0, 9.2, 8.5, (186, 236, 252, 255))
        c.rect(22, 22, 41, 45, (154, 218, 244, 255))
        c.line(24, 34, 34, 20, WHITE)
        c.line(27, 38, 38, 23, WHITE)
    elif variant == "botanical_herb_rack":
        c.shaded_rect(10, 14, 53, 19, WOOD_4)
        herbs = [((114, 178, 98, 255), (78, 134, 68, 255)), ((168, 152, 88, 255), (124, 108, 58, 255)), ((148, 106, 176, 255), (104, 70, 132, 255))]
        for idx, bx in enumerate((18, 31, 44)):
            c.set(bx, 18, BRASS_4[0])
            hi, sh = herbs[idx]
            c.shaded_polygon([(bx, 20), (bx - 4, 39), (bx + 4, 39)], (hi, hi, sh))
            c.rect(bx - 1, 21, bx + 1, 22, CREAM)
    elif variant == "pressed_leaf_frame":
        c.shaded_rect(18, 10, 45, 48, WOOD_4, corner=1)
        c.rect(21, 13, 42, 45, CREAM)
        c.shaded_ellipse(31.5, 28.0, 6.5, 9.5, ((134, 184, 96, 255), (96, 146, 68, 255), (64, 104, 46, 255)))
        c.line(31, 18, 31, 40, WOOD_4[2])
        c.line(31, 26, 27, 23, WOOD_4[2])
        c.line(31, 30, 36, 27, WOOD_4[2])
    else:  # framed_rift_map
        c.shaded_rect(8, 12, 55, 45, WOOD_4, corner=1)
        c.rect(12, 16, 51, 41, CREAM)
        c.ellipse(39, 31, 7, 5, (118, 186, 206, 255))
        c.polygon([(16, 29), (21, 22), (26, 29)], WOOD_4[1])
        c.polygon([(22, 31), (28, 23), (33, 31)], WOOD_4[2])
        c.line(18, 35, 38, 32, (196, 74, 62, 255))
        c.set(39, 32, (224, 58, 52, 255))

    c.outline()
    return c


def _draw_warm_light_prop(variant: str) -> ArtCanvas:
    c = ArtCanvas(64, 64)
    flame_hi: Color = (255, 244, 178, 255)
    flame_mid: Color = (252, 168, 68, 255)
    flame_deep: Color = (224, 96, 44, 255)

    if variant == "brass_wall_lantern":
        # Wall-mounted ONLY (NO y=63 bar!)
        c.shaded_bezier((18, 18), (22, 10), (32, 14), 1.5, 1.4, METAL_4)
        c.line(17, 13, 17, 29, METAL_4[2])
        c.shaded_polygon([(27, 15), (36, 15), (39, 20), (24, 20)], BRASS_4)
        c.shaded_rect(25, 20, 38, 36, BRASS_4, corner=1)
        c.rect(27, 22, 36, 34, flame_mid)
        c.ellipse(31.5, 28.0, 2.8, 3.8, flame_hi)
        c.shaded_polygon([(25, 36), (38, 36), (34, 41), (29, 41)], BRASS_4)
        c.outline()
        return c

    if variant == "hearth_stone_fireplace":
        stone: Ramp4 = ((156, 152, 164, 255), (132, 128, 138, 255), (102, 98, 108, 255), (72, 68, 78, 255))
        c.shaded_polygon([(16, 8), (47, 8), (52, 22), (11, 22)], stone)
        c.shaded_rect(8, 20, 55, 62, stone, corner=1)
        c.shaded_rect(6, 17, 57, 22, WOOD_4)
        c.rect(19, 34, 44, 59, (34, 24, 28, 255))
        c.shaded_capsule(22, 55, 41, 55, 2.2, WOOD_4)
        c.shaded_polygon([(23, 54), (31.5, 38), (40, 54)], (flame_hi, flame_mid, flame_deep))
        c.ellipse(31.5, 49.0, 4.0, 5.0, flame_hi)
        c.rect(10, 61, 53, 62, stone[3])
    elif variant == "hearth_brazier":
        c.shaded_capsule(21, 44, 18, 62, 1.8, METAL_4)
        c.shaded_capsule(42, 44, 45, 62, 1.8, METAL_4)
        c.shaded_capsule(31.5, 45, 31.5, 62, 1.8, METAL_4)
        c.shaded_polygon([(17, 36), (46, 36), (41, 46), (22, 46)], BRASS_4)
        c.shaded_polygon([(22, 36), (28, 22), (32, 28), (36, 19), (41, 36)], (flame_hi, flame_mid, flame_deep))
        c.ellipse(31.5, 31.0, 4.2, 4.5, flame_hi)
    elif variant == "conservatory_lamp":
        mint: Ramp4 = ((226, 254, 242, 255), (138, 242, 206, 255), (78, 196, 166, 255), (46, 138, 118, 255))
        c.shaded_ellipse(31.5, 60.0, 9.0, 2.8, METAL_4)
        c.shaded_bezier((31, 59), (20, 32), (29, 13), 1.6, 1.3, METAL_4)
        c.shaded_bezier((29, 13), (38, 10), (40, 20), 1.3, 1.1, METAL_4)
        c.shaded_polygon([(34, 21), (46, 21), (48, 32), (32, 32)], mint)
        c.ellipse(40, 28, 3.0, 3.5, WHITE)
    elif variant == "amber_candelabra":
        c.shaded_ellipse(31.5, 60.0, 9.0, 2.8, BRASS_4)
        c.shaded_capsule(31.5, 30, 31.5, 60, 2.0, BRASS_4)
        c.shaded_bezier((20, 29), (24, 40), (31.5, 39), 1.4, 1.4, BRASS_4)
        c.shaded_bezier((43, 29), (39, 40), (31.5, 39), 1.4, 1.4, BRASS_4)
        for cx_c, top_c in ((20, 20), (31, 16), (43, 20)):
            c.rect(cx_c - 1, top_c, cx_c + 1, top_c + 8, CREAM)
            c.shaded_ellipse(cx_c, top_c - 3, 1.6, 2.6, (flame_hi, flame_mid, flame_deep))
    elif variant == "starlight_orrery_orb":
        star: Ramp4 = ((228, 244, 255, 255), (144, 188, 255, 255), (84, 128, 224, 255), (54, 82, 164, 255))
        c.shaded_ellipse(31.5, 60.0, 10.0, 2.8, WOOD_4)
        c.shaded_capsule(31.5, 42, 31.5, 59, 2.6, BRASS_4)
        c.ellipse(31.5, 28.0, 13.0, 13.0, BRASS_4[2])
        c.ellipse(31.5, 28.0, 11.2, 11.2, TRANSPARENT)
        c.shaded_ellipse(31.5, 28.0, 6.2, 6.2, star)
        c.set(29, 25, WHITE)
        c.line(21, 33, 42, 23, BRASS_4[0])
    else:  # copper_desk_candle
        copper: Ramp4 = ((236, 166, 118, 255), (196, 122, 78, 255), (148, 84, 50, 255), (104, 56, 34, 255))
        c.shaded_ellipse(31.5, 58.5, 11.5, 4.0, copper)
        c.shaded_ellipse(43.0, 56.0, 3.2, 2.6, copper)
        c.shaded_rect(26, 36, 37, 57, (CREAM, (218, 206, 184, 255), (186, 172, 150, 255)))
        c.rect(28, 37, 30, 44, WHITE)
        c.shaded_ellipse(31.5, 28.5, 3.2, 5.2, (flame_hi, flame_mid, flame_deep))
        c.ellipse(31.5, 30.0, 1.5, 2.5, flame_hi)

    c.outline()
    # Ground contact line for floor-standing lights (connects to y=62 above)
    c.rect(22, 63, 41, 63, OUTLINE)
    return c


def _draw_solid_furniture_prop(variant: str) -> ArtCanvas:
    c = ArtCanvas(64, 64)
    fabric: Ramp4 = ((168, 82, 82, 255), (136, 62, 62, 255), (104, 44, 46, 255), (76, 30, 34, 255))

    if variant == "relic_bookshelf":
        c.shaded_rect(12, 8, 51, 62, WOOD_4, corner=2)
        c.rect(16, 13, 47, 56, (56, 40, 32, 255))
        for idx, sy in enumerate((25, 39, 53)):
            c.shaded_rect(15, sy, 48, sy + 2, WOOD_4)
            for b_i, bx in enumerate(range(17, 45, 5)):
                cols = ((176, 74, 68, 255), (76, 146, 162, 255), (124, 164, 86, 255), (194, 152, 76, 255))
                bh: int = 8 + ((idx + b_i) % 3)
                c.rect(bx, sy - bh, bx + 3, sy - 1, cols[(idx + b_i) % len(cols)])
                c.line(bx, sy - bh + 2, bx + 3, sy - bh + 2, BRASS_4[0])
    elif variant == "scroll_cubby_rack":
        c.shaded_rect(11, 12, 52, 62, WOOD_4, corner=1)
        c.rect(15, 16, 48, 56, (62, 44, 34, 255))
        for sy in (26, 38, 50):
            c.rect(15, sy, 48, sy + 1, WOOD_4[2])
        for ry in (21, 32, 44, 55):
            for rx in (20, 28, 36, 44):
                c.shaded_ellipse(rx, ry, 2.5, 2.5, (CREAM, (214, 198, 162, 255), (168, 150, 118, 255)))
                c.set(rx, ry, (186, 62, 58, 255))
    elif variant == "alchemist_apothecary":
        c.shaded_rect(12, 10, 51, 62, WOOD_4, corner=2)
        c.rect(16, 14, 47, 42, (48, 38, 48, 255))
        for sy in (26, 40):
            c.rect(16, sy, 47, sy + 2, WOOD_4[1])
        potions = ((98, 218, 178, 255), (188, 128, 232, 255), (242, 174, 86, 255), (112, 194, 242, 255))
        for idx, px in enumerate((20, 27, 35, 42)):
            c.shaded_ellipse(px, 22, 2.4, 3.0, (WHITE, potions[idx], potions[idx]))
            c.rect(px - 1, 18, px + 1, 19, WOOD_4[0])
            c.shaded_ellipse(px, 36, 2.6, 3.2, (WHITE, potions[(idx + 2) % 4], potions[(idx + 2) % 4]))
        c.rect(18, 46, 45, 58, WOOD_4[2])
        c.set(25, 51, BRASS_4[0])
        c.set(38, 51, BRASS_4[0])
    elif variant == "potted_fern_planter":
        pot: Ramp4 = ((204, 122, 86, 255), (176, 98, 66, 255), (142, 74, 48, 255), (106, 52, 34, 255))
        fern: Ramp4 = ((132, 206, 116, 255), (96, 178, 92, 255), (68, 142, 68, 255), (46, 104, 48, 255))
        c.shaded_polygon([(20, 42), (43, 42), (39, 62), (24, 62)], pot)
        c.shaded_rect(18, 39, 45, 43, pot, corner=1)
        for ang, dx_f, dy_f in ((-14, 16, 24), (14, 47, 24), (-10, 19, 14), (10, 44, 14), (0, 31.5, 10)):
            c.shaded_bezier((31.5, 39), (31.5 + ang * 0.6, 25), (dx_f, dy_f), 3.2, 1.4, fern)
        c.shaded_ellipse(31.5, 31.0, 7.5, 6.0, fern)
    elif variant == "guild_oak_chair":
        c.shaded_rect(21, 16, 42, 40, WOOD_4, corner=1)
        c.rect(25, 20, 38, 36, WOOD_4[3])
        c.rect(29, 20, 34, 36, WOOD_4[1])
        c.shaded_rect(19, 39, 44, 47, fabric, corner=1)
        c.rect(21, 47, 24, 62, WOOD_4[2])
        c.rect(39, 47, 42, 62, WOOD_4[2])
        c.rect(24, 55, 39, 57, WOOD_4[3])
    elif variant == "padded_reading_bench":
        c.shaded_rect(10, 26, 53, 40, fabric, corner=2)
        c.shaded_rect(8, 38, 55, 48, fabric, corner=1)
        c.shaded_ellipse(16, 36, 4.0, 3.2, ((238, 204, 134, 255), (214, 174, 102, 255), (174, 134, 74, 255)))
        c.rect(12, 48, 16, 62, WOOD_4[2])
        c.rect(47, 48, 51, 62, WOOD_4[2])
        c.rect(16, 56, 47, 58, WOOD_4[3])
    elif variant == "archive_supply_chest":
        # Domed chest resting cleanly down to y=62 (no gap!)
        c.shaded_ellipse(31.5, 32.0, 15.5, 6.5, WOOD_4)
        c.shaded_rect(16, 32, 47, 62, WOOD_4)
        c.rect(20, 30, 22, 62, METAL_4[2])
        c.rect(41, 30, 43, 62, METAL_4[2])
        c.line(16, 41, 47, 41, OUTLINE_SOFT)
        c.shaded_rect(29, 38, 34, 45, BRASS_4)
    elif variant == "cartographer_table":
        c.shaded_rect(10, 28, 53, 41, WOOD_4, corner=1)
        c.rect(13, 41, 17, 62, WOOD_4[2])
        c.rect(46, 41, 50, 62, WOOD_4[2])
        c.rect(17, 52, 46, 54, WOOD_4[3])
        # Unrolled parchment map + brass compass
        c.shaded_rect(16, 26, 42, 37, (CREAM, (218, 204, 174, 255), (184, 168, 138, 255)))
        c.line(21, 31, 36, 29, (188, 78, 62, 255))
        c.shaded_ellipse(46, 31, 3.2, 3.2, BRASS_4)
    elif variant == "tea_side_table":
        c.shaded_ellipse(31.5, 36.0, 14.0, 4.2, WOOD_4)
        c.shaded_capsule(31.5, 39, 31.5, 60, 2.8, WOOD_4)
        c.shaded_ellipse(31.5, 60.5, 9.5, 2.5, WOOD_4)
        # Ceramic teapot + teacup
        c.shaded_ellipse(28.0, 31.0, 4.2, 3.6, ((224, 238, 236, 255), (156, 204, 198, 255), (104, 152, 148, 255)))
        c.set(23, 30, (156, 204, 198, 255))
        c.shaded_rect(36, 31, 40, 35, (WHITE, CREAM, (186, 176, 162, 255)))
    else:  # oak_study_desk
        c.shaded_rect(10, 30, 53, 43, WOOD_4, corner=1)
        c.rect(12, 43, 18, 62, WOOD_4[2])
        c.rect(45, 43, 51, 62, WOOD_4[2])
        c.rect(13, 45, 17, 52, WOOD_4[1])
        c.rect(46, 45, 50, 52, WOOD_4[1])
        c.set(15, 48, BRASS_4[0])
        c.set(48, 48, BRASS_4[0])
        # Open ledger + feather quill
        c.shaded_rect(19, 27, 35, 36, (WHITE, CREAM, (186, 176, 162, 255)))
        c.line(27, 27, 27, 36, OUTLINE_SOFT)
        c.line(39, 28, 43, 22, WHITE)

    c.outline()
    # Ground contact shadow sole linking legs/plinth cleanly at y=63 through x=31..32
    c.rect(18, 63, 45, 63, OUTLINE)
    return c


def _draw_prop_cell(layer: str, variant: str) -> ArtCanvas:
    if layer == "FLOOR_RUG":
        return _draw_rug_prop(variant)
    if layer == "WALL_DECOR":
        return _draw_wall_decor_prop(variant)
    if layer == "WARM_LIGHT":
        return _draw_warm_light_prop(variant)
    return _draw_solid_furniture_prop(variant)


# --------------------------------------------------------------------------- #
# Manifests (100% preserved filenames/paths/IDs)
# --------------------------------------------------------------------------- #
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


def draw_sheet_cell(slot: str, variant: str, row: int, col: int) -> ArtCanvas:
    if slot == "body":
        return draw_body_cell(variant, row, col, dye_mask=False)
    if slot == "armor":
        return draw_armor_cell(variant, row, col)
    if slot == "hair":
        return draw_hair_cell(variant, row, col)
    if slot == "hat":
        return draw_hat_cell(variant, row, col)
    if slot == "cloak":
        return draw_cloak_cell(variant, row, col)
    if slot == "weapon":
        return draw_weapon_cell(variant, row, col)
    return draw_aura_cell(variant, row, col)


def generate_phase3_assets(root: Path) -> Tuple[int, List[str]]:
    sheets_dir: Path = root / "assets" / "sprites" / "sheets"
    pets_dir: Path = root / "assets" / "sprites" / "pets"
    frames_dir: Path = root / "assets" / "sprites" / "frames"
    props_dir: Path = root / "assets" / "sprites" / "props"
    count: int = 0
    errors: List[str] = []

    for filename, slot, variant in SHEET_MANIFEST:
        sheet = ArtCanvas(256, 256)
        for row in range(4):
            for col in range(4):
                cell = draw_sheet_cell(slot, variant, row, col)
                if slot == "body" and (cell.get(31, 63)[3] == 0 or cell.get(32, 63)[3] == 0):
                    errors.append(f"{filename}: row {row} col {col} missing foot pivot at y=63")
                sheet.blit_cell(cell, col, row)
        write_rgba_png(sheets_dir / filename, 256, 256, sheet.buf)
        count += 1

    for filename, variant in PET_MANIFEST:
        sheet = ArtCanvas(128, 128)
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

    for filename, layer, variant in PROP_MANIFEST:
        prop_canvas = _draw_prop_cell(layer, variant)
        write_rgba_png(props_dir / filename, 64, 64, prop_canvas.buf)
        count += 1

    return count, errors

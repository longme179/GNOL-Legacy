#!/usr/bin/env python3
"""
GNOL Legacy v4.10.0 — Artisan Zero-Clone Asset Generator
Generates 23 bespoke painterly pixel-art sprites in assets/v4_sprites/:
  - 5 custom enemies (completing 8/8 unique v4 enemy roster, zero clones)
  - 5 iconic 64x64 bosses (completing 5/5 bespoke v4 boss roster)
  - 5 custom 48x48 NPCs (completing 5/5 unique v4 NPC roster, zero clones)
  - 6 unique 32x32 secret Micro-POI world props (replacing reused chest icon)
  - 1 bespoke 32x32 arcane summon familiar (replacing legacy pet_lantern_wisp)
  - 1 bespoke 32x32 charred ember tree stump (replacing shared frost stump)

NEVER touches assets/sprites/ (sprite contract remains 100% intact).
"""
import math
import os
from PIL import Image, ImageDraw

OUT_DIR = "assets/v4_sprites"
os.makedirs(OUT_DIR, exist_ok=True)


def new_canvas(w: int, h: int) -> tuple[Image.Image, ImageDraw.ImageDraw]:
    im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    return im, ImageDraw.Draw(im)


def px(im: Image.Image, x: int, y: int, col: tuple[int, int, int, int]) -> None:
    if 0 <= x < im.width and 0 <= y < im.height:
        im.putpixel((x, y), col)


def add_outline(im: Image.Image, col: tuple[int, int, int, int] = (20, 18, 28, 255)) -> Image.Image:
    w, h = im.size
    out = im.copy()
    src = im.load()
    dst = out.load()
    for y in range(h):
        for x in range(w):
            if src[x, y][3] == 0:
                for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                    nx, ny = x + dx, y + dy
                    if 0 <= nx < w and 0 <= ny < h and src[nx, ny][3] > 180:
                        dst[x, y] = col
                        break
    return out


def save_sprite(im: Image.Image, name: str, outline_col=(20, 18, 28, 255)) -> str:
    if outline_col is not None:
        im = add_outline(im, outline_col)
    path = os.path.join(OUT_DIR, name)
    im.save(path)
    return path


# =============================================================================
# 1. FIVE CUSTOM ENEMIES (32x32, Ember Golem 40x40)
# =============================================================================

def make_enemy_ruin_beetle() -> Image.Image:
    """Moss-crusted ancient stone carapace beetle with glowing jade runes & brass mandibles."""
    im, d = new_canvas(32, 32)
    # Legs (6 armored dark bronze legs)
    leg_c = (74, 62, 54, 255)
    leg_hi = (118, 100, 82, 255)
    for ly in (11, 16, 21):
        d.line([(6, ly), (10, ly + 1)], fill=leg_c, width=2)
        d.line([(25, ly), (21, ly + 1)], fill=leg_c, width=2)
        px(im, 6, ly, leg_hi)
        px(im, 25, ly, leg_hi)
    # Rear stone shell (layered dome)
    d.ellipse([8, 9, 23, 25], fill=(82, 92, 96, 255))
    d.ellipse([9, 10, 22, 23], fill=(108, 120, 124, 255))
    d.ellipse([11, 11, 20, 19], fill=(138, 152, 154, 255))
    # Wing split seam
    d.line([(16, 10), (16, 24)], fill=(54, 62, 68, 255), width=1)
    # Moss patches on stone back
    for mx, my in [(11, 13), (12, 13), (11, 14), (19, 17), (20, 17), (20, 18), (13, 20), (14, 20)]:
        px(im, mx, my, (84, 152, 78, 255))
    for mx, my in [(12, 12), (20, 16)]:
        px(im, mx, my, (132, 198, 104, 255))
    # Glowing jade rune lines on carapace
    for rx, ry in [(12, 16), (13, 17), (14, 17), (19, 14), (18, 15), (17, 15)]:
        px(im, rx, ry, (92, 244, 186, 255))
    # Head + brass crest
    d.ellipse([11, 6, 20, 12], fill=(72, 66, 70, 255))
    d.rectangle([13, 7, 18, 10], fill=(176, 138, 68, 255))
    # Glowing amber eyes
    px(im, 13, 9, (255, 224, 96, 255))
    px(im, 18, 9, (255, 224, 96, 255))
    # Twin curved brass mandibles
    d.line([(12, 7), (10, 4), (13, 3)], fill=(214, 172, 84, 255), width=2)
    d.line([(19, 7), (21, 4), (18, 3)], fill=(214, 172, 84, 255), width=2)
    px(im, 12, 3, (255, 236, 158, 255))
    px(im, 19, 3, (255, 236, 158, 255))
    return im


def make_enemy_conduit_wisp() -> Image.Image:
    """Floating frost-arcane conduit wisp with orbiting copper-silver rings and crystal core."""
    im, d = new_canvas(32, 32)
    # Ethereal tail flame beneath
    d.polygon([(16, 29), (11, 21), (21, 21)], fill=(48, 132, 186, 200))
    d.polygon([(16, 26), (13, 20), (19, 20)], fill=(104, 214, 248, 230))
    # Outer orbiting arcane ring (tilted ellipse)
    d.arc([4, 11, 27, 21], 0, 360, fill=(138, 198, 226, 255), width=2)
    d.arc([6, 12, 25, 20], 180, 360, fill=(214, 244, 255, 255), width=1)
    # Brass lantern crown & base cap
    d.polygon([(16, 4), (12, 9), (20, 9)], fill=(176, 146, 86, 255))
    d.line([(13, 8), (19, 8)], fill=(238, 206, 128, 255))
    d.rectangle([13, 20, 18, 22], fill=(154, 124, 72, 255))
    # Luminous frost-crystal core
    d.ellipse([10, 9, 21, 20], fill=(72, 184, 236, 255))
    d.ellipse([12, 11, 19, 18], fill=(156, 236, 255, 255))
    d.ellipse([14, 12, 17, 15], fill=(242, 254, 255, 255))
    # Glowing arcane eyes inside core
    px(im, 13, 15, (28, 46, 82, 255))
    px(im, 18, 15, (28, 46, 82, 255))
    px(im, 13, 14, (255, 255, 255, 255))
    px(im, 18, 14, (255, 255, 255, 255))
    # Orbiting spark motes
    for sx, sy in [(5, 14), (26, 17), (10, 7), (22, 23)]:
        px(im, sx, sy, (218, 250, 255, 255))
    return im


def make_enemy_ember_golem() -> Image.Image:
    """40x40 heavy volcanic basalt golem with glowing magma furnace core and chunky fists."""
    im, d = new_canvas(40, 40)
    dark = (46, 40, 48, 255)
    mid = (72, 64, 76, 255)
    hi = (108, 98, 112, 255)
    lava1 = (236, 82, 28, 255)
    lava2 = (255, 166, 48, 255)
    lava3 = (255, 242, 148, 255)
    # Chunky legs
    d.rectangle([11, 29, 17, 36], fill=dark)
    d.rectangle([22, 29, 28, 36], fill=dark)
    d.rectangle([12, 30, 16, 35], fill=mid)
    d.rectangle([23, 30, 27, 35], fill=mid)
    # Heavy arms & fists
    d.rounded_rectangle([3, 14, 11, 28], radius=2, fill=dark)
    d.rounded_rectangle([28, 14, 36, 28], radius=2, fill=dark)
    d.rectangle([4, 15, 10, 24], fill=mid)
    d.rectangle([29, 15, 35, 24], fill=mid)
    # Glowing lava knuckles
    d.line([(4, 26), (9, 26)], fill=lava1, width=2)
    d.line([(30, 26), (35, 26)], fill=lava1, width=2)
    px(im, 6, 26, lava2)
    px(im, 33, 26, lava2)
    # Massive basalt torso
    d.polygon([(9, 11), (30, 11), (28, 30), (11, 30)], fill=dark)
    d.polygon([(11, 12), (28, 12), (26, 28), (13, 28)], fill=mid)
    # Shoulder ridges
    d.rectangle([8, 10, 15, 14], fill=hi)
    d.rectangle([24, 10, 31, 14], fill=hi)
    # Magma furnace core in chest
    d.polygon([(16, 15), (23, 15), (22, 25), (17, 25)], fill=lava1)
    d.rectangle([17, 17, 22, 23], fill=lava2)
    d.rectangle([18, 18, 21, 21], fill=lava3)
    # Glowing magma cracks across chest
    d.line([(12, 17), (16, 19)], fill=lava1)
    d.line([(27, 17), (23, 19)], fill=lava1)
    d.line([(14, 24), (17, 23)], fill=lava2)
    d.line([(25, 24), (22, 23)], fill=lava2)
    # Horned obsidian head
    d.rectangle([14, 5, 25, 12], fill=dark)
    d.rectangle([15, 6, 24, 11], fill=mid)
    d.polygon([(14, 6), (11, 2), (16, 5)], fill=hi)
    d.polygon([(25, 6), (28, 2), (23, 5)], fill=hi)
    # Blazing visor eyes
    d.rectangle([16, 8, 18, 9], fill=lava3)
    d.rectangle([21, 8, 23, 9], fill=lava3)
    return im


def make_enemy_frost_stalker() -> Image.Image:
    """Sleek crystalline ice-wolf/stalker with jagged glacial back spines and pale cyan fur."""
    im, d = new_canvas(32, 32)
    fur_d = (56, 98, 138, 255)
    fur_m = (96, 154, 198, 255)
    fur_l = (162, 214, 242, 255)
    ice_c = (196, 246, 255, 255)
    # Legs (agile prowling stance)
    d.line([(9, 21), (7, 28)], fill=fur_d, width=2)
    d.line([(13, 21), (13, 28)], fill=fur_m, width=2)
    d.line([(20, 21), (19, 28)], fill=fur_d, width=2)
    d.line([(23, 20), (25, 28)], fill=fur_m, width=2)
    # Spiky frost tail
    d.polygon([(23, 17), (29, 12), (27, 19)], fill=fur_l)
    d.line([(25, 16), (29, 12)], fill=ice_c)
    # Sleek body
    d.ellipse([8, 13, 24, 23], fill=fur_d)
    d.ellipse([9, 14, 23, 21], fill=fur_m)
    d.ellipse([10, 14, 19, 19], fill=fur_l)
    # Jagged glacial crystal spines along back
    d.polygon([(13, 14), (15, 8), (17, 14)], fill=ice_c)
    d.polygon([(17, 14), (20, 9), (21, 15)], fill=(138, 224, 252, 255))
    d.polygon([(20, 15), (24, 11), (23, 16)], fill=ice_c)
    # Snarling wolf head (facing left-forward)
    d.polygon([(4, 15), (9, 10), (14, 11), (13, 19), (7, 19)], fill=fur_m)
    d.polygon([(4, 15), (8, 13), (10, 17), (5, 18)], fill=fur_l)
    # Pointed ears
    d.polygon([(9, 11), (10, 6), (12, 11)], fill=fur_d)
    d.polygon([(12, 11), (14, 7), (14, 12)], fill=fur_l)
    # Glowing frost eye & icy fangs
    px(im, 8, 14, (255, 255, 255, 255))
    px(im, 9, 14, (112, 246, 255, 255))
    px(im, 6, 18, (240, 252, 255, 255))
    px(im, 8, 18, (240, 252, 255, 255))
    return im


def make_enemy_magma_imp() -> Image.Image:
    """Horned winged caldera imp with crimson-obsidian skin, glowing belly & barbed ember tail."""
    im, d = new_canvas(32, 32)
    skin_d = (118, 28, 34, 255)
    skin_m = (182, 48, 42, 255)
    skin_l = (232, 92, 54, 255)
    wing_c = (78, 26, 38, 255)
    gold = (255, 218, 84, 255)
    # Bat-like volcanic wings
    d.polygon([(12, 15), (3, 9), (5, 18), (11, 19)], fill=wing_c)
    d.polygon([(20, 15), (29, 9), (27, 18), (21, 19)], fill=wing_c)
    d.line([(4, 10), (11, 15)], fill=skin_m)
    d.line([(28, 10), (21, 15)], fill=skin_m)
    # Barbed fiery tail
    d.line([(20, 23), (26, 24), (27, 20)], fill=skin_d, width=2)
    d.polygon([(27, 18), (29, 21), (25, 21)], fill=gold)
    # Legs
    d.line([(13, 23), (12, 28)], fill=skin_d, width=2)
    d.line([(19, 23), (20, 28)], fill=skin_d, width=2)
    # Torso with glowing molten belly
    d.ellipse([11, 15, 21, 25], fill=skin_d)
    d.ellipse([12, 16, 20, 24], fill=skin_m)
    d.ellipse([14, 18, 18, 23], fill=(255, 162, 52, 255))
    # Head + curved obsidian horns
    d.ellipse([10, 7, 22, 17], fill=skin_m)
    d.ellipse([12, 8, 20, 15], fill=skin_l)
    d.line([(12, 8), (8, 4), (10, 3)], fill=(58, 44, 52, 255), width=2)
    d.line([(20, 8), (24, 4), (22, 3)], fill=(58, 44, 52, 255), width=2)
    # Mischievous glowing eyes & grin
    d.rectangle([12, 11, 14, 12], fill=gold)
    d.rectangle([18, 11, 20, 12], fill=gold)
    d.line([(14, 15), (18, 15)], fill=(255, 234, 132, 255))
    return im


# =============================================================================
# 2. FIVE ICONIC 64x64 BOSSES
# =============================================================================

def make_boss_briar_stag() -> Image.Image:
    """64x64 towering mossy forest guardian stag with blooming thorny antlers & emerald heart."""
    im, d = new_canvas(64, 64)
    bark_d = (58, 42, 32, 255)
    bark_m = (94, 68, 48, 255)
    bark_l = (132, 98, 68, 255)
    moss_d = (44, 108, 56, 255)
    moss_m = (78, 158, 76, 255)
    moss_l = (134, 208, 102, 255)
    glow = (98, 255, 184, 255)
    petal = (248, 136, 172, 255)
    # Sweeping thorny antlers (left & right)
    d.line([(25, 19), (14, 10), (7, 5)], fill=bark_m, width=3)
    d.line([(14, 10), (15, 3)], fill=bark_l, width=2)
    d.line([(19, 14), (10, 15)], fill=bark_d, width=2)
    d.line([(39, 19), (50, 10), (57, 5)], fill=bark_m, width=3)
    d.line([(50, 10), (49, 3)], fill=bark_l, width=2)
    d.line([(45, 14), (54, 15)], fill=bark_d, width=2)
    # Foliage & blossoms tangled in antlers
    for bx, by in [(9, 6), (15, 4), (11, 14), (55, 6), (49, 4), (53, 14)]:
        d.ellipse([bx - 3, by - 2, bx + 3, by + 2], fill=moss_m)
        px(im, bx, by, petal)
        px(im, bx + 1, by - 1, (255, 224, 132, 255))
    # Root-like legs & hooves
    for lx in (17, 24, 38, 45):
        d.rectangle([lx - 2, 43, lx + 2, 58], fill=bark_d)
        d.rectangle([lx - 1, 44, lx + 1, 56], fill=bark_m)
        d.rectangle([lx - 2, 56, lx + 2, 59], fill=(38, 30, 28, 255))
    # Massive mossy body & shoulders
    d.ellipse([14, 27, 50, 49], fill=bark_d)
    d.ellipse([16, 28, 48, 46], fill=bark_m)
    # Moss mantle over back & neck
    d.ellipse([17, 24, 47, 39], fill=moss_d)
    d.ellipse([20, 25, 44, 36], fill=moss_m)
    d.ellipse([24, 26, 40, 32], fill=moss_l)
    # Glowing emerald heart-rune in chest
    d.polygon([(32, 34), (37, 40), (32, 46), (27, 40)], fill=(38, 186, 128, 255))
    d.polygon([(32, 36), (35, 40), (32, 44), (29, 40)], fill=glow)
    d.rectangle([31, 39, 33, 41], fill=(232, 255, 244, 255))
    # Regal stag neck & sculpted wooden skull-head
    d.polygon([(26, 29), (38, 29), (36, 17), (28, 17)], fill=bark_m)
    d.polygon([(25, 16), (39, 16), (36, 28), (32, 31), (28, 28)], fill=bark_l)
    # Glowing spirit eyes
    d.rectangle([27, 21, 30, 23], fill=glow)
    d.rectangle([34, 21, 37, 23], fill=glow)
    px(im, 28, 22, (255, 255, 255, 255))
    px(im, 35, 22, (255, 255, 255, 255))
    return im


def make_boss_tide_automaton() -> Image.Image:
    """64x64 sunken bronze colossus with barnacles, glowing aqua hydro-turbine & trident arm."""
    im, d = new_canvas(64, 64)
    br_d = (68, 54, 38, 255)
    br_m = (128, 102, 64, 255)
    br_l = (188, 156, 98, 255)
    patina = (58, 138, 134, 255)
    aqua = (84, 236, 255, 255)
    aqua_hi = (212, 252, 255, 255)
    # Heavy piston legs
    d.rectangle([18, 45, 27, 59], fill=br_d)
    d.rectangle([37, 45, 46, 59], fill=br_d)
    d.rectangle([20, 46, 25, 57], fill=br_m)
    d.rectangle([39, 46, 44, 57], fill=br_m)
    d.rectangle([17, 56, 28, 60], fill=patina)
    d.rectangle([36, 56, 47, 60], fill=patina)
    # Left armored shield-arm
    d.rounded_rectangle([6, 21, 17, 45], radius=3, fill=br_d)
    d.rectangle([8, 23, 15, 42], fill=br_m)
    d.rectangle([9, 25, 13, 38], fill=patina)
    # Right arm wielding glowing hydro-trident
    d.rounded_rectangle([47, 21, 56, 42], radius=3, fill=br_d)
    d.rectangle([49, 23, 54, 40], fill=br_m)
    d.line([(57, 8), (57, 56)], fill=br_l, width=3)
    d.line([(52, 14), (62, 14)], fill=br_l, width=2)
    d.line([(52, 14), (52, 7)], fill=aqua, width=2)
    d.line([(57, 14), (57, 4)], fill=aqua_hi, width=2)
    d.line([(62, 14), (62, 7)], fill=aqua, width=2)
    # Hulking bronze torso
    d.polygon([(14, 18), (50, 18), (46, 46), (18, 46)], fill=br_d)
    d.polygon([(16, 20), (48, 20), (44, 44), (20, 44)], fill=br_m)
    # Verdigris shoulder pauldrons
    d.ellipse([10, 14, 25, 26], fill=patina)
    d.ellipse([39, 14, 54, 26], fill=patina)
    d.ellipse([13, 16, 22, 22], fill=br_l)
    d.ellipse([42, 16, 51, 22], fill=br_l)
    # Glowing hydro-turbine chest core
    d.ellipse([23, 24, 41, 42], fill=(28, 68, 86, 255))
    d.ellipse([25, 26, 39, 40], fill=(42, 164, 204, 255))
    d.ellipse([28, 29, 36, 37], fill=aqua)
    d.ellipse([30, 31, 34, 35], fill=aqua_hi)
    # Diving-bell automaton helmet
    d.ellipse([23, 7, 41, 22], fill=br_d)
    d.ellipse([25, 8, 39, 20], fill=br_m)
    d.ellipse([27, 9, 37, 15], fill=br_l)
    # Glowing porthole visor
    d.ellipse([27, 12, 37, 19], fill=(24, 52, 72, 255))
    d.rectangle([29, 14, 35, 17], fill=aqua)
    d.line([(32, 12), (32, 19)], fill=br_d)
    return im


def make_boss_frost_archon() -> Image.Image:
    """64x64 floating crystalline ice monarch with jagged glacial crown & prismatic aura."""
    im, d = new_canvas(64, 64)
    ice_d = (42, 82, 134, 255)
    ice_m = (84, 164, 218, 255)
    ice_l = (158, 228, 252, 255)
    ice_w = (232, 252, 255, 255)
    royal = (56, 48, 118, 255)
    # Orbiting crystalline ice shards
    d.polygon([(8, 28), (12, 18), (15, 28), (12, 36)], fill=ice_l)
    d.polygon([(56, 28), (52, 18), (49, 28), (52, 36)], fill=ice_l)
    d.polygon([(10, 27), (12, 21), (13, 27)], fill=ice_w)
    d.polygon([(54, 27), (52, 21), (51, 27)], fill=ice_w)
    # Floating tattered glacial cloak
    d.polygon([(32, 22), (14, 50), (22, 58), (32, 52), (42, 58), (50, 50)], fill=royal)
    d.polygon([(32, 24), (18, 48), (25, 53), (32, 48), (39, 53), (46, 48)], fill=ice_d)
    # Crystalline shoulder wings
    d.polygon([(15, 24), (28, 22), (25, 36), (16, 33)], fill=ice_m)
    d.polygon([(49, 24), (36, 22), (39, 36), (48, 33)], fill=ice_m)
    d.line([(16, 24), (26, 24)], fill=ice_w, width=2)
    d.line([(38, 24), (48, 24)], fill=ice_w, width=2)
    # Armored frost torso & diamond core
    d.polygon([(24, 24), (40, 24), (36, 46), (28, 46)], fill=ice_m)
    d.polygon([(32, 28), (37, 35), (32, 42), (27, 35)], fill=ice_l)
    d.polygon([(32, 30), (35, 35), (32, 40), (29, 35)], fill=ice_w)
    # Regal masked face
    d.polygon([(26, 12), (38, 12), (36, 23), (32, 25), (28, 23)], fill=ice_d)
    d.polygon([(28, 14), (36, 14), (35, 21), (29, 21)], fill=(28, 36, 72, 255))
    # Piercing cyan eyes
    d.rectangle([29, 17, 31, 18], fill=ice_w)
    d.rectangle([33, 17, 35, 18], fill=ice_w)
    # Towering 5-spire glacial crown
    d.polygon([(23, 14), (20, 6), (27, 12)], fill=ice_m)
    d.polygon([(27, 13), (27, 4), (31, 12)], fill=ice_l)
    d.polygon([(29, 12), (32, 2), (35, 12)], fill=ice_w)
    d.polygon([(33, 12), (37, 4), (37, 13)], fill=ice_l)
    d.polygon([(37, 12), (44, 6), (41, 14)], fill=ice_m)
    return im


def make_boss_ember_titan() -> Image.Image:
    """64x64 volcanic obsidian juggernaut with roaring magma furnace ribcage & volcanic crown."""
    im, d = new_canvas(64, 64)
    obs_d = (36, 28, 36, 255)
    obs_m = (64, 52, 62, 255)
    obs_l = (98, 84, 96, 255)
    mag_r = (218, 52, 24, 255)
    mag_o = (255, 138, 32, 255)
    mag_y = (255, 236, 118, 255)
    # Pillar legs
    d.rectangle([17, 45, 27, 60], fill=obs_d)
    d.rectangle([37, 45, 47, 60], fill=obs_d)
    d.rectangle([19, 46, 25, 58], fill=obs_m)
    d.rectangle([39, 46, 45, 58], fill=obs_m)
    d.line([(20, 52), (24, 55)], fill=mag_o, width=2)
    d.line([(40, 52), (44, 55)], fill=mag_o, width=2)
    # Colossal volcanic fists
    d.rounded_rectangle([4, 22, 16, 47], radius=3, fill=obs_d)
    d.rounded_rectangle([48, 22, 60, 47], radius=3, fill=obs_d)
    d.rectangle([6, 24, 14, 41], fill=obs_m)
    d.rectangle([50, 24, 58, 41], fill=obs_m)
    d.rectangle([6, 41, 14, 45], fill=mag_r)
    d.rectangle([50, 41, 58, 45], fill=mag_r)
    d.line([(7, 43), (13, 43)], fill=mag_y, width=2)
    d.line([(51, 43), (57, 43)], fill=mag_y, width=2)
    # Volcanic shoulder spikes
    d.polygon([(8, 22), (12, 8), (22, 18)], fill=obs_d)
    d.polygon([(56, 22), (52, 8), (42, 18)], fill=obs_d)
    d.line([(12, 10), (16, 18)], fill=mag_o, width=2)
    d.line([(52, 10), (48, 18)], fill=mag_o, width=2)
    # Massive torso & roaring magma furnace ribcage
    d.polygon([(14, 16), (50, 16), (46, 47), (18, 47)], fill=obs_d)
    d.polygon([(17, 18), (47, 18), (43, 45), (21, 45)], fill=obs_m)
    # Furnace cavity
    d.ellipse([22, 22, 42, 42], fill=mag_r)
    d.ellipse([24, 24, 40, 40], fill=mag_o)
    d.ellipse([27, 27, 37, 37], fill=mag_y)
    # Obsidian rib bars across furnace
    for ry in (26, 31, 36):
        d.line([(21, ry), (29, ry + 1)], fill=obs_d, width=2)
        d.line([(43, ry), (35, ry + 1)], fill=obs_d, width=2)
    # Horned volcanic head
    d.polygon([(23, 8), (41, 8), (39, 20), (25, 20)], fill=obs_d)
    d.polygon([(25, 10), (39, 10), (37, 18), (27, 18)], fill=obs_l)
    # Volcanic flame crown
    d.polygon([(24, 9), (26, 2), (30, 9)], fill=mag_o)
    d.polygon([(29, 9), (32, 1), (35, 9)], fill=mag_y)
    d.polygon([(34, 9), (38, 2), (40, 9)], fill=mag_o)
    # Blazing eyes
    d.rectangle([26, 13, 30, 15], fill=mag_y)
    d.rectangle([34, 13, 38, 15], fill=mag_y)
    return im


def make_boss_astral_wyrm() -> Image.Image:
    """64x64 coiled cosmic starlight dragon-serpent with nebula scales & golden constellation crest."""
    im, d = new_canvas(64, 64)
    neb_d = (38, 24, 78, 255)
    neb_m = (84, 48, 152, 255)
    neb_l = (144, 96, 218, 255)
    star_c = (118, 244, 255, 255)
    gold = (255, 212, 92, 255)
    gold_hi = (255, 248, 188, 255)
    # Golden celestial halo behind head
    d.arc([16, 4, 48, 34], 0, 360, fill=gold, width=2)
    # Coiled serpentine body (S-curve rings)
    pts = [
        (16, 52, 10), (26, 54, 11), (38, 52, 11), (48, 45, 10),
        (50, 34, 9), (42, 28, 9), (24, 34, 10), (14, 30, 9),
        (16, 20, 9), (24, 16, 10),
    ]
    for cx, cy, r in pts:
        d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=neb_d)
    for cx, cy, r in pts:
        r2 = max(3, r - 2)
        d.ellipse([cx - r2, cy - r2, cx + r2, cy + r2], fill=neb_m)
    for cx, cy, r in pts:
        r3 = max(2, r - 5)
        d.ellipse([cx - r3, cy - r3, cx + r3, cy + r3], fill=neb_l)
        px(im, cx, cy, star_c)
    # Golden starlight dorsal spines along coils
    for sx, sy in [(11, 46), (26, 44), (48, 39), (46, 26), (13, 24)]:
        d.polygon([(sx, sy - 4), (sx + 3, sy + 1), (sx - 3, sy + 1)], fill=gold)
    # Dragon head (centered upper-middle, regal & fierce)
    d.polygon([(22, 12), (42, 12), (45, 22), (32, 30), (19, 22)], fill=neb_d)
    d.polygon([(24, 14), (40, 14), (42, 21), (32, 27), (22, 21)], fill=neb_m)
    d.polygon([(27, 15), (37, 15), (35, 22), (29, 22)], fill=neb_l)
    # Sweeping golden astral horns
    d.line([(24, 14), (14, 6), (10, 9)], fill=gold, width=3)
    d.line([(40, 14), (50, 6), (54, 9)], fill=gold, width=3)
    px(im, 14, 6, gold_hi)
    px(im, 50, 6, gold_hi)
    # Luminous constellation eyes & third star-eye
    d.rectangle([25, 19, 29, 21], fill=star_c)
    d.rectangle([35, 19, 39, 21], fill=star_c)
    px(im, 27, 20, (255, 255, 255, 255))
    px(im, 37, 20, (255, 255, 255, 255))
    d.polygon([(32, 13), (34, 16), (32, 19), (30, 16)], fill=gold_hi)
    # Floating star motes around wyrm
    for mx, my in [(8, 18), (56, 19), (8, 40), (55, 52), (32, 5)]:
        px(im, mx, my, gold_hi)
        px(im, mx - 1, my, star_c)
        px(im, mx + 1, my, star_c)
    return im


# =============================================================================
# 3. FIVE CUSTOM 48x48 NPCS (MATCHING HERO PROPORTIONS, ZERO CLONES)
# =============================================================================

def _draw_npc_base(im: Image.Image, d: ImageDraw.ImageDraw, skin=(242, 200, 164, 255),
                   skin_s=(204, 154, 118, 255), boot=(66, 46, 36, 255)) -> None:
    # Boots
    d.rectangle([17, 38, 22, 43], fill=boot)
    d.rectangle([26, 38, 31, 43], fill=boot)
    # Head oval
    d.ellipse([17, 10, 31, 24], fill=skin_s)
    d.ellipse([18, 10, 30, 22], fill=skin)
    # Crisp eyes
    d.rectangle([20, 16, 21, 18], fill=(32, 26, 38, 255))
    d.rectangle([27, 16, 28, 18], fill=(32, 26, 38, 255))
    px(im, 20, 16, (255, 255, 255, 255))
    px(im, 27, 16, (255, 255, 255, 255))


def make_npc_guide_lyra() -> Image.Image:
    """Herbalist & Guide: forest-green cloak, warm auburn hair, gold leaf clasp & chronicle satchel."""
    im, d = new_canvas(48, 48)
    _draw_npc_base(im, d)
    # Flowing auburn hair behind shoulders
    d.ellipse([15, 8, 33, 24], fill=(142, 68, 42, 255))
    _draw_npc_base(im, d)
    # Hair bangs & top
    d.arc([16, 8, 32, 19], 180, 360, fill=(176, 88, 52, 255), width=4)
    d.rectangle([17, 9, 31, 13], fill=(176, 88, 52, 255))
    # Herbalist emerald cloak & tunic
    d.polygon([(14, 24), (34, 24), (36, 40), (12, 40)], fill=(42, 104, 66, 255))
    d.polygon([(17, 25), (31, 25), (32, 39), (16, 39)], fill=(64, 142, 88, 255))
    # Cream inner dress & leather belt
    d.rectangle([21, 26, 27, 39], fill=(236, 222, 188, 255))
    d.rectangle([16, 32, 32, 34], fill=(104, 68, 42, 255))
    # Gold leaf clasp & chronicle satchel
    d.ellipse([22, 24, 26, 27], fill=(242, 198, 76, 255))
    d.rectangle([30, 31, 36, 38], fill=(138, 86, 48, 255))
    d.rectangle([31, 32, 35, 35], fill=(252, 232, 138, 255))
    # Leaf hair ornament
    d.polygon([(29, 9), (34, 7), (32, 12)], fill=(122, 212, 104, 255))
    return im


def make_npc_smith_borin() -> Image.Image:
    """Master Blacksmith: stocky build, braided copper beard, leather forge apron & glowing hammer."""
    im, d = new_canvas(48, 48)
    _draw_npc_base(im, d, skin=(232, 180, 146, 255), skin_s=(192, 138, 106, 255))
    # Thick copper hair & bushy beard
    d.rectangle([16, 8, 32, 13], fill=(154, 72, 36, 255))
    d.polygon([(17, 19), (31, 19), (29, 28), (24, 30), (19, 28)], fill=(166, 78, 38, 255))
    d.line([(21, 22), (21, 27)], fill=(208, 114, 58, 255))
    d.line([(27, 22), (27, 27)], fill=(208, 114, 58, 255))
    # Broad shoulders & slate tunic
    d.rectangle([12, 24, 36, 39], fill=(74, 70, 82, 255))
    # Sooty leather blacksmith apron
    d.rectangle([17, 26, 31, 40], fill=(116, 68, 42, 255))
    d.rectangle([19, 27, 29, 38], fill=(144, 88, 54, 255))
    d.rectangle([17, 32, 31, 34], fill=(64, 42, 32, 255))
    d.rectangle([23, 32, 25, 34], fill=(238, 198, 86, 255))
    # Glowing forge hammer held in right hand
    d.line([(36, 36), (39, 20)], fill=(126, 82, 46, 255), width=2)
    d.rectangle([34, 16, 43, 22], fill=(94, 104, 118, 255))
    d.rectangle([35, 17, 42, 20], fill=(156, 168, 184, 255))
    d.line([(35, 21), (42, 21)], fill=(255, 138, 42, 255))
    return im


def make_npc_merchant_pip() -> Image.Image:
    """Traveling Merchant: plum velvet hood, golden scarf, overflowing pack & coin pouch."""
    im, d = new_canvas(48, 48)
    # Oversized merchant backpack behind shoulders
    d.rounded_rectangle([10, 18, 38, 36], radius=4, fill=(112, 74, 44, 255))
    d.rectangle([12, 16, 17, 20], fill=(186, 152, 82, 255))
    d.rectangle([31, 16, 36, 20], fill=(82, 158, 146, 255))
    _draw_npc_base(im, d)
    # Plum velvet merchant hood
    d.polygon([(14, 16), (24, 5), (34, 16), (32, 23), (16, 23)], fill=(108, 48, 102, 255))
    d.ellipse([18, 11, 30, 22], fill=(242, 200, 164, 255))
    d.rectangle([20, 16, 21, 18], fill=(32, 26, 38, 255))
    d.rectangle([27, 16, 28, 18], fill=(32, 26, 38, 255))
    # Plum vest & golden scarf
    d.polygon([(15, 24), (33, 24), (35, 40), (13, 40)], fill=(124, 56, 114, 255))
    d.rectangle([19, 25, 29, 38], fill=(168, 86, 142, 255))
    d.rectangle([16, 23, 32, 27], fill=(244, 194, 68, 255))
    d.rectangle([28, 26, 31, 33], fill=(244, 194, 68, 255))
    # Gleaming gold coin pouch
    d.ellipse([12, 31, 19, 38], fill=(236, 182, 54, 255))
    px(im, 15, 34, (255, 246, 172, 255))
    return im


def make_npc_alchemist_mira() -> Image.Image:
    """Alchemist: indigo scholar robes, silver hair, brass goggles & bubbling cyan potion flask."""
    im, d = new_canvas(48, 48)
    # Silver hair
    d.ellipse([15, 8, 33, 24], fill=(196, 206, 224, 255))
    _draw_npc_base(im, d)
    d.rectangle([17, 9, 31, 13], fill=(224, 232, 246, 255))
    # Brass alchemist goggles resting on forehead
    d.rectangle([17, 11, 31, 14], fill=(154, 116, 52, 255))
    d.ellipse([18, 10, 23, 15], fill=(92, 228, 244, 255))
    d.ellipse([25, 10, 30, 15], fill=(92, 228, 244, 255))
    px(im, 20, 12, (255, 255, 255, 255))
    px(im, 27, 12, (255, 255, 255, 255))
    # Indigo alchemist coat & teal trim
    d.polygon([(14, 24), (34, 24), (37, 41), (11, 41)], fill=(48, 56, 114, 255))
    d.polygon([(17, 25), (31, 25), (33, 40), (15, 40)], fill=(72, 84, 154, 255))
    d.rectangle([22, 25, 26, 40], fill=(64, 176, 196, 255))
    # Bubbling cyan elixir flask in left hand
    d.ellipse([33, 29, 41, 37], fill=(58, 214, 236, 255))
    d.ellipse([35, 31, 39, 35], fill=(176, 250, 255, 255))
    d.rectangle([36, 26, 38, 30], fill=(214, 232, 242, 255))
    px(im, 37, 24, (176, 250, 255, 255))
    return im


def make_npc_angler_finn() -> Image.Image:
    """Angler: wide-brimmed straw sunhat, sea-teal vest, bamboo fishing rod & woven creel."""
    im, d = new_canvas(48, 48)
    # Bamboo fishing rod slung diagonally behind shoulder
    d.line([(10, 38), (40, 8)], fill=(196, 162, 86, 255), width=2)
    d.line([(40, 8), (41, 24)], fill=(214, 238, 248, 220), width=1)
    d.ellipse([39, 23, 43, 27], fill=(238, 72, 64, 255))
    _draw_npc_base(im, d, skin=(234, 186, 146, 255), skin_s=(194, 144, 108, 255))
    # Wide-brimmed woven straw fishing hat
    d.ellipse([10, 9, 38, 16], fill=(208, 172, 88, 255))
    d.ellipse([16, 5, 32, 13], fill=(234, 198, 108, 255))
    d.rectangle([16, 11, 32, 13], fill=(48, 128, 146, 255))
    # Sea-teal oilskin vest & cream shirt
    d.polygon([(15, 24), (33, 24), (34, 39), (14, 39)], fill=(42, 122, 138, 255))
    d.rectangle([20, 25, 28, 38], fill=(228, 222, 204, 255))
    d.rectangle([15, 25, 19, 37], fill=(64, 158, 174, 255))
    d.rectangle([29, 25, 33, 37], fill=(64, 158, 174, 255))
    # Woven fishing creel basket at hip
    d.rounded_rectangle([10, 31, 18, 38], radius=2, fill=(174, 128, 68, 255))
    d.line([(11, 34), (17, 34)], fill=(122, 86, 44, 255))
    return im


# =============================================================================
# 4. SIX UNIQUE 32x32 SECRET MICRO-POI WORLD SPRITES
# =============================================================================

def make_poi_wayfarer_camp() -> Image.Image:
    """Overgrown Wayfarer Camp: mossy bedroll, campfire stone ring with embers & supply pack."""
    im, d = new_canvas(32, 32)
    # Stone campfire ring (bottom-left)
    d.ellipse([4, 18, 16, 27], fill=(104, 108, 114, 255))
    d.ellipse([6, 20, 14, 25], fill=(48, 34, 32, 255))
    # Warm glowing embers & small flame
    d.polygon([(10, 14), (7, 22), (13, 22)], fill=(244, 112, 36, 255))
    d.polygon([(10, 17), (8, 22), (12, 22)], fill=(255, 224, 96, 255))
    # Canvas bedroll & wooden crate (right)
    d.rounded_rectangle([16, 12, 28, 26], radius=3, fill=(138, 92, 54, 255))
    d.rectangle([17, 13, 27, 18], fill=(182, 134, 82, 255))
    d.rounded_rectangle([14, 8, 26, 14], radius=2, fill=(76, 138, 78, 255))
    d.line([(16, 10), (24, 10)], fill=(128, 194, 108, 255))
    return im


def make_poi_sunken_pedestal() -> Image.Image:
    """Sunken Relic Pedestal: mossy carved aqueduct plinth cradling a glowing aqua orb."""
    im, d = new_canvas(32, 32)
    # Carved aqueduct stone base & pillar
    d.rectangle([7, 24, 24, 29], fill=(84, 104, 110, 255))
    d.rectangle([10, 14, 21, 25], fill=(112, 134, 140, 255))
    d.rectangle([8, 12, 23, 16], fill=(144, 168, 172, 255))
    # Moss draping down pedestal
    d.rectangle([10, 15, 13, 21], fill=(72, 156, 84, 255))
    d.rectangle([19, 15, 21, 19], fill=(72, 156, 84, 255))
    # Glowing aqua relic orb levitating above
    d.ellipse([11, 3, 20, 12], fill=(48, 186, 228, 255))
    d.ellipse([13, 5, 18, 10], fill=(146, 244, 255, 255))
    px(im, 14, 6, (255, 255, 255, 255))
    return im


def make_poi_frost_geode() -> Image.Image:
    """Frostglass Crystal Geode: cracked slate boulder bursting with sparkling cyan crystals."""
    im, d = new_canvas(32, 32)
    # Cracked dark-slate boulder shell
    d.ellipse([4, 14, 27, 29], fill=(64, 74, 92, 255))
    d.ellipse([6, 16, 25, 27], fill=(92, 106, 128, 255))
    # Bursting frostglass crystal spires
    d.polygon([(11, 20), (8, 8), (15, 16)], fill=(96, 208, 244, 255))
    d.polygon([(14, 21), (16, 4), (20, 19)], fill=(158, 238, 255, 255))
    d.polygon([(18, 21), (24, 9), (23, 22)], fill=(112, 220, 248, 255))
    d.line([(16, 5), (16, 17)], fill=(242, 254, 255, 255))
    px(im, 10, 10, (242, 254, 255, 255))
    px(im, 23, 11, (242, 254, 255, 255))
    return im


def make_poi_ember_cache() -> Image.Image:
    """Caldera Smuggler's Cache: iron-banded volcanic strongbox with glowing ember-rune lock."""
    im, d = new_canvas(32, 32)
    # Basalt outcrop base
    d.ellipse([4, 22, 27, 29], fill=(56, 46, 54, 255))
    # Iron-banded obsidian strongbox
    d.rounded_rectangle([6, 10, 25, 25], radius=2, fill=(52, 44, 56, 255))
    d.rectangle([8, 12, 23, 23], fill=(84, 68, 82, 255))
    # Forged bronze straps
    d.rectangle([10, 10, 12, 25], fill=(176, 124, 64, 255))
    d.rectangle([19, 10, 21, 25], fill=(176, 124, 64, 255))
    d.rectangle([6, 15, 25, 17], fill=(142, 98, 52, 255))
    # Glowing ember-rune lock
    d.rectangle([14, 14, 17, 19], fill=(244, 92, 32, 255))
    d.rectangle([15, 15, 16, 17], fill=(255, 232, 118, 255))
    return im


def make_poi_mine_cart() -> Image.Image:
    """Abandoned Miner's Cart: iron-rimmed wooden minecart overflowing with copper & brass lamp."""
    im, d = new_canvas(32, 32)
    # Short iron rail & sleepers
    d.line([(3, 27), (28, 27)], fill=(124, 132, 146, 255), width=2)
    # Iron wheels
    d.ellipse([8, 22, 14, 28], fill=(64, 68, 78, 255))
    d.ellipse([18, 22, 24, 28], fill=(64, 68, 78, 255))
    px(im, 11, 25, (164, 172, 184, 255))
    px(im, 21, 25, (164, 172, 184, 255))
    # Overflowing copper ore mound
    d.ellipse([7, 8, 24, 17], fill=(186, 102, 54, 255))
    for ox, oy in [(10, 11), (14, 9), (19, 11), (16, 12)]:
        d.rectangle([ox, oy, ox + 2, oy + 2], fill=(246, 168, 92, 255))
    # Cart body
    d.polygon([(5, 13), (26, 13), (24, 24), (7, 24)], fill=(96, 72, 54, 255))
    d.rectangle([6, 13, 25, 15], fill=(138, 146, 158, 255))
    # Hanging glowing miner's lamp
    d.rectangle([24, 14, 28, 20], fill=(255, 218, 92, 255))
    px(im, 26, 17, (255, 252, 218, 255))
    return im


def make_poi_frozen_stash() -> Image.Image:
    """Sealed Glacial Stash: starlight-gilded reliquary half-encased in ice shards."""
    im, d = new_canvas(32, 32)
    # Ornate gold-and-indigo reliquary chest
    d.rounded_rectangle([8, 11, 23, 25], radius=2, fill=(58, 52, 118, 255))
    d.rectangle([8, 11, 23, 13], fill=(242, 198, 82, 255))
    d.rectangle([8, 23, 23, 25], fill=(242, 198, 82, 255))
    d.polygon([(16, 14), (19, 18), (16, 22), (13, 18)], fill=(128, 246, 255, 255))
    # Translucent glacial ice shards encasing left & right corners
    d.polygon([(4, 27), (7, 10), (13, 26)], fill=(142, 226, 252, 195))
    d.polygon([(27, 27), (24, 9), (19, 26)], fill=(142, 226, 252, 195))
    d.line([(7, 11), (10, 22)], fill=(238, 252, 255, 240))
    d.line([(24, 10), (22, 22)], fill=(238, 252, 255, 240))
    return im


# =============================================================================
# 5. SUMMON FAMILIAR & CHARRED EMBER STUMP
# =============================================================================

def make_summon_minion() -> Image.Image:
    """32x32 celestial arcane familiar (winged starlight crystal spirit)."""
    im, d = new_canvas(32, 32)
    # Translucent starlight wings
    d.polygon([(12, 15), (3, 9), (5, 19), (12, 19)], fill=(138, 214, 255, 210))
    d.polygon([(20, 15), (29, 9), (27, 19), (20, 19)], fill=(138, 214, 255, 210))
    d.line([(4, 10), (12, 15)], fill=(238, 252, 255, 255))
    d.line([(28, 10), (20, 15)], fill=(238, 252, 255, 255))
    # Golden halo
    d.arc([11, 3, 21, 9], 0, 360, fill=(255, 218, 96, 255), width=2)
    # Faceted arcane crystal body
    d.polygon([(16, 7), (22, 16), (16, 26), (10, 16)], fill=(78, 168, 242, 255))
    d.polygon([(16, 9), (20, 16), (16, 23), (12, 16)], fill=(168, 236, 255, 255))
    d.polygon([(16, 11), (18, 16), (16, 20), (14, 16)], fill=(246, 254, 255, 255))
    # Bright cute spirit eyes
    px(im, 14, 15, (32, 42, 86, 255))
    px(im, 18, 15, (32, 42, 86, 255))
    return im


def make_stump_ember() -> Image.Image:
    """32x32 charred obsidian-bark tree stump with glowing ember heartwood cracks."""
    im, d = new_canvas(32, 32)
    # Spreading charred roots
    d.polygon([(3, 26), (10, 16), (22, 16), (29, 26), (24, 29), (16, 26), (8, 29)], fill=(44, 34, 40, 255))
    d.polygon([(6, 25), (11, 17), (21, 17), (26, 25), (16, 24)], fill=(68, 52, 58, 255))
    # Cut stump top ring
    d.ellipse([9, 10, 23, 19], fill=(54, 40, 44, 255))
    d.ellipse([11, 11, 21, 18], fill=(116, 62, 46, 255))
    # Glowing ember heartwood core & bark cracks
    d.ellipse([13, 12, 19, 17], fill=(238, 92, 32, 255))
    d.ellipse([14, 13, 18, 16], fill=(255, 214, 88, 255))
    d.line([(12, 18), (9, 25)], fill=(244, 116, 36, 255))
    d.line([(20, 18), (23, 25)], fill=(244, 116, 36, 255))
    return im


def build_all() -> None:
    specs = [
        # 5 custom enemies
        ("v4_enemy_ruin_beetle.png", make_enemy_ruin_beetle()),
        ("v4_enemy_conduit_wisp.png", make_enemy_conduit_wisp()),
        ("v4_enemy_ember_golem.png", make_enemy_ember_golem()),
        ("v4_enemy_frost_stalker.png", make_enemy_frost_stalker()),
        ("v4_enemy_magma_imp.png", make_enemy_magma_imp()),
        # 5 iconic 64x64 bosses
        ("v4_boss_briar_stag.png", make_boss_briar_stag()),
        ("v4_boss_tide_automaton.png", make_boss_tide_automaton()),
        ("v4_boss_frost_archon.png", make_boss_frost_archon()),
        ("v4_boss_ember_titan.png", make_boss_ember_titan()),
        ("v4_boss_astral_wyrm.png", make_boss_astral_wyrm()),
        # 5 custom 48x48 NPCs
        ("v4_npc_guide_lyra.png", make_npc_guide_lyra()),
        ("v4_npc_smith_borin.png", make_npc_smith_borin()),
        ("v4_npc_merchant_pip.png", make_npc_merchant_pip()),
        ("v4_npc_alchemist_mira.png", make_npc_alchemist_mira()),
        ("v4_npc_angler_finn.png", make_npc_angler_finn()),
        # 6 unique Micro-POI props
        ("v4_poi_wayfarer_camp.png", make_poi_wayfarer_camp()),
        ("v4_poi_sunken_pedestal.png", make_poi_sunken_pedestal()),
        ("v4_poi_frost_geode.png", make_poi_frost_geode()),
        ("v4_poi_ember_cache.png", make_poi_ember_cache()),
        ("v4_poi_mine_cart.png", make_poi_mine_cart()),
        ("v4_poi_frozen_stash.png", make_poi_frozen_stash()),
        # Summon minion & Ember stump
        ("v4_summon_minion.png", make_summon_minion()),
        ("v4_stump_ember.png", make_stump_ember()),
    ]
    saved = []
    for fname, im in specs:
        p = save_sprite(im, fname)
        saved.append((fname, Image.open(p)))
        print(f"  [OK] {p} ({im.width}x{im.height})")

    # Build a crisp 3x-zoomed QA contact sheet for visual inspection
    cols = 6
    cell_w, cell_h = 160, 175
    rows = math.ceil(len(saved) / cols)
    sheet = Image.new("RGBA", (cols * cell_w, rows * cell_h), (28, 30, 38, 255))
    sd = ImageDraw.Draw(sheet)
    for idx, (fname, sim) in enumerate(saved):
        r, c = divmod(idx, cols)
        x0, y0 = c * cell_w, r * cell_h
        sd.rectangle([x0 + 4, y0 + 4, x0 + cell_w - 4, y0 + cell_h - 4], fill=(42, 46, 58, 255), outline=(72, 78, 96, 255))
        scale = 2 if sim.width >= 64 else (3 if sim.width <= 40 else 2)
        zoomed = sim.resize((sim.width * scale, sim.height * scale), Image.NEAREST)
        zx = x0 + (cell_w - zoomed.width) // 2
        zy = y0 + 12 + (132 - zoomed.height) // 2
        sheet.alpha_composite(zoomed, (zx, zy))
        sd.text((x0 + 8, y0 + cell_h - 22), fname.replace("v4_", "").replace(".png", ""), fill=(232, 236, 246, 255))
    sheet.save("/tmp/v410_artisan_sheet.png")
    print(f"Generated {len(saved)} sprites + QA sheet /tmp/v410_artisan_sheet.png")


if __name__ == "__main__":
    build_all()

#!/usr/bin/env python3
"""GNOL Legacy v4.8.3 World Visuals Overhaul:
1. Unifies placed blocks/stations (gnol_v4_objects.png 256x64 @ 32x32) with exact Crafting UI icons.
2. Redesigns flush full-width Door (Closed/Open), Fence, Wall Torch & Ladders (gnol_v4_walls.png 256x128 @ 32x32).
3. Harmonizes Shallow & Deep Water (gnol_v4_terrain.png) + smooth organic Shorelines (gnol_v4_shores.png).
4. Renders an in-game visual mockup preview (/tmp/audit_v483_world_preview.png) for visual QA.
"""
import math
import os
import sys
from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "tools", "art_v482"))

from canvas import PixelCanvas, PAL, rgba

ITEMS_DIR = os.path.join(ROOT, "assets", "v4_items")
TILES_DIR = os.path.join(ROOT, "assets", "tilesets")
SPRITES_DIR = os.path.join(ROOT, "assets", "v4_sprites")


def _add_ground_shadow(im, y_bot=29, rx=11, ry=3, alpha=78):
    """Subtle soft contact shadow underneath a 32x32 placed object."""
    out = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    px = out.load()
    for y in range(max(0, y_bot - ry), min(32, y_bot + ry + 1)):
        for x in range(max(0, 16 - rx), min(32, 16 + rx + 1)):
            d = ((x - 15.5) / rx) ** 2 + ((y - y_bot) / ry) ** 2
            if d <= 1.0:
                a = int(alpha * (1.0 - 0.45 * d))
                px[x, y] = (18, 14, 12, a)
    out.alpha_composite(im)
    return out


def _make_flush_door_closed():
    """Full-width (0..31) flush-framed arched oak guild door — zero grass gaps next to walls!"""
    c = PixelCanvas(32, 32)
    # Outer sturdy darkwood frame spanning FULL width 0..31 & height 0..31
    c.rect(0, 0, 31, 31, PAL["darkwood"][2], "darkwood")
    # Horizontal top timber beam matching wood wall top cap seamlessly
    c.rect(0, 0, 31, 4, (142, 98, 58))
    c.line(0, 0, 31, 0, (166, 118, 72))
    c.line(0, 4, 31, 4, (58, 36, 22))
    # Left & right flush doorjambs (0..3 and 28..31)
    c.rect(0, 5, 3, 31, PAL["darkwood"][2])
    c.rect(28, 5, 31, 31, PAL["darkwood"][2])
    c.line(3, 5, 3, 30, PAL["darkwood"][0])
    c.line(28, 5, 28, 30, PAL["darkwood"][0])
    c.line(1, 5, 1, 30, PAL["darkwood"][4])
    # Inner arched paneled oak door leaf (4..27, 5..30)
    c.rect(4, 5, 27, 30, PAL["wood"][3], "wood")
    c.shade_material("wood", spec_thresh=0.72)
    # Vertical plank seams on door leaf
    for sx in (10, 16, 22):
        c.line(sx, 6, sx, 29, PAL["wood"][1])
    # Upper & lower recessed decorative panels
    c.rect(7, 8, 24, 16, PAL["darkwood"][3])
    c.rect(8, 9, 23, 15, PAL["wood"][2])
    c.line(8, 9, 23, 9, PAL["darkwood"][1])
    c.rect(7, 19, 24, 27, PAL["darkwood"][3])
    c.rect(8, 20, 23, 26, PAL["wood"][2])
    c.line(8, 20, 23, 20, PAL["darkwood"][1])
    # Forged iron strap hinges on left side
    for hy in (9, 22):
        c.rect(4, hy, 10, hy + 2, PAL["iron"][3])
        c.line(4, hy, 10, hy, PAL["iron"][5])
        c.px(9, hy + 1, PAL["steel"][5])
    # Gleaming brass doorknob & lockplate on right
    c.rect(22, 16, 25, 20, PAL["brass"][2])
    c.circle(23.5, 18, 1.6, PAL["gold"][4])
    c.px(23, 17, PAL["gold"][5])
    # Bottom threshold shadow
    c.rect(0, 30, 31, 31, PAL["darkwood"][0])
    return c.to_image()


def _make_flush_door_open():
    """Full-width (0..31) flush doorframe with door leaf swung open cleanly on the left jamb."""
    c = PixelCanvas(32, 32)
    # Top lintel beam (0..3) & left/right flush jambs (0..3, 28..31)
    c.rect(0, 0, 31, 4, (142, 98, 58))
    c.line(0, 0, 31, 0, (166, 118, 72))
    c.line(0, 4, 31, 4, (58, 36, 22))
    c.rect(0, 4, 3, 31, PAL["darkwood"][2])
    c.line(1, 4, 1, 30, PAL["darkwood"][4])
    c.line(3, 4, 3, 30, PAL["darkwood"][0])
    c.rect(28, 4, 31, 31, PAL["darkwood"][2])
    c.line(29, 4, 29, 30, PAL["darkwood"][4])
    c.line(28, 4, 28, 30, PAL["darkwood"][0])
    # Warm wooden floor threshold strip at bottom
    c.rect(4, 26, 27, 30, PAL["wood"][2])
    c.line(4, 26, 27, 26, PAL["wood"][4])
    c.line(4, 30, 27, 30, PAL["darkwood"][0])
    # Open door leaf perspective tucked against left jamb (4..8, 4..28)
    c.rect(4, 4, 8, 28, PAL["wood"][3])
    c.line(5, 5, 5, 27, PAL["wood"][4])
    c.line(8, 4, 8, 28, PAL["darkwood"][0])
    c.px(7, 17, PAL["gold"][5])  # doorknob visible on open edge
    return c.to_image()


def _make_wood_fence_32():
    c = PixelCanvas(32, 32)
    # Full-width horizontal rails so adjacent fences connect seamlessly
    for ry in (10, 21):
        c.rect(0, ry, 31, ry + 3, PAL["wood"][3], "wood")
    # Vertical posts
    for px0 in (4, 22):
        c.rect(px0, 5, px0 + 5, 29, PAL["wood"][3], "wood")
    c.shade_material("wood", spec_thresh=0.70)
    for ry in (10, 21):
        c.line(0, ry, 31, ry, PAL["wood"][5])
        c.line(0, ry + 3, 31, ry + 3, PAL["wood"][1])
    for px0 in (4, 22):
        c.px(px0 + 2, 11, PAL["steel"][4])
        c.px(px0 + 2, 22, PAL["steel"][4])
    c.apply_sel_out()
    return c.to_image()


def _make_ladder_32(is_up=False):
    c = PixelCanvas(32, 32)
    # Dark pit or sunlit hatch surround
    bg_col = PAL["wood"][2] if is_up else PAL["basalt"][0]
    c.rect(2, 2, 29, 29, bg_col)
    # Timber shaft frame
    c.rect(2, 2, 29, 5, PAL["darkwood"][3])
    c.rect(2, 26, 29, 29, PAL["darkwood"][2])
    c.rect(2, 2, 5, 29, PAL["darkwood"][3])
    c.rect(26, 2, 29, 29, PAL["darkwood"][2])
    # Ladder rails & rungs
    rail_mat = "gold" if is_up else "wood"
    c.rect(8, 3, 11, 28, PAL[rail_mat][3], rail_mat)
    c.rect(20, 3, 23, 28, PAL[rail_mat][3], rail_mat)
    for ry in (7, 13, 19, 25):
        c.rect(10, ry, 21, ry + 2, PAL[rail_mat][4], rail_mat)
        c.line(10, ry + 2, 21, ry + 2, PAL[rail_mat][1])
    c.shade_material(rail_mat, spec_thresh=0.66)
    c.apply_sel_out()
    return c.to_image()


def _make_stump_32(frost=False):
    c = PixelCanvas(32, 32)
    # Grounded roots & trunk stump
    c.poly([(5, 26), (9, 17), (23, 17), (27, 26), (22, 28), (16, 26), (10, 28)], PAL["darkwood"][3], "darkwood")
    c.shade_material("darkwood", spec_thresh=0.72)
    # Cut top wood ring
    top_col = PAL["frost"][4] if frost else PAL["cream"][4]
    c.ellipse(16, 17, 7.2, 3.2, top_col)
    c.ellipse(16, 17, 4.2, 1.8, PAL["frost"][3] if frost else PAL["wood"][3])
    # Moss or snow accents
    acc = PAL["frost"][5] if frost else PAL["leaf"][3]
    c.ellipse(9, 24, 2.5, 1.5, acc)
    c.ellipse(23, 24, 2.2, 1.4, acc)
    c.apply_sel_out()
    return _add_ground_shadow(c.to_image(), y_bot=27, rx=12, ry=3, alpha=68)


def _make_boss_altar_32():
    c = PixelCanvas(32, 32)
    c.rect(4, 18, 27, 28, PAL["basalt"][3], "basalt")
    c.rect(7, 14, 24, 19, PAL["stone"][3], "stone")
    c.poly([(16, 3), (22, 11), (16, 19), (10, 11)], PAL["astral"][3], "astral")
    c.shade_material("basalt")
    c.shade_material("stone")
    c.shade_material("astral", spec_thresh=0.56)
    c.line(9, 22, 22, 22, PAL["gold"][4])
    c.apply_sel_out()
    c.add_glow(16, 11, 10, (195, 115, 255), 65)
    return _add_ground_shadow(c.to_image(), y_bot=28, rx=12, ry=3, alpha=75)


def _make_herb_bush_32():
    c = PixelCanvas(32, 32)
    c.circle(16, 18, 8.5, PAL["leaf"][3], "leaf")
    c.circle(11, 20, 5.5, PAL["leaf"][2], "leaf")
    c.circle(21, 20, 5.5, PAL["leaf"][2], "leaf")
    c.shade_material("leaf", spec_thresh=0.62)
    for bx, by, col in [(12, 15, PAL["gold"][4]), (19, 14, PAL["ruby"][4]), (17, 20, PAL["gold"][5])]:
        c.circle(bx, by, 1.5, col)
    c.apply_sel_out()
    return _add_ground_shadow(c.to_image(), y_bot=26, rx=10, ry=3, alpha=65)


def _make_crop_stage_32(stage):
    c = PixelCanvas(32, 32)
    c.ellipse(16, 25, 8.0, 3.0, PAL["dirt"][2], "dirt")
    if stage == 1:  # Sprout
        c.line(16, 24, 16, 15, PAL["leaf"][3], "leaf")
        c.ellipse(13, 16, 2.5, 1.5, PAL["leaf"][4], "leaf")
        c.ellipse(19, 17, 2.5, 1.5, PAL["leaf"][4], "leaf")
    elif stage == 2:  # Growing
        c.circle(16, 18, 6.5, PAL["leaf"][3], "leaf")
        c.circle(12, 21, 4.0, PAL["leaf"][2], "leaf")
        c.circle(20, 21, 4.0, PAL["leaf"][2], "leaf")
    else:  # Ready (blooming sunblossom!)
        c.circle(16, 19, 7.0, PAL["leaf"][3], "leaf")
        c.circle(16, 11, 4.8, PAL["gold"][4], "gold")
        c.circle(16, 11, 2.0, PAL["copper"][3])
        c.shade_material("gold", spec_thresh=0.58)
    c.shade_material("leaf", spec_thresh=0.62)
    c.apply_sel_out()
    return c.to_image()


def build_objects_atlas_32():
    """Build native 32x32 gnol_v4_objects.png (256x64) matching Crafting UI icons 1-to-1!"""
    atlas = Image.new("RGBA", (256, 64), (0, 0, 0, 0))
    item_map = {
        2: "place_workbench.png",
        3: "place_furnace.png",
        4: "place_anvil.png",
        5: "place_cauldron.png",
        6: "place_chest.png",
        7: "place_bed.png",
        8: "place_torch.png",
        9: "place_lantern.png",
        15: "place_powered_drill.png",
    }
    custom_map = {
        0: _make_stump_32(False),
        1: _make_stump_32(True),
        10: _make_boss_altar_32(),
        11: _make_herb_bush_32(),
        12: _make_crop_stage_32(1),
        13: _make_crop_stage_32(2),
        14: _make_crop_stage_32(3),
    }
    for tid in range(16):
        cx = (tid % 8) * 32
        cy = (tid // 8) * 32
        if tid in item_map:
            im = Image.open(os.path.join(ITEMS_DIR, item_map[tid])).convert("RGBA")
            if im.size != (32, 32):
                im = im.resize((32, 32), Image.NEAREST)
            # Add grounded contact shadow (skip for slender torch/lantern or make smaller)
            if tid in (8, 9):
                im = _add_ground_shadow(im, y_bot=28, rx=6, ry=2, alpha=65)
            else:
                im = _add_ground_shadow(im, y_bot=27, rx=12, ry=3, alpha=78)
        else:
            im = custom_map[tid]
        atlas.alpha_composite(im, (cx, cy))
    out_path = os.path.join(TILES_DIR, "gnol_v4_objects.png")
    atlas.save(out_path)
    print(f"Saved {out_path} ({atlas.size}) — 100% synced with 32x32 Crafting UI icons!")


def build_walls_atlas_32():
    """Upgrade gnol_v4_walls.png to native 32x32 (256x128) with flush full-width Door & crisp props."""
    old_path = os.path.join(TILES_DIR, "gnol_v4_walls.png")
    old = Image.open(old_path).convert("RGBA")
    if old.size == (128, 64):
        atlas = old.resize((256, 128), Image.NEAREST)
    else:
        atlas = old.copy()

    # Sync place_door.png in v4_items so Crafting UI & Placed World Door are 100% identical!
    door_closed = _make_flush_door_closed()
    door_closed.save(os.path.join(ITEMS_DIR, "place_door.png"))
    door_open = _make_flush_door_open()
    fence = _make_wood_fence_32()
    torch_im = Image.open(os.path.join(ITEMS_DIR, "place_torch.png")).convert("RGBA")
    ladder_dn = _make_ladder_32(False)
    ladder_up = _make_ladder_32(True)

    replacements = {
        10: door_closed,
        11: door_open,
        12: fence,
        13: torch_im,
        14: ladder_dn,
        15: ladder_up,
    }
    for v in range(2):
        for tid, im in replacements.items():
            cx = (tid % 8) * 32
            cy = ((tid // 8) + v * 2) * 32
            # Clear cell before pasting
            atlas.paste((0, 0, 0, 0), (cx, cy, cx + 32, cy + 32))
            atlas.alpha_composite(im, (cx, cy))

    atlas.save(old_path)
    print(f"Saved {old_path} ({atlas.size}) + synced assets/v4_items/place_door.png!")


def upgrade_water_and_shores():
    """Harmonize Shallow (5) & Deep (6) water palettes + organic translucent shorelines."""
    terr_path = os.path.join(TILES_DIR, "gnol_v4_terrain.png")
    terr = Image.open(terr_path).convert("RGBA")
    tpx = terr.load()

    # Cohesive luminous cerulean-teal water (Tile 5) and harmonious subtle deep teal (Tile 6)
    # Only ~13% deeper in exact same hue family so transitions look completely natural!
    for v in range(4):
        vx = v & 1
        vy = (v >> 1) & 1
        for tid, is_deep in [(5, False), (6, True)]:
            ox = (tid % 8) * 16
            oy = ((tid // 8) + v * 2) * 16
            # Exact unified base RGB so tile 5 & tile 6 NEVER show a hard 16x16 square seam!
            base_r, base_g, base_b = (42, 112, 142)
            for ly in range(16):
                gy = vy * 16 + ly
                for lx in range(16):
                    gx = vx * 16 + lx
                    # Seamless 32x32 periodic sinusoidal ripple waves
                    w1 = math.sin((gx * 2.0 * math.pi / 32.0) + (gy * 2.0 * math.pi / 16.0))
                    w2 = math.sin((gx * 2.0 * math.pi / 16.0) - (gy * 2.0 * math.pi / 32.0))
                    wave = 0.55 * w1 + 0.45 * w2
                    delta = int(wave * 7.5)
                    # For deep water (tile 6), add soft feathered radial depth ONLY in center of tile (0 at edges = 0 seam!)
                    depth_fade = 0.0
                    if is_deep:
                        dc = math.hypot((lx - 7.5) / 7.5, (ly - 7.5) / 7.5)
                        if dc < 0.85:
                            depth_fade = (1.0 - dc / 0.85) ** 1.4
                    r = max(18, min(255, base_r + delta - int(depth_fade * 8)))
                    g = max(45, min(255, base_g + int(delta * 1.15) - int(depth_fade * 14)))
                    b = max(65, min(255, base_b + int(delta * 1.1) - int(depth_fade * 12)))
                    # Subtle sparkling water-crest highlights
                    if wave > 0.84 and ((gx + gy * 3) % 11 == 0):
                        r, g, b = (116, 194, 216)
                    tpx[ox + lx, oy + ly] = (r, g, b, 255)
    terr.save(terr_path)
    print(f"Harmonized Water tiles (5 & 6) in {terr_path}!")

    # Rebuild gnol_v4_shores.png (128x32, 16 cardinal bitmasks: N=1, E=2, S=4, W=8)
    # Clean organic layered bank: warm mossy-sand -> dark wet edge -> translucent shallow-aqua foam
    shores = Image.new("RGBA", (128, 32), (0, 0, 0, 0))
    spx = shores.load()
    sand_hi = (146, 132, 92, 255)
    sand_lo = (122, 110, 74, 255)
    wet_rim = (72, 68, 52, 235)
    foam_hi = (152, 220, 234, 155)
    foam_lo = (96, 182, 206, 75)

    for mask in range(16):
        if mask == 0:
            continue
        has_n = bool(mask & 1)
        has_e = bool(mask & 2)
        has_s = bool(mask & 4)
        has_w = bool(mask & 8)
        ox = (mask % 8) * 16
        oy = (mask // 8) * 16
        for ly in range(16):
            for lx in range(16):
                # Compute smooth distance to nearest active land edge (with subtle organic wobble)
                wob = 0.45 * math.sin((lx * 0.9 + ly * 0.7) + mask)
                dists = []
                if has_n:
                    dists.append(ly + wob)
                if has_s:
                    dists.append((15 - ly) + wob)
                if has_w:
                    dists.append(lx + wob)
                if has_e:
                    dists.append((15 - lx) + wob)
                # Smoothly round inner corners where two perpendicular edges meet
                if has_n and has_w:
                    dists.append(math.hypot(lx, ly) * 0.72 + wob)
                if has_n and has_e:
                    dists.append(math.hypot(15 - lx, ly) * 0.72 + wob)
                if has_s and has_w:
                    dists.append(math.hypot(lx, 15 - ly) * 0.72 + wob)
                if has_s and has_e:
                    dists.append(math.hypot(15 - lx, 15 - ly) * 0.72 + wob)
                d = min(dists)
                if d < 1.35:
                    spx[ox + lx, oy + ly] = sand_hi if ((lx + ly) % 3 != 0) else sand_lo
                elif d < 2.15:
                    spx[ox + lx, oy + ly] = wet_rim
                elif d < 3.15:
                    spx[ox + lx, oy + ly] = foam_hi if ((lx * 3 + ly) % 4 != 0) else foam_lo
                elif d < 4.25:
                    spx[ox + lx, oy + ly] = foam_lo
    shores_path = os.path.join(TILES_DIR, "gnol_v4_shores.png")
    shores.save(shores_path)
    print(f"Rebuilt organic translucent shorelines in {shores_path}!")


def render_world_mockup_preview():
    """Render an in-game composite preview (at 3x zoom = 48px/tile) to verify ALL 3 fixes visually!"""
    terr = Image.open(os.path.join(TILES_DIR, "gnol_v4_terrain.png")).convert("RGBA")
    shores = Image.open(os.path.join(TILES_DIR, "gnol_v4_shores.png")).convert("RGBA")
    walls = Image.open(os.path.join(TILES_DIR, "gnol_v4_walls.png")).convert("RGBA")
    objs = Image.open(os.path.join(TILES_DIR, "gnol_v4_objects.png")).convert("RGBA")
    hero = Image.open(os.path.join(SPRITES_DIR, "v4_player_hero.png")).convert("RGBA").crop((0, 0, 64, 64))

    # Render at 32px per tile (2x world pixel) so native 32x32 objects/doors show full crisp detail
    W, H = 12, 9
    canvas = Image.new("RGBA", (W * 32, H * 32), (0, 0, 0, 255))

    def get_t(sheet, tid, v=0, sz=16):
        cx = (tid % 8) * sz
        cy = ((tid // 8) + v * 2) * sz
        im = sheet.crop((cx, cy, cx + sz, cy + sz))
        return im.resize((32, 32), Image.NEAREST) if sz != 32 else im

    # Ground map: grass + organic pond with shallow (5) ring & deep (6) center
    pond = {
        (6, 1): 5, (7, 1): 5, (8, 1): 5, (9, 1): 5,
        (5, 2): 5, (6, 2): 5, (7, 2): 6, (8, 2): 6, (9, 2): 5, (10, 2): 5,
        (5, 3): 5, (6, 3): 6, (7, 3): 6, (8, 3): 6, (9, 3): 5, (10, 3): 5,
        (6, 4): 5, (7, 4): 5, (8, 4): 5, (9, 4): 5,
    }
    for y in range(H):
        for x in range(W):
            v = (x & 1) + ((y & 1) * 2)
            gid = pond.get((x, y), 0)
            canvas.alpha_composite(get_t(terr, gid, v, 16), (x * 32, y * 32))
            if gid in (5, 6):
                mask = 0
                if pond.get((x, y - 1), 0) not in (5, 6): mask |= 1
                if pond.get((x + 1, y), 0) not in (5, 6): mask |= 2
                if pond.get((x, y + 1), 0) not in (5, 6): mask |= 4
                if pond.get((x - 1, y), 0) not in (5, 6): mask |= 8
                if mask > 0:
                    canvas.alpha_composite(get_t(shores, mask, 0, 16), (x * 32, y * 32))

    # Placed objects (Workbench=2, Furnace=3, Anvil=4, Cauldron=5, Chest=6, Bed=7, Torch=8)
    for (x, y, oid) in [(1, 1, 4), (2, 1, 2), (3, 1, 3), (1, 2, 6), (2, 2, 5), (3, 2, 7), (4, 2, 8)]:
        canvas.alpha_composite(get_t(objs, oid, 0, 32), (x * 32, y * 32))

    # Wood Wall row with flush Closed Door (10) & Open Door (11)
    for (x, y, wid) in [(0, 6, 2), (1, 6, 2), (2, 6, 10), (3, 6, 2), (4, 6, 11), (5, 6, 2), (6, 6, 2)]:
        canvas.alpha_composite(get_t(walls, wid, 0, 32), (x * 32, y * 32))

    # Player hero at new 0.38 scale (0.38 * 64 = 24.3px world = 48.6px at 2x preview!)
    hero_scaled = hero.resize((49, 49), Image.NEAREST)
    canvas.alpha_composite(hero_scaled, (2 * 32 - 8, 5 * 32 - 20))

    out_preview = "/tmp/audit_v483_world_preview.png"
    canvas.resize((W * 48, H * 48), Image.NEAREST).save(out_preview)
    print(f"Saved in-game preview to {out_preview}")


if __name__ == "__main__":
    build_objects_atlas_32()
    build_walls_atlas_32()
    upgrade_water_and_shores()
    render_world_mockup_preview()

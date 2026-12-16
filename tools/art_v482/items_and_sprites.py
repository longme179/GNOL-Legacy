"""Bespoke 32x32 pixel-art generators for all 59 remaining item icons + 5 upgraded world sprites."""
import math
from canvas import PixelCanvas, PAL, rgba


# ==============================================================================
# 1. ORES, BARS & RAW MATERIALS (16)
# ==============================================================================
def _make_ore_chunk(rock_mat, vein_mat, shape_idx=0, crystal=False):
    c = PixelCanvas()
    shapes = [
        [(7, 23), (5, 16), (9, 9), (17, 6), (25, 11), (27, 20), (21, 26), (12, 26)],
        [(6, 22), (8, 12), (14, 7), (22, 8), (27, 16), (24, 25), (14, 26)],
        [(8, 25), (5, 18), (11, 8), (19, 6), (26, 13), (26, 23), (17, 26)],
    ]
    pts = shapes[shape_idx % len(shapes)]
    c.poly(pts, PAL[rock_mat][3], rock_mat)
    c.shade_material(rock_mat, spec_thresh=0.74, dither=True)
    if crystal:
        # Protruding crystalline shards
        c.poly([(11, 16), (14, 6), (18, 15)], PAL[vein_mat][4], vein_mat)
        c.poly([(18, 18), (24, 9), (24, 19)], PAL[vein_mat][3], vein_mat)
        c.poly([(8, 19), (10, 12), (14, 20)], PAL[vein_mat][3], vein_mat)
        c.shade_material(vein_mat, spec_thresh=0.58)
        c.add_sparkle(14, 5, (255, 255, 255, 255))
    else:
        # Gleaming embedded metallic ore nuggets
        for (vx, vy, r) in [(12, 13, 2.3), (20, 15, 2.5), (15, 21, 2.1), (22, 21, 1.5)]:
            c.circle(vx, vy, r, PAL[vein_mat][3], vein_mat)
        c.shade_material(vein_mat, spec_thresh=0.60)
    c.apply_sel_out()
    return c


def _make_ingot_bar(mat):
    c = PixelCanvas()
    # 3D isometric beveled metallic ingot
    # Top face
    c.poly([(7, 14), (16, 9), (26, 14), (17, 19)], PAL[mat][4], mat)
    # Left front bevel
    c.poly([(5, 19), (7, 14), (17, 19), (17, 25)], PAL[mat][3], mat)
    # Right side shadow face
    c.poly([(17, 19), (26, 14), (27, 19), (17, 25)], PAL[mat][2], mat)
    c.shade_material(mat, spec_thresh=0.60)
    # Crisp bright bevel ridge & stamped guild line
    c.line(8, 14, 16, 10, PAL[mat][5])
    c.line(16, 10, 25, 14, PAL[mat][5])
    c.line(13, 14, 19, 14, PAL[mat][1])
    c.add_sparkle(16, 10, (255, 252, 235, 255))
    c.apply_sel_out()
    return c


def make_mat_wood():
    c = PixelCanvas()
    # Bundled oak logs with bark grain & visible end-rings
    c.poly([(5, 15), (21, 9), (26, 13), (26, 21), (10, 26), (5, 22)], PAL["wood"][3], "wood")
    c.shade_material("wood", spec_thresh=0.74)
    # Bark lines
    c.line(9, 16, 22, 11, PAL["wood"][1])
    c.line(11, 20, 24, 15, PAL["wood"][1])
    # End-grain rings on left face
    c.ellipse(8, 19, 3.2, 4.2, PAL["cream"][4])
    c.ellipse(8, 19, 1.8, 2.4, PAL["wood"][2])
    c.px(8, 19, PAL["wood"][1])
    c.apply_sel_out()
    return c


def make_mat_stone():
    c = PixelCanvas()
    c.poly([(6, 22), (5, 14), (11, 8), (20, 7), (27, 13), (26, 22), (18, 26), (10, 25)], PAL["stone"][3], "stone")
    c.shade_material("stone", spec_thresh=0.72, dither=True)
    # Chiseled facet cracks
    c.line(11, 13, 18, 16, PAL["stone"][1])
    c.line(18, 16, 22, 22, PAL["stone"][1])
    c.line(12, 12, 19, 15, PAL["stone"][5])
    c.apply_sel_out()
    return c


def make_mat_dirt_block():
    c = PixelCanvas()
    # 3D grass-topped soil block
    c.poly([(5, 11), (27, 11), (27, 26), (5, 26)], PAL["dirt"][3], "dirt")
    c.shade_material("dirt", spec_thresh=0.78, dither=True)
    # Lush grassy top cap with hanging tufts
    c.poly([(5, 7), (27, 7), (27, 13), (23, 15), (19, 12), (14, 15), (9, 12), (5, 14)], PAL["leaf"][3], "leaf")
    c.shade_material("leaf", spec_thresh=0.66)
    # Pebbles in dirt
    for px_, py_ in [(9, 19), (16, 22), (22, 18), (12, 23)]:
        c.px(px_, py_, PAL["stone"][3])
    c.apply_sel_out()
    return c


def make_mat_wood_wall():
    c = PixelCanvas()
    # Framed timber wall block with vertical planks & iron nails
    c.rect(5, 5, 27, 27, PAL["wood"][3], "wood")
    c.shade_material("wood", spec_thresh=0.74)
    for vx in (10, 16, 22):
        c.line(vx, 6, vx, 26, PAL["wood"][1])
    c.rect(5, 5, 27, 7, PAL["darkwood"][3])
    c.rect(5, 25, 27, 27, PAL["darkwood"][2])
    for nx in (7, 25):
        c.px(nx, 6, PAL["steel"][4])
        c.px(nx, 26, PAL["steel"][4])
    c.apply_sel_out()
    return c


def make_mat_obsidian():
    c = PixelCanvas()
    # Jagged glossy volcanic obsidian glass shard slab (distinct from ore_astral_shard!)
    c.poly([(7, 25), (5, 15), (12, 5), (21, 7), (27, 14), (24, 24), (15, 27)], PAL["basalt"][2], "basalt")
    c.shade_material("basalt", spec_thresh=0.64)
    # Sharp conchoidal obsidian glass specular facets
    c.poly([(12, 7), (18, 9), (14, 16), (9, 14)], PAL["basalt"][4])
    c.line(12, 6, 9, 14, PAL["steel"][5])
    c.line(18, 9, 23, 15, PAL["astral"][4])
    c.line(14, 16, 17, 24, PAL["basalt"][0])
    c.add_sparkle(12, 7, (230, 210, 255, 255))
    c.apply_sel_out()
    return c


def make_mat_gel():
    c = PixelCanvas()
    # Translucent glistening emerald-cyan slime droplet
    c.poly([(16, 5), (23, 14), (25, 21), (21, 26), (11, 26), (7, 21), (9, 14)], PAL["slime"][3], "slime")
    c.shade_material("slime", spec_thresh=0.58)
    c.ellipse(12, 15, 1.8, 3.0, PAL["slime"][5])
    c.px(19, 21, PAL["slime"][4])
    c.apply_sel_out()
    return c


def make_mat_eclipse_core():
    c = PixelCanvas()
    # Radiant dark-eclipse singularity ringed in golden corona
    c.circle(16, 16, 10.0, PAL["astral"][3], "astral")
    c.shade_material("astral", spec_thresh=0.64)
    c.circle(16, 16, 7.5, PAL["gold"][4], "gold")
    c.shade_material("gold", spec_thresh=0.60)
    c.circle(16, 16, 5.2, PAL["astral"][0])
    c.circle(14, 14, 1.5, PAL["astral"][4])
    c.add_sparkle(16, 4, (255, 240, 190, 255))
    c.add_sparkle(27, 16, (230, 180, 255, 255))
    c.apply_sel_out()
    c.add_glow(16, 16, 13, (190, 100, 255), 75)
    return c


def make_mat_scrap_parts():
    c = PixelCanvas()
    # Interlocking brass cogwheel & steel bolt
    c.circle(14, 16, 7.0, PAL["steel"][3], "steel")
    for a in range(0, 360, 45):
        rad = math.radians(a)
        c.circle(14 + math.cos(rad) * 7.8, 16 + math.sin(rad) * 7.8, 1.6, PAL["steel"][3], "steel")
    c.circle(14, 16, 2.8, PAL["steel"][0])
    c.shade_material("steel", spec_thresh=0.62)
    # Smaller brass gear overlapping bottom-right
    c.circle(22, 21, 4.5, PAL["brass"][3], "brass")
    c.circle(22, 21, 1.5, PAL["brass"][0])
    c.shade_material("brass", spec_thresh=0.62)
    c.apply_sel_out()
    return c


# ==============================================================================
# 2. BOTANICALS, SEEDS & FISH (10)
# ==============================================================================
def _make_seed_packet(emblem_mat):
    c = PixelCanvas()
    # Kraft parchment seed pouch with folded top crimp & botanical emblem
    c.poly([(8, 6), (24, 6), (25, 26), (7, 26)], PAL["cream"][3], "cream")
    c.shade_material("cream", spec_thresh=0.72)
    c.line(8, 9, 24, 9, PAL["cream"][1])
    c.line(8, 10, 24, 10, PAL["cream"][5])
    # Colored leaf + flower emblem in center
    c.line(16, 22, 16, 17, PAL["leaf"][2])
    c.px(14, 20, PAL["leaf"][3])
    c.px(18, 20, PAL["leaf"][3])
    c.circle(16, 15, 3.2, PAL[emblem_mat][3], emblem_mat)
    c.shade_material(emblem_mat, spec_thresh=0.58)
    c.apply_sel_out()
    return c


def make_herb_sunblossom():
    c = PixelCanvas()
    # Graceful curved green stem with twin leaves
    c.bezier((14, 27), (16, 21), (16, 14), PAL["leaf"][3], radius=1.0, mat_name="leaf")
    c.poly([(15, 22), (8, 18), (11, 24)], PAL["leaf"][3], "leaf")
    c.poly([(17, 20), (24, 17), (21, 23)], PAL["leaf"][3], "leaf")
    c.shade_material("leaf", spec_thresh=0.66)
    # Radiant golden petals
    for a in range(0, 360, 45):
        rad = math.radians(a)
        c.circle(16 + math.cos(rad) * 5.2, 11 + math.sin(rad) * 5.2, 2.3, PAL["gold"][4], "gold")
    c.shade_material("gold", spec_thresh=0.58)
    c.circle(16, 11, 3.2, PAL["copper"][2])
    c.px(15, 10, PAL["gold"][5])
    c.apply_sel_out()
    return c


def make_herb_moonberry():
    c = PixelCanvas()
    c.bezier((10, 26), (16, 18), (22, 8), PAL["leaf"][3], radius=1.0, mat_name="leaf")
    c.poly([(13, 21), (7, 15), (12, 15)], PAL["leaf"][3], "leaf")
    c.poly([(18, 15), (25, 12), (22, 18)], PAL["leaf"][3], "leaf")
    c.shade_material("leaf")
    # Cluster of glowing lunar violet berries
    for bx, by in [(14, 11), (19, 10), (16, 15), (21, 15), (12, 16)]:
        c.circle(bx, by, 2.4, PAL["astral"][3], "astral")
    c.shade_material("astral", spec_thresh=0.56)
    c.apply_sel_out()
    return c


def make_herb_frostwheat():
    c = PixelCanvas()
    # Arched crystalline frostwheat sheaf bound with ribbon
    for offset in (-3, 0, 3):
        c.bezier((16 + offset * 0.4, 27), (15 + offset, 17), (19 + offset, 6), PAL["frost"][3], radius=0.9, mat_name="frost")
    for gy in (8, 11, 14, 17):
        c.ellipse(17, gy, 4.2, 1.6, PAL["frost"][4], "frost")
    c.shade_material("frost", spec_thresh=0.58)
    # Gold sheaf tie
    c.rect(13, 21, 19, 23, PAL["gold"][4])
    c.apply_sel_out()
    return c


def make_herb_emberpepper():
    c = PixelCanvas()
    # Curved fiery chili pepper with green calyx stem
    c.bezier((18, 9), (22, 19), (10, 26), PAL["ember"][3], radius=3.2, mat_name="ember")
    c.bezier((13, 24), (9, 26), (7, 25), PAL["ember"][4], radius=1.3, mat_name="ember")
    c.shade_material("ember", spec_thresh=0.58)
    # Green calyx & curved stem
    c.ellipse(18, 9, 3.5, 1.8, PAL["leaf"][3], "leaf")
    c.bezier((18, 8), (19, 4), (23, 5), PAL["leaf"][4], radius=0.8, mat_name="leaf")
    c.shade_material("leaf")
    c.apply_sel_out()
    return c


def _make_fish(body_mat, fin_mat, belly_mat):
    c = PixelCanvas()
    # Organic curved fish silhouette facing left
    c.ellipse(14, 16, 9.5, 5.5, PAL[body_mat][3], body_mat)
    # Forked tail fin on right
    c.poly([(22, 16), (28, 9), (26, 16), (28, 23)], PAL[fin_mat][3], fin_mat)
    # Dorsal & pectoral fins
    c.poly([(11, 11), (16, 7), (20, 11)], PAL[fin_mat][3], fin_mat)
    c.poly([(13, 19), (17, 23), (12, 23)], PAL[fin_mat][3], fin_mat)
    c.shade_material(body_mat, spec_thresh=0.60)
    c.shade_material(fin_mat, spec_thresh=0.64)
    # Pale belly sheen & scale stripes
    c.ellipse(13, 19, 6.0, 2.0, PAL[belly_mat][4])
    c.line(11, 13, 11, 18, PAL[body_mat][1])  # gill line
    # Expressive eye
    c.circle(8, 15, 1.5, PAL["cloth"][5])
    c.px(8, 15, PAL["basalt"][0])
    c.apply_sel_out()
    return c


# ==============================================================================
# 3. FOOD, MEALS & POTIONS (9)
# ==============================================================================
def make_food_berry_tart():
    c = PixelCanvas()
    # Fluted golden pastry crust with purple berry filling & lattice
    c.ellipse(16, 19, 10.5, 6.0, PAL["wood"][4], "wood")
    c.shade_material("wood", spec_thresh=0.68)
    c.ellipse(16, 16, 8.2, 4.2, PAL["astral"][2], "astral")
    c.shade_material("astral", spec_thresh=0.60)
    # Golden lattice strips
    c.line(10, 15, 22, 15, PAL["gold"][4])
    c.line(11, 18, 21, 18, PAL["gold"][4])
    c.line(14, 12, 14, 20, PAL["gold"][4])
    c.line(18, 12, 18, 20, PAL["gold"][4])
    c.apply_sel_out()
    return c


def make_food_frost_bread():
    c = PixelCanvas()
    # Artisanal crusty loaf with frosty sugar-glazed score marks
    c.ellipse(16, 18, 10.5, 6.5, PAL["wood"][4], "wood")
    c.shade_material("wood", spec_thresh=0.68)
    for sx in (11, 16, 21):
        c.line(sx - 1, 13, sx + 1, 17, PAL["frost"][5])
        c.line(sx, 13, sx + 2, 17, PAL["frost"][4])
    c.apply_sel_out()
    return c


def _make_meal_bowl(broth_mat, garnish_mat, bowl_mat="darkwood"):
    c = PixelCanvas()
    # Steaming wooden/ceramic bowl
    c.poly([(5, 16), (27, 16), (23, 25), (9, 25)], PAL[bowl_mat][3], bowl_mat)
    c.ellipse(16, 16, 11.0, 4.0, PAL[bowl_mat][4], bowl_mat)
    c.shade_material(bowl_mat, spec_thresh=0.68)
    # Rich broth inside
    c.ellipse(16, 16, 8.8, 2.8, PAL[broth_mat][3], broth_mat)
    c.shade_material(broth_mat, spec_thresh=0.58)
    # Chunky toppings & garnish
    for gx, gy in [(12, 15), (16, 16), (20, 15), (14, 17)]:
        c.circle(gx, gy, 1.5, PAL[garnish_mat][4])
        c.px(gx, gy - 1, PAL[garnish_mat][5])
    c.apply_sel_out()
    # Draw soft translucent rising steam wisps AFTER sel-out so they aren't outlined!
    c.bezier((12, 11), (10, 8), (13, 5), (235, 242, 248, 175), radius=0.55)
    c.bezier((19, 11), (21, 8), (18, 5), (235, 242, 248, 175), radius=0.55)
    return c


def make_meal_zephyr_skewer():
    c = PixelCanvas()
    # Diagonal wooden bamboo skewer loaded with seared meat, herbs & ember-peppers
    c.line(5, 26, 26, 5, PAL["wood"][4], "wood")
    c.line(6, 26, 26, 6, PAL["wood"][2], "wood")
    # Grilled skewer chunks alternating meat, herb leaf, pepper
    c.circle(11, 20, 3.0, PAL["copper"][3], "copper")
    c.circle(16, 15, 2.7, PAL["leaf"][3], "leaf")
    c.circle(21, 10, 3.0, PAL["ember"][3], "ember")
    c.shade_material("copper", spec_thresh=0.64)
    c.shade_material("leaf", spec_thresh=0.62)
    c.shade_material("ember", spec_thresh=0.60)
    c.apply_sel_out()
    c.bezier((14, 10), (13, 7), (15, 4), (235, 242, 248, 170), radius=0.55)
    return c


def _make_potion(liquid_mat, shape="round"):
    c = PixelCanvas()
    # Cork stopper & glass neck
    c.rect(14, 5, 18, 8, PAL["wood"][3], "wood")
    c.rect(13, 8, 19, 12, PAL["cloth"][4], "cloth")
    if shape == "round":
        c.circle(16, 20, 8.0, PAL[liquid_mat][3], liquid_mat)
    elif shape == "tall":
        c.poly([(11, 13), (21, 13), (24, 25), (8, 25)], PAL[liquid_mat][3], liquid_mat)
    else:  # faceted diamond flask
        c.poly([(16, 11), (25, 19), (16, 27), (7, 19)], PAL[liquid_mat][3], liquid_mat)
    c.shade_material(liquid_mat, spec_thresh=0.56)
    c.shade_material("wood")
    # Glass specular highlight arc
    c.line(11, 16, 11, 21, (255, 255, 255, 255))
    c.px(12, 15, (255, 255, 255, 255))
    # Gold collar ring
    c.rect(13, 10, 19, 11, PAL["gold"][4])
    c.apply_sel_out()
    return c


# ==============================================================================
# 4. BOSS SUMMONERS & SPECIAL RELIC ITEMS (10) — DISTINCT ICONIC SILHOUETTES!
# ==============================================================================
def make_sum_briar_stag():
    c = PixelCanvas()
    # Antlered mossy emerald idol totem
    c.poly([(12, 15), (20, 15), (22, 26), (10, 26)], PAL["leaf"][2], "leaf")
    c.ellipse(16, 14, 5.5, 4.5, PAL["leaf"][3], "leaf")
    # Branching wooden antlers
    c.bezier((12, 12), (6, 9), (6, 4), PAL["wood"][3], radius=1.1, mat_name="wood")
    c.line(7, 8, 10, 5, PAL["wood"][4])
    c.bezier((20, 12), (26, 9), (26, 4), PAL["wood"][3], radius=1.1, mat_name="wood")
    c.line(25, 8, 22, 5, PAL["wood"][4])
    c.shade_material("leaf")
    c.shade_material("wood")
    # Glowing emerald stag eyes
    c.px(14, 14, PAL["emerald"][5])
    c.px(18, 14, PAL["emerald"][5])
    c.apply_sel_out()
    return c


def make_sum_tide_automaton():
    c = PixelCanvas()
    # Brass diving-bell automaton core with glowing cyan optic eye
    c.circle(16, 16, 9.5, PAL["brass"][3], "brass")
    c.rect(13, 4, 19, 8, PAL["brass"][3], "brass")
    c.shade_material("brass", spec_thresh=0.60)
    c.circle(16, 16, 5.2, PAL["frost"][3], "frost")
    c.shade_material("frost", spec_thresh=0.56)
    c.circle(16, 16, 2.0, PAL["frost"][5])
    for rx, ry in [(10, 10), (22, 10), (10, 22), (22, 22)]:
        c.px(rx, ry, PAL["brass"][5])
    c.apply_sel_out()
    c.add_glow(16, 16, 10, (90, 225, 255), 55)
    return c


def make_sum_frost_archon():
    c = PixelCanvas()
    # Floating faceted diamond-ice prism inside silver cradle
    c.poly([(16, 4), (24, 16), (16, 28), (8, 16)], PAL["frost"][3], "frost")
    c.shade_material("frost", spec_thresh=0.56)
    c.line(16, 5, 16, 27, PAL["frost"][5])
    c.bezier((6, 16), (16, 22), (26, 16), PAL["steel"][4], radius=0.9)
    c.add_sparkle(25, 7, (230, 255, 255, 255))
    c.apply_sel_out()
    c.add_glow(16, 16, 11, (110, 235, 255), 65)
    return c


def make_sum_ember_titan():
    c = PixelCanvas()
    # Cracked volcanic magma-heart core radiating flame
    c.poly([(16, 4), (24, 10), (26, 19), (20, 27), (12, 27), (6, 19), (8, 10)], PAL["basalt"][3], "basalt")
    c.shade_material("basalt", spec_thresh=0.68)
    # Glowing lava fissure cross
    c.circle(16, 16, 4.5, PAL["ember"][3], "ember")
    c.line(16, 6, 16, 25, PAL["ember"][4])
    c.line(8, 16, 24, 16, PAL["ember"][4])
    c.circle(16, 16, 2.2, PAL["ember"][5])
    c.apply_sel_out()
    c.add_glow(16, 16, 12, (255, 105, 30), 70)
    return c


def make_sum_astral_wyrm():
    c = PixelCanvas()
    # Coiled cosmic dragon-eye starlight orb in golden halo
    for y in range(4, 28):
        for x in range(4, 28):
            d = math.hypot(x - 16, y - 16)
            if 9.5 <= d <= 11.2:
                c.px(x, y, PAL["gold"][4], "gold")
    c.circle(16, 16, 7.5, PAL["astral"][3], "astral")
    c.shade_material("gold", spec_thresh=0.58)
    c.shade_material("astral", spec_thresh=0.58)
    # Vertical slit dragon pupil
    c.ellipse(16, 16, 1.5, 4.8, PAL["gold"][5])
    c.line(16, 13, 16, 19, PAL["astral"][0])
    c.apply_sel_out()
    c.add_glow(16, 16, 13, (200, 120, 255), 75)
    return c


def make_item_heart_crystal():
    c = PixelCanvas()
    # Faceted crystalline ruby heart with inner crystal bevel planes
    c.circle(11.0, 12.0, 5.8, PAL["ruby"][3], "ruby")
    c.circle(21.0, 12.0, 5.8, PAL["ruby"][3], "ruby")
    c.poly([(5, 13), (27, 13), (16, 27)], PAL["ruby"][3], "ruby")
    c.shade_material("ruby", spec_thresh=0.56)
    # Inner crystal facet lines
    c.poly([(11, 10), (16, 14), (16, 22), (9, 14)], PAL["ruby"][4])
    c.line(10, 10, 10, 14, PAL["ruby"][5])
    c.px(11, 9, (255, 245, 248, 255))
    c.add_sparkle(25, 6, (255, 225, 230, 255))
    c.apply_sel_out()
    c.add_glow(16, 16, 11, (255, 70, 100), 55)
    return c


def make_item_starlight_crystal():
    c = PixelCanvas()
    # 4-point radiant celestial star crystal
    pts = [(16, 3), (19, 13), (29, 16), (19, 19), (16, 29), (13, 19), (3, 16), (13, 13)]
    c.poly(pts, PAL["frost"][3], "frost")
    c.shade_material("frost", spec_thresh=0.56)
    c.circle(16, 16, 2.5, (255, 255, 255, 255))
    c.apply_sel_out()
    c.add_glow(16, 16, 12, (100, 225, 255), 65)
    return c


def make_item_infusion_core():
    c = PixelCanvas()
    # Floating violet energy sphere caged in brass equatorial rings
    c.circle(16, 16, 8.5, PAL["astral"][3], "astral")
    c.shade_material("astral", spec_thresh=0.56)
    c.bezier((6, 16), (16, 23), (26, 16), PAL["gold"][4], radius=1.0)
    c.circle(14, 13, 2.2, PAL["astral"][5])
    c.apply_sel_out()
    c.add_glow(16, 16, 11, (195, 115, 255), 65)
    return c


def make_item_overclock_head():
    c = PixelCanvas()
    # Spiral forged tungsten-and-copper drill bit cone
    c.poly([(8, 6), (24, 6), (16, 27)], PAL["steel"][3], "steel")
    c.rect(7, 5, 25, 9, PAL["brass"][3], "brass")
    c.shade_material("steel", spec_thresh=0.60)
    c.shade_material("brass", spec_thresh=0.60)
    # Spiral drill grooves
    for sy in (12, 16, 20, 23):
        hw = max(1, int((27 - sy) * 0.35))
        c.line(16 - hw, sy, 16 + hw, sy + 2, PAL["ember"][4])
    c.apply_sel_out()
    return c


def make_item_fracture_detonator():
    c = PixelCanvas()
    # Classic brass-and-crimson mining plunger detonator box
    c.rect(7, 13, 25, 26, PAL["ruby"][3], "ruby")
    c.rect(14, 8, 18, 13, PAL["steel"][3], "steel")
    c.rect(10, 5, 22, 8, PAL["gold"][4], "gold")
    c.shade_material("ruby", spec_thresh=0.64)
    c.shade_material("gold", spec_thresh=0.60)
    # Warning hazard band & lightning spark
    c.rect(9, 17, 23, 22, PAL["gold"][4])
    c.line(15, 18, 17, 20, PAL["ember"][2])
    c.line(17, 20, 15, 21, PAL["ember"][2])
    c.apply_sel_out()
    return c


# ==============================================================================
# 5. PLACEABLES & STATIONS (14)
# ==============================================================================
def make_place_torch():
    c = PixelCanvas()
    c.rect(14, 15, 18, 27, PAL["wood"][3], "wood")
    c.rect(13, 13, 19, 16, PAL["iron"][3], "iron")
    c.shade_material("wood")
    c.shade_material("iron")
    # Flickering layered flame
    c.poly([(11, 13), (13, 7), (16, 3), (19, 8), (21, 13)], PAL["ember"][3], "ember")
    c.poly([(13, 13), (16, 6), (19, 13)], PAL["ember"][5])
    c.apply_sel_out()
    c.add_glow(16, 9, 10, (255, 175, 55), 70)
    return c


def make_place_lantern():
    c = PixelCanvas()
    c.rect(15, 16, 17, 27, PAL["iron"][3], "iron")
    c.rect(11, 25, 21, 27, PAL["iron"][2], "iron")
    c.poly([(10, 8), (16, 4), (22, 8)], PAL["iron"][3], "iron")
    c.rect(11, 8, 21, 17, PAL["ember"][4])
    c.circle(16, 12, 2.5, PAL["ember"][5])
    c.line(11, 8, 11, 17, PAL["brass"][3])
    c.line(21, 8, 21, 17, PAL["brass"][3])
    c.shade_material("iron")
    c.apply_sel_out()
    c.add_glow(16, 12, 10, (255, 200, 80), 65)
    return c


def make_place_workbench():
    c = PixelCanvas()
    # 3/4 artisan woodworking bench with tools on top
    c.rect(4, 10, 28, 16, PAL["wood"][4], "wood")
    c.rect(6, 16, 10, 26, PAL["darkwood"][3], "darkwood")
    c.rect(22, 16, 26, 26, PAL["darkwood"][3], "darkwood")
    c.rect(10, 21, 22, 23, PAL["darkwood"][2], "darkwood")
    c.shade_material("wood", spec_thresh=0.68)
    c.shade_material("darkwood")
    # Steel saw/blueprint on tabletop
    c.rect(9, 11, 18, 14, PAL["steel"][4])
    c.rect(21, 11, 25, 13, PAL["copper"][4])
    c.apply_sel_out()
    return c


def make_place_furnace():
    c = PixelCanvas()
    # Domed stone forge furnace with chimney & glowing coals
    c.rect(12, 4, 20, 10, PAL["stone"][3], "stone")
    c.poly([(6, 11), (11, 7), (21, 7), (26, 11), (26, 26), (6, 26)], PAL["stone"][3], "stone")
    c.shade_material("stone", spec_thresh=0.70, dither=True)
    # Glowing arched firebox
    c.ellipse(16, 20, 5.5, 5.5, PAL["ember"][3])
    c.ellipse(16, 21, 3.8, 3.5, PAL["ember"][5])
    c.rect(10, 24, 22, 26, PAL["stone"][2])
    c.apply_sel_out()
    c.add_glow(16, 20, 9, (255, 120, 40), 55)
    return c


def make_place_anvil():
    c = PixelCanvas()
    # Classic horned blacksmith anvil
    c.poly([(3, 12), (10, 10), (26, 10), (26, 15), (21, 16), (22, 21), (26, 24), (26, 26),
            (6, 26), (6, 24), (11, 21), (12, 16), (7, 15)], PAL["steel"][3], "steel")
    c.shade_material("steel", spec_thresh=0.58)
    c.line(9, 11, 25, 11, PAL["steel"][5])
    c.apply_sel_out()
    return c


def make_place_cauldron():
    c = PixelCanvas()
    # Heavy cast-iron cauldron with bubbling emerald brew
    c.ellipse(16, 19, 9.5, 7.5, PAL["basalt"][3], "basalt")
    c.rect(8, 12, 24, 15, PAL["basalt"][4], "basalt")
    c.rect(9, 24, 12, 27, PAL["basalt"][2], "basalt")
    c.rect(20, 24, 23, 27, PAL["basalt"][2], "basalt")
    c.shade_material("basalt", spec_thresh=0.64)
    # Bubbling emerald potion top
    c.ellipse(16, 12, 6.8, 2.2, PAL["emerald"][4])
    c.circle(13, 8, 1.8, PAL["emerald"][5])
    c.circle(19, 9, 1.3, PAL["emerald"][4])
    c.circle(16, 5, 1.1, PAL["emerald"][5])
    c.apply_sel_out()
    return c


def make_place_chest():
    c = PixelCanvas()
    # Brass-bound wooden treasure chest
    c.rect(5, 10, 27, 25, PAL["wood"][3], "wood")
    c.shade_material("wood", spec_thresh=0.70)
    # Brass bands & lock plate
    c.rect(5, 15, 27, 17, PAL["gold"][3], "gold")
    c.rect(7, 10, 9, 25, PAL["gold"][3], "gold")
    c.rect(23, 10, 25, 25, PAL["gold"][3], "gold")
    c.rect(14, 14, 18, 20, PAL["gold"][4], "gold")
    c.shade_material("gold", spec_thresh=0.60)
    c.px(16, 17, PAL["basalt"][0])  # keyhole
    c.apply_sel_out()
    return c


def make_place_bed():
    c = PixelCanvas()
    # Cozy timber bed with fluffy pillow & quilted ruby blanket
    c.rect(6, 5, 26, 27, PAL["wood"][3], "wood")
    c.rect(8, 8, 24, 13, PAL["cloth"][5], "cloth")  # pillow
    c.rect(8, 14, 24, 25, PAL["ruby"][3], "ruby")   # blanket
    c.rect(8, 14, 24, 16, PAL["cream"][4])          # folded sheet
    c.shade_material("wood")
    c.shade_material("ruby", spec_thresh=0.64)
    c.shade_material("cloth", spec_thresh=0.72)
    c.apply_sel_out()
    return c


def make_place_door():
    c = PixelCanvas()
    # Paneled arched guild door with iron hinges & brass knob
    c.poly([(8, 27), (8, 9), (12, 5), (20, 5), (24, 9), (24, 27)], PAL["wood"][3], "wood")
    c.shade_material("wood", spec_thresh=0.70)
    c.rect(11, 9, 21, 16, PAL["darkwood"][2])
    c.rect(11, 19, 21, 24, PAL["darkwood"][2])
    c.circle(21, 17, 1.4, PAL["gold"][5])  # doorknob
    c.rect(8, 10, 11, 11, PAL["iron"][3])
    c.rect(8, 21, 11, 22, PAL["iron"][3])
    c.apply_sel_out()
    return c


def make_place_wood_floor():
    c = PixelCanvas()
    c.rect(5, 5, 27, 27, PAL["wood"][3], "wood")
    c.shade_material("wood", spec_thresh=0.74)
    for hy in (10, 16, 22):
        c.line(5, hy, 27, hy, PAL["wood"][1])
        c.line(5, hy + 1, 27, hy + 1, PAL["wood"][4])
    c.line(15, 5, 15, 10, PAL["wood"][1])
    c.line(21, 11, 21, 16, PAL["wood"][1])
    c.line(12, 17, 12, 22, PAL["wood"][1])
    c.apply_sel_out()
    return c


def make_place_powered_drill():
    c = PixelCanvas()
    # Heavy brass-and-steel automated mining drill rig
    c.rect(7, 6, 25, 18, PAL["brass"][3], "brass")
    c.rect(10, 9, 22, 15, PAL["frost"][4], "frost")
    c.poly([(11, 18), (21, 18), (16, 27)], PAL["steel"][4], "steel")
    c.shade_material("brass", spec_thresh=0.60)
    c.shade_material("steel", spec_thresh=0.60)
    c.shade_material("frost", spec_thresh=0.58)
    c.apply_sel_out()
    return c


def make_place_conveyor():
    c = PixelCanvas()
    # Mechanical brass-rail conveyor belt with glowing gold directional chevron
    c.rect(4, 7, 28, 25, PAL["basalt"][3], "basalt")
    c.rect(4, 7, 28, 10, PAL["brass"][3], "brass")
    c.rect(4, 22, 28, 25, PAL["brass"][3], "brass")
    c.shade_material("basalt")
    c.shade_material("brass", spec_thresh=0.62)
    # Bright directional chevron
    c.poly([(12, 12), (17, 12), (22, 16), (17, 20), (12, 20), (17, 16)], PAL["gold"][4])
    c.line(13, 13, 17, 16, PAL["gold"][5])
    c.apply_sel_out()
    return c


def make_place_core_conduit():
    c = PixelCanvas()
    # Stepped brass energy pylon with floating cyan crystal
    c.rect(6, 21, 26, 26, PAL["brass"][3], "brass")
    c.rect(9, 17, 23, 21, PAL["copper"][3], "copper")
    c.poly([(16, 4), (21, 11), (16, 18), (11, 11)], PAL["frost"][3], "frost")
    c.shade_material("brass", spec_thresh=0.62)
    c.shade_material("copper")
    c.shade_material("frost", spec_thresh=0.56)
    c.apply_sel_out()
    c.add_glow(16, 11, 9, (100, 230, 255), 65)
    return c


# ==============================================================================
# 6. UPGRADED WORLD SPRITES (5 in assets/v4_sprites/)
# ==============================================================================
def make_sprite_conveyor():
    """64x16 sheet of 4 directional riveted mechanical conveyor belt tiles (R, D, L, U)."""
    c = PixelCanvas(64, 16)
    dirs = ["R", "D", "L", "U"]
    for idx, d in enumerate(dirs):
        ox = idx * 16
        # Dark rubber/iron belt base
        c.rect(ox, 0, ox + 15, 15, PAL["basalt"][2])
        if d in ("R", "L"):
            # Top & bottom brass rails with rivets
            c.rect(ox, 0, ox + 15, 2, PAL["brass"][3])
            c.line(ox, 0, ox + 15, 0, PAL["brass"][5])
            c.rect(ox, 13, ox + 15, 15, PAL["brass"][2])
            c.line(ox, 15, ox + 15, 15, PAL["brass"][0])
            for rx in (ox + 2, ox + 7, ox + 13):
                c.px(rx, 1, PAL["brass"][5])
                c.px(rx, 14, PAL["brass"][4])
            # Belt treads
            for tx in range(ox + 1, ox + 15, 3):
                c.line(tx, 3, tx, 12, PAL["basalt"][1])
            # Gold chevron
            if d == "R":
                pts = [(ox + 5, 4), (ox + 8, 4), (ox + 12, 8), (ox + 8, 12), (ox + 5, 12), (ox + 9, 8)]
            else:
                pts = [(ox + 10, 4), (ox + 7, 4), (ox + 3, 8), (ox + 7, 12), (ox + 10, 12), (ox + 6, 8)]
            c.poly(pts, PAL["gold"][4])
        else:
            # Left & right brass rails
            c.rect(ox, 0, ox + 2, 15, PAL["brass"][3])
            c.line(ox, 0, ox, 15, PAL["brass"][5])
            c.rect(ox + 13, 0, ox + 15, 15, PAL["brass"][2])
            c.line(ox + 15, 0, ox + 15, 15, PAL["brass"][0])
            for ry in (2, 7, 13):
                c.px(ox + 1, ry, PAL["brass"][5])
                c.px(ox + 14, ry, PAL["brass"][4])
            for ty in range(1, 15, 3):
                c.line(ox + 3, ty, ox + 12, ty, PAL["basalt"][1])
            if d == "D":
                pts = [(ox + 4, 5), (ox + 4, 8), (ox + 8, 12), (ox + 12, 8), (ox + 12, 5), (ox + 8, 9)]
            else:
                pts = [(ox + 4, 10), (ox + 4, 7), (ox + 8, 3), (ox + 12, 7), (ox + 12, 10), (ox + 8, 6)]
            c.poly(pts, PAL["gold"][4])
    return c


def make_sprite_challenge_shrine():
    """32x32 cracked obsidian Challenge Shrine obelisk with glowing crimson rune & mossy plinth."""
    c = PixelCanvas(32, 32)
    # Stone plinth shadow base
    c.ellipse(16, 27, 11.5, 3.5, PAL["basalt"][1], "basalt")
    c.rect(8, 22, 24, 27, PAL["stone"][2], "stone")
    # Tapered obsidian obelisk
    c.poly([(10, 23), (11, 9), (16, 3), (21, 9), (22, 23)], PAL["basalt"][3], "basalt")
    c.shade_material("basalt", spec_thresh=0.68, dither=True)
    c.shade_material("stone", spec_thresh=0.72)
    # Glowing crimson challenge sigil & cracks
    c.line(16, 8, 16, 21, PAL["ember"][4])
    c.line(13, 12, 19, 12, PAL["ember"][4])
    c.circle(16, 12, 1.8, PAL["ember"][5])
    # Moss patches on pedestal
    c.ellipse(10, 25, 2.5, 1.3, PAL["leaf"][3])
    c.ellipse(22, 24, 2.2, 1.2, PAL["leaf"][2])
    c.apply_sel_out()
    c.add_glow(16, 13, 9, (255, 70, 50), 65)
    return c


def make_sprite_core_conduit():
    """32x32 ancient brass-and-slate energy pylon with induction coils & levitating cyan crystal."""
    c = PixelCanvas(32, 32)
    c.rect(5, 22, 27, 28, PAL["stone"][3], "stone")
    c.rect(8, 17, 24, 22, PAL["brass"][3], "brass")
    # Copper induction coils on left & right
    c.rect(9, 13, 12, 18, PAL["copper"][3], "copper")
    c.rect(20, 13, 23, 18, PAL["copper"][3], "copper")
    # Floating radiant cyan crystal
    c.poly([(16, 3), (21, 10), (16, 17), (11, 10)], PAL["frost"][3], "frost")
    c.shade_material("stone")
    c.shade_material("brass", spec_thresh=0.60)
    c.shade_material("copper", spec_thresh=0.64)
    c.shade_material("frost", spec_thresh=0.55)
    c.apply_sel_out()
    c.add_glow(16, 10, 10, (90, 230, 255), 75)
    return c


def make_sprite_ore_boulder():
    """32x32 craggy chiseled granite boulder with gleaming protruding gold/copper ore crystal clusters."""
    c = PixelCanvas(32, 32)
    c.poly([(5, 24), (4, 15), (9, 8), (18, 6), (26, 10), (28, 19), (24, 26), (11, 27)], PAL["stone"][3], "stone")
    c.shade_material("stone", spec_thresh=0.72, dither=True)
    # Rock facet shadow lines
    c.line(9, 14, 17, 17, PAL["stone"][1])
    c.line(17, 17, 23, 13, PAL["stone"][1])
    # Gleaming protruding ore clusters
    for ox, oy in [(11, 13), (20, 12), (16, 20), (23, 20), (9, 21)]:
        c.poly([(ox, oy - 3), (ox + 3, oy), (ox, oy + 3), (ox - 3, oy)], PAL["gold"][4], "gold")
    c.shade_material("gold", spec_thresh=0.56)
    c.apply_sel_out()
    return c


def make_sprite_archive_core():
    """48x48 grand gilded Archive Core monument with ornate brass arches & radiant crystal heart."""
    c = PixelCanvas(48, 48)
    # Stepped ancient stone dais
    c.ellipse(24, 40, 18.0, 5.5, PAL["stone"][2], "stone")
    c.ellipse(24, 37, 14.5, 4.5, PAL["stone"][3], "stone")
    # Ornate bronze-and-obsidian pedestal column
    c.rect(14, 21, 34, 38, PAL["basalt"][3], "basalt")
    # Sweeping golden armillary arch
    c.bezier((11, 24), (11, 8), (24, 7), PAL["gold"][3], radius=1.8, mat_name="gold")
    c.bezier((37, 24), (37, 8), (24, 7), PAL["gold"][3], radius=1.8, mat_name="gold")
    c.rect(13, 33, 35, 36, PAL["gold"][3], "gold")
    c.rect(13, 20, 35, 22, PAL["gold"][3], "gold")
    # Central levitating Archive Crystal
    c.poly([(24, 9), (30, 19), (24, 29), (18, 19)], PAL["frost"][3], "frost")
    c.shade_material("stone", spec_thresh=0.72)
    c.shade_material("basalt", spec_thresh=0.68)
    c.shade_material("gold", spec_thresh=0.58)
    c.shade_material("frost", spec_thresh=0.55)
    # Glowing archive rune dots on pedestal
    for rx in (18, 24, 30):
        c.circle(rx, 29, 1.3, PAL["frost"][5])
    c.add_sparkle(24, 6, (235, 255, 255, 255))
    c.apply_sel_out()
    c.add_glow(24, 19, 15, (100, 230, 255), 75)
    return c


OTHER_ITEM_GENERATORS = {
    # Materials, Ores & Bars (16)
    "mat_wood.png": make_mat_wood,
    "mat_stone.png": make_mat_stone,
    "mat_dirt_block.png": make_mat_dirt_block,
    "mat_wood_wall.png": make_mat_wood_wall,
    "ore_copper.png": lambda: _make_ore_chunk("stone", "copper", 0),
    "bar_copper.png": lambda: _make_ingot_bar("copper"),
    "ore_iron.png": lambda: _make_ore_chunk("stone", "steel", 1),
    "bar_iron.png": lambda: _make_ingot_bar("steel"),
    "ore_gold.png": lambda: _make_ore_chunk("stone", "gold", 2),
    "bar_gold.png": lambda: _make_ingot_bar("gold"),
    "ore_frostglass.png": lambda: _make_ore_chunk("basalt", "frost", 0, crystal=True),
    "ore_emberite.png": lambda: _make_ore_chunk("basalt", "ember", 1, crystal=True),
    "ore_astral_shard.png": lambda: _make_ore_chunk("basalt", "astral", 2, crystal=True),
    "mat_obsidian.png": make_mat_obsidian,
    "mat_gel.png": make_mat_gel,
    "mat_eclipse_core.png": make_mat_eclipse_core,
    "mat_scrap_parts.png": make_mat_scrap_parts,
    # Botanicals, Seeds & Fish (10)
    "seed_sunblossom.png": lambda: _make_seed_packet("gold"),
    "seed_moonberry.png": lambda: _make_seed_packet("astral"),
    "seed_frostwheat.png": lambda: _make_seed_packet("frost"),
    "seed_emberpepper.png": lambda: _make_seed_packet("ember"),
    "herb_sunblossom.png": make_herb_sunblossom,
    "herb_moonberry.png": make_herb_moonberry,
    "herb_frostwheat.png": make_herb_frostwheat,
    "herb_emberpepper.png": make_herb_emberpepper,
    "fish_guild_carp.png": lambda: _make_fish("teal", "copper", "cream"),
    "fish_frost_trout.png": lambda: _make_fish("sapphire", "frost", "cloth"),
    # Food, Meals & Potions (9)
    "food_berry_tart.png": make_food_berry_tart,
    "food_frost_bread.png": make_food_frost_bread,
    "meal_delvers_stew.png": lambda: _make_meal_bowl("copper", "leaf", "darkwood"),
    "meal_vanguard_feast.png": lambda: _make_meal_bowl("ember", "gold", "basalt"),
    "meal_starlit_broth.png": lambda: _make_meal_bowl("sapphire", "astral", "steel"),
    "meal_zephyr_skewer.png": make_meal_zephyr_skewer,
    "pot_hearth_tea.png": lambda: _make_potion("ruby", "round"),
    "pot_ember_tonic.png": lambda: _make_potion("ember", "tall"),
    "pot_second_wind.png": lambda: _make_potion("emerald", "diamond"),
    # Boss Summoners & Special Items (10)
    "sum_briar_stag.png": make_sum_briar_stag,
    "sum_tide_automaton.png": make_sum_tide_automaton,
    "sum_frost_archon.png": make_sum_frost_archon,
    "sum_ember_titan.png": make_sum_ember_titan,
    "sum_astral_wyrm.png": make_sum_astral_wyrm,
    "item_heart_crystal.png": make_item_heart_crystal,
    "item_starlight_crystal.png": make_item_starlight_crystal,
    "item_infusion_core.png": make_item_infusion_core,
    "item_overclock_head.png": make_item_overclock_head,
    "item_fracture_detonator.png": make_item_fracture_detonator,
    # Placeables (13)
    "place_torch.png": make_place_torch,
    "place_lantern.png": make_place_lantern,
    "place_workbench.png": make_place_workbench,
    "place_furnace.png": make_place_furnace,
    "place_anvil.png": make_place_anvil,
    "place_cauldron.png": make_place_cauldron,
    "place_chest.png": make_place_chest,
    "place_bed.png": make_place_bed,
    "place_door.png": make_place_door,
    "place_wood_floor.png": make_place_wood_floor,
    "place_powered_drill.png": make_place_powered_drill,
    "place_conveyor.png": make_place_conveyor,
    "place_core_conduit.png": make_place_core_conduit,
}

WORLD_SPRITE_GENERATORS = {
    "v4_conveyor.png": make_sprite_conveyor,
    "v4_challenge_shrine.png": make_sprite_challenge_shrine,
    "v4_core_conduit.png": make_sprite_core_conduit,
    "v4_ore_boulder.png": make_sprite_ore_boulder,
    "v4_archive_core.png": make_sprite_archive_core,
}

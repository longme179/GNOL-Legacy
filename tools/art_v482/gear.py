"""Bespoke 32x32 pixel-art generators for all 41 tools, weapons, off-hands, armor, and accessories."""
import math
from canvas import PixelCanvas, PAL, rgba


def _draw_diag_handle(c, x0, y0, x1, y1, mat="wood", wrap_mat=None, pommel_mat=None, radius=1.1):
    """Draw a rich diagonal handle from bottom-left (x0,y0) to top-right (x1,y1)."""
    c.thick_line(x0, y0, x1, y1, radius, PAL[mat][3], mat)
    c.shade_material(mat, light_dir=(-0.7, -0.7), spec_thresh=0.80)
    if wrap_mat:
        # Leather/cloth cross-wrap bands near grip
        for t in (0.16, 0.28, 0.40):
            gx = x0 + (x1 - x0) * t
            gy = y0 + (y1 - y0) * t
            c.line(gx - 1, gy - 1, gx + 1, gy + 1, PAL[wrap_mat][2])
            c.px(gx, gy - 1, PAL[wrap_mat][4])
    if pommel_mat:
        c.circle(x0, y0, 1.5, PAL[pommel_mat][3], pommel_mat)
        c.px(x0 - 1, y0 - 1, PAL[pommel_mat][5])
        c.px(x0 + 1, y0 + 1, PAL[pommel_mat][1])


# ==============================================================================
# 1. TOOLS (10) — TRUE TIER SILHOUETTE EVOLUTION
# ==============================================================================
def make_tool_wood_pick():
    c = PixelCanvas()
    _draw_diag_handle(c, 5, 26, 21, 10, "wood")
    # Chunky rustic hand-carved wooden pick head
    pts = [(11, 5), (17, 5), (23, 8), (27, 14), (26, 20), (23, 18), (21, 13), (17, 9), (12, 8)]
    c.poly(pts, PAL["darkwood"][3], "darkwood")
    c.shade_material("darkwood", spec_thresh=0.76)
    # Crisscross twine lashing at junction
    for p in [(18, 9), (19, 10), (20, 11), (19, 12), (21, 10), (18, 11)]:
        c.px(p[0], p[1], PAL["cream"][3])
    c.px(19, 9, PAL["cream"][5])
    c.px(20, 12, PAL["cream"][1])
    c.apply_sel_out()
    return c


def make_tool_copper_pick():
    c = PixelCanvas()
    _draw_diag_handle(c, 5, 26, 21, 10, "wood", wrap_mat="leather", pommel_mat="brass")
    # Smooth curved hammered copper dual-bevel head
    pts = [(9, 6), (15, 4), (22, 7), (27, 13), (26, 21), (23, 22), (22, 15), (18, 10), (11, 8)]
    c.poly(pts, PAL["copper"][3], "copper")
    c.shade_material("copper", spec_thresh=0.68)
    # Brass socket collar & center rivet
    c.poly([(17, 8), (21, 8), (23, 12), (19, 14), (16, 11)], PAL["brass"][3], "brass")
    c.shade_material("brass", spec_thresh=0.66)
    c.px(19, 10, PAL["brass"][5])
    c.apply_sel_out()
    return c


def make_tool_iron_pick():
    c = PixelCanvas()
    _draw_diag_handle(c, 5, 26, 22, 9, "darkwood", wrap_mat="leather", pommel_mat="iron")
    # Forged miner's pick: long tapered spike + flat rear chisel adze
    pts = [(8, 7), (13, 4), (19, 5), (24, 9), (28, 17), (26, 23), (24, 21), (22, 14), (18, 10), (12, 9)]
    c.poly(pts, PAL["steel"][3], "steel")
    c.shade_material("steel", spec_thresh=0.64)
    # Center ridge bevel & bolted collar
    c.line(14, 6, 23, 12, PAL["steel"][5])
    c.poly([(17, 7), (22, 8), (24, 12), (20, 14), (16, 11)], PAL["iron"][2])
    c.px(19, 10, PAL["gold"][4])  # brass bolt
    c.px(21, 11, PAL["iron"][5])
    # Top finial spike on socket
    c.poly([(21, 7), (24, 5), (23, 9)], PAL["steel"][4])
    c.px(24, 5, PAL["steel"][5])
    c.apply_sel_out()
    return c


def make_tool_frost_pick():
    c = PixelCanvas()
    _draw_diag_handle(c, 5, 26, 22, 9, "basalt", wrap_mat="frost", pommel_mat="frost")
    # Serrated crystalline frostglass crescent head
    pts = [(7, 7), (13, 4), (17, 3), (22, 6), (26, 10), (28, 16), (26, 24), (23, 21),
           (23, 15), (20, 11), (15, 9), (10, 9)]
    c.poly(pts, PAL["frost"][3], "frost")
    c.shade_material("frost", spec_thresh=0.62)
    # Faceted crystal ribs & icicle teeth
    c.line(13, 5, 23, 12, PAL["frost"][5])
    c.line(23, 12, 26, 21, PAL["frost"][5])
    c.poly([(18, 7), (22, 7), (24, 11), (20, 13), (17, 10)], PAL["steel"][3], "steel")
    c.shade_material("steel", spec_thresh=0.68)
    c.px(20, 9, PAL["frost"][5])
    c.add_sparkle(27, 8, (220, 255, 255, 255))
    c.apply_sel_out()
    c.add_glow(22, 10, 8, (110, 230, 255), 55)
    return c


def make_tool_ember_pick():
    c = PixelCanvas()
    _draw_diag_handle(c, 5, 26, 22, 9, "basalt", wrap_mat="ember", pommel_mat="gold")
    # Heavy jagged volcanic war-pick with obsidian claws
    pts = [(6, 9), (12, 4), (19, 4), (25, 8), (28, 15), (26, 25), (22, 21),
           (23, 15), (19, 11), (13, 10)]
    c.poly(pts, PAL["basalt"][3], "basalt")
    c.shade_material("basalt", spec_thresh=0.72)
    # Glowing molten magma core fissure along blade
    c.bezier((9, 8), (20, 7), (25, 21), PAL["ember"][3], radius=0.9)
    c.bezier((11, 7), (20, 7), (25, 19), PAL["ember"][5], radius=0.5)
    # Gold collar spikes
    c.poly([(17, 7), (22, 7), (24, 12), (19, 13)], PAL["gold"][3], "gold")
    c.shade_material("gold", spec_thresh=0.65)
    c.px(20, 10, PAL["ember"][5])
    c.apply_sel_out()
    c.add_glow(21, 10, 9, (255, 110, 35), 65)
    return c


def make_tool_wood_axe():
    c = PixelCanvas()
    _draw_diag_handle(c, 5, 26, 22, 9, "wood")
    # Rustic lashed stone/wood wedge axe head
    pts = [(14, 6), (22, 7), (26, 13), (22, 19), (16, 15), (14, 11)]
    c.poly(pts, PAL["stone"][3], "stone")
    c.shade_material("stone", spec_thresh=0.72)
    c.line(22, 8, 25, 13, PAL["stone"][5])
    # Twine lashing
    c.line(16, 10, 20, 14, PAL["cream"][4])
    c.line(17, 9, 21, 13, PAL["cream"][2])
    c.apply_sel_out()
    return c


def make_tool_iron_axe():
    c = PixelCanvas()
    _draw_diag_handle(c, 5, 26, 23, 8, "darkwood", wrap_mat="leather", pommel_mat="brass")
    # Bearded Nordic forged steel axe head
    pts = [(15, 5), (22, 6), (27, 12), (27, 19), (22, 22), (18, 17), (18, 12), (15, 9)]
    c.poly(pts, PAL["steel"][3], "steel")
    c.shade_material("steel", spec_thresh=0.62)
    # Gleaming cutting edge bevel
    c.bezier((23, 7), (27, 14), (23, 21), PAL["steel"][5], radius=0.6)
    # Brass socket & rivets
    c.poly([(17, 9), (20, 8), (22, 11), (19, 13)], PAL["brass"][3], "brass")
    c.shade_material("brass")
    c.apply_sel_out()
    return c


def make_tool_hoe():
    c = PixelCanvas()
    _draw_diag_handle(c, 5, 26, 22, 9, "wood", wrap_mat="leather")
    # Iron ferrule & wide curved garden hoe blade
    c.poly([(18, 6), (24, 8), (27, 14), (24, 17), (21, 16), (21, 11), (18, 9)], PAL["iron"][3], "iron")
    c.shade_material("iron", spec_thresh=0.64)
    c.line(24, 16, 27, 14, PAL["iron"][5])
    c.circle(20, 10, 1.4, PAL["brass"][3], "brass")
    c.shade_material("brass")
    c.apply_sel_out()
    return c


def make_tool_watering_can():
    c = PixelCanvas()
    # Curved top & back handle
    c.bezier((11, 13), (17, 4), (25, 11), PAL["copper"][2], radius=1.0, mat_name="copper")
    c.bezier((24, 12), (28, 17), (24, 23), PAL["copper"][2], radius=1.0, mat_name="copper")
    # Spout going top-left
    c.poly([(12, 22), (5, 13), (7, 11), (14, 18)], PAL["copper"][3], "copper")
    # Rose sprinkler head (brass)
    c.ellipse(5, 11, 2.5, 3.0, PAL["brass"][3], "brass")
    # Main cylindrical copper body
    c.poly([(12, 13), (24, 13), (25, 25), (11, 25)], PAL["copper"][3], "copper")
    c.ellipse(18, 13, 6.0, 2.0, PAL["copper"][4], "copper")
    c.shade_material("copper", spec_thresh=0.66)
    c.shade_material("brass", spec_thresh=0.65)
    # Rim opening & brass band
    c.ellipse(18, 13, 4.0, 1.2, PAL["copper"][1])
    c.line(12, 22, 24, 22, PAL["brass"][4])
    c.line(12, 23, 24, 23, PAL["brass"][2])
    c.apply_sel_out()
    return c


def make_tool_fishing_rod():
    c = PixelCanvas()
    # Curved flexible bamboo rod from bottom-left to top-right
    c.bezier((4, 26), (13, 15), (23, 5), PAL["wood"][3], radius=1.0, mat_name="wood")
    c.shade_material("wood", spec_thresh=0.72)
    # Bamboo segment rings & brass reel
    for p in [(9, 20), (14, 14), (19, 9)]:
        c.px(p[0], p[1], PAL["darkwood"][1])
    c.circle(9, 22, 2.2, PAL["brass"][3], "brass")
    c.shade_material("brass")
    # Taut fishing line hanging down from tip (23,5)
    c.line(23, 6, 25, 20, PAL["cloth"][5])
    # Red & white striped bobber
    c.circle(25, 21, 2.3, PAL["ruby"][3], "ruby")
    c.rect(23, 19, 27, 20, PAL["cloth"][5])
    c.px(24, 21, PAL["ruby"][5])
    c.px(26, 22, PAL["ruby"][1])
    # Curved silver hook
    c.line(25, 24, 25, 26, PAL["steel"][4])
    c.px(24, 27, PAL["steel"][5])
    c.px(23, 26, PAL["steel"][4])
    c.apply_sel_out()
    return c


# ==============================================================================
# 2. WEAPONS (9) — ICONIC RPG SILHOUETTES
# ==============================================================================
def make_wpn_copper_blade():
    c = PixelCanvas()
    # Leather grip & octagonal brass pommel
    _draw_diag_handle(c, 4, 27, 11, 20, "leather", wrap_mat="wood", pommel_mat="brass", radius=1.2)
    # Hefty broad double-edged copper broadsword blade (5px wide)
    pts = [(10, 17), (23, 4), (28, 3), (27, 8), (14, 21)]
    c.poly(pts, PAL["copper"][3], "copper")
    c.shade_material("copper", spec_thresh=0.58)
    # Central dark fuller groove & gleaming top-left bevel edge
    c.line(13, 18, 24, 7, PAL["copper"][1])
    c.line(11, 16, 24, 3, PAL["copper"][5])
    # Bold winged brass crossguard
    c.poly([(5, 15), (8, 13), (18, 23), (16, 26), (11, 21)], PAL["brass"][3], "brass")
    c.shade_material("brass", spec_thresh=0.60)
    c.circle(12, 19, 1.3, PAL["ruby"][4])
    c.px(11, 18, PAL["ruby"][5])
    c.apply_sel_out()
    return c


def make_wpn_iron_halberd():
    c = PixelCanvas()
    # Long steel-shod polearm shaft
    _draw_diag_handle(c, 4, 27, 23, 8, "darkwood", wrap_mat="leather", pommel_mat="iron", radius=0.95)
    # Tall piercing spearhead at top-right
    c.poly([(21, 8), (27, 3), (25, 10)], PAL["steel"][3], "steel")
    # Broad curved crescent axe blade on lower-right side
    c.poly([(17, 13), (22, 11), (26, 15), (25, 21), (20, 22), (18, 17)], PAL["steel"][3], "steel")
    # Rear armor-piercing fluke hook on top-left
    c.poly([(16, 12), (12, 8), (15, 7), (19, 10)], PAL["steel"][3], "steel")
    c.shade_material("steel", spec_thresh=0.60)
    c.bezier((22, 12), (26, 16), (21, 21), PAL["steel"][5], radius=0.5)
    # Brass collar
    c.circle(19, 12, 1.7, PAL["brass"][3], "brass")
    c.shade_material("brass")
    c.apply_sel_out()
    return c


def make_wpn_ember_hammer():
    c = PixelCanvas()
    _draw_diag_handle(c, 5, 26, 20, 11, "basalt", wrap_mat="leather", pommel_mat="gold", radius=1.2)
    # Massive forged volcanic warhammer head
    pts = [(12, 8), (19, 3), (28, 12), (23, 19), (14, 10)]
    c.poly([(11, 9), (18, 3), (28, 13), (22, 20)], PAL["basalt"][3], "basalt")
    c.shade_material("basalt", spec_thresh=0.68)
    # Brass end caps / striking faces
    c.line(11, 9, 18, 3, PAL["gold"][4])
    c.line(22, 20, 28, 13, PAL["gold"][3])
    # Glowing molten lava cracks & ember core
    c.line(16, 8, 22, 14, PAL["ember"][4])
    c.line(18, 10, 21, 8, PAL["ember"][5])
    c.circle(20, 11, 2.0, PAL["ember"][3])
    c.px(20, 11, PAL["ember"][5])
    # Top volcanic spike
    c.poly([(22, 6), (26, 4), (24, 9)], PAL["gold"][4])
    c.apply_sel_out()
    c.add_glow(20, 11, 10, (255, 105, 30), 65)
    return c


def make_wpn_hunter_bow():
    c = PixelCanvas()
    # Graceful recurve yew hunting bow (curving top-left to bottom-right)
    c.bezier((8, 5), (25, 7), (25, 24), PAL["wood"][3], radius=1.25, mat_name="wood")
    c.shade_material("wood", spec_thresh=0.70)
    # Horn tips
    c.circle(8, 5, 1.3, PAL["cream"][4])
    c.circle(25, 24, 1.3, PAL["cream"][4])
    # Leather grip wrap in center
    c.circle(21, 11, 1.7, PAL["leather"][2])
    c.px(21, 10, PAL["leather"][4])
    # Taut bowstring
    c.line(8, 6, 24, 24, PAL["cloth"][4])
    # Nocked arrow with steel tip & red fletching
    c.line(7, 24, 25, 6, PAL["cream"][3])
    c.poly([(23, 5), (27, 4), (26, 8)], PAL["steel"][4])
    c.px(27, 4, PAL["steel"][5])
    c.poly([(6, 22), (9, 22), (8, 25), (5, 25)], PAL["ruby"][3])
    c.px(6, 23, PAL["ruby"][5])
    c.apply_sel_out()
    return c


def make_wpn_frost_crossbow():
    c = PixelCanvas()
    # Dark iron stock along bottom-left -> top-right
    c.thick_line(6, 25, 23, 8, 1.5, PAL["basalt"][3], "basalt")
    c.shade_material("basalt", spec_thresh=0.72)
    # Twin crystalline frostglass prod limbs
    c.bezier((7, 7), (16, 8), (24, 23), PAL["frost"][3], radius=1.35, mat_name="frost")
    c.shade_material("frost", spec_thresh=0.60)
    # Bowstring pulled back to latch
    c.line(8, 8, 13, 18, PAL["cloth"][5])
    c.line(23, 22, 13, 18, PAL["cloth"][5])
    # Loaded glowing ice bolt
    c.line(13, 18, 26, 5, PAL["frost"][5])
    c.poly([(24, 4), (28, 3), (27, 7)], PAL["frost"][5])
    # Brass trigger & stirrup
    c.px(11, 21, PAL["gold"][4])
    c.px(12, 22, PAL["gold"][3])
    c.apply_sel_out()
    c.add_glow(24, 7, 7, (120, 230, 255), 55)
    return c


def make_wpn_astral_staff():
    c = PixelCanvas()
    _draw_diag_handle(c, 5, 26, 19, 12, "darkwood", wrap_mat="astral", pommel_mat="gold", radius=1.05)
    # Ornate golden crescent cradle at head
    c.bezier((14, 9), (19, 17), (26, 14), PAL["gold"][3], radius=1.1, mat_name="gold")
    c.bezier((14, 9), (16, 4), (22, 4), PAL["gold"][3], radius=0.9, mat_name="gold")
    c.shade_material("gold", spec_thresh=0.64)
    # Levitating radiant astral orb
    c.circle(22, 9, 4.0, PAL["astral"][3], "astral")
    c.shade_material("astral", spec_thresh=0.58)
    c.circle(21, 8, 1.4, PAL["astral"][5])
    c.add_sparkle(27, 4, (255, 240, 255, 255))
    c.add_sparkle(13, 5, (255, 230, 170, 255))
    c.apply_sel_out()
    c.add_glow(22, 9, 10, (195, 115, 255), 75)
    return c


def make_wpn_wisp_tome():
    c = PixelCanvas()
    # Thick angled grimoire (front cover + parchment page edges)
    # Parchment pages (bottom & right edge)
    c.poly([(9, 25), (25, 25), (26, 27), (10, 27)], PAL["cream"][4], "cream")
    c.poly([(24, 6), (26, 7), (26, 26), (24, 25)], PAL["cream"][3], "cream")
    # Leather/sapphire cover
    c.poly([(6, 5), (24, 5), (24, 25), (6, 25)], PAL["sapphire"][2], "sapphire")
    c.rect(6, 5, 9, 25, PAL["sapphire"][1])  # spine
    c.shade_material("sapphire", spec_thresh=0.70)
    c.shade_material("cream")
    # Brass corner clasps & spine ribs
    for cx, cy in [(22, 6), (22, 23), (7, 6), (7, 23)]:
        c.rect(cx, cy, cx + 1, cy + 1, PAL["gold"][4])
    for sy in (10, 15, 20):
        c.line(6, sy, 9, sy, PAL["gold"][3])
    # Glowing wisp emblem on cover
    c.poly([(16, 9), (20, 15), (16, 21), (12, 15)], PAL["frost"][4])
    c.circle(16, 15, 2.0, PAL["frost"][5])
    c.apply_sel_out()
    c.add_glow(16, 15, 9, (90, 210, 255), 55)
    return c


def make_wpn_eclipse_blade():
    c = PixelCanvas()
    _draw_diag_handle(c, 4, 27, 11, 20, "basalt", wrap_mat="gold", pommel_mat="astral", radius=1.1)
    # Legendary serrated dark-violet greatsword blade
    pts = [(10, 18), (24, 4), (28, 3), (27, 7), (13, 21)]
    c.poly(pts, PAL["astral"][2], "astral")
    c.shade_material("astral", spec_thresh=0.64)
    # Glowing starlight core channel
    c.line(12, 19, 26, 5, PAL["astral"][5])
    c.line(13, 18, 25, 6, PAL["gold"][5])
    # Sweeping winged golden crossguard
    c.poly([(5, 15), (9, 13), (18, 22), (16, 26), (11, 21)], PAL["gold"][3], "gold")
    c.shade_material("gold", spec_thresh=0.60)
    c.circle(12, 19, 1.5, PAL["astral"][5])
    c.add_sparkle(25, 11, (255, 240, 190, 255))
    c.apply_sel_out()
    c.add_glow(20, 11, 10, (190, 100, 255), 70)
    return c


def make_wpn_chakram_blade():
    c = PixelCanvas()
    # Outer razor steel rim + inner sculpted sun-brass grip ring
    for y in range(3, 29):
        for x in range(3, 29):
            d = math.hypot(x - 15.5, y - 15.5)
            if 9.0 <= d <= 12.2:
                c.px(x, y, PAL["steel"][4], "steel")
            elif 6.0 <= d < 9.0:
                c.px(x, y, PAL["gold"][3], "gold")
    # 4 notched aerodynamic blade fins
    c.poly([(13, 2), (21, 3), (18, 6), (13, 5)], PAL["steel"][5], "steel")
    c.poly([(29, 13), (28, 21), (25, 18), (26, 13)], PAL["steel"][5], "steel")
    c.poly([(18, 29), (10, 28), (13, 25), (18, 26)], PAL["steel"][4], "steel")
    c.poly([(2, 18), (3, 10), (6, 13), (5, 18)], PAL["steel"][4], "steel")
    c.shade_material("gold", spec_thresh=0.58)
    c.shade_material("steel", spec_thresh=0.56)
    for rx, ry in [(15, 8), (23, 15), (16, 23), (8, 16)]:
        c.px(rx, ry, PAL["ember"][5])
    c.apply_sel_out()
    return c


# ==============================================================================
# 3. OFF-HANDS (4)
# ==============================================================================
def make_off_dash_feather():
    c = PixelCanvas()
    # Sweeping luminous wind-spirit quill feather
    pts = [(6, 24), (9, 15), (17, 7), (26, 4), (25, 11), (18, 19), (10, 23)]
    c.poly(pts, PAL["frost"][3], "frost")
    c.shade_material("frost", spec_thresh=0.58)
    # Feather notches for organic silhouette
    c.clear_px(13, 11)
    c.clear_px(21, 15)
    # Golden quill shaft
    c.bezier((5, 26), (14, 17), (24, 6), PAL["gold"][4], radius=0.65)
    c.px(6, 25, PAL["gold"][5])
    c.add_sparkle(10, 8, (220, 255, 255, 255))
    c.add_sparkle(24, 20, (220, 255, 255, 255))
    c.apply_sel_out()
    c.add_glow(16, 14, 11, (110, 235, 255), 50)
    return c


def make_off_aegis_shield():
    c = PixelCanvas()
    # Heraldic heater shield with riveted gold trim & steel face
    outer = [(6, 5), (25, 5), (25, 16), (21, 23), (15.5, 28), (10, 23), (6, 16)]
    inner = [(9, 8), (22, 8), (22, 15), (19, 21), (15.5, 25), (12, 21), (9, 15)]
    c.poly(outer, PAL["gold"][3], "gold")
    c.poly(inner, PAL["steel"][3], "steel")
    c.shade_material("gold", spec_thresh=0.62)
    c.shade_material("steel", spec_thresh=0.60)
    # Central embossed sun-crest emblem
    c.poly([(15.5, 10), (19, 15), (15.5, 20), (12, 15)], PAL["gold"][4])
    c.circle(15.5, 15, 1.5, PAL["gold"][5])
    # Corner rivets
    for rx, ry in [(8, 7), (23, 7), (8, 15), (23, 15)]:
        c.px(rx, ry, PAL["gold"][5])
    c.apply_sel_out()
    return c


def make_off_flare_lantern():
    c = PixelCanvas()
    # Hanging top ring
    c.circle(16, 5, 2.2, PAL["iron"][3], "iron")
    c.clear_px(16, 5)
    # Domed wrought-iron roof & base
    c.poly([(9, 10), (16, 6), (23, 10)], PAL["iron"][3], "iron")
    c.rect(9, 23, 23, 26, PAL["iron"][3], "iron")
    # Glowing amber glass chamber
    c.rect(10, 11, 22, 22, PAL["ember"][4], "ember")
    c.ellipse(16, 17, 3.5, 4.5, PAL["ember"][5])
    c.circle(16, 16, 1.8, (255, 255, 230, 255))
    # Protective vertical brass cage bars
    for bx in (10, 16, 22):
        c.line(bx, 10, bx, 23, PAL["brass"][2])
        c.px(bx, 11, PAL["brass"][4])
    c.shade_material("iron", spec_thresh=0.66)
    c.apply_sel_out()
    c.add_glow(16, 17, 11, (255, 195, 70), 65)
    return c


def make_off_grappling_hook():
    c = PixelCanvas()
    # Coiled hemp rope at bottom-left
    c.circle(9, 23, 4.5, PAL["cream"][3], "cream")
    c.circle(9, 23, 2.0, PAL["cream"][1])
    c.shade_material("cream", spec_thresh=0.72)
    # Rope line connecting to brass swivel ring
    c.line(12, 20, 16, 16, PAL["cream"][4])
    c.circle(16, 16, 2.0, PAL["brass"][4], "brass")
    # Heavy forged 3-prong iron grappling claw
    c.thick_line(17, 15, 25, 7, 1.1, PAL["steel"][3], "steel")
    # Left prong
    c.bezier((23, 9), (15, 5), (11, 10), PAL["steel"][3], radius=1.0, mat_name="steel")
    # Right prong
    c.bezier((23, 9), (27, 17), (22, 21), PAL["steel"][3], radius=1.0, mat_name="steel")
    # Center spear tip
    c.poly([(24, 5), (28, 4), (27, 8)], PAL["steel"][4], "steel")
    c.shade_material("steel", spec_thresh=0.60)
    c.shade_material("brass")
    c.apply_sel_out()
    return c


# ==============================================================================
# 4. ARMOR (10) — DISTINCT HELMS, CROWNS, CUIRASSES & ROBES
# ==============================================================================
def make_arm_copper_helm():
    c = PixelCanvas()
    # Domed copper legionary helm with noseguard & cheek plates
    c.ellipse(16, 13, 9.5, 8.5, PAL["copper"][3], "copper")
    c.rect(7, 14, 12, 24, PAL["copper"][3], "copper")  # left cheek
    c.rect(20, 14, 25, 24, PAL["copper"][3], "copper")  # right cheek
    c.rect(15, 14, 17, 22, PAL["copper"][4], "copper")  # noseguard
    c.shade_material("copper", spec_thresh=0.62)
    # Brass brow band & crest ridge
    c.rect(7, 12, 25, 14, PAL["brass"][3], "brass")
    c.line(16, 4, 16, 12, PAL["brass"][4])
    c.shade_material("brass")
    c.apply_sel_out()
    return c


def make_arm_iron_helm():
    c = PixelCanvas()
    # Full knight's visored sallet helm with crest & breathing slits
    c.ellipse(16, 14, 9.5, 9.5, PAL["steel"][3], "steel")
    c.poly([(7, 15), (25, 15), (23, 25), (16, 27), (9, 25)], PAL["steel"][3], "steel")
    c.shade_material("steel", spec_thresh=0.60)
    # Dark visor eye slit & vertical breathing vents
    c.rect(9, 14, 23, 16, PAL["steel"][0])
    c.line(10, 15, 14, 15, PAL["steel"][1])
    c.line(18, 15, 22, 15, PAL["steel"][1])
    for vx in (12, 16, 20):
        c.line(vx, 19, vx, 23, PAL["steel"][0])
    # Gold crest trim
    c.line(16, 4, 16, 13, PAL["gold"][4])
    c.apply_sel_out()
    return c


def make_arm_frost_tiara():
    c = PixelCanvas()
    # Delicate royal frostglass circlet with 3 tall faceted ice spires
    c.bezier((6, 22), (16, 27), (26, 22), PAL["steel"][3], radius=1.5, mat_name="steel")
    c.bezier((6, 20), (16, 24), (26, 20), PAL["steel"][4], radius=1.0, mat_name="steel")
    # 3 tall crystal spires
    c.poly([(13, 21), (16, 5), (19, 21)], PAL["frost"][3], "frost")
    c.poly([(8, 21), (9, 10), (13, 20)], PAL["frost"][3], "frost")
    c.poly([(24, 21), (23, 10), (19, 20)], PAL["frost"][3], "frost")
    c.shade_material("frost", spec_thresh=0.58)
    c.shade_material("steel", spec_thresh=0.64)
    c.circle(16, 18, 1.8, PAL["sapphire"][4])
    c.px(15, 17, PAL["frost"][5])
    c.add_sparkle(16, 4, (220, 255, 255, 255))
    c.apply_sel_out()
    c.add_glow(16, 14, 10, (110, 235, 255), 55)
    return c


def make_arm_basalt_helm():
    c = PixelCanvas()
    # Horned volcanic juggernaut helm with menacing V-brow & twin glowing ember eyes
    c.ellipse(16, 16, 8.8, 8.2, PAL["basalt"][3], "basalt")
    c.poly([(8, 17), (24, 17), (22, 26), (16, 28), (10, 26)], PAL["basalt"][3], "basalt")
    # Sweeping volcanic horns
    c.bezier((8, 14), (3, 9), (5, 3), PAL["basalt"][2], radius=1.5, mat_name="basalt")
    c.bezier((24, 14), (29, 9), (27, 3), PAL["basalt"][2], radius=1.5, mat_name="basalt")
    c.shade_material("basalt", spec_thresh=0.66)
    # Dark armored T-visor recess
    c.rect(10, 16, 22, 19, PAL["basalt"][0])
    c.rect(15, 18, 17, 25, PAL["basalt"][0])
    # Fierce angled glowing ember eyes
    c.line(11, 16, 14, 18, PAL["ember"][5])
    c.line(21, 16, 18, 18, PAL["ember"][5])
    c.px(12, 17, PAL["ember"][4])
    c.px(20, 17, PAL["ember"][4])
    # Central gold brow crest
    c.poly([(14, 9), (16, 13), (18, 9)], PAL["gold"][4])
    c.apply_sel_out()
    c.add_glow(16, 17, 8, (255, 100, 30), 60)
    return c


def make_arm_astral_crown():
    c = PixelCanvas()
    # Regal golden filigree crown with violet starlight gems
    c.poly([(6, 24), (5, 11), (11, 16), (16, 7), (21, 16), (27, 11), (26, 24)], PAL["gold"][3], "gold")
    c.rect(6, 21, 26, 25, PAL["gold"][3], "gold")
    c.shade_material("gold", spec_thresh=0.60)
    # Violet velvet inner cap
    c.poly([(9, 20), (11, 16), (16, 12), (21, 16), (23, 20)], PAL["astral"][2], "astral")
    c.shade_material("astral")
    # Glowing starlight gems
    c.circle(16, 23, 2.0, PAL["astral"][4])
    c.px(15, 22, PAL["astral"][5])
    c.px(10, 23, PAL["frost"][4])
    c.px(22, 23, PAL["frost"][4])
    c.add_sparkle(16, 5, (255, 245, 255, 255))
    c.apply_sel_out()
    c.add_glow(16, 14, 10, (195, 120, 255), 60)
    return c


def _draw_cuirass_base(c, mat, trim_mat, style="plate"):
    """Helper for rich chestplate/robe silhouettes."""
    # Pauldrons + torso
    c.poly([(5, 8), (11, 5), (14, 9), (18, 9), (21, 5), (27, 8),
            (25, 15), (22, 15), (23, 26), (16, 28), (9, 26), (10, 15), (7, 15)], PAL[mat][3], mat)
    c.shade_material(mat, spec_thresh=0.62)
    # Belt / sash
    c.rect(10, 20, 22, 22, PAL[trim_mat][3], trim_mat)
    c.shade_material(trim_mat, spec_thresh=0.64)
    c.rect(15, 20, 17, 22, PAL["gold"][4])


def make_arm_copper_mail():
    c = PixelCanvas()
    _draw_cuirass_base(c, "copper", "leather")
    # Rivets & neck trim
    c.line(12, 9, 20, 9, PAL["brass"][4])
    for rx in (11, 21):
        c.px(rx, 13, PAL["brass"][5])
        c.px(rx, 17, PAL["brass"][5])
    c.apply_sel_out()
    return c


def make_arm_iron_mail():
    c = PixelCanvas()
    _draw_cuirass_base(c, "steel", "leather")
    # Heraldic gold vertical tabard stripe & layered chest plates
    c.rect(14, 10, 18, 25, PAL["gold"][3], "gold")
    c.shade_material("gold", spec_thresh=0.62)
    c.line(10, 15, 14, 15, PAL["steel"][1])
    c.line(18, 15, 22, 15, PAL["steel"][1])
    c.apply_sel_out()
    return c


def make_arm_frost_robe():
    c = PixelCanvas()
    # Flowing winter archmage robe with wide sleeves & fur collar
    c.poly([(4, 10), (11, 5), (21, 5), (28, 10), (26, 18), (22, 17),
            (25, 27), (7, 27), (10, 17), (6, 18)], PAL["sapphire"][3], "sapphire")
    c.shade_material("sapphire", spec_thresh=0.64)
    # White fur collar & icy rune sash
    c.ellipse(16, 8, 6.0, 2.5, PAL["cloth"][5], "cloth")
    c.shade_material("cloth", spec_thresh=0.66)
    c.rect(14, 10, 18, 27, PAL["frost"][4])
    c.line(16, 11, 16, 26, PAL["frost"][5])
    c.apply_sel_out()
    return c


def make_arm_ember_plate():
    c = PixelCanvas()
    _draw_cuirass_base(c, "basalt", "ember")
    # Spiked volcanic pauldrons & glowing magma chest vents
    c.poly([(5, 8), (3, 4), (9, 6)], PAL["basalt"][4])
    c.poly([(27, 8), (29, 4), (23, 6)], PAL["basalt"][4])
    c.line(12, 12, 15, 15, PAL["ember"][5])
    c.line(20, 12, 17, 15, PAL["ember"][5])
    c.circle(16, 15, 1.8, PAL["ember"][4])
    c.px(16, 15, PAL["ember"][5])
    c.apply_sel_out()
    c.add_glow(16, 15, 8, (255, 100, 30), 55)
    return c


def make_arm_keeper_mantle():
    c = PixelCanvas()
    # Grand Archivist's layered emerald-gold cloak & shoulder mantle
    c.poly([(5, 9), (12, 5), (20, 5), (27, 9), (26, 27), (6, 27)], PAL["teal"][2], "teal")
    c.poly([(4, 9), (12, 5), (20, 5), (28, 9), (25, 16), (16, 18), (7, 16)], PAL["emerald"][3], "emerald")
    c.shade_material("teal", spec_thresh=0.68)
    c.shade_material("emerald", spec_thresh=0.62)
    # Gold clasp & embroidered archive stole
    c.circle(16, 10, 2.2, PAL["gold"][4], "gold")
    c.rect(14, 13, 18, 26, PAL["gold"][3], "gold")
    c.shade_material("gold", spec_thresh=0.60)
    c.px(16, 10, PAL["frost"][5])
    c.apply_sel_out()
    return c


# ==============================================================================
# 5. ACCESSORIES (8) — NO MORE FLAT SQUARES!
# ==============================================================================
def make_acc_sunforged_signet():
    c = PixelCanvas()
    # Sculpted 3D gold signet ring with inset glowing ruby/sunstone
    for y in range(9, 27):
        for x in range(7, 26):
            d = math.hypot((x - 16) / 8.0, (y - 18) / 7.5)
            if 0.62 <= d <= 1.04:
                c.px(x, y, PAL["gold"][3], "gold")
    # Raised bezel setting on top
    c.poly([(11, 10), (16, 6), (21, 10), (19, 14), (13, 14)], PAL["gold"][4], "gold")
    c.shade_material("gold", spec_thresh=0.58)
    # Inset sun-ruby gem
    c.poly([(13, 10), (16, 7), (19, 10), (16, 13)], PAL["ruby"][3], "ruby")
    c.shade_material("ruby", spec_thresh=0.56)
    c.px(15, 9, PAL["ruby"][5])
    c.add_sparkle(12, 6, (255, 245, 190, 255))
    c.apply_sel_out()
    return c


def make_acc_chrono_compass():
    c = PixelCanvas()
    # Brass pocket-chronometer with top fob ring, parchment dial & red/blue needle
    c.circle(16, 6, 2.5, PAL["brass"][3], "brass")
    c.clear_px(16, 6)
    c.circle(16, 17, 9.5, PAL["brass"][3], "brass")
    c.circle(16, 17, 7.0, PAL["cream"][4], "cream")
    c.shade_material("brass", spec_thresh=0.60)
    c.shade_material("cream", spec_thresh=0.72)
    # Cardinal ticks
    for tx, ty in [(16, 11), (16, 23), (10, 17), (22, 17)]:
        c.px(tx, ty, PAL["brass"][1])
    # Compass needle
    c.line(12, 21, 20, 13, PAL["ruby"][3])
    c.line(16, 17, 20, 13, PAL["ruby"][4])
    c.line(16, 17, 12, 21, PAL["sapphire"][3])
    c.circle(16, 17, 1.2, PAL["gold"][5])
    c.apply_sel_out()
    return c


def make_acc_mist_cloak():
    c = PixelCanvas()
    # Sculpted hooded ranger's cloak with wide draped shoulders & silver clasp chain
    c.poly([(11, 4), (21, 4), (23, 12), (9, 12)], PAL["teal"][3], "teal")
    c.poly([(5, 14), (10, 10), (22, 10), (27, 14), (28, 26), (22, 27), (16, 24), (10, 27), (4, 26)], PAL["teal"][3], "teal")
    c.shade_material("teal", spec_thresh=0.60)
    # Deep shadowed cowl interior
    c.poly([(12, 6), (20, 6), (19, 11), (13, 11)], PAL["teal"][0])
    # Draped mantle folds & silver trim hem
    c.line(11, 16, 9, 26, PAL["teal"][1])
    c.line(21, 16, 23, 26, PAL["teal"][1])
    c.line(16, 15, 16, 23, PAL["teal"][2])
    # Ornate silver twin clasp & chain
    c.circle(12, 13, 1.5, PAL["steel"][4])
    c.circle(20, 13, 1.5, PAL["steel"][4])
    c.bezier((13, 13), (16, 16), (19, 13), PAL["steel"][5], radius=0.55)
    c.apply_sel_out()
    return c


def make_acc_celestial_compass():
    c = PixelCanvas()
    # Astral armillary astrolabe with concentric gold rings & glowing cyan/ruby star core
    for y in range(4, 28):
        for x in range(4, 28):
            d = math.hypot(x - 15.5, y - 15.5)
            if 9.2 <= d <= 11.4:
                c.px(x, y, PAL["gold"][3], "gold")
    c.circle(15.5, 15.5, 7.5, PAL["sapphire"][2], "sapphire")
    c.shade_material("gold", spec_thresh=0.58)
    c.shade_material("sapphire", spec_thresh=0.66)
    # 4-point star compass rose
    c.poly([(15.5, 6), (18, 13), (25, 15.5), (18, 18), (15.5, 25), (13, 18), (6, 15.5), (13, 13)], PAL["frost"][4])
    c.circle(15.5, 15.5, 2.2, PAL["ruby"][4])
    c.px(15, 15, PAL["ruby"][5])
    c.apply_sel_out()
    c.add_glow(15.5, 15.5, 12, (110, 215, 255), 55)
    return c


def make_acc_aegis_shroud():
    c = PixelCanvas()
    # Radiant sapphire ward-medallion with winged gold frame
    c.poly([(5, 11), (10, 8), (11, 17), (7, 18)], PAL["gold"][4], "gold")  # left wing
    c.poly([(27, 11), (22, 8), (21, 17), (25, 18)], PAL["gold"][4], "gold")  # right wing
    c.poly([(10, 7), (22, 7), (22, 18), (16, 26), (10, 18)], PAL["gold"][3], "gold")
    c.poly([(12, 9), (20, 9), (20, 17), (16, 23), (12, 17)], PAL["frost"][3], "frost")
    c.shade_material("gold", spec_thresh=0.60)
    c.shade_material("frost", spec_thresh=0.56)
    c.circle(16, 14, 2.0, PAL["frost"][5])
    c.apply_sel_out()
    c.add_glow(16, 15, 10, (100, 225, 255), 60)
    return c


def make_acc_archivist_talisman():
    c = PixelCanvas()
    # Delicate gold chain at top
    c.bezier((10, 5), (16, 11), (22, 5), PAL["gold"][4], radius=0.6)
    # Ornate hexagonal gold relic pendant with radiant amethyst/astral crystal
    c.poly([(16, 8), (24, 13), (24, 21), (16, 27), (8, 21), (8, 13)], PAL["gold"][3], "gold")
    c.poly([(16, 11), (21, 14), (21, 20), (16, 24), (11, 20), (11, 14)], PAL["astral"][3], "astral")
    c.shade_material("gold", spec_thresh=0.60)
    c.shade_material("astral", spec_thresh=0.56)
    c.circle(16, 17, 2.0, PAL["frost"][5])
    c.apply_sel_out()
    c.add_glow(16, 17, 10, (195, 120, 255), 65)
    return c


def make_acc_hermes_boots():
    c = PixelCanvas()
    # Winged leather adventurer's boot with brass cuff & gleaming white-gold wings
    c.poly([(11, 8), (19, 8), (19, 19), (26, 21), (26, 26), (9, 26), (9, 18), (11, 15)], PAL["leather"][3], "leather")
    c.rect(11, 8, 19, 10, PAL["gold"][3], "gold")
    c.rect(9, 24, 26, 26, PAL["darkwood"][1])  # sturdy sole
    c.shade_material("leather", spec_thresh=0.66)
    c.shade_material("gold", spec_thresh=0.60)
    # Feathered ankle wing sweeping back-left
    c.poly([(11, 15), (4, 9), (6, 13), (3, 15), (7, 17), (5, 20), (12, 19)], PAL["cloth"][5], "cloth")
    c.shade_material("cloth", spec_thresh=0.62)
    c.px(17, 15, PAL["gold"][5])  # buckle
    c.apply_sel_out()
    return c


def make_acc_magnet_band():
    c = PixelCanvas()
    # Heavy horseshoe lodestone magnet with red body, steel poles & cyan magnetic arcs
    for y in range(10, 27):
        for x in range(6, 27):
            d = math.hypot((x - 16) / 8.5, (y - 16) / 9.0)
            if 0.56 <= d <= 1.04 and y >= 15:
                c.px(x, y, PAL["ruby"][3], "ruby")
    # Vertical arms
    c.rect(7, 10, 11, 16, PAL["ruby"][3], "ruby")
    c.rect(21, 10, 25, 16, PAL["ruby"][3], "ruby")
    # Steel magnetic pole tips
    c.rect(7, 7, 11, 11, PAL["steel"][4], "steel")
    c.rect(21, 7, 25, 11, PAL["steel"][4], "steel")
    c.shade_material("ruby", spec_thresh=0.62)
    c.shade_material("steel", spec_thresh=0.58)
    # Crackling cyan magnetic field arcs between poles
    c.bezier((12, 8), (16, 4), (20, 8), PAL["frost"][5], radius=0.55)
    c.px(16, 8, PAL["frost"][4])
    c.apply_sel_out()
    c.add_glow(16, 7, 7, (110, 230, 255), 55)
    return c


GEAR_GENERATORS = {
    # Tools (10)
    "tool_wood_pick.png": make_tool_wood_pick,
    "tool_copper_pick.png": make_tool_copper_pick,
    "tool_iron_pick.png": make_tool_iron_pick,
    "tool_frost_pick.png": make_tool_frost_pick,
    "tool_ember_pick.png": make_tool_ember_pick,
    "tool_wood_axe.png": make_tool_wood_axe,
    "tool_iron_axe.png": make_tool_iron_axe,
    "tool_hoe.png": make_tool_hoe,
    "tool_watering_can.png": make_tool_watering_can,
    "tool_fishing_rod.png": make_tool_fishing_rod,
    # Weapons (9)
    "wpn_copper_blade.png": make_wpn_copper_blade,
    "wpn_iron_halberd.png": make_wpn_iron_halberd,
    "wpn_ember_hammer.png": make_wpn_ember_hammer,
    "wpn_hunter_bow.png": make_wpn_hunter_bow,
    "wpn_frost_crossbow.png": make_wpn_frost_crossbow,
    "wpn_astral_staff.png": make_wpn_astral_staff,
    "wpn_wisp_tome.png": make_wpn_wisp_tome,
    "wpn_eclipse_blade.png": make_wpn_eclipse_blade,
    "wpn_chakram_blade.png": make_wpn_chakram_blade,
    # Off-hands (4)
    "off_dash_feather.png": make_off_dash_feather,
    "off_aegis_shield.png": make_off_aegis_shield,
    "off_flare_lantern.png": make_off_flare_lantern,
    "off_grappling_hook.png": make_off_grappling_hook,
    # Armor (10)
    "arm_copper_helm.png": make_arm_copper_helm,
    "arm_iron_helm.png": make_arm_iron_helm,
    "arm_frost_tiara.png": make_arm_frost_tiara,
    "arm_basalt_helm.png": make_arm_basalt_helm,
    "arm_astral_crown.png": make_arm_astral_crown,
    "arm_copper_mail.png": make_arm_copper_mail,
    "arm_iron_mail.png": make_arm_iron_mail,
    "arm_frost_robe.png": make_arm_frost_robe,
    "arm_ember_plate.png": make_arm_ember_plate,
    "arm_keeper_mantle.png": make_arm_keeper_mantle,
    # Accessories (8)
    "acc_sunforged_signet.png": make_acc_sunforged_signet,
    "acc_chrono_compass.png": make_acc_chrono_compass,
    "acc_mist_cloak.png": make_acc_mist_cloak,
    "acc_celestial_compass.png": make_acc_celestial_compass,
    "acc_aegis_shroud.png": make_acc_aegis_shroud,
    "acc_archivist_talisman.png": make_acc_archivist_talisman,
    "acc_hermes_boots.png": make_acc_hermes_boots,
    "acc_magnet_band.png": make_acc_magnet_band,
}

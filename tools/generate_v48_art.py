#!/usr/bin/env python3
"""Generate painterly dark-fantasy v4.8.0 assets for GNOL Legacy (Archive Core, Challenge Shrine, 4 Relics, 4 Meals)."""
from pathlib import Path
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
SPR_DIR = ROOT / "assets" / "v4_sprites"
ITM_DIR = ROOT / "assets" / "v4_items"
OUTLINE = (26, 20, 32, 255)


def _save(img: Image.Image, path: Path) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    img.save(path)


def build_archive_core() -> None:
    img = Image.new("RGBA", (48, 48), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    # Stone stepped plinth
    d.ellipse([6, 33, 42, 46], fill=(42, 36, 34, 255), outline=OUTLINE)
    d.ellipse([9, 30, 39, 42], fill=(74, 65, 58, 255), outline=OUTLINE)
    d.rectangle([13, 18, 35, 36], fill=(92, 82, 73, 255), outline=OUTLINE)
    d.rectangle([15, 20, 33, 34], fill=(68, 60, 54, 255))
    # Brass arch & floating crystal spire
    d.arc([10, 6, 38, 32], 180, 360, fill=(198, 156, 78, 255), width=3)
    d.polygon([(24, 4), (31, 16), (24, 27), (17, 16)], fill=(128, 212, 232, 255), outline=OUTLINE)
    d.polygon([(24, 6), (28, 15), (24, 22), (20, 15)], fill=(208, 246, 255, 255))
    # 5 dark empty socket bezels around base arch
    sockets = [(13, 24), (17, 15), (24, 12), (31, 15), (35, 24)]
    for sx, sy in sockets:
        d.ellipse([sx - 2, sy - 2, sx + 2, sy + 2], fill=(38, 30, 28, 255), outline=(176, 138, 72, 255))
    # Brass corner rivets
    for rx, ry in [(15, 32), (33, 32), (24, 34)]:
        d.rectangle([rx - 1, ry - 1, rx + 1, ry + 1], fill=(214, 174, 92, 255))
    _save(img, SPR_DIR / "v4_archive_core.png")


def build_challenge_shrine() -> None:
    img = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.ellipse([4, 22, 28, 30], fill=(48, 38, 42, 255), outline=OUTLINE)
    d.polygon([(16, 3), (24, 13), (22, 25), (10, 25), (8, 13)], fill=(86, 70, 78, 255), outline=OUTLINE)
    d.polygon([(16, 6), (21, 13), (19, 22), (13, 22), (11, 13)], fill=(62, 48, 56, 255))
    # Glowing crimson-gold rune sigil
    d.line([(16, 9), (16, 20)], fill=(246, 118, 78, 255), width=2)
    d.line([(13, 13), (19, 13)], fill=(255, 198, 102, 255), width=2)
    d.rectangle([15, 12, 17, 14], fill=(255, 240, 196, 255))
    _save(img, SPR_DIR / "v4_challenge_shrine.png")


def _icon() -> tuple[Image.Image, ImageDraw.ImageDraw]:
    im = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    return im, ImageDraw.Draw(im)


def build_v48_icons() -> None:
    # 1. acc_hermes_boots — Winged leather/brass boots
    im, d = _icon()
    d.rectangle([4, 5, 9, 12], fill=(138, 86, 48, 255), outline=OUTLINE)
    d.rectangle([4, 11, 13, 14], fill=(108, 64, 34, 255), outline=OUTLINE)
    d.rectangle([5, 6, 8, 7], fill=(218, 178, 86, 255))
    d.polygon([(9, 5), (14, 2), (13, 7), (9, 8)], fill=(238, 244, 255, 255), outline=OUTLINE)
    _save(im, ITM_DIR / "acc_hermes_boots.png")

    # 2. acc_magnet_band — U-shaped lodestone brass ring with cyan sparks
    im, d = _icon()
    d.arc([3, 4, 13, 14], 0, 180, fill=(192, 68, 62, 255), width=3)
    d.rectangle([3, 5, 5, 9], fill=(196, 204, 214, 255), outline=OUTLINE)
    d.rectangle([11, 5, 13, 9], fill=(196, 204, 214, 255), outline=OUTLINE)
    d.point([(7, 3), (9, 3), (8, 5)], fill=(120, 232, 255, 255))
    _save(im, ITM_DIR / "acc_magnet_band.png")

    # 3. wpn_chakram_blade — Sun-Brass gleaming ring blade
    im, d = _icon()
    d.ellipse([2, 2, 14, 14], fill=(222, 174, 68, 255), outline=OUTLINE)
    d.ellipse([5, 5, 11, 11], fill=(0, 0, 0, 0), outline=OUTLINE)
    d.point([(4, 4), (12, 4), (4, 12), (12, 12)], fill=(255, 246, 204, 255))
    _save(im, ITM_DIR / "wpn_chakram_blade.png")

    # 4. off_grappling_hook — Three-pronged brass grapple + chain
    im, d = _icon()
    d.line([(3, 13), (10, 6)], fill=(156, 124, 82, 255), width=2)
    d.line([(10, 6), (13, 3)], fill=(214, 224, 234, 255), width=2)
    d.line([(10, 6), (6, 4)], fill=(196, 208, 220, 255), width=2)
    d.line([(10, 6), (12, 10)], fill=(196, 208, 220, 255), width=2)
    d.rectangle([2, 12, 4, 14], fill=(212, 168, 76, 255), outline=OUTLINE)
    _save(im, ITM_DIR / "off_grappling_hook.png")

    # 5-8. 4 Core Keeper-style Buff Meals (wooden bowl + distinct broth/garnish)
    meals = [
        ("meal_delvers_stew.png", (236, 174, 64, 255), (122, 212, 92, 255)),
        ("meal_vanguard_feast.png", (214, 68, 52, 255), (255, 198, 92, 255)),
        ("meal_starlit_broth.png", (112, 142, 244, 255), (206, 236, 255, 255)),
        ("meal_zephyr_skewer.png", (98, 210, 178, 255), (248, 236, 176, 255)),
    ]
    for fn, broth, garnish in meals:
        im, d = _icon()
        d.pieslice([2, 6, 14, 15], 0, 180, fill=(116, 74, 44, 255), outline=OUTLINE)
        d.ellipse([2, 5, 14, 10], fill=broth, outline=OUTLINE)
        d.rectangle([5, 6, 7, 8], fill=garnish)
        d.rectangle([9, 7, 11, 8], fill=garnish)
        d.point([(6, 3), (10, 2), (8, 4)], fill=(240, 244, 248, 190))
        _save(im, ITM_DIR / fn)


if __name__ == "__main__":
    build_archive_core()
    build_challenge_shrine()
    build_v48_icons()
    print("Generated v4.8.0 sprites (2) and item icons (8) successfully.")

#!/usr/bin/env python3
"""GNOL Legacy — Sprite Contract, Alpha, Pivot, Dye-Shader & Tile Wrap Auditor (P4-T1).

Pure Python 3 standard library only (struct, zlib, json, re, pathlib, sys).
Decodes every PNG under ``assets/sprites/`` (IHDR + full IDAT filter 0..4)
and verifies all 6 runtime/shader/art contracts with zero GDScript changes.

Usage:
    python3 tools/audit_sprite_contract.py
"""
from __future__ import annotations

import json
import math
import re
import struct
import sys
import zlib
from pathlib import Path
from typing import Dict, Iterable, List, Optional, Sequence, Set, Tuple

REPO_ROOT: Path = Path(__file__).resolve().parent.parent
SPRITES_ROOT: Path = REPO_ROOT / "assets" / "sprites"
PNG_SIGNATURE: bytes = b"\x89PNG\r\n\x1a\n"

# --------------------------------------------------------------------------- #
# PNG Decoder (8-bit RGBA, non-interlaced, filter types 0..4)
# --------------------------------------------------------------------------- #
def _paeth(a: int, b: int, c: int) -> int:
    p: int = a + b - c
    pa: int = abs(p - a)
    pb: int = abs(p - b)
    pc: int = abs(p - c)
    if pa <= pb and pa <= pc:
        return a
    if pb <= pc:
        return b
    return c


def decode_png_rgba(path: Path) -> Tuple[int, int, bytearray]:
    """Decode an 8-bit RGBA PNG into (width, height, flat_rgba_bytearray)."""
    data: bytes = path.read_bytes()
    if len(data) < 33 or data[:8] != PNG_SIGNATURE:
        raise ValueError(f"{path}: invalid PNG signature")

    pos: int = 8
    width: int = 0
    height: int = 0
    saw_ihdr: bool = False
    saw_iend: bool = False
    idat_chunks: List[bytes] = []

    while pos + 8 <= len(data):
        length: int = struct.unpack(">I", data[pos : pos + 4])[0]
        ctype: bytes = data[pos + 4 : pos + 8]
        chunk_end: int = pos + 8 + length
        if chunk_end + 4 > len(data):
            raise ValueError(f"{path}: truncated PNG chunk {ctype!r}")
        cdata: bytes = data[pos + 8 : chunk_end]
        expected_crc: int = struct.unpack(">I", data[chunk_end : chunk_end + 4])[0]
        actual_crc: int = zlib.crc32(ctype + cdata) & 0xFFFFFFFF
        if expected_crc != actual_crc:
            raise ValueError(f"{path}: CRC mismatch in {ctype!r}")
        pos = chunk_end + 4

        if ctype == b"IHDR":
            if saw_ihdr or len(cdata) != 13:
                raise ValueError(f"{path}: malformed IHDR")
            width, height, bit_depth, color_type, compression, filt, interlace = struct.unpack(">IIBBBBB", cdata)
            if bit_depth != 8:
                raise ValueError(f"{path}: expected bit_depth=8, got {bit_depth}")
            if color_type != 6:
                raise ValueError(f"{path}: expected color_type=6 (RGBA), got {color_type}")
            if compression != 0 or filt != 0 or interlace != 0:
                raise ValueError(f"{path}: unsupported compression/filter/interlace ({compression},{filt},{interlace})")
            saw_ihdr = True
        elif ctype == b"IDAT":
            if not saw_ihdr:
                raise ValueError(f"{path}: IDAT before IHDR")
            idat_chunks.append(cdata)
        elif ctype == b"IEND":
            saw_iend = True
            break

    if not saw_ihdr or not saw_iend or not idat_chunks:
        raise ValueError(f"{path}: missing IHDR/IDAT/IEND")

    raw: bytes = zlib.decompress(b"".join(idat_chunks))
    bpp: int = 4
    stride: int = width * bpp
    expected_len: int = (stride + 1) * height
    if len(raw) != expected_len:
        raise ValueError(f"{path}: decompressed length {len(raw)} != {expected_len}")

    pixels = bytearray(width * height * bpp)
    for y in range(height):
        src_off: int = y * (stride + 1)
        ftype: int = raw[src_off]
        if ftype > 4:
            raise ValueError(f"{path}: unsupported PNG filter type {ftype} at row {y}")
        dst_off: int = y * stride
        prev_off: int = (y - 1) * stride
        for i in range(stride):
            x_byte: int = raw[src_off + 1 + i]
            a: int = pixels[dst_off + i - bpp] if i >= bpp else 0
            b: int = pixels[prev_off + i] if y > 0 else 0
            c: int = pixels[prev_off + i - bpp] if (y > 0 and i >= bpp) else 0
            if ftype == 0:
                recon = x_byte
            elif ftype == 1:
                recon = (x_byte + a) & 0xFF
            elif ftype == 2:
                recon = (x_byte + b) & 0xFF
            elif ftype == 3:
                recon = (x_byte + ((a + b) >> 1)) & 0xFF
            else:
                recon = (x_byte + _paeth(a, b, c)) & 0xFF
            pixels[dst_off + i] = recon

    return width, height, pixels


def _rgba_at(buf: bytearray, w: int, x: int, y: int) -> Tuple[int, int, int, int]:
    i: int = (y * w + x) * 4
    return (buf[i], buf[i + 1], buf[i + 2], buf[i + 3])


def _extract_cell(buf: bytearray, sheet_w: int, col: int, row: int, cw: int, ch: int) -> bytearray:
    out = bytearray(cw * ch * 4)
    ox: int = col * cw
    oy: int = row * ch
    for y in range(ch):
        src: int = ((oy + y) * sheet_w + ox) * 4
        dst: int = y * cw * 4
        out[dst : dst + cw * 4] = buf[src : src + cw * 4]
    return out


# --------------------------------------------------------------------------- #
# Exact paper_doll_dye.gdshader Math (GLSL linear-space parity)
# --------------------------------------------------------------------------- #
def srgb_to_linear(c: float) -> float:
    if c <= 0.04045:
        return c / 12.92
    return ((c + 0.055) / 1.055) ** 2.4


def hex_to_linear_rgb(hex_str: str) -> Tuple[float, float, float]:
    s: str = hex_str.lstrip("#")
    r: int = int(s[0:2], 16)
    g: int = int(s[2:4], 16)
    b: int = int(s[4:6], 16)
    return (srgb_to_linear(r / 255.0), srgb_to_linear(g / 255.0), srgb_to_linear(b / 255.0))


def classify_shader_pixel(r8: int, g8: int, b8: int) -> Tuple[bool, str, float]:
    """Mirror ``assets/shaders/paper_doll_dye.gdshader`` lines 33-57."""
    r: float = srgb_to_linear(r8 / 255.0)
    g: float = srgb_to_linear(g8 / 255.0)
    b: float = srgb_to_linear(b8 / 255.0)
    max_c: float = max(r, g, b)
    min_c: float = min(r, g, b)
    second_c: float = (r + g + b) - max_c - min_c
    ratio: float = (second_c / max_c) if max_c > 1e-9 else 1.0
    if max_c > 0.04 and second_c < max_c * 0.30:
        if g >= r and g >= b:
            return True, "G", ratio
        if b >= r and b >= g:
            return True, "B", ratio
        return True, "R", ratio
    return False, "N", ratio


def simulate_shader_rgb(
    r8: int,
    g8: int,
    b8: int,
    enable_dye: bool,
    dye_primary: Tuple[float, float, float],
    dye_secondary: Tuple[float, float, float],
    dye_accent: Tuple[float, float, float],
) -> Tuple[float, float, float]:
    lin_in = (srgb_to_linear(r8 / 255.0), srgb_to_linear(g8 / 255.0), srgb_to_linear(b8 / 255.0))
    if not enable_dye:
        return lin_in
    is_dyed, zone, _ = classify_shader_pixel(r8, g8, b8)
    if not is_dyed:
        return lin_in
    max_c: float = max(lin_in)
    perceptual_val: float = max_c ** 0.454545
    shade: float = max(0.32, min(1.35, perceptual_val / 0.7843137))
    linear_shade: float = shade * shade
    target = dye_primary if zone == "R" else (dye_secondary if zone == "G" else dye_accent)
    return (
        max(0.0, min(1.0, target[0] * linear_shade)),
        max(0.0, min(1.0, target[1] * linear_shade)),
        max(0.0, min(1.0, target[2] * linear_shade)),
    )


# --------------------------------------------------------------------------- #
# Helpers
# --------------------------------------------------------------------------- #
def _res_to_path(res_path: str) -> Path:
    rel: str = res_path[6:] if res_path.startswith("res://") else res_path
    return REPO_ROOT / rel


def _extract_gd_tile_paths(gd_path: Path) -> List[str]:
    text: str = gd_path.read_text(encoding="utf-8")
    m = re.search(r"const\s+TILE_TEXTURE_PATHS\s*:\s*Dictionary\s*=\s*\{(.*?)\}", text, re.DOTALL)
    if not m:
        return []
    return re.findall(r'"(res://assets/sprites/[^"]+\.png)"', m.group(1))


# --------------------------------------------------------------------------- #
# Checks 1..6
# --------------------------------------------------------------------------- #
def run_audit() -> Tuple[List[str], Dict[str, int]]:
    errors: List[str] = []
    stats: Dict[str, int] = {"pngs": 0, "palettes": 0}

    sample_cos = json.loads((REPO_ROOT / "data" / "cosmetics" / "sample_cosmetics.json").read_text(encoding="utf-8"))
    catalog_cos = json.loads((REPO_ROOT / "data" / "cosmetics" / "cosmetics_catalog.json").read_text(encoding="utf-8"))
    dye_doc = json.loads((REPO_ROOT / "data" / "cosmetics" / "dye_palettes.json").read_text(encoding="utf-8"))
    furn_doc = json.loads((REPO_ROOT / "data" / "hideout" / "furniture_catalog.json").read_text(encoding="utf-8"))
    tiles_doc = json.loads((REPO_ROOT / "data" / "tiles" / "tactical_tiles.json").read_text(encoding="utf-8"))

    # --- Check 1: Manifest & Disk Parity ---
    referenced_paths: Set[Path] = set()
    dye_expectations: Dict[Path, bool] = {}

    for entry in sample_cos.get("cosmetics", []):
        sp = str(entry.get("sprite_path", ""))
        p = _res_to_path(sp)
        referenced_paths.add(p)
        if not p.is_file():
            errors.append(f"[Check 1] sample_cosmetics missing on disk: {sp}")
        # EnemyActor dyes placeholders/spr_body_base.png even though sample_cosmetics lists supports_dye=false
        if p.name == "spr_body_base.png" and p.parent.name == "placeholders":
            dye_expectations[p] = True
        else:
            dye_expectations[p] = bool(entry.get("supports_dye", False))

    for entry in catalog_cos.get("cosmetics", []):
        sp = str(entry.get("sprite_path", ""))
        p = _res_to_path(sp)
        referenced_paths.add(p)
        if not p.is_file():
            errors.append(f"[Check 1] cosmetics_catalog missing on disk: {sp}")
        slot = str(entry.get("slot", ""))
        if slot != "title_frame":
            dye_expectations[p] = bool(entry.get("supports_dye", False))

    furn_by_path: Dict[Path, dict] = {}
    for entry in furn_doc.get("furniture", []):
        sp = str(entry.get("sprite_path", ""))
        p = _res_to_path(sp)
        referenced_paths.add(p)
        furn_by_path[p] = entry
        if not p.is_file():
            errors.append(f"[Check 1] furniture_catalog missing on disk: {sp}")

    for entry in tiles_doc.get("tiles", []):
        sp = str(entry.get("texture_path", ""))
        p = _res_to_path(sp)
        referenced_paths.add(p)
        if not p.is_file():
            errors.append(f"[Check 1] tactical_tiles missing on disk: {sp}")

    for gd_rel in ("scripts/hd2d/arena_wave_builder.gd", "scripts/world/chunk_streamer_3d.gd"):
        gd_p = REPO_ROOT / gd_rel
        if not gd_p.is_file():
            continue
        extracted = _extract_gd_tile_paths(gd_p)
        if not extracted:
            errors.append(f"[Check 1] Could not parse TILE_TEXTURE_PATHS in {gd_rel}")
        for sp in extracted:
            p = _res_to_path(sp)
            referenced_paths.add(p)
            if not p.is_file():
                errors.append(f"[Check 1] {gd_rel} missing tile on disk: {sp}")

    manifest_path = REPO_ROOT / "docs" / "asset-manifest-enemies-bosses.json"
    manifest_prop_paths: Set[Path] = set()
    if manifest_path.is_file():
        manifest_doc = json.loads(manifest_path.read_text(encoding="utf-8"))
        for entry in manifest_doc.get("assets", []):
            rel_sp = str(entry.get("path", entry.get("file", "")))
            if not rel_sp.endswith(".png"):
                continue
            p = REPO_ROOT / rel_sp
            if SPRITES_ROOT in p.parents:
                referenced_paths.add(p)
                if p.parent.name == "props":
                    manifest_prop_paths.add(p)
            if not p.is_file():
                errors.append(f"[Check 1] asset-manifest-enemies-bosses missing on disk: {rel_sp}")

    disk_pngs: List[Path] = sorted(SPRITES_ROOT.rglob("*.png"))
    stats["pngs"] = len(disk_pngs)
    disk_set: Set[Path] = set(disk_pngs)
    orphans: List[Path] = sorted(disk_set - referenced_paths)
    for orph in orphans:
        errors.append(f"[Check 1] Orphaned PNG under assets/sprites/: {orph.relative_to(REPO_ROOT)}")

    for p in disk_pngs:
        imp = Path(str(p) + ".import")
        if not imp.is_file():
            errors.append(f"[Check 1] Missing .import file: {imp.relative_to(REPO_ROOT)}")
        else:
            imp_txt = imp.read_text(encoding="utf-8")
            if "compress/mode=0" not in imp_txt:
                errors.append(f"[Check 1] {imp.relative_to(REPO_ROOT)}: expected lossless compress/mode=0")

    # --- Decode all PNGs & Check 2 (Dimensions) + Check 3 (Binary Alpha) ---
    decoded: Dict[Path, Tuple[int, int, bytearray]] = {}
    counts_by_group: Dict[str, int] = {
        "placeholder_spr": 0,
        "placeholder_tile": 0,
        "sheets": 0,
        "pets": 0,
        "frames": 0,
        "props": 0,
        "enemies": 0,
        "bosses": 0,
    }

    for p in disk_pngs:
        rel = p.relative_to(REPO_ROOT).as_posix()
        try:
            w, h, buf = decode_png_rgba(p)
        except ValueError as exc:
            errors.append(f"[Check 2] PNG decode failed for {rel}: {exc}")
            continue
        decoded[p] = (w, h, buf)

        parent_name = p.parent.name
        if parent_name == "placeholders" and p.name.startswith("spr_"):
            counts_by_group["placeholder_spr"] += 1
            if (w, h) != (64, 64):
                errors.append(f"[Check 2] {rel}: expected (64, 64), got {(w, h)}")
        elif parent_name == "placeholders" and p.name.startswith("tile_"):
            counts_by_group["placeholder_tile"] += 1
            if (w, h) != (32, 32):
                errors.append(f"[Check 2] {rel}: expected (32, 32), got {(w, h)}")
        elif parent_name == "sheets":
            counts_by_group["sheets"] += 1
            if (w, h) != (256, 256):
                errors.append(f"[Check 2] {rel}: expected (256, 256), got {(w, h)}")
        elif parent_name == "pets":
            counts_by_group["pets"] += 1
            if (w, h) != (128, 128):
                errors.append(f"[Check 2] {rel}: expected (128, 128), got {(w, h)}")
        elif parent_name == "frames":
            counts_by_group["frames"] += 1
            if (w, h) != (32, 32):
                errors.append(f"[Check 2] {rel}: expected (32, 32), got {(w, h)}")
        elif parent_name == "props":
            counts_by_group["props"] += 1
            if (w, h) != (64, 64):
                errors.append(f"[Check 2] {rel}: expected (64, 64), got {(w, h)}")
        elif parent_name == "enemies":
            counts_by_group["enemies"] += 1
            if (w, h) != (64, 64):
                errors.append(f"[Check 2] {rel}: expected (64, 64), got {(w, h)}")
        elif parent_name == "npcs":
            if (w, h) != (64, 64):
                errors.append(f"[Check 2] {rel}: expected (64, 64), got {(w, h)}")
            counts_by_group["npcs"] = counts_by_group.get("npcs", 0) + 1
        elif parent_name == "icons":
            if (w, h) != (32, 32):
                errors.append(f"[Check 2] {rel}: expected (32, 32), got {(w, h)}")
            counts_by_group["icons"] = counts_by_group.get("icons", 0) + 1
        elif parent_name == "environment":
            if (w, h) != (64, 64):
                errors.append(f"[Check 2] {rel}: expected (64, 64), got {(w, h)}")
            counts_by_group["environment"] = counts_by_group.get("environment", 0) + 1
        elif parent_name == "bosses":
            counts_by_group["bosses"] += 1
            if (w, h) != (128, 128):
                errors.append(f"[Check 2] {rel}: expected (128, 128), got {(w, h)}")
        else:
            errors.append(f"[Check 2] Unexpected sprite path location: {rel}")

        # Check 3: Binary alpha
        fringe_count: int = 0
        opaque_count: int = 0
        for i in range(3, len(buf), 4):
            a = buf[i]
            if a == 255:
                opaque_count += 1
            elif a != 0:
                fringe_count += 1
        if fringe_count > 0:
            errors.append(f"[Check 3] {rel}: found {fringe_count} semi-transparent fringe pixels (1<=a<=254)")
        if parent_name == "placeholders" and p.name.startswith("tile_"):
            if opaque_count != w * h:
                errors.append(f"[Check 3] {rel}: tile must be 100% opaque, got {opaque_count}/{w*h}")

    min_expected = {
        "placeholder_spr": 6,
        "placeholder_tile": 9,
        "sheets": 36,
        "pets": 5,
        "frames": 5,
        "props": 32,
    }
    for key, minimum in min_expected.items():
        if counts_by_group[key] < minimum:
            errors.append(f"[Check 2] Group {key}: expected >= {minimum}, got {counts_by_group[key]}")

    # --- Check 4: Role-Scoped Bottom-Center Pivot, Grounding & Frame Distinctness ---
    for p, (w, h, buf) in sorted(decoded.items()):
        rel = p.relative_to(REPO_ROOT).as_posix()
        parent_name = p.parent.name

        if p.name == "spr_body_base.png" and parent_name == "placeholders":
            if _rgba_at(buf, w, 31, 63)[3] == 0 or _rgba_at(buf, w, 32, 63)[3] == 0:
                errors.append(f"[Check 4] {rel}: missing foot pivot opaque pixels at y=63, x in (31,32)")

        elif parent_name == "sheets":
            is_body = p.name.startswith("spr_body_")
            for row in range(4):
                row_cells: List[bytes] = []
                for col in range(4):
                    cell = _extract_cell(buf, w, col, row, 64, 64)
                    row_cells.append(bytes(cell))
                    opaque_px = sum(1 for i in range(3, len(cell), 4) if cell[i] == 255)
                    if is_body:
                        if _rgba_at(cell, 64, 31, 63)[3] == 0 or _rgba_at(cell, 64, 32, 63)[3] == 0:
                            errors.append(f"[Check 4] {rel} cell ({row},{col}): missing body sole pivot at y=63, x=31..32")
                    else:
                        if opaque_px < 8:
                            errors.append(f"[Check 4] {rel} cell ({row},{col}): expected >= 8 opaque pixels, got {opaque_px}")
                if len(set(row_cells)) != 4:
                    errors.append(f"[Check 4] {rel} row {row}: duplicate animation frames among cols 0..3")

        elif parent_name == "pets":
            for row in range(4):
                row_cells = []
                for col in range(4):
                    cell = _extract_cell(buf, w, col, row, 32, 32)
                    row_cells.append(bytes(cell))
                    if _rgba_at(cell, 32, 15, 31)[3] == 0 or _rgba_at(cell, 32, 16, 31)[3] == 0:
                        errors.append(f"[Check 4] {rel} cell ({row},{col}): missing pet base pivot at y=31, x=15..16")
                if len(set(row_cells)) != 4:
                    errors.append(f"[Check 4] {rel} row {row}: duplicate pet animation frames among cols 0..3")

        elif parent_name == "props":
            meta = furn_by_path.get(p)
            if not meta:
                if p in manifest_prop_paths:
                    continue
                errors.append(f"[Check 4] {rel}: missing metadata in furniture_catalog.json")
                continue
            layer = str(meta.get("layer", ""))
            blocks = bool(meta.get("blocks_movement", False))
            row_counts: List[int] = []
            sum_x: int = 0
            total_op: int = 0
            for y in range(h):
                rc = 0
                for x in range(w):
                    if _rgba_at(buf, w, x, y)[3] == 255:
                        rc += 1
                        sum_x += x
                        total_op += 1
                row_counts.append(rc)

            if total_op < 32:
                errors.append(f"[Check 4] {rel}: prop has too few opaque pixels ({total_op})")
                continue

            com_x: float = sum_x / float(total_op)
            if layer in ("SOLID_FURNITURE", "WARM_LIGHT") and blocks:
                if _rgba_at(buf, w, 31, 63)[3] == 0 or _rgba_at(buf, w, 32, 63)[3] == 0:
                    errors.append(f"[Check 4] {rel} ({layer}): floor-standing prop missing ground contact at y=63, x=31..32")
                non_empty_rows = [y for y, cnt in enumerate(row_counts) if cnt > 0]
                min_y, max_y = non_empty_rows[0], non_empty_rows[-1]
                for y in range(min_y, max_y + 1):
                    if row_counts[y] == 0:
                        errors.append(f"[Check 4] {rel} ({layer}): vertical disconnection gap at row y={y}")
                        break
            else:
                if not (20.0 <= com_x <= 44.0):
                    errors.append(f"[Check 4] {rel} ({layer}): horizontal COM {com_x:.1f} out of centered range [20, 44]")
                if layer == "WARM_LIGHT" and not blocks and row_counts[63] > 0:
                    errors.append(f"[Check 4] {rel} (wall-mounted WARM_LIGHT): must not draw floating bar at y=63")

    # --- Check 5: Exact Shader RGB Dye-Mask Parity & 20+ Dye Palettes ---
    canonical_neutral_swatches: List[Tuple[str, Tuple[int, int, int]]] = [
        ("OUTLINE", (26, 20, 32)),
        ("OUTLINE_SOFT", (44, 34, 52)),
        ("SKIN_HI", (252, 214, 180)),
        ("SKIN_MID", (240, 190, 150)),
        ("SKIN_SH", (205, 148, 115)),
        ("MOUTH", (150, 95, 85)),
        ("BLUSH", (240, 165, 150)),
        ("WHITE", (250, 250, 246)),
        ("WOOD_HI", (150, 112, 76)),
        ("WOOD_MID", (120, 90, 60)),
        ("WOOD_SH", (88, 64, 44)),
        ("METAL_HI", (196, 198, 208)),
        ("METAL_MID", (150, 152, 164)),
        ("METAL_SH", (104, 106, 120)),
    ]
    for s_name, (sr, sg, sb) in canonical_neutral_swatches:
        is_dyed, zone, ratio = classify_shader_pixel(sr, sg, sb)
        if is_dyed:
            errors.append(f"[Check 5] Canonical neutral swatch {s_name} {(sr,sg,sb)} triggered dye ({zone}, ratio={ratio:.3f})")

    for p, supports_dye in sorted(dye_expectations.items()):
        if p not in decoded:
            continue
        w, h, buf = decoded[p]
        rel = p.relative_to(REPO_ROOT).as_posix()
        dyed_zones: Dict[str, int] = {"R": 0, "G": 0, "B": 0}
        bleed_samples: List[Tuple[int, int, int, float]] = []

        for i in range(0, len(buf), 4):
            if buf[i + 3] == 0:
                continue
            r8, g8, b8 = buf[i], buf[i + 1], buf[i + 2]
            is_dyed, zone, ratio = classify_shader_pixel(r8, g8, b8)
            if is_dyed:
                dyed_zones[zone] += 1
                if ratio >= 0.18:
                    bleed_samples.append((r8, g8, b8, ratio))

        total_dyed = sum(dyed_zones.values())
        if supports_dye:
            if total_dyed == 0:
                errors.append(f"[Check 5] {rel}: supports_dye=true but has 0 dyed R/G/B mask pixels")
            if bleed_samples:
                sample = bleed_samples[0]
                errors.append(
                    f"[Check 5] {rel}: {len(bleed_samples)} near-threshold bleed pixel(s), e.g. rgb={sample[:3]} ratio={sample[3]:.3f}"
                )
        else:
            if total_dyed > 0:
                errors.append(f"[Check 5] {rel}: supports_dye=false but has {total_dyed} dyed pixels ({dyed_zones})")

    # Validate 20+ dye palettes & simulate shader across all of them
    palettes = dye_doc.get("dye_palettes", [])
    stats["palettes"] = len(palettes)
    if len(palettes) < 20:
        errors.append(f"[Check 5] dye_palettes.json: expected >= 20 palettes, got {len(palettes)}")
    finish_counts: Dict[str, int] = {"matte": 0, "metallic": 0, "glow": 0, "celestial": 0}
    hex_re = re.compile(r"^#[0-9A-Fa-f]{6}$")
    for pal in palettes:
        pid = str(pal.get("id", "?"))
        fin = str(pal.get("material_finish", "")).lower()
        if fin not in finish_counts:
            errors.append(f"[Check 5] palette {pid}: invalid material_finish {fin!r}")
        else:
            finish_counts[fin] += 1
        for hf in ("primary_hex", "secondary_hex", "accent_hex"):
            hv = str(pal.get(hf, ""))
            if not hex_re.match(hv):
                errors.append(f"[Check 5] palette {pid}.{hf}: invalid hex {hv!r}")
        met = float(pal.get("metallic", -1.0))
        rgh = float(pal.get("roughness", -1.0))
        glw = float(pal.get("glow_strength", -1.0))
        if not (0.0 <= met <= 1.0) or not (0.0 <= rgh <= 1.0) or not (0.0 <= glw <= 4.0):
            errors.append(f"[Check 5] palette {pid}: uniform out of bounds (m={met}, r={rgh}, g={glw})")
        if fin == "celestial" and glw < 0.55:
            errors.append(f"[Check 5] palette {pid}: celestial finish requires glow_strength >= 0.55 (got {glw})")

        if all(hex_re.match(str(pal.get(hf, ""))) for hf in ("primary_hex", "secondary_hex", "accent_hex")):
            dp = hex_to_linear_rgb(pal["primary_hex"])
            ds = hex_to_linear_rgb(pal["secondary_hex"])
            da = hex_to_linear_rgb(pal["accent_hex"])
            # Skin & outline must remain identical under shader
            for sw_name, (sr, sg, sb) in canonical_neutral_swatches[:5]:
                base_lin = (srgb_to_linear(sr / 255.0), srgb_to_linear(sg / 255.0), srgb_to_linear(sb / 255.0))
                out_lin = simulate_shader_rgb(sr, sg, sb, True, dp, ds, da)
                if max(abs(a - b) for a, b in zip(base_lin, out_lin)) > 1e-6:
                    errors.append(f"[Check 5] palette {pid}: altered neutral swatch {sw_name}")
            # R, G, B mask swatches must produce finite in-range output
            for mask_rgb in ((200, 40, 40), (40, 200, 40), (40, 40, 200)):
                out_lin = simulate_shader_rgb(mask_rgb[0], mask_rgb[1], mask_rgb[2], True, dp, ds, da)
                if any(math.isnan(v) or not (0.0 <= v <= 1.0) for v in out_lin):
                    errors.append(f"[Check 5] palette {pid}: invalid shader output {out_lin}")

    for fin, cnt in finish_counts.items():
        if cnt < 5:
            errors.append(f"[Check 5] dye_palettes finish {fin!r}: expected >= 5, got {cnt}")

    # --- Check 6: Seamless Tile Wrap Check ---
    seamless_tiles = (
        "tile_stone_floor.png",
        "tile_moss_grass.png",
        "tile_shallow_water.png",
        "tile_burning_ember.png",
        "tile_oil_slick.png",
        "tile_sheet_ice.png",
        "tile_resonance_rune.png",
    )
    for tname in seamless_tiles:
        tp = SPRITES_ROOT / "placeholders" / tname
        if tp not in decoded:
            errors.append(f"[Check 6] Missing seamless tile: {tname}")
            continue
        w, h, buf = decoded[tp]
        # Compute mean Euclidean RGB distance across wrap edges vs interior neighbors
        wrap_diffs: List[float] = []
        for x in range(w):
            c0 = _rgba_at(buf, w, x, 0)
            c1 = _rgba_at(buf, w, x, h - 1)
            wrap_diffs.append(math.sqrt((c0[0] - c1[0]) ** 2 + (c0[1] - c1[1]) ** 2 + (c0[2] - c1[2]) ** 2))
        for y in range(h):
            c0 = _rgba_at(buf, w, 0, y)
            c1 = _rgba_at(buf, w, w - 1, y)
            wrap_diffs.append(math.sqrt((c0[0] - c1[0]) ** 2 + (c0[1] - c1[1]) ** 2 + (c0[2] - c1[2]) ** 2))

        interior_diffs: List[float] = []
        for y in range(h - 1):
            for x in range(w - 1):
                c0 = _rgba_at(buf, w, x, y)
                cr = _rgba_at(buf, w, x + 1, y)
                cd = _rgba_at(buf, w, x, y + 1)
                interior_diffs.append(math.sqrt((c0[0] - cr[0]) ** 2 + (c0[1] - cr[1]) ** 2 + (c0[2] - cr[2]) ** 2))
                interior_diffs.append(math.sqrt((c0[0] - cd[0]) ** 2 + (c0[1] - cd[1]) ** 2 + (c0[2] - cd[2]) ** 2))

        mean_wrap = sum(wrap_diffs) / float(len(wrap_diffs))
        mean_int = sum(interior_diffs) / float(len(interior_diffs))
        limit = max(28.0, mean_int * 2.1)
        if mean_wrap > limit:
            errors.append(
                f"[Check 6] {tname}: non-seamless wrap edge mean RGB diff {mean_wrap:.1f} > limit {limit:.1f} (interior={mean_int:.1f})"
            )

    return errors, stats


def main() -> int:
    errors, stats = run_audit()
    if errors:
        print("=" * 78, file=sys.stderr)
        print(f"SPRITE CONTRACT AUDIT FAILED ({len(errors)} issue(s), {stats['pngs']} PNGs scanned):", file=sys.stderr)
        print("=" * 78, file=sys.stderr)
        for err in errors:
            print(f"  - {err}", file=sys.stderr)
        return 1

    print(
        f"PASS [P4-T1 Audit] Verified {stats['pngs']} PNGs across 5 dirs + "
        f"{stats['palettes']} dye palettes (0 errors across Checks 1..6)."
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())

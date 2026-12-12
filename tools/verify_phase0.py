#!/usr/bin/env python3
"""
GNOL Legacy — Phase 0 Automated Contract & Integrity Verification Suite
Standard-library Python 3 only (zero third-party pip dependencies).

Checks performed:
  1. Docs Suite: All 9 required files in docs/ exist with substantial byte sizes.
  2. Godot Project & Scene Integrity: project.godot (config_version=5), main_scene,
     all [autoload] res:// scripts, and all [ext_resource] paths & IDs in scenes/**/*.tscn.
  3. i18n & Zero-Mouse Discipline: data/i18n/translations.csv (keys, en) non-empty,
     100% coverage of literal tr(...) / .t(...) keys in scripts/**/*.gd (plus JSON
     name_key/desc_key references), and zero MOUSE_BUTTON_ click dependencies.
  4. PNG Sprite Contract: Binary PNG IHDR check on assets/sprites/placeholders/*.png
     (>= 6 spr_*.png at exact 64x64 px; >= 4 tile_*.png at exact 32x32 px).
  5. Data JSON Schemas: Valid UTF-8 JSON with "schema_version": 1 across items,
     enemies, cosmetics, and hideout (< 4 KB snapshot check).
  6. Cloudflare D1 SQLite In-Memory Test: Executes backend/cloudflare/schema.sql
     in sqlite3 :memory: with PRAGMA foreign_keys = ON and runs relational smoke tests.
"""

from __future__ import annotations

import argparse
import csv
import json
import re
import sqlite3
import struct
import sys
from pathlib import Path
from typing import Dict, List, Set, Tuple

REPO_ROOT = Path(__file__).resolve().parent.parent

REQUIRED_DOCS: List[Tuple[str, int]] = [
    ("DRAFT_PLAN.md", 1500),
    ("MAX_MASTER_PLAN.md", 3000),
    ("01_GDD_CORE.md", 3000),
    ("02_DATA_SCHEMAS.md", 3000),
    ("03_GODOT4_ARCHITECTURE.md", 3000),
    ("04_SPRITE_SHADER_CONTRACT.md", 3000),
    ("05_ASYNC_BACKEND_CICD.md", 3000),
    ("06_IMPLEMENTATION_ROADMAP.md", 3000),
    ("07_VIBECODING_GUARDRAILS.md", 3000),
]

REQUIRED_JSON_SCHEMAS: List[str] = [
    "data/items/sample_items.json",
    "data/enemies/sample_enemies.json",
    "data/cosmetics/sample_cosmetics.json",
    "data/hideout/default_hideout.json",
]

PNG_SIGNATURE = b"\x89PNG\r\n\x1a\n"


def strip_gdscript_comments(source: str) -> str:
    """Remove GDScript '#' comments while preserving '#' characters inside string literals."""
    out_lines: List[str] = []
    for line in source.splitlines():
        in_quote: str | None = None
        escaped = False
        clean_chars: List[str] = []
        for ch in line:
            if escaped:
                clean_chars.append(ch)
                escaped = False
                continue
            if ch == "\\" and in_quote is not None:
                clean_chars.append(ch)
                escaped = True
                continue
            if ch in ('"', "'"):
                if in_quote is None:
                    in_quote = ch
                elif in_quote == ch:
                    in_quote = None
                clean_chars.append(ch)
                continue
            if ch == "#" and in_quote is None:
                break
            clean_chars.append(ch)
        out_lines.append("".join(clean_chars))
    return "\n".join(out_lines)


def resolve_res_path(res_uri: str) -> Path:
    """Convert Godot res:// URI (with optional '*' autoload prefix) to absolute disk Path."""
    cleaned = res_uri.strip().lstrip("*")
    if not cleaned.startswith("res://"):
        raise ValueError(f"Expected res:// URI, got: {res_uri!r}")
    rel = cleaned[len("res://") :]
    return REPO_ROOT / rel


def check_1_docs_suite() -> List[str]:
    errors: List[str] = []
    docs_dir = REPO_ROOT / "docs"
    if not docs_dir.is_dir():
        return [f"[Check 1] Missing docs/ directory at {docs_dir}"]

    for filename, min_bytes in REQUIRED_DOCS:
        doc_path = docs_dir / filename
        if not doc_path.is_file():
            errors.append(f"[Check 1] Missing required doc file: docs/{filename}")
            continue
        size = doc_path.stat().st_size
        if size < min_bytes:
            errors.append(
                f"[Check 1] docs/{filename} is too small ({size} bytes < required {min_bytes} bytes)"
            )
        try:
            text = doc_path.read_text(encoding="utf-8")
            if not text.strip():
                errors.append(f"[Check 1] docs/{filename} is empty whitespace")
        except UnicodeDecodeError as exc:
            errors.append(f"[Check 1] docs/{filename} is not valid UTF-8: {exc}")
    return errors


def check_2_godot_project_and_scenes() -> List[str]:
    errors: List[str] = []
    project_file = REPO_ROOT / "project.godot"
    if not project_file.is_file():
        return ["[Check 2] Missing root project.godot"]

    content = project_file.read_text(encoding="utf-8")
    if not re.search(r"^\s*config_version\s*=\s*5\s*$", content, flags=re.MULTILINE):
        errors.append("[Check 2] project.godot must specify config_version=5 (Godot 4.3+)")

    main_scene_match = re.search(
        r'^\s*run/main_scene\s*=\s*"([^"]+)"\s*$', content, flags=re.MULTILINE
    )
    if not main_scene_match:
        errors.append('[Check 2] project.godot is missing run/main_scene="res://..."')
    else:
        main_uri = main_scene_match.group(1)
        try:
            main_disk = resolve_res_path(main_uri)
            if not main_disk.is_file() or main_disk.suffix != ".tscn":
                errors.append(
                    f"[Check 2] run/main_scene target does not exist as a .tscn file on disk: {main_uri}"
                )
        except ValueError as exc:
            errors.append(f"[Check 2] Invalid run/main_scene URI in project.godot: {exc}")

    # Parse [autoload] section
    in_autoload = False
    autoload_count = 0
    for lineno, raw_line in enumerate(content.splitlines(), start=1):
        stripped = raw_line.strip()
        if not stripped or stripped.startswith(";"):
            continue
        if stripped.startswith("[") and stripped.endswith("]"):
            in_autoload = stripped == "[autoload]"
            continue
        if in_autoload and "=" in stripped:
            name, rhs = stripped.split("=", 1)
            name = name.strip()
            uri_match = re.search(r'"([^"]+)"', rhs)
            if not uri_match:
                errors.append(
                    f"[Check 2] project.godot:{lineno} malformed [autoload] entry for {name}"
                )
                continue
            autoload_count += 1
            uri = uri_match.group(1)
            try:
                script_path = resolve_res_path(uri)
                if not script_path.is_file():
                    errors.append(
                        f"[Check 2] project.godot:{lineno} [autoload] {name} missing on disk: {uri}"
                    )
            except ValueError as exc:
                errors.append(f"[Check 2] project.godot:{lineno} invalid autoload URI: {exc}")

    if autoload_count == 0:
        errors.append("[Check 2] project.godot has no entries under [autoload]")

    # Scan all .tscn files under scenes/
    scenes_dir = REPO_ROOT / "scenes"
    if not scenes_dir.is_dir():
        errors.append("[Check 2] Missing scenes/ directory")
        return errors

    tscn_files = sorted(scenes_dir.rglob("*.tscn"))
    if not tscn_files:
        errors.append("[Check 2] No .tscn scene files found under scenes/")
        return errors

    ext_block_re = re.compile(r"^\[ext_resource\b([^\]]*)\]", flags=re.MULTILINE)
    sub_block_re = re.compile(r"^\[sub_resource\b([^\]]*)\]", flags=re.MULTILINE)
    path_attr_re = re.compile(r'\bpath\s*=\s*"([^"]+)"')
    id_attr_re = re.compile(r'\bid\s*=\s*"?([^"\s\]]+)"?')
    ext_ref_re = re.compile(r'\bExtResource\(\s*"?([^"\)\s]+)"?\s*\)')
    sub_ref_re = re.compile(r'\bSubResource\(\s*"?([^"\)\s]+)"?\s*\)')

    for tscn_path in tscn_files:
        rel_tscn = tscn_path.relative_to(REPO_ROOT)
        scene_text = tscn_path.read_text(encoding="utf-8")

        declared_ext_ids: Set[str] = set()
        for match in ext_block_re.finditer(scene_text):
            attrs = match.group(1)
            p_match = path_attr_re.search(attrs)
            id_match = id_attr_re.search(attrs)
            if not p_match:
                errors.append(f"[Check 2] {rel_tscn}: [ext_resource] missing path attribute")
                continue
            ext_uri = p_match.group(1)
            try:
                target_path = resolve_res_path(ext_uri)
                if not target_path.is_file():
                    errors.append(
                        f"[Check 2] {rel_tscn}: broken ext_resource path (not on disk): {ext_uri}"
                    )
            except ValueError as exc:
                errors.append(f"[Check 2] {rel_tscn}: invalid ext_resource URI {ext_uri}: {exc}")

            if id_match:
                ext_id = id_match.group(1)
                if ext_id in declared_ext_ids:
                    errors.append(f"[Check 2] {rel_tscn}: duplicate ext_resource id={ext_id!r}")
                declared_ext_ids.add(ext_id)

        declared_sub_ids: Set[str] = set()
        for match in sub_block_re.finditer(scene_text):
            id_match = id_attr_re.search(match.group(1))
            if id_match:
                sub_id = id_match.group(1)
                if sub_id in declared_sub_ids:
                    errors.append(f"[Check 2] {rel_tscn}: duplicate sub_resource id={sub_id!r}")
                declared_sub_ids.add(sub_id)

        for ref_match in ext_ref_re.finditer(scene_text):
            ref_id = ref_match.group(1)
            if ref_id not in declared_ext_ids:
                errors.append(
                    f"[Check 2] {rel_tscn}: references undeclared ExtResource({ref_id!r})"
                )

        for ref_match in sub_ref_re.finditer(scene_text):
            ref_id = ref_match.group(1)
            if ref_id not in declared_sub_ids:
                errors.append(
                    f"[Check 2] {rel_tscn}: references undeclared SubResource({ref_id!r})"
                )

    return errors


def load_translation_keys() -> Tuple[Set[str], List[str]]:
    errors: List[str] = []
    keys: Set[str] = set()
    csv_path = REPO_ROOT / "data" / "i18n" / "translations.csv"
    if not csv_path.is_file():
        return keys, ["[Check 3] Missing data/i18n/translations.csv"]

    with csv_path.open("r", encoding="utf-8-sig", newline="") as handle:
        reader = csv.DictReader(handle)
        fieldnames = [f.strip() for f in (reader.fieldnames or [])]
        if "keys" not in fieldnames or "en" not in fieldnames:
            return keys, [
                f"[Check 3] data/i18n/translations.csv must have header columns ('keys', 'en'), found: {fieldnames}"
            ]

        for row_idx, row in enumerate(reader, start=2):
            raw_key = (row.get("keys") or "").strip()
            raw_en = (row.get("en") or "").strip()
            if not raw_key and not raw_en:
                continue
            if not raw_key:
                errors.append(f"[Check 3] translations.csv:{row_idx} has empty 'keys' column")
                continue
            if not raw_en:
                errors.append(
                    f"[Check 3] translations.csv:{row_idx} key {raw_key!r} has empty 'en' translation"
                )
            if raw_key in keys:
                errors.append(f"[Check 3] translations.csv:{row_idx} duplicate key {raw_key!r}")
            keys.add(raw_key)

    if not keys:
        errors.append("[Check 3] data/i18n/translations.csv contains zero translation entries")
    return keys, errors


def check_3_i18n_and_zero_mouse(valid_keys: Set[str]) -> List[str]:
    errors: List[str] = []
    scripts_dir = REPO_ROOT / "scripts"
    if not scripts_dir.is_dir():
        return ["[Check 3] Missing scripts/ directory"]

    gd_files = sorted(scripts_dir.rglob("*.gd"))
    if not gd_files:
        return ["[Check 3] No .gd files found under scripts/"]

    # Matches tr("KEY"), tr(&"KEY"), .t("KEY"), .t(&"KEY", {...}) with single or double quotes
    tr_call_re = re.compile(
        r"""(?:(?<![A-Za-z0-9_])tr|\.t)\(\s*&?["']([A-Za-z0-9_.-]+)["']\s*(?:,|\))"""
    )
    mouse_btn_re = re.compile(r"\bMOUSE_BUTTON_[A-Z0-9_]+\b")

    for gd_path in gd_files:
        rel_gd = gd_path.relative_to(REPO_ROOT)
        raw_source = gd_path.read_text(encoding="utf-8")
        stripped_source = strip_gdscript_comments(raw_source)

        for match in tr_call_re.finditer(stripped_source):
            used_key = match.group(1)
            if valid_keys and used_key not in valid_keys:
                errors.append(
                    f"[Check 3] {rel_gd}: translation key {used_key!r} is missing from data/i18n/translations.csv"
                )

        for m_match in mouse_btn_re.finditer(stripped_source):
            errors.append(
                f"[Check 3] {rel_gd}: Zero-Mouse violation — forbidden mouse click dependency {m_match.group(0)!r}"
            )

    return errors


def read_png_dimensions(png_path: Path) -> Tuple[int, int]:
    """Read width and height directly from binary PNG IHDR chunk header."""
    with png_path.open("rb") as handle:
        header = handle.read(24)
    if len(header) < 24 or header[:8] != PNG_SIGNATURE:
        raise ValueError("Invalid PNG file signature")
    chunk_type = header[12:16]
    if chunk_type != b"IHDR":
        raise ValueError(f"Expected first PNG chunk to be IHDR, got {chunk_type!r}")
    width, height = struct.unpack(">II", header[16:24])
    return width, height


def check_4_png_sprite_contract() -> List[str]:
    errors: List[str] = []
    sprites_dir = REPO_ROOT / "assets" / "sprites" / "placeholders"
    if not sprites_dir.is_dir():
        return [f"[Check 4] Missing directory: {sprites_dir.relative_to(REPO_ROOT)}"]

    png_files = sorted(sprites_dir.glob("*.png"))
    spr_files = [p for p in png_files if p.name.startswith("spr_")]
    tile_files = [p for p in png_files if p.name.startswith("tile_")]

    if len(spr_files) < 6:
        errors.append(
            f"[Check 4] Expected at least 6 spr_*.png Paper-Doll layers, found {len(spr_files)}"
        )
    if len(tile_files) < 4:
        errors.append(
            f"[Check 4] Expected at least 4 tile_*.png environment tiles, found {len(tile_files)}"
        )

    for png_path in png_files:
        rel_png = png_path.relative_to(REPO_ROOT)
        try:
            width, height = read_png_dimensions(png_path)
        except ValueError as exc:
            errors.append(f"[Check 4] {rel_png}: corrupted PNG header ({exc})")
            continue

        if png_path.name.startswith("spr_") and (width, height) != (64, 64):
            errors.append(
                f"[Check 4] {rel_png}: Paper-Doll sprite must be 64x64 px, found {width}x{height} px"
            )
        elif png_path.name.startswith("tile_") and (width, height) != (32, 32):
            errors.append(
                f"[Check 4] {rel_png}: Tile sprite must be 32x32 px, found {width}x{height} px"
            )

    return errors


def collect_json_i18n_keys(node: object, found: List[Tuple[str, str]], path_prefix: str = "") -> None:
    if isinstance(node, dict):
        for k, v in node.items():
            cur_path = f"{path_prefix}.{k}" if path_prefix else k
            if (k in ("name_key", "desc_key") or k.endswith("_name_key") or k.endswith("_desc_key")) and isinstance(v, str) and v.strip():
                found.append((cur_path, v.strip()))
            else:
                collect_json_i18n_keys(v, found, cur_path)
    elif isinstance(node, list):
        for idx, item in enumerate(node):
            collect_json_i18n_keys(item, found, f"{path_prefix}[{idx}]")


def check_5_data_json_schemas(valid_i18n_keys: Set[str]) -> List[str]:
    errors: List[str] = []
    for rel_path_str in REQUIRED_JSON_SCHEMAS:
        json_path = REPO_ROOT / rel_path_str
        if not json_path.is_file():
            errors.append(f"[Check 5] Missing required data file: {rel_path_str}")
            continue
        try:
            raw_text = json_path.read_text(encoding="utf-8")
            parsed = json.loads(raw_text)
        except Exception as exc:
            errors.append(f"[Check 5] {rel_path_str}: invalid JSON ({exc})")
            continue

        if not isinstance(parsed, dict):
            errors.append(f"[Check 5] {rel_path_str}: root JSON element must be an object")
            continue
        if parsed.get("schema_version") != 1:
            errors.append(
                f'[Check 5] {rel_path_str}: expected "schema_version": 1, found {parsed.get("schema_version")!r}'
            )

        if rel_path_str.endswith("default_hideout.json"):
            compact_bytes = len(json.dumps(parsed, separators=(",", ":")).encode("utf-8"))
            if compact_bytes > 4096:
                errors.append(
                    f"[Check 5] {rel_path_str}: compact payload ({compact_bytes} bytes) exceeds 4096-byte Cloudflare D1 cap"
                )

        if valid_i18n_keys:
            json_keys: List[Tuple[str, str]] = []
            collect_json_i18n_keys(parsed, json_keys)
            for field_loc, key_val in json_keys:
                if key_val not in valid_i18n_keys:
                    errors.append(
                        f"[Check 5] {rel_path_str} ({field_loc}): i18n key {key_val!r} missing from translations.csv"
                    )

    return errors


def check_6_cloudflare_d1_sqlite() -> List[str]:
    errors: List[str] = []
    schema_path = REPO_ROOT / "backend" / "cloudflare" / "schema.sql"
    if not schema_path.is_file():
        return ["[Check 6] Missing backend/cloudflare/schema.sql"]

    ddl_sql = schema_path.read_text(encoding="utf-8")
    conn = sqlite3.connect(":memory:")
    try:
        conn.execute("PRAGMA foreign_keys = ON;")
        fk_enabled = conn.execute("PRAGMA foreign_keys;").fetchone()
        if not fk_enabled or fk_enabled[0] != 1:
            return ["[Check 6] Failed to enable SQLite PRAGMA foreign_keys = ON"]

        conn.executescript(ddl_sql)
        # Re-assert foreign_keys = ON after executescript (SQLite resets transaction state)
        conn.execute("PRAGMA foreign_keys = ON;")

        expected_tables = {
            "players",
            "daily_seeds",
            "leaderboard_runs",
            "hideout_snapshots",
            "hideout_commendations",
        }
        rows = conn.execute(
            "SELECT name FROM sqlite_master WHERE type = 'table';"
        ).fetchall()
        present_tables = {r[0] for r in rows}
        missing_tables = expected_tables - present_tables
        if missing_tables:
            errors.append(
                f"[Check 6] schema.sql missing required D1 tables: {sorted(missing_tables)}"
            )
            return errors

        showcase_sample = json.dumps(
            {
                "schema_version": 1,
                "cosmetics": {
                    "body": "spr_body_base",
                    "armor": "spr_armor_guild",
                    "hair": "spr_hair_archivist",
                    "hat": "spr_hat_beret",
                    "cloak_wings": "spr_cloak_traveler",
                    "weapon": "spr_weapon_relic_staff",
                },
                "dye_palette_id": "DYE_EMBER_GOLD",
            },
            separators=(",", ":"),
        )
        hideout_layout_sample = json.dumps(
            {
                "schema_version": 1,
                "placed_furniture": [
                    {"id": "FURN_RELIC_PEDESTAL", "x": 4, "z": 3, "rot": 0},
                    {"id": "FURN_COZY_HEARTH", "x": 6, "z": 2, "rot": 2},
                ],
            },
            separators=(",", ":"),
        )
        token_hash_1 = "a" * 64
        token_hash_2 = "b" * 64
        checksum_hex = "c" * 64

        with conn:
            conn.execute(
                """
                INSERT INTO players (player_id, display_name, title_id, device_token_hash, showcase_json)
                VALUES (?, ?, ?, ?, ?), (?, ?, ?, ?, ?);
                """,
                (
                    "plr_archivist_0001",
                    "Lyra",
                    "TITLE_RELIC_SEEKER",
                    token_hash_1,
                    showcase_sample,
                    "plr_visitor_0002",
                    "Rowan",
                    "TITLE_NOVICE_ARCHIVIST",
                    token_hash_2,
                    showcase_sample,
                ),
            )

            conn.execute(
                """
                INSERT INTO daily_seeds
                  (seed_date, seed_string, ruleset_version, modifier_tags_json, target_floors, min_possible_turns, max_turn_budget)
                VALUES (?, ?, ?, ?, ?, ?, ?);
                """,
                (
                    "2026-12-11",
                    "GNOL-DAILY-2026-12-11-A7F39C12E0",
                    "v1.0.0",
                    '["CONDUCTIVE_RAIN","CRACKED_PILLARS"]',
                    5,
                    18,
                    600,
                ),
            )

            conn.execute(
                """
                INSERT INTO leaderboard_runs
                  (run_id, player_id, category, seed_date, seed_string, ruleset_version,
                   score, floors_cleared, total_turns, damage_taken, environmental_kills,
                   outcome, turn_log_checksum, showcase_json, verification_status)
                VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?);
                """,
                (
                    "run_smoke_0001",
                    "plr_archivist_0001",
                    "DAILY_SEED",
                    "2026-12-11",
                    "GNOL-DAILY-2026-12-11-A7F39C12E0",
                    "v1.0.0",
                    9450,
                    5,
                    64,
                    2,
                    7,
                    "VICTORY",
                    checksum_hex,
                    showcase_sample,
                    "VERIFIED",
                ),
            )

            conn.execute(
                """
                INSERT INTO hideout_snapshots
                  (share_code, player_id, hideout_name, theme_id, grid_width, grid_height,
                   layout_json, owner_showcase_json, commendations_count, schema_version)
                VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?);
                """,
                (
                    "GNOL-8K4P2M",
                    "plr_archivist_0001",
                    "Lantern Corner",
                    "COZY_GUILD_OAK",
                    12,
                    12,
                    hideout_layout_sample,
                    showcase_sample,
                    1,
                    1,
                ),
            )

            conn.execute(
                """
                INSERT INTO hideout_commendations (share_code, voter_player_id, emote_tag)
                VALUES (?, ?, ?);
                """,
                ("GNOL-8K4P2M", "plr_visitor_0002", "COZY_TEA"),
            )

        # Verify single-attempt Daily Seed UNIQUE constraint
        duplicate_blocked = False
        try:
            with conn:
                conn.execute(
                    """
                    INSERT INTO leaderboard_runs
                      (run_id, player_id, category, seed_date, seed_string, ruleset_version,
                       score, floors_cleared, total_turns, outcome, turn_log_checksum, showcase_json)
                    VALUES (?, ?, 'DAILY_SEED', '2026-12-11', 'GNOL-DAILY-2026-12-11-A7F39C12E0', 'v1.0.0',
                            9999, 5, 50, 'VICTORY', ?, ?);
                    """,
                    ("run_smoke_dup", "plr_archivist_0001", checksum_hex, showcase_sample),
                )
        except sqlite3.IntegrityError:
            duplicate_blocked = True

        if not duplicate_blocked:
            errors.append(
                "[Check 6] UNIQUE(player_id, category, seed_date) failed to block duplicate DAILY_SEED submission"
            )

        # Smoke-test relational SELECT queries for Leaderboard & Hideout Share Code
        lb_row = conn.execute(
            """
            SELECT p.display_name, r.score, r.total_turns, r.showcase_json
            FROM leaderboard_runs r
            JOIN players p ON p.player_id = r.player_id
            WHERE r.category = 'DAILY_SEED' AND r.seed_date = '2026-12-11'
            ORDER BY r.score DESC, r.total_turns ASC
            LIMIT 1;
            """
        ).fetchone()
        if not lb_row or lb_row[0] != "Lyra" or lb_row[1] != 9450:
            errors.append(f"[Check 6] Unexpected leaderboard SELECT result: {lb_row!r}")

        hideout_row = conn.execute(
            """
            SELECT h.hideout_name, h.commendations_count, c.emote_tag
            FROM hideout_snapshots h
            JOIN hideout_commendations c ON c.share_code = h.share_code
            WHERE h.share_code = 'GNOL-8K4P2M';
            """
        ).fetchone()
        if not hideout_row or hideout_row[0] != "Lantern Corner" or hideout_row[2] != "COZY_TEA":
            errors.append(f"[Check 6] Unexpected hideout SELECT result: {hideout_row!r}")

    except sqlite3.Error as exc:
        errors.append(f"[Check 6] SQLite execution failure in schema.sql: {exc}")
    finally:
        conn.close()

    return errors


def main() -> int:
    parser = argparse.ArgumentParser(description="Verify GNOL Legacy Phase 0 repository contracts.")
    parser.add_argument(
        "--sql-only",
        action="store_true",
        help="Run only Check 6 (Cloudflare D1 SQLite in-memory schema & smoke test).",
    )
    args = parser.parse_args()

    if args.sql_only:
        sql_errors = check_6_cloudflare_d1_sqlite()
        if sql_errors:
            for err in sql_errors:
                print(f"FAIL: {err}", file=sys.stderr)
            return 1
        print("PASS [Check 6]: Cloudflare D1 SQLite schema & relational smoke test succeeded.")
        return 0

    all_errors: List[str] = []

    c1 = check_1_docs_suite()
    all_errors.extend(c1)
    print(f"{'PASS' if not c1 else 'FAIL'} [Check 1/6] Docs Suite (9 blueprint files & byte thresholds)")

    c2 = check_2_godot_project_and_scenes()
    all_errors.extend(c2)
    print(f"{'PASS' if not c2 else 'FAIL'} [Check 2/6] Godot 4.3 project.godot, Autoloads & .tscn Scene Integrity")

    i18n_keys, i18n_load_errors = load_translation_keys()
    c3 = i18n_load_errors + check_3_i18n_and_zero_mouse(i18n_keys)
    all_errors.extend(c3)
    print(
        f"{'PASS' if not c3 else 'FAIL'} [Check 3/6] i18n translations.csv ({len(i18n_keys)} keys) & Zero-Mouse Discipline"
    )

    c4 = check_4_png_sprite_contract()
    all_errors.extend(c4)
    print(f"{'PASS' if not c4 else 'FAIL'} [Check 4/6] PNG IHDR Binary Sprite Contract (64x64 Paper-Doll & 32x32 Tiles)")

    c5 = check_5_data_json_schemas(i18n_keys)
    all_errors.extend(c5)
    print(f"{'PASS' if not c5 else 'FAIL'} [Check 5/6] Data JSON Schemas (schema_version=1 & <4 KB Hideout cap)")

    c6 = check_6_cloudflare_d1_sqlite()
    all_errors.extend(c6)
    print(f"{'PASS' if not c6 else 'FAIL'} [Check 6/6] Cloudflare D1 SQLite (:memory: DDL, FKs & Smoke Queries)")

    if all_errors:
        print("\n" + "=" * 78, file=sys.stderr)
        print(f"VERIFICATION FAILED ({len(all_errors)} actionable issue(s)):", file=sys.stderr)
        print("=" * 78, file=sys.stderr)
        for err in all_errors:
            print(f"  - {err}", file=sys.stderr)
        return 1

    print("\nALL 6 PHASE 0 VERIFICATION CHECKS PASSED (0 errors).")
    return 0


if __name__ == "__main__":
    sys.exit(main())

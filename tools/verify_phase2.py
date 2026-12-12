#!/usr/bin/env python3
"""
GNOL Legacy — Phase 2 Automated Exit Gate & Contract Verification Suite
Standard-library Python 3 only (zero third-party pip dependencies).

Checks performed:
  1. Phase 1 Zero-Regression Gate: runs tools/verify_phase1.py (which includes verify_phase0.py).
  2. GDScript Guardrails: <= 250 lines per scripts/**/*.gd, 100% static typing
     (var/const/func params & returns), zero ':=', zero mouse events, zero unseeded RNG.
  3. Phase 2 JSON Catalogs & i18n: all 7 Phase 2 catalogs have schema_version=1,
     unique IDs, and 100% i18n keys present in data/i18n/translations.csv.
  4. Phase 2 Scenes Boot Cleanly: inventory_modal.tscn, overworld_expedition.tscn,
     archive_rift_run.tscn, archive_codex_modal.tscn, runesmith_modal.tscn.
  5. Phase 2 Headless Godot Test Suites: all 6 Phase 2 test_*.gd suites pass.
"""

from __future__ import annotations

import json
import os
import re
import subprocess
import sys
import tempfile
from pathlib import Path
from typing import Dict, List, Set, Tuple

sys.path.insert(0, str(Path(__file__).resolve().parent))
import verify_phase0  # noqa: E402
import verify_phase1  # noqa: E402

REPO_ROOT = Path(__file__).resolve().parent.parent

PHASE2_CATALOGS: List[Tuple[str, List[str]]] = [
    ("data/items/items_catalog.json", ["items"]),
    ("data/items/tactical_affixes.json", ["affixes"]),
    ("data/world/biomes.json", ["biomes"]),
    ("data/world/poi_templates.json", ["poi_templates"]),
    ("data/world/rift_modifiers.json", ["threat_budget_tiers", "hazard_combos", "squad_synergies"]),
    ("data/progression/relic_archive.json", ["relics"]),
    ("data/progression/mastery_quests.json", ["quests"]),
]

PHASE2_SCENES: List[str] = [
    "scenes/ui/inventory_modal.tscn",
    "scenes/main/overworld_expedition.tscn",
    "scenes/main/archive_rift_run.tscn",
    "scenes/ui/archive_codex_modal.tscn",
    "scenes/ui/runesmith_modal.tscn",
]

PHASE2_TESTS: List[str] = [
    "scripts/tests/test_loot_and_affixes.gd",
    "scripts/tests/test_inventory_modal.gd",
    "scripts/tests/test_overworld_generation.gd",
    "scripts/tests/test_archive_rifts.gd",
    "scripts/tests/test_archive_and_mastery.gd",
    "scripts/tests/test_guild_and_runesmith.gd",
    "scripts/tests/test_phase2_regressions.gd",
    "scripts/tests/test_phase2_persistence_regressions.gd",
    "scripts/tests/test_phase2_exit_regressions.gd",
    "scripts/tests/test_phase2_twin_sync_regressions.gd",
]


def _strip_comments_and_strings(source: str) -> str:
    """Strip GDScript '#' comments and string literals for accurate static syntax checks."""
    no_comments = verify_phase0.strip_gdscript_comments(source)
    out: List[str] = []
    in_quote: str | None = None
    escaped = False
    for ch in no_comments:
        if escaped:
            escaped = False
            continue
        if ch == "\\" and in_quote is not None:
            escaped = True
            continue
        if ch in ('"', "'"):
            if in_quote is None:
                in_quote = ch
                out.append(ch)
            elif in_quote == ch:
                in_quote = None
                out.append(ch)
            continue
        if in_quote is None:
            out.append(ch)
    return "".join(out)


def check_1_phase1_regression() -> List[str]:
    proc = subprocess.run(
        [sys.executable, str(REPO_ROOT / "tools" / "verify_phase1.py")],
        cwd=str(REPO_ROOT),
        capture_output=True,
        text=True,
        check=False,
    )
    if proc.returncode != 0:
        detail = (proc.stderr or proc.stdout).strip()
        return [f"[Check 1] verify_phase1.py failed (exit {proc.returncode}): {detail}"]
    return []


def check_2_gdscript_guardrails() -> List[str]:
    errors: List[str] = []
    gd_files = sorted((REPO_ROOT / "scripts").rglob("*.gd"))
    if not gd_files:
        return ["[Check 2] No .gd files found under scripts/"]

    mouse_re = re.compile(r"\b(?:MOUSE_BUTTON_[A-Z0-9_]+|InputEventMouseButton)\b")
    unseeded_rng_re = re.compile(
        r"(?<![A-Za-z0-9_.])(?:randi|randf|randi_range|randf_range|randomize)\s*\("
    )
    rng_method_re = re.compile(r"\.(?:shuffle|pick_random)\s*\(")
    walrus_re = re.compile(r":=")
    var_decl_re = re.compile(
        r"^\s*(?:@(?:export|onready)\b[^\n]*?\s+|static\s+)?(?:var|const)\s+([A-Za-z_][A-Za-z0-9_]*)\b([^=\n]*)",
        re.MULTILINE,
    )
    func_re = re.compile(
        r"^\s*(?:static\s+)?func\s+([A-Za-z0-9_]+)\s*\(([^)]*)\)\s*(->\s*[A-Za-z0-9_.\[\]]+)?\s*:",
        re.MULTILINE,
    )

    for gd_path in gd_files:
        rel_gd = gd_path.relative_to(REPO_ROOT)
        raw = gd_path.read_text(encoding="utf-8")
        line_count = len(raw.splitlines())
        if line_count > 250:
            errors.append(f"[Check 2] {rel_gd}: {line_count} lines exceeds 250-line limit")

        clean = _strip_comments_and_strings(raw)
        if walrus_re.search(clean):
            errors.append(f"[Check 2] {rel_gd}: forbidden ':=' inferred typing detected")
        if mouse_re.search(clean):
            errors.append(f"[Check 2] {rel_gd}: forbidden mouse dependency detected")
        if unseeded_rng_re.search(clean) or rng_method_re.search(clean):
            errors.append(f"[Check 2] {rel_gd}: forbidden unseeded RNG call detected")

        for match in var_decl_re.finditer(clean):
            ident, after_ident = match.group(1), match.group(2)
            if ":" not in after_ident:
                errors.append(f"[Check 2] {rel_gd}: var/const {ident!r} missing explicit static type")

        for match in func_re.finditer(clean):
            fname, params, ret = match.group(1), match.group(2).strip(), match.group(3)
            if fname != "_init" and not ret:
                errors.append(f"[Check 2] {rel_gd}: func {fname}() missing return type")
            if params:
                for part in params.split(","):
                    param_decl = part.strip()
                    if param_decl and ":" not in param_decl:
                        errors.append(
                            f"[Check 2] {rel_gd}: func {fname}() parameter {param_decl!r} missing type"
                        )
    return errors


def _collect_phase2_i18n_keys(node: object, found: List[Tuple[str, str]], path_prefix: str = "") -> None:
    if isinstance(node, dict):
        if str(node.get("reward_type", "")) == "TITLE_KEY" and isinstance(node.get("reward_id"), str):
            rid = str(node["reward_id"]).strip()
            if rid:
                found.append((f"{path_prefix}.reward_id", rid))
        for k, v in node.items():
            cur_path = f"{path_prefix}.{k}" if path_prefix else k
            if (
                k in ("name_key", "desc_key", "lore_key")
                or k.endswith("_name_key")
                or k.endswith("_desc_key")
                or k.endswith("_lore_key")
            ) and isinstance(v, str) and v.strip():
                found.append((cur_path, v.strip()))
            else:
                _collect_phase2_i18n_keys(v, found, cur_path)
    elif isinstance(node, list):
        for idx, item in enumerate(node):
            _collect_phase2_i18n_keys(item, found, f"{path_prefix}[{idx}]")


def check_3_phase2_catalogs_and_i18n() -> List[str]:
    errors: List[str] = []
    i18n_keys, i18n_errs = verify_phase0.load_translation_keys()
    errors.extend(i18n_errs)

    for rel_path, sections in PHASE2_CATALOGS:
        json_path = REPO_ROOT / rel_path
        if not json_path.is_file():
            errors.append(f"[Check 3] Missing Phase 2 JSON catalog: {rel_path}")
            continue
        try:
            parsed = json.loads(json_path.read_text(encoding="utf-8"))
        except Exception as exc:
            errors.append(f"[Check 3] {rel_path}: invalid JSON ({exc})")
            continue
        if not isinstance(parsed, dict) or parsed.get("schema_version") != 1:
            errors.append(f"[Check 3] {rel_path}: expected object with schema_version=1")
            continue

        for section in sections:
            records = parsed.get(section)
            if not isinstance(records, list) or not records:
                errors.append(f"[Check 3] {rel_path}: section '{section}' must be a non-empty array")
                continue
            seen_ids: Set[str] = set()
            for idx, entry in enumerate(records):
                if not isinstance(entry, dict):
                    errors.append(f"[Check 3] {rel_path}:{section}[{idx}] must be an object")
                    continue
                rec_id = str(entry.get("id", "")).strip()
                if not rec_id:
                    errors.append(f"[Check 3] {rel_path}:{section}[{idx}] missing non-empty 'id'")
                elif rec_id in seen_ids:
                    errors.append(f"[Check 3] {rel_path}:{section} duplicate id {rec_id!r}")
                else:
                    seen_ids.add(rec_id)

        found_keys: List[Tuple[str, str]] = []
        _collect_phase2_i18n_keys(parsed, found_keys)
        for loc, key in found_keys:
            if key not in i18n_keys:
                errors.append(f"[Check 3] {rel_path} ({loc}): missing i18n key {key!r}")
    return errors


def check_4_phase2_scenes_boot(godot_bin: str | None, xdg_root: Path) -> List[str]:
    if not godot_bin:
        return ["[Check 4] Could not locate Godot 4.3+ binary"]
    errors: List[str] = []
    for rel_scene in PHASE2_SCENES:
        if not (REPO_ROOT / rel_scene).is_file():
            errors.append(f"[Check 4] Missing Phase 2 scene: {rel_scene}")
            continue
        boot = verify_phase1._run_godot(godot_bin, xdg_root, [rel_scene, "--quit-after", "5"])
        combined = boot.stdout + "\n" + boot.stderr
        if boot.returncode != 0 or verify_phase1._has_godot_errors(combined):
            errors.append(
                f"[Check 4] {rel_scene} boot failed (exit {boot.returncode}): {combined.strip()}"
            )
    return errors


def check_5_phase2_godot_tests(godot_bin: str | None, xdg_root: Path) -> List[str]:
    if not godot_bin:
        return ["[Check 5] Skipped Godot headless tests: Godot binary not found"]
    errors: List[str] = []
    for rel_test in PHASE2_TESTS:
        if not (REPO_ROOT / rel_test).is_file():
            errors.append(f"[Check 5] Missing test script: {rel_test}")
            continue
        proc = verify_phase1._run_godot(godot_bin, xdg_root, ["-s", f"res://{rel_test}"])
        combined = proc.stdout + "\n" + proc.stderr
        if proc.returncode != 0 or "[PASS]" not in combined or verify_phase1._has_godot_errors(combined):
            errors.append(
                f"[Check 5] {rel_test} failed (exit {proc.returncode}): {combined.strip()}"
            )
    return errors


def main() -> int:
    godot_bin = verify_phase1.find_godot_binary()
    all_errors: List[str] = []

    c1 = check_1_phase1_regression()
    all_errors.extend(c1)
    print(f"{'PASS' if not c1 else 'FAIL'} [Check 1/5] Phase 1 & Phase 0 Zero-Regression Gate")

    c2 = check_2_gdscript_guardrails()
    all_errors.extend(c2)
    print(f"{'PASS' if not c2 else 'FAIL'} [Check 2/5] GDScript Guardrails (<=250 lines, 100% static typing, zero ':=', zero-mouse, RNG)")

    c3 = check_3_phase2_catalogs_and_i18n()
    all_errors.extend(c3)
    print(f"{'PASS' if not c3 else 'FAIL'} [Check 3/5] All 7 Phase 2 JSON Catalogs (schema_version=1, unique IDs, 100% i18n)")

    with tempfile.TemporaryDirectory(prefix="gnol_p2_xdg_") as tmp_dir:
        xdg_root = Path(tmp_dir)
        if godot_bin:
            imp = verify_phase1._run_godot(godot_bin, xdg_root, ["--import", "--quit"])
            imp_out = imp.stdout + "\n" + imp.stderr
            if imp.returncode != 0 or verify_phase1._has_godot_errors(imp_out):
                all_errors.append(f"[Check 4] Godot --import failed: {imp_out.strip()}")
        c4 = check_4_phase2_scenes_boot(godot_bin, xdg_root)
        all_errors.extend(c4)
        print(f"{'PASS' if not c4 else 'FAIL'} [Check 4/5] All 5 Phase 2 Scenes Boot Cleanly")

        c5 = check_5_phase2_godot_tests(godot_bin, xdg_root)
        all_errors.extend(c5)
        print(f"{'PASS' if not c5 else 'FAIL'} [Check 5/5] All {len(PHASE2_TESTS)} Phase 2 Headless Godot Test Suites")

    if all_errors:
        print("\n" + "=" * 78, file=sys.stderr)
        print(f"PHASE 2 VERIFICATION FAILED ({len(all_errors)} issue(s)):", file=sys.stderr)
        print("=" * 78, file=sys.stderr)
        for err in all_errors:
            print(f"  - {err}", file=sys.stderr)
        return 1

    print("\nALL 5 PHASE 2 VERIFICATION CHECKS PASSED (0 errors).")
    return 0


if __name__ == "__main__":
    sys.exit(main())

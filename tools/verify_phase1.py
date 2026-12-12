#!/usr/bin/env python3
"""
GNOL Legacy — Phase 1 Automated Exit Gate & Contract Verification Suite
Standard-library Python 3 only (zero third-party pip dependencies).

Checks performed:
  1. Phase 0 Zero-Regression Gate: runs tools/verify_phase0.py (must pass 6/6).
  2. GDScript Guardrails: <= 250 lines per scripts/**/*.gd, 100% static function/param
     typing, zero MOUSE_BUTTON_* / InputEventMouseButton, zero unseeded RNG calls.
  3. Phase 1 Assets, Data Schemas & i18n: 9 tile_*.png (32x32 IHDR), tactical_tiles.json
     & sample_enemies.json (schema_version=1, all 7 IntentPattern families, all keys in CSV).
  4. Phase 1 Scenes & Combat Contracts: phase1_combat_arena.tscn & enemy_actor.tscn
     validity, PlayerSkillKit 6 skills, CombatTweenDirector STEP_DURATION < 0.18s.
  5. Godot 4.3+ Headless Import & Arena Scene Boot: imports project and boots
     scenes/main/phase1_combat_arena.tscn cleanly with zero script/parse errors.
  6. Phase 1 Godot Headless Test Suites: executes all 6 Phase 1 test_*.gd suites
     via /usr/bin/godot --headless (using writable temp XDG_DATA_HOME/XDG_CONFIG_HOME).
"""

from __future__ import annotations

import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path
from typing import Dict, List, Set, Tuple

sys.path.insert(0, str(Path(__file__).resolve().parent))
import verify_phase0  # noqa: E402

REPO_ROOT = Path(__file__).resolve().parent.parent

REQUIRED_PHASE1_TILES: List[str] = [
    "tile_stone_floor.png",
    "tile_moss_grass.png",
    "tile_shallow_water.png",
    "tile_ruin_pillar.png",
    "tile_burning_ember.png",
    "tile_oil_slick.png",
    "tile_sheet_ice.png",
    "tile_chasm_pit.png",
    "tile_resonance_rune.png",
]

REQUIRED_INTENT_FAMILIES: Set[str] = {
    "MELEE_CLEAVE",
    "LINEAR_CHARGE",
    "LOBBED_MORTAR",
    "GRAPPLING_FORCE",
    "ELEMENTAL_SEED",
    "REACTIVE_STANCE",
    "SUMMON_ANCHOR",
}

PHASE1_SCENES: List[str] = [
    "scenes/main/phase1_combat_arena.tscn",
    "scenes/actors/enemy_actor.tscn",
]

PHASE1_TESTS: List[str] = [
    "scripts/tests/test_tactical_grid.gd",
    "scripts/tests/test_displacement_solver.gd",
    "scripts/tests/test_elemental_matrix.gd",
    "scripts/tests/test_enemy_intents.gd",
    "scripts/tests/test_turn_pipeline.gd",
    "scripts/tests/test_phase1_e2e_arena.gd",
]


def find_godot_binary() -> str | None:
    env_bin = os.environ.get("GODOT_BIN", "").strip()
    if env_bin and Path(env_bin).is_file():
        return env_bin
    for name in ("godot", "godot4"):
        found = shutil.which(name)
        if found:
            return found
    for candidate in ("/usr/bin/godot", "/usr/bin/godot4", "/usr/local/bin/godot"):
        if Path(candidate).is_file():
            return candidate
    return None


def check_1_phase0_regression() -> List[str]:
    proc = subprocess.run(
        [sys.executable, str(REPO_ROOT / "tools" / "verify_phase0.py")],
        cwd=str(REPO_ROOT),
        capture_output=True,
        text=True,
        check=False,
    )
    if proc.returncode != 0:
        detail = (proc.stderr or proc.stdout).strip()
        return [f"[Check 1] verify_phase0.py failed (exit {proc.returncode}): {detail}"]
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

        clean = verify_phase0.strip_gdscript_comments(raw)
        if mouse_re.search(clean):
            errors.append(f"[Check 2] {rel_gd}: forbidden mouse dependency detected")
        if unseeded_rng_re.search(clean) or rng_method_re.search(clean):
            errors.append(f"[Check 2] {rel_gd}: forbidden unseeded RNG call detected")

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


def check_3_phase1_assets_data_i18n() -> List[str]:
    errors: List[str] = []
    sprites_dir = REPO_ROOT / "assets" / "sprites" / "placeholders"
    for tile_name in REQUIRED_PHASE1_TILES:
        tile_path = sprites_dir / tile_name
        if not tile_path.is_file():
            errors.append(f"[Check 3] Missing tile sprite: assets/sprites/placeholders/{tile_name}")
            continue
        try:
            w, h = verify_phase0.read_png_dimensions(tile_path)
            if (w, h) != (32, 32):
                errors.append(f"[Check 3] {tile_name}: expected 32x32 px, got {w}x{h} px")
        except ValueError as exc:
            errors.append(f"[Check 3] {tile_name}: invalid PNG ({exc})")

    i18n_keys, i18n_errs = verify_phase0.load_translation_keys()
    errors.extend(i18n_errs)

    for idx in range(1, 7):
        for suffix in ("NAME", "DESC"):
            k = f"SKILL_{idx}_{suffix}"
            if k not in i18n_keys:
                errors.append(f"[Check 3] Missing Phase 1 skill i18n key: {k}")

    tiles_path = REPO_ROOT / "data" / "tiles" / "tactical_tiles.json"
    enemies_path = REPO_ROOT / "data" / "enemies" / "sample_enemies.json"
    for data_path in (tiles_path, enemies_path):
        if not data_path.is_file():
            errors.append(f"[Check 3] Missing data file: {data_path.relative_to(REPO_ROOT)}")
            continue
        parsed = json.loads(data_path.read_text(encoding="utf-8"))
        if parsed.get("schema_version") != 1:
            errors.append(f"[Check 3] {data_path.name}: expected schema_version=1")
        found_keys: List[Tuple[str, str]] = []
        verify_phase0.collect_json_i18n_keys(parsed, found_keys)
        for loc, k in found_keys:
            if k not in i18n_keys:
                errors.append(f"[Check 3] {data_path.name} ({loc}): missing i18n key {k!r}")

    if tiles_path.is_file():
        tiles_data = json.loads(tiles_path.read_text(encoding="utf-8")).get("tiles", [])
        if len(tiles_data) < 8:
            errors.append(f"[Check 3] tactical_tiles.json expected >= 8 tiles, got {len(tiles_data)}")

    if enemies_path.is_file():
        enemies_data = json.loads(enemies_path.read_text(encoding="utf-8")).get("enemies", [])
        if len(enemies_data) < 6:
            errors.append(f"[Check 3] sample_enemies.json expected >= 6 enemies, got {len(enemies_data)}")
        seen_families: Set[str] = set()
        for enemy in enemies_data:
            for pat in enemy.get("intent_patterns", []):
                fam = str(pat.get("intent_family", "")).strip()
                if fam:
                    seen_families.add(fam)
        missing_fams = sorted(REQUIRED_INTENT_FAMILIES - seen_families)
        if missing_fams:
            errors.append(f"[Check 3] sample_enemies.json missing IntentPattern families: {missing_fams}")
    return errors


def check_4_scenes_and_combat_contracts() -> List[str]:
    errors: List[str] = []
    for rel_scene in PHASE1_SCENES:
        if not (REPO_ROOT / rel_scene).is_file():
            errors.append(f"[Check 4] Missing Phase 1 scene: {rel_scene}")

    skill_kit = REPO_ROOT / "scripts" / "combat" / "player_skill_kit.gd"
    if not skill_kit.is_file():
        errors.append("[Check 4] Missing scripts/combat/player_skill_kit.gd")
    else:
        sk_text = skill_kit.read_text(encoding="utf-8")
        for sid in ("skill_1", "skill_2", "skill_3", "skill_4", "skill_5", "skill_6"):
            if f'&"{sid}"' not in sk_text:
                errors.append(f"[Check 4] player_skill_kit.gd missing {sid}")

    tween_dir = REPO_ROOT / "scripts" / "hd2d" / "combat_tween_director.gd"
    if not tween_dir.is_file():
        errors.append("[Check 4] Missing scripts/hd2d/combat_tween_director.gd")
    else:
        tw_text = tween_dir.read_text(encoding="utf-8")
        dur_match = re.search(r"const\s+STEP_DURATION\s*:\s*float\s*=\s*([0-9.]+)", tw_text)
        if not dur_match or float(dur_match.group(1)) >= 0.18:
            errors.append("[Check 4] CombatTweenDirector STEP_DURATION must be < 0.18s")
        if "func skip_all(" not in tw_text:
            errors.append("[Check 4] CombatTweenDirector missing skip_all()")
    return errors


def _run_godot(godot_bin: str, xdg_root: Path, extra_args: List[str]) -> subprocess.CompletedProcess[str]:
    env = os.environ.copy()
    env["XDG_DATA_HOME"] = str(xdg_root / "data")
    env["XDG_CONFIG_HOME"] = str(xdg_root / "config")
    (xdg_root / "data").mkdir(parents=True, exist_ok=True)
    (xdg_root / "config").mkdir(parents=True, exist_ok=True)
    return subprocess.run(
        [godot_bin, "--headless", "--path", str(REPO_ROOT)] + extra_args,
        cwd=str(REPO_ROOT),
        env=env,
        capture_output=True,
        text=True,
        timeout=90,
        check=False,
    )


def _has_godot_errors(output: str) -> bool:
    for marker in ("SCRIPT ERROR:", "Parse Error:", "ERROR:"):
        if marker in output:
            return True
    return False


def check_5_godot_import_and_arena_boot(godot_bin: str | None, xdg_root: Path) -> List[str]:
    if not godot_bin:
        return ["[Check 5] Could not locate Godot 4.3+ binary (set GODOT_BIN or install godot)"]
    errors: List[str] = []
    imp = _run_godot(godot_bin, xdg_root, ["--import", "--quit"])
    imp_out = imp.stdout + "\n" + imp.stderr
    if imp.returncode != 0 or _has_godot_errors(imp_out):
        errors.append(f"[Check 5] Godot --import failed (exit {imp.returncode}): {imp_out.strip()}")
        return errors

    boot = _run_godot(
        godot_bin, xdg_root, ["scenes/main/phase1_combat_arena.tscn", "--quit-after", "5"]
    )
    boot_out = boot.stdout + "\n" + boot.stderr
    if boot.returncode != 0 or _has_godot_errors(boot_out):
        errors.append(
            f"[Check 5] phase1_combat_arena.tscn boot failed (exit {boot.returncode}): {boot_out.strip()}"
        )
    return errors


def check_6_phase1_godot_tests(godot_bin: str | None, xdg_root: Path) -> List[str]:
    if not godot_bin:
        return ["[Check 6] Skipped Godot headless tests: Godot binary not found"]
    errors: List[str] = []
    for rel_test in PHASE1_TESTS:
        if not (REPO_ROOT / rel_test).is_file():
            errors.append(f"[Check 6] Missing test script: {rel_test}")
            continue
        proc = _run_godot(godot_bin, xdg_root, ["-s", f"res://{rel_test}"])
        combined = proc.stdout + "\n" + proc.stderr
        if proc.returncode != 0 or "[PASS]" not in combined or _has_godot_errors(combined):
            errors.append(
                f"[Check 6] {rel_test} failed (exit {proc.returncode}): {combined.strip()}"
            )
    return errors


def main() -> int:
    godot_bin = find_godot_binary()
    all_errors: List[str] = []

    c1 = check_1_phase0_regression()
    all_errors.extend(c1)
    print(f"{'PASS' if not c1 else 'FAIL'} [Check 1/6] Phase 0 Zero-Regression Gate (verify_phase0.py)")

    c2 = check_2_gdscript_guardrails()
    all_errors.extend(c2)
    print(f"{'PASS' if not c2 else 'FAIL'} [Check 2/6] GDScript Guardrails (<=250 lines, static typing, zero-mouse, RNG)")

    c3 = check_3_phase1_assets_data_i18n()
    all_errors.extend(c3)
    print(f"{'PASS' if not c3 else 'FAIL'} [Check 3/6] Phase 1 Tile PNGs, Data Schemas & i18n Coverage")

    c4 = check_4_scenes_and_combat_contracts()
    all_errors.extend(c4)
    print(f"{'PASS' if not c4 else 'FAIL'} [Check 4/6] Phase 1 Scenes, 6-Skill Kit & Tween Director Contracts")

    with tempfile.TemporaryDirectory(prefix="gnol_p1_xdg_") as tmp_dir:
        xdg_root = Path(tmp_dir)
        c5 = check_5_godot_import_and_arena_boot(godot_bin, xdg_root)
        all_errors.extend(c5)
        print(f"{'PASS' if not c5 else 'FAIL'} [Check 5/6] Godot Headless Import & phase1_combat_arena.tscn Boot")

        c6 = check_6_phase1_godot_tests(godot_bin, xdg_root)
        all_errors.extend(c6)
        print(f"{'PASS' if not c6 else 'FAIL'} [Check 6/6] All 6 Phase 1 Headless Combat & E2E Arena Suites")

    if all_errors:
        print("\n" + "=" * 78, file=sys.stderr)
        print(f"PHASE 1 VERIFICATION FAILED ({len(all_errors)} issue(s)):", file=sys.stderr)
        print("=" * 78, file=sys.stderr)
        for err in all_errors:
            print(f"  - {err}", file=sys.stderr)
        return 1

    print("\nALL 6 PHASE 1 VERIFICATION CHECKS PASSED (0 errors).")
    return 0


if __name__ == "__main__":
    sys.exit(main())

#!/usr/bin/env python3
"""
GNOL Legacy — Phase 3 Automated Exit Gate & Contract Verification Suite
Standard-library Python 3 only (zero third-party pip dependencies).

Checks performed:
  1. Phase 2 Zero-Regression Gate: runs tools/verify_phase2.py (chains Phase 1 & Phase 0).
  2. GDScript Guardrails: <= 250 lines per scripts/**/*.gd, 100% static typing,
     zero ':=', zero mouse events, zero unseeded RNG, KEY_M reserved for Phase 4.
  3. Phase 3 Sprite PNGs, JSON Catalogs & i18n: IHDR pixel contracts, 45+ cosmetics
     across 9 slots, 20+ dye palettes across 4 finishes, 30+ furniture across 4 layers,
     default_hideout.json <= 4096 B, and 100% i18n coverage.
  4. Local Cloudflare Worker + D1 Harness: node --selftest & D1 SQLite schema check.
  5. Phase 3 Scenes Boot Cleanly: all 9 Phase 3 scenes boot with zero errors.
  6. Phase 3 Headless Godot Test Suites: all 6 Phase 3 test_*.gd suites pass.
"""

from __future__ import annotations

import json
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path
from typing import Dict, List, Set, Tuple

sys.path.insert(0, str(Path(__file__).resolve().parent))
import verify_phase0  # noqa: E402
import verify_phase1  # noqa: E402
import verify_phase2  # noqa: E402

REPO_ROOT = Path(__file__).resolve().parent.parent

REQUIRED_SLOTS: Set[str] = {
    "body", "hair", "hat", "armor", "cloak_wings", "weapon", "aura_vfx", "pet", "title_frame"
}
REQUIRED_FINISHES: Set[str] = {"matte", "metallic", "glow", "celestial"}
REQUIRED_FURNITURE_LAYERS: Set[str] = {"FLOOR_RUG", "SOLID_FURNITURE", "WALL_DECOR", "WARM_LIGHT"}
REQUIRED_P3T6_I18N: Tuple[str, ...] = (
    "HUD_MODE_HIDEOUT_VISIT",
    "PAUSE_BTN_HALL_OF_FAME",
    "HALL_GALLERY_TITLE",
    "HOF_MODAL_TITLE",
    "VISIT_HUD_BANNER",
    "VISIT_EMOTE_COZY_TEA",
    "VISIT_EMOTE_MASTER_TACTICIAN",
    "VISIT_EMOTE_FASHION_ICON",
    "VISIT_EMOTE_RELIC_CURATOR",
)

PHASE3_SCENES: List[str] = [
    "scenes/actors/paper_doll_actor.tscn",
    "scenes/ui/wardrobe_modal.tscn",
    "scenes/main/personal_hideout.tscn",
    "scenes/hideout/relic_pedestal.tscn",
    "scenes/hideout/trophy_mannequin.tscn",
    "scenes/ui/daily_run_terminal_modal.tscn",
    "scenes/main/hall_of_fame_gallery.tscn",
    "scenes/ui/hall_of_fame_modal.tscn",
    "scenes/ui/hideout_visit_hud.tscn",
]

PHASE3_TESTS: List[str] = [
    "scripts/tests/test_paper_doll_9slot.gd",
    "scripts/tests/test_wardrobe_transmog.gd",
    "scripts/tests/test_hideout_build.gd",
    "scripts/tests/test_hideout_serializer_budget.gd",
    "scripts/tests/test_daily_worker_e2e.gd",
    "scripts/tests/test_hall_of_fame_visiting.gd",
]


def check_1_phase2_regression() -> List[str]:
    proc = subprocess.run(
        [sys.executable, str(REPO_ROOT / "tools" / "verify_phase2.py")],
        cwd=str(REPO_ROOT),
        capture_output=True,
        text=True,
        check=False,
    )
    if proc.returncode != 0:
        detail = (proc.stderr or proc.stdout).strip()
        return [f"[Check 1] verify_phase2.py failed (exit {proc.returncode}): {detail}"]
    return []


def check_2_gdscript_guardrails() -> List[str]:
    errors = verify_phase2.check_2_gdscript_guardrails()
    im_path = REPO_ROOT / "scripts" / "autoload" / "input_manager.gd"
    if im_path.is_file():
        clean_im = verify_phase0.strip_gdscript_comments(im_path.read_text(encoding="utf-8"))
        m_lines = [ln.strip() for ln in clean_im.splitlines() if "KEY_M" in ln]
        if not m_lines or any("action_toggle_mute" not in ln for ln in m_lines):
            errors.append("[Check 2] input_manager.gd must bind KEY_M exclusively to action_toggle_mute")
    return errors


def _res_path_to_file(res_path: str) -> Path:
    rel = res_path[6:] if res_path.startswith("res://") else res_path
    return REPO_ROOT / rel


def _check_png_dir(rel_dir: str, min_count: int, allowed_dims: Set[Tuple[int, int]], errors: List[str]) -> None:
    d = REPO_ROOT / rel_dir
    if not d.is_dir():
        errors.append(f"[Check 3] Missing sprite directory: {rel_dir}")
        return
    pngs = sorted(d.glob("*.png"))
    if len(pngs) < min_count:
        errors.append(f"[Check 3] {rel_dir}: expected >= {min_count} PNGs, found {len(pngs)}")
    for p in pngs:
        try:
            dims = verify_phase0.read_png_dimensions(p)
            if dims not in allowed_dims:
                errors.append(f"[Check 3] {rel_dir}/{p.name}: dimensions {dims} not in {sorted(allowed_dims)}")
        except ValueError as exc:
            errors.append(f"[Check 3] {rel_dir}/{p.name}: invalid PNG ({exc})")


def check_3_phase3_assets_catalogs_and_i18n() -> List[str]:
    errors: List[str] = []
    _check_png_dir("assets/sprites/sheets", 36, {(256, 256)}, errors)
    _check_png_dir("assets/sprites/pets", 5, {(128, 128), (32, 32)}, errors)
    _check_png_dir("assets/sprites/frames", 5, {(32, 32)}, errors)
    _check_png_dir("assets/sprites/props", 30, {(64, 64)}, errors)

    i18n_keys, i18n_errs = verify_phase0.load_translation_keys()
    errors.extend(i18n_errs)
    for req_k in REQUIRED_P3T6_I18N:
        if req_k not in i18n_keys:
            errors.append(f"[Check 3] Missing required P3-T6 i18n key: {req_k!r}")

    # Cosmetics catalog (45+ across 9 slots)
    cos_path = REPO_ROOT / "data" / "cosmetics" / "cosmetics_catalog.json"
    cos_doc = json.loads(cos_path.read_text(encoding="utf-8"))
    if cos_doc.get("schema_version") != 1:
        errors.append("[Check 3] cosmetics_catalog.json: expected schema_version=1")
    cos_items = cos_doc.get("cosmetics", [])
    if len(cos_items) < 45:
        errors.append(f"[Check 3] cosmetics_catalog.json: expected >= 45 entries, got {len(cos_items)}")
    slot_counts: Dict[str, int] = {s: 0 for s in REQUIRED_SLOTS}
    seen_cos: Set[str] = set()
    for item in cos_items:
        cid = str(item.get("id", "")).strip()
        if not cid or cid in seen_cos:
            errors.append(f"[Check 3] cosmetics_catalog.json: invalid/duplicate id {cid!r}")
        seen_cos.add(cid)
        slot = str(item.get("slot", ""))
        if slot in slot_counts:
            slot_counts[slot] += 1
        sp = str(item.get("sprite_path", ""))
        if not sp or not _res_path_to_file(sp).is_file():
            errors.append(f"[Check 3] cosmetics_catalog.json {cid}: missing sprite {sp!r}")
        for kf in ("name_key", "desc_key"):
            kv = str(item.get(kf, "")).strip()
            if kv not in i18n_keys:
                errors.append(f"[Check 3] cosmetics_catalog.json {cid}.{kf}: missing i18n key {kv!r}")
    for slot, cnt in slot_counts.items():
        if cnt < 5:
            errors.append(f"[Check 3] cosmetics_catalog.json slot '{slot}': expected >= 5, got {cnt}")

    # Dye palettes (20+ across 4 finishes)
    dye_path = REPO_ROOT / "data" / "cosmetics" / "dye_palettes.json"
    dye_doc = json.loads(dye_path.read_text(encoding="utf-8"))
    if dye_doc.get("schema_version") != 1:
        errors.append("[Check 3] dye_palettes.json: expected schema_version=1")
    dye_items = dye_doc.get("dye_palettes", [])
    if len(dye_items) < 20:
        errors.append(f"[Check 3] dye_palettes.json: expected >= 20 entries, got {len(dye_items)}")
    fin_counts: Dict[str, int] = {f: 0 for f in REQUIRED_FINISHES}
    seen_dyes: Set[str] = set()
    for pal in dye_items:
        did = str(pal.get("id", "")).strip()
        if not did or did in seen_dyes:
            errors.append(f"[Check 3] dye_palettes.json: invalid/duplicate id {did!r}")
        seen_dyes.add(did)
        fin = str(pal.get("material_finish", "")).lower()
        if fin in fin_counts:
            fin_counts[fin] += 1
        for kf in ("name_key", "desc_key"):
            kv = str(pal.get(kf, "")).strip()
            if kv not in i18n_keys:
                errors.append(f"[Check 3] dye_palettes.json {did}.{kf}: missing i18n key {kv!r}")
    for fin, cnt in fin_counts.items():
        if cnt < 5:
            errors.append(f"[Check 3] dye_palettes.json finish '{fin}': expected >= 5, got {cnt}")

    # Furniture catalog (30+ across 4 layers)
    furn_path = REPO_ROOT / "data" / "hideout" / "furniture_catalog.json"
    furn_doc = json.loads(furn_path.read_text(encoding="utf-8"))
    if furn_doc.get("schema_version") != 1:
        errors.append("[Check 3] furniture_catalog.json: expected schema_version=1")
    furn_items = furn_doc.get("furniture", [])
    if len(furn_items) < 30:
        errors.append(f"[Check 3] furniture_catalog.json: expected >= 30 entries, got {len(furn_items)}")
    seen_furn: Set[str] = set()
    seen_codes: Set[str] = set()
    seen_layers: Set[str] = set()
    for f in furn_items:
        fid = str(f.get("id", "")).strip()
        sc = str(f.get("short_code", "")).strip()
        lyr = str(f.get("layer", "")).strip()
        if not fid or fid in seen_furn:
            errors.append(f"[Check 3] furniture_catalog.json: invalid/duplicate id {fid!r}")
        seen_furn.add(fid)
        if not (2 <= len(sc) <= 4) or sc in seen_codes:
            errors.append(f"[Check 3] furniture_catalog.json {fid}: invalid/duplicate short_code {sc!r}")
        seen_codes.add(sc)
        seen_layers.add(lyr)
        sp = str(f.get("sprite_path", ""))
        if not sp or not _res_path_to_file(sp).is_file():
            errors.append(f"[Check 3] furniture_catalog.json {fid}: missing sprite {sp!r}")
        for kf in ("name_key", "desc_key"):
            kv = str(f.get(kf, "")).strip()
            if kv not in i18n_keys:
                errors.append(f"[Check 3] furniture_catalog.json {fid}.{kf}: missing i18n key {kv!r}")
    missing_layers = sorted(REQUIRED_FURNITURE_LAYERS - seen_layers)
    if missing_layers:
        errors.append(f"[Check 3] furniture_catalog.json missing layers: {missing_layers}")

    def_path = REPO_ROOT / "data" / "hideout" / "default_hideout.json"
    def_doc = json.loads(def_path.read_text(encoding="utf-8"))
    if def_doc.get("schema_version") != 1:
        errors.append("[Check 3] default_hideout.json: expected schema_version=1")
    compact_bytes = len(json.dumps(def_doc, separators=(",", ":")).encode("utf-8"))
    if compact_bytes > 4096:
        errors.append(f"[Check 3] default_hideout.json compact UTF-8 size {compact_bytes} > 4096 B")
    return errors


def check_4_worker_and_d1_harness() -> List[str]:
    errors = verify_phase0.check_6_cloudflare_d1_sqlite()
    node_bin = shutil.which("node") or ("/usr/bin/node" if Path("/usr/bin/node").is_file() else None)
    if not node_bin:
        return errors + ["[Check 4] Could not locate Node.js binary"]
    proc = subprocess.run(
        [node_bin, "--experimental-strip-types", str(REPO_ROOT / "tools" / "local_worker_d1_harness.mjs"), "--selftest"],
        cwd=str(REPO_ROOT),
        capture_output=True,
        text=True,
        timeout=60,
        check=False,
    )
    if proc.returncode != 0 or "[PASS]" not in proc.stdout:
        detail = (proc.stderr or proc.stdout).strip()
        errors.append(f"[Check 4] local_worker_d1_harness.mjs --selftest failed (exit {proc.returncode}): {detail}")
    return errors


def check_5_phase3_scenes_boot(godot_bin: str | None, xdg_root: Path) -> List[str]:
    if not godot_bin:
        return ["[Check 5] Could not locate Godot 4.3+ binary"]
    errors: List[str] = []
    for rel_scene in PHASE3_SCENES:
        if not (REPO_ROOT / rel_scene).is_file():
            errors.append(f"[Check 5] Missing Phase 3 scene: {rel_scene}")
            continue
        boot = verify_phase1._run_godot(godot_bin, xdg_root, [rel_scene, "--quit-after", "5"])
        combined = boot.stdout + "\n" + boot.stderr
        if boot.returncode != 0 or verify_phase1._has_godot_errors(combined):
            errors.append(f"[Check 5] {rel_scene} boot failed (exit {boot.returncode}): {combined.strip()}")
    return errors


def check_6_phase3_godot_tests(godot_bin: str | None, xdg_root: Path) -> List[str]:
    if not godot_bin:
        return ["[Check 6] Skipped Godot headless tests: Godot binary not found"]
    errors: List[str] = []
    for rel_test in PHASE3_TESTS:
        if not (REPO_ROOT / rel_test).is_file():
            errors.append(f"[Check 6] Missing test script: {rel_test}")
            continue
        proc = verify_phase1._run_godot(godot_bin, xdg_root, ["-s", f"res://{rel_test}"])
        combined = proc.stdout + "\n" + proc.stderr
        if proc.returncode != 0 or "[PASS]" not in combined or verify_phase1._has_godot_errors(combined):
            errors.append(f"[Check 6] {rel_test} failed (exit {proc.returncode}): {combined.strip()}")
    return errors


def main() -> int:
    godot_bin = verify_phase1.find_godot_binary()
    all_errors: List[str] = []

    c1 = check_1_phase2_regression()
    all_errors.extend(c1)
    print(f"{'PASS' if not c1 else 'FAIL'} [Check 1/6] Phase 2, Phase 1 & Phase 0 Zero-Regression Gate")

    c2 = check_2_gdscript_guardrails()
    all_errors.extend(c2)
    print(f"{'PASS' if not c2 else 'FAIL'} [Check 2/6] GDScript Guardrails (<=250 lines, static typing, zero ':=', zero-mouse, RNG)")

    c3 = check_3_phase3_assets_catalogs_and_i18n()
    all_errors.extend(c3)
    print(f"{'PASS' if not c3 else 'FAIL'} [Check 3/6] Phase 3 Sprite PNGs, Catalogs (45/20/30+), Budget & i18n")

    c4 = check_4_worker_and_d1_harness()
    all_errors.extend(c4)
    print(f"{'PASS' if not c4 else 'FAIL'} [Check 4/6] Local Cloudflare Worker + D1 Harness (--selftest) & Schema")

    with tempfile.TemporaryDirectory(prefix="gnol_p3_xdg_") as tmp_dir:
        xdg_root = Path(tmp_dir)
        if godot_bin:
            imp = verify_phase1._run_godot(godot_bin, xdg_root, ["--import", "--quit"])
            imp_out = imp.stdout + "\n" + imp.stderr
            if imp.returncode != 0 or verify_phase1._has_godot_errors(imp_out):
                all_errors.append(f"[Check 5] Godot --import failed: {imp_out.strip()}")
        c5 = check_5_phase3_scenes_boot(godot_bin, xdg_root)
        all_errors.extend(c5)
        print(f"{'PASS' if not c5 else 'FAIL'} [Check 5/6] All {len(PHASE3_SCENES)} Phase 3 Scenes Boot Cleanly")

        c6 = check_6_phase3_godot_tests(godot_bin, xdg_root)
        all_errors.extend(c6)
        print(f"{'PASS' if not c6 else 'FAIL'} [Check 6/6] All {len(PHASE3_TESTS)} Phase 3 Headless Godot Test Suites")

    if all_errors:
        print("\n" + "=" * 78, file=sys.stderr)
        print(f"PHASE 3 VERIFICATION FAILED ({len(all_errors)} issue(s)):", file=sys.stderr)
        print("=" * 78, file=sys.stderr)
        for err in all_errors:
            print(f"  - {err}", file=sys.stderr)
        return 1

    print("\nALL 6 PHASE 3 VERIFICATION CHECKS PASSED (0 errors).")
    return 0


if __name__ == "__main__":
    sys.exit(main())

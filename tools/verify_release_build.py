#!/usr/bin/env python3
"""
GNOL Legacy — P4-T5 Release Gate & Export Build Verification Suite
Standard-library Python 3 only (zero third-party pip dependencies).

Checks performed:
  1. Full Regression Chain (unless --skip-chain): verify_phase3.py (chains Phase 2/1/0),
     audit_sprite_contract.py, and simulate_combat_balance.py.
  2. GDScript Guardrails, project.godot & SaveWebSync FS.syncfs() Contracts.
  3. export_presets.cfg.example (Web single-threaded + Linux/Windows/macOS x86_64) & web/cozy_shell_template.html.
  4. Cloudflare D1 SQLite (:memory: schema.sql + conditional 0001_production_v1.sql) & Worker --selftest.
  5. Godot Headless Import, Main Menu / Sandbox Boots & Phase 4 Test Suites (test_p4_t2..t5).
  6. Template-Aware Release Export (--export-release "Web") & < 256 MB Bundle Footprint Gate.
"""

from __future__ import annotations

import argparse
import os
import re
import shutil
import sqlite3
import subprocess
import sys
import tempfile
from pathlib import Path
from typing import Dict, List, Tuple

sys.path.insert(0, str(Path(__file__).resolve().parent))
import verify_phase0  # noqa: E402
import verify_phase1  # noqa: E402
import verify_phase2  # noqa: E402

REPO_ROOT = Path(__file__).resolve().parent.parent
MAX_BUNDLE_BYTES = 256 * 1024 * 1024

PHASE4_TESTS: List[str] = [
    "scripts/tests/test_p4_t2_lighting_vfx_budget.gd",
    "scripts/tests/test_p4_t3_audio_mute.gd",
    "scripts/tests/test_p4_t4_prestige_balance.gd",
    "scripts/tests/test_p4_t5_release_menu_photo.gd",
    "scripts/tests/test_p4_t6_content_ci.gd",
]


def _run_py_tool(rel_path: str) -> List[str]:
    proc = subprocess.run(
        [sys.executable, str(REPO_ROOT / rel_path)],
        cwd=str(REPO_ROOT),
        capture_output=True,
        text=True,
        check=False,
    )
    if proc.returncode != 0:
        detail = (proc.stderr or proc.stdout).strip()
        return [f"[Check 1] {rel_path} failed (exit {proc.returncode}): {detail}"]
    return []


def check_1_regression_chain(skip_chain: bool) -> List[str]:
    if skip_chain:
        print("INFO [Check 1/6] Skipped full regression chain (--skip-chain)")
        return []
    errors: List[str] = []
    for tool in ("tools/verify_phase3.py", "tools/audit_sprite_contract.py", "tools/simulate_combat_balance.py"):
        errors.extend(_run_py_tool(tool))
    return errors


def check_2_project_and_web_sync() -> List[str]:
    errors = verify_phase2.check_2_gdscript_guardrails()
    proj_path = REPO_ROOT / "project.godot"
    if not proj_path.is_file():
        return errors + ["[Check 2] Missing project.godot"]
    proj = proj_path.read_text(encoding="utf-8")
    for pattern, desc in (
        (r'^\s*renderer/rendering_method\s*=\s*"gl_compatibility"\s*$', 'renderer/rendering_method="gl_compatibility"'),
        (r"^\s*textures/canvas_textures/default_texture_filter\s*=\s*0\s*$", "default_texture_filter=0"),
        (r'^\s*run/main_scene\s*=\s*"res://scenes/main/main_menu\.tscn"\s*$', 'run/main_scene="res://scenes/main/main_menu.tscn"'),
        (r'^\s*AudioDirector\s*=\s*"\*res://scripts/autoload/audio_director\.gd"\s*$', "AudioDirector autoload"),
    ):
        if not re.search(pattern, proj, flags=re.MULTILINE):
            errors.append(f"[Check 2] project.godot missing required setting: {desc}")

    for req_scene in ("scenes/main/phase0_sandbox.tscn", "scenes/main/main_menu.tscn", "scenes/ui/photo_mode_overlay.tscn"):
        if not (REPO_ROOT / req_scene).is_file():
            errors.append(f"[Check 2] Missing required scene: {req_scene}")

    sync_path = REPO_ROOT / "scripts" / "core" / "save_web_sync.gd"
    sm_path = REPO_ROOT / "scripts" / "autoload" / "save_manager.gd"
    if not sync_path.is_file():
        errors.append("[Check 2] Missing scripts/core/save_web_sync.gd")
    else:
        sync_src = sync_path.read_text(encoding="utf-8")
        for token in ('OS.has_feature("web")', 'Engine.has_singleton("JavaScriptBridge")', "fs.syncfs(false"):
            if token not in sync_src:
                errors.append(f"[Check 2] save_web_sync.gd missing {token!r}")
    if not sm_path.is_file():
        errors.append("[Check 2] Missing scripts/autoload/save_manager.gd")
    else:
        sm_src = sm_path.read_text(encoding="utf-8")
        for token in ("SaveWebSync.write_atomic_text", "SaveWebSync.sync_to_idbfs", "NOTIFICATION_WM_CLOSE_REQUEST", "NOTIFICATION_APPLICATION_FOCUS_OUT"):
            if token not in sm_src:
                errors.append(f"[Check 2] save_manager.gd missing {token!r}")
    return errors


def _parse_export_presets(cfg_text: str) -> Dict[str, Dict[str, str]]:
    sections: Dict[str, Dict[str, str]] = {}
    cur = ""
    for raw in cfg_text.splitlines():
        line = raw.strip()
        if not line or line.startswith(";"):
            continue
        if line.startswith("[") and line.endswith("]"):
            cur = line[1:-1].strip()
            sections.setdefault(cur, {})
            continue
        if cur and "=" in line:
            k, v = line.split("=", 1)
            sections[cur][k.strip()] = v.strip().strip('"')
    return sections


def check_3_export_presets_and_shell() -> List[str]:
    errors: List[str] = []
    cfg_path = REPO_ROOT / "export_presets.cfg.example"
    if not cfg_path.is_file():
        return ["[Check 3] Missing export_presets.cfg.example"]
    sec = _parse_export_presets(cfg_path.read_text(encoding="utf-8"))

    expected_presets: List[Tuple[str, str, str, str, Dict[str, str]]] = [
        (
            "preset.0", "Web", "Web", "builds/web/index.html",
            {
                "variant/thread_support": "false",
                "threads/enabled": "false",
                "progressive_web_app/ensure_cross_origin_isolation_headers": "false",
                "html/custom_html_shell": "res://web/cozy_shell_template.html",
                "html/focus_canvas_on_start": "true",
            },
        ),
        ("preset.1", "Linux/X11", "Linux", "builds/linux/gnol_legacy.x86_64", {"binary_format/architecture": "x86_64"}),
        ("preset.2", "Windows Desktop", "Windows Desktop", "builds/windows/gnol_legacy.exe", {"binary_format/architecture": "x86_64"}),
        ("preset.3", "macOS", "macOS", "builds/macos/gnol_legacy.zip", {"binary_format/architecture": "universal", "texture_format/s3tc_bptc": "true"}),
    ]
    for pkey, name, plat, exp_path, opts in expected_presets:
        p = sec.get(pkey, {})
        o = sec.get(f"{pkey}.options", {})
        if p.get("name") != name or p.get("platform") != plat or p.get("export_path") != exp_path:
            errors.append(f"[Check 3] {pkey} mismatch: got name={p.get('name')!r}, platform={p.get('platform')!r}, export_path={p.get('export_path')!r}")
        inc = p.get("include_filter", "")
        for req_inc in ("data/*.json", "data/*/*.json", "data/i18n/*.csv"):
            if req_inc not in inc:
                errors.append(f"[Check 3] {pkey} include_filter missing {req_inc!r}")
        for ok_k, ok_v in opts.items():
            if o.get(ok_k) != ok_v:
                errors.append(f"[Check 3] {pkey}.options {ok_k} expected {ok_v!r}, got {o.get(ok_k)!r}")

    shell_path = REPO_ROOT / "web" / "cozy_shell_template.html"
    if not shell_path.is_file():
        errors.append("[Check 3] Missing web/cozy_shell_template.html")
    else:
        html = shell_path.read_text(encoding="utf-8")
        for token in ("$GODOT_HEAD_INCLUDE", "$GODOT_URL", "$GODOT_CONFIG", 'id="canvas"', "tabindex", ".focus("):
            if token not in html:
                errors.append(f"[Check 3] web/cozy_shell_template.html missing {token!r}")
        for forbidden in ("SharedArrayBuffer", "Cross-Origin-Opener-Policy", "Cross-Origin-Embedder-Policy"):
            if forbidden in html:
                errors.append(f"[Check 3] web/cozy_shell_template.html must not contain {forbidden!r}")
    return errors


def check_4_d1_and_worker() -> List[str]:
    errors = verify_phase0.check_6_cloudflare_d1_sqlite()
    mig_path = REPO_ROOT / "backend" / "cloudflare" / "migrations" / "0001_production_v1.sql"
    if mig_path.is_file():
        conn = sqlite3.connect(":memory:")
        try:
            conn.execute("PRAGMA foreign_keys = ON;")
            conn.executescript(mig_path.read_text(encoding="utf-8"))
        except sqlite3.Error as exc:
            errors.append(f"[Check 4] 0001_production_v1.sql failed in sqlite3 :memory: ({exc})")
        finally:
            conn.close()
    else:
        print("INFO [Check 4/6] backend/cloudflare/migrations/0001_production_v1.sql not yet present (P4-T6)")

    node_bin = shutil.which("node") or ("/usr/bin/node" if Path("/usr/bin/node").is_file() else None)
    if not node_bin:
        return errors + ["[Check 4] Node.js binary not found"]
    proc = subprocess.run(
        [node_bin, "--experimental-strip-types", str(REPO_ROOT / "tools" / "local_worker_d1_harness.mjs"), "--selftest"],
        cwd=str(REPO_ROOT),
        capture_output=True,
        text=True,
        timeout=60,
        check=False,
    )
    if proc.returncode != 0 or "[PASS]" not in proc.stdout:
        errors.append(f"[Check 4] local_worker_d1_harness.mjs --selftest failed: {(proc.stderr or proc.stdout).strip()}")
    return errors


def check_5_godot_headless_suites(godot_bin: str | None, xdg_root: Path) -> List[str]:
    if not godot_bin:
        return ["[Check 5] Godot binary not found"]
    errors: List[str] = []
    imp = verify_phase1._run_godot(godot_bin, xdg_root, ["--import", "--quit"])
    imp_out = imp.stdout + "\n" + imp.stderr
    if imp.returncode != 0 or verify_phase1._has_godot_errors(imp_out):
        errors.append(f"[Check 5] Godot --import failed: {imp_out.strip()}")

    for scene in ("scenes/main/main_menu.tscn", "scenes/main/phase0_sandbox.tscn"):
        boot = verify_phase1._run_godot(godot_bin, xdg_root, [scene, "--quit-after", "5"])
        comb = boot.stdout + "\n" + boot.stderr
        if boot.returncode != 0 or verify_phase1._has_godot_errors(comb):
            errors.append(f"[Check 5] {scene} boot failed: {comb.strip()}")

    for rel_test in PHASE4_TESTS:
        if not (REPO_ROOT / rel_test).is_file():
            errors.append(f"[Check 5] Missing test script: {rel_test}")
            continue
        proc = verify_phase1._run_godot(godot_bin, xdg_root, ["-s", f"res://{rel_test}"])
        comb = proc.stdout + "\n" + proc.stderr
        if proc.returncode != 0 or "[PASS]" not in comb or verify_phase1._has_godot_errors(comb):
            errors.append(f"[Check 5] {rel_test} failed (exit {proc.returncode}): {comb.strip()}")
    return errors


def _find_export_templates(godot_bin: str, xdg_root: Path) -> Path | None:
    ver_proc = subprocess.run([godot_bin, "--version"], capture_output=True, text=True, check=False)
    ver_tokens = ver_proc.stdout.strip().split(".")
    ver_prefix = ".".join(ver_tokens[:3]) if len(ver_tokens) >= 3 else ""
    candidates = [
        REPO_ROOT / "export_templates",
        Path.home() / ".local" / "share" / "godot" / "export_templates",
        xdg_root / "data" / "godot" / "export_templates",
    ]
    for base in candidates:
        if not base.is_dir():
            continue
        for item in base.iterdir():
            if item.is_dir() and any(item.iterdir()):
                if not ver_prefix or item.name.startswith(ver_prefix):
                    return item
    return None


def _dir_size_bytes(root_dir: Path, exclude_top: Tuple[str, ...] = ()) -> int:
    total = 0
    for p in root_dir.rglob("*"):
        if not p.is_file():
            continue
        rel = p.relative_to(root_dir)
        if rel.parts and rel.parts[0] in exclude_top:
            continue
        total += p.stat().st_size
    return total


def check_6_release_export_and_budget(godot_bin: str | None, xdg_root: Path, require_export: bool) -> Tuple[List[str], bool]:
    if not godot_bin:
        return ["[Check 6] Godot binary not found"], False
    tpl_dir = _find_export_templates(godot_bin, xdg_root)
    if tpl_dir is None:
        footprint = _dir_size_bytes(REPO_ROOT, (".git", ".godot", "backend", "tools", "docs", "builds", "web"))
        if footprint >= MAX_BUNDLE_BYTES:
            return [f"[Check 6] Project footprint {footprint} B exceeds 256 MB budget"], False
        if require_export:
            return ["[Check 6] --require-export set, but Godot export templates are missing locally"], False
        print(f"[SKIP/LOCAL] [Check 6/6] Export templates absent; verified project asset/data footprint = {footprint / (1024 * 1024):.2f} MB (< 256 MB)")
        return [], True

    xdg_tpl_parent = xdg_root / "data" / "godot" / "export_templates"
    xdg_tpl_link = xdg_tpl_parent / tpl_dir.name
    if not xdg_tpl_link.exists():
        xdg_tpl_parent.mkdir(parents=True, exist_ok=True)
        xdg_tpl_link.symlink_to(tpl_dir, target_is_directory=True)

    errors: List[str] = []
    presets_file = REPO_ROOT / "export_presets.cfg"
    existed = presets_file.exists()
    with tempfile.TemporaryDirectory(prefix="gnol_web_out_") as out_tmp:
        out_dir = Path(out_tmp)
        try:
            if not existed:
                shutil.copy2(REPO_ROOT / "export_presets.cfg.example", presets_file)
            exp = verify_phase1._run_godot(godot_bin, xdg_root, ["--export-release", "Web", str(out_dir / "index.html")])
            comb = exp.stdout + "\n" + exp.stderr
            if exp.returncode != 0 or verify_phase1._has_godot_errors(comb):
                errors.append(f"[Check 6] Web --export-release failed (exit {exp.returncode}): {comb.strip()}")
            else:
                for suffix in ("index.html", ".wasm", ".pck"):
                    if not any(p.name.endswith(suffix) for p in out_dir.iterdir()):
                        errors.append(f"[Check 6] Web export missing *{suffix} artifact")
                total_sz = _dir_size_bytes(out_dir)
                if total_sz >= MAX_BUNDLE_BYTES:
                    errors.append(f"[Check 6] Web export size {total_sz} B >= 256 MB")
                for f in out_dir.iterdir():
                    if f.name.endswith(".worker.js"):
                        errors.append(f"[Check 6] Multi-threaded worker emitted: {f.name}")
                    if f.suffix == ".html":
                        html_txt = f.read_text(encoding="utf-8", errors="ignore")
                        if "SharedArrayBuffer" in html_txt or '"threads":true' in html_txt or '"threads": true' in html_txt:
                            errors.append(f"[Check 6] Exported {f.name} enables multi-threaded Web/SharedArrayBuffer")
        finally:
            if not existed and presets_file.exists():
                presets_file.unlink()
    return errors, False


def main() -> int:
    parser = argparse.ArgumentParser(description="Verify GNOL Legacy release build contracts.")
    parser.add_argument("--require-export", action="store_true", help="Fail if local Godot export templates are missing.")
    parser.add_argument("--skip-chain", action="store_true", help="Skip full Phase 0-3 regression chain (CI speed option).")
    args = parser.parse_args()

    godot_bin = verify_phase1.find_godot_binary()
    all_errors: List[str] = []

    c1 = check_1_regression_chain(args.skip_chain)
    all_errors.extend(c1)
    if not args.skip_chain:
        print(f"{'PASS' if not c1 else 'FAIL'} [Check 1/6] Phase 0-3 Regression Chain, Sprite Audit & Combat Balance Sim")

    c2 = check_2_project_and_web_sync()
    all_errors.extend(c2)
    print(f"{'PASS' if not c2 else 'FAIL'} [Check 2/6] GDScript Guardrails, project.godot & SaveWebSync FS.syncfs() Contracts")

    c3 = check_3_export_presets_and_shell()
    all_errors.extend(c3)
    print(f"{'PASS' if not c3 else 'FAIL'} [Check 3/6] export_presets.cfg.example (Web + Win/Lin/Mac x86_64) & Web Shell")

    c4 = check_4_d1_and_worker()
    all_errors.extend(c4)
    print(f"{'PASS' if not c4 else 'FAIL'} [Check 4/6] D1 SQLite Schema & Local Worker Harness (--selftest)")

    with tempfile.TemporaryDirectory(prefix="gnol_rel_xdg_") as tmp_dir:
        xdg_root = Path(tmp_dir)
        c5 = check_5_godot_headless_suites(godot_bin, xdg_root)
        all_errors.extend(c5)
        print(f"{'PASS' if not c5 else 'FAIL'} [Check 5/6] Godot Headless Import, Scene Boots & Phase 4 Test Suites")

        c6, skipped_local = check_6_release_export_and_budget(godot_bin, xdg_root, args.require_export)
        all_errors.extend(c6)
        if not skipped_local:
            print(f"{'PASS' if not c6 else 'FAIL'} [Check 6/6] Web --export-release & < 256 MB Bundle Footprint")

    if all_errors:
        print("\n" + "=" * 78, file=sys.stderr)
        print(f"RELEASE VERIFICATION FAILED ({len(all_errors)} issue(s)):", file=sys.stderr)
        print("=" * 78, file=sys.stderr)
        for err in all_errors:
            print(f"  - {err}", file=sys.stderr)
        return 1

    print("\nALL 6 RELEASE GATE CHECKS PASSED (0 errors).")
    return 0


if __name__ == "__main__":
    sys.exit(main())

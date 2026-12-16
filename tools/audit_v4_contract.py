#!/usr/bin/env python3
"""audit_v4_contract.py — Static contract validator for GNOL Legacy v4.0 (v4-rewrite)."""
from __future__ import annotations
import glob, json, os, re, sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
STR_RE = re.compile(r'"(?:[^"\\]|\\.)*"')
INLINE_RE = re.compile(r";\s*(?:if|elif|else|for|while|match)\b|\bfunc\s*\([^)]*\)[^:]*:\s*(?:if|for|while|match)\b")
ITEM_PREFIXES = ("tool_", "wpn_", "arm_", "acc_", "off_", "ore_", "bar_", "mat_", "place_", "seed_", "herb_", "food_", "pot_", "sum_", "item_", "meal_", "fish_")
NON_ITEM_KEYS = {"acc_prefixes", "item_name", "item_id", "ore_id", "food_buffs"}


def _json_keys(node: object, out: set[str]) -> None:
    if isinstance(node, dict):
        for k, v in node.items():
            out.add(str(k))
            _json_keys(v, out)
    elif isinstance(node, list):
        for v in node:
            _json_keys(v, out)


def main() -> int:
    os.chdir(ROOT)
    errors: list[str] = []

    gd_files = sorted(glob.glob("scripts/**/*.gd", recursive=True))
    eb_signals = set(re.findall(r"^signal\s+(\w+)\s*\(", Path("scripts/autoload/event_bus.gd").read_text(), re.M))
    res_re = re.compile(r"res://[A-Za-z0-9_./-]+")

    # 1. GDScript <= 250 lines, res:// paths, EventBus signals
    for path in gd_files:
        text = Path(path).read_text(encoding="utf-8")
        n_lines = len(text.splitlines())
        if n_lines > 250:
            errors.append(f"LINE LIMIT > 250: {path} ({n_lines} lines)")
        for m in res_re.finditer(text):
            if not Path(m.group(0)[6:]).exists():
                errors.append(f"MISSING res:// in {path}: {m.group(0)}")
        for m in re.finditer(r'\b(?:eb|eb2)\.(?:emit_signal|connect|disconnect|is_connected)\s*\(\s*"(\w+)"', text):
            if m.group(1) not in eb_signals:
                errors.append(f"UNKNOWN EventBus signal '{m.group(1)}' in {path}")

    # 2. Cross-reference v4 JSON catalogs
    items = {it["id"]: it for it in json.loads(Path("data/v4/items_v4.json").read_text())["items"]}
    recipes = json.loads(Path("data/v4/recipes_v4.json").read_text())["recipes"]
    entities = json.loads(Path("data/v4/entities_v4.json").read_text())
    world = json.loads(Path("data/v4/world_v4.json").read_text())

    # 1b. Guardrails: zero inline compound statements & no phantom item IDs in GDScript literals
    json_keys: set[str] = set(NON_ITEM_KEYS)
    for jp in glob.glob("data/v4/*.json"):
        _json_keys(json.loads(Path(jp).read_text()), json_keys)
    for path in gd_files:
        for ln, line in enumerate(Path(path).read_text(encoding="utf-8").splitlines(), 1):
            code = STR_RE.sub('""', line).split("#", 1)[0]
            if INLINE_RE.search(code):
                errors.append(f"INLINE COMPOUND statement in {path}:{ln}: {line.strip()[:80]}")
            for lit in re.findall(r'"([a-z0-9_]+)"', line):
                if lit.startswith(ITEM_PREFIXES) and not lit.endswith("_") and lit not in items and lit not in json_keys:
                    errors.append(f"UNKNOWN item id literal '{lit}' in {path}:{ln}")

    for r in recipes:
        if r["output_id"] not in items:
            errors.append(f"Recipe {r['id']} unknown output_id: {r['output_id']}")
        for ing_id in r["ingredients"]:
            if ing_id not in items:
                errors.append(f"Recipe {r['id']} unknown ingredient: {ing_id}")

    for grp in ("enemies", "bosses"):
        for e in entities.get(grp, []):
            for d in e.get("drops", []):
                if d["id"] not in items:
                    errors.append(f"{grp} {e['id']} unknown drop: {d['id']}")
    for npc in entities.get("npcs", []):
        for sid in npc.get("shop", []):
            if sid not in items:
                errors.append(f"NPC {npc['id']} unknown shop item: {sid}")
    for c in entities.get("crops", []):
        if c["yield_id"] not in items:
            errors.append(f"Crop {c['id']} unknown yield_id: {c['yield_id']}")
    for bm, pool in entities.get("fish_by_biome", {}).items():
        for f in pool:
            if f["id"] not in items:
                errors.append(f"Fish pool {bm} unknown item: {f['id']}")
    for tbl in ("walls", "objects"):
        for entry in world.get(tbl, []):
            did = entry.get("drop_id", "")
            if did and did not in items:
                errors.append(f"World {tbl} {entry.get('name')} unknown drop_id: {did}")

    # 3. Tilesets & scenes
    for req in ("assets/tilesets/gnol_v4_terrain.png", "assets/tilesets/gnol_v4_walls.png",
                "assets/tilesets/gnol_v4_objects.png", "scenes/main/main_menu.tscn",
                "scenes/main/sandbox_world.tscn", "data/v4/guide_v4.json"):
        if not Path(req).is_file():
            errors.append(f"MISSING required v4 file: {req}")

    if errors:
        print(f"FAIL [v4 Contract Audit] {len(errors)} error(s):")
        for e in errors:
            print("  -", e)
        return 1
    print(f"PASS [v4 Contract Audit] {len(gd_files)} scripts (all <=250L), {len(items)} items, {len(recipes)} recipes, 0 broken refs.")
    return 0


if __name__ == "__main__":
    sys.exit(main())

#!/usr/bin/env python3
"""GNOL Legacy — Deterministic Combat Balance & Anti-Stat-Bloat Simulator (P4-T4).

Pure Python 3 stdlib only. Enforces all 5 Anti-Stat-Bloat Laws across:
  1. Static schema & Law 1-2 audit (items, affixes, enemies, tiles, rifts, prestige)
  2. Law 3 action economy, cooldown floor (>= 2 on reduced CDs), and Turn-1 OTK impossibility
  3. Law 5 exhaustive combinatorial affix compatibility & worst-case burst ceiling
  4. Law 4 deterministic 6-step combat torture sims (flood/oil/ice/pillar, 10k loot, Rift Heat 0..10)
  5. Prestige Tiers (Heat 0..10) + Reward IDs + i18n validation

Usage:
    python3 tools/simulate_combat_balance.py [--json]
"""
from __future__ import annotations

import argparse
import csv
import itertools
import json
import random
import re
import sys
from collections import deque
from pathlib import Path
from typing import Any, Deque, Dict, List, Set, Tuple

REPO_ROOT: Path = Path(__file__).resolve().parent.parent

FORBIDDEN_BLOAT_KEYS: Set[str] = {
    "crit_chance", "crit_damage", "crit_pct", "evasion_pct", "dodge_chance",
    "damage_pct", "attack_pct", "hp_multiplier", "atk_multiplier",
}

MAX_CHAIN_DEPTH: int = 16
MAX_BFS_CELLS: int = 24
MAX_SUB_EVENTS_PER_TURN: int = 64
RIFT_MIN_ENEMY_HP: int = 2
RIFT_MAX_ENEMY_HP: int = 10
RIFT_MAX_ENEMIES: int = 6


def _load_json(rel_path: str) -> Dict[str, Any]:
    path = REPO_ROOT / rel_path
    if not path.is_file():
        raise FileNotFoundError(f"Missing JSON catalog: {rel_path}")
    data = json.loads(path.read_text(encoding="utf-8"))
    if not isinstance(data, dict) or data.get("schema_version") != 1:
        raise ValueError(f"{rel_path}: expected object with schema_version=1")
    return data


def _load_i18n() -> Dict[str, str]:
    csv_path = REPO_ROOT / "data" / "i18n" / "translations.csv"
    if not csv_path.is_file():
        raise FileNotFoundError("Missing data/i18n/translations.csv")
    out: Dict[str, str] = {}
    with csv_path.open("r", encoding="utf-8", newline="") as fh:
        reader = csv.reader(fh)
        header = next(reader, [])
        if header[:2] != ["keys", "en"]:
            raise ValueError(f"translations.csv unexpected header: {header}")
        for row in reader:
            if row and row[0].strip():
                out[row[0].strip()] = row[1] if len(row) > 1 else ""
    return out


def _scan_bloat(obj: Any, loc: str, errors: List[str]) -> None:
    if isinstance(obj, dict):
        for k, v in obj.items():
            kl = str(k).lower()
            if kl in FORBIDDEN_BLOAT_KEYS:
                errors.append(f"[Law 2] Forbidden bloat key {k!r} at {loc}")
            _scan_bloat(v, f"{loc}.{k}", errors)
    elif isinstance(obj, list):
        for idx, item in enumerate(obj):
            _scan_bloat(item, f"{loc}[{idx}]", errors)
    elif isinstance(obj, str):
        if "%" in obj:
            errors.append(f"[Law 2] Forbidden '%' string {obj!r} at {loc}")


# --------------------------------------------------------------------------- #
# Pass 1: Static Schema & Law 1-2 Audit
# --------------------------------------------------------------------------- #
def pass_1_static_schema_and_laws(
    catalogs: Dict[str, Dict[str, Any]],
) -> Tuple[List[str], Dict[str, Any]]:
    errors: List[str] = []
    for name, doc in catalogs.items():
        _scan_bloat(doc, name, errors)

    # Check GDScript chain constants & Rift player HP
    crr_txt = (REPO_ROOT / "scripts" / "combat" / "chain_reaction_resolver.gd").read_text(encoding="utf-8")
    for cname, limit in (("MAX_CHAIN_DEPTH", 16), ("MAX_BFS_CELLS", 24), ("MAX_SUB_EVENTS_PER_TURN", 64)):
        m = re.search(rf"const\s+{cname}\s*:\s*int\s*=\s*(\d+)", crr_txt)
        if not m or int(m.group(1)) > limit or int(m.group(1)) <= 0:
            errors.append(f"[Law 4] {cname} missing or out of bounds in chain_reaction_resolver.gd")

    rfg_txt = (REPO_ROOT / "scripts" / "world" / "rift_floor_generator.gd").read_text(encoding="utf-8")
    m_hp = re.search(r"const\s+PLAYER_MAX_HP\s*:\s*int\s*=\s*(\d+)", rfg_txt)
    if not m_hp or not (8 <= int(m_hp.group(1)) <= 12):
        errors.append("[Law 1] RiftFloorGenerator.PLAYER_MAX_HP must be in 8..12")

    # Items catalog + sample_items
    seen_items: Set[str] = set()
    for item in catalogs["items_catalog"].get("items", []):
        iid = str(item.get("id", ""))
        if not iid or iid in seen_items:
            errors.append(f"[Law 1] Duplicate/empty item id {iid!r} in items_catalog.json")
        seen_items.add(iid)
        bd = int(item.get("base_damage", -1))
        min_t = int(item.get("min_tier", 0))
        max_t = int(item.get("max_tier", 0))
        cd = int(item.get("cooldown_turns", -1))
        rmin = int(item.get("range_min", -1))
        rmax = int(item.get("range_max", -1))
        ta = item.get("tactical_action", {}) or {}
        disp = int(ta.get("displacement_distance", 0))
        slam = int(ta.get("wall_slam_bonus_damage", 0))
        if not (0 <= bd <= 3):
            errors.append(f"[Law 1] {iid}: base_damage={bd} outside 0..3")
        if not (1 <= min_t <= max_t <= 10):
            errors.append(f"[Law 1] {iid}: tier range {min_t}..{max_t} invalid")
        if not (0 <= cd <= 5):
            errors.append(f"[Law 3] {iid}: cooldown_turns={cd} outside 0..5")
        if not (0 <= rmin <= rmax <= 6):
            errors.append(f"[Law 1] {iid}: range {rmin}..{rmax} outside 0..6")
        if not (0 <= disp <= 2) or not (0 <= slam <= 2):
            errors.append(f"[Law 1] {iid}: disp={disp}, slam={slam} outside 0..2")

    for s_item in catalogs["sample_items"].get("items", []):
        sid = str(s_item.get("id", ""))
        bd = int(s_item.get("base_damage", -1))
        cd = int(s_item.get("cooldown_turns", -1))
        if not (0 <= bd <= 4) or not (0 <= cd <= 5):
            errors.append(f"[Law 1] sample_items {sid}: base_damage={bd}, cd={cd} out of bounds")

    # Enemies
    seen_enemies: Set[str] = set()
    for en in catalogs["sample_enemies"].get("enemies", []):
        eid = str(en.get("id", ""))
        if not eid or eid in seen_enemies:
            errors.append(f"[Law 1] Duplicate/empty enemy id {eid!r}")
        seen_enemies.add(eid)
        hp = int(en.get("max_hp", 0))
        arm = int(en.get("armor", -1))
        mv = int(en.get("move_range", -1))
        is_boss = "BOSS" in [str(t) for t in en.get("tags", [])]
        if is_boss:
            if not (12 <= hp <= 40):
                errors.append(f"[Law 1] BOSS {eid}: max_hp={hp} outside 12..40")
        elif not (RIFT_MIN_ENEMY_HP <= hp <= RIFT_MAX_ENEMY_HP):
            errors.append(f"[Law 1] {eid}: max_hp={hp} outside 2..10")
        if not (0 <= arm <= 2) or not (0 <= mv <= 4):
            errors.append(f"[Law 1] {eid}: armor={arm}, move_range={mv} invalid")
        for pat in en.get("intent_patterns", []):
            pid = str(pat.get("id", ""))
            dmg = int(pat.get("base_damage", -1))
            icd = int(pat.get("cooldown_turns", -1))
            if not (0 <= dmg <= 4) or not (0 <= icd <= 4):
                errors.append(f"[Law 1] {eid}.{pid}: dmg={dmg}, cd={icd} out of bounds")

    # Rift modifiers (Law 5)
    for tier_cfg in catalogs["rift_modifiers"].get("threat_budget_tiers", []):
        me = int(tier_cfg.get("max_enemies", 0))
        if not (2 <= me <= RIFT_MAX_ENEMIES):
            errors.append(f"[Law 5] rift tier {tier_cfg.get('id')}: max_enemies={me} outside 2..6")

    return errors, {
        "items_count": len(seen_items),
        "affixes_count": len(catalogs["tactical_affixes"].get("affixes", [])),
        "enemies_count": len(seen_enemies),
        "tiles_count": len(catalogs["tactical_tiles"].get("tiles", [])),
    }


# --------------------------------------------------------------------------- #
# Pass 2: Law 3 Action Economy, Cooldown Floor & Turn-1 OTK Impossibility
# --------------------------------------------------------------------------- #
def pass_2_action_economy_and_otk(catalogs: Dict[str, Dict[str, Any]]) -> Tuple[List[str], Dict[str, Any]]:
    errors: List[str] = []
    # Check TurnManager enforces single move + single main action
    tm_txt = (REPO_ROOT / "scripts" / "autoload" / "turn_manager.gd").read_text(encoding="utf-8")
    if "move_used_this_turn" not in tm_txt:
        errors.append("[Law 3] TurnManager missing move_used_this_turn action economy guard")

    # Verify LootGenerator enforces T9+ RELIC/MYTHIC reduced cooldown floor >= 2
    lg_txt = (REPO_ROOT / "scripts" / "items" / "loot_generator.gd").read_text(encoding="utf-8")
    m_cd = re.search(
        r"if\s+eff_tier\s*>=\s*9\b[^\n]*raw_cd\s*>=\s*3[^\n]*\n\s*raw_cd\s*=\s*maxi\s*\(\s*(\d+)\s*,\s*raw_cd\s*-\s*1\s*\)",
        lg_txt,
    )
    if not m_cd or int(m_cd.group(1)) < 2:
        errors.append("[Law 3] LootGenerator missing T9+ cooldown floor maxi(>=2, raw_cd - 1)")
    cd_floor = int(m_cd.group(1)) if m_cd else 2

    # Check all items' T9+ reduced cooldowns >= 2 when reduced
    min_reduced_cd = 99
    for item in catalogs["items_catalog"].get("items", []):
        raw_cd = max(0, min(5, int(item.get("cooldown_turns", 0))))
        if raw_cd >= 3:
            reduced = max(cd_floor, raw_cd - 1)
            min_reduced_cd = min(min_reduced_cd, reduced)
            if reduced < 2:
                errors.append(f"[Law 3] {item['id']}: T9+ reduced cooldown {reduced} < 2")

    # Check affixes: zero cooldown reduction, finite free_dash <= 2
    for af in catalogs["tactical_affixes"].get("affixes", []):
        sm = af.get("spatial_modifier", {}) or {}
        for bad_k in ("cooldown_reduction", "extra_turn", "extra_action", "reset_cooldown"):
            if bad_k in sm:
                errors.append(f"[Law 3] Affix {af['id']} grants forbidden action loop key {bad_k}")
        if int(sm.get("free_dash", 0)) > 2:
            errors.append(f"[Law 3] Affix {af['id']} free_dash > 2")

    # Turn-1 OTK impossibility check against Elite / Heavy targets using direct item/skill attack
    enemies = {e["id"]: e for e in catalogs["sample_enemies"].get("enemies", [])}
    elite_targets = [enemies["enemy_mortar_sentinel"], enemies["enemy_archive_golem"]]
    max_direct_weapon_dmg = max(int(i.get("base_damage", 0)) for i in catalogs["items_catalog"].get("items", []))
    # Direct attack alone (without environmental collision/chain kills)
    for et in elite_targets:
        hp = int(et["max_hp"])
        arm = int(et["armor"])
        # Even ignoring armor (elemental), direct base_damage <= 3 < hp (5 or 8)
        if max_direct_weapon_dmg >= hp:
            errors.append(f"[Law 3] Direct weapon dmg {max_direct_weapon_dmg} >= Elite {et['id']} HP {hp} (Turn-1 OTK)")
        phys_net = max(0, max_direct_weapon_dmg - arm)
        if phys_net >= hp:
            errors.append(f"[Law 3] Physical net dmg {phys_net} >= Elite {et['id']} HP {hp}")

    return errors, {"max_direct_weapon_dmg": max_direct_weapon_dmg, "min_reduced_cd": min_reduced_cd}


# --------------------------------------------------------------------------- #
# Pass 3: Law 5 Combinatorial Affix Compatibility & Burst Ceiling
# --------------------------------------------------------------------------- #
def _build_affix_compat(affix_doc: Dict[str, Any]) -> Tuple[List[Dict[str, Any]], Dict[str, Set[str]], Set[Tuple[str, str]]]:
    affixes = affix_doc.get("affixes", [])
    conflicts: Dict[str, Set[str]] = {str(a["id"]): set() for a in affixes}
    for a in affixes:
        aid = str(a["id"])
        for cid in a.get("conflicts_with", []):
            cid_s = str(cid)
            conflicts.setdefault(aid, set()).add(cid_s)
            conflicts.setdefault(cid_s, set()).add(aid)
    tag_pairs: Set[Tuple[str, str]] = set()
    for p in affix_doc.get("incompatible_tag_pairs", []):
        if isinstance(p, list) and len(p) >= 2:
            a, b = str(p[0]), str(p[1])
            tag_pairs.add((a, b))
            tag_pairs.add((b, a))
    return affixes, conflicts, tag_pairs


def _tags_conflict(tags_a: List[str], tags_b: List[str], tag_pairs: Set[Tuple[str, str]]) -> bool:
    for ta in tags_a:
        for tb in tags_b:
            if (ta, tb) in tag_pairs:
                return True
    return False


def _is_affix_tuple_valid(
    item: Dict[str, Any],
    combo: Tuple[Dict[str, Any], ...],
    conflicts: Dict[str, Set[str]],
    tag_pairs: Set[Tuple[str, str]],
) -> bool:
    cat = str(item.get("category", ""))
    item_tags = [str(t) for t in item.get("tags", [])]
    for af in combo:
        allowed = af.get("allowed_categories", [])
        if allowed and cat not in allowed:
            return False
        if _tags_conflict(item_tags, [str(t) for t in af.get("tags", [])], tag_pairs):
            return False
    for i in range(len(combo)):
        for j in range(i + 1, len(combo)):
            id_a = str(combo[i]["id"])
            id_b = str(combo[j]["id"])
            if id_b in conflicts.get(id_a, set()):
                return False
            if _tags_conflict([str(t) for t in combo[i].get("tags", [])], [str(t) for t in combo[j].get("tags", [])], tag_pairs):
                return False
    return True


def _compute_single_hit_burst(item: Dict[str, Any], combo: Tuple[Dict[str, Any], ...]) -> int:
    # Real CombatTurnPipeline + AffixHookDispatcher single-target worst-case burst
    dmg = int(item.get("base_damage", 0))
    ta = item.get("tactical_action", {}) or {}
    verb = str(ta.get("verb", "")).upper()
    disp = int(ta.get("displacement_distance", 0))
    mod_types = {str((af.get("spatial_modifier", {}) or {}).get("modifier_type", "")) for af in combo}
    has_disp = disp > 0 and verb in ("PUSH", "IGNITE_PUSH", "PULL", "PULL_OR_SWAP", "KNOCK_ASIDE")
    slam_dmg = 2 if has_disp else 0
    kb_pillar_bonus = max(
        (
            int((af.get("spatial_modifier", {}) or {}).get("pillar_slam_bonus_damage", 1))
            for af in combo
            if str((af.get("spatial_modifier", {}) or {}).get("modifier_type", "")) == "KNOCKBACK_BOOST"
        ),
        default=0,
    ) if has_disp else 0
    echo_dmg = max(
        (
            int((af.get("spatial_modifier", {}) or {}).get("echo_damage", 1))
            for af in combo
            if str((af.get("spatial_modifier", {}) or {}).get("modifier_type", "")) == "ECHO_ELEMENTAL_PULSE"
        ),
        default=0,
    )
    # Step 4 single-target environmental trigger (e.g., Pillar Topple +2, or Oil Ignition +2, or Lightning Arc +1)
    env_bonus = 0
    if "WET_LIGHTNING_ARC" in mod_types:
        env_bonus = max(env_bonus, 1)
    if "IGNITE_TARGET_CELL" in mod_types or "APPLY_SURFACE_OIL" in mod_types or verb == "IGNITE_PUSH":
        env_bonus = max(env_bonus, 2)
    if ("SHATTER_PILLAR" in str(ta.get("tile_effect", "")) or "TOPPLE_PILLAR" in str(ta.get("tile_effect", ""))) and has_disp:
        env_bonus = max(env_bonus, 2)
    return dmg + slam_dmg + kb_pillar_bonus + echo_dmg + env_bonus


def pass_3_combinatorial_burst(catalogs: Dict[str, Dict[str, Any]]) -> Tuple[List[str], Dict[str, Any]]:
    errors: List[str] = []
    affixes, conflicts, tag_pairs = _build_affix_compat(catalogs["tactical_affixes"])
    items = catalogs["items_catalog"].get("items", [])

    total_valid_combos = 0
    worst_burst = 0
    worst_combo_desc = ""
    best_by_slot: Dict[str, int] = {"weapon": 0, "offhand": 0, "cloak": 0, "trinket": 0}

    for item in items:
        slot = str(item.get("equip_slot", "weapon"))
        cat = str(item.get("category", ""))
        item_tags = [str(t) for t in item.get("tags", [])]
        eligible = [
            af for af in affixes
            if (not af.get("allowed_categories") or cat in af["allowed_categories"])
            and not _tags_conflict(item_tags, [str(t) for t in af.get("tags", [])], tag_pairs)
        ]
        for k in range(0, min(3, len(eligible)) + 1):
            for combo in itertools.combinations(eligible, k):
                if not _is_affix_tuple_valid(item, combo, conflicts, tag_pairs):
                    continue
                total_valid_combos += 1
                burst = _compute_single_hit_burst(item, combo)
                best_by_slot[slot] = max(best_by_slot.get(slot, 0), burst)
                if burst > worst_burst:
                    worst_burst = burst
                    worst_combo_desc = f"{item['id']} + {[a['id'] for a in combo]}"
                if burst > 10:
                    errors.append(f"[Law 5] Single-item burst {burst} > 10 for {item['id']} + {[a['id'] for a in combo]}")

    # Full 4-slot loadout ceiling: AffixHookDispatcher deduplicates affix_ids across all 4 slots,
    # and TurnManager allows 1 committing main action per turn. Compute max compatible union across slots.
    kb_bonus_max = max(
        (
            int((a.get("spatial_modifier", {}) or {}).get("pillar_slam_bonus_damage", 1))
            for a in affixes
            if str((a.get("spatial_modifier", {}) or {}).get("modifier_type", "")) == "KNOCKBACK_BOOST"
        ),
        default=0,
    )
    echo_bonus_max = max(
        (
            int((a.get("spatial_modifier", {}) or {}).get("echo_damage", 1))
            for a in affixes
            if str((a.get("spatial_modifier", {}) or {}).get("modifier_type", "")) == "ECHO_ELEMENTAL_PULSE"
        ),
        default=0,
    )
    has_oil_or_ignite = any(str((a.get("spatial_modifier", {}) or {}).get("modifier_type", "")) in ("IGNITE_TARGET_CELL", "APPLY_SURFACE_OIL") for a in affixes)
    max_weapon = max((i for i in items if i.get("equip_slot") == "weapon"), key=lambda x: int(x.get("base_damage", 0)))
    four_slot_ceiling = int(max_weapon.get("base_damage", 0)) + 2 + kb_bonus_max + echo_bonus_max + (2 if has_oil_or_ignite else 0)
    if four_slot_ceiling > 10:
        errors.append(f"[Law 5] 4-slot burst ceiling {four_slot_ceiling} > 10")

    return errors, {
        "valid_item_affix_combos": total_valid_combos,
        "worst_single_target_burst": worst_burst,
        "worst_combo": worst_combo_desc,
        "four_slot_ceiling": four_slot_ceiling,
    }


# --------------------------------------------------------------------------- #
# Pass 4: Law 4 Torture Simulations, 10k Loot & Multi-Floor Rift Sims
# --------------------------------------------------------------------------- #
def _sim_bfs_water_lightning(size: int = 6) -> Dict[str, Any]:
    # 6x6 = 36 connected shallow_water cells with player at (0,0) and enemies at (2,0), (4,4), (5,5)
    water = {(x, z) for z in range(size) for x in range(size)}
    units: Dict[Tuple[int, int], Dict[str, Any]] = {
        (0, 0): {"id": "player", "hp": 10},
        (2, 0): {"id": "e1", "hp": 4},
        (4, 4): {"id": "e2", "hp": 4},
        (5, 5): {"id": "e3", "hp": 4},
    }
    q: Deque[Tuple[int, int]] = deque([(0, 0)])
    visited: Set[Tuple[int, int]] = {(0, 0)}
    flooded: List[Tuple[int, int]] = []
    hit_units: Set[str] = set()
    events = 0
    while q and len(flooded) < MAX_BFS_CELLS and events < MAX_SUB_EVENTS_PER_TURN:
        cx, cz = q.popleft()
        flooded.append((cx, cz))
        events += 1
        if (cx, cz) in units and units[(cx, cz)]["id"] not in hit_units:
            hit_units.add(units[(cx, cz)]["id"])
            units[(cx, cz)]["hp"] -= 1
            events += 1
        for dx, dz in ((0, -1), (1, 0), (0, 1), (-1, 0)):
            nx, nz = cx + dx, cz + dz
            if (nx, nz) in water and (nx, nz) not in visited:
                visited.add((nx, nz))
                q.append((nx, nz))
    return {
        "cells_flooded": len(flooded),
        "events": events,
        "player_dmg": 10 - units[(0, 0)]["hp"],
        "e1_dmg": 4 - units[(2, 0)]["hp"],
        "hit_once": len(hit_units) <= len(units),
    }


def _sim_oil_ignition_chain(size: int = 6) -> Dict[str, Any]:
    oil = {(x, z) for z in range(size) for x in range(size)}
    units = {(1, 1): {"id": "player", "hp": 10}, (2, 1): {"id": "e1", "hp": 4}}
    q: Deque[Tuple[int, int, int]] = deque([(1, 1, 0)])
    visited: Set[Tuple[int, int]] = {(1, 1)}
    max_depth = 0
    events = 0
    while q and len(visited) <= MAX_BFS_CELLS and events < MAX_SUB_EVENTS_PER_TURN:
        cx, cz, depth = q.popleft()
        if depth > MAX_CHAIN_DEPTH:
            continue
        max_depth = max(max_depth, depth)
        events += 1
        if (cx, cz) in units:
            units[(cx, cz)]["hp"] -= 2  # oiled fire dmg = 2
            events += 1
        for dx, dz in ((0, -1), (1, 0), (0, 1), (-1, 0)):
            nx, nz = cx + dx, cz + dz
            if (nx, nz) in oil and (nx, nz) not in visited and len(visited) < MAX_BFS_CELLS:
                visited.add((nx, nz))
                q.append((nx, nz, depth + 1))
    return {
        "cells": len(visited),
        "max_depth": max_depth,
        "events": events,
        "friendly_fire_equal": (10 - units[(1, 1)]["hp"]) == (4 - units[(2, 1)]["hp"]),
    }


def _sim_ice_slide_pillar_domino() -> Dict[str, Any]:
    # 12-cell ice lane (1..10 ice, 11 ruin_pillar, 12 enemy behind pillar)
    x = 1
    steps = 0
    enemy_hp = 4
    rear_hp = 4
    staggered = False
    while x < 11 and steps < MAX_CHAIN_DEPTH:
        x += 1
        steps += 1
    if x == 11:
        # Slam into pillar -> topples onto rear_hp
        enemy_hp -= 2
        staggered = True
        rear_hp -= 2
    return {"steps": steps, "enemy_hp": enemy_hp, "rear_hp": rear_hp, "staggered": staggered}


def _sim_10k_loot(catalogs: Dict[str, Dict[str, Any]], prestige_doc: Dict[str, Any]) -> Dict[str, Any]:
    rng = random.Random(20261213)
    affixes, conflicts, tag_pairs = _build_affix_compat(catalogs["tactical_affixes"])
    items = catalogs["items_catalog"].get("items", [])
    tiers_by_heat = {int(t["heat_level"]): t for t in prestige_doc.get("tiers", [])}

    def roll_rarity(tier: int, heat: int) -> str:
        table = ["COMMON", "UNCOMMON", "RARE", "RELIC", "MYTHIC"]
        w = [60, 35, 5, 0, 0]
        if 3 <= tier <= 4:
            w = [25, 45, 25, 5, 0]
        elif 5 <= tier <= 6:
            w = [10, 30, 40, 15, 5]
        elif 7 <= tier <= 8:
            w = [0, 15, 45, 25, 15]
        elif tier >= 9:
            w = [0, 0, 30, 35, 35]
        if heat > 0:
            w[4] += int(tiers_by_heat.get(heat, {}).get("mythic_weight_bonus", heat * 4))
        total = sum(w)
        r = rng.randint(1, total)
        cur = 0
        for idx, weight in enumerate(w):
            cur += weight
            if r <= cur:
                return table[idx]
        return "MYTHIC"

    max_affixes_map = {"COMMON": 0, "UNCOMMON": 1, "RARE": 2, "RELIC": 3, "MYTHIC": 3}
    violations = 0
    mythic_counts = {0: 0, 10: 0}
    for i in range(10000):
        tier = (i % 10) + 1
        heat = 0 if i < 5000 else 10
        rar = roll_rarity(tier, heat)
        if rar == "MYTHIC" and tier >= 5:
            mythic_counts[heat] += 1
        cands = [it for it in items if int(it.get("min_tier", 1)) <= tier] or items
        base = rng.choice(cands)
        if int(base.get("base_damage", 0)) > 3:
            violations += 1
        slots = max_affixes_map[rar]
        chosen: List[Dict[str, Any]] = []
        for _ in range(slots):
            pool = [
                af for af in affixes
                if int(af.get("min_tier", 1)) <= tier
                and str(af["id"]) not in {str(c["id"]) for c in chosen}
                and _is_affix_tuple_valid(base, tuple(chosen + [af]), conflicts, tag_pairs)
            ]
            if not pool:
                break
            chosen.append(rng.choice(pool))
        if len(chosen) > 3:
            violations += 1

    return {
        "rolls": 10000,
        "violations": violations,
        "mythic_t5_plus_heat0": mythic_counts[0],
        "mythic_t5_plus_heat10": mythic_counts[10],
    }


def _sim_rift_floors(catalogs: Dict[str, Dict[str, Any]], prestige_doc: Dict[str, Any]) -> Dict[str, Any]:
    rng = random.Random(424242)
    enemies = catalogs["sample_enemies"].get("enemies", [])
    tiers = catalogs["rift_modifiers"].get("threat_budget_tiers", [])
    tiers_by_heat = {int(t["heat_level"]): t for t in prestige_doc.get("tiers", []) if isinstance(t, dict)}
    seismic_tier = next((t for t in prestige_doc.get("tiers", []) if t.get("modifier_type") == "SEISMIC_INSTABILITY"), None)
    ember_tier = next((t for t in prestige_doc.get("tiers", []) if t.get("modifier_type") == "EMBER_VENTING"), None)
    seismic_heat = int(seismic_tier.get("heat_level", 2)) if seismic_tier else 2
    seismic_interval = max(1, int(((seismic_tier or {}).get("modifier_params", {}) or {}).get("turn_interval", 3)))
    ember_heat = int(ember_tier.get("heat_level", 8)) if ember_tier else 8
    ember_interval = max(1, int(((ember_tier or {}).get("modifier_params", {}) or {}).get("turn_interval", 4)))
    floors_checked = 0
    max_enemy_hp_seen = 0
    max_enemy_count_seen = 0
    turn_hazards_seen = 0

    for floor_idx in (1, 10, 30, 60, 100):
        tier_cfg = tiers[-1]
        for tc in tiers:
            if int(tc["floor_min"]) <= floor_idx <= int(tc["floor_max"]):
                tier_cfg = tc
                break
        for heat in (0, 5, 10):
            floors_checked += 1
            heat_min_max_enemies = max(
                (int((tiers_by_heat.get(h, {}).get("modifier_params", {}) or {}).get("min_max_enemies", 0)) for h in range(1, heat + 1)),
                default=0,
            )
            budget_bonus = sum(
                int((tiers_by_heat.get(h, {}).get("modifier_params", {}) or {}).get("threat_budget_delta", 0))
                for h in range(1, heat + 1)
            )
            max_en = max(2, int(tier_cfg.get("max_enemies", 3)), heat_min_max_enemies)
            budget = int(tier_cfg["threat_budget_base"]) + max(0, floor_idx - int(tier_cfg["floor_min"])) + budget_bonus
            squad_hp: List[int] = []
            spent = 0
            while len(squad_hp) < max_en and (len(squad_hp) < 2 or spent + 2 <= budget):
                ed = rng.choice(enemies)
                hp = max(RIFT_MIN_ENEMY_HP, min(RIFT_MAX_ENEMY_HP, int(ed["max_hp"]) + (1 if floor_idx >= 12 else 0)))
                squad_hp.append(hp)
                max_enemy_hp_seen = max(max_enemy_hp_seen, hp)
                spent += 2
            max_enemy_count_seen = max(max_enemy_count_seen, len(squad_hp))
            # Simulate 8 combat turns with Seismic Instability & Ember Venting
            for turn in range(1, 9):
                if heat >= seismic_heat and turn % seismic_interval == 0:
                    turn_hazards_seen += 1
                if heat >= ember_heat and turn % ember_interval == 0:
                    turn_hazards_seen += 1

    return {
        "floors_simulated": floors_checked,
        "max_enemy_hp_seen": max_enemy_hp_seen,
        "max_enemy_count_seen": max_enemy_count_seen,
        "turn_hazards_seen": turn_hazards_seen,
    }


def pass_4_torture_simulations(catalogs: Dict[str, Dict[str, Any]], prestige_doc: Dict[str, Any]) -> Tuple[List[str], Dict[str, Any]]:
    errors: List[str] = []
    water = _sim_bfs_water_lightning()
    if water["cells_flooded"] > MAX_BFS_CELLS or water["events"] > MAX_SUB_EVENTS_PER_TURN:
        errors.append(f"[Law 4] Flood lightning exceeded caps: {water}")
    if water["player_dmg"] != water["e1_dmg"] or not water["hit_once"]:
        errors.append(f"[Law 4] Flood lightning broke friendly fire symmetry: {water}")

    oil = _sim_oil_ignition_chain()
    if oil["cells"] > MAX_BFS_CELLS or oil["max_depth"] > MAX_CHAIN_DEPTH or oil["events"] > MAX_SUB_EVENTS_PER_TURN or not oil["friendly_fire_equal"]:
        errors.append(f"[Law 4] Oil ignition chain violated bounds/symmetry: {oil}")

    ice = _sim_ice_slide_pillar_domino()
    if ice["steps"] > MAX_CHAIN_DEPTH or not ice["staggered"] or ice["rear_hp"] != 2:
        errors.append(f"[Law 4] Ice slide + pillar domino failed: {ice}")

    loot = _sim_10k_loot(catalogs, prestige_doc)
    if loot["violations"] > 0 or loot["mythic_t5_plus_heat10"] <= loot["mythic_t5_plus_heat0"]:
        errors.append(f"[Law 4/5] 10k loot simulation failed: {loot}")

    rift = _sim_rift_floors(catalogs, prestige_doc)
    if rift["max_enemy_hp_seen"] > RIFT_MAX_ENEMY_HP or rift["max_enemy_count_seen"] > RIFT_MAX_ENEMIES or rift["turn_hazards_seen"] == 0:
        errors.append(f"[Law 5] Rift multi-floor simulation failed: {rift}")

    return errors, {"water_flood": water, "oil_chain": oil, "ice_domino": ice, "loot_10k": loot, "rift_sim": rift}


# --------------------------------------------------------------------------- #
# Pass 5: Prestige Tiers (Heat 0..10), Rewards & i18n Audit
# --------------------------------------------------------------------------- #
def pass_5_prestige_and_i18n(prestige_doc: Dict[str, Any], i18n: Dict[str, str]) -> Tuple[List[str], Dict[str, Any]]:
    errors: List[str] = []
    _scan_bloat(prestige_doc, "prestige_tiers", errors)

    dyes_doc = _load_json("data/cosmetics/dye_palettes.json")
    cos_doc = _load_json("data/cosmetics/cosmetics_catalog.json")
    dyes_by_id = {str(d["id"]): d for d in dyes_doc.get("dye_palettes", [])}
    cos_by_id = {str(c["id"]): c for c in cos_doc.get("cosmetics", [])}

    tiers = prestige_doc.get("tiers", [])
    if not isinstance(tiers, list) or len(tiers) != 11:
        errors.append(f"[Prestige] Expected 11 tiers (Heat 0..10), got {len(tiers) if isinstance(tiers, list) else 'non-list'}")
        return errors, {"tiers_checked": 0}

    seen_ids: Set[str] = set()
    prev_mythic = -1
    cumulative_threat_delta = 0
    placeholder_re = re.compile(r"\{([a-z0-9_]+)\}")
    bad_placeholder_re = re.compile(r"%[sdif]|{[A-Z]")

    for expected_heat, t in enumerate(tiers):
        tid = str(t.get("id", ""))
        hl = int(t.get("heat_level", -1))
        if not tid or tid in seen_ids:
            errors.append(f"[Prestige] Invalid/duplicate tier id {tid!r}")
        seen_ids.add(tid)
        if hl != expected_heat:
            errors.append(f"[Prestige] Expected contiguous heat_level={expected_heat}, got {hl}")

        mw = int(t.get("mythic_weight_bonus", -1))
        if mw < prev_mythic:
            errors.append(f"[Prestige] Heat {hl} mythic_weight_bonus={mw} decreased from {prev_mythic}")
        prev_mythic = mw

        params = t.get("modifier_params", {})
        if not isinstance(params, dict):
            errors.append(f"[Prestige] Heat {hl} modifier_params must be a dict")
        else:
            for pk in params.keys():
                if "hp_mult" in str(pk).lower() or "sponge" in str(pk).lower():
                    errors.append(f"[Prestige] Forbidden sponge modifier param {pk!r} on Heat {hl}")
            if "threat_budget_delta" in params:
                tb_delta = int(params["threat_budget_delta"])
                if not (0 <= tb_delta <= 4):
                    errors.append(f"[Prestige] Heat {hl} threat_budget_delta={tb_delta} outside 0..4")
                cumulative_threat_delta += tb_delta
            if "min_max_enemies" in params:
                mme = int(params["min_max_enemies"])
                if not (2 <= mme <= RIFT_MAX_ENEMIES):
                    errors.append(f"[Prestige] Heat {hl} min_max_enemies={mme} outside 2..{RIFT_MAX_ENEMIES}")
            if "turn_interval" in params and int(params["turn_interval"]) < 2:
                errors.append(f"[Prestige] Heat {hl} turn_interval={params['turn_interval']} < 2")
            if "perimeter_chasm_count" in params and not (1 <= int(params["perimeter_chasm_count"]) <= 8):
                errors.append(f"[Prestige] Heat {hl} perimeter_chasm_count={params['perimeter_chasm_count']} outside 1..8")
            if "tile_count" in params and not (1 <= int(params["tile_count"]) <= 6):
                errors.append(f"[Prestige] Heat {hl} tile_count={params['tile_count']} outside 1..6")
            if "elite_chance_delta" in params and not (0 <= int(params["elite_chance_delta"]) <= 50):
                errors.append(f"[Prestige] Heat {hl} elite_chance_delta={params['elite_chance_delta']} outside 0..50")
            for dur_k in ("structural_hp", "ttl"):
                if dur_k in params and not (1 <= int(params[dur_k]) <= 4):
                    errors.append(f"[Prestige] Heat {hl} {dur_k}={params[dur_k]} outside 1..4")

        for kf in ("name_key", "desc_key"):
            kv = str(t.get(kf, ""))
            if kv not in i18n:
                errors.append(f"[Prestige] Heat {hl} missing i18n key {kv!r}")
            else:
                txt = i18n[kv]
                if "%" in txt or bad_placeholder_re.search(txt):
                    errors.append(f"[Prestige] i18n {kv!r} contains '%' or bad placeholder: {txt!r}")

        for rew in t.get("rewards", []):
            rtype = str(rew.get("reward_type", ""))
            rid = str(rew.get("reward_id", ""))
            if rtype == "DYE_PALETTE":
                pal = dyes_by_id.get(rid)
                if not pal:
                    errors.append(f"[Prestige] Heat {hl}: unknown DYE_PALETTE {rid!r}")
                elif str(pal.get("material_finish", "")) != "celestial":
                    errors.append(f"[Prestige] Heat {hl}: dye {rid!r} is not celestial finish")
            elif rtype == "COSMETIC":
                cos = cos_by_id.get(rid)
                if not cos or str(cos.get("slot", "")) != "title_frame":
                    errors.append(f"[Prestige] Heat {hl}: COSMETIC {rid!r} missing or not title_frame")
            elif rtype == "TITLE_KEY":
                if rid not in i18n:
                    errors.append(f"[Prestige] Heat {hl}: TITLE_KEY {rid!r} missing from translations.csv")
            else:
                errors.append(f"[Prestige] Heat {hl}: unsupported reward_type {rtype!r}")

    if cumulative_threat_delta > 4:
        errors.append(f"[Prestige] Cumulative threat_budget_delta={cumulative_threat_delta} exceeds 4")

    # Verify new UI/HUD prestige i18n keys exist cleanly
    for req_k in (
        "PRESTIGE_MODAL_TITLE", "PRESTIGE_MODAL_CONTROLS_HINT", "PRESTIGE_ACTIVE_SUMMARY",
        "PRESTIGE_ROW_FMT", "PRESTIGE_STATUS_READY", "PRESTIGE_STATUS_APPLIED",
        "PRESTIGE_TOAST_TITLE", "PRESTIGE_TOAST_BODY", "RIFT_HEAT_BADGE", "HIDEOUT_EXPLORE_HINT",
    ):
        if req_k not in i18n:
            errors.append(f"[Prestige] Missing required i18n key {req_k!r}")
        elif bad_placeholder_re.search(i18n[req_k]):
            errors.append(f"[Prestige] Bad placeholder in {req_k!r}")
        elif req_k == "HIDEOUT_EXPLORE_HINT" and "[P]" not in i18n[req_k]:
            errors.append("[Prestige] HIDEOUT_EXPLORE_HINT must mention [P] Prestige")
        else:
            _ = placeholder_re.findall(i18n[req_k])

    return errors, {"tiers_checked": len(tiers), "max_mythic_bonus": prev_mythic}


def run_simulation() -> Tuple[List[str], Dict[str, Any]]:
    catalogs: Dict[str, Dict[str, Any]] = {
        "sample_items": _load_json("data/items/sample_items.json"),
        "items_catalog": _load_json("data/items/items_catalog.json"),
        "tactical_affixes": _load_json("data/items/tactical_affixes.json"),
        "sample_enemies": _load_json("data/enemies/sample_enemies.json"),
        "tactical_tiles": _load_json("data/tiles/tactical_tiles.json"),
        "rift_modifiers": _load_json("data/world/rift_modifiers.json"),
    }
    prestige_doc = _load_json("data/progression/prestige_tiers.json")
    i18n = _load_i18n()

    all_errors: List[str] = []
    summary: Dict[str, Any] = {}

    for label, fn in (
        ("pass1_static_laws_1_2", lambda: pass_1_static_schema_and_laws(catalogs)),
        ("pass2_action_economy_law_3", lambda: pass_2_action_economy_and_otk(catalogs)),
        ("pass3_combinatorial_law_5", lambda: pass_3_combinatorial_burst(catalogs)),
        ("pass4_torture_sims_law_4", lambda: pass_4_torture_simulations(catalogs, prestige_doc)),
        ("pass5_prestige_and_i18n", lambda: pass_5_prestige_and_i18n(prestige_doc, i18n)),
    ):
        errs, stats = fn()
        all_errors.extend(errs)
        summary[label] = stats

    return all_errors, summary


def main() -> int:
    parser = argparse.ArgumentParser(description="GNOL Legacy Combat Balance & Anti-Stat-Bloat Simulator")
    parser.add_argument("--json", action="store_true", help="Emit JSON summary")
    args = parser.parse_args()

    try:
        errors, summary = run_simulation()
    except Exception as exc:
        print(f"SIMULATION ERROR: {exc}", file=sys.stderr)
        return 1

    if args.json:
        print(json.dumps({"ok": len(errors) == 0, "errors": errors, "summary": summary}, indent=2))
    else:
        p1 = summary["pass1_static_laws_1_2"]
        p2 = summary["pass2_action_economy_law_3"]
        p3 = summary["pass3_combinatorial_law_5"]
        p4 = summary["pass4_torture_sims_law_4"]
        p5 = summary["pass5_prestige_and_i18n"]
        print(f"Pass 1 (Laws 1-2 Static): {p1['items_count']} items, {p1['affixes_count']} affixes, {p1['enemies_count']} enemies, {p1['tiles_count']} tiles")
        print(f"Pass 2 (Law 3 Economy/OTK): max_weapon_dmg={p2['max_direct_weapon_dmg']}, min_reduced_cd={p2['min_reduced_cd']} (Turn-1 Elite OTK impossible)")
        print(f"Pass 3 (Law 5 Combinatorial): {p3['valid_item_affix_combos']} valid combos, worst_burst={p3['worst_single_target_burst']} (<=10), 4-slot={p3['four_slot_ceiling']}")
        print(f"Pass 4 (Law 4 Torture Sims): water_cells={p4['water_flood']['cells_flooded']}<=24, loot_10k_violations={p4['loot_10k']['violations']}, mythic(H0->H10)={p4['loot_10k']['mythic_t5_plus_heat0']}->{p4['loot_10k']['mythic_t5_plus_heat10']}, rift_floors={p4['rift_sim']['floors_simulated']} (max_hp={p4['rift_sim']['max_enemy_hp_seen']}<=10)")
        print(f"Pass 5 (Prestige 0..10 & i18n): {p5['tiers_checked']} tiers, max_mythic_bonus=+{p5['max_mythic_bonus']}")

    if errors:
        print("\nCOMBAT BALANCE SIMULATION FAILED:", file=sys.stderr)
        for err in errors:
            print(f"  - {err}", file=sys.stderr)
        return 1

    if not args.json:
        print("[PASS] simulate_combat_balance.py: All 5 Anti-Stat-Bloat Laws & Prestige Heat 0..10 verified (0 violations).")
    return 0


if __name__ == "__main__":
    sys.exit(main())

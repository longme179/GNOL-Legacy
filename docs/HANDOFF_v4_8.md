# GNOL Legacy v4.8.0 — Developer Review & Handoff Guide
**Codename**: *Living Ruins & The Archive Core*  
**Base Commit**: `b25bdb7` (`v4.7.1`, branch `main`)  
**Version**: `4.8.0` (Strictly `v4.x.x` — never bumped to v5)

## Summary of Changes
1. **Central Archive Core Monument (`scripts/world/archive_core_2d.gd`)**:
   - Spawned at Surface `(0, -6)` with custom painterly sprite (`assets/v4_sprites/v4_archive_core.png`), 5 dynamically lit Boss Core sockets, and pulsing `PointLight2D`.
   - Press `[E]` near the monument to see sockets lit (`N/5`) and the exact next undefeated Gatekeeper Boss + biome/floor hint.
2. **Lyra Dynamic Progression Advisor (`scripts/progression/lyra_guidance_system.gd`)**:
   - Pure static advisor inspecting actual `InventoryComponent`, `ProgressionState`, and `housed_npcs` count across 12 progression stages.
   - Surfaced via the **"Ask Lyra: What's Next?"** button inside Lyra's dialog (`scripts/ui/chest_shop_ui.gd`).
   - Also replaced `Button.expand_icon = true` in `ChestShopUI` with fixed `24×24` `TextureRect` rows to eliminate any Godot 4 icon blow-up bugs.
3. **Pre-Built World Landmarks (`scripts/world/structure_manager_2d.gd`) & 4 Exploration Relics**:
   - **8 Ruined Guild Vaults** (Surface Rings 1–4 + Mine Floors `F2`, `F6`, `F11`, `F16`) stamped deterministically with 5×5 brick/stone walls, south doorway, 2 standing torches, and pre-stocked Treasure Chests persisted via `WorldSave`.
   - **5 Ancient Challenge Shrines** (`assets/v4_sprites/v4_challenge_shrine.png`) on Surface `(32, 26)` and Mine `F3`, `F7`, `F12`, `F17` — `[E]` triggers a 3-wave ambush dropping `item_infusion_core x2`, `mat_scrap_parts x6`, and Gold.
   - **4 Non-Craftable Exploration Relics** (found exclusively in Ruined Vaults):
     - `acc_hermes_boots` (*Windstride Boots*): `+38 Move Speed`
     - `acc_magnet_band` (*Lodestone Magnet Band*): `+140px` automatic loot pull radius (`scripts/combat/dropped_item_2d.gd` + `scripts/player/inventory_component.gd`)
     - `wpn_chakram_blade` (*Sun-Brass Chakram*): Piercing (4) returning boomerang (`scripts/combat/projectile_2d.gd` + `scripts/world/world_spawner_2d.gd`)
     - `off_grappling_hook` (*Archivist Grappling Hook*): Off-Hand `[Space]` fires a brass tether up to 8 tiles toward cursor and zips player rapidly (`scripts/player/player_controller_2d.gd`)
4. **Core Keeper 2-Ingredient Timed Meal Buffs (`scripts/systems/food_buff_system.gd`)**:
   - 4 craftable 2-ingredient meals (`meal_delvers_stew`, `meal_vanguard_feast`, `meal_starlit_broth`, `meal_zephyr_skewer`) granting 5-minute (`300s`) timed buffs persisted in `WorldSave` and displayed with a live `MM:SS` countdown badge on `Hud2D`.

## Verification Commands for Dev Review
```bash
python3 tools/audit_sprite_contract.py
python3 tools/audit_v4_contract.py
godot --headless --path . -s res://scripts/tests/test_v4_complete_qa.gd
godot --headless --path . -s res://scripts/tests/test_v48_qa.gd
```

## File Size & Contract Compliance
- Every `.gd` script strictly `<= 250 lines`, typed GDScript 4, zero inline compound statements.
- `assets/sprites/` completely untouched (168 PNGs + 31 dyes preserved). All v4.8.0 art added cleanly in `assets/v4_sprites/` (2 PNGs) and `assets/v4_items/` (8 PNGs).
- Catalog totals: **100 items**, **63 recipes**, **10 Guide Book chapters**.

---

## v4.8.1 Addendum — Sovereigns & Steel (Pillar 2 + Pillar 4)
- **3-Phase Telegraphed Bosses**: `scripts/combat/boss_patterns_v4.gd` + upgraded `scripts/combat/boss_state_machine_2d.gd` (all 5 Gatekeepers have distinct Phase 1/2/3 attack suites + visible lane & AoE ring ground telegraphs).
- **Combat & Movement Feel**: 3-hit melee combo finisher (`+25%` DMG), Crit rolls + Heavy Charge guaranteed `1.5×` Crit + micro-hitstop (`VfxDirector2D.trigger_hitstop`), `off_aegis_shield` `0.22s` **Perfect Parry** (`0` DMG + Stamina/MP restore + `1.5×` counter), Dash/Grapple afterimage ghosts, and enemy charge windup telegraph.
- **Additional QA Suite**: `godot --headless --path . -s res://scripts/tests/test_v481_qa.gd`

---
## v4.8.2 Addendum — Native 32x32 Pixel Art Overhaul (Included in this Branch)
- **All 100 `assets/v4_items/*.png`** upgraded from 16x16 to native **32x32** painterly pixel art (avg 13.8 hue-shifted colors, selective colored outlines, true tier silhouette evolution).
- **5 `assets/v4_sprites/*.png`** upgraded (`v4_conveyor.png`, `v4_challenge_shrine.png`, `v4_core_conduit.png`, `v4_ore_boulder.png`, `v4_archive_core.png`).
- **Art Direction Spec**: `docs/ART_DIRECTION_v4_8.md`; reproducible pipeline in `tools/generate_v482_art_overhaul.py` and `tools/art_v482/`.
- **`assets/sprites/`**: 100% untouched (verified by `tools/audit_sprite_contract.py`).

---
## v4.8.3 Addendum — World Visual Cohesion (Placed Blocks, Doors, Hero Scale & Water)
- `ObjectLayer` & `WallLayer` upgraded to native `32×32` sub-pixel atlases (`scale = 0.5`, exact `16×16` grid/collision): all placed stations match `assets/v4_items/place_*.png` 1-to-1, and Wooden Doors (Closed/Open) connect flush edge-to-edge with Wood Walls.
- Hero (`PaperDoll2D`) & NPCs (`NpcActor2D`) calibrated to `0.38` scale (`~1.5` tiles tall) with `4.8` player collision radius.
- Water tiles (5 & 6) harmonized with zero square seams + organic translucent `gnol_v4_shores.png` + interior-only deep water in `WorldGenerator2D`.
- Reproducible generator: `tools/generate_v483_world_visuals.py`.

---
## v4.8.4 Addendum — Tree Y-Sort, Unblockable Bosses & 100% Item Descriptions
- `TreeCanopyManager2D` moved inside `entities_root` with `y_sort_enabled = true` and stump-base anchor (`offset = Vector2(-24, -76)`), fixing player head-clipping and multi-tree depth sorting.
- `BossStateMachine2D` (`collision_mask = 0` + stand-still telegraph & `_cast_lock_timer`) and `BossPatternsV4`/`Projectile2D` (`pierce_terrain = true`) prevent terrain/placed-block boss cheese.
- All 100/100 items in `data/v4/items_v4.json` have complete `"desc"` fields surfaced in `InventoryCraftUI` and `ChestShopUI`.

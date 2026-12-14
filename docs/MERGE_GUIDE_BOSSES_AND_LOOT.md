# Merge Guide — GNOL Legacy Bosses, HD-2D Enemy Sprites & Conditional Loot Expansion

## What This Overlay Adds (Zero Breaking Changes)
1. **10 HD-2D Pixel Art Sprites** (all verified with `asset_report.py`, true RGBA alpha, `<= 48` colors):
   - 6 previously missing regular enemy sprites (`64x64`, bottom-center): `spr_enemy_ruin_beetle.png`, `spr_enemy_conduit_wisp.png`, `spr_enemy_archive_golem.png`, `spr_enemy_mortar_sentinel.png`, `spr_enemy_tether_hooker.png`, `spr_enemy_rune_cantor.png`.
   - 4 Biome Boss sprites (`128x128`, bottom-center): `spr_boss_briar_stag.png`, `spr_boss_tide_automaton.png`, `spr_boss_cinder_colossus.png`, `spr_boss_clockwork_warden.png`.
   - 3 bonus reward/icon sprites: `prop_relic_chest.png`, `icon_chrono_brass_key.png`, `icon_relic_compass.png`.
2. **4 Biome Bosses in `data/enemies/sample_enemies.json`** (all 12 original enemies preserved).
3. **Terraria / Soul Knight-Style Drop System in `data/items/drop_tables.json` & `scripts/items/loot_drop_tables.gd`**:
   - Preserves all 4 `biome_pools` and 5 `rift_tier_bands`.
   - Adds `enemy_specific_drops` (exact `%` `drop_chance`, `pity_threshold`, `guaranteed_first_clear`) and `conditional_drops` (`no_damage_clear`, `wall_slam_kill`, `pit_drop_kill`, `chain_reaction_kill`).
4. **Updated `scripts/hd2d/enemy_actor.gd`**: Loads real HD-2D enemy & boss sprites, disables RGB dye remapping for full-color art, and dynamically adjusts `offset.y = height * 0.5` for both `64x64` enemies and `128x128` bosses.
5. **Updated `scripts/progression/meta_progression_state.gd`**: Tracks `boss_clear_counts`, `drop_pity_counters`, and `bestiary_seen_ids`.

## How to Apply & Verify
```bash
# 1. Unzip directly into your GNOL-Legacy repo root (overwrite updated data/script files)
unzip -o gnol_legacy_merge_ready_expansion.zip -d /path/to/GNOL-Legacy

# 2. Import new textures and run headless tests
cd /path/to/GNOL-Legacy
godot --headless --path . --import
godot --headless --path . --script res://scripts/tests/test_bosses_and_conditional_drops.gd
godot --headless --path . --script res://scripts/tests/test_loot_and_affixes.gd
godot --headless --path . --script res://scripts/tests/test_phase1_e2e_arena.gd
```

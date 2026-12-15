# GNOL Legacy v4.1.0 — Agent Handoff Guide

This document is the authoritative handoff brief for any developer or AI agent continuing development on **GNOL Legacy (`v4-rewrite`)**.

## 1. Non-Negotiable Project Rules
- **Version Policy**: Stay strictly on **`v4.x.x`** (`v4.1.0` → `v4.2.0` → `v4.3.0` → ...) for the foreseeable future. **Do NOT bump to v5.**
- **Engine & Render**: Godot 4.3+ (`gl_compatibility`), Pure 2D (`Node2D`, 3 `TileMapLayer`s, `YSort`, `CanvasModulate`, `PointLight2D`, `TEXTURE_FILTER_NEAREST`).
- **GDScript Hygiene**: Strict GDScript 4 static typing, **`<= 250 lines` per `.gd` file**, zero Godot 3 APIs, always disconnect `EventBus` signals in `_exit_tree()`, never place compound `if` statements inline after `func() -> void:` or `;`.
- **Visual Style Contract (Unified Storybook 16-bit Pixel Art)**:
  - Master outline color: **`#1a1420`** (matches `PaperDoll2D` dark-plum ink outline).
  - Source of truth for palette & generator: `tools/generate_v4_unified_art.py`.
  - All v4 tilesets live in `assets/tilesets/gnol_v4_*.png` (`128×32`, 16 tiles of `16×16`).
  - All v4 item icons live in `assets/v4_items/<item_id>.png` (`16×16`, lossless `.import`).
  - Legacy 168 pixel-art sprites under `assets/sprites/` (cosmetics, enemies, bosses, NPCs, pets) remain untouched and verified by `tools/audit_sprite_contract.py`.

## 2. Current v4.1.0 Architecture Map (35 Scripts, 4,200 LOC)
- **Autoloads (`scripts/autoload/`)**: `event_bus.gd`, `game_data.gd`, `world_save.gd`, `audio_director.gd`.
- **World (`scripts/world/`)**: `sandbox_world.gd` (master scene), `world_generator_2d.gd` (4-ring 512×512 Surface + 20 Mine Floors), `chunk_manager_2d.gd` (32×32 streaming + delta saves + `PointLight2D`), `tile_break_system.gd`, `tile_cursor_2d.gd` (hover reticle + mining cracks), `world_spawner_2d.gd` (ambient enemies, 5 bosses, NPCs, combat dispatch), `day_night_cycle_2d.gd`, `housing_validator_2d.gd`, `npc_actor_2d.gd`.
- **Player (`scripts/player/`)**: `player_controller_2d.gd`, `paper_doll_2d.gd` (7-layer RGB dye + squash-and-stretch), `inventory_component.gd` (40 slots + armor + 5 accessories).
- **Combat (`scripts/combat/`)**: `enemy_ai_2d.gd` (8 enemies), `boss_state_machine_2d.gd` (5 multi-phase bosses), `projectile_2d.gd`, `summon_minion_2d.gd`, `dropped_item_2d.gd`.
- **Farming & Systems (`scripts/farming/`, `scripts/systems/`)**: `crop_manager_2d.gd` (4 crops), `fishing_controller_2d.gd`, `crafting_system_2d.gd` (38 proximity recipes), `chest_storage_2d.gd`.
- **VFX (`scripts/vfx/`)**: `vfx_director_2d.gd` (particle bursts, melee slash arcs, shockwaves, ambient biome motes, camera shake), `damage_number_2d.gd`.
- **UI (`scripts/ui/`)**: `main_menu_v4.gd`, `hud_2d.gd`, `minimap_2d.gd`, `inventory_craft_ui.gd`, `chest_shop_ui.gd`, `guide_book_v4_ui.gd`, `pause_menu_v4.gd`.
- **Data (`data/v4/`)**: `items_v4.json` (68 items), `recipes_v4.json` (38 recipes), `entities_v4.json` (8 enemies, 5 bosses, 5 NPCs, 4 crops, 4 biome fish pools), `world_v4.json`, `guide_v4.json`.

## 3. Next Priority for Handoff Agent: Deep Progression (`v4.2.0` → `v4.5.0`)
Read **`docs/v4_progression_master_plan.md`** before writing any progression code! It defines the complete 6-tier Terraria × Stardew progression spine, world milestones, Heart/Starlight Crystals, 4 Skill Mastery Tracks, 4-Season Calendar, Archive Bundles, Class Set Bonuses, Reforging, and Eclipse Awakening (Hardmode) — intentionally left unimplemented in `v4.1.0` pending user review.

## 4. Mandatory Verification Commands (Run Before Every Commit)
```bash
python3 tools/audit_sprite_contract.py
python3 tools/audit_v4_contract.py
godot --headless --path . -s res://scripts/tests/test_v4_complete_qa.gd
```

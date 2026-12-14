# Changelog

All notable changes to **GNOL Legacy** are documented in this file.

## [1.0.0] - 2026-12-13

### Phase 0 — Core Engine, Keyboard-Only UX & Contracts
- Configured Godot 4.3+ (`gl_compatibility`, `Nearest` texture filtering, `1280x720` `canvas_items` expand, strict GDScript type warnings).
- Implemented core autoload singletons (`EventBus`, `GameState`, `InputManager`, `TurnManager`, `SaveManager`, `TranslationHelper`, `AsyncClient`), `GridCoords` XZ math, `DeterministicRNG`, `ResourceRegistry`, `PaperDollRig`, and `paper_doll_dye.gdshader`.
- Added Day-1 CSV localization (`data/i18n/translations.csv`), Cloudflare D1 SQL schema (`backend/cloudflare/schema.sql`), deterministic placeholder generator (`tools/generate_placeholders.py`), and `tools/verify_phase0.py`.

### Phase 1 — Deterministic Tactical Grid Combat
- Implemented `TacticalGrid` (8+ tile & surface states), `DisplacementSolver` (push, pull, swap, rebound, wall slam, unit collision, chasm/pillar collapses), `ElementalMatrix` (8x8 interactions), and bounded BFS `ChainReactionResolver`.
- Added 6 enemy archetypes with 7 telegraphed `IntentPattern` families (`EnemyAIController`, `TelegraphOverlay3D`, `TelegraphReadoutBar`), 6-step `CombatTurnPipeline`, `TurnChecksumLogger`, `PlayerSkillKit` (6 tactical skills), `CombatTweenDirector`, and `tools/verify_phase1.py`.

### Phase 2 — Tiered Loot, Overworld, Archive Rifts & Progression
- Built `LootGenerator` (`T1..T10`) & 26 `TacticalAffix` definitions across 5 pools with tag-conflict rules, `InventoryModal` + `ItemCompareCard`, and `RunesmithModal` (`GuildHallManager`) with atomic auto-save split (`autosave.json` + `profile_meta.json`).
- Added deterministic `OverworldGenerator`, `ChunkStreamer3D`, 24 `PoiStitcher` templates, endless `ArchiveRiftRun` + `WaypointExtractor`, `RelicArchiveManager`, `MasteryTracker`, `ArchiveCodexModal`, and `tools/verify_phase2.py`.

### Phase 3 — Paper-Doll Cosmetics, Personal Hideout & Local Async Backend
- Expanded `PaperDollRig` to 7 visual `Sprite3D` layers (`256x256` 4x4 directional sheets) plus `PetFollower3D` (`128x128` 4x4) and `TitleFrameBadge` across 46 cosmetics and 27 `DyePalette` finishes (`matte`, `metallic`, `glow`, `celestial`), controlled via `WardrobeModal` & `TransmogProfile`.
- Implemented `PersonalHideout` keyboard build mode (`32` furniture items), `RelicPedestal3D`, `TrophyMannequin3D`, `< 4 KB` `HideoutSerializer`, `HallOfFameGallery`, hideout visiting (`GNOL-XXXXXX`), local Worker + D1 harness (`tools/local_worker_d1_harness.mjs`), and `tools/verify_phase3.py`.

### Phase 4 — Visual Polish, Audio, Balance, Offline Entry Flow & v1.0.0 Release
- **P4-T1**: Added `tools/audit_sprite_contract.py` verifying 93 PNGs (binary alpha, bottom-center pivots, RGB dye-mask separation, seamless tiles, `.import` lossless flags) and `tools/pixel_art_primitives.py` / `tools/generate_p3_sprites.py`.
- **P4-T2**: Added `BiomeLightingDirector`, WebGL2-safe VFX scenes within particle budgets, `water_ripple_compat.gdshader`, and toggleable camera micro-shake.
- **P4-T3**: Added `AudioDirector` (`default_bus_layout.tres`: `Master`, `BGM`, `SFX`), deterministic `AudioSynth` PCM16 BGM/SFX, WebAudio first-keypress unlock, and `< 1 frame` persistent `M` mute toggle.
- **P4-T4**: Added Archive Resonance Prestige (`Heat 0..10` in `prestige_tiers.json`, 3 `celestial` dyes, `PrestigeSelectorModal` via `P`) and `tools/simulate_combat_balance.py` enforcing all 5 Anti-Stat-Bloat Laws.
- **P4-T5**: Wired keyboard-only `MainMenu` (`res://scenes/main/main_menu.tscn`) as `run/main_scene`, added Offline Photo Mode (`F12`, `user://photos/`), added `SaveWebSync` (`FS.syncfs()`), configured `export_presets.cfg.example` for Windows/Linux/macOS `x86_64` + single-threaded Web (`web/cozy_shell_template.html`), and added `tools/verify_release_build.py`.
- **P4-T6**: Expanded offline content across all 4 biomes & Rift tiers (40 items, 12 biome-diverse enemies, 11 squad synergies, 20 mastery/story quests, 16 archive relics, 12 lore entries, explicit `data/items/drop_tables.json` + Codex Lore/Drops tabs, `scripts/tests/test_p4_t6_content_ci.gd`), authored Vietnamese `docs/ASSET_AND_CONTENT_AUTHORING_GUIDE.md`, updated `.github/workflows/export_and_deploy.yml` for `x86_64` GitHub Releases, updated `README.md`, and added idempotent D1 migration `backend/cloudflare/migrations/0001_production_v1.sql`.

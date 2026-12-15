# Changelog

All notable changes to **GNOL Legacy** are documented in this file.

## [3.3.0] - 2026-12-15

### Complete GUI Icon System, 8-Chapter Adventurer's Guide Book, Endgame Gear Expansion & QA Polish
- **34 New Lossless Pixel-Art Assets (`168/168` PNGs PASS `audit_sprite_contract.py`)**:
  - Added 16 dedicated `32x32` GUI icons (`ico_ui_*.png`) via `UiIconHelper` across Hideout hotbar, Pause/Settings, Crafting, and Guide Book.
  - Added 12 `32x32` endgame gear icons (`ico_gear_*.png`), 2 ornate `128x32` title frames (`frame_astral_lantern.png`, `frame_ember_basalt.png`), and 4 full `256x256` 4×4 HD-2D Paper-Doll sheets (`spr_cloak_first_keeper.png`, `spr_hat_bramble_crown.png`, `spr_hat_starlit_hood.png`, `spr_weapon_astral_staff.png`).
- **In-Game Adventurer's Guide & Tutorial Book (`[F1]` & `[Esc]` Pause Menu)**:
  - Added 8-chapter keyboard-navigable `GameplayGuideModal` backed by `data/world/gameplay_guide.json` covering Controls, Combat, 6-Skill Physics, Elemental Chains, Overworld, Archive Rift, Living Guild Sandbox, and Gear/Cosmetics/Lore, with scrollable cards and structured section/bullet rendering.
- **Expanded Endgame Catalogs & Balance (`0` Anti-Stat-Bloat Violations across `16,174` Combos)**:
  - Expanded to `48` items (including 6 new biome-pooled weapons/cloaks/signets), `52` cosmetics, `31` dye palettes, `10` passive accessories (`+4` new endgame accessories), `27` crafting recipes, and `1,338` i18n keys.
- **v3.3 QA & Visual Polish Fixes**:
  - Wired all 6 new v3.3 items into `data/items/drop_tables.json` biome pools and guarded `TacticalCursorController._unhandled_input` with `is_inside_tree()`.
  - Fixed North-facing `spr_hair_*.png` back-view shading/strands (removing harsh charcoal vertical lines that rendered like bars when dyed), added crisp gear/station icons + scroll safety to `CraftingModal`, fixed Rift HUD displaying `Floor X` instead of `Wave: 15/3`, synced all Guide Book hotkeys to v3.2/v3.3 bindings, removed duplicate `Turn` text from Overworld save pill, anchored Rift corner lanterns onto the arena rim, and narrowed `LootCelebrationBanner` to prevent narrow-window overlap.

## [3.2.0] - 2026-12-15

### Indie-Grade Minimal UI/UX Overhaul & P0/P1 Playtest Bugfix Pass
- **Minimalist Corner HUD & Progressive Disclosure (Stardew Valley / Core Keeper / Into the Breach)**:
  - Stripped debug telemetry (`Cell`, `Facing`, `Dye Palette`, `Keys`, raw ISO/Unix timestamps, `Checksum`) from the active gameplay viewport so **>85% of the HD-2D world stays unobstructed**.
  - Overhauled `ArenaCombatHud` into a compact **Core Keeper-style Top-Left HP Bar + Move Pip** paired with a **Stardew-style Bottom-Center 6-Slot Skill + `[Q]` Potion Hotbar**.
  - Added **Into the Breach Tactical Aim Predictions** (`ArenaCombatHudView.predict_aim_outcome` + 3D glowing destination/wall-slam preview tile) when aiming skills.
  - Hid `TelegraphReadoutBar` when idle (appears on-demand when pressing `[Tab]` cleanly above the hotbar) and slimmed `RiftRunHud` & `OverworldExpedition` banners to single-line top-center pills.
- **Zero-Collision Keyboard Map**: Rebound Living Guild Hub & Lore shortcuts (`[Z]` Craft, `[E]` Farm, `[F]` Fish, `[O]` Bundles, `[Y]` NPCs, `[Q]` Lore Codex, `[N]` Bestiary) so they never collide with `[M]` Mute, `[U]` Wardrobe, `[T]` Daily Terminal, `[C]` Codex, `[B]` Build Mode, or `VIM_HJKL`.
- **Boss Art, Labels & Visual Polish**:
  - Fixed `ArenaWaveBuilder.sync_enemy_nodes` so all 5 Biome & Secret Bosses (`boss_*`) render their full `128x128` HD-2D sprites (instead of falling back to the chibi placeholder) with clean `[BOSS X] HP/Max` gold badges and no colliding duplicate `[1]` labels.
  - Fixed `WardrobeModal` tab bar wrapping (`HFlowContainer`) on narrow/tiled windows, added consistent dim backdrops across all modals, added recipe effect descriptions & real material names in `CraftingModal`, upgraded `FishingMinigameModal` to a visual water gauge bar, fixed `FLOOR_RUG` alpha borders & flat floor Build Mode preview, added HD-2D panoramic backdrop to `MainMenu`, and humanized all raw internal IDs (`UiTextFormatter`).

## [3.1.0] - 2026-12-14

### Panoramic HD-2D Sky Backdrops, Continuous Tactical Movement, Bigger Overworld & Guild Lore Codex
- **5 Painted Panoramic HD-2D Sky Backdrops (`1024x512`)**: Added `bg_mossy_guildlands.png`, `bg_sunken_aqueducts.png`, `bg_ember_basalt_ruins.png`, `bg_frostglass_conservatory.png`, and `bg_guild_hideout_dusk.png` wired into `BiomeLightingDirector` (`PanoramaSkyMaterial` while preserving `TONE_MAPPER_FILMIC` & `SHADOW_ORTHOGONAL`).
- **Tactical Combat Movement & HUD Layout Fixes**: Fixed Step-2 movement in `TurnManager` (no longer stalls after free step 1 — commits a full-turn move cleanly) and fixed `RiftRunHud` banner width (`>= 480px`) & docking (`offset_top >= 120`) below `ArenaCombatHUD`.
- **Expanded Seamless 3×3 Overworld Streaming**: Upgraded `ChunkStreamer3D` & `OverworldGenerator` to render a full 3×3 chunk neighborhood (`96×96` tiles) with walkable stone causeway gates.
- **Guild Lore Codex (`data/world/guild_lore_codex.json`)**: Added 12 discoverable Guild Chronicles (`GuildLoreCodex`, `LoreCodexModal`), 2 starter chronicles unlocked by default, Overworld Lore Stone discoveries (`+10` Archive Shards), and `scripts/tests/test_v3_1_bugfix_lore_world.gd`.

## [3.0.0] - 2026-12-14

### "The Living Guild & Sandbox Frontier" (4-Pillar Expansion)
- **Pillar A — Gathering & Crafting (`[C]` / `[Q]`)**: Added 4 biome Overworld resource nodes (`64x64`), 3 Hideout crafting stations (Anvil, Cauldron, Workbench), atomic `CraftingSystem` (22 recipes: Tool Tiers, 6 Tactical Potions `[Q]` in Rift, 6 Mechanical Accessories, 5 Boss Summoners, Utilities), and 100% keyboard `CraftingModal`.
- **Pillar B — Cozy Herb Farming, Fishing & Archive Bundles (`[M]` / `[F]` / `[U]`)**: Added 6 expedition-synced Herb Planter plots, 1-button `[Space]` cozy rhythm fishing minigame (`FishingMinigameModal`), and 5 Guild Archive Bundles (`ArchiveBundlesModal`) with permanent upgrades.
- **Pillar C — Mechanical Accessories, Boss Summoners & Secret Boss**: Added 6 rule-bending accessories (2 active slots, zero stat bloat), 5 craftable Boss Summoners, and Secret Endgame Boss **The Hollow Archivist** (`128x128`, `boss_hollow_archivist.png`).
- **Pillar D — Living Guild NPCs & Mystery Events (`[T]`)**: Added 4 physical Guild NPCs (`Master Orin`, `Bram`, `Lyra`, `Vex`), classic portrait `RpgDialogueModal` backed by validated JSON dialogue graphs, and 4 interactive Overworld Mystery Events.
- **Assets & Verification**: Added 26 new lossless HD-2D sprites (**134/134 PNGs PASS** `tools/audit_sprite_contract.py`), `+7` i18n keys (`1,300` total), and `scripts/tests/test_v3_living_guild.gd`.

## [2.0.0] - 2026-12-14

### Complete 4-Wave HD-2D Visual & Gameplay Loop Revamp
- **Wave 1 — Map & Environment Visual Overhaul**: Revamped all 9 seamless `32x32` HD-2D terrain/hazard tiles, added 4 new `64x64` 2.5D environment props (`env_lantern_post`, `env_mossy_obelisk`, `env_ancient_tree`, `env_ruin_portal`) with deterministic scattering & warm point lighting (`ChunkEnvPropBuilder`, `ChunkStreamer3D`, `ArenaGridBatcher`).
- **Wave 2 — Interactive Overworld & Branching Rifts**: Added `OverworldPoiInteractor` (Relic Chests, Relic Shrines, Wandering Guardians, Archive Rift Portals in every chunk), `LootCelebrationBanner` (rarity/pity/rare-drop banners), and branching Rift floor choices (`[1]` Standard, `[2]` Treasure Vault, `[3]` Elite Bounty).
- **Wave 3 — Guild Hideout Central Hub & Bestiary UI**: Added 100% keyboard-only `BestiaryModal` (`[N]` to browse all 16 enemies/bosses, drop rates, conditional hints, and live pity counters) + Hideout Hub quick-launch (`[G]` Overworld Expedition, `[R]` Archive Rift, physical Archive Portal).
- **Wave 4 — Full Texture Overhaul**: Revamped all 5 animated `128x128` 4x4 companion pet sheets, 5 ornate `32x32` title frames, and all 32 `64x64` Hideout furniture props (**108/108 PNGs PASS** `tools/audit_sprite_contract.py`).

## [1.1.0] - 2026-12-14

### Biome Bosses, HD-2D Enemy Art & Conditional/Pity Drops Expansion
- **4 Biome Bosses (`128x128` HD-2D Pixel Art)**: Added `boss_briar_stag`, `boss_tide_automaton`, `boss_cinder_colossus`, and `boss_clockwork_warden` (`data/enemies/sample_enemies.json`, `assets/sprites/bosses/`) wired deterministically into Milestone Rift Floors (3, 6, 9, 12...) via `BossEncounterRules`.
- **10 New HD-2D Enemy/Boss Sprites + 3 Reward Props/Icons**: Replaced enemy placeholder dyes with full-color `64x64` sprites (`assets/sprites/enemies/`) and `128x128` boss sprites (`scripts/hd2d/enemy_actor.gd`), plus `prop_relic_chest.png`, `icon_chrono_brass_key.png`, and `icon_relic_compass.png`.
- **Terraria / Soul Knight-Style Drop Tables**: Added `enemy_specific_drops` (`drop_chance`, `pity_threshold`, `guaranteed_first_clear`) and `conditional_drops` (`no_damage_clear`, `wall_slam_kill`, `pit_drop_kill`, `chain_reaction_kill`) in `data/items/drop_tables.json` and `scripts/items/loot_drop_tables.gd`, wired into Rift floor clears (`scripts/world/rift_run_combat.gd`) and `MetaProgressionState`.
- **CI & Verification**: Added `scripts/tests/test_bosses_and_conditional_drops.gd`, updated `tools/audit_sprite_contract.py` for `enemies/` + `bosses/` + reward props, and updated `tools/simulate_combat_balance.py` with explicit `BOSS` HP bounds (`12..40`) while keeping regular enemies strictly `2..10`.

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

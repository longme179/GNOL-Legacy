# Changelog — GNOL Legacy

## [v4.6.0] - 2026-12-16 — Artisan Core & Seamless Frontier

### Added & Improved
- **Mouse-Clickable 10-Slot Hotbar**: Left-click any hotbar slot to select with hover feedback and HUD click-guard (never accidentally swings in world).
- **Seamless 32x32 Macro-Tile Terrain & Painterly Hero Redesign**: Eliminated tiling seams on grass, stone, dirt, water, and walls via 4-quadrant toroidal macro-textures; redesigned the player character (`v4_player_hero.png`) in rich dark-fantasy painterly pixel art harmonized with `Archive Golem` and `Ruin Beetle`.
- **Smart Release Packaging**: Windows distributes as a clean portable folder `.zip` (`gnol_legacy.exe` + `gnol_legacy.pck` + docs); Linux distributes as a direct single self-contained binary without a redundant `.zip` wrapper.
- **Core Keeper x Terraria Master Scheme Systems**:
  - **Tier-Flagged Powered Automaton Drills** (`place_powered_drill`, Tile 15) inheriting Boss `PowerTier` and auto-routing ore to adjacent chests.
  - **Non-Destructive Durability Floor & Universal Scrap Parts**: 0-durability gear keeps `Tool-Power` (-60% swing speed only) and repairs cleanly with `[R]`.
  - **Singular Active Off-Hand (`[Space]`) & 90% Hard Dodge Cap**: Choose between Gale Dash Feather, Runed Aegis Shield (75% guard), or Archivist Flare Lantern.
  - **Split-Retention Tombstone Recovery**: Keep armor, accessories, Off-Hand, and hotbar on death; recover backpack loot from your Tombstone with `[E]`.
  - **Quick-Assist & Proximity-Pooled Crafting**: `[Q]` Quick-Heal, `[T]` Quick-Torch, `[K]` Quick-Stack, Boss-Locked Block Swap, and crafting directly from nearby chests.
  - **Pity-Capped Calibration Bench (5-roll guaranteed top tier)** + **Natural-Tile-Only Eclipse Eruption** + **Stratum -1 Mutators (F21-30)**.

### Fixed — Pre-Merge Code Audit & Visual QA Fixes
- Fixed `AutomationDrillSystem` crash (`bosses_defeated` Array vs Dictionary type mismatch) and added missing `ChestStorage2D.get_or_create_chest()` so drills reliably route mined ore directly into adjacent chests (prioritizing ore veins over rock).
- Wired live Proximity-Pooled Crafting (`+N Nearby Chests Pooled`) & active Off-Hand indicator into `[I]` `InventoryCraftUI`, and added atomic chest rollback on full-inventory craft failures.
- Fixed Tombstone death-cell capture order (records actual death tile before respawn teleport), double-death loot merging, partial-recovery overflow preservation, and `prefix`/`dur` metadata retention.
- Restored `v4.5` regressions accidentally dropped in the contribution (Lv.6 *Sprinkler Engineer* 3×3 watering and *Iron Vanguard Set* Thorns damage reflect), replaced hardcoded `99` stack caps with catalog `max_stack`, wired `dim_light` Stratum Mutator, refreshed `Minimap2D` immediately on floor change, surfaced F21–30 Stratum Mutator names in the top-right HUD & arrival toast, and updated all UI/Guide headers to `v4.6`.


## [4.5.0] — Complete Deep Progression Master Plan (v4.3 Seasons & Bundles + v4.4 Sets & Reforging + v4.5 Eclipse, NPC Hearts & Guild Quests)
### Added — Seasons, Weather & Archive Bundles (Master Plan Phase 2)
- **4-Season Calendar & Weather (`scripts/progression/season_weather_system.gd`)**: 14-day seasons (*Spring, Summer, Autumn, Winter*, 56-day year), deterministic daily weather (`SUNNY`, `RAIN`, `SNOW`, `STARFALL`) with animated rain/snow overlay, seasonal lighting tints, **rainy-day auto-watering** of all surface crops, and seasonal crop rules.
- **4 Guild Archive Bundles (`scripts/progression/archive_bundle_system.gd`)**: *Meadow Harvest* (Guild Greenhouse — grow any crop in any season), *Guild Smelter* (Minecart Waystone Fast-Travel across all 4 biome rings), *Angler's Ledger* (Quality Bait & Tackle +16px catch zone & +20g bonus), and *Arcane Relic* (+12% all damage & +1 Minion Cap).

### Added — Class Set Bonuses, Reforging & Tinker's Bench (Master Plan Phase 3)
- **5 Full Armor Sets & 12 New `16×16` Pixel Art Icons**: Added `arm_copper_mail`, `arm_iron_helm`, `arm_frost_robe`, `arm_ember_plate`, `arm_astral_crown` completing 5 distinct Set Bonuses (*Copper* +15% mining speed, *Iron* +4 DEF & Thorns, *Frostglass* +25% Magic DMG & +30 MP, *Emberite* +40 HP & +8 DMG, *Astral* +1 Minion & +20 Speed).
- **12 Terraria Reforge Prefixes & Tinker's Bench (`scripts/progression/reforge_tinker_system.gd`)**: Roll *Broken → Legendary* modifiers on weapons, tools, and accessories with per-slot persistence in `InventoryComponent` + 3 Tinker's Bench combined accessories (`acc_celestial_compass`, `acc_aegis_shroud`, `acc_archivist_talisman`) (**82 items, 50 recipes**).

### Added — Eclipse Awakening (F21–30), NPC Gifting & Daily Guild Quests (Master Plan Phase 4)
- **Eclipse Awakening & Abyssal Mines F21–30**: Defeating *Ember Basalt Titan* unseals **Abyssal Astral Depths (F21–30)**, Mine Elevators `F25`/`F30`, `ore_astral_shard` vein drops, `mat_eclipse_core` Hardmode enemy drops, and Tier-5 `wpn_eclipse_blade` crafting.
- **NPC Friendship (0–10 Hearts) & Daily Guild Quests (`scripts/progression/guild_quest_system.gd`, `data/v4/quests_v4.json`)**: 3 rotating Daily Guild Board Quests, hotbar item Gifting in NPC shops (`Loved +50`, `Liked +25`), 3-Heart **15% Shop & Reforge Discount**, 6-Heart rare item gifts (including Mira's *Elixir of Second Wind*), and 10-Heart exclusive Guild Dye Palettes.
- **Unified 5-Tab `[J]` Progression & Archive Journal (`scripts/ui/progression_journal_ui.gd`, `scripts/ui/journal_tabs_helper.gd`)**: Milestones & Travel (Elevators + Waystones), Skill Trees, Archive Bundles, Guild & Quests, and Reforge & Tiers.

## [4.2.0] — Core Progression Spine, Skill Mastery Tracks, Crystals, Mine Elevators & v4.1 Audit Fixes
### Added — Deep Progression Spine (`docs/v4_progression_master_plan.md` Phase 1)
- **World Progression & Milestones (`scripts/progression/progression_state.gd`, `data/v4/progression_v4.json`)**:
  - Tracked first-kill & kill counts for all 5 Gatekeeper Bosses, **Mine Elevator Checkpoints (`F5`, `F10`, `F15`, `F20`)**, **Eclipse Awakening** trigger on defeating Ember Basalt Titan, NPC friendship hearts (`0–10`), and full `WorldSave` persistence.
- **Permanent Vitals Upgrades**:
  - Added **Heart Crystal** (`+20` permanent Max HP, up to 10×: `100 → 300 HP`) and **Starlight Crystal** (`+20` permanent Max Mana, up to 5×: `50 → 150 MP`) with bespoke `#1a1420`-outlined `16×16` icons (`assets/v4_items/`), Boss drops, F3+ ore vein drops, Pip shop stock, and crafting recipes (**70 items, 40 recipes**).
- **4 Active Skill Mastery Tracks (`scripts/progression/skill_mastery_system.gd`)**:
  - *Mining & Smithing*, *Farming & Foraging*, *Fishing Mastery*, and *Combat Mastery* (`Lv. 1–10`) with natural XP gain, real passive scaling, and clickable **Lv. 3 & Lv. 6 Perk** choices (*Prospector, Delver, Master Smelter, Gem Hunter, Botanist, Artisan, Treasure Hunter, Quick Reel, Vanguard, Wisp Lord, Iron Will, Archmage*).
- **Progression Journal UI (`[J]`, `scripts/ui/progression_journal_ui.gd`)**:
  - 4-tab modal (*Milestones & Elevators* with 1-click Mine Elevator warp, *Skill Trees*, *World Tiers*, *Guild NPCs*), integrated into HUD hints and Pause Menu.

### Fixed — v4.1.0 Code Audit & Regression Fixes
- Fixed `EnemyAI2D` GDScript parse error (broken indentation on despawn block) so `v4.1.0` compiles cleanly.
- Fixed `VfxDirector2D.emit_tool_vfx` dictionary keys (`ratio` / `action == "watered"` / `action == "tilled"`) so 3-stage mining cracks & watering splashes actually trigger; wired dash VFX burst and supersampled `DamageNumber2D` & `NpcActor2D` text.
- Re-applied and verified all `v4.0.0` critical fixes over the `v4.1.0` merge (`ChunkManager2D` TileSet physics collision layer order, `PaperDoll2D` dye shader uniforms & cosmetic slot mapping, `InventoryCraftUI` 44×44 bordered icon grid & 2-line crafting wrap, atomic `CraftingSystem2D`, `ChestShopUI` stacking & HUD Gold sync, `MainMenuV4`/`GuideBookV4UI` `[F1]`/`[Esc]` & opaque backdrop, `PlayerController2D` `player_died.emit()`, `project.godot` MSDF font + `import_etc2_astc=true` for macOS CI, and v4 CI workflow).

## [4.1.0] — Unified Pixel Art, Content Depth, VFX/Animations & Progression Blueprint (`v4-rewrite`)
### Visual Style Unification
- Redesigned all 3 `16×16` tileset atlases (`gnol_v4_terrain.png`, `gnol_v4_walls.png`, `gnol_v4_objects.png`) with top-down 3/4 depth bevels and warm Storybook 16-bit palettes.
- Generated **68 bespoke `16×16` item icons** (`assets/v4_items/*.png`) sharing the exact `#1a1420` dark-plum ink outline and material ramps of `PaperDoll2D` and the redesigned map tilesets (`tools/generate_v4_unified_art.py`).

### Added — Gameplay Depth, Animations & VFX
- **VFX & Juice**: Added `VfxDirector2D` (mining/chopping debris bursts, melee crescent slash arcs, Boss Phase-2 shockwaves, dash bursts, footstep dust, watering splashes, ambient biome fireflies/snowflakes/embers, camera screen shake) and `DamageNumber2D` floating combat popups.
- **Animations**: Added squash-and-stretch walk bob & attack lunge to `PaperDoll2D` and animated hop/bounce scaling to `EnemyAI2D`.
- **World UX**: Added `TileCursor2D` (in-reach/out-of-reach hover reticle + 3-stage mining crack overlay) and `Minimap2D` (live top-right pixel-art minimap showing terrain, walls, NPCs, Bosses, and Mine Ladder).
- **Content Expansion**: Expanded to **68 items**, **38 recipes**, **4 crops** (*Sunblossom, Moonberry, Frostwheat, Emberpepper*), and **8 enemies** (added *Hollow Cave Bat, Aqueduct Mist Jelly, Frostglass Stalker, Caldera Magma Imp*).

### Added — Progression Blueprint & Agent Handoff
- Authored **`docs/v4_progression_master_plan.md`** (deep 6-tier Terraria × Stardew progression specification for `v4.2`–`v4.5`, intentionally not implemented yet).
- Authored **`docs/HANDOFF_v4_1.md`** for seamless handoff to follow-up agents (staying strictly on `v4.x.x`).

## [4.0.0] — Pure 2D Terraria × Stardew Valley Rewrite (`v4-rewrite`)
- Complete rewrite from 2.5D/3D tactical prototype to Pure 2D Top-Down 3/4 Action-Sandbox RPG in Godot 4.3+.

## [3.3.0] — Legacy 2.5D Tactical Edition
- Archived on `main` at commit `b64b03d`.

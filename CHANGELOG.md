# Changelog — GNOL Legacy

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

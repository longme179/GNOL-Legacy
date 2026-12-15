# Changelog — GNOL Legacy

## [4.0.0] — Pure 2D Terraria × Stardew Valley Rewrite (`v4-rewrite`)
### Architecture
- Complete rewrite from 2.5D/3D tactical turn-based prototype to a **Pure 2D Top-Down 3/4 Action-Sandbox RPG** in Godot 4.3+ (`gl_compatibility`).
- Modular GDScript 4 architecture (`<= 250 lines` per script, strict static typing).
- New crisp `16×16` pixel-art tileset atlases (`gnol_v4_terrain.png`, `gnol_v4_walls.png`, `gnol_v4_objects.png`) and 2D RGB dye/hit-flash shaders.
- Preserved 100% of existing 168+ pixel-art sprites, 52 cosmetics, 31 dye palettes, and translations.

### Added
- **World Engine**: Deterministic 4-ring 512×512 Surface Overworld + 20-floor Underground Mine Shafts, 32×32 chunk streaming, delta-based `WorldSave` (`F5` + auto-save).
- **Sandbox & Crafting**: 59 items, 32 proximity-station recipes, 40-slot inventory (10 hotbar + 30 backpack + armor + 5 accessories), 20-slot Wooden Chests.
- **Combat & Bosses**: 8-dir movement + Dash i-frames, Melee/Ranged/Magic/Summon combat, biome/night/mine enemy AI, 5 multi-phase Bosses.
- **Life-Sim**: 24h Day/Night cycle (`CanvasModulate` + `PointLight2D`, `Blood Moon`, `Starfall`), Stardew-style Crop Farming, Timing-Bar Fishing Minigame, Terraria-style Room Housing Validator (`H`) for 5 Guild NPCs with shops.
- **UI & QA**: Complete 2D HUD, Inventory & Crafting UI (`I`/`Tab`), Chest & Shop UI, 8-chapter Adventurer's Guide Book (`F1`), Pause Menu (`Esc`), Main Menu with World Seed, and headless QA suite (`test_v4_complete_qa.gd`).
- **v4.0.0 Pre-Release Audit & Bugfix Pass**:
  - Fixed `ChunkManager2D._build_tileset()` registration order (`add_source` before `add_collision_polygon`) restoring full 2D physics collisions on all walls, ores, water, trees, and furniture (0 Godot boot errors).
  - Fixed `PaperDoll2D` dye shader uniform names (`primary_color`/`secondary_color`/`accent_color`/`dye_strength`) so `[F2]` dye cycling works cleanly across all 31 palettes without tinting the base Body layer, and fixed armor cosmetic slot mapping (`hat`/`armor`/`cloak_wings`).
  - Redesigned `InventoryCraftUI` 40-slot Backpack into crisp icon-first `44×44` bordered tiles + 2-line word-wrapped Proximity Crafting recipes (zero icon crushing or horizontal scrollbars) and remapped 29 item icons in `items_v4.json` to matching pixel-art assets.
  - Fixed unreadable 7px world-space NPC nameplates (`NpcActor2D`), enabled UI font grayscale AA (`project.godot`), added opaque Guide Book backdrop + `[F1]`/`[Esc]` support on Main Menu & Gameplay, fixed `PlayerController2D` missing `player_died` emit, made `CraftingSystem2D` atomic on full inventories, stacked chest deposits, synced HUD Gold on shop buy/sell, prevented duplicate NPC assignment to the same room, updated Mine spawn offset `(0,2)`, synced `guide_v4.json`, fixed `test_v4_complete_qa.gd` autoload initialization, and updated `.github/workflows/export_and_deploy.yml` for v4.0 CI + x86_64/Web releases.

## [3.3.0] — Legacy 2.5D Tactical Edition
- Archived on `main` at commit `b64b03d`.

# GNOL Legacy — v4.6.0 Handoff Document (`main` / `v4.x.x`)

> **Versioning Policy**: Stay strictly on **`v4.x.x`** (`4.6.0` -> `4.7.0` -> ...) until full 1.0-grade polish. **Do NOT bump to v5.**

## What Shipped in `v4.6.0` ("Artisan Core & Seamless Frontier")

### 1. UX & Controls Polish
- **Mouse-Clickable 10-Slot Hotbar (`scripts/ui/hud_2d.gd`, `scripts/player/player_controller_2d.gd`)**:
  - Left-clicking any hotbar slot immediately selects it with hover border feedback and pointer cursor.
  - Added `Hud2D.is_mouse_over_hud()` guard in `PlayerController2D._physics_process()` so clicking hotbar slots never triggers accidental mining or swinging in the world.
  - Displays active Off-Hand utility and held tool/weapon durability `%` directly above the hotbar.

### 2. Seamless Anti-Tiling Environment & Painterly Hero Redesign
- **Generator (`tools/generate_v4_painterly_art.py`)**:
  - **Painterly Archivist-Explorer Hero (`assets/sprites/v4_player_hero.png`, `256×256` = 4×4 grid of `64×64`)**: Soft color-matched dark shading (no harsh black outlines), bronze pauldrons, flowing sage-slate cloak, warm leather tunic, glowing hip lantern, and grounded shadow harmonized directly with `Archive Golem`, `Ruin Beetle`, and `Conduit Wisp`. Legacy 168 PNGs remain untouched so `audit_sprite_contract.py` passes with 0 errors.
  - **Seamless `32×32` Toroidal Macro-Tile Terrain (`assets/tilesets/gnol_v4_terrain.png`, `128×128`)**: Every terrain tile ID (`0..15`) is rendered as a single `32×32` periodic macro-texture and sliced into 4 seamless quadrants indexed by `(cell.x & 1) + (cell.y & 1) * 2` in `ChunkManager2D`, completely eliminating grid/tiling seams. Removed the starter clearing checkerboard in `WorldGenerator2D`.
  - **Weathered Painterly Walls & Ores (`assets/tilesets/gnol_v4_walls.png`, `128×64`)**: 2-variant horizontally seamless stone/brick/ore blocks with sunlit bevels, moss tufts, and faceted crystal clusters.
  - **Painterly Objects (`assets/tilesets/gnol_v4_objects.png`, `128×32`)**: Organic multi-tone canopies, soft ground shadows, and **Tile 15 = Powered Automaton Drill**.

### 3. Smart Portable Release Distribution (`.github/workflows/export_and_deploy.yml`, `export_presets.cfg.example`)
- **Windows (`Windows Desktop`)**: `binary_format/embed_pck=false` exports a true portable bundle (`gnol_legacy.exe` + `gnol_legacy.pck` + `README.md` + `CHANGELOG.md`) zipped into `gnol-legacy-windows-x86_64-portable.zip`.
- **Linux (`Linux/X11`)**: `binary_format/embed_pck=true` exports a single self-contained executable (`gnol-legacy-linux-x86_64`) distributed **directly without a `.zip` wrapper**.

### 4. `v4.x.x_must_achieve.md` Core Keeper × Terraria Systems Implemented
- **Tier-Flagged Automated Drills (`scripts/systems/automation_drill_system.gd`)**: Craftable `Powered Automaton Drill` (`place_powered_drill`, Tile 15) mines adjacent ore/rock every 4s using the player's highest unlocked Boss `PowerTier` (Bridge #1) and auto-routes ore into adjacent chests.
- **Non-Destructive Durability Floor & Universal Scrap Parts (`scripts/systems/durability_scrap_system.gd`)**: Tools/weapons never vanish at 0 durability and retain `Tool-Power`, taking only a 60% swing-speed penalty (`1.60×` cooldown). Press `[R]` to repair to 100% using 2 `Universal Scrap Parts` (`mat_scrap_parts`).
- **Singular Active Off-Hand vs. 5 Passive Accessories + 90% Hard Dodge Cap (`scripts/player/inventory_component.gd`, `player_controller_2d.gd`)**: `[Space]` triggers the equipped Off-Hand (`off_dash_feather` Dash, `off_aegis_shield` 75% Guard, or `off_flare_lantern` Cavern Flare Pulse — Bridge #2); dodge chance hard-capped at `0.90`.
- **Split-Retention Corpse Recovery (`sandbox_world.gd`, `durability_scrap_system.gd`)**: On knockout, keep 100% of armor, accessories, Off-Hand, and 10-slot Hotbar; backpack slots (`10..39`) drop into a persistent Tombstone recovered with `[E]`.
- **Quick Assist & Proximity-Pooled Crafting (`scripts/systems/quick_assist_system.gd`, `crafting_system_2d.gd`)**: `[Q]` Quick-Heal (25s Potion Sickness), `[T]` Quick-Torch, `[K]` Quick-Stack into nearby chests, Boss-Locked Block Swap (Bridge #5), and Proximity-Pooled Crafting (up to 20 nearby chests within 10 tiles).
- **Pity-Capped Calibration Bench (`scripts/progression/reforge_tinker_system.gd`)**: 5-roll pity threshold guaranteeing top-tier prefix calibration.
- **Natural-Tile-Only Eclipse Eruption & Stratum Mutators (`world_generator_2d.gd`)**: Phase-2 diagonal veins never overwrite player-modified tiles (Bridge #4); Mine F21–30 applies declarative Stratum Mutators (`dim_light`, `corrosive_air`, `magnetic_kb`).

## Recommended Next Steps (`v4.7.0`)
1. **Inverted Concentric Contraction Mode**: Add optional Outer-Rim-to-Inner-Core Stratum map topology (`stratum_0.dat`, `stratum_n.dat`) with Core Conduits piping ore back to the Stratum 0 hub.
2. **2×2 Bulk Ore Boulders & Conveyors**: Expand `AutomationDrillSystem` with 1,800-ore 2×2 boulders and belt routing + Bedrock Taps on Stratum `-1`.
3. **1-Tile Wall-Face Light Cap & Persistent 1:1 Fog-of-War Minimap**: Paint solid wall faces onto the minimap while keeping unbreached interiors dark.
4. **In-Game Salvage & Off-Hand Slot UI**: Add a dedicated Off-Hand slot indicator and Salvage button inside `InventoryCraftUI`.

# GNOL Legacy — Agent Handoff Document (`v4.7.0`)

- **Repository**: `https://github.com/longme179/GNOL-Legacy.git` (Branch: `main`)
- **Current Version**: **`4.7.0`** (Strict rule: **stay on `v4.x.x` — NEVER bump to `v5`**)
- **Engine**: Godot 4.3+ / GDScript 2.0 (`gl_compatibility`, Pure 2D Top-Down 3/4)
- **Contract Status**:
  - `python3 tools/audit_sprite_contract.py` → **PASS** (168 PNGs across 5 dirs + 31 dye palettes, 0 errors)
  - `python3 tools/audit_v4_contract.py` → **PASS** (56 scripts all `<= 250` lines, 92 items, 59 recipes, 0 broken `res://` refs)

---

## 1. What Shipped in `v4.7.0`

### A. All 9 Playtest Visual, UX & Gameplay Fixes
1. **Day/Night Surface Spawning** (`scripts/world/world_spawner_2d.gd`): Surface monsters are suppressed during `DAWN`/`DAY`, active at `DUSK`/`NIGHT`, while Underground Mine floors (`active_floor >= 1`) retain 100% spawn rate at all times.
2. **Mouse Drag-and-Drop Inventory** (`scripts/ui/inv_slot_button.gd`, `scripts/ui/inventory_craft_ui.gd`): Full drag-and-drop swap & stack-merge across all 40 Hotbar + Backpack slots.
3. **Auto-Connected Vertical/Horizontal Walls** (`scripts/world/chunk_manager_2d.gd`, `assets/tilesets/gnol_v4_walls.png`): South-neighbor auto-tiling (`v=1` continuous roof when a wall sits south; `v=0` exposed 3D front face when south is open) + automatic north-neighbor repaint on tile edit.
4. **Upgraded Tools, Weapons, Stone, Ground & Hero Art** (`tools/generate_v4_painterly_art.py`): Painterly dark-fantasy overhaul for all 18 tool/weapon icons + 5 new v4.7 icons, seamless fissured stone/grass macro-tiles, and detailed hero (`v4_player_hero.png`).
5. **Tall 3×5 Trees with Behind-Tree Fade** (`scripts/world/tree_canopy_manager_2d.gd`): 1×1 opaque choppable stumps (`gnol_v4_objects.png`) paired with tall Oak & Frost Pine canopies (`v4_tree_oak_tall.png`, `v4_tree_frost_tall.png`) that fade smoothly to `alpha = 0.22` when the player walks behind them.
6. **Water Shorelines** (`assets/tilesets/gnol_v4_shores.png`, `ChunkManager2D.shore_layer`): 16-bitmask (`N=1, E=2, S=4, W=8`) sandy banks + foam lips around lakes and ponds.
7. **Warm Aged Walnut & Tarnished Brass UI Theme** (`scripts/ui/ui_theme_v4.gd`): Applied across `MainMenuV4`, `Hud2D`, `InventoryCraftUI`, `ChestShopUI`, `ProgressionJournalUI`, `GuideBookV4UI`, and `PauseMenuV4`.
8. **Visible Rune Tombstone** (`scripts/world/tombstone_visual_2d.gd`, `assets/v4_sprites/v4_tombstone.png`): Carved tombstone sprite, pulsing cyan `PointLight2D`, floating `"Tombstone (N) [E]"` label, and cyan minimap beacon.

### B. Master Scheme Stages A, B & C (`v4.x.x_must_achieve.md`)
- **Exploration**: `FogLightGrid2D` (1-tile wall-face light cap) + `Minimap2D` (`[N]` 1:1 persistent Fog-of-War full map).
- **Subterranean Logistics**: `OreBoulderSystem` (2×2 1,800-ore boulders + Bedrock Tap), `ConveyorLogisticsSystem` (4-dir belts `[V]` rotate + Core Conduits beaming ore to Surface Core Vault `(3,2)`), and Tagged Stratum Vaults (`ChestStorage2D.set_chest_linked`).
- **Gear Economy & Combat**: Salvage, 100%-refundable Gear Infusion (`+1..+5`, `+14%`/lv), 0.7s Heavy Melee Charge (`+40%` dmg), Ledge-Clamp Stagger (`1.0s` stun + `+25%` dmg), Stratum Re-Fracture (`StratumSaveManager`), and the 3-Minute Vertical Slice (`scenes/tests/ring2_vertical_slice.tscn`).

---

## 2. Architecture & Coding Rules for Next Agent (`v4.8.x`)
- **Strict `<= 250 lines` per `.gd` file**: Verified by `python3 tools/audit_v4_contract.py`.
- **GDScript 4 strict typing**: Avoid untyped variables, inline compound statements (`; if`, `; for`), and void ternary expressions.
- **Asset Separation**: Never add/remove files in `assets/sprites/` without updating the P4-T1 contract; place v4+ tilesets/sprites/icons in `assets/tilesets/`, `assets/v4_sprites/`, and `assets/v4_items/`.
- **Headless QA**: Run `godot --headless --path . -s res://scripts/tests/test_v4_complete_qa.gd` in CI or local Godot 4.3+ to verify all runtime assertions.

## 3. Recommended Next Focus (`v4.8.0`)
- Playtest the `scenes/tests/ring2_vertical_slice.tscn` showcase in Godot 4.3+ and tune conveyor speed, boulder spawn density, and Heavy Melee Charge feel.
- Add animated water shimmer frames + tree sway shader uniforms on `TreeCanopyManager2D` canopies.
- Expand Underground Stratum Biomes with distinct room-vault structures and conveyor splitter/filter blocks.

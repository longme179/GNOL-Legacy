# GNOL Legacy v4.8.0 — Design Specification & Architecture Plan
**Codename**: *Living Ruins & The Archive Core*  
**Base Commit**: `b25bdb7` (`v4.7.1`, branch `main`)  
**Target Version**: **`4.8.0`** (Strictly `v4.x.x` — never v5)

---

## 1. Design Goals
Address the three highest-impact depth gaps identified in the Starting → Endgame audit:
1. **Anti-Wiki World Signposting (Core Keeper "The Core" + Terraria Guide)**: Give players a physical centerpiece monument at spawn showing boss progress at a glance, plus dynamic state-aware guidance from Lyra.
2. **Exploration Payoff & Non-Craftable Relics (Terraria Underground Cabins + Core Keeper Scenes)**: Populate the 4-ring Surface and Underground Mines with hand-crafted micro-structures (**Ruined Guild Vaults** & **Ancient Challenge Shrines**) that reward exploration with unique relics that cannot be crafted.
3. **Farming/Fishing → Combat Synergy (Core Keeper 2-Ingredient Cooking Buffs)**: Connect Stardew farming and fishing directly into mining and boss preparation via 5-minute timed meal buffs displayed live on the HUD.

---

## 2. Feature Specifications

### A. Central Archive Core Monument (`scripts/world/archive_core_2d.gd`)
- **Location**: Surface Guild Clearing `(0, -6)` (visible immediately above spawn, hidden when `active_floor > 0`).
- **Visuals**: `48×48` painterly stone-and-brass monument (`assets/v4_sprites/v4_archive_core.png`) with 5 dynamically lit Boss Core sockets arranged in an arc:
  1. `boss_briar_stag` — Emerald (`#4be07a`)
  2. `boss_tide_automaton` — Sapphire (`#4ea6ff`)
  3. `boss_frost_archon` — Frost Cyan (`#78f0ff`)
  4. `boss_ember_titan` — Molten Ember (`#ff7432`)
  5. `boss_astral_wyrm` — Astral Gold-Violet (`#e8a8ff`)
- **Interaction (`[E]`)**: Reports sockets lit (`N/5`), active world tier, and exact coordinates/floor of the next undefeated Gatekeeper Boss.
- **Lighting**: Ambient `PointLight2D` energy scales from `0.65` (0/5) up to `1.55` (5/5) as bosses are defeated.

### B. Lyra Dynamic Progression Advisor (`scripts/progression/lyra_guidance_system.gd`)
- Pure static advisor (`LyraGuidanceSystem.get_next_hint(inv, state, housed_count)`) inspecting actual player inventory, defeated bosses, and housed NPC count to return the exact next concrete step across 12 milestones (Wood → Furnace → Copper Pick → Anvil → NPC Housing → Briar Stag → Iron Pick → Tide Automaton → Frostglass → Ember Titan → Eclipse F21–30 → Astral Wyrm → Complete).
- Surfaced via a dedicated **"Ask Lyra: What's Next?"** button inside Lyra's dialog (`ChestShopUI`) + toast banner.

### C. Pre-Built World Landmarks (`scripts/world/structure_manager_2d.gd`)
1. **Ruined Guild Vaults** (deterministic, stamped once per world save via `opened_vaults` persistence):
   - Surface Ring 1 `(26, -18)`, Ring 2 `(84, 24)`, Ring 3 `(-152, 30)`, Ring 4 `(-210, -28)`
   - Underground Mines: `F2 (12, -10)`, `F6 (-12, 10)`, `F11 (11, 11)`, `F16 (-11, -11)`
   - Structure: 5×5 brick/stone room with open south doorway, 2 standing torches, and a pre-stocked **Treasure Chest** (`ChestStorage2D`) holding tier-matched loot + **1 guaranteed non-craftable Exploration Relic** on key vaults + Heart/Starlight Crystals + Scrap/Infusion Cores.
2. **Ancient Challenge Shrines** (`v4_challenge_shrine.png`):
   - Placed at curated landmarks on Surface `(32, 26)` and Mine Floors `F3`, `F7`, `F12`, `F17`.
   - Interacting with `[E]` triggers a **3-wave enemy ambush**; defeating all waves (or surviving & clearing) drops guaranteed `item_infusion_core x2`, `mat_scrap_parts x6`, and Gold, marking the shrine cleared in `WorldSave`.

### D. 4 Non-Craftable Exploration Relics
| Item ID | Name | Type | Unique Behavior |
|---|---|---|---|
| `acc_hermes_boots` | Windstride Boots | Accessory | `+38 Move Speed` (massive traversal upgrade) |
| `acc_magnet_band` | Lodestone Magnet Band | Accessory | `+140px` automatic loot pickup pull radius in `DroppedItem2D` |
| `wpn_chakram_blade` | Sun-Brass Chakram | Weapon (`boomerang`) | Piercing thrown blade (pierce 4) that curves back to the player after `0.38s` |
| `off_grappling_hook` | Archivist Grappling Hook | Off-Hand (`[Space]`) | Fires a visible brass tether line up to 8 tiles toward cursor and zips player rapidly across water/lava/chasms |

### E. Core Keeper 2-Ingredient Timed Meal Buffs (`scripts/systems/food_buff_system.gd`)
- Craftable at `cauldron` (or `workbench` for starter `meal_delvers_stew`) from 2 farming/fishing ingredients; each lasts **300s (5 min)**, persists in `WorldSave`, and displays a live `MM:SS` badge on `Hud2D`:
  1. `meal_delvers_stew` (*Sunblossom Herb x2 + Guildstream Carp x1*): `+25% Mining Power` & `+20% Glow` (5m)
  2. `meal_vanguard_feast` (*Emberpepper Pod x2 + Frostglass Trout x1*): `+18% Weapon DMG` & `+5 DEF` (5m)
  3. `meal_starlit_broth` (*Moonberry Cluster x2 + Slime Gel x2*): `+35 Max MP` & `+4.0/s Mana Regen` (5m)
  4. `meal_zephyr_skewer` (*Frostwheat Sheaf x2 + Guildstream Carp x1*): `+24 Move Speed` & `+10% Dodge` (5m)

---

## 3. Technical Contracts & Verification
- Every `.gd` file strictly `<= 250 lines`, typed GDScript 4, zero inline compound statements.
- `python3 tools/audit_sprite_contract.py` → 0 errors (new art stays strictly in `assets/v4_sprites/` and `assets/v4_items/`).
- `python3 tools/audit_v4_contract.py` → 0 errors (`100` items, `63` recipes, `0` broken `res://` refs).
- Headless QA (`scripts/tests/test_v4_complete_qa.gd`) extended with v4.8.0 assertions + BFS progression reachability proof.

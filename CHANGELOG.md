# Changelog — GNOL Legacy

## [4.11.0] — Complete Zero-Reuse Pixelbolt Asset Overhaul, Bespoke Projectiles & 76-Profile Living Foley Audio
- **43 Pixelbolt-Powered Assets & Standard Pipeline (`tools/pixelbolt_recipes/` + `tools/render_pixelbolt_assets.mjs`)**:
  - **10 Animated 8-Frame VFX Sheets (`AnimatedFx2D`)**: `fx_slash_hit`, `fx_crit_burst`, `fx_fire_burst` (CPU fluid sim), `fx_frost_nova`, `fx_slime_splash`, `fx_heal_aura`, `fx_level_up`, `fx_shield_parry`, `fx_dust_puff`, and `fx_portal_vortex` (wave interference), wired into hits, crits, parries, heals, enemy elemental deaths, boss defeats, and Archive Core resonance.
  - **14 Animated 4-Frame Pixel Projectiles (`Projectile2D`, `BossPatternsV4`, `EnemyAI2D`)**: 4 player projectiles (`proj_arrow`, `proj_magic_bolt`, `proj_chakram`, `proj_summon_orb`), 5 dedicated per-boss projectiles (`proj_boss_briar`, `proj_boss_tide`, `proj_boss_frost`, `proj_boss_ember`, `proj_boss_astral`), 3 dedicated ranged-enemy projectiles (`proj_enemy_jelly`, `proj_enemy_wisp`, `proj_enemy_imp`), plus generic fallbacks — zero modulate-cloned orbs.
  - **4 Dedicated 2×2 Bulk Ore Boulders (`OreBoulderSystem`)**: `v4_boulder_copper`, `v4_boulder_iron`, `v4_boulder_frostglass`, and `v4_boulder_emberite` — replacing the shared boulder sprite.
  - **5 Dedicated Ancient Challenge Shrines (`StructureManager2D`)**: `v4_shrine_r1`, `v4_shrine_f3`, `v4_shrine_f7`, `v4_shrine_f12`, and `v4_shrine_f17` — unique biome monuments for every floor.
  - **10 Dedicated World-Placed Objects (`assets/tilesets/gnol_v4_objects.png`)**: Grounded 32×32 top-down 3/4 Pixelbolt sprites for Workbench, Furnace, Anvil, Cauldron, Chest, Bed, Standing Torch, Lantern Post, Boss Summon Altar, and Powered Drill — 100% decoupled from inventory icons.
- **76-Profile Zero-Overlap Living Foley Audio (`SfxBankV4`)**:
  - Added 16 new unique SFX profiles: 5 surface-aware footsteps (`step_grass`, `step_stone`, `step_sand`, `step_snow`, `step_wood`), `boomerang_catch`, `proj_hit_wall`, `dodge_whoosh`, `catch_splash`, `altar_summon`, `boss_slam`, `quest_complete`, `ui_open`, `ui_close`, `ui_tab`, and `inv_swap`.
- **Automated QA (`scripts/tests/test_v411_qa.gd`)**: Enforces 10/10 unique Pixelbolt VFX, 14/14 unique Pixelbolt projectiles, 4/4 unique Ore Boulders, 5/5 unique Challenge Shrines, and 76/76 unique synthesized SFX profiles.

## [4.10.0] — Zero-Clone Artisan Art & Complete Foley Audio Overhaul
- **23 Brand-New Bespoke Pixel-Art Sprites (`assets/v4_sprites/`)** — Zero clones, zero reused legacy sprites:
  - **5 Remaining Enemies** (`v4_enemy_ruin_beetle`, `v4_enemy_conduit_wisp`, `v4_enemy_ember_golem`, `v4_enemy_frost_stalker`, `v4_enemy_magma_imp`) completing 8/8 unique v4 enemies.
  - **5 Iconic 64×64 Bosses** (`v4_boss_briar_stag`, `v4_boss_tide_automaton`, `v4_boss_frost_archon`, `v4_boss_ember_titan`, `v4_boss_astral_wyrm`) replacing all legacy/mismatched boss sprites.
  - **5 Custom 48×48 Town NPCs** (`v4_npc_guide_lyra`, `v4_npc_smith_borin`, `v4_npc_merchant_pip`, `v4_npc_alchemist_mira`, `v4_npc_angler_finn`) eliminating the Finn/Borin clone and matching hero scale.
  - **6 Unique Secret Micro-POI Props** (`v4_poi_wayfarer_camp`, `v4_poi_sunken_pedestal`, `v4_poi_frost_geode`, `v4_poi_ember_cache`, `v4_poi_mine_cart`, `v4_poi_frozen_stash`) replacing the reused chest icon.
  - **2 World Polish Assets**: `v4_summon_minion.png` (celestial arcane familiar) and `v4_stump_ember.png` (dedicated charred ember tree stump).
- **Zero-Overlap 46-Profile Polyphonic Foley Audio Engine (`SfxBankV4` + `AudioDirector`)**:
  - Expanded to 16 voices with 4 synthesis modes (sculpted sweep, two-note chime/arpeggio, liquid/organic FM wobble, metallic FM bell/clang).
  - Eliminated every shared SFX across gameplay: distinct sounds for `consume`, `coin_buy`, `coin_sell`, `shield_raise`, `shield_block`, `bow_shoot`, `magic_cast`, `boomerang_throw`, `summon_bolt`, `swing_tool`, `block_place`, `hoe_till`, `water_splash`, `plant_seed`, `crop_harvest`, `cast_rod`, `pick_clink_fail`, `wood_break`, `shatter_ore`, `door_toggle`, `chest_open`, `bed_rest`, `stairs_climb`, `npc_talk`, `infuse_gear`, `salvage_gear`, `poi_discover`, `shrine_activate`, `core_activate`, `enemy_telegraph`, 4 material-specific enemy hit sounds, 5 unique per-boss entrance roars, `boss_death`, and `player_death`.
- **Automated QA (`scripts/tests/test_v410_qa.gd`)**: Enforces zero duplicate sprites and 44+ unique synthesized SFX profiles.

## [4.9.0] - 2026-12-17 — Combat Juice, Polyphonic Audio, Living Biomes & Secret Micro-POIs
### Combat Feel & Polyphonic Procedural Audio (`AudioDirector`, `VfxDirector2D`, `SwingTrail2D`, `EnemyAI2D`, `BossStateMachine2D`)
- **12-Voice Polyphonic Procedural SFX (`scripts/autoload/audio_director.gd`)**: Replaced single-voice chimes with 19 pre-baked 16-bit PCM procedural sound profiles (swings, heavy swings, hits, crits, metallic parry, material-specific stone/ore/wood mining hits, enemy death, boss roar/phase shift, telegraph warning, dash, shoot, and discovery chime) with pitch jitter and retrigger guard.
- **Sweeping Crescent Swing Trails & Tiered Impact Juice (`scripts/vfx/swing_trail_2d.gd`, `scripts/vfx/vfx_director_2d.gd`)**: Added animated crescent swing arcs, directional hit sparks, star bursts, tiered hitstop + directional camera kick, screen flashes, material-colored mining chips, and projectile motion trails + glowing cores.
- **Enemy Reactions, Weight Knockback & Fill-to-Edge Boss Telegraphs (`scripts/combat/enemy_ai_2d.gd`, `scripts/combat/boss_patterns_v4.gd`)**: Added enemy flinch, squash/stretch, death-pop silhouettes, double-death drop guard, knockback weights (light bats/slimes vs heavy golems), ranged & charge windup telegraphs, and fill-to-edge danger indicators on boss lanes and AoE rings.
### Living World, Custom Enemy Art & Secret Micro-POIs (`BiomeAmbience2D`, `MicroPoiManager2D`, `ChunkManager2D`, `TreeCanopyManager2D`)
- **Biome Weather & Depth-Banded Mine Lighting (`scripts/vfx/biome_ambience_2d.gd`, `scripts/world/day_night_cycle_2d.gd`)**: Added camera-following biome ambience particles (pollen, fireflies, aqueduct mist, frost snowdrifts, embers, cave dust, frost sparkles, void spores) occluded cleanly beneath `FogLightGrid2D`, organic torch flickering, and 5 depth-banded underground mine ambient tints.
- **Distinct Enemy Silhouettes, Lava Shores & Ember Trees (`data/v4/entities_v4.json`, `assets/v4_sprites/`, `assets/tilesets/gnol_v4_shores.png`)**: Wired custom painterly `32×32` sprites for *Mossy Guild Slime*, *Hollow Cave Bat*, and *Aqueduct Mist Jelly* with per-enemy tints/scales/weights + `ActorShadow` contact shadows, added cooling basalt & molten lava shorelines (`rows 2–3`), and rendered charred ember trees (`v4_tree_ember_tall.png`) across *Ember Basalt Caldera*.
- **6 Secret Micro-POIs (`scripts/world/micro_poi_manager_2d.gd`)**: Added 6 deterministic exploration caches across Surface Rings 1–4 and Mine Floors F4 & F13 (*Overgrown Wayfarer Camp*, *Sunken Relic Pedestal*, *Frostglass Crystal Geode*, *Caldera Smuggler's Cache*, *Abandoned Miner's Cart*, *Sealed Glacial Stash*) with shimmering cache visuals, chime rewards, and `WorldSave` persistence.
### Loop & Guardrails
- **Lyra Guidance Deadlock Fix & Strict Contract Audit (`scripts/progression/lyra_guidance_system.gd`, `tools/audit_v4_contract.py`)**: Aligned Lyra's progression chain with real pickaxe tiers (Copper → Iron → Frostglass → Emberite), added strict checks against inline compound statements and phantom item IDs, and added `scripts/tests/test_v49_qa.gd`.

## [4.8.4] - 2026-12-16 — Tree Y-Sort Fix, Unblockable Bosses + Cast Stance & 100% Item Descriptions
### World Rendering (`TreeCanopyManager2D`, `SandboxWorld`)
- **Proper Tree Y-Sort**: Moved `TreeCanopyManager2D` inside `entities_root` (`y_sort_enabled = true`, `z_index = 0`) and anchored each tall tree sprite's origin at its exact ground stump base (`offset = Vector2(-24, -76)`). Players standing south (in front) of trees now render cleanly on top of the trunk without head-clipping, adjacent trees sort naturally front-to-back, and walking north (behind) smoothly fades the canopy to `alpha = 0.22` while keeping the 1×1 stump opaque.
### Boss Combat Integrity (`BossStateMachine2D`, `BossPatternsV4`, `Projectile2D`, `WorldSpawner2D`)
- **Zero Terrain/Block Cheese**: Set Boss `collision_mask = 0` (keeping `collision_layer = 4` so player projectiles hit bosses while players never stick to them) and added `pierce_terrain = true` for all boss projectiles so neither bosses nor boss attacks can be blocked or trapped by walls, trees, or player-placed stations.
- **Stand-Still Casting Stance**: Bosses now halt immediately (`velocity = Vector2.ZERO`) throughout telegraph windups and hold a brief planted cast-lock (`0.45s` / `0.34s` / `0.25s` by phase) when unleashing non-dash abilities for crisp readability and counter-play.
### Complete Item Descriptions (`data/v4/items_v4.json`, `InventoryCraftUI`, `ChestShopUI`)
- **100/100 Items Documented**: Populated rich, gameplay-informative `"desc"` fields for all 82 previously undocumented items (100% coverage, 0 missing).
- **UI Display**: Wired item descriptions into Inventory slot tooltips, the Selected Hotbar info bar, Crafting recipe tooltips, and Chest/Guild Shop item tooltips.

## [4.8.3] - 2026-12-16 — World Visual Cohesion, Speed Calibration & Actor Collision Separation
### Placed Blocks & Doors (`ChunkManager2D`, `assets/tilesets/`)
- **Native 32x32 Placed Stations & Objects (`gnol_v4_objects.png` 256×64)**: Upgraded `ObjectLayer` to native `32×32` sub-pixel resolution (`scale = 0.5`, exact `16×16` grid & collision preserved). Workbench, Furnace, Anvil, Cauldron, Chest, Bed, Standing Torch, Lantern Post, and Powered Drill now composite directly from their `assets/v4_items/place_*.png` icons with soft grounded shadows — **100% identical to Crafting UI**.
- **Flush Full-Width Wooden Door & Wall Props (`gnol_v4_walls.png` 256×128)**: Upgraded `WallLayer` to native `32×32` (`scale = 0.5`). Redesigned Closed Door (tile 10), Open Door (tile 11), and synced `place_door.png` so timber doorposts and top lintel connect edge-to-edge (`0..31`) flush against Wood Walls with **zero grass gap**. Also upgraded Fence, Wall Torch, and Mine Ladders to native `32×32`.
### Hero & NPC Proportions, Movement Pace & Collision Fix
- **Calibrated Character Scale**: Tuned `PaperDoll2D` hero scale from `0.55` → `0.38` (`offset.y = -16.0`), `PlayerController2D` collision radius from `5.5` → `4.8` for smooth 1-tile doorway passage, and synced `NpcActor2D` scale to `0.38`/`0.42`.
- **Calmer Global Movement Pacing**: Reduced player `BASE_SPEED` (`108 → 84`) and `DASH_SPEED` (`245 → 200`), scaled enemy & boss movement speeds by `0.80×`, and lowered NPC wander speed (`26 → 20`) for crisper tactical control.
- **Zero Player-Enemy / Player-NPC Sticking**: Separated physics collision layers (`World=1`, `Player=2`, `Enemies/Bosses=4`, `NPCs=8`, `Projectiles mask=7`) so actors collide solidly with world tiles while never snagging or gluing the player to enemies, bosses, or NPCs.
### Water & Shoreline Overhaul
- **Zero-Seam Water & Organic Shores**: Unified Shallow (5) and Deep (6) water base RGB in `gnol_v4_terrain.png` with continuous 32×32 sinusoidal ripples and feathered radial depth shading; rebuilt `gnol_v4_shores.png` with transparent interiors, rounded inner corners, warm mossy-sand banks, and translucent aqua foam; updated `WorldGenerator2D` so deep water only spawns strictly inside lakes (never touching land directly).

## [4.8.2] - 2026-12-16 — Artisan Steel & Native 32x32 Pixel Art Overhaul
### Visual & Asset Overhaul (`assets/v4_items/` + `assets/v4_sprites/`)
- **Native 32x32 Item Icon Overhaul (100/100 Icons)**: Upgraded all 100 item icons from 16x16 (3–7 flat colors) to native **32x32** painterly pixel art with 6-stop hue-shifted material ramps, consistent top-left 45° lighting, specular rim highlights, and selective colored outlines (`sel-out`).
- **True Tier Silhouette Evolution**: Eliminated palette-swapped/duplicate silhouettes across all 5 Pickaxes (Wood → Copper → Iron → Frostglass → Emberite), Axes, Weapons (Copper Broadsword, Iron Halberd, Ember Warhammer, Hunter Bow, Frost Crossbow, Astral Staff, Wisp Tome, Eclipse Greatsword, Sun-Brass Chakram), Off-Hands, Armor (distinct Helms, Crowns, Cuirasses, Robes, Mantles), and Accessories (Sculpted Signet Ring, Chronometer, Hooded Mist Cloak, Astrolabe, Winged Boots, Magnet Band).
- **Material, Consumable & Boss Relic Craft**: Redesigned all ores, 3D isometric ingots, botanicals, seed packets, fish, steaming meal bowls + diagonal Zephyr Skewer, glass potion flasks, 5 unique Boss Summoner idols/relics, and 13 3/4-view placeable stations.
- **Upgraded World Sprites (5/9)**: Upgraded `v4_conveyor.png` (riveted brass rails & treads), `v4_challenge_shrine.png` (cracked obsidian obelisk & moss), `v4_core_conduit.png` (brass induction pylon), `v4_ore_boulder.png` (faceted granite + gleaming ore clusters), and `v4_archive_core.png` (gilded armillary monument).
- **Art Direction & Pipeline**: Added `docs/ART_DIRECTION_v4_8.md` and deterministic generator `tools/generate_v482_art_overhaul.py` (`tools/art_v482/`). Preserved `assets/sprites/` 100% untouched.

### Fixed — Visual QA Audit Fixes
- Updated Main Menu, Pause Menu, Guide Book, and Journal headers cleanly to `v4.8.2`.
- Cleared a 3×2 exterior south approach porch outside all 8 Ruined Guild Vaults (`scripts/world/structure_manager_2d.gd`) so procedural cliffs/trees never seal the south vault doorway.
- Balanced `ArchiveCore2D` PointLight2D energy and added dark backing rims to all 5 Boss Core sockets so lit sockets read crisply in daylight; added a semi-transparent walnut backdrop pill behind `Hud2D` floating toasts.

## [4.8.1] - 2026-12-16 — Sovereigns & Steel (3-Phase Telegraphed Bosses, Crits & Perfect Parry)

### Added — Unique 3-Phase Telegraphed Gatekeeper Bosses (Pillar 2)
- **Unique Per-Boss Attack Profiles (`scripts/combat/boss_patterns_v4.gd`, `scripts/combat/boss_state_machine_2d.gd`)**: Every Gatekeeper Boss now shifts across **3 true phases** (`Phase 1` → `Enraged Phase 2` at `60% HP` → `Desperation Phase 3` at `25% HP`) with visible **Ground Telegraph Lanes & Expanding AoE Danger Rings** (`0.44s`–`0.62s` windup) before major attacks land:
  - *Briar Stag Sovereign*: Antler Lane Charge, Thorn Fan Volley, Root Ring Burst.
  - *Sunken Tide Automaton*: Hydro Spiral Barrage, Telegraphed Tidal Slam AoE, Geyser Charge.
  - *Frostglass Archon*: Frostblink Flank Teleport, Cross-Ice Shatter, Prism Nova.
  - *Ember Basalt Titan*: Magma Meteor AoE Slam, Molten Wave Volley, Tectonic Charge.
  - *Astral Archive Wyrm*: Counter-Rotating Astral Vortex, Phase Blink Ambush, Eclipse Supernova.
- **Guaranteed Boss Infusion Reward**: Every defeated Gatekeeper Boss now drops a guaranteed `item_infusion_core` alongside its Treasure Table.

### Added — Combat Feel, Critical Hits, 3-Hit Combo & Perfect Parry (Pillar 4)
- **3-Hit Melee Combo Cadence (`scripts/player/player_controller_2d.gd`, `scripts/world/world_spawner_2d.gd`)**: Chaining melee swings within `0.85s` triggers a 3rd-hit Finisher (`+25%` damage, wider golden slash arc, heavier knockback).
- **Critical Hit System & Micro-Hitstop (`scripts/vfx/vfx_director_2d.gd`, `scripts/combat/enemy_ai_2d.gd`)**: `10%` base Crit chance (`+12%` at Combat Lv3; `0.7s` Heavy Charge guarantees a `1.5×` **CRIT!**) with bold gold `CRIT! N` floating text, screen shake, and `0.036s` micro-hitstop (safely restored in `_exit_tree()`).
- **Perfect Guard / Parry (`scripts/player/player_controller_2d.gd`)**: Blocking with `off_aegis_shield` within `0.22s` of impact triggers **PARRY!** (`0` damage taken, `+15` Stamina, `+10` MP, golden shockwave, micro-hitstop, and `1.5×` counter-strike damage to nearby attackers).
- **Dash Afterimage Ghosts & Enemy Charge Windup**: Dashing and Grappling spawn fading afterimage ghosts; `charge` enemies flash amber for `0.34s` before lunging.
- **Guide & QA**: Added Guide Book Chapter 11 (`data/v4/guide_v4.json`) and dedicated `scripts/tests/test_v481_qa.gd`.

## [4.8.0] - 2026-12-16 — Living Ruins & The Archive Core

### Added — Anti-Wiki World Signposting (Pillar 6)
- **Central Archive Core Monument (`scripts/world/archive_core_2d.gd`, `assets/v4_sprites/v4_archive_core.png`)**: Placed at Surface `(0, -6)` with 5 dynamically lit Boss Core sockets (Emerald, Sapphire, Frost Cyan, Molten Ember, Astral Violet) and scaling ambient `PointLight2D`. Press `[E]` to inspect sockets lit (`N/5`) and the exact next Gatekeeper Boss + biome/floor target.
- **Lyra Dynamic Progression Advisor (`scripts/progression/lyra_guidance_system.gd`, `scripts/ui/chest_shop_ui.gd`)**: Added **"Ask Lyra: What's Next?"** inside Lyra's dialog, reading live inventory, boss defeats, and housed NPC count across 12 milestones.

### Added — Pre-Built World Landmarks & 4 Non-Craftable Exploration Relics (Pillar 1)
- **Ruined Guild Vaults (`scripts/world/structure_manager_2d.gd`)**: 8 deterministic 5×5 brick/stone chambers across Surface Rings 1–4 and Mine Floors `F2`, `F6`, `F11`, `F16`, with south doorways, 2 torches, and pre-stocked Treasure Chests persisted in `WorldSave`.
- **Ancient Challenge Shrines (`assets/v4_sprites/v4_challenge_shrine.png`)**: 5 combat landmarks (`Surface (32,26)`, `Mine F3/F7/F12/F17`) — pressing `[E]` triggers a 3-wave ambush awarding guaranteed `item_infusion_core x2`, `mat_scrap_parts x6`, and Gold.
- **4 Non-Craftable Exploration Relics** (`assets/v4_items/`):
  - `acc_hermes_boots` (*Windstride Boots*): `+38 Move Speed`
  - `acc_magnet_band` (*Lodestone Magnet Band*): `+140px` automatic loot pull radius (`DroppedItem2D`, `InventoryComponent`)
  - `wpn_chakram_blade` (*Sun-Brass Chakram*): Piercing (4) returning boomerang (`Projectile2D`, `WorldSpawner2D`)
  - `off_grappling_hook` (*Archivist Grappling Hook*): Off-Hand `[Space]` fires a visible brass tether up to 8 tiles toward cursor and zips player rapidly (`PlayerController2D`)

### Added — Core Keeper 2-Ingredient Timed Meal Buffs (Pillar 3)
- **Timed Meal Buffs (`scripts/systems/food_buff_system.gd`, `scripts/ui/hud_2d.gd`)**: 4 craftable 2-ingredient meals (`meal_delvers_stew`, `meal_vanguard_feast`, `meal_starlit_broth`, `meal_zephyr_skewer`) granting 5-minute (`300s`) timed buffs (`+25% Mining Power`, `+18% DMG & +5 DEF`, `+35 Max MP & +4/s Regen`, `+24 Speed & +10% Dodge`), persisted in `WorldSave` with a live `MM:SS` countdown badge on `Hud2D`.

### Fixed & Expanded
- **Chest/Shop Icon Layout Guard (`scripts/ui/chest_shop_ui.gd`)**: Replaced `Button.expand_icon = true` with fixed `24×24` `TextureRect` + `Label` rows to prevent Godot 4 icon blow-up.
- **Catalog & QA**: Expanded to **100 items**, **63 recipes**, **10 Guide Book chapters**, and added dedicated `scripts/tests/test_v48_qa.gd` + `docs/SPEC_v4_8.md` + `docs/HANDOFF_v4_8.md`.

## [4.7.1] - 2026-12-16 — Crafting UI Layout Fix & Copper-to-Iron Progression Deadlock Fix

### Fixed
- **Crafting UI Icon Blow-Up & Scroll-Jump (`scripts/ui/inventory_craft_ui.gd`)**: Replaced `Button.icon + expand_icon` (which exploded the Workbench icon to full-row height when paired with autowrap inside `ScrollContainer`) with a fixed `28×28` `TextureRect` + `Label` inside each recipe row, immediately detached stale rows (`remove_child` before `queue_free`), and preserved `ScrollContainer.scroll_vertical` across `refresh()` so clicking Craft never jumps the list.
- **Copper → Iron Progression Deadlock (`data/v4/recipes_v4.json`)**: Resolved the chicken-and-egg soft-lock where `tool_copper_pick` required an Anvil while `place_anvil` required `bar_iron` (which required `tool_copper_pick` to mine). Moved Copper-tier starter gear (`rec_copper_pick`, `rec_copper_blade`, `rec_copper_helm`, `rec_copper_mail`, `rec_sum_briar`) to `workbench`, updated `rec_anvil` to require `bar_copper x5 + mat_stone x8`, and verified the full Wood → Copper → Iron → Frostglass → Emberite progression chain.

## [4.7.0] - 2026-12-16 — Concentric Contraction, Subterranean Logistics & Painterly Art Wave 2

### Added — Visual Overhaul Wave 2 & Playtest Fixes (All 9 Feedback Items)
- **Day/Night Surface Monster Spawning (`scripts/world/world_spawner_2d.gd`)**: Surface overworld monsters retreat during Daylight (`DAWN` / `DAY`, near-zero spawn cap) so farming, building, and town organization feel peaceful; Dusk & Night restore full threats, while **Underground Mine Strata (F1–F30) preserve 100% spawn density at all hours**.
- **Full Mouse Drag-and-Drop Inventory (`scripts/ui/inv_slot_button.gd`, `scripts/ui/inventory_craft_ui.gd`)**: Drag any item across all 40 Hotbar and Backpack slots to swap positions or merge identical stacks cleanly.
- **Auto-Connected Vertical & Horizontal Walls (`scripts/world/chunk_manager_2d.gd`, `assets/tilesets/gnol_v4_walls.png`)**: Eliminated the "unconnected" look on vertical wall runs via south-neighbor auto-tiling (`v=1` continuous roof/top when a solid wall sits south; `v=0` exposed 3D front face only when south is open) with automatic north-neighbor repainting on placement/mining.
- **Upgraded Painterly Tools, Weapons, Stone, Ground & Hero (`tools/generate_v4_painterly_art.py`)**: Redesigned all 18 tool/weapon icons + 5 new v4.7 icons (`assets/v4_items/`), weathered fissured stone/terrain macro-tiles (`gnol_v4_terrain.png`), and riveted-brigandine hero (`v4_player_hero.png`) to match the painterly quality of *Mortar Sentinel* and *Lyra*.
- **Tall 3×5 Trees with Behind-Tree Fade-Out (`scripts/world/tree_canopy_manager_2d.gd`)**: Preserved 1×1 choppable opaque Oak & Frost Pine stumps (`gnol_v4_objects.png`) while rendering towering painterly canopies (`v4_tree_oak_tall.png`, `v4_tree_frost_tall.png`) that smoothly fade to `alpha = 0.22` when the player walks behind them.
- **Lakes & Water Shorelines (`assets/tilesets/gnol_v4_shores.png`, `ChunkManager2D.shore_layer`)**: Added automatic 16-bitmask (`N=1, E=2, S=4, W=8`) sandy/muddy banks and animated foam lips around every water body.
- **Warm Aged Walnut & Tarnished Brass UI Redesign (`scripts/ui/ui_theme_v4.gd`)**: Migrated Main Menu, HUD, Inventory/Crafting, Chest/Shop, Progression Journal, Guide Book, and Pause Menu off generic purple/yellow panels onto a cohesive Aged Walnut Timber, Espresso Charcoal, Tarnished Brass, and Cream Parchment palette.
- **Visible Rune Tombstone (`scripts/world/tombstone_visual_2d.gd`, `assets/v4_sprites/v4_tombstone.png`)**: Fixed the invisible tombstone bug with a carved rune monument, pulsing cyan `PointLight2D`, floating `"Tombstone (N) [E]"` prompt, and cyan minimap beacon.

### Added — Master Plan Stages A, B & C (`v4.x.x_must_achieve.md`)
- **Stage A — Exploration & Visibility**: 1-Tile Wall-Face Light Cap (`scripts/world/fog_light_grid_2d.gd`) and 1:1 Persistent Fog-of-War Full-Map toggle (`[N]`, `scripts/ui/minimap_2d.gd`).
- **Stage B — Logistics, Extraction & Salvage**:
  - **2×2 Bulk Ore Boulders (`scripts/systems/ore_boulder_system.gd`)**: 1,800-ore subterranean deposits with infinite Bedrock Tap trickle upon depletion.
  - **4-Dir Brass Conveyor Belts & Core Teleport Conduits (`scripts/systems/conveyor_logistics_system.gd`)**: Press `[V]` to rotate belt direction; pipe Powered Automaton Drill output straight into the Surface Core Supply Vault `(3,2)`.
  - **Tagged Stratum Vaults**: Per-chest `[Link to Crafting Pool]` toggle in `ChestShopUI` respected by `[I]` Crafting and `[K]` Quick-Stack.
  - **Salvage & 100%-Refundable Gear Infusion**: Salvage spare gear for Universal Scrap Parts, Infuse weapons/pickaxes up to `+5` (`+14%` per level) with Arcane Infusion Cores, and De-Infuse anytime for a 100% Core refund.
- **Stage C — Combat, Contraction & Vertical Slice**:
  - **0.7s Heavy Melee Charge (`+40%` DMG)** & **Ledge-Clamp Stagger** (`1.0s` stun + `+25%` bonus damage when knocked into a wall, `scripts/combat/enemy_ai_2d.gd`).
  - **Stratum Re-Fracture (`scripts/world/stratum_save_manager.gd`)**: Use a *Stratum Fracture Detonator* underground to refresh veins & 2×2 boulders on the active floor while preserving Surface builds and Core Vault.
  - **3-Minute Ring-2 Vertical Slice (`scenes/tests/ring2_vertical_slice.tscn`, `scripts/world/ring2_vertical_slice.gd`)** + expanded **92 items / 59 recipes / 9 Guide chapters** and updated headless QA suite (`scripts/tests/test_v4_complete_qa.gd`).

### Fixed — Pre-Merge Code Audit & Reliability Fixes
- Fixed compile errors in `InventoryCraftUI` (`DurabilityScrapSystem.salvage_slot()` Dictionary return check) and `Ring2VerticalSlice` (`record_boss_kill` 2-arg signature).
- Fixed critical silent ore data-loss bug where `ChestStorage2D.get_chest_slots()` returned a copy array, causing Drills, Conveyors, and Core Conduits to drop ore inserted into empty chest slots — added `ChestStorage2D.insert_into_chest()` mutating storage directly.
- Fixed `StratumSaveManager.infuse_slot()` calling nonexistent `inv.remove_item()` (switched to `consume_item()` + weapon/tool type guard + full-backpack overflow guard on De-Infuse) and persisted `stratum_seed_offsets` across save/load.
- Added `[V]` conveyor direction toast feedback, solid-wall placement guard, pickaxe conveyor/conduit retrieval drops, Surface visual rebuild on mine death, `[Esc]` close for `[N]` expanded full-map, HUD drag-off heavy melee charge guard, and scene-transition particle/minimap cleanup.
- Visual QA Polish: Centered `[N]` Persistent Exploration Map overlay with dark scrim, title & beacon legend (fixing minimap anchor drift on collapse), unshaded `FogLightGrid2D` Euclidean radial light falloff, crisp Tombstone runes & Drill lighting, `[I]` `+N` infusion badges & selected-item strip, `[J]` active tab brass highlight, and brighter hotbar slot indices.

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

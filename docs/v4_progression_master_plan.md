# GNOL Legacy v4.x — Deep Progression Master Plan (Blueprint for v4.2 → v4.5)

> **Status**: Design & Architecture Specification ONLY (intentionally **not yet implemented** in `v4.1.0` per project roadmap).
> **Versioning Rule**: Stay on **`v4.x.x`** (`v4.2.0`, `v4.3.0`, `v4.4.0`, `v4.5.0`) — **do NOT bump to v5**.
> **Target Engine**: Godot 4.3+ (`gl_compatibility`), Pure 2D, strict GDScript 4 typing, `<= 250 lines` per `.gd` file.

---

## 1. Design Vision: Terraria Power Escalation × Stardew Valley Cozy Mastery

GNOL Legacy's progression bridges two complementary loops so players always have both **short-term cozy goals** (farming, cooking, befriending Guild NPCs, decorating) and **long-term power milestones** (smelting higher ore tiers, forging class loadouts, unlocking deeper mine elevators, defeating multi-phase bosses, and triggering a world-wide Eclipse Awakening).

### Core Pillars
1. **Six-Tier Material & Biome Spine**: Every ore tier visibly unlocks new pickaxe power, crafting stations, armor set bonuses, and deeper Mine Shaft elevators.
2. **World-State Milestones**: Defeating each Boss permanently evolves the world (unlocks new Guild NPCs, expands shop inventories, lowers Mine Shaft barrier seals, and triggers new Night Events).
3. **Permanent Character Growth**: Heart Crystals (Max HP), Starlight Shards (Max Mana), and 4 Active Skill Mastery Tracks (*Mining*, *Farming & Foraging*, *Fishing*, *Combat*) with perk choices at Levels 3, 6, and 10.
4. **Guild Archive Bundles & Seasonal Calendar (Stardew Layer)**: 4 Seasons (*Spring, Summer, Autumn, Winter*, 14 days each) + an Archive Restoration Hall where donating seasonal crops, fish, ores, and relics permanently upgrades village infrastructure (Minecart Fast-Travel, Greenhouse, Guild Forge, Pier Dock).
5. **Class Identity & Accessory Tinkering (Terraria Layer)**: Distinct set bonuses for Melee, Ranged, Magic, and Summon armor sets, plus a **Tinker's Bench** to combine accessories and **Reforge Modifiers** (*Keen, Guarding, Arcane, Mythic, Legendary*) via Borin the Runesmith.

---

## 2. The 6-Tier Progression Spine

| Tier | Zone / Depth | Core Materials | Key Crafting Station | Gatekeeper Boss | World & Gameplay Unlocks |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **Tier 0** | Guild Clearing (Surface center) | Wood, Stone, Gel, Sunblossom | Hand → Workbench | *None (Tutorial)* | Starter cabin, Lyra the Archivist, Basic Tools, Wooden Chests |
| **Tier 1** | Mossy Guildlands / Mines **F1–5** | Copper Ore, Moonberry, Guild Carp | Furnace + Anvil | **Briar Stag Sovereign** | Unlocks **Mine Elevator F5**, Borin's Reforging, Herb Drying Rack, Copper Set Bonus |
| **Tier 2** | Sunken Aqueduct / Mines **F6–10** | Iron Ore, Aqueduct Eel, Clay | Tinker's Bench | **Sunken Tide Automaton** | Unlocks **Mine Elevator F10**, Accessory Combining, Sprinkler (3×3 auto-water), Iron Set Bonus |
| **Tier 3** | Frostglass Hollow / Mines **F11–15** | Gold Ore, Frostglass, Frostwheat | Runic Loom + Cauldron | **Frostglass Archon** | Unlocks **Mine Elevator F15**, Pip's Rare Relics, Frost-forged Weapons, 2nd Minion Slot |
| **Tier 4** | Ember Basalt Caldera / Mines **F16–20** | Emberite, Obsidian, Emberpepper | Hellforge Anvil | **Ember Basalt Titan** | Unlocks **Mine Elevator F20**, Lava-proof Fishing Rod, Triggers **Eclipse Awakening** |
| **Tier 5** | Post-Eclipse World (All Rings + Abyssal Mines **F21–30**) | Astral Shards, Eclipse Cores | Astral Altar | **Astral Archive Wyrm** | Post-game Hardmode variants of all 4 biomes, Mythic Cosmetics, Endless Archive Mastery |

---

## 3. World-State Progression & "Eclipse Awakening"

Tracked in a dedicated `WorldProgressState` dictionary inside `WorldSave`:
- **`bosses_defeated: Array[String]`**: Records first-kill and kill-count for every Boss.
- **`mine_elevator_max: int`**: Unlocks permanent elevator checkpoints every 5 floors (`5, 10, 15, 20, 25, 30`) once reached + corresponding tier Boss defeated.
- **`eclipse_awakened: bool`**: Flips to `true` after defeating **Ember Basalt Titan**:
  - Spawns Astral Shard veins in underground floors `F15–30`.
  - Upgrades Blood Moon & Starfall enemy tables with rare Eclipse Essence drops.
  - Unlocks Tier-5 recipes at the Astral Altar and enables **Astral Archive Wyrm** summoning.
- **`archive_bundles_completed: Array[String]`**:
  1. *Meadow Harvest Bundle* (4 seasonal crops) → Unlocks **Guild Greenhouse** (crops grow in any season).
  2. *Guild Smelter Bundle* (Copper/Iron/Gold/Frostglass bars) → Unlocks **Minecart Fast-Travel** between 4 surface biome waystones.
  3. *Angler's Ledger Bundle* (4 biome fish) → Unlocks **Quality Bait & Tackle** in Finn's shop.
  4. *Arcane Relic Bundle* (Boss drops + Potions) → Unlocks **Global +10% Crit & +1 Minion Cap** Guild Blessing.

---

## 4. Character Progression Systems

### 4.1 Permanent Vitals Upgrades (Terraria-style)
- **Heart Crystal** (mined in Mines F3+ or dropped by chests/bosses): Permanently adds **+20 Max HP** (usable up to 10×: `100 → 300 Max HP`).
- **Starlight Crystal** (crafted from 5 Starfall Shards during Starfall nights): Permanently adds **+20 Max Mana** (usable up to 5×: `50 → 150 Max Mana`).

### 4.2 Four Skill Mastery Tracks (Stardew-style, Lv. 1 → 10)
XP is earned naturally by playing — no tedious grinding required:
1. **Mining & Smithing** (XP per mined rock/ore/smelted bar):
   - *Passive*: `+4%` pickaxe speed per level.
   - *Lv. 3 Choice*: **Prospector** (+20% double ore chance) vs. **Delver** (+15% light radius & +10% move speed underground).
   - *Lv. 6 Choice*: **Master Smelter** (25% chance to save coal/ore) vs. **Gem Hunter** (extra Heart Crystal / rare gem drops).
2. **Farming & Foraging** (XP per harvested crop/chopped tree):
   - *Passive*: `+5%` crop sell value per level.
   - *Lv. 3 Choice*: **Botanist** (15% chance for Gold-Star 2× value crops) vs. **Artisan** (+25% cooked food & potion buff duration).
   - *Lv. 6 Choice*: **Sprinkler Engineer** (unlocks 5×5 Gold Sprinkler) vs. **Green Thumb** (20% chance watered soil stays watered overnight).
3. **Fishing** (XP per caught fish):
   - *Passive*: `+4px` wider green catch zone per level.
   - *Lv. 3 Choice*: **Treasure Hunter** (+25% sunken chest chance while fishing) vs. **Quick Reel** (faster bite & higher rare fish weight).
4. **Combat Mastery** (XP per enemy/boss defeat):
   - *Passive*: `+3%` damage per level.
   - *Lv. 3 Choice*: Class specialization perk (*Vanguard Melee*, *Sharpshooter Ranged*, *Archmage Mana Regen*, or *Wisp Lord +1 Summon*).

### 4.3 Class Set Bonuses & Reforging
- Wearing matching 3-piece armor grants a **Set Bonus** (e.g., *Copper*: +15% mining speed; *Iron*: +4 Defense & thorns; *Frostglass*: +25% Magic crit & frost slow; *Emberite*: Fire immunity + burn aura; *Astral*: +2 Minions & dash leaves damaging star trail).
- **Reforge Prefixes** (paid in Gold at Borin): 12 prefixes (`Broken`, `Keen`, `Swift`, `Forceful`, `Guarding`, `Arcane`, `Mythic`, `Legendary`) altering item stats by `-10%` to `+18%`.

---

## 5. Stardew Village, Seasons & NPC Friendship

- **4-Season Calendar (14 Days / Season = 56-Day Year)**:
  - *Spring*: Sunblossom, gentle rain (auto-waters all surface crops!).
  - *Summer*: Emberpepper, Starfall frequency up.
  - *Autumn*: Moonberry, golden leaf particles, Harvest Festival (Day 14).
  - *Winter*: Frostwheat, snowfall particles, Frostglass Festival (Day 14).
- **NPC Friendship (0–10 Hearts)**:
  - Talking daily (+10 pts), gifting loved items (+50 pts), completing daily Guild Board quests (+80 pts).
  - *3 Hearts*: 15% shop discount + personal lore dialogue.
  - *6 Hearts*: Unique crafting recipe gift (e.g., Mira teaches *Elixir of Second Wind*).
  - *10 Hearts*: Exclusive Vanity Cosmetic + Dye Palette unlocked!

---

## 6. Proposed Data Schema & Modular Architecture (`<= 250 lines/file`)

### New Data Files (`data/v4/`)
- `data/v4/progression_v4.json`: Defines `tiers`, `milestones`, `skill_tracks` (XP curves + perk trees), `archive_bundles`, `seasons`, `reforge_prefixes`, `armor_sets`.
- `data/v4/quests_v4.json`: Daily Guild Board quests & NPC heart-event dialogues.

### New Scripts (`scripts/progression/`, strictly `<= 250` lines each)
1. `scripts/progression/progression_state.gd` — Holds `bosses_defeated`, `mine_elevator_max`, `eclipse_awakened`, `heart_crystals_used`, `mana_crystals_used`, `skill_xp`, `selected_perks`, `npc_hearts`, `completed_bundles`; full `to_dict()` / `apply_dict()`.
2. `scripts/progression/skill_mastery_system.gd` — Grants XP, computes level-ups, applies perk multipliers to mining, farming, fishing, and combat.
3. `scripts/progression/season_weather_system.gd` — Extends `DayNightCycle2D` with Spring/Summer/Autumn/Winter, rainy days (auto-water surface crops), and seasonal tinting.
4. `scripts/progression/archive_bundle_system.gd` — Handles Archive Hall bundle donations and permanent world unlocks.
5. `scripts/progression/reforge_tinker_system.gd` — Applies prefix rolls to weapons/accessories and combines accessories at the Tinker's Bench.
6. `scripts/ui/progression_journal_ui.gd` — `[J]` Progression Journal UI with 4 tabs: *Milestones & Bosses*, *Skill Trees*, *Archive Bundles*, and *NPC Friendship*.

### New `EventBus` Signals
```gdscript
signal milestone_unlocked(milestone_id: String, title: String)
signal skill_leveled_up(track_id: String, new_level: int)
signal season_changed(season_id: StringName, day_in_season: int, weather_id: StringName)
signal bundle_completed(bundle_id: String, reward_text: String)
signal npc_friendship_changed(npc_id: String, hearts: int)
```

---

## 7. Recommended Phased Implementation Roadmap (For Handoff Agents)

- **`v4.2.0` — Core Progression Spine & Skills**: Implement `progression_state.gd`, `skill_mastery_system.gd`, Heart/Starlight Crystals, Mine Elevators (F5/10/15/20), Boss kill milestones, and `[J]` Progression Journal UI.
- **`v4.3.0` — Seasons, Weather & Archive Bundles**: Implement 4-season calendar, rainy-day auto-watering, seasonal crop rules, and the 4 Archive Bundles with world unlocks (Greenhouse, Waystones).
- **`v4.4.0` — Class Set Bonuses, Reforging & Tinker's Bench**: Implement armor set bonuses, accessory combining, Borin's Reforge UI, and per-item modifier persistence.
- **`v4.5.0` — Eclipse Awakening (Hardmode) & NPC Hearts**: Implement post-Ember-Titan world shift, Abyssal Mines F21–30, NPC gift/heart events, and Guild Quest Board.

# GNOL Legacy v4.0 — Pure 2D Action-Sandbox RPG

**Terraria Progression × Stardew Valley Top-Down 3/4 Exploration** built in **Godot 4.3+** (`gl_compatibility`).

## What's New in v4.0 (`v4-rewrite`)
- **Pure 2D Pixel-Perfect Engine**: Rebuilt from the ground up with `Node2D`, 3-layer `TileMapLayer` (`Ground`, `Wall`, `Object`), `YSort`, `CanvasModulate` dynamic lighting, and `PointLight2D` torches/furnaces.
- **Seamless 4-Ring 512×512 Overworld + 20-Floor Underground Mines**:
  - Explore *Mossy Guildlands → Sunken Aqueduct → Frostglass Hollow → Ember Basalt Caldera* seamlessly with 32×32 chunk streaming.
  - Descend the Mine Ladder at `(0, -5)` into Stardew-style multi-floor **Underground Mine Shafts (Floors 1–20)** rich in Copper, Iron, Gold, Frostglass, Emberite, and Obsidian.
- **Terraria-Inspired Mining, Building & Proximity Crafting**:
  - Pickaxes, Axes, Hoes, Watering Cans, Fishing Rods, Doors, Wooden Chests (20 slots), and 32 proximity recipes across Hand, Workbench, Furnace, Anvil, and Alchemist Cauldron.
- **4 Real-Time Combat Classes & 5 Multi-Phase Bosses**:
  - Melee Swords, Ranged Bows, Magic Staffs, and Summon Wisp Minions.
  - Challenge 5 multi-phase bosses (*Briar Stag Sovereign*, *Aqueduct Leviathan*, *Frostglass Wyrm*, *Ember Caldera Golem*, *Archivist of the Eclipse*).
- **Stardew Valley Farming, Fishing, Day/Night & Guild NPC Housing**:
  - Till, plant, water, and harvest crops across a 24h Day/Night cycle (`Blood Moon` & `Starfall` events).
  - Timing-bar Fishing Minigame with biome-specific fish pools.
  - Flood-fill Room Housing Validator (`[H]`) to attract all 5 Guild NPCs with Gold trading shops.
- **100% Preserved Pixel-Art Cosmetics & Dyes**:
  - 7-layer `PaperDoll2D` rig supporting all 52 cosmetics and 31 real-time RGB dye palettes (`[F2]`).

## Controls
- `WASD / Arrows`: 8-directional movement | `Space / Shift`: Dash (i-frames)
- `Left-Click`: Mine / Chop / Attack / Cast / Place / Plant / Fish
- `Right-Click / E`: Interact (Doors, Chests, Beds, Crops, Mine Ladders, Boss Altars, NPCs)
- `1-0 / Mouse Wheel`: Hotbar | `I / Tab`: Inventory & Proximity Crafting
- `H`: Check Room Housing | `F1`: Adventurer's Guide Book | `F2`: Cycle Dye Palette | `F5`: Save World | `M`: Mute | `Esc`: Pause

## Running Headless QA
```bash
godot --headless --path . -s res://scripts/tests/test_v4_complete_qa.gd
```

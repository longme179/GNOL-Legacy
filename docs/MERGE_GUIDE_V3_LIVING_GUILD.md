# GNOL-Legacy v3.0 — "The Living Guild & Sandbox Frontier" Merge Guide

Clean delta package built directly on top of `GNOL-Legacy` **v2.0.0 (`b4587f7`)**, implementing all 4 Pillars inspired by **Minecraft, Terraria, Core Keeper, RPG Maker, and Stardew Valley**:

- **Pillar A (Core Keeper × Minecraft):** 4 Biome Resource Nodes (`64×64`), 3 Hideout Crafting Stations (`Anvil`, `Cauldron`, `Workbench`), atomic `CraftingSystem` (22 recipes: Tool Tiers, 6 Tactical Potions `[Q]` in Rift, 6 Accessories, 5 Boss Summoners, Utilities) & 100% keyboard `CraftingModal` (`[C]`).
- **Pillar B (Stardew Valley):** 6 Expedition-Synced Herb Planter Plots (`[M]` — grow automatically when clearing Rift floors or exploring Overworld chunks!), 1-Button `[Space]` Cozy Fishing Minigame (`[F]`), and 5 Guild **Archive Bundles** (`[U]`) with permanent rewards.
- **Pillar C (Terraria):** 6 rule-bending Mechanical Accessories (2 active slots, zero stat bloat), 5 craftable **Boss Summoners**, and Secret Endgame Boss **The Hollow Archivist** (`128×128`, `boss_hollow_archivist.png`).
- **Pillar D (RPG Maker):** 4 physical Guild NPCs (`Master Orin`, `Bram`, `Lyra`, `Vex` — `[T]` to talk/gift/quest), classic portrait `RpgDialogueModal` backed by validated JSON dialogue graphs, and 4 interactive Overworld Mystery Events.
- **Assets QA:** 26 brand-new HD-2D sprites (`.import` lossless + manifest), passing **134/134 PNGs (0 errors)** on `tools/audit_sprite_contract.py`.

## 1-Command Merge

From the root of your `GNOL-Legacy` repo (`v2.0.0` / `b4587f7`):

```bash
unzip -o gnol_legacy_v3_living_guild_complete.zip -d .
python3 tools/audit_sprite_contract.py
godot --headless --path . -s res://scripts/tests/test_v3_living_guild.gd
```

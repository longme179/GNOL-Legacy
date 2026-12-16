# GNOL Legacy v4.8.2 — Pixel Art Direction & Asset Overhaul Spec

> Modeled on the `create-game-assets` workflow (`gamedev-skills/awesome-gamedev-agent-skills`) and 32×32 indie pixel RPG craft standards (Core Keeper × Terraria × Stardew Valley).

## 1. Visual Audit Findings (Pre-Overhaul `v4.8.1`)
- **Resolution Bottleneck**: All 100 icons in `assets/v4_items/` were `16×16` with only `3–7` flat colors, creating severe visual contrast against the higher-detail enemies/bosses and tall world trees.
- **Silhouette Redundancy**:
  - All 5 pickaxes shared one identical `16×16` silhouette (pure palette swap).
  - `arm_copper_helm`, `arm_frost_tiara`, and `arm_basalt_helm` were identical 3-color U-blocks; `arm_iron_mail` and `arm_keeper_mantle` were duplicates.
  - `acc_sunforged_signet`, `acc_chrono_compass`, and `acc_mist_cloak` were flat 8×8 squares.
  - All 5 boss summoners (`sum_*`) were identical colored rectangles; all 6 ores were identical gray squares with 3 dots.
- **World Sprites**: `v4_conveyor.png` (4 colors), `v4_challenge_shrine.png` (7 colors), `v4_core_conduit.png` (8 colors), and `v4_ore_boulder.png` (8 colors) lacked bevel depth, surface texture, and material contrast.

## 2. Locked Technical Frame
- **Item Icon Grid**: Native **`32×32` RGBA PNG**, `1–2px` inner breathing margin, `TEXTURE_FILTER_NEAREST` crisp pixels (zero anti-aliasing blur).
- **Lighting Model**: Consistent **top-left 45° key light** with warm highlights (`+yellow/+cream`), saturated midtones, and cool/violet-shifted deep shadows.
- **Edge Treatment (Selective Outlines / Sel-Out)**: Dark hue-shifted outlines tailored to each material family (deep espresso for wood/copper, indigo-slate for iron/frost, burgundy-charcoal for ember, void-violet for astral) rather than flat `#000000`, plus subtle internal separation lines.
- **Contract Preservation**: `assets/sprites/` is **strictly untouched** (168 PNGs + 31 dyes preserved for `tools/audit_sprite_contract.py`). All upgrades target `assets/v4_items/` (100 icons) and `assets/v4_sprites/` (5 upgraded world sprites).

## 3. Tier Silhouette Evolution Rules
Equipment tiers must escalate in **geometry and ornamentation**, never by recoloring a base template:
1. **Wood / Rustic (T0)**: Thick organic branch shafts, twine lashings, chipped natural heads.
2. **Copper / Guild Brass (T1)**: Hammered warm metal, leather-wrapped grips, beveled edges, brass ferrules & rivets.
3. **Iron / Forged Steel (T2)**: Fuller grooves, reinforced collars, spiked rear flukes/adzes, bolted plate seams.
4. **Gold / Sunforged (T2–T3)**: Filigree trim, engraved bands, inset ruby/amber cabochons.
5. **Frostglass (T3)**: Faceted translucent-looking ice crystals, serrated jagged bevels, icy cyan rim-glow.
6. **Emberite / Basalt (T4)**: Heavy obsidian/volcanic massing, forged spikes, glowing molten lava fissures.
7. **Astral / Eclipse (T5)**: Winged golden crossguards, levitating starlight cores, celestial violet-gold radiance.

## 4. Verification Protocol
1. Run `python3 tools/generate_v482_art_overhaul.py` to deterministically render all 100 `32×32` item icons and 5 upgraded world sprites.
2. Render high-contrast contact sheets (`/tmp/audit_v482_gear.png`, `/tmp/audit_v482_other.png`, `/tmp/audit_v482_sprites.png`) on the game's dark parchment UI background and visually inspect every single asset.
3. Run `python3 tools/audit_sprite_contract.py` and `python3 tools/audit_v4_contract.py` to guarantee zero broken references or contract regressions.

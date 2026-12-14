# GNOL-Legacy v2.0 Complete Revamp — Merge Guide (Waves 1–4)

This single ready-to-merge archive contains all 4 revamp waves built on top of `GNOL-Legacy` v1.1.0 (`031b5a6`):

- **Wave 1 — Map & Environment Visual Revamp**: 9 revamped seamless `32x32` HD-2D terrain/hazard tiles, 4 new `64x64` 2.5D environment props (`env_lantern_post`, `env_mossy_obelisk`, `env_ancient_tree`, `env_ruin_portal` + `.import`), plus 2.5D prop scattering and warm point lighting in `chunk_streamer_3d.gd` and `arena_grid_batcher.gd`.
- **Wave 2 — Overworld & Rift Gameplay Loop**: New `overworld_poi_interactor.gd` (Relic Chests, Relic Shrines, Wandering Guardians, Archive Rift Portals in every chunk), `loot_celebration_banner.gd` (rarity/pity/rare-drop celebration banners), plus branching Rift floor choices (`[1]` Standard, `[2]` Treasure Vault, `[3]` Elite Bounty).
- **Wave 3 — Hideout Central Hub & Bestiary UI**: New 100% keyboard-only `bestiary_modal.gd` (`[B]` to inspect all 16 enemies & bosses, `%` drop rates, conditional hints, and live pity counters) + Hideout Hub quick-launch (`[G]` Overworld Expedition, `[R]` Archive Rift, physical Archive Portal).
- **Wave 4 — Full Remaining Texture Revamp**: Revamped all 5 animated `128x128` 4x4 companion pet sheets, 5 ornate `32x32` title frames, and all 32 `64x64` Hideout furniture props, passing **100% of `tools/audit_sprite_contract.py` (108/108 PNGs, 0 errors across Checks 1–6)**.

## 1-Command Merge

From the root of your `GNOL-Legacy` repository:

```bash
unzip -o /path/to/gnol_legacy_v2_complete_revamp.zip -d .
```

## Verification Commands

```bash
# 1. Verify all 108 sprites against Checks 1-6
python3 tools/audit_sprite_contract.py

# 2. Run the v2 Complete Revamp headless test (Godot 4.x)
godot --headless --path . -s res://scripts/tests/test_v2_complete_revamp.gd

# 3. Review diff and commit
git status
git add .
git commit -m "feat(v2): complete 4-wave HD-2D revamp, overworld POIs, bestiary hub, and full texture overhaul"
```

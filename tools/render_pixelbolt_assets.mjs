#!/usr/bin/env node
/**
 * render_pixelbolt_assets.mjs
 * Standard Pixelbolt render pipeline for GNOL Legacy (v4.11.0+).
 * Invokes Pixelbolt CLI (PIXELBOLT_BIN or /tmp/pixelbolt/bin/pixelbolt.js)
 * to render tools/pixelbolt_recipes/*.json into assets/v4_fx/, assets/v4_sprites/,
 * and composites dedicated 32x32 world-placed objects into assets/tilesets/gnol_v4_objects.png.
 */
import { execFileSync } from "node:child_process";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";

const PIXELBOLT_BIN = process.env.PIXELBOLT_BIN || "/tmp/pixelbolt/bin/pixelbolt.js";
if (!fs.existsSync(PIXELBOLT_BIN)) {
  console.error(`Pixelbolt CLI not found at ${PIXELBOLT_BIN}. Set PIXELBOLT_BIN or clone https://github.com/skulitom/Pixelbolt to /tmp/pixelbolt.`);
  process.exit(1);
}

const RECIPES_DIR = path.resolve("tools/pixelbolt_recipes");
const TMP_OUT = fs.mkdtempSync(path.join(os.tmpdir(), "gnol_pb_"));

const ROUTE_MAP = [
  // 4 Bulk Ore Boulders
  ["boulder_copper", "assets/v4_sprites/v4_boulder_copper.png"],
  ["boulder_iron", "assets/v4_sprites/v4_boulder_iron.png"],
  ["boulder_frostglass", "assets/v4_sprites/v4_boulder_frostglass.png"],
  ["boulder_emberite", "assets/v4_sprites/v4_boulder_emberite.png"],
  // 5 Ancient Challenge Shrines
  ["shrine_r1", "assets/v4_sprites/v4_shrine_r1.png"],
  ["shrine_f3", "assets/v4_sprites/v4_shrine_f3.png"],
  ["shrine_f7", "assets/v4_sprites/v4_shrine_f7.png"],
  ["shrine_f12", "assets/v4_sprites/v4_shrine_f12.png"],
  ["shrine_f17", "assets/v4_sprites/v4_shrine_f17.png"],
  // 5 Boss Projectiles
  ["proj_boss_briar", "assets/v4_fx/proj_boss_briar.png"],
  ["proj_boss_tide", "assets/v4_fx/proj_boss_tide.png"],
  ["proj_boss_frost", "assets/v4_fx/proj_boss_frost.png"],
  ["proj_boss_ember", "assets/v4_fx/proj_boss_ember.png"],
  ["proj_boss_astral", "assets/v4_fx/proj_boss_astral.png"],
  // 3 Ranged Enemy Projectiles
  ["proj_enemy_jelly", "assets/v4_fx/proj_enemy_jelly.png"],
  ["proj_enemy_wisp", "assets/v4_fx/proj_enemy_wisp.png"],
  ["proj_enemy_imp", "assets/v4_fx/proj_enemy_imp.png"],
];

// 10 Dedicated World-Placed Objects -> gnol_v4_objects.png tiles (tile_id -> recipe name)
const OBJECT_TILES = [
  [2, "obj_workbench"],
  [3, "obj_furnace"],
  [4, "obj_anvil"],
  [5, "obj_cauldron"],
  [6, "obj_chest"],
  [7, "obj_bed"],
  [8, "obj_torch"],
  [9, "obj_lantern"],
  [10, "obj_altar"],
  [15, "obj_drill"],
];

function renderRecipe(name) {
  const recipePath = path.join(RECIPES_DIR, `${name}.json`);
  const outDir = path.join(TMP_OUT, name);
  execFileSync("node", [PIXELBOLT_BIN, "render", recipePath, "--out", outDir], { stdio: "pipe" });
  return path.join(outDir, `${name}.png`);
}

let rendered = 0;
for (const [name, destRel] of ROUTE_MAP) {
  const srcPng = renderRecipe(name);
  const destAbs = path.resolve(destRel);
  fs.mkdirSync(path.dirname(destAbs), { recursive: true });
  fs.copyFileSync(srcPng, destAbs);
  rendered++;
}

// Render 10 dedicated world-placed object tiles via Pixelbolt & composite into gnol_v4_objects.png
const tilePairs = [];
for (const [tileId, name] of OBJECT_TILES) {
  const srcPng = renderRecipe(name);
  tilePairs.push([tileId, srcPng]);
  rendered++;
}

const pyComposite = `
import json, sys
from PIL import Image

sheet_path = "assets/tilesets/gnol_v4_objects.png"
sheet = Image.open(sheet_path).convert("RGBA")
pairs = json.loads(sys.argv[1])
for tile_id, png_path in pairs:
    tile = Image.open(png_path).convert("RGBA")
    tx = (tile_id % 8) * 32
    ty = (tile_id // 8) * 32
    sheet.paste((0, 0, 0, 0), (tx, ty, tx + 32, ty + 32))
    sheet.paste(tile, (tx, ty), tile)
sheet.save(sheet_path)
print(f"Composited {len(pairs)} Pixelbolt object tiles into {sheet_path}")
`;

execFileSync("python3", ["-c", pyComposite, JSON.stringify(tilePairs)], { stdio: "inherit" });
fs.rmSync(TMP_OUT, { recursive: true, force: true });
console.log(`SUCCESS: Rendered ${rendered} Pixelbolt zero-reuse assets.`);

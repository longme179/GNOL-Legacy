#!/usr/bin/env node
/**
 * generate_pixelbolt_zero_reuse.mjs
 * Generates 27 bespoke Cozy Dark-Fantasy Pixelbolt JSON recipes in tools/pixelbolt_recipes/
 * eliminating all remaining asset reuse across:
 *   - 4 Bulk Ore Boulders (Copper, Iron, Frostglass, Emberite)
 *   - 5 Ancient Challenge Shrines (Surface R1, Mine F3, F7, F12, F17)
 *   - 5 Boss Projectiles (Briar, Tide, Frost, Ember, Astral)
 *   - 3 Ranged Enemy Projectiles (Jelly, Wisp, Imp)
 *   - 10 Dedicated World-Placed Objects (decoupled from inventory icons for gnol_v4_objects.png)
 */
import fs from "node:fs";
import path from "node:path";

const OUT_DIR = path.resolve("tools/pixelbolt_recipes");
fs.mkdirSync(OUT_DIR, { recursive: true });

function saveRecipe(name, recipe) {
  const file = path.join(OUT_DIR, `${name}.json`);
  fs.writeFileSync(file, JSON.stringify(recipe, null, 2) + "\n", "utf8");
}

function makeSingle(name, w, h, palette, ops) {
  return { version: 1, name, width: w, height: h, palette, frames: [{ name: `${name}-0`, duration: 100, ops }] };
}

function makeAnim(name, w, h, palette, frameOpsList, duration = 75) {
  return {
    version: 1,
    name,
    width: w,
    height: h,
    palette,
    frames: frameOpsList.map((ops, i) => ({ name: `${name}-${i}`, duration, ops })),
  };
}

const el = (x, y, w, h, color) => ({ op: "ellipse", x, y, w, h, color });
const rc = (x, y, w, h, color) => ({ op: "rect", x, y, w, h, color });
const px = (x, y, color) => ({ op: "pixel", x, y, color });
const ln = (x, y, x2, y2, color) => ({ op: "line", x, y, x2, y2, color });
const poly = (points, color) => ({ op: "polygon", points, color });

// ============================================================================
// 1. 4 DEDICATED 2x2 BULK ORE BOULDERS (32x32)
// ============================================================================
saveRecipe("boulder_copper", makeSingle("boulder_copper", 32, 32, {
  s: "#140e0e", o: "#241a18", r1: "#4a3d38", r2: "#6b5a50", r3: "#927f70",
  c1: "#7a3218", c2: "#c8622c", c3: "#f59d56", c4: "#ffe2a8", v: "#4ca684"
}, [
  el(2, 23, 28, 7, "s"),
  el(3, 7, 26, 21, "o"),
  el(4, 8, 24, 19, "r1"),
  el(5, 8, 22, 15, "r2"),
  el(7, 9, 15, 9, "r3"),
  // Sculpted rock facets
  poly([[6, 16], [11, 11], [17, 13], [14, 19]], "r3"),
  ln(12, 19, 20, 23, "o"),
  ln(18, 12, 24, 17, "r1"),
  // Chunky copper ore clusters + verdigris patina
  rc(7, 13, 5, 4, "c1"), rc(8, 13, 4, 3, "c2"), rc(8, 13, 2, 2, "c3"), px(8, 13, "c4"), px(11, 16, "v"),
  rc(18, 10, 6, 5, "c1"), rc(19, 10, 4, 4, "c2"), rc(20, 11, 2, 2, "c3"), px(20, 11, "c4"), px(18, 14, "v"),
  rc(13, 19, 6, 5, "c1"), rc(14, 20, 4, 3, "c2"), rc(15, 20, 2, 2, "c3"), px(15, 20, "c4"),
  rc(22, 18, 4, 4, "c1"), rc(22, 18, 3, 3, "c2"), px(23, 19, "c3"), px(25, 21, "v"),
]));

saveRecipe("boulder_iron", makeSingle("boulder_iron", 32, 32, {
  s: "#0e1218", o: "#1a202c", r1: "#333d4f", r2: "#4d5970", r3: "#6f7d96",
  m1: "#586882", m2: "#95a8c4", m3: "#cfdcef", m4: "#f4f9ff"
}, [
  el(2, 23, 28, 7, "s"),
  poly([[3, 22], [5, 11], [12, 5], [22, 6], [28, 13], [29, 23], [23, 27], [8, 27]], "o"),
  poly([[4, 21], [6, 12], [12, 6], [21, 7], [27, 13], [28, 22], [22, 26], [9, 26]], "r1"),
  poly([[6, 19], [8, 11], [13, 7], [21, 8], [25, 14], [22, 21], [10, 22]], "r2"),
  poly([[8, 14], [13, 8], [19, 9], [16, 15]], "r3"),
  // Metallic raw iron ore veins
  poly([[8, 15], [12, 12], [14, 15], [10, 18]], "m1"),
  rc(9, 13, 4, 3, "m2"), rc(10, 13, 2, 2, "m3"), px(10, 13, "m4"),
  poly([[17, 10], [22, 11], [23, 16], [18, 15]], "m1"),
  rc(18, 11, 4, 4, "m2"), rc(19, 11, 2, 2, "m3"), px(19, 11, "m4"),
  rc(12, 20, 7, 4, "m1"), rc(13, 20, 5, 3, "m2"), rc(14, 21, 3, 1, "m3"), px(14, 21, "m4"),
  ln(6, 20, 12, 22, "o"), ln(20, 18, 26, 21, "o"),
]));

saveRecipe("boulder_frostglass", makeSingle("boulder_frostglass", 32, 32, {
  s: "#0d1624", o: "#172840", r1: "#2d4c6e", r2: "#4b749c", r3: "#7ca6cc",
  i1: "#2588b8", i2: "#50cef0", i3: "#a8f6ff", i4: "#f0ffff"
}, [
  el(2, 23, 28, 7, "s"),
  el(3, 10, 26, 18, "o"),
  el(4, 11, 24, 16, "r1"),
  el(6, 12, 20, 12, "r2"),
  el(8, 12, 14, 7, "r3"),
  // Towering frostglass crystal spires bursting from rock
  poly([[11, 14], [15, 2], [19, 14]], "o"),
  poly([[12, 14], [15, 4], [18, 14]], "i1"),
  poly([[13, 13], [15, 5], [16, 13]], "i2"),
  ln(15, 5, 14, 12, "i3"), px(15, 4, "i4"),
  poly([[6, 18], [9, 7], [13, 17]], "o"),
  poly([[7, 17], [9, 9], [12, 17]], "i1"),
  ln(9, 9, 9, 16, "i3"), px(9, 9, "i4"),
  poly([[18, 18], [23, 8], [26, 18]], "o"),
  poly([[19, 17], [23, 10], [25, 17]], "i2"),
  ln(23, 10, 22, 16, "i3"), px(23, 10, "i4"),
  // Embedded crystal shards in base
  rc(11, 20, 4, 3, "i2"), px(12, 20, "i4"),
  rc(19, 21, 4, 3, "i1"), rc(20, 21, 2, 2, "i3"),
]));

saveRecipe("boulder_emberite", makeSingle("boulder_emberite", 32, 32, {
  s: "#120a0d", o: "#1f1218", r1: "#36232c", r2: "#503540", r3: "#6b4956",
  e1: "#a82414", e2: "#f05e1a", e3: "#ffc43b", e4: "#fff7bf"
}, [
  el(2, 23, 28, 7, "s"),
  poly([[3, 23], [4, 12], [10, 6], [17, 5], [25, 9], [29, 16], [28, 24], [21, 27], [9, 27]], "o"),
  poly([[4, 22], [5, 13], [11, 7], [17, 6], [24, 10], [27, 16], [27, 23], [21, 26], [10, 26]], "r1"),
  poly([[6, 19], [7, 12], [12, 8], [18, 8], [23, 12], [21, 20], [10, 21]], "r2"),
  poly([[9, 12], [14, 8], [18, 10], [15, 14]], "r3"),
  // Molten magma fissures & glowing emberite heart
  ln(8, 13, 15, 16, "e1"), ln(15, 16, 23, 12, "e1"), ln(15, 16, 16, 24, "e1"),
  ln(9, 13, 15, 15, "e2"), ln(15, 15, 22, 12, "e2"), ln(15, 16, 15, 23, "e2"),
  rc(13, 14, 5, 4, "e2"), rc(14, 15, 3, 2, "e3"), px(15, 15, "e4"),
  rc(21, 18, 4, 3, "e1"), rc(22, 18, 2, 2, "e3"), px(22, 18, "e4"),
  // Rising ember sparks
  px(12, 3, "e3"), px(20, 4, "e2"), px(16, 2, "e4"),
]));

// ============================================================================
// 2. 5 DEDICATED ANCIENT CHALLENGE SHRINES (32x32)
// ============================================================================
saveRecipe("shrine_r1", makeSingle("shrine_r1", 32, 32, {
  s: "#101610", o: "#1f241e", st1: "#4a5248", st2: "#6f7a6c", st3: "#99a693",
  m1: "#255930", m2: "#469148", m3: "#7cd168", g1: "#3ee888", g2: "#d8ffe6"
}, [
  el(4, 24, 24, 6, "s"),
  rc(6, 22, 20, 6, "o"), rc(7, 23, 18, 4, "st1"), rc(8, 23, 16, 2, "st2"),
  poly([[10, 22], [11, 7], [16, 3], [21, 7], [22, 22]], "o"),
  poly([[11, 22], [12, 8], [16, 4], [20, 8], [21, 22]], "st1"),
  poly([[12, 21], [13, 8], [16, 5], [18, 8], [18, 21]], "st2"),
  ln(13, 8, 16, 5, "st3"),
  // Glowing emerald guild sigil
  rc(14, 10, 4, 4, "g1"), rc(15, 11, 2, 2, "g2"), ln(16, 15, 16, 19, "g1"),
  // Draped moss & ivy vines
  rc(10, 7, 4, 3, "m1"), rc(10, 7, 3, 2, "m2"), px(11, 7, "m3"),
  rc(19, 14, 4, 5, "m1"), rc(20, 14, 2, 4, "m2"), px(20, 14, "m3"),
  rc(7, 21, 5, 3, "m1"), rc(8, 21, 3, 2, "m2"), px(9, 21, "m3"),
]));

saveRecipe("shrine_f3", makeSingle("shrine_f3", 32, 32, {
  s: "#140d0a", o: "#261610", st1: "#4d3c34", st2: "#735b4e",
  b1: "#7a3818", b2: "#c2622a", b3: "#f0a054", f1: "#f55a1c", f2: "#ffd24c", f3: "#fff9d0"
}, [
  el(4, 24, 24, 6, "s"),
  rc(6, 22, 20, 6, "o"), rc(7, 23, 18, 4, "st1"), rc(8, 23, 16, 2, "st2"),
  rc(10, 10, 12, 13, "o"), rc(11, 11, 10, 11, "st1"), rc(12, 11, 6, 11, "st2"),
  // Riveted copper bands
  rc(9, 12, 14, 3, "b1"), rc(10, 12, 12, 2, "b2"), px(11, 12, "b3"), px(20, 12, "b3"),
  rc(9, 18, 14, 3, "b1"), rc(10, 18, 12, 2, "b2"), px(11, 18, "b3"), px(20, 18, "b3"),
  // Top bronze fire-bowl brazier
  poly([[8, 9], [10, 12], [22, 12], [24, 9]], "b1"),
  rc(10, 9, 12, 2, "b2"), rc(11, 9, 8, 1, "b3"),
  // Lit flame
  poly([[12, 9], [14, 4], [16, 2], [18, 5], [20, 9]], "f1"),
  poly([[13, 9], [15, 5], [16, 4], [18, 9]], "f2"),
  rc(15, 6, 2, 3, "f3"),
]));

saveRecipe("shrine_f7", makeSingle("shrine_f7", 32, 32, {
  s: "#0c161c", o: "#182930", st1: "#495d5c", st2: "#758c88", st3: "#a8bdb6",
  w1: "#1a52b8", w2: "#42a4f5", w3: "#a8eaff", w4: "#ffffff", cr: "#d96c78"
}, [
  el(4, 24, 24, 6, "s"),
  rc(6, 22, 20, 6, "o"), rc(7, 23, 18, 4, "st1"), rc(8, 23, 16, 2, "st2"),
  // Aqueduct arched stone plinth
  rc(9, 12, 14, 11, "o"), rc(10, 13, 12, 9, "st1"), rc(11, 13, 8, 9, "st2"),
  rc(11, 13, 3, 9, "st3"),
  rc(13, 15, 6, 6, "w1"), rc(14, 16, 4, 4, "w2"), ln(15, 16, 15, 19, "w3"),
  // Floating sapphire water orb above basin
  el(11, 3, 10, 10, "o"), el(12, 4, 8, 8, "w1"), el(13, 5, 6, 6, "w2"),
  rc(14, 6, 2, 2, "w3"), px(14, 6, "w4"),
  // Coral accents at base
  rc(7, 20, 3, 4, "cr"), px(8, 19, "cr"), rc(22, 21, 3, 3, "cr"),
]));

saveRecipe("shrine_f12", makeSingle("shrine_f12", 32, 32, {
  s: "#0a1422", o: "#142742", st1: "#2e4d70", st2: "#5078a0",
  i1: "#1e7fb8", i2: "#52d4f5", i3: "#aef7ff", i4: "#ffffff"
}, [
  el(4, 24, 24, 6, "s"),
  el(6, 21, 20, 7, "o"), el(7, 22, 18, 5, "st1"), el(9, 22, 14, 3, "st2"),
  el(11, 23, 10, 2, "i2"),
  // Floating hexagonal frostglass crystal monolith
  poly([[16, 2], [22, 8], [21, 17], [16, 22], [11, 17], [10, 8]], "o"),
  poly([[16, 3], [21, 8], [20, 16], [16, 21], [12, 16], [11, 8]], "i1"),
  poly([[16, 4], [19, 8], [18, 16], [16, 19], [13, 15], [12, 8]], "i2"),
  poly([[16, 5], [17, 9], [16, 15], [14, 9]], "i3"),
  px(15, 7, "i4"), px(16, 6, "i4"),
  // Floating crown shards
  rc(6, 9, 3, 4, "i2"), px(7, 9, "i4"),
  rc(23, 9, 3, 4, "i2"), px(24, 9, "i4"),
]));

saveRecipe("shrine_f17", makeSingle("shrine_f17", 32, 32, {
  s: "#12080a", o: "#200f16", b1: "#381f2c", b2: "#593346", b3: "#7c4b62",
  f1: "#b81d18", f2: "#f55e1c", f3: "#ffd042", f4: "#fff8c8"
}, [
  el(4, 24, 24, 6, "s"),
  rc(5, 22, 22, 6, "o"), rc(6, 23, 20, 4, "b1"), rc(8, 23, 16, 2, "b2"),
  // Horned obsidian altar
  poly([[7, 22], [8, 11], [6, 5], [11, 9], [21, 9], [26, 5], [24, 11], [25, 22]], "o"),
  poly([[8, 21], [9, 11], [8, 7], [12, 10], [20, 10], [24, 7], [23, 11], [24, 21]], "b1"),
  rc(10, 11, 12, 10, "b2"), rc(11, 11, 4, 10, "b3"),
  // Blazing magma heart core
  el(11, 12, 10, 8, "f1"), el(12, 13, 8, 6, "f2"), el(14, 14, 4, 4, "f3"), rc(15, 15, 2, 2, "f4"),
  // Horn tips glowing
  px(7, 6, "f2"), px(24, 6, "f2"), px(16, 7, "f3"), px(15, 5, "f4"),
]));

// ============================================================================
// 3. 5 DEDICATED ANIMATED BOSS PROJECTILES (20x20 x 4 = 80x20)
// ============================================================================
saveRecipe("proj_boss_briar", makeAnim("proj_boss_briar", 20, 20, {
  o: "#102414", d: "#216130", m: "#44b856", l: "#92f078", w: "#f5ffd4"
}, [0, 1, 2, 3].map((f) => {
  const diag = f % 2 === 1;
  const thorns = diag
    ? [px(3, 3, "l"), px(16, 3, "l"), px(16, 16, "l"), px(3, 16, "l"), px(4, 4, "m"), px(15, 4, "m"), px(15, 15, "m"), px(4, 15, "m")]
    : [rc(9, 1, 2, 3, "l"), rc(9, 16, 2, 3, "l"), rc(1, 9, 3, 2, "l"), rc(16, 9, 3, 2, "l")];
  const r = f % 2 === 0 ? 12 : 10;
  const off = (20 - r) / 2;
  return [el(off - 1, off - 1, r + 2, r + 2, "o"), el(off, off, r, r, "d"), el(off + 2, off + 2, r - 4, r - 4, "m"), el(7, 7, 6, 6, "l"), rc(9, 9, 2, 2, "w"), ...thorns];
}), 70));

saveRecipe("proj_boss_tide", makeAnim("proj_boss_tide", 20, 20, {
  o: "#0d1c33", d: "#1c58a8", m: "#3da2f5", l: "#9ee8ff", w: "#ffffff", br: "#d49b42"
}, [0, 1, 2, 3].map((f) => {
  const sx = 6 + (f % 4) * 2;
  return [
    el(2, 2, 16, 16, "o"), el(3, 3, 14, 14, "d"), el(5, 5, 10, 10, "m"),
    // Brass gear ring shimmer
    px(3 + f, 3, "br"), px(16 - f, 16, "br"), px(16, 3 + f, "br"), px(3, 16 - f, "br"),
    el(7, 6, 6, 6, "l"), rc(sx % 12 + 4, 7, 2, 2, "w"),
  ];
}), 75));

saveRecipe("proj_boss_frost", makeAnim("proj_boss_frost", 20, 20, {
  o: "#102840", d: "#2278b8", m: "#54d6f8", l: "#b6faff", w: "#ffffff"
}, [0, 1, 2, 3].map((f) => {
  const s = f % 2 === 0 ? 1 : 2;
  return [
    poly([[10, s], [19 - s, 10], [10, 19 - s], [s, 10]], "o"),
    poly([[10, s + 1], [18 - s, 10], [10, 18 - s], [s + 1, 10]], "d"),
    poly([[10, s + 3], [16 - s, 10], [10, 16 - s], [s + 3, 10]], "m"),
    rc(8, 8, 4, 4, "l"), rc(9, 9, 2, 2, "w"),
    px(f * 4 + 2, 2, "w"), px(17 - f * 4, 17, "l"),
  ];
}), 70));

saveRecipe("proj_boss_ember", makeAnim("proj_boss_ember", 20, 20, {
  o: "#260d0a", d: "#a82414", m: "#f5641a", l: "#ffd042", w: "#fff8c8"
}, [0, 1, 2, 3].map((f) => {
  const pulse = f % 2;
  return [
    el(2 - pulse, 2 - pulse, 16 + pulse * 2, 16 + pulse * 2, "o"),
    el(3, 3, 14, 14, "d"),
    el(5 - pulse, 5, 10 + pulse, 10, "m"),
    el(7, 7, 6, 6, "l"),
    rc(9, 9, 2, 2, "w"),
    px(2 + (f * 3) % 15, 2, "l"), px(17 - (f * 3) % 15, 17, "m"), px(17, 4 + f * 3, "w"),
  ];
}), 65));

saveRecipe("proj_boss_astral", makeAnim("proj_boss_astral", 20, 20, {
  o: "#180b29", d: "#5c2498", m: "#b65cf5", l: "#f0b8ff", g: "#ffd85c", w: "#ffffff"
}, [0, 1, 2, 3].map((f) => {
  const ang = f;
  return [
    el(3, 3, 14, 14, "o"), el(4, 4, 12, 12, "d"), el(6, 6, 8, 8, "m"),
    rc(8, 8, 4, 4, "l"), rc(9, 9, 2, 2, "w"),
    // Orbiting gold eclipse stars
    rc(1 + ang * 4, 2, 2, 2, "g"), rc(17 - ang * 4, 16, 2, 2, "g"),
    px(17, 3 + ang * 3, "w"), px(2, 16 - ang * 3, "l"),
  ];
}), 70));

// ============================================================================
// 4. 3 DEDICATED ANIMATED RANGED ENEMY PROJECTILES (16x16 x 4 = 64x16)
// ============================================================================
saveRecipe("proj_enemy_jelly", makeAnim("proj_enemy_jelly", 16, 16, {
  o: "#0e2929", d: "#1e7874", m: "#45d0c4", l: "#a8fff2", w: "#ffffff"
}, [0, 1, 2, 3].map((f) => {
  const w = f % 2 === 0 ? 10 : 8;
  const h = f % 2 === 0 ? 8 : 10;
  const x = (16 - w) / 2;
  const y = (16 - h) / 2;
  return [el(x - 1, y - 1, w + 2, h + 2, "o"), el(x, y, w, h, "d"), el(x + 1, y + 1, w - 2, h - 2, "m"), rc(6, 6, 3, 2, "l"), px(6, 6, "w"), px(2 + f, 8, "m")];
}), 80));

saveRecipe("proj_enemy_wisp", makeAnim("proj_enemy_wisp", 16, 16, {
  o: "#0d1f36", d: "#226eb8", m: "#52d0ff", l: "#c2fbff", w: "#ffffff"
}, [0, 1, 2, 3].map((f) => [
  poly([[2, 8], [8, 4], [14, 8], [8, 12]], "o"),
  poly([[3, 8], [8, 5], [13, 8], [8, 11]], "d"),
  poly([[5, 8], [9, 6], [12, 8], [9, 10]], "m"),
  rc(8, 7, 3, 2, "l"), px(10, 7, "w"),
  px(1 + (f % 3), 6 + (f % 2) * 3, "l"),
]), 75));

saveRecipe("proj_enemy_imp", makeAnim("proj_enemy_imp", 16, 16, {
  o: "#290d0a", d: "#b02614", m: "#fa6c1e", l: "#ffd84a", w: "#fff8cc"
}, [0, 1, 2, 3].map((f) => [
  el(4, 3, 10, 10, "o"), el(5, 4, 8, 8, "d"), el(6, 5, 6, 6, "m"),
  rc(8, 6, 3, 3, "l"), px(9, 7, "w"),
  // Trailing flame tail
  rc(2, 6 + (f % 2), 3, 3, "d"), rc(3, 7, 2, 2, "m"), px(1, 7 + ((f + 1) % 2), "l"),
]), 70));

// ============================================================================
// 5. 10 DEDICATED WORLD-PLACED OBJECTS (32x32, decoupled from inventory icons!)
// ============================================================================
saveRecipe("obj_workbench", makeSingle("obj_workbench", 32, 32, {
  s: "#140e0a", o: "#24160e", w1: "#593822", w2: "#825432", w3: "#ab7448",
  m1: "#4a525e", m2: "#8492a6", p1: "#e8dec0", p2: "#c4b490", b: "#d4a442"
}, [
  rc(2, 24, 28, 6, "s"),
  // Legs & crossbeam
  rc(4, 18, 5, 10, "o"), rc(5, 19, 3, 8, "w1"),
  rc(23, 18, 5, 10, "o"), rc(24, 19, 3, 8, "w1"),
  rc(8, 22, 16, 3, "o"), rc(9, 23, 14, 1, "w1"),
  // Wide tabletop
  rc(2, 8, 28, 12, "o"), rc(3, 9, 26, 9, "w2"), rc(3, 9, 26, 3, "w3"),
  ln(3, 13, 28, 13, "w1"), ln(3, 16, 28, 16, "w1"),
  // Blueprint & brass carpenter's square + iron vise
  rc(15, 10, 9, 6, "p1"), rc(16, 11, 7, 4, "p2"), ln(17, 12, 21, 12, "m1"),
  rc(6, 10, 5, 2, "b"), rc(6, 10, 2, 5, "b"),
  rc(1, 14, 4, 5, "o"), rc(2, 15, 2, 3, "m2"),
]));

saveRecipe("obj_furnace", makeSingle("obj_furnace", 32, 32, {
  s: "#121010", o: "#201e20", st1: "#4a484c", st2: "#706d73", st3: "#99959c",
  f1: "#b82414", f2: "#f56a1c", f3: "#ffd84c", f4: "#fffad0"
}, [
  el(2, 23, 28, 7, "s"),
  // Masonry dome & chimney
  rc(11, 3, 10, 7, "o"), rc(12, 4, 8, 5, "st1"), rc(13, 4, 4, 5, "st2"),
  el(4, 7, 24, 21, "o"), el(5, 8, 22, 19, "st1"), el(6, 9, 18, 14, "st2"),
  rc(8, 10, 6, 4, "st3"), rc(18, 11, 5, 3, "st3"),
  // Arched glowing firebox
  el(9, 16, 14, 11, "o"), el(10, 17, 12, 9, "f1"), el(11, 18, 10, 7, "f2"),
  rc(13, 20, 6, 4, "f3"), rc(15, 21, 2, 2, "f4"),
  // Hearth slab
  rc(7, 25, 18, 3, "st2"), rc(8, 25, 16, 1, "st3"),
]));

saveRecipe("obj_anvil", makeSingle("obj_anvil", 32, 32, {
  s: "#120e0c", o: "#1c181a", w1: "#54341e", w2: "#7d4f2e",
  i1: "#38404d", i2: "#606c80", i3: "#98a6bd", i4: "#d8e2f0", hot: "#ff8c2c"
}, [
  el(3, 23, 26, 7, "s"),
  // Heavy oak stump base
  rc(7, 18, 18, 10, "o"), rc(8, 19, 16, 8, "w1"), rc(9, 19, 12, 8, "w2"),
  // Forged steel anvil body & horn
  rc(10, 14, 12, 6, "o"), rc(11, 15, 10, 4, "i1"),
  poly([[3, 10], [27, 10], [28, 14], [21, 16], [11, 16], [7, 13]], "o"),
  poly([[5, 11], [26, 11], [26, 13], [20, 15], [12, 15], [8, 12]], "i2"),
  rc(8, 11, 17, 2, "i3"), rc(10, 11, 12, 1, "i4"),
  // Glowing hot ingot resting on top
  rc(14, 9, 6, 2, "hot"),
]));

saveRecipe("obj_cauldron", makeSingle("obj_cauldron", 32, 32, {
  s: "#100c0e", o: "#1a1820", i1: "#323440", i2: "#505466", i3: "#7c8299",
  p1: "#1c8c64", p2: "#42e096", p3: "#b8ffda", f1: "#e84418", f2: "#ffbe3b"
}, [
  el(3, 23, 26, 7, "s"),
  // Glowing hearth embers under kettle
  el(8, 22, 16, 6, "f1"), el(10, 23, 12, 4, "f2"),
  // Iron cauldron belly & legs
  rc(8, 22, 3, 5, "o"), rc(21, 22, 3, 5, "o"),
  el(5, 10, 22, 16, "o"), el(6, 11, 20, 14, "i1"), el(7, 12, 15, 10, "i2"),
  rc(9, 14, 4, 4, "i3"),
  // Rim & bubbling emerald potion
  el(6, 8, 20, 8, "o"), el(7, 9, 18, 6, "i2"),
  el(9, 10, 14, 4, "p1"), el(10, 10, 12, 3, "p2"),
  px(12, 11, "p3"), px(18, 10, "p3"), px(15, 7, "p2"), px(17, 5, "p3"),
]));

saveRecipe("obj_chest", makeSingle("obj_chest", 32, 32, {
  s: "#140e0a", o: "#24160e", w1: "#5e381e", w2: "#8c562c", w3: "#b87842",
  i1: "#3a404a", i2: "#6b7485", b1: "#b88228", b2: "#f5ce58"
}, [
  rc(3, 23, 26, 6, "s"),
  rc(4, 9, 24, 18, "o"), rc(5, 10, 22, 16, "w1"),
  rc(5, 10, 22, 7, "w2"), rc(6, 10, 20, 3, "w3"),
  // Horizontal lid seam
  rc(5, 16, 22, 2, "o"),
  // Iron straps
  rc(7, 10, 3, 16, "i1"), rc(8, 10, 1, 16, "i2"),
  rc(22, 10, 3, 16, "i1"), rc(23, 10, 1, 16, "i2"),
  // Tarnished brass lock plate
  rc(14, 14, 4, 6, "o"), rc(15, 15, 2, 4, "b1"), px(15, 15, "b2"),
]));

saveRecipe("obj_bed", makeSingle("obj_bed", 32, 32, {
  s: "#140e0a", o: "#24160e", w1: "#5e3820", w2: "#8a5632", w3: "#b57a4a",
  p1: "#d4c8b4", p2: "#f5eedc", r1: "#7a2228", r2: "#b5363e", r3: "#df605c", g: "#e6b84c"
}, [
  rc(4, 24, 24, 6, "s"),
  // Oak bedstead frame & headboard
  rc(5, 4, 22, 24, "o"), rc(6, 5, 20, 5, "w2"), rc(7, 5, 18, 2, "w3"),
  rc(6, 23, 20, 4, "w1"), rc(7, 23, 18, 2, "w2"),
  // Cream pillow
  rc(8, 9, 16, 5, "p1"), rc(9, 9, 14, 3, "p2"),
  // Quilted crimson-gold guild blanket
  rc(7, 13, 18, 10, "r1"), rc(8, 14, 16, 8, "r2"), rc(9, 14, 14, 3, "r3"),
  rc(8, 14, 16, 2, "g"),
]));

saveRecipe("obj_torch", makeSingle("obj_torch", 32, 32, {
  s: "#120d0a", o: "#221610", st: "#5e5854", w1: "#5e3a20", w2: "#8a5832",
  i: "#4a525e", f1: "#d93b18", f2: "#ff8c24", f3: "#ffe45c", f4: "#fffbe0"
}, [
  el(9, 24, 14, 5, "s"),
  el(10, 22, 12, 6, "o"), el(11, 23, 10, 4, "st"),
  rc(13, 11, 6, 14, "o"), rc(14, 12, 4, 12, "w1"), rc(15, 12, 2, 12, "w2"),
  rc(12, 11, 8, 3, "i"),
  poly([[11, 11], [13, 5], [16, 2], [19, 5], [21, 11]], "f1"),
  poly([[13, 11], [14, 6], [16, 4], [18, 6], [19, 11]], "f2"),
  rc(14, 7, 4, 4, "f3"), rc(15, 8, 2, 2, "f4"),
]));

saveRecipe("obj_lantern", makeSingle("obj_lantern", 32, 32, {
  s: "#101216", o: "#1a1e26", st1: "#4a4e58", st2: "#747a88",
  i1: "#363c48", i2: "#606a7c", g1: "#d9821e", g2: "#ffd04c", g3: "#fff9d4"
}, [
  el(8, 24, 16, 5, "s"),
  rc(10, 22, 12, 5, "o"), rc(11, 23, 10, 3, "st1"), rc(12, 23, 8, 1, "st2"),
  // Wrought-iron post & curved arm
  rc(12, 6, 4, 17, "o"), rc(13, 7, 2, 15, "i1"), px(13, 8, "i2"),
  rc(12, 5, 10, 3, "o"), rc(13, 6, 8, 1, "i2"),
  // Hanging amber glass lantern
  rc(17, 8, 7, 9, "o"), rc(18, 9, 5, 7, "g1"), rc(19, 10, 3, 5, "g2"), rc(20, 11, 1, 3, "g3"),
  rc(16, 8, 9, 2, "i1"), rc(17, 16, 7, 2, "i1"),
]));

saveRecipe("obj_altar", makeSingle("obj_altar", 32, 32, {
  s: "#100c14", o: "#1c1624", st1: "#423a4f", st2: "#685e7a", st3: "#9488a8",
  b1: "#9e7228", b2: "#e8be54", g1: "#7e3cf5", g2: "#d8a8ff", g3: "#ffffff"
}, [
  el(2, 22, 28, 8, "s"),
  el(3, 11, 26, 17, "o"), el(4, 12, 24, 15, "st1"), el(6, 13, 20, 11, "st2"),
  el(8, 14, 16, 8, "b1"), el(9, 15, 14, 6, "st3"),
  // Glowing violet-gold summoning astrolabe core
  el(11, 15, 10, 6, "g1"), el(13, 16, 6, 4, "g2"), rc(15, 17, 2, 2, "g3"),
  // 4 brass cardinal rune pillars
  rc(5, 14, 3, 5, "b1"), px(6, 14, "b2"),
  rc(24, 14, 3, 5, "b1"), px(25, 14, "b2"),
  rc(14, 9, 4, 4, "b1"), rc(15, 9, 2, 2, "b2"),
]));

saveRecipe("obj_drill", makeSingle("obj_drill", 32, 32, {
  s: "#12100e", o: "#1e1a18", b1: "#855a20", b2: "#c99238", b3: "#f5cb64",
  i1: "#3c4452", i2: "#6c7a90", i3: "#b4c4db", g: "#42e8a8"
}, [
  el(3, 23, 26, 7, "s"),
  // Heavy iron base frame
  rc(5, 17, 22, 9, "o"), rc(6, 18, 20, 7, "i1"), rc(7, 18, 18, 3, "i2"),
  // Twin brass pistons & gear housing
  rc(6, 9, 7, 10, "o"), rc(7, 10, 5, 8, "b1"), rc(8, 10, 3, 7, "b2"), px(8, 10, "b3"),
  rc(19, 9, 7, 10, "o"), rc(20, 10, 5, 8, "b1"), rc(21, 10, 3, 7, "b2"), px(21, 10, "b3"),
  rc(11, 11, 10, 8, "b2"), rc(13, 12, 6, 4, "b3"), rc(15, 13, 2, 2, "g"),
  // Pointed steel auger drill bit at front/bottom
  poly([[11, 21], [21, 21], [16, 29]], "o"),
  poly([[12, 21], [20, 21], [16, 28]], "i2"),
  ln(13, 22, 18, 24, "i3"), ln(14, 25, 17, 26, "i3"),
]));

console.log("Generated 27 Pixelbolt JSON recipes in tools/pixelbolt_recipes/");

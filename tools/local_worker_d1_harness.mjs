#!/usr/bin/env node
/**
 * GNOL Legacy — Local Cloudflare Worker + D1 SQLite Harness (P3-T5)
 *
 * Pure Node v22 ESM (--experimental-strip-types) + built-in node:sqlite (DatabaseSync).
 * Zero npm install, zero secrets, zero remote deploy.
 *
 * Modes:
 *   node --experimental-strip-types tools/local_worker_d1_harness.mjs --selftest
 *   node --experimental-strip-types tools/local_worker_d1_harness.mjs --serve --port 0 [--db :memory:]
 */

import assert from "node:assert/strict";
import fs from "node:fs";
import http from "node:http";
import path from "node:path";
import { DatabaseSync } from "node:sqlite";
import { fileURLToPath } from "node:url";
import worker from "../backend/cloudflare/worker_api.ts";

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);
const REPO_ROOT = path.resolve(__dirname, "..");
const SCHEMA_PATH = path.join(REPO_ROOT, "backend", "cloudflare", "schema.sql");

class LocalD1PreparedStatement {
  constructor(db, sql, bound = []) {
    this.db = db;
    this.sql = sql;
    this.bound = bound;
  }

  bind(...values) {
    return new LocalD1PreparedStatement(this.db, this.sql, values);
  }

  async first(colName) {
    const stmt = this.db.prepare(this.sql);
    const row = stmt.get(...this.bound);
    if (row === undefined || row === null) {
      return null;
    }
    const obj = { ...row };
    if (colName !== undefined) {
      return Object.prototype.hasOwnProperty.call(obj, colName) ? obj[colName] : null;
    }
    return obj;
  }

  async run() {
    const stmt = this.db.prepare(this.sql);
    const info = stmt.run(...this.bound);
    return {
      results: [],
      success: true,
      meta: {
        changes: Number(info.changes ?? 0),
        last_row_id: Number(info.lastInsertRowid ?? 0),
      },
    };
  }

  async all() {
    const stmt = this.db.prepare(this.sql);
    const rows = stmt.all(...this.bound).map((r) => ({ ...r }));
    return {
      results: rows,
      success: true,
      meta: { changes: 0 },
    };
  }
}

class LocalD1Database {
  constructor(sqliteDb) {
    this.sqliteDb = sqliteDb;
  }

  prepare(query) {
    return new LocalD1PreparedStatement(this.sqliteDb, query);
  }

  async batch(statements) {
    const results = [];
    this.sqliteDb.exec("BEGIN");
    try {
      for (const stmt of statements) {
        results.push(await stmt.all());
      }
      this.sqliteDb.exec("COMMIT");
      return results;
    } catch (err) {
      this.sqliteDb.exec("ROLLBACK");
      throw err;
    }
  }
}

export function openLocalD1(dbPath = ":memory:") {
  const db = new DatabaseSync(dbPath);
  db.exec("PRAGMA foreign_keys = ON;");
  const schemaSql = fs.readFileSync(SCHEMA_PATH, "utf8");
  db.exec(schemaSql);
  return { db, d1: new LocalD1Database(db) };
}

export function createEnv(d1, overrides = {}) {
  return {
    DB: d1,
    DAILY_SEED_SECRET: "gnol-local-dev-seed-secret",
    ALLOWED_ORIGINS: "*",
    RULESET_VERSION: "v1.0.0",
    ...overrides,
  };
}

async function callWorker(env, method, reqPath, { body = null, rawBody = null, headers = {} } = {}) {
  const url = `http://127.0.0.1${reqPath}`;
  const reqHeaders = new Headers(headers);
  if ((body !== null || rawBody !== null) && !reqHeaders.has("Content-Type")) {
    reqHeaders.set("Content-Type", "application/json");
  }
  const init = { method, headers: reqHeaders };
  if (rawBody !== null) {
    init.body = rawBody;
  } else if (body !== null) {
    init.body = JSON.stringify(body);
  }
  const res = await worker.fetch(new Request(url, init), env);
  const text = await res.text();
  let json = null;
  try {
    json = text ? JSON.parse(text) : null;
  } catch {
    json = null;
  }
  return { status: res.status, headers: res.headers, text, json };
}

async function runSelftest() {
  const { db, d1 } = openLocalD1(":memory:");
  const env = createEnv(d1);
  try {
    // 1. GET /api/v1/health
    const health = await callWorker(env, "GET", "/api/v1/health", {
      headers: { "CF-Connecting-IP": "10.0.0.1" },
    });
    assert.equal(health.status, 200);
    assert.equal(health.json.ok, true);
    assert.equal(health.json.service, "gnol-legacy-async-api");

    // 2. GET /api/v1/daily
    const daily = await callWorker(env, "GET", "/api/v1/daily", {
      headers: { "CF-Connecting-IP": "10.0.0.2" },
    });
    assert.equal(daily.status, 200);
    assert.equal(daily.json.ok, true);
    assert.match(daily.json.seed_string, /^GNOL-DAILY-\d{4}-\d{2}-\d{2}-[0-9A-F]{10}$/);
    assert.equal(daily.json.target_floors, 5);
    assert.equal(daily.json.min_possible_turns, 18);
    assert.equal(daily.json.max_turn_budget, 600);
    assert.ok(Array.isArray(daily.json.modifier_tags) && daily.json.modifier_tags.length > 0);

    // 3. POST /api/v1/players/register + recovery claim + token rotation
    const showcaseA = {
      player_id: "plr_selftest_a01",
      display_name: "ArchivistAlpha",
      active_dye_palette_id: "dye_guild_classic",
      equipped_cosmetics: { body: "cos_body_base", hat: "cos_hat_beret" },
    };
    const regA = await callWorker(env, "POST", "/api/v1/players/register", {
      headers: { "CF-Connecting-IP": "10.0.0.3" },
      body: {
        player_id: "plr_selftest_a01",
        display_name: "ArchivistAlpha",
        title_id: "TITLE_NOVICE_ARCHIVIST",
        showcase: showcaseA,
      },
    });
    assert.equal(regA.status, 201);
    assert.equal(regA.json.created, true);
    assert.match(regA.json.device_token, /^[0-9a-f]{64}$/);
    assert.match(regA.json.recovery_code, /^REC-[0-9A-F]{16}$/);
    const tokenA1 = regA.json.device_token;
    const recoveryA = regA.json.recovery_code;

    // Wrong recovery code -> 403
    const badRec = await callWorker(env, "POST", "/api/v1/players/register", {
      headers: { "CF-Connecting-IP": "10.0.0.3" },
      body: {
        player_id: "plr_selftest_a01",
        display_name: "ArchivistAlpha",
        claim_recovery_code: "REC-0000000000000000",
      },
    });
    assert.equal(badRec.status, 403);
    assert.equal(badRec.json.error, "INVALID_RECOVERY_CODE");

    // Valid recovery code -> 200 + token rotation (preserves server profile even on same player_id)
    const goodRec = await callWorker(env, "POST", "/api/v1/players/register", {
      headers: { "CF-Connecting-IP": "10.0.0.3" },
      body: {
        player_id: "plr_selftest_a01",
        display_name: "OverwrittenLocalName",
        title_id: "TITLE_RELIC_SCHOLAR",
        showcase: {},
        claim_recovery_code: recoveryA,
      },
    });
    assert.equal(goodRec.status, 200);
    assert.equal(goodRec.json.recovered, true);
    assert.equal(goodRec.json.display_name, "ArchivistAlpha");
    assert.equal(goodRec.json.title_id, "TITLE_NOVICE_ARCHIVIST");
    assert.match(goodRec.json.device_token, /^[0-9a-f]{64}$/);
    assert.notEqual(goodRec.json.device_token, tokenA1);
    const tokenA2 = goodRec.json.device_token;
    const preservedRow = await env.DB.prepare(
      "SELECT display_name, title_id, showcase_json FROM players WHERE player_id = ?1"
    )
      .bind("plr_selftest_a01")
      .first();
    assert.equal(preservedRow.display_name, "ArchivistAlpha");
    assert.equal(preservedRow.title_id, "TITLE_NOVICE_ARCHIVIST");
    assert.equal(preservedRow.showcase_json, JSON.stringify(showcaseA));

    // Old token rejected -> 403; rotated token accepted -> 200
    const oldAuth = await callWorker(env, "POST", "/api/v1/players/register", {
      headers: {
        "CF-Connecting-IP": "10.0.0.4",
        Authorization: `Bearer ${tokenA1}`,
      },
      body: { player_id: "plr_selftest_a01", display_name: "ArchivistAlpha" },
    });
    assert.equal(oldAuth.status, 403);
    assert.equal(oldAuth.json.error, "DEVICE_TOKEN_MISMATCH");

    const newAuth = await callWorker(env, "POST", "/api/v1/players/register", {
      headers: {
        "CF-Connecting-IP": "10.0.0.4",
        Authorization: `Bearer ${tokenA2}`,
      },
      body: { player_id: "plr_selftest_a01", display_name: "ArchivistAlpha", showcase: showcaseA },
    });
    assert.equal(newAuth.status, 200);
    assert.equal(newAuth.json.created, false);

    // Cross-PC recovery from a brand-new player_id (must recover plr_selftest_a01, not create a new row)
    const badCrossPc = await callWorker(env, "POST", "/api/v1/players/register", {
      headers: { "CF-Connecting-IP": "10.0.0.6" },
      body: {
        player_id: "plr_pc2_fresh_99",
        display_name: "Archivist",
        claim_recovery_code: "REC-FFFFFFFFFFFFFFFF",
      },
    });
    assert.equal(badCrossPc.status, 403);
    assert.equal(badCrossPc.json.error, "INVALID_RECOVERY_CODE");

    const crossPcRec = await callWorker(env, "POST", "/api/v1/players/register", {
      headers: { "CF-Connecting-IP": "10.0.0.6" },
      body: {
        player_id: "plr_pc2_fresh_99",
        display_name: "ArchivistAlpha",
        title_id: "TITLE_RELIC_SCHOLAR",
        showcase: showcaseA,
        claim_recovery_code: recoveryA,
      },
    });
    assert.equal(crossPcRec.status, 200);
    assert.equal(crossPcRec.json.created, false);
    assert.equal(crossPcRec.json.recovered, true);
    assert.equal(crossPcRec.json.player_id, "plr_selftest_a01");
    assert.match(crossPcRec.json.device_token, /^[0-9a-f]{64}$/);
    assert.notEqual(crossPcRec.json.device_token, tokenA2);
    const tokenA3 = crossPcRec.json.device_token;

    const oldTokenAfterCrossPc = await callWorker(env, "POST", "/api/v1/players/register", {
      headers: { "CF-Connecting-IP": "10.0.0.6", Authorization: `Bearer ${tokenA2}` },
      body: { player_id: "plr_selftest_a01", display_name: "ArchivistAlpha" },
    });
    assert.equal(oldTokenAfterCrossPc.status, 403);

    const tokenA2Ref = tokenA3;

    // Register Player B with client-supplied 64-hex X-Device-Token
    const tokenB = "b".repeat(64);
    const regB = await callWorker(env, "POST", "/api/v1/players/register", {
      headers: {
        "CF-Connecting-IP": "10.0.0.5",
        "X-Device-Token": tokenB,
      },
      body: {
        player_id: "plr_selftest_b02",
        display_name: "SpeedrunnerB",
        showcase: { player_id: "plr_selftest_b02", display_name: "SpeedrunnerB" },
      },
    });
    assert.equal(regB.status, 201);
    assert.equal(regB.json.device_token, undefined);
    assert.match(regB.json.recovery_code, /^REC-[0-9A-F]{16}$/);

    // SQLite CHECK boundary tests on /players/register (must return 400, never 500)
    for (const badTitle of ["", "   ", "T".repeat(65)]) {
      const badTitleReg = await callWorker(env, "POST", "/api/v1/players/register", {
        headers: { "CF-Connecting-IP": "10.0.0.9" },
        body: { player_id: "plr_bad_title_01", display_name: "ValidName", title_id: badTitle },
      });
      assert.equal(badTitleReg.status, 400);
      assert.equal(badTitleReg.json.error, "INVALID_TITLE_ID");
    }

    // 4. POST /api/v1/runs/submit (401, 403, 400, 413, 422, 201 VERIFIED, 409, 201 FLAGGED, ENDLESS)
    const validChecksum = "a1b2c3d4".repeat(8);
    const baseDailyRun = {
      player_id: "plr_selftest_a01",
      category: "DAILY_SEED",
      seed_date: daily.json.seed_date,
      seed_string: daily.json.seed_string,
      ruleset_version: daily.json.ruleset_version,
      score: 12000,
      floors_cleared: 5,
      total_turns: 24,
      damage_taken: 1,
      environmental_kills: 4,
      outcome: "VICTORY",
      turn_log_checksum: validChecksum,
      turn_digest: [{ floor: 1, turns: 5, score: 2000, hash8: "a1b2c3d4" }],
      showcase: showcaseA,
    };

    const unauthRun = await callWorker(env, "POST", "/api/v1/runs/submit", {
      headers: { "CF-Connecting-IP": "10.0.1.1" },
      body: baseDailyRun,
    });
    assert.equal(unauthRun.status, 401);

    const badTokenRun = await callWorker(env, "POST", "/api/v1/runs/submit", {
      headers: { "CF-Connecting-IP": "10.0.1.1", Authorization: `Bearer ${tokenA1}` },
      body: baseDailyRun,
    });
    assert.equal(badTokenRun.status, 403);

    const negMetricsRun = await callWorker(env, "POST", "/api/v1/runs/submit", {
      headers: { "CF-Connecting-IP": "10.0.1.1", Authorization: `Bearer ${tokenA2Ref}` },
      body: { ...baseDailyRun, score: -10 },
    });
    assert.equal(negMetricsRun.status, 400);

    for (const badMetric of [
      { environmental_kills: -1 },
      { environmental_kills: "hack" },
      { environmental_kills: 1.5 },
      { damage_taken: -1 },
      { damage_taken: "hack" },
    ]) {
      const badRun = await callWorker(env, "POST", "/api/v1/runs/submit", {
        headers: { "CF-Connecting-IP": "10.0.1.1", Authorization: `Bearer ${tokenA2Ref}` },
        body: { ...baseDailyRun, ...badMetric },
      });
      assert.equal(badRun.status, 400);
      assert.equal(badRun.json.error, "INVALID_RUN_METRICS_OR_SHOWCASE");
    }

    const oversizedShowcaseRun = await callWorker(env, "POST", "/api/v1/runs/submit", {
      headers: { "CF-Connecting-IP": "10.0.1.2", Authorization: `Bearer ${tokenA2Ref}` },
      body: { ...baseDailyRun, showcase: { blob: "x".repeat(4200) } },
    });
    assert.equal(oversizedShowcaseRun.status, 400);
    assert.equal(oversizedShowcaseRun.json.error, "INVALID_RUN_METRICS_OR_SHOWCASE");

    const oversizedBodyRun = await callWorker(env, "POST", "/api/v1/runs/submit", {
      headers: { "CF-Connecting-IP": "10.0.1.2", Authorization: `Bearer ${tokenA2Ref}` },
      rawBody: JSON.stringify({ ...baseDailyRun, showcase: { blob: "y".repeat(8500) } }),
    });
    assert.equal(oversizedBodyRun.status, 413);
    assert.equal(oversizedBodyRun.json.error, "PAYLOAD_TOO_LARGE");

    const seedMismatchRun = await callWorker(env, "POST", "/api/v1/runs/submit", {
      headers: { "CF-Connecting-IP": "10.0.1.3", Authorization: `Bearer ${tokenA2Ref}` },
      body: { ...baseDailyRun, seed_string: "GNOL-DAILY-WRONG" },
    });
    assert.equal(seedMismatchRun.status, 400);
    assert.equal(seedMismatchRun.json.error, "DAILY_SEED_MISMATCH");

    const cheatScoreRun = await callWorker(env, "POST", "/api/v1/runs/submit", {
      headers: { "CF-Connecting-IP": "10.0.1.3", Authorization: `Bearer ${tokenA2Ref}` },
      body: { ...baseDailyRun, score: 999999 },
    });
    assert.equal(cheatScoreRun.status, 422);
    assert.equal(cheatScoreRun.json.reason, "SCORE_EXCEEDS_THEORETICAL_CEILING");

    const badChecksumRun = await callWorker(env, "POST", "/api/v1/runs/submit", {
      headers: { "CF-Connecting-IP": "10.0.1.4", Authorization: `Bearer ${tokenA2Ref}` },
      body: { ...baseDailyRun, turn_log_checksum: "bad_hash" },
    });
    assert.equal(badChecksumRun.status, 422);
    assert.equal(badChecksumRun.json.reason, "INVALID_CHECKSUM_FORMAT");

    const lowTurnsRun = await callWorker(env, "POST", "/api/v1/runs/submit", {
      headers: { "CF-Connecting-IP": "10.0.1.4", Authorization: `Bearer ${tokenA2Ref}` },
      body: { ...baseDailyRun, total_turns: 5 },
    });
    assert.equal(lowTurnsRun.status, 422);
    assert.equal(lowTurnsRun.json.reason, "TURN_COUNT_OUT_OF_BOUNDS");

    // SQLite CHECK boundary tests on /runs/submit (must return 400 or 422, never 500)
    const endlessBase = {
      ...baseDailyRun,
      category: "ENDLESS_RIFT",
      seed_string: "GNOL-ENDLESS-CHK1",
      ruleset_version: "v1.0.0",
    };
    const overFloorsRun = await callWorker(env, "POST", "/api/v1/runs/submit", {
      headers: { "CF-Connecting-IP": "10.0.1.7", Authorization: `Bearer ${tokenA2Ref}` },
      body: { ...endlessBase, floors_cleared: 1000, total_turns: 4000 },
    });
    assert.equal(overFloorsRun.status, 400);
    assert.equal(overFloorsRun.json.error, "INVALID_RUN_METRICS_OR_SHOWCASE");

    const overScoreCapRun = await callWorker(env, "POST", "/api/v1/runs/submit", {
      headers: { "CF-Connecting-IP": "10.0.1.7", Authorization: `Bearer ${tokenA2Ref}` },
      body: { ...endlessBase, environmental_kills: 300000, score: 100000001 },
    });
    assert.equal(overScoreCapRun.status, 422);
    assert.equal(overScoreCapRun.json.error, "ANTICHEAT_REJECTED");

    const overTurnsCapRun = await callWorker(env, "POST", "/api/v1/runs/submit", {
      headers: { "CF-Connecting-IP": "10.0.1.7", Authorization: `Bearer ${tokenA2Ref}` },
      body: { ...endlessBase, total_turns: 50001 },
    });
    assert.equal(overTurnsCapRun.status, 422);
    assert.equal(overTurnsCapRun.json.reason, "TURN_COUNT_OUT_OF_BOUNDS");

    for (const badSeed of ["", "abc", "S".repeat(65)]) {
      const badSeedRun = await callWorker(env, "POST", "/api/v1/runs/submit", {
        headers: { "CF-Connecting-IP": "10.0.1.8", Authorization: `Bearer ${tokenA2Ref}` },
        body: { ...endlessBase, seed_string: badSeed },
      });
      assert.equal(badSeedRun.status, 400);
      assert.equal(badSeedRun.json.error, "INVALID_SEED_STRING");
    }

    for (const badRuleset of ["", "   ", "V".repeat(25)]) {
      const badRulesetRun = await callWorker(env, "POST", "/api/v1/runs/submit", {
        headers: { "CF-Connecting-IP": "10.0.1.8", Authorization: `Bearer ${tokenA2Ref}` },
        body: { ...endlessBase, ruleset_version: badRuleset },
      });
      assert.equal(badRulesetRun.status, 400);
      assert.equal(badRulesetRun.json.error, "INVALID_RULESET_VERSION");
    }

    const verifiedRun = await callWorker(env, "POST", "/api/v1/runs/submit", {
      headers: { "CF-Connecting-IP": "10.0.1.5", Authorization: `Bearer ${tokenA2Ref}` },
      body: baseDailyRun,
    });
    assert.equal(verifiedRun.status, 201);
    assert.equal(verifiedRun.json.verification_status, "VERIFIED");

    const dupRun = await callWorker(env, "POST", "/api/v1/runs/submit", {
      headers: { "CF-Connecting-IP": "10.0.1.5", Authorization: `Bearer ${tokenA2Ref}` },
      body: baseDailyRun,
    });
    assert.equal(dupRun.status, 409);
    assert.equal(dupRun.json.error, "DAILY_RUN_ALREADY_SUBMITTED");

    const flaggedRun = await callWorker(env, "POST", "/api/v1/runs/submit", {
      headers: { "CF-Connecting-IP": "10.0.1.6", Authorization: `Bearer ${tokenB}` },
      body: {
        ...baseDailyRun,
        player_id: "plr_selftest_b02",
        total_turns: 18,
        damage_taken: 0,
        score: 11000,
      },
    });
    assert.equal(flaggedRun.status, 201);
    assert.equal(flaggedRun.json.verification_status, "FLAGGED");

    // 5. GET /api/v1/leaderboard (excludes FLAGGED; validates limit query param)
    const badLimit = await callWorker(env, "GET", "/api/v1/leaderboard?category=DAILY_SEED&limit=abc", {
      headers: { "CF-Connecting-IP": "10.0.2.1" },
    });
    assert.equal(badLimit.status, 400);
    assert.equal(badLimit.json.error, "INVALID_QUERY_PARAMS");

    const lb = await callWorker(
      env,
      "GET",
      `/api/v1/leaderboard?category=DAILY_SEED&seed_date=${daily.json.seed_date}`,
      { headers: { "CF-Connecting-IP": "10.0.2.1" } }
    );
    assert.equal(lb.status, 200);
    assert.equal(lb.json.entries.length, 1);
    assert.equal(lb.json.entries[0].player_id, "plr_selftest_a01");
    assert.equal(lb.json.entries[0].rank, 1);
    assert.equal(lb.json.entries[0].hall_of_fame_statue_slot, 1);

    // 6. PUT /api/v1/hideout
    const compactHideout = {
      player_id: "plr_selftest_a01",
      hideout_name: "Cozy Candle Nook",
      theme_id: "COZY_GUILD_OAK",
      grid_width: 12,
      grid_height: 12,
      layout: { items: [{ id: "hearth", x: 1, z: 1, r: 0 }] },
      owner_showcase: showcaseA,
    };

    const badHideoutAuth = await callWorker(env, "PUT", "/api/v1/hideout", {
      headers: { "CF-Connecting-IP": "10.0.3.1", Authorization: `Bearer ${tokenA1}` },
      body: compactHideout,
    });
    assert.equal(badHideoutAuth.status, 403);

    const bigLayoutHideout = await callWorker(env, "PUT", "/api/v1/hideout", {
      headers: { "CF-Connecting-IP": "10.0.3.1", Authorization: `Bearer ${tokenA2Ref}` },
      body: { ...compactHideout, layout: { pad: "z".repeat(4200) } },
    });
    assert.equal(bigLayoutHideout.status, 400);
    assert.equal(bigLayoutHideout.json.error, "INVALID_OR_OVERSIZED_HIDEOUT_SNAPSHOT");

    // SQLite CHECK boundary tests on PUT /api/v1/hideout (must return 400, never 500)
    for (const badTheme of ["", "   ", "H".repeat(65)]) {
      const badThemeHideout = await callWorker(env, "PUT", "/api/v1/hideout", {
        headers: { "CF-Connecting-IP": "10.0.3.1", Authorization: `Bearer ${tokenA2Ref}` },
        body: { ...compactHideout, theme_id: badTheme },
      });
      assert.equal(badThemeHideout.status, 400);
      assert.equal(badThemeHideout.json.error, "INVALID_OR_OVERSIZED_HIDEOUT_SNAPSHOT");
    }
    for (const badName of ["", "   ", "N".repeat(49)]) {
      const badNameHideout = await callWorker(env, "PUT", "/api/v1/hideout", {
        headers: { "CF-Connecting-IP": "10.0.3.1", Authorization: `Bearer ${tokenA2Ref}` },
        body: { ...compactHideout, hideout_name: badName },
      });
      assert.equal(badNameHideout.status, 400);
      assert.equal(badNameHideout.json.error, "INVALID_OR_OVERSIZED_HIDEOUT_SNAPSHOT");
    }

    const putHideout = await callWorker(env, "PUT", "/api/v1/hideout", {
      headers: { "CF-Connecting-IP": "10.0.3.2", Authorization: `Bearer ${tokenA2Ref}` },
      body: compactHideout,
    });
    assert.equal(putHideout.status, 200);
    assert.match(putHideout.json.share_code, /^GNOL-[A-Z2-9]{6}$/);
    const shareCode = putHideout.json.share_code;

    // 7. GET /api/v1/hideout/:share_code
    const badCodeGet = await callWorker(env, "GET", "/api/v1/hideout/GNOL-ARCH-0001", {
      headers: { "CF-Connecting-IP": "10.0.4.1" },
    });
    assert.equal(badCodeGet.status, 400);

    const missingHideout = await callWorker(env, "GET", "/api/v1/hideout/GNOL-ZZZZZZ", {
      headers: { "CF-Connecting-IP": "10.0.4.1" },
    });
    assert.equal(missingHideout.status, 404);

    const getHideout = await callWorker(env, "GET", `/api/v1/hideout/${shareCode}`, {
      headers: { "CF-Connecting-IP": "10.0.4.1" },
    });
    assert.equal(getHideout.status, 200);
    assert.equal(getHideout.json.hideout_name, "Cozy Candle Nook");
    assert.equal(getHideout.json.commendations_count, 0);

    // 7b. Leaderboard exposes published share_code & Top-3 hall_of_fame_statue_slot for ENDLESS_RIFT + RELIC_MASTERY
    const lbWithCode = await callWorker(
      env,
      "GET",
      `/api/v1/leaderboard?category=DAILY_SEED&seed_date=${daily.json.seed_date}`,
      { headers: { "CF-Connecting-IP": "10.0.4.2" } }
    );
    assert.equal(lbWithCode.status, 200);
    assert.equal(lbWithCode.json.entries[0].share_code, shareCode);

    for (const [idx, cat] of [
      [1, "ENDLESS_RIFT"],
      [2, "ENDLESS_RIFT"],
      [3, "ENDLESS_RIFT"],
      [1, "RELIC_MASTERY"],
      [2, "RELIC_MASTERY"],
      [3, "RELIC_MASTERY"],
      [4, "RELIC_MASTERY"],
    ]) {
      const pid = `plr_hof_cat_${idx}`;
      const tok = `${idx}`.repeat(64);
      if (cat === "ENDLESS_RIFT" || idx === 4) {
        const regRes = await callWorker(env, "POST", "/api/v1/players/register", {
          headers: { "CF-Connecting-IP": `10.0.4.${10 + idx}`, "X-Device-Token": tok },
          body: { player_id: pid, display_name: `Champ${idx}` },
        });
        assert.ok(regRes.status === 200 || regRes.status === 201);
      }
      const subRes = await callWorker(env, "POST", "/api/v1/runs/submit", {
        headers: { "CF-Connecting-IP": `10.0.4.${20 + idx}`, Authorization: `Bearer ${tok}` },
        body: {
          ...endlessBase,
          player_id: pid,
          category: cat,
          seed_string: `GNOL-${cat}-${idx}`,
          floors_cleared: 6 - idx,
          score: 9000 - idx * 500,
          total_turns: 20 + idx,
          showcase: { player_id: pid, display_name: `Champ${idx}` },
        },
      });
      assert.equal(subRes.status, 201);
    }
    const lbEndless = await callWorker(env, "GET", "/api/v1/leaderboard?category=ENDLESS_RIFT&limit=10", {
      headers: { "CF-Connecting-IP": "10.0.4.30" },
    });
    assert.equal(lbEndless.status, 200);
    assert.equal(lbEndless.json.entries.length, 3);
    assert.deepEqual(
      lbEndless.json.entries.map((e) => e.hall_of_fame_statue_slot),
      [1, 2, 3]
    );
    const lbRelic = await callWorker(env, "GET", "/api/v1/leaderboard?category=RELIC_MASTERY&limit=10", {
      headers: { "CF-Connecting-IP": "10.0.4.31" },
    });
    assert.equal(lbRelic.status, 200);
    assert.equal(lbRelic.json.entries.length, 4);
    assert.deepEqual(
      lbRelic.json.entries.map((e) => e.hall_of_fame_statue_slot),
      [1, 2, 3, null]
    );

    // 8. POST /api/v1/hideout/:share_code/commend (1/day UTC + all 4 VALID_EMOTES)
    const selfCommend = await callWorker(env, "POST", `/api/v1/hideout/${shareCode}/commend`, {
      headers: { "CF-Connecting-IP": "10.0.5.1", Authorization: `Bearer ${tokenA2Ref}` },
      body: { voter_player_id: "plr_selftest_a01", emote_tag: "COZY_TEA" },
    });
    assert.equal(selfCommend.status, 400);
    assert.equal(selfCommend.json.error, "CANNOT_COMMEND_OWN_HIDEOUT");

    const badEmote = await callWorker(env, "POST", `/api/v1/hideout/${shareCode}/commend`, {
      headers: { "CF-Connecting-IP": "10.0.5.1", Authorization: `Bearer ${tokenB}` },
      body: { voter_player_id: "plr_selftest_b02", emote_tag: "BAD_EMOTE" },
    });
    assert.equal(badEmote.status, 400);
    assert.equal(badEmote.json.error, "INVALID_EMOTE_TAG");

    const firstCommend = await callWorker(env, "POST", `/api/v1/hideout/${shareCode}/commend`, {
      headers: { "CF-Connecting-IP": "10.0.5.2", Authorization: `Bearer ${tokenB}` },
      body: { voter_player_id: "plr_selftest_b02", emote_tag: "COZY_TEA" },
    });
    assert.equal(firstCommend.status, 200);
    assert.equal(firstCommend.json.newly_commended, true);
    assert.equal(firstCommend.json.commendations_count, 1);
    assert.equal(firstCommend.json.emote_tag, "COZY_TEA");
    assert.match(firstCommend.json.commended_utc_date, /^\d{4}-\d{2}-\d{2}$/);

    const secondCommend = await callWorker(env, "POST", `/api/v1/hideout/${shareCode}/commend`, {
      headers: { "CF-Connecting-IP": "10.0.5.2", Authorization: `Bearer ${tokenB}` },
      body: { voter_player_id: "plr_selftest_b02", emote_tag: "MASTER_TACTICIAN" },
    });
    assert.equal(secondCommend.status, 200);
    assert.equal(secondCommend.json.newly_commended, false);
    assert.equal(secondCommend.json.commendations_count, 1);

    // Simulate next UTC day reset & exercise remaining VALID_EMOTES (FASHION_ICON, RELIC_CURATOR)
    db.prepare("UPDATE hideout_commendations SET commended_utc_date = '2000-01-01' WHERE share_code = ? AND voter_player_id = ?").run(
      shareCode,
      "plr_selftest_b02"
    );
    const nextDayFashion = await callWorker(env, "POST", `/api/v1/hideout/${shareCode}/commend`, {
      headers: { "CF-Connecting-IP": "10.0.5.3", Authorization: `Bearer ${tokenB}` },
      body: { voter_player_id: "plr_selftest_b02", emote_tag: "FASHION_ICON" },
    });
    assert.equal(nextDayFashion.status, 200);
    assert.equal(nextDayFashion.json.newly_commended, true);
    assert.equal(nextDayFashion.json.commendations_count, 2);
    assert.equal(nextDayFashion.json.emote_tag, "FASHION_ICON");

    const voter4Token = "4".repeat(64);
    await callWorker(env, "POST", "/api/v1/players/register", {
      headers: { "CF-Connecting-IP": "10.0.5.4", "X-Device-Token": voter4Token },
      body: { player_id: "plr_hof_cat_4", display_name: "Champ4" },
    });
    const curatorCommend = await callWorker(env, "POST", `/api/v1/hideout/${shareCode}/commend`, {
      headers: { "CF-Connecting-IP": "10.0.5.5", Authorization: `Bearer ${voter4Token}` },
      body: { voter_player_id: "plr_hof_cat_4", emote_tag: "RELIC_CURATOR" },
    });
    assert.equal(curatorCommend.status, 200);
    assert.equal(curatorCommend.json.newly_commended, true);
    assert.equal(curatorCommend.json.commendations_count, 3);
    assert.equal(curatorCommend.json.emote_tag, "RELIC_CURATOR");

    // 9. Adversarial 3-layer validation tests (NUL/control chars, explicit null, wrong types, malformed query -> 400, never 500)
    let ipCounter = 1;
    const nextIp = () => `10.99.${Math.floor(ipCounter / 250)}.${(ipCounter++ % 250) + 1}`;

    // 9a. NUL (\u0000) and control char (\n) across register, runs/submit (ENDLESS_RIFT), hideout, and nested blobs
    for (const badCtrl of ["\u0000", "\u0000abc", "abc\u0000def", "line1\nline2", "\n"]) {
      for (const regPatch of [
        { title_id: badCtrl },
        { display_name: badCtrl === "\u0000" ? "\u0000ab" : `Nm${badCtrl}` },
        { player_id: `plr_${badCtrl}12345` },
        { claim_recovery_code: `REC-${badCtrl}1234` },
      ]) {
        const res = await callWorker(env, "POST", "/api/v1/players/register", {
          headers: { "CF-Connecting-IP": nextIp(), Authorization: `Bearer ${tokenA2Ref}` },
          body: { player_id: "plr_selftest_a01", display_name: "ArchivistAlpha", ...regPatch },
        });
        assert.equal(res.status, 400, `register ctrl char ${JSON.stringify(regPatch)} -> ${res.status}`);
      }

      for (const runPatch of [
        { seed_string: `GNOL-${badCtrl}1234` },
        { ruleset_version: `v1${badCtrl}` },
        { player_id: `plr_${badCtrl}12345` },
      ]) {
        const res = await callWorker(env, "POST", "/api/v1/runs/submit", {
          headers: { "CF-Connecting-IP": nextIp(), Authorization: `Bearer ${tokenA2Ref}` },
          body: { ...endlessBase, ...runPatch },
        });
        assert.equal(res.status, 400, `runs/submit ctrl char ${JSON.stringify(runPatch)} -> ${res.status}`);
      }

      for (const hidePatch of [
        { hideout_name: `Nook${badCtrl}` },
        { theme_id: `THEME${badCtrl}` },
        { player_id: `plr_${badCtrl}12345` },
      ]) {
        const res = await callWorker(env, "PUT", "/api/v1/hideout", {
          headers: { "CF-Connecting-IP": nextIp(), Authorization: `Bearer ${tokenA2Ref}` },
          body: { ...compactHideout, ...hidePatch },
        });
        assert.equal(res.status, 400, `hideout ctrl char ${JSON.stringify(hidePatch)} -> ${res.status}`);
      }
    }

    // Nested \u0000 inside showcase / layout objects & keys -> 400 INVALID_CONTROL_CHARACTER
    const nestedRegNul = await callWorker(env, "POST", "/api/v1/players/register", {
      headers: { "CF-Connecting-IP": nextIp(), Authorization: `Bearer ${tokenA2Ref}` },
      body: { player_id: "plr_selftest_a01", display_name: "ArchivistAlpha", showcase: { nested: { note: "bad\u0000val" } } },
    });
    assert.equal(nestedRegNul.status, 400);
    assert.equal(nestedRegNul.json.error, "INVALID_CONTROL_CHARACTER");

    const nestedHideoutNul = await callWorker(env, "PUT", "/api/v1/hideout", {
      headers: { "CF-Connecting-IP": nextIp(), Authorization: `Bearer ${tokenA2Ref}` },
      body: { ...compactHideout, layout: { "bad\u0000key": 1 } },
    });
    assert.equal(nestedHideoutNul.status, 400);
    assert.equal(nestedHideoutNul.json.error, "INVALID_CONTROL_CHARACTER");

    // 9b. Explicit null & wrong-type rejections (-> 400, never coerced/defaulted)
    for (const badRegType of [
      { player_id: null },
      { player_id: 12345678 },
      { showcase: null },
      { showcase: [] },
      { showcase: 123 },
      { claim_recovery_code: null },
      { claim_recovery_code: 123 },
      { claim_recovery_code: [] },
    ]) {
      const res = await callWorker(env, "POST", "/api/v1/players/register", {
        headers: { "CF-Connecting-IP": nextIp(), Authorization: `Bearer ${tokenA2Ref}` },
        body: { player_id: "plr_selftest_a01", display_name: "ArchivistAlpha", ...badRegType },
      });
      assert.equal(res.status, 400, `register type ${JSON.stringify(badRegType)} -> ${res.status}`);
    }

    for (const badRunType of [
      { category: null },
      { category: 123 },
      { category: ["daily"] },
      { outcome: null },
      { outcome: 123 },
      { outcome: ["VICTORY"] },
      { player_id: null },
      { player_id: 12345678 },
      { showcase: null },
      { showcase: [] },
      { turn_digest: null },
      { turn_digest: 123 },
      { turn_digest: "bad" },
      { turn_log_checksum: null },
      { turn_log_checksum: 123 },
      { turn_log_checksum: [] },
    ]) {
      const res = await callWorker(env, "POST", "/api/v1/runs/submit", {
        headers: { "CF-Connecting-IP": nextIp(), Authorization: `Bearer ${tokenA2Ref}` },
        body: { ...endlessBase, ...badRunType },
      });
      assert.equal(res.status, 400, `runs/submit type ${JSON.stringify(badRunType)} -> ${res.status}`);
    }

    for (const badHideType of [
      { player_id: null },
      { player_id: 12345678 },
      { layout: null },
      { layout: [] },
      { layout: 123 },
      { owner_showcase: null },
      { owner_showcase: [] },
      { owner_showcase: 123 },
    ]) {
      const res = await callWorker(env, "PUT", "/api/v1/hideout", {
        headers: { "CF-Connecting-IP": nextIp(), Authorization: `Bearer ${tokenA2Ref}` },
        body: { ...compactHideout, ...badHideType },
      });
      assert.equal(res.status, 400, `hideout type ${JSON.stringify(badHideType)} -> ${res.status}`);
    }

    for (const badCommendType of [
      { voter_player_id: null },
      { voter_player_id: 12345678 },
      { emote_tag: null },
      { emote_tag: 123 },
      { emote_tag: ["COZY_TEA"] },
    ]) {
      const res = await callWorker(env, "POST", `/api/v1/hideout/${shareCode}/commend`, {
        headers: { "CF-Connecting-IP": nextIp(), Authorization: `Bearer ${tokenB}` },
        body: { voter_player_id: "plr_selftest_b02", emote_tag: "COZY_TEA", ...badCommendType },
      });
      assert.equal(res.status, 400, `commend type ${JSON.stringify(badCommendType)} -> ${res.status}`);
    }

    // 9c. Malformed leaderboard seed_date -> 400 INVALID_QUERY_PARAMS
    const badLbDate = await callWorker(env, "GET", "/api/v1/leaderboard?category=DAILY_SEED&seed_date=bad", {
      headers: { "CF-Connecting-IP": nextIp() },
    });
    assert.equal(badLbDate.status, 400);
    assert.equal(badLbDate.json.error, "INVALID_QUERY_PARAMS");

    // 9d. Valid endlessBase (inherits seed_date in body, worker binds null) still succeeds -> 201
    const validEndless = await callWorker(env, "POST", "/api/v1/runs/submit", {
      headers: { "CF-Connecting-IP": nextIp(), Authorization: `Bearer ${tokenA2Ref}` },
      body: endlessBase,
    });
    assert.equal(validEndless.status, 201);
    assert.equal(validEndless.json.seed_date, null);

    console.log("[PASS] local_worker_d1_harness --selftest: all 8 endpoints & edge cases verified.");
  } finally {
    db.close();
  }
}

function readNodeRequestBody(req) {
  return new Promise((resolve, reject) => {
    const chunks = [];
    req.on("data", (chunk) => chunks.push(chunk));
    req.on("end", () => resolve(Buffer.concat(chunks)));
    req.on("error", reject);
  });
}

function serveWorker(port = 8787, dbPath = ":memory:") {
  const { db, d1 } = openLocalD1(dbPath);
  const env = createEnv(d1);

  const server = http.createServer(async (req, res) => {
    try {
      const url = `http://127.0.0.1${req.url || "/"}`;
      const method = (req.method || "GET").toUpperCase();
      const headers = new Headers();
      for (const [k, v] of Object.entries(req.headers)) {
        if (Array.isArray(v)) {
          for (const item of v) headers.append(k, item);
        } else if (typeof v === "string") {
          headers.set(k, v);
        }
      }
      const init = { method, headers };
      if (method !== "GET" && method !== "HEAD") {
        const raw = await readNodeRequestBody(req);
        if (raw.length > 0) {
          init.body = raw;
        }
      }
      const webRes = await worker.fetch(new Request(url, init), env);
      const resHeaders = {};
      webRes.headers.forEach((val, key) => {
        resHeaders[key] = val;
      });
      const buf = Buffer.from(await webRes.arrayBuffer());
      res.writeHead(webRes.status, resHeaders);
      res.end(buf);
    } catch (err) {
      res.writeHead(500, { "Content-Type": "application/json" });
      res.end(JSON.stringify({ ok: false, error: "HARNESS_ERROR", detail: String(err) }));
    }
  });

  const shutdown = () => {
    server.close(() => {
      try {
        db.close();
      } catch {
        // ignore close error
      }
      process.exit(0);
    });
    setTimeout(() => process.exit(0), 500).unref();
  };

  process.on("SIGINT", shutdown);
  process.on("SIGTERM", shutdown);

  server.listen(port, "127.0.0.1", () => {
    const addr = server.address();
    const actualPort = typeof addr === "object" && addr ? addr.port : port;
    process.stdout.write(`LISTENING http://127.0.0.1:${actualPort}\n`);
  });
}

function parseArgs(argv) {
  const opts = { selftest: false, serve: false, port: 8787, db: ":memory:" };
  for (let i = 0; i < argv.length; i += 1) {
    const arg = argv[i];
    if (arg === "--selftest") opts.selftest = true;
    else if (arg === "--serve") opts.serve = true;
    else if (arg === "--port" && i + 1 < argv.length) {
      opts.port = Number(argv[i + 1]);
      i += 1;
    } else if (arg === "--db" && i + 1 < argv.length) {
      opts.db = argv[i + 1];
      i += 1;
    }
  }
  return opts;
}

const isMain = process.argv[1] && path.resolve(process.argv[1]) === __filename;
if (isMain) {
  const opts = parseArgs(process.argv.slice(2));
  if (opts.selftest) {
    await runSelftest();
  } else if (opts.serve) {
    serveWorker(opts.port, opts.db);
  } else {
    console.error("Usage: node --experimental-strip-types tools/local_worker_d1_harness.mjs [--selftest | --serve --port <port> [--db <path>]]");
    process.exit(2);
  }
}

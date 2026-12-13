/**
 * GNOL Legacy — Zero-Cost Cloudflare Worker + D1 Async REST API (v1)
 *
 * Endpoints:
 *   GET  /api/v1/daily
 *   POST /api/v1/players/register
 *   POST /api/v1/runs/submit
 *   GET  /api/v1/leaderboard
 *   PUT  /api/v1/hideout
 *   GET  /api/v1/hideout/:share_code
 *   POST /api/v1/hideout/:share_code/commend
 *
 * Security & Quota Principles:
 * - Zero-Email Frictionless Auth: SHA-256(X-Device-Token) compared against
 *   players.device_token_hash in constant time (Worker-layer RLS equivalent).
 * - Strict Payload Caps: <= 4096 bytes per JSON blob (<= 8192 bytes total body).
 * - Zero-D1-Write Rate Limiting: Sliding-window token bucket in isolate memory
 *   preserves Cloudflare D1's 100,000 writes/day free quota.
 * - Parameterized D1 Prepared Statements exclusively (zero SQL string concat).
 */

export interface D1Meta {
  changes?: number;
  duration?: number;
  rows_read?: number;
  rows_written?: number;
}

export interface D1Result<T = Record<string, unknown>> {
  results: T[];
  success: boolean;
  meta: D1Meta;
}

export interface D1PreparedStatement {
  bind(...values: unknown[]): D1PreparedStatement;
  first<T = Record<string, unknown>>(colName?: string): Promise<T | null>;
  run<T = Record<string, unknown>>(): Promise<D1Result<T>>;
  all<T = Record<string, unknown>>(): Promise<D1Result<T>>;
}

export interface D1Database {
  prepare(query: string): D1PreparedStatement;
  batch<T = Record<string, unknown>>(statements: D1PreparedStatement[]): Promise<D1Result<T>[]>;
}

export interface Env {
  DB: D1Database;
  DAILY_SEED_SECRET?: string;
  ALLOWED_ORIGINS?: string;
  RULESET_VERSION?: string;
}

const MAX_BLOB_BYTES = 4096;
const MAX_REQUEST_BYTES = 8192;
const HEX_64_RE = /^[0-9a-f]{64}$/;
const ID_SAFE_RE = /^[A-Za-z0-9_-]{8,64}$/;
const SHARE_CODE_RE = /^GNOL-[A-Z2-9]{4,8}$/;
const DISPLAY_NAME_RE = /^[\p{L}\p{N} _.-]{2,24}$/u;
const CONTROL_CHAR_RE = /[\u0000-\u001f\u007f]/;
const DATE_ISO_RE = /^\d{4}-\d{2}-\d{2}$/;
const VALID_CATEGORIES = new Set(["DAILY_SEED", "ENDLESS_RIFT", "RELIC_MASTERY"]);
const VALID_OUTCOMES = new Set(["VICTORY", "DEFEATED", "RETIRED"]);
const VALID_EMOTES = new Set(["COZY_TEA", "MASTER_TACTICIAN", "FASHION_ICON", "RELIC_CURATOR"]);
const DAILY_MODIFIER_POOL = [
  ["CONDUCTIVE_RAIN", "CRACKED_PILLARS"],
  ["EMBER_WINDS", "HEAVY_KNOCKBACK"],
  ["FROST_FLOOR", "RESONANCE_SURGE"],
  ["OIL_LANTERNS", "VANGUARD_ARMOR"],
  ["MOSS_OVERGROWTH", "SWIFT_CURRENTS"],
];

interface RateBucket {
  count: number;
  windowStartMs: number;
}

// Per-isolate zero-cost memory map (avoids burning D1 write quota on rate checks)
const RATE_BUCKETS = new Map<string, RateBucket>();

function checkRateLimit(key: string, maxRequests: number, windowMs: number): boolean {
  const now = Date.now();
  if (RATE_BUCKETS.size > 4096) {
    for (const [k, b] of RATE_BUCKETS) {
      if (now - b.windowStartMs > windowMs) {
        RATE_BUCKETS.delete(k);
      }
    }
  }
  const existing = RATE_BUCKETS.get(key);
  if (!existing || now - existing.windowStartMs >= windowMs) {
    RATE_BUCKETS.set(key, { count: 1, windowStartMs: now });
    return true;
  }
  if (existing.count >= maxRequests) {
    return false;
  }
  existing.count += 1;
  return true;
}

function byteLength(input: string): number {
  return new TextEncoder().encode(input).byteLength;
}

function codepointLength(input: string): number {
  return Array.from(input).length;
}

async function sha256Hex(input: string): Promise<string> {
  const bytes = new TextEncoder().encode(input);
  const digest = await crypto.subtle.digest("SHA-256", bytes);
  return Array.from(new Uint8Array(digest))
    .map((b) => b.toString(16).padStart(2, "0"))
    .join("");
}

function timingSafeEqualHex(a: string, b: string): boolean {
  if (a.length !== b.length) {
    return false;
  }
  let diff = 0;
  for (let i = 0; i < a.length; i++) {
    diff |= a.charCodeAt(i) ^ b.charCodeAt(i);
  }
  return diff === 0;
}

function randomTokenHex(byteCount = 32): string {
  const buf = new Uint8Array(byteCount);
  crypto.getRandomValues(buf);
  return Array.from(buf)
    .map((b) => b.toString(16).padStart(2, "0"))
    .join("");
}

function deriveShareCodeFromHex(hexHash: string): string {
  const alphabet = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789";
  let code = "GNOL-";
  for (let i = 0; i < 6; i++) {
    const byteVal = parseInt(hexHash.slice(i * 2, i * 2 + 2), 16);
    code += alphabet[byteVal % alphabet.length];
  }
  return code;
}

function utcDateToday(): string {
  return new Date().toISOString().slice(0, 10);
}

function buildCorsHeaders(request: Request, env: Env): Record<string, string> {
  const origin = request.headers.get("Origin") ?? "";
  const allowedList = (env.ALLOWED_ORIGINS ?? "*")
    .split(",")
    .map((s) => s.trim())
    .filter(Boolean);

  let allowOrigin = "*";
  if (!allowedList.includes("*")) {
    allowOrigin = allowedList.includes(origin) ? origin : allowedList[0] ?? "https://html-classic.itch.zone";
  }

  return {
    "Access-Control-Allow-Origin": allowOrigin,
    "Access-Control-Allow-Methods": "GET, POST, PUT, OPTIONS",
    "Access-Control-Allow-Headers": "Content-Type, Authorization, X-Player-Id, X-Device-Token",
    "Access-Control-Max-Age": "86400",
    "Vary": "Origin",
  };
}

function extractDeviceToken(request: Request): string | null {
  const authHeader = request.headers.get("Authorization");
  if (authHeader) {
    const bearerMatch = authHeader.match(/^Bearer\s+(\S+)$/i);
    if (bearerMatch) {
      return bearerMatch[1].trim();
    }
  }
  const customHeader = request.headers.get("X-Device-Token");
  return customHeader ? customHeader.trim() : null;
}

function normalizeCategory(raw: string): string {
  const cleaned = raw.trim().toLowerCase();
  if (cleaned === "daily" || cleaned === "daily_seed") {
    return "DAILY_SEED";
  }
  if (cleaned === "endless" || cleaned === "endless_rift") {
    return "ENDLESS_RIFT";
  }
  if (cleaned === "relic" || cleaned === "relic_mastery") {
    return "RELIC_MASTERY";
  }
  return raw.trim().toUpperCase();
}

function jsonResponse(
  body: Record<string, unknown>,
  status: number,
  corsHeaders: Record<string, string>,
  extraHeaders: Record<string, string> = {}
): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: {
      "Content-Type": "application/json; charset=utf-8",
      ...corsHeaders,
      ...extraHeaders,
    },
  });
}

function containsNulChar(root: unknown): boolean {
  const stack: unknown[] = [root];
  while (stack.length > 0) {
    const cur = stack.pop();
    if (typeof cur === "string") {
      if (cur.includes("\u0000")) {
        return true;
      }
    } else if (Array.isArray(cur)) {
      for (let i = 0; i < cur.length; i++) {
        stack.push(cur[i]);
      }
    } else if (typeof cur === "object" && cur !== null) {
      for (const [k, v] of Object.entries(cur as Record<string, unknown>)) {
        if (k.includes("\u0000")) {
          return true;
        }
        stack.push(v);
      }
    }
  }
  return false;
}

async function readBoundedJson(
  request: Request
): Promise<{ ok: true; data: Record<string, unknown> } | { ok: false; status: number; error: string }> {
  const contentLength = Number(request.headers.get("Content-Length") ?? "0");
  if (contentLength > MAX_REQUEST_BYTES) {
    return { ok: false, status: 413, error: "PAYLOAD_TOO_LARGE" };
  }
  const rawText = await request.text();
  if (byteLength(rawText) > MAX_REQUEST_BYTES) {
    return { ok: false, status: 413, error: "PAYLOAD_TOO_LARGE" };
  }
  try {
    const parsed = JSON.parse(rawText);
    if (typeof parsed !== "object" || parsed === null || Array.isArray(parsed)) {
      return { ok: false, status: 400, error: "INVALID_JSON_OBJECT" };
    }
    if (containsNulChar(parsed)) {
      return { ok: false, status: 400, error: "INVALID_CONTROL_CHARACTER" };
    }
    return { ok: true, data: parsed as Record<string, unknown> };
  } catch {
    return { ok: false, status: 400, error: "MALFORMED_JSON" };
  }
}

function validateTextField(
  raw: unknown,
  opts: {
    defaultValue?: string;
    minLen: number;
    maxLen: number;
    pattern?: RegExp;
    trim?: boolean;
    normalize?: (s: string) => string;
  }
): { ok: true; value: string } | { ok: false } {
  if (raw === undefined) {
    return opts.defaultValue !== undefined ? { ok: true, value: opts.defaultValue } : { ok: false };
  }
  if (typeof raw !== "string") {
    return { ok: false };
  }
  const trimmed = (opts.trim ?? true) ? raw.trim() : raw;
  if (CONTROL_CHAR_RE.test(raw) || CONTROL_CHAR_RE.test(trimmed)) {
    return { ok: false };
  }
  const value = opts.normalize ? opts.normalize(trimmed) : trimmed;
  const len = codepointLength(value);
  if (len < opts.minLen || len > opts.maxLen) {
    return { ok: false };
  }
  if (opts.pattern && !opts.pattern.test(value)) {
    return { ok: false };
  }
  return { ok: true, value };
}

function validateEnumField(
  raw: unknown,
  validSet: Set<string>,
  opts: { defaultValue?: string; normalize?: (s: string) => string } = {}
): { ok: true; value: string } | { ok: false } {
  const res = validateTextField(raw, {
    defaultValue: opts.defaultValue,
    minLen: 1,
    maxLen: 64,
    normalize: opts.normalize,
  });
  if (!res.ok || !validSet.has(res.value)) {
    return { ok: false };
  }
  return res;
}

function resolvePlayerId(
  bodyValue: unknown,
  headerValue: string | null
): { ok: true; playerId: string } | { ok: false; status: number; error: string } {
  if (bodyValue !== undefined) {
    const res = validateTextField(bodyValue, { minLen: 8, maxLen: 64, pattern: ID_SAFE_RE });
    if (!res.ok) {
      return { ok: false, status: 400, error: "INVALID_PLAYER_ID" };
    }
    return { ok: true, playerId: res.value };
  }
  return { ok: true, playerId: (headerValue ?? "").trim() };
}

function validateJsonBlobField(
  raw: unknown,
  opts: { maxBytes?: number; defaultIfUndefined?: boolean; allowArray?: boolean } = {}
): string | null {
  const maxBytes = opts.maxBytes ?? MAX_BLOB_BYTES;
  const defaultIfUndefined = opts.defaultIfUndefined ?? true;
  const allowArray = opts.allowArray ?? false;
  if (raw === undefined) {
    return defaultIfUndefined ? "{}" : null;
  }
  if (typeof raw !== "object" || raw === null || (!allowArray && Array.isArray(raw))) {
    return null;
  }
  const serialized = JSON.stringify(raw);
  if (typeof serialized !== "string" || byteLength(serialized) > maxBytes) {
    return null;
  }
  return serialized;
}

function validateIntField(
  raw: unknown,
  opts: { defaultValue?: number; min: number; max: number }
): { ok: true; value: number } | { ok: false } {
  if (raw === undefined) {
    return opts.defaultValue !== undefined ? { ok: true, value: opts.defaultValue } : { ok: false };
  }
  if (typeof raw !== "number" || !Number.isSafeInteger(raw) || raw < opts.min || raw > opts.max) {
    return { ok: false };
  }
  return { ok: true, value: raw };
}

function classifySqliteConstraintError(err: unknown): { status: number; error: string } | null {
  if (typeof err !== "object" || err === null) {
    return null;
  }
  const errObj = err as { errcode?: unknown; message?: unknown };
  const errcode = typeof errObj.errcode === "number" ? errObj.errcode : 0;
  const msg = typeof errObj.message === "string" ? errObj.message : "";
  if (errcode === 2067 || msg.includes("UNIQUE constraint failed")) {
    return { status: 409, error: "CONSTRAINT_CONFLICT" };
  }
  if (
    errcode === 275 ||
    errcode === 1299 ||
    errcode === 787 ||
    msg.includes("CHECK constraint failed") ||
    msg.includes("NOT NULL constraint failed") ||
    msg.includes("FOREIGN KEY constraint failed")
  ) {
    return { status: 400, error: "CONSTRAINT_VALIDATION_FAILED" };
  }
  return null;
}

function safeParseJson<T>(raw: unknown, fallback: T): T {
  if (typeof raw !== "string" || raw.length === 0) {
    return fallback;
  }
  try {
    return JSON.parse(raw) as T;
  } catch {
    return fallback;
  }
}

async function verifyPlayerOwnership(
  env: Env,
  playerId: string,
  rawDeviceToken: string | null
): Promise<{ ok: true } | { ok: false; status: number; error: string }> {
  if (!ID_SAFE_RE.test(playerId) || !rawDeviceToken || rawDeviceToken.length < 16 || rawDeviceToken.length > 128) {
    return { ok: false, status: 401, error: "MISSING_OR_INVALID_CREDENTIALS" };
  }
  const row = await env.DB.prepare(
    "SELECT device_token_hash, is_banned FROM players WHERE player_id = ?1"
  )
    .bind(playerId)
    .first<{ device_token_hash: string; is_banned: number }>();

  if (!row) {
    return { ok: false, status: 404, error: "PLAYER_NOT_FOUND" };
  }
  if (row.is_banned === 1) {
    return { ok: false, status: 403, error: "PLAYER_SUSPENDED" };
  }
  const incomingHash = await sha256Hex(rawDeviceToken);
  if (!timingSafeEqualHex(incomingHash, row.device_token_hash)) {
    return { ok: false, status: 403, error: "DEVICE_TOKEN_MISMATCH" };
  }
  return { ok: true };
}

async function ensureDailySeed(env: Env, seedDate: string): Promise<Record<string, unknown>> {
  const existing = await env.DB.prepare(
    `SELECT seed_date, seed_string, ruleset_version, modifier_tags_json,
            target_floors, min_possible_turns, max_turn_budget
     FROM daily_seeds WHERE seed_date = ?1`
  )
    .bind(seedDate)
    .first<Record<string, unknown>>();

  if (existing) {
    return existing;
  }

  const secret = env.DAILY_SEED_SECRET ?? "gnol-dev-seed-secret-change-in-prod";
  const digest = await sha256Hex(`${secret}:${seedDate}`);
  const shortTag = digest.slice(0, 10).toUpperCase();
  const seedString = `GNOL-DAILY-${seedDate}-${shortTag}`;
  const modIndex = parseInt(digest.slice(10, 12), 16) % DAILY_MODIFIER_POOL.length;
  const modifiersJson = JSON.stringify(DAILY_MODIFIER_POOL[modIndex]);
  const rulesetVersion = env.RULESET_VERSION ?? "v1.0.0";
  const targetFloors = 5;
  const minPossibleTurns = 18;
  const maxTurnBudget = 600;

  await env.DB.prepare(
    `INSERT OR IGNORE INTO daily_seeds
       (seed_date, seed_string, ruleset_version, modifier_tags_json,
        target_floors, min_possible_turns, max_turn_budget)
     VALUES (?1, ?2, ?3, ?4, ?5, ?6, ?7)`
  )
    .bind(seedDate, seedString, rulesetVersion, modifiersJson, targetFloors, minPossibleTurns, maxTurnBudget)
    .run();

  return {
    seed_date: seedDate,
    seed_string: seedString,
    ruleset_version: rulesetVersion,
    modifier_tags_json: modifiersJson,
    target_floors: targetFloors,
    min_possible_turns: minPossibleTurns,
    max_turn_budget: maxTurnBudget,
  };
}

/**
 * Deterministic lightweight anti-cheat check for Daily & Endless runs.
 * Verifies turn/floor bounds, score formula ceiling, and client turn_log_checksum envelope.
 */
async function verifyDeterministicRunEnvelope(params: {
  playerId: string;
  seedString: string;
  rulesetVersion: string;
  floorsCleared: number;
  totalTurns: number;
  score: number;
  environmentalKills: number;
  damageTaken: number;
  outcome: string;
  turnLogChecksum: string;
  turnDigestRaw: string;
  minTurns: number;
  maxTurns: number;
  targetFloors: number;
}): Promise<{ valid: boolean; status: "VERIFIED" | "FLAGGED" | "REJECTED"; reason?: string }> {
  if (!HEX_64_RE.test(params.turnLogChecksum)) {
    return { valid: false, status: "REJECTED", reason: "INVALID_CHECKSUM_FORMAT" };
  }
  if (params.totalTurns < params.minTurns || params.totalTurns > params.maxTurns) {
    return { valid: false, status: "REJECTED", reason: "TURN_COUNT_OUT_OF_BOUNDS" };
  }
  // Each floor requires at least 3 tactical movement/objective turns on the 12x12 grid
  if (params.floorsCleared > 0 && params.totalTurns < params.floorsCleared * 3) {
    return { valid: false, status: "REJECTED", reason: "IMPOSSIBLE_TURNS_PER_FLOOR" };
  }
  if (params.outcome === "VICTORY" && params.floorsCleared < params.targetFloors) {
    return { valid: false, status: "REJECTED", reason: "VICTORY_BELOW_TARGET_FLOORS" };
  }
  if (params.environmentalKills > 100_000) {
    return { valid: false, status: "REJECTED", reason: "ENVIRONMENTAL_KILLS_EXCEEDS_MAX_CAP" };
  }
  if (params.score > 100_000_000) {
    return { valid: false, status: "REJECTED", reason: "SCORE_EXCEEDS_MAX_CAP" };
  }
  // Upper-bound tactical score ceiling: floor bonus + environmental kill bonus + turn efficiency cap
  const theoreticalMaxScore =
    params.floorsCleared * 2500 + params.environmentalKills * 450 + 5000;
  if (params.score > theoreticalMaxScore) {
    return { valid: false, status: "REJECTED", reason: "SCORE_EXCEEDS_THEORETICAL_CEILING" };
  }

  // Flag ultra-outlier speed/perfect runs for replay digest inspection without rejecting honest pros
  const suspiciousPerfectSpeed =
    params.outcome === "VICTORY" &&
    params.damageTaken === 0 &&
    params.totalTurns < params.floorsCleared * 4;

  return {
    valid: true,
    status: suspiciousPerfectSpeed ? "FLAGGED" : "VERIFIED",
  };
}

export default {
  async fetch(request: Request, env: Env): Promise<Response> {
    const corsHeaders = buildCorsHeaders(request, env);
    if (request.method === "OPTIONS") {
      return new Response(null, { status: 204, headers: corsHeaders });
    }

    const url = new URL(request.url);
    const path = url.pathname.replace(/\/+$/, "") || "/";
    const clientIp = request.headers.get("CF-Connecting-IP") ?? "local";

    try {
      // Health check
      if (request.method === "GET" && path === "/api/v1/health") {
        return jsonResponse(
          { ok: true, service: "gnol-legacy-async-api", ruleset_version: env.RULESET_VERSION ?? "v1.0.0" },
          200,
          corsHeaders
        );
      }

      // 1. GET /api/v1/daily
      if (request.method === "GET" && path === "/api/v1/daily") {
        if (!checkRateLimit(`read:${clientIp}`, 60, 60_000)) {
          return jsonResponse({ ok: false, error: "RATE_LIMITED" }, 429, corsHeaders);
        }
        const seedDate = utcDateToday();
        const seedRow = await ensureDailySeed(env, seedDate);
        return jsonResponse(
          {
            ok: true,
            seed_date: seedRow.seed_date,
            seed: seedRow.seed_string,
            seed_string: seedRow.seed_string,
            ruleset_version: seedRow.ruleset_version,
            modifier_tags: safeParseJson<string[]>(seedRow.modifier_tags_json, []),
            target_floors: seedRow.target_floors,
            min_possible_turns: seedRow.min_possible_turns,
            max_turn_budget: seedRow.max_turn_budget,
          },
          200,
          corsHeaders,
          { "Cache-Control": "public, max-age=300" }
        );
      }

      // 2. POST /api/v1/players/register
      if (request.method === "POST" && path === "/api/v1/players/register") {
        if (!checkRateLimit(`reg:${clientIp}`, 10, 60_000)) {
          return jsonResponse({ ok: false, error: "RATE_LIMITED" }, 429, corsHeaders);
        }
        const parsed = await readBoundedJson(request);
        if (!parsed.ok) {
          return jsonResponse({ ok: false, error: parsed.error }, parsed.status, corsHeaders);
        }

        const body = parsed.data;
        const pidRes =
          body.player_id === undefined
            ? { ok: true as const, value: `plr_${randomTokenHex(12)}` }
            : validateTextField(body.player_id, { minLen: 8, maxLen: 64, pattern: ID_SAFE_RE });
        if (!pidRes.ok) {
          return jsonResponse({ ok: false, error: "INVALID_PLAYER_ID" }, 400, corsHeaders);
        }
        const nameRes = validateTextField(body.display_name, {
          defaultValue: "Wandering Archivist",
          minLen: 2,
          maxLen: 24,
          pattern: DISPLAY_NAME_RE,
        });
        if (!nameRes.ok) {
          return jsonResponse({ ok: false, error: "INVALID_DISPLAY_NAME" }, 400, corsHeaders);
        }
        const titleRes = validateTextField(body.title_id, {
          defaultValue: "TITLE_NOVICE_ARCHIVIST",
          minLen: 1,
          maxLen: 64,
        });
        if (!titleRes.ok) {
          return jsonResponse({ ok: false, error: "INVALID_TITLE_ID" }, 400, corsHeaders);
        }
        const showcaseJson = validateJsonBlobField(body.showcase, {
          maxBytes: MAX_BLOB_BYTES,
          defaultIfUndefined: true,
          allowArray: false,
        });
        if (showcaseJson === null) {
          return jsonResponse({ ok: false, error: "INVALID_OR_OVERSIZED_SHOWCASE" }, 400, corsHeaders);
        }
        if (
          body.claim_recovery_code !== undefined &&
          (typeof body.claim_recovery_code !== "string" || CONTROL_CHAR_RE.test(body.claim_recovery_code))
        ) {
          return jsonResponse({ ok: false, error: "INVALID_RECOVERY_CODE" }, 400, corsHeaders);
        }
        if (
          body.recovery_code !== undefined &&
          (typeof body.recovery_code !== "string" || CONTROL_CHAR_RE.test(body.recovery_code))
        ) {
          return jsonResponse({ ok: false, error: "INVALID_RECOVERY_CODE" }, 400, corsHeaders);
        }

        const playerId = pidRes.value;
        const displayName = nameRes.value;
        const titleId = titleRes.value;
        const headerToken = extractDeviceToken(request);
        const claimRecoveryCode =
          typeof body.claim_recovery_code === "string" ? body.claim_recovery_code.trim() : null;

        if (claimRecoveryCode !== null) {
          if (claimRecoveryCode.length === 0) {
            return jsonResponse({ ok: false, error: "INVALID_RECOVERY_CODE" }, 403, corsHeaders);
          }
          const claimHash = await sha256Hex(claimRecoveryCode);
          const recoveredRow = await env.DB.prepare(
            `SELECT player_id, display_name, title_id, showcase_json, is_banned
             FROM players WHERE recovery_code_hash = ?1`
          )
            .bind(claimHash)
            .first<{
              player_id: string;
              display_name: string;
              title_id: string;
              showcase_json: string;
              is_banned: number;
            }>();
          if (!recoveredRow) {
            return jsonResponse({ ok: false, error: "INVALID_RECOVERY_CODE" }, 403, corsHeaders);
          }
          if (recoveredRow.is_banned === 1) {
            return jsonResponse({ ok: false, error: "PLAYER_SUSPENDED" }, 403, corsHeaders);
          }
          const rotatedToken = randomTokenHex(32);
          const rotatedHash = await sha256Hex(rotatedToken);
          await env.DB.prepare(
            `UPDATE players
             SET device_token_hash = ?1, last_seen_at = strftime('%Y-%m-%dT%H:%M:%SZ', 'now')
             WHERE player_id = ?2`
          )
            .bind(rotatedHash, recoveredRow.player_id)
            .run();

          return jsonResponse(
            {
              ok: true,
              created: false,
              recovered: true,
              player_id: recoveredRow.player_id,
              display_name: recoveredRow.display_name,
              title_id: recoveredRow.title_id,
              device_token: rotatedToken,
            },
            200,
            corsHeaders
          );
        }

        const existingPlayer = await env.DB.prepare(
          "SELECT player_id, device_token_hash, recovery_code_hash FROM players WHERE player_id = ?1"
        )
          .bind(playerId)
          .first<{
            player_id: string;
            device_token_hash: string;
            recovery_code_hash: string | null;
          }>();

        if (!existingPlayer) {
          const issuedToken = headerToken && headerToken.length >= 32 ? headerToken : randomTokenHex(32);
          const issuedRecoveryCode =
            typeof body.recovery_code === "string" && body.recovery_code.length >= 12
              ? body.recovery_code
              : `REC-${randomTokenHex(8).toUpperCase()}`;

          const tokenHash = await sha256Hex(issuedToken);
          const recoveryHash = await sha256Hex(issuedRecoveryCode);

          await env.DB.prepare(
            `INSERT INTO players
               (player_id, display_name, title_id, device_token_hash, recovery_code_hash, showcase_json)
             VALUES (?1, ?2, ?3, ?4, ?5, ?6)`
          )
            .bind(playerId, displayName, titleId, tokenHash, recoveryHash, showcaseJson)
            .run();

          return jsonResponse(
            {
              ok: true,
              created: true,
              player_id: playerId,
              display_name: displayName,
              device_token: headerToken ? undefined : issuedToken,
              recovery_code: typeof body.recovery_code === "string" ? undefined : issuedRecoveryCode,
            },
            201,
            corsHeaders
          );
        }

        const auth = await verifyPlayerOwnership(env, playerId, headerToken);
        if (!auth.ok) {
          return jsonResponse({ ok: false, error: auth.error }, auth.status, corsHeaders);
        }

        await env.DB.prepare(
          `UPDATE players
           SET display_name = ?1, title_id = ?2, showcase_json = ?3,
               last_seen_at = strftime('%Y-%m-%dT%H:%M:%SZ', 'now')
           WHERE player_id = ?4`
        )
          .bind(displayName, titleId, showcaseJson, playerId)
          .run();

        return jsonResponse({ ok: true, created: false, player_id: playerId }, 200, corsHeaders);
      }

      // 3. POST /api/v1/runs/submit
      if (request.method === "POST" && path === "/api/v1/runs/submit") {
        if (!checkRateLimit(`run:${clientIp}`, 12, 60_000)) {
          return jsonResponse({ ok: false, error: "RATE_LIMITED" }, 429, corsHeaders);
        }
        const parsed = await readBoundedJson(request);
        if (!parsed.ok) {
          return jsonResponse({ ok: false, error: parsed.error }, parsed.status, corsHeaders);
        }

        const b = parsed.data;
        const pidRes = resolvePlayerId(b.player_id, request.headers.get("X-Player-Id"));
        if (!pidRes.ok) {
          return jsonResponse({ ok: false, error: pidRes.error }, pidRes.status, corsHeaders);
        }
        const playerId = pidRes.playerId;
        const auth = await verifyPlayerOwnership(env, playerId, extractDeviceToken(request));
        if (!auth.ok) {
          return jsonResponse({ ok: false, error: auth.error }, auth.status, corsHeaders);
        }

        const catRes = validateEnumField(b.category, VALID_CATEGORIES, { normalize: normalizeCategory });
        const outRes = validateEnumField(b.outcome, VALID_OUTCOMES, { normalize: (s) => s.toUpperCase() });
        if (!catRes.ok || !outRes.ok) {
          return jsonResponse({ ok: false, error: "INVALID_CATEGORY_OR_OUTCOME" }, 400, corsHeaders);
        }
        const category = catRes.value;
        const outcome = outRes.value;

        const seedRes = validateTextField(b.seed_string, { minLen: 8, maxLen: 64 });
        if (!seedRes.ok) {
          return jsonResponse({ ok: false, error: "INVALID_SEED_STRING" }, 400, corsHeaders);
        }
        const seedString = seedRes.value;

        const rulesetRes = validateTextField(b.ruleset_version, {
          defaultValue: env.RULESET_VERSION ?? "v1.0.0",
          minLen: 1,
          maxLen: 24,
        });
        if (!rulesetRes.ok) {
          return jsonResponse({ ok: false, error: "INVALID_RULESET_VERSION" }, 400, corsHeaders);
        }
        const rulesetVersion = rulesetRes.value;

        if (typeof b.turn_log_checksum !== "string") {
          return jsonResponse({ ok: false, error: "INVALID_TURN_LOG_CHECKSUM" }, 400, corsHeaders);
        }
        const turnLogChecksum = b.turn_log_checksum.toLowerCase();

        const showcaseJson = validateJsonBlobField(b.showcase, {
          maxBytes: MAX_BLOB_BYTES,
          defaultIfUndefined: true,
          allowArray: false,
        });
        const turnDigestJson =
          b.turn_digest === undefined
            ? "{}"
            : validateJsonBlobField(
                Array.isArray(b.turn_digest) ? { checkpoints: b.turn_digest } : b.turn_digest,
                { maxBytes: 2048, defaultIfUndefined: false, allowArray: false }
              );

        const scoreRes = validateIntField(b.score, { min: 0, max: Number.MAX_SAFE_INTEGER });
        const floorsRes = validateIntField(b.floors_cleared, { min: 0, max: 999 });
        const turnsRes = validateIntField(b.total_turns, { min: 1, max: Number.MAX_SAFE_INTEGER });
        const dmgRes = validateIntField(b.damage_taken, { defaultValue: 0, min: 0, max: 1_000_000_000 });
        const envRes = validateIntField(b.environmental_kills, {
          defaultValue: 0,
          min: 0,
          max: Number.MAX_SAFE_INTEGER,
        });

        if (
          !scoreRes.ok ||
          !floorsRes.ok ||
          !turnsRes.ok ||
          !dmgRes.ok ||
          !envRes.ok ||
          showcaseJson === null ||
          turnDigestJson === null
        ) {
          return jsonResponse({ ok: false, error: "INVALID_RUN_METRICS_OR_SHOWCASE" }, 400, corsHeaders);
        }
        const score = scoreRes.value;
        const floorsCleared = floorsRes.value;
        const totalTurns = turnsRes.value;
        const damageTaken = dmgRes.value;
        const envKills = envRes.value;

        let seedDate: string | null = null;
        let minTurns = 3;
        let maxTurns = 50_000;
        let targetFloors = 1;

        if (category === "DAILY_SEED") {
          const dateRes = validateTextField(b.seed_date, {
            defaultValue: utcDateToday(),
            minLen: 10,
            maxLen: 10,
            pattern: DATE_ISO_RE,
          });
          if (!dateRes.ok) {
            return jsonResponse({ ok: false, error: "DAILY_SEED_MISMATCH" }, 400, corsHeaders);
          }
          seedDate = dateRes.value;
          const dailyRow = await env.DB.prepare(
            `SELECT seed_string, min_possible_turns, max_turn_budget, target_floors
             FROM daily_seeds WHERE seed_date = ?1`
          )
            .bind(seedDate)
            .first<{
              seed_string: string;
              min_possible_turns: number;
              max_turn_budget: number;
              target_floors: number;
            }>();

          if (!dailyRow || dailyRow.seed_string !== seedString) {
            return jsonResponse({ ok: false, error: "DAILY_SEED_MISMATCH" }, 400, corsHeaders);
          }
          minTurns = dailyRow.min_possible_turns;
          maxTurns = Math.min(50_000, dailyRow.max_turn_budget);
          targetFloors = dailyRow.target_floors;
        }

        const antiCheat = await verifyDeterministicRunEnvelope({
          playerId,
          seedString,
          rulesetVersion,
          floorsCleared,
          totalTurns,
          score,
          environmentalKills: envKills,
          damageTaken,
          outcome,
          turnLogChecksum,
          turnDigestRaw: turnDigestJson,
          minTurns,
          maxTurns,
          targetFloors,
        });

        if (!antiCheat.valid) {
          return jsonResponse(
            { ok: false, error: "ANTICHEAT_REJECTED", reason: antiCheat.reason },
            422,
            corsHeaders
          );
        }

        const runId = `run_${randomTokenHex(12)}`;
        try {
          await env.DB.prepare(
            `INSERT INTO leaderboard_runs
               (run_id, player_id, category, seed_date, seed_string, ruleset_version,
                score, floors_cleared, total_turns, damage_taken, environmental_kills,
                outcome, turn_log_checksum, turn_digest_json, showcase_json, verification_status)
             VALUES (?1, ?2, ?3, ?4, ?5, ?6, ?7, ?8, ?9, ?10, ?11, ?12, ?13, ?14, ?15, ?16)`
          )
            .bind(
              runId,
              playerId,
              category,
              seedDate,
              seedString,
              rulesetVersion,
              score,
              floorsCleared,
              totalTurns,
              damageTaken,
              envKills,
              outcome,
              turnLogChecksum,
              turnDigestJson,
              showcaseJson,
              antiCheat.status
            )
            .run();
        } catch (err) {
          const msg = err instanceof Error ? err.message : "";
          if (msg.includes("UNIQUE")) {
            return jsonResponse({ ok: false, error: "DAILY_RUN_ALREADY_SUBMITTED" }, 409, corsHeaders);
          }
          throw err;
        }

        return jsonResponse(
          {
            ok: true,
            run_id: runId,
            verification_status: antiCheat.status,
            seed_date: seedDate,
          },
          201,
          corsHeaders
        );
      }

      // 4. GET /api/v1/leaderboard
      if (request.method === "GET" && path === "/api/v1/leaderboard") {
        if (!checkRateLimit(`read:${clientIp}`, 60, 60_000)) {
          return jsonResponse({ ok: false, error: "RATE_LIMITED" }, 429, corsHeaders);
        }
        const category = normalizeCategory(url.searchParams.get("category") ?? "DAILY_SEED");
        if (!VALID_CATEGORIES.has(category)) {
          return jsonResponse({ ok: false, error: "INVALID_CATEGORY" }, 400, corsHeaders);
        }
        const rawLimit = url.searchParams.get("limit");
        let limit = 50;
        if (rawLimit !== null) {
          const trimmedLimit = rawLimit.trim();
          const parsedLimit = Number(trimmedLimit);
          if (
            trimmedLimit.length === 0 ||
            !Number.isFinite(parsedLimit) ||
            !Number.isInteger(parsedLimit) ||
            parsedLimit < 1
          ) {
            return jsonResponse({ ok: false, error: "INVALID_QUERY_PARAMS" }, 400, corsHeaders);
          }
          limit = Math.min(100, parsedLimit);
        }
        const rawSeedDate = url.searchParams.get("seed_date");
        let seedDate = utcDateToday();
        if (rawSeedDate !== null && category === "DAILY_SEED") {
          const dateRes = validateTextField(rawSeedDate, {
            minLen: 10,
            maxLen: 10,
            pattern: DATE_ISO_RE,
          });
          if (!dateRes.ok) {
            return jsonResponse({ ok: false, error: "INVALID_QUERY_PARAMS" }, 400, corsHeaders);
          }
          seedDate = dateRes.value;
        }

        let queryResult: D1Result<Record<string, unknown>>;
        if (category === "DAILY_SEED") {
          queryResult = await env.DB.prepare(
            `SELECT r.run_id, r.player_id, p.display_name, p.title_id,
                    h.share_code,
                    r.score, r.floors_cleared, r.total_turns, r.environmental_kills,
                    r.outcome, r.showcase_json, r.submitted_at
             FROM leaderboard_runs r
             JOIN players p ON p.player_id = r.player_id
             LEFT JOIN hideout_snapshots h ON h.player_id = r.player_id
             WHERE r.category = 'DAILY_SEED'
               AND r.seed_date = ?1
               AND r.verification_status = 'VERIFIED'
               AND p.is_banned = 0
             ORDER BY r.score DESC, r.total_turns ASC, r.submitted_at ASC
             LIMIT ?2`
          )
            .bind(seedDate, limit)
            .all();
        } else {
          queryResult = await env.DB.prepare(
            `SELECT r.run_id, r.player_id, p.display_name, p.title_id,
                    h.share_code,
                    r.score, r.floors_cleared, r.total_turns, r.environmental_kills,
                    r.outcome, r.showcase_json, r.submitted_at
             FROM leaderboard_runs r
             JOIN players p ON p.player_id = r.player_id
             LEFT JOIN hideout_snapshots h ON h.player_id = r.player_id
             WHERE r.category = ?1
               AND r.verification_status = 'VERIFIED'
               AND p.is_banned = 0
             ORDER BY r.floors_cleared DESC, r.score DESC, r.total_turns ASC
             LIMIT ?2`
          )
            .bind(category, limit)
            .all();
        }

        const entries = queryResult.results.map((row, idx) => ({
          rank: idx + 1,
          hall_of_fame_statue_slot: idx < 3 ? idx + 1 : null,
          run_id: row.run_id,
          player_id: row.player_id,
          display_name: row.display_name,
          title_id: row.title_id,
          share_code: typeof row.share_code === "string" ? row.share_code : null,
          score: row.score,
          floors_cleared: row.floors_cleared,
          total_turns: row.total_turns,
          environmental_kills: row.environmental_kills,
          outcome: row.outcome,
          showcase: safeParseJson<Record<string, unknown>>(row.showcase_json, {}),
          submitted_at: row.submitted_at,
        }));

        return jsonResponse(
          {
            ok: true,
            category,
            seed_date: category === "DAILY_SEED" ? seedDate : null,
            entries,
          },
          200,
          corsHeaders,
          { "Cache-Control": "public, max-age=60" }
        );
      }

      // 5. PUT /api/v1/hideout
      if (request.method === "PUT" && path === "/api/v1/hideout") {
        if (!checkRateLimit(`hideout:${clientIp}`, 10, 60_000)) {
          return jsonResponse({ ok: false, error: "RATE_LIMITED" }, 429, corsHeaders);
        }
        const parsed = await readBoundedJson(request);
        if (!parsed.ok) {
          return jsonResponse({ ok: false, error: parsed.error }, parsed.status, corsHeaders);
        }

        const b = parsed.data;
        const pidRes = resolvePlayerId(b.player_id, request.headers.get("X-Player-Id"));
        if (!pidRes.ok) {
          return jsonResponse({ ok: false, error: pidRes.error }, pidRes.status, corsHeaders);
        }
        const playerId = pidRes.playerId;
        const auth = await verifyPlayerOwnership(env, playerId, extractDeviceToken(request));
        if (!auth.ok) {
          return jsonResponse({ ok: false, error: auth.error }, auth.status, corsHeaders);
        }

        const nameRes = validateTextField(b.hideout_name, {
          defaultValue: "Quiet Corner Archive",
          minLen: 1,
          maxLen: 48,
        });
        const themeRes = validateTextField(b.theme_id, {
          defaultValue: "COZY_GUILD_OAK",
          minLen: 1,
          maxLen: 64,
        });
        const widthRes = validateIntField(b.grid_width, { defaultValue: 12, min: 8, max: 24 });
        const heightRes = validateIntField(b.grid_height, { defaultValue: 12, min: 8, max: 24 });
        const layoutJson = validateJsonBlobField(b.layout, {
          maxBytes: MAX_BLOB_BYTES,
          defaultIfUndefined: true,
          allowArray: false,
        });
        const ownerShowcaseJson = validateJsonBlobField(b.owner_showcase, {
          maxBytes: MAX_BLOB_BYTES,
          defaultIfUndefined: true,
          allowArray: false,
        });

        if (
          !nameRes.ok ||
          !themeRes.ok ||
          !widthRes.ok ||
          !heightRes.ok ||
          layoutJson === null ||
          ownerShowcaseJson === null
        ) {
          return jsonResponse({ ok: false, error: "INVALID_OR_OVERSIZED_HIDEOUT_SNAPSHOT" }, 400, corsHeaders);
        }
        const hideoutName = nameRes.value;
        const themeId = themeRes.value;
        const gridWidth = widthRes.value;
        const gridHeight = heightRes.value;

        const existingHideout = await env.DB.prepare(
          "SELECT share_code FROM hideout_snapshots WHERE player_id = ?1"
        )
          .bind(playerId)
          .first<{ share_code: string }>();

        const shareCode =
          existingHideout?.share_code ?? deriveShareCodeFromHex(await sha256Hex(`hideout:${playerId}`));

        await env.DB.prepare(
          `INSERT INTO hideout_snapshots
             (share_code, player_id, hideout_name, theme_id, grid_width, grid_height,
              layout_json, owner_showcase_json, schema_version, updated_at)
           VALUES (?1, ?2, ?3, ?4, ?5, ?6, ?7, ?8, 1, strftime('%Y-%m-%dT%H:%M:%SZ', 'now'))
           ON CONFLICT(player_id) DO UPDATE SET
             hideout_name = excluded.hideout_name,
             theme_id = excluded.theme_id,
             grid_width = excluded.grid_width,
             grid_height = excluded.grid_height,
             layout_json = excluded.layout_json,
             owner_showcase_json = excluded.owner_showcase_json,
             updated_at = excluded.updated_at`
        )
          .bind(shareCode, playerId, hideoutName, themeId, gridWidth, gridHeight, layoutJson, ownerShowcaseJson)
          .run();

        return jsonResponse({ ok: true, share_code: shareCode, player_id: playerId }, 200, corsHeaders);
      }

      // 6. GET /api/v1/hideout/:share_code
      const hideoutGetMatch = path.match(/^\/api\/v1\/hideout\/([A-Za-z0-9-]+)$/);
      if (request.method === "GET" && hideoutGetMatch) {
        if (!checkRateLimit(`read:${clientIp}`, 60, 60_000)) {
          return jsonResponse({ ok: false, error: "RATE_LIMITED" }, 429, corsHeaders);
        }
        const shareCode = hideoutGetMatch[1].toUpperCase();
        if (!SHARE_CODE_RE.test(shareCode)) {
          return jsonResponse({ ok: false, error: "INVALID_SHARE_CODE" }, 400, corsHeaders);
        }

        const row = await env.DB.prepare(
          `SELECT h.share_code, h.player_id, p.display_name, p.title_id,
                  h.hideout_name, h.theme_id, h.grid_width, h.grid_height,
                  h.layout_json, h.owner_showcase_json, h.commendations_count,
                  h.schema_version, h.updated_at
           FROM hideout_snapshots h
           JOIN players p ON p.player_id = h.player_id
           WHERE h.share_code = ?1 AND p.is_banned = 0`
        )
          .bind(shareCode)
          .first<Record<string, unknown>>();

        if (!row) {
          return jsonResponse({ ok: false, error: "HIDEOUT_NOT_FOUND" }, 404, corsHeaders);
        }

        return jsonResponse(
          {
            ok: true,
            share_code: row.share_code,
            player_id: row.player_id,
            display_name: row.display_name,
            title_id: row.title_id,
            hideout_name: row.hideout_name,
            theme_id: row.theme_id,
            grid_width: row.grid_width,
            grid_height: row.grid_height,
            layout: safeParseJson<Record<string, unknown>>(row.layout_json, {}),
            owner_showcase: safeParseJson<Record<string, unknown>>(row.owner_showcase_json, {}),
            commendations_count: row.commendations_count,
            schema_version: row.schema_version,
            updated_at: row.updated_at,
          },
          200,
          corsHeaders,
          { "Cache-Control": "public, max-age=60" }
        );
      }

      // 7. POST /api/v1/hideout/:share_code/commend
      const hideoutCommendMatch = path.match(/^\/api\/v1\/hideout\/([A-Za-z0-9-]+)\/commend$/);
      if (request.method === "POST" && hideoutCommendMatch) {
        if (!checkRateLimit(`commend:${clientIp}`, 20, 60_000)) {
          return jsonResponse({ ok: false, error: "RATE_LIMITED" }, 429, corsHeaders);
        }
        const shareCode = hideoutCommendMatch[1].toUpperCase();
        if (!SHARE_CODE_RE.test(shareCode)) {
          return jsonResponse({ ok: false, error: "INVALID_SHARE_CODE" }, 400, corsHeaders);
        }

        const parsed = await readBoundedJson(request);
        if (!parsed.ok) {
          return jsonResponse({ ok: false, error: parsed.error }, parsed.status, corsHeaders);
        }

        const voterRes = resolvePlayerId(parsed.data.voter_player_id, request.headers.get("X-Player-Id"));
        if (!voterRes.ok) {
          return jsonResponse({ ok: false, error: voterRes.error }, voterRes.status, corsHeaders);
        }
        const voterPlayerId = voterRes.playerId;

        const emoteRes = validateEnumField(parsed.data.emote_tag, VALID_EMOTES, {
          normalize: (s) => s.toUpperCase(),
        });
        if (!emoteRes.ok) {
          return jsonResponse({ ok: false, error: "INVALID_EMOTE_TAG" }, 400, corsHeaders);
        }
        const emoteTag = emoteRes.value;

        const auth = await verifyPlayerOwnership(env, voterPlayerId, extractDeviceToken(request));
        if (!auth.ok) {
          return jsonResponse({ ok: false, error: auth.error }, auth.status, corsHeaders);
        }

        const hideoutOwner = await env.DB.prepare(
          "SELECT player_id, commendations_count FROM hideout_snapshots WHERE share_code = ?1"
        )
          .bind(shareCode)
          .first<{ player_id: string; commendations_count: number }>();

        if (!hideoutOwner) {
          return jsonResponse({ ok: false, error: "HIDEOUT_NOT_FOUND" }, 404, corsHeaders);
        }
        if (hideoutOwner.player_id === voterPlayerId) {
          return jsonResponse({ ok: false, error: "CANNOT_COMMEND_OWN_HIDEOUT" }, 400, corsHeaders);
        }

        const commendedDate = utcDateToday();
        const insertRes = await env.DB.prepare(
          `INSERT OR IGNORE INTO hideout_commendations (share_code, voter_player_id, emote_tag, commended_utc_date)
           VALUES (?1, ?2, ?3, ?4)`
        )
          .bind(shareCode, voterPlayerId, emoteTag, commendedDate)
          .run();

        const newlyAdded = (insertRes.meta.changes ?? 0) > 0;
        if (newlyAdded) {
          await env.DB.prepare(
            `UPDATE hideout_snapshots
             SET commendations_count = commendations_count + 1
             WHERE share_code = ?1`
          )
            .bind(shareCode)
            .run();
        }

        return jsonResponse(
          {
            ok: true,
            share_code: shareCode,
            newly_commended: newlyAdded,
            commendations_count: hideoutOwner.commendations_count + (newlyAdded ? 1 : 0),
            commended_utc_date: commendedDate,
            emote_tag: emoteTag,
          },
          200,
          corsHeaders
        );
      }

      return jsonResponse({ ok: false, error: "ENDPOINT_NOT_FOUND" }, 404, corsHeaders);
    } catch (err) {
      const constraintErr = classifySqliteConstraintError(err);
      if (constraintErr !== null) {
        return jsonResponse({ ok: false, error: constraintErr.error }, constraintErr.status, corsHeaders);
      }
      const detail = err instanceof Error ? err.message : "UNKNOWN_INTERNAL_ERROR";
      return jsonResponse({ ok: false, error: "INTERNAL_SERVER_ERROR", detail }, 500, corsHeaders);
    }
  },
};

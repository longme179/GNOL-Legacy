-- =============================================================================
-- GNOL Legacy — Cloudflare D1 (Serverless SQLite) Async Backend Schema
-- Engine Compatibility: Cloudflare D1 & Standard SQLite 3.35+ (:memory: tested)
-- Cost Profile: 0 VND (Optimized for D1 Free Tier: 5M reads/day, 100k writes/day)
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 1. PLAYERS (Frictionless Anonymous Device Auth + Paper-Doll Showcase)
-- Row-ownership is enforced at the Cloudflare Worker layer by comparing
-- SHA-256(X-Device-Token) against device_token_hash (zero-email RLS equivalent).
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS players (
    player_id TEXT PRIMARY KEY
        CHECK (length(player_id) BETWEEN 8 AND 64),
    display_name TEXT NOT NULL
        CHECK (length(display_name) BETWEEN 2 AND 24),
    title_id TEXT NOT NULL DEFAULT 'TITLE_NOVICE_ARCHIVIST'
        CHECK (length(title_id) BETWEEN 1 AND 64),
    device_token_hash TEXT NOT NULL
        CHECK (length(device_token_hash) = 64),
    recovery_code_hash TEXT
        CHECK (recovery_code_hash IS NULL OR length(recovery_code_hash) = 64),
    showcase_json TEXT NOT NULL DEFAULT '{}'
        CHECK (length(showcase_json) <= 4096),
    is_banned INTEGER NOT NULL DEFAULT 0
        CHECK (is_banned IN (0, 1)),
    created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%SZ', 'now')),
    last_seen_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%SZ', 'now'))
);

CREATE INDEX IF NOT EXISTS idx_players_recovery_hash
    ON players (recovery_code_hash)
    WHERE recovery_code_hash IS NOT NULL;

-- -----------------------------------------------------------------------------
-- 2. DAILY SEEDS (Deterministic Cross-Platform Daily Expedition Parameters)
-- Identical seed_string produces identical procedural maps & enemy intents
-- across HTML5 Single-Threaded, Windows x86_64, and Linux x86_64 via DeterministicRNG.
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS daily_seeds (
    seed_date TEXT PRIMARY KEY
        CHECK (length(seed_date) = 10),
    seed_string TEXT NOT NULL UNIQUE
        CHECK (length(seed_string) BETWEEN 8 AND 64),
    ruleset_version TEXT NOT NULL DEFAULT 'v1.0.0'
        CHECK (length(ruleset_version) BETWEEN 1 AND 24),
    modifier_tags_json TEXT NOT NULL DEFAULT '[]'
        CHECK (length(modifier_tags_json) <= 512),
    target_floors INTEGER NOT NULL DEFAULT 5
        CHECK (target_floors BETWEEN 1 AND 50),
    min_possible_turns INTEGER NOT NULL DEFAULT 15
        CHECK (min_possible_turns >= 1),
    max_turn_budget INTEGER NOT NULL DEFAULT 1000
        CHECK (max_turn_budget >= min_possible_turns),
    created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%SZ', 'now'))
);

-- -----------------------------------------------------------------------------
-- 3. LEADERBOARD RUNS (Daily Seeded Runs & Endless Archive Rift Rankings)
-- Stores frozen Paper-Doll + Dye showcase_json so Leaderboard rows and
-- Hall of Fame Top-3 Guild Statues display the exact outfit worn on that run.
-- Note: UNIQUE (player_id, category, seed_date) enforces single-attempt integrity
-- for DAILY_SEED (where seed_date IS NOT NULL) while permitting multiple runs
-- in ENDLESS_RIFT (where seed_date IS NULL, as NULLs are distinct in SQLite).
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS leaderboard_runs (
    run_id TEXT PRIMARY KEY
        CHECK (length(run_id) BETWEEN 8 AND 64),
    player_id TEXT NOT NULL
        REFERENCES players(player_id) ON DELETE CASCADE,
    category TEXT NOT NULL
        CHECK (category IN ('DAILY_SEED', 'ENDLESS_RIFT', 'RELIC_MASTERY')),
    seed_date TEXT
        REFERENCES daily_seeds(seed_date) ON DELETE SET NULL,
    seed_string TEXT NOT NULL
        CHECK (length(seed_string) BETWEEN 8 AND 64),
    ruleset_version TEXT NOT NULL DEFAULT 'v1.0.0'
        CHECK (length(ruleset_version) BETWEEN 1 AND 24),
    score INTEGER NOT NULL
        CHECK (score >= 0 AND score <= 100000000),
    floors_cleared INTEGER NOT NULL
        CHECK (floors_cleared >= 0 AND floors_cleared <= 999),
    total_turns INTEGER NOT NULL
        CHECK (total_turns >= 1 AND total_turns <= 50000),
    damage_taken INTEGER NOT NULL DEFAULT 0
        CHECK (damage_taken >= 0),
    environmental_kills INTEGER NOT NULL DEFAULT 0
        CHECK (environmental_kills >= 0),
    outcome TEXT NOT NULL
        CHECK (outcome IN ('VICTORY', 'DEFEATED', 'RETIRED')),
    turn_log_checksum TEXT NOT NULL
        CHECK (length(turn_log_checksum) = 64),
    turn_digest_json TEXT NOT NULL DEFAULT '[]'
        CHECK (length(turn_digest_json) <= 2048),
    showcase_json TEXT NOT NULL
        CHECK (length(showcase_json) <= 4096),
    verification_status TEXT NOT NULL DEFAULT 'VERIFIED'
        CHECK (verification_status IN ('VERIFIED', 'FLAGGED', 'REJECTED')),
    submitted_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%SZ', 'now')),
    UNIQUE (player_id, category, seed_date),
    CHECK (category != 'DAILY_SEED' OR seed_date IS NOT NULL)
);

-- Covering sort index for Daily Seeded Leaderboard & Hall of Fame Top-3 query
CREATE INDEX IF NOT EXISTS idx_leaderboard_daily_rank
    ON leaderboard_runs (
        category,
        seed_date,
        verification_status,
        score DESC,
        total_turns ASC,
        submitted_at ASC
    );

-- Covering sort index for Endless Archive Rift & Relic Mastery boards
CREATE INDEX IF NOT EXISTS idx_leaderboard_endless_rank
    ON leaderboard_runs (
        category,
        verification_status,
        floors_cleared DESC,
        score DESC,
        total_turns ASC
    );

-- Player personal run history lookup
CREATE INDEX IF NOT EXISTS idx_leaderboard_player_history
    ON leaderboard_runs (player_id, submitted_at DESC);

-- -----------------------------------------------------------------------------
-- 4. HIDEOUT SNAPSHOTS (Async Cozy Personal Corner Sharing, < 4 KB JSON)
-- 1 active published Hideout snapshot per player, addressable by short share_code.
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS hideout_snapshots (
    share_code TEXT PRIMARY KEY
        CHECK (length(share_code) BETWEEN 6 AND 16),
    player_id TEXT NOT NULL UNIQUE
        REFERENCES players(player_id) ON DELETE CASCADE,
    hideout_name TEXT NOT NULL DEFAULT 'Quiet Corner Archive'
        CHECK (length(hideout_name) BETWEEN 1 AND 48),
    theme_id TEXT NOT NULL DEFAULT 'COZY_GUILD_OAK'
        CHECK (length(theme_id) BETWEEN 1 AND 64),
    grid_width INTEGER NOT NULL DEFAULT 12
        CHECK (grid_width BETWEEN 8 AND 24),
    grid_height INTEGER NOT NULL DEFAULT 12
        CHECK (grid_height BETWEEN 8 AND 24),
    layout_json TEXT NOT NULL
        CHECK (length(layout_json) <= 4096),
    owner_showcase_json TEXT NOT NULL
        CHECK (length(owner_showcase_json) <= 4096),
    commendations_count INTEGER NOT NULL DEFAULT 0
        CHECK (commendations_count >= 0),
    schema_version INTEGER NOT NULL DEFAULT 1
        CHECK (schema_version >= 1),
    updated_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%SZ', 'now'))
);

CREATE INDEX IF NOT EXISTS idx_hideout_popular
    ON hideout_snapshots (commendations_count DESC, updated_at DESC);

-- -----------------------------------------------------------------------------
-- 5. HIDEOUT COMMENDATIONS (One Cozy Salute per Visitor per Hideout per UTC Day)
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS hideout_commendations (
    share_code TEXT NOT NULL
        REFERENCES hideout_snapshots(share_code) ON DELETE CASCADE,
    voter_player_id TEXT NOT NULL
        REFERENCES players(player_id) ON DELETE CASCADE,
    emote_tag TEXT NOT NULL DEFAULT 'COZY_TEA'
        CHECK (emote_tag IN ('COZY_TEA', 'MASTER_TACTICIAN', 'FASHION_ICON', 'RELIC_CURATOR')),
    commended_utc_date TEXT NOT NULL DEFAULT (strftime('%Y-%m-%d', 'now'))
        CHECK (length(commended_utc_date) = 10),
    created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%SZ', 'now')),
    PRIMARY KEY (share_code, voter_player_id, commended_utc_date)
);

CREATE INDEX IF NOT EXISTS idx_hideout_commendations_voter
    ON hideout_commendations (voter_player_id, created_at DESC);

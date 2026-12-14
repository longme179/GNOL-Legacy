# GNOL Legacy — Cozy Fantasy Adventurer's Guild & Relic Archive

> **100% Offline-First HD-2D Tactical Grid Roguelite & Cozy Hideout Sandbox**  
> Built on **Godot 4.3+ (`gl_compatibility`, verified on Godot `4.7.2`)** • **100% Keyboard-Only (Zero-Mouse UX)** • **Desktop `x86_64` (Windows / Linux / macOS) + Single-Threaded HTML5**

---

## 1. Overview

**GNOL Legacy** combines deterministic spatial-grid tactical puzzle combat (*Into the Breach*, *Shiren the Wanderer*) with warm HD-2D Paper-Doll fashion, relic collecting, and personal hideout decorating (*Octopath Traveler* HD-2D aesthetic, *Elin*).

- **Offline-First & Complete Out of the Box**: Every core system — Main Menu entry flow, procedural Overworld & Endless Archive Rifts, 40 tiered items & 26 tactical affixes, 12 biome enemies, 20 mastery/story quests, 16 archive relics, 12 codex lore entries, Archive Resonance Prestige (`Heat 0..10`), Personal Hideout building, and Offline Photo Mode (`F12`) — runs 100% locally with zero internet connection or external servers required.
- **Tactical IQ Over Stat Bloat**: Every enemy telegraphs its exact next-turn intent on the XZ grid. Victory comes from displacement (`Push`, `Pull`, `Swap`, `Wall Slam`, `Pillar Collapse`), 8x8 elemental surface reactions, and deterministic positioning (`0..3` base item damage, `2..10` enemy HP, zero `%` crit/dodge bloat).
- **Office-Desk Keyboard-Only UX**: Playable seamlessly with `STANDARD_WASD` or `VIM_HJKL` (`F3` toggle), instant `< 1 frame` mute (`M`), pause (`Esc`), and atomic per-turn auto-saving (`user://saves/autosave.json` + `user://saves/profile_meta.json`).

---

## 2. Download & Play (GitHub Releases — `x86_64`)

Prebuilt desktop archives are published to **GitHub Releases** on version tags (`v*`) via [`.github/workflows/export_and_deploy.yml`](.github/workflows/export_and_deploy.yml):

| Platform | Release Archive | How to Run |
| :--- | :--- | :--- |
| **Windows (`x86_64`)** | `gnol-legacy-windows-x86_64.zip` | Extract the `.zip` and double-click `gnol_legacy.exe`. |
| **Linux (`x86_64`)** | `gnol-legacy-linux-x86_64.zip` | Extract, run `chmod +x gnol_legacy.x86_64`, then `./gnol_legacy.x86_64`. |
| **macOS (`x86_64`)** | `gnol-legacy-macos-x86_64.zip` | Extract and open the `.app` bundle (signed/notarized locally if Gatekeeper prompts). |
| **Web HTML5 (Single-Threaded)** | `gnol-legacy-web-html5.zip` | Serve over local HTTP (e.g. `python3 -m http.server`) — no COOP/COEP headers required. |

**Local User Data Paths (`user://`)**:
- **Saves**: `user://saves/autosave.json` & `user://saves/profile_meta.json` (plus `FS.syncfs()` persistence on Web).
- **Offline Photo Mode Captures**: `user://photos/gnol_photo_*.png` (saved via `F12` Photo Mode).

---

## 3. Complete Keyboard-Only Controls (Zero Mouse Required)

Switch anytime between **`STANDARD_WASD`** and **`VIM_HJKL`** with **`F3`**:

| Action | `STANDARD_WASD` | `VIM_HJKL` | Notes |
| :--- | :--- | :--- | :--- |
| **Move N / W / S / E** | `W / A / S / D` or Arrows | `K / H / J / L` or Arrows | 1 XZ grid cell per turn |
| **Confirm / Select** | `Enter` / `Space` | `Enter` / `Space` | Activate focused menu/modal button |
| **Wait Turn** | `Space` / `.` | `Space` / `.` | Pass turn & trigger atomic auto-save |
| **Tactical Skills 1–6** | `1..6` (or `J / K / L` for 1–3) | `1..6` | Push, Pull, Swap, Elemental & Utility |
| **Cycle Target / Intent** | `Tab` | `Tab` | Inspect enemy intent without hovering |
| **Inventory / Codex / Runesmith** | `I` / `C` / `G` | `I` / `C` / `G` | `F` filter, `R` socket, `X`/`Backspace` drop |
| **Wardrobe / Hideout Build** | `U` / `B` | `U` / `B` | `R` rotate, `X`/`Backspace` stow, `[` / `]` catalog |
| **Daily Terminal / Hall of Fame** | `T` / `V` | `T` / `V` | `C` commend visited Hideout (`1/day`) |
| **Archive Resonance Prestige** | `P` | `P` | Select Heat `0..10` modifiers |
| **Modal Tabs** | `Q` / `E` | `Q` / `E` | Switch Relics / Mastery / Lore / Drops tabs |
| **Cycle Dye / Key Preset / Quick Save** | `F2` / `F3` / `F5` | `F2` / `F3` / `F5` | Real-time Paper-Doll palette & save |
| **Offline Photo Mode** | `F12` (or Pause Menu) | `F12` (or Pause Menu) | Hides HUD; pan `Move`, zoom `Q/E` or `[/]`, presets `1..4`, reset `R`, hints `Tab`/`F`, snap `Enter`/`Space` |
| **Instant Office Mute** | `M` | `M` | `< 1 frame` Master mute, persisted to settings |
| **Pause / Close Modal** | `Esc` | `Esc` | Safe LIFO focus restoration via `FocusGuard` |

---

## 4. Clone & Build from Source

### Prerequisites
- **Godot Engine `4.3+`** (standard GDScript build; verified on **Godot `4.7.2`**)
- **Python `3.11+`** (standard library only — zero `pip install` needed)
- **Node.js `22+`** (optional; required only to run the local Cloudflare Worker + D1 SQLite selftest)

### Run & Export Locally

```bash
git clone https://github.com/longme179/GNOL-Legacy.git
cd GNOL-Legacy

# Launch the game from Main Menu (res://scenes/main/main_menu.tscn)
godot --path .
```

To export desktop or web builds locally (requires matching Godot export templates installed):

```bash
cp export_presets.cfg.example export_presets.cfg
mkdir -p builds/windows builds/linux builds/macos builds/web

godot --headless --import --quit
godot --headless --export-release "Windows Desktop" builds/windows/gnol_legacy.exe
godot --headless --export-release "Linux/X11" builds/linux/gnol_legacy.x86_64
godot --headless --export-release "macOS" builds/macos/gnol_legacy.zip
godot --headless --export-release "Web" builds/web/index.html
```

### Run Full Verification & Regression Suite

```bash
python3 tools/verify_phase0.py
python3 tools/verify_phase1.py
python3 tools/verify_phase2.py
python3 tools/verify_phase3.py
python3 tools/audit_sprite_contract.py
python3 tools/simulate_combat_balance.py
node --experimental-strip-types tools/local_worker_d1_harness.mjs --selftest
python3 tools/verify_release_build.py
```

---

## 5. Offline-First & Local Cloudflare D1 Architecture

GNOL Legacy never requires a live cloud service to play:
- **Offline Daily Fallback**: When no remote backend URL is configured, `DailyRunSession` deterministically derives `GNOL-OFFLINE-YYYY-MM-DD` seeds locally.
- **Local Worker + D1 Testing**: `tools/local_worker_d1_harness.mjs` runs `backend/cloudflare/worker_api.ts` locally against Node's built-in SQLite engine (`node:sqlite`), and `backend/cloudflare/migrations/0001_production_v1.sql` provides the idempotent D1 migration aligned 1:1 with `backend/cloudflare/schema.sql`.
- **Optional CI Channels**: `.github/workflows/export_and_deploy.yml` keeps optional `butler` (itch.io) and `wrangler` (Cloudflare Pages) steps disabled unless repository secrets are explicitly configured.

---

## 6. Asset & Content Authoring Guide + Documentation Index

Want to draw new Paper-Doll outfits, pets, furniture props, tiles, items, enemies, quests, lore, or drop tables? Start with the full Vietnamese authoring handbook:

- **[`docs/ASSET_AND_CONTENT_AUTHORING_GUIDE.md`](docs/ASSET_AND_CONTENT_AUTHORING_GUIDE.md)** — **Hướng dẫn Tạo & Mở Rộng Asset/Nội Dung (Sprites, Paper-Doll, RGB Dye Mask, Audio, Items, Enemies, Quests, Lore, Drop Tables & CI)**

### Architecture & Design Docs
1. [`docs/DRAFT_PLAN.md`](docs/DRAFT_PLAN.md) — Initial vision, office-desk context, and Phase 0–4 roadmap.
2. [`docs/MAX_MASTER_PLAN.md`](docs/MAX_MASTER_PLAN.md) — Executive Master Index & cross-system wiring.
3. [`docs/01_GDD_CORE.md`](docs/01_GDD_CORE.md) — Core 3-tier loop, 6-step turn pipeline, displacement & 8x8 elemental matrix.
4. [`docs/02_DATA_SCHEMAS.md`](docs/02_DATA_SCHEMAS.md) — JSON schemas (`schema_version: 1`) & CSV i18n rules.
5. [`docs/03_GODOT4_ARCHITECTURE.md`](docs/03_GODOT4_ARCHITECTURE.md) — Godot 4.3+ HD-2D scene tree, autoloads, and deterministic RNG.
6. [`docs/04_SPRITE_SHADER_CONTRACT.md`](docs/04_SPRITE_SHADER_CONTRACT.md) — Initial Phase 0 Pixel-Art & `paper_doll_dye.gdshader` spec *(see `docs/ASSET_AND_CONTENT_AUTHORING_GUIDE.md` for final Phase 3/4 `256x256` 4x4 production dimensions)*.
7. [`docs/05_ASYNC_BACKEND_CICD.md`](docs/05_ASYNC_BACKEND_CICD.md) — Cloudflare Workers + D1 async API v1 & CI/CD design.
8. [`docs/06_IMPLEMENTATION_ROADMAP.md`](docs/06_IMPLEMENTATION_ROADMAP.md) — Phase 0–4 implementation tasks & Definitions of Done.
9. [`docs/07_VIBECODING_GUARDRAILS.md`](docs/07_VIBECODING_GUARDRAILS.md) — Static typing, `<= 250`-line `.gd` cap, zero-mouse, and risk register.
10. [`CHANGELOG.md`](CHANGELOG.md) — Version `1.0.0` release notes across Phases 0–4.

# GNOL Legacy — Cozy Fantasy Adventurer's Guild & Relic Archive

> **HD-2D Tactical Grid-Based Turn-Based RPG & Roguelite Sandbox**  
> *Thiết kế tối ưu 100% Keyboard-Only (Zero-Mouse UX) cho trải nghiệm giải trí chiến thuật tinh gọn ngay tại bàn làm việc — chạy mượt trên Web HTML5 (itch.io / Cloudflare Pages), Windows và Linux với hạ tầng 0 VNĐ.*

---

## 1. Tổng Quan Dự Án / Project Overview

**GNOL Legacy** kết hợp chiều sâu giải đố chiến thuật không gian tất định (*Into the Breach*, *Shiren the Wanderer*) với thế giới mở ấm áp, chiều sâu xây dựng góc trú ẩn và sưu tầm thời trang vô hạn (*Elin*, *Octopath Traveler* HD-2D aesthetic).

**English Summary**: **GNOL Legacy** is a deterministic grid-based tactical RPG & cozy fantasy sandbox built on **Godot 4.3+ (`gl_compatibility`)**. Every enemy telegraphs its exact next-turn intent on the XZ tactical grid; victory comes from spatial displacement (`Push`, `Pull`, `Swap`, Wall Slam, and 8x8 Elemental Tile Chain Reactions) rather than bloated stat grinding. Designed from Day 1 for **100% Keyboard-Only** play, atomic per-turn auto-save (`Alt+Tab` or close anytime without losing a single turn), layered **Paper-Doll 2D-in-3D cosmetics + RGB dye shaders**, and a zero-cost **Cloudflare Workers + D1** async competitive/social backend.

---

## 2. Trụ Cột Cốt Lõi / Core Pillars

| Pillar | Thiết Kế Cốt Lõi (Design Commitment) |
| :--- | :--- |
| **1. Tactical IQ Over Stat Bloat** | 100% Telegraphed Enemy Intents, va chạm vật lý (`Wall Slam`, `Unit Collision`) và phản ứng nguyên tố dây chuyền trên mặt lưới `1 cell = 1.0m`. |
| **2. Zero-Mouse Office-Desk UX** | Điều khiển bàn phím 100% (`STANDARD_WASD` & `VIM_HJKL`), tạm dừng tức thì bằng `Esc`, và **Atomic Auto-Save** cuối mỗi lượt (`user://saves/autosave.json`). |
| **3. Cozy HD-2D Paper-Doll** | Nhân vật `Sprite3D` nhiều lớp `64x64` (`pixel_size = 0.03125`, tâm chân bottom-center) đổ bóng thật trong không gian 3D với shader nhuộm màu đa kênh `paper_doll_dye.gdshader`. |
| **4. Cosmetic & Show-Off (#1 Priority)** | Hệ thống trang phục Paper-Doll tách lớp, bảng màu `DyePalette` (`matte`, `metallic`, `glow`, `celestial`), tượng NPC **Hall of Fame** và trưng bày trên Leaderboard. |
| **5. Personal Corner Hideout** | Góc căn cứ cá nhân đặt nội thất, kệ cổ vật (`Relic Pedestal`), ma-nơ-canh trang phục và chia sẻ bất đồng bộ qua mã ngắn `GNOL-XXXX` (`< 4 KB` JSON). |
| **6. 0 VND Async Competitive** | Daily Seeded Runs đa nền tảng + Bảng xếp hạng & thăm Hideout vận hành trên **Cloudflare Workers + D1 (SQLite)** — không bao giờ bị ngủ đông (auto-pause) sau 7 ngày như Supabase Free. |

---

## 3. Điều Khiển Bàn Phím 100% / Keyboard-Only Controls

Chuyển đổi nóng giữa hai preset ngay trong lúc chơi bằng phím **`F3`** (không bao giờ cần chạm chuột):

| Hành Động (Action) | Preset `STANDARD_WASD` | Preset `VIM_HJKL` | Ghi Chú (Notes) |
| :--- | :--- | :--- | :--- |
| **Di chuyển 4 hướng (Move N/W/S/E)** | `W / A / S / D` hoặc `Arrow Keys` | `K / H / J / L` hoặc `Arrow Keys` | Đi 1 ô lưới XZ & kết thúc lượt |
| **Đứng chờ / Xác nhận (Wait / Confirm)** | `Space` hoặc `Enter` | `Space` hoặc `Enter` | Bỏ qua di chuyển / kích hoạt nút UI |
| **Kỹ năng chiến thuật (Skills 1–6)** | `1..6` (hoặc `J / K / L` phím tắt phụ) | `1..6` | Chọn kỹ năng đẩy/kéo/nguyên tố |
| **Chuyển mục tiêu / Ô con trỏ (Cycle Target)** | `Tab` / `Shift+Tab` | `Tab` / `Shift+Tab` | Đọc intent quái không cần hover chuột |
| **Đổi bảng màu nhuộm (Cycle Paper-Doll Dye)** | `F2` | `F2` | Xoay vòng 4 bảng màu `DyePalette` |
| **Đổi Preset WASD / Vim HJKL** | `F3` | `F3` | Đổi tức thì & cập nhật HUD |
| **Lưu Snapshot thủ công (Quick Save)** | `F5` | `F5` | Ngoài cơ chế tự động lưu mỗi lượt |
| **Tạm dừng tức thì / Đóng Modal (Pause)** | `Esc` | `Esc` | Mở `PauseModal` an toàn khi rời bàn |

---

## 4. Bản Đồ Thư Mục / Repository Folder Map

```text
GNOL-legacy/
├── project.godot                     # Cấu hình Godot 4.3+ (gl_compatibility, Nearest filter, 7 Autoloads)
├── export_presets.cfg.example        # Mẫu cấu hình xuất bản Web (Single-Threaded), Linux/X11, Windows
├── docs/                             # Bộ 9 tài liệu kiến trúc MAX Master Plan (Tiếng Việt + English specs)
├── assets/
│   ├── shaders/                      # Shader HD-2D nhuộm màu Paper-Doll (paper_doll_dye.gdshader)
│   └── sprites/placeholders/         # 6 lớp Paper-Doll 64x64 + 4 tile môi trường 32x32 sinh tự động
├── data/
│   ├── i18n/translations.csv         # Từ điển đa ngôn ngữ chuẩn Godot (keys,en) ngay từ Ngày 1
│   ├── items/sample_items.json       # Dữ liệu trang bị & Tactical Affixes (schema_version: 1)
│   ├── enemies/sample_enemies.json   # Dữ liệu quái vật & Telegraphed Intents
│   ├── cosmetics/sample_cosmetics.json # Trang phục Paper-Doll & bảng màu DyePalette
│   └── hideout/default_hideout.json  # Bố cục góc căn cứ mặc định (< 4 KB snapshot)
├── scripts/
│   ├── autoload/                     # 7 Singleton cốt lõi (EventBus, GameState, InputManager, TurnManager, SaveManager, TranslationHelper, AsyncClient)
│   ├── core/                         # Toán học lưới XZ (GridCoords), DeterministicRNG, ResourceRegistry
│   ├── hd2d/                         # PaperDollRig, HD2DCameraRig (-38° pitch), GridActorController
│   └── ui/                           # FocusGuard, HUDOverlay, PauseModal (100% Keyboard Focus)
├── scenes/
│   ├── actors/paper_doll_actor.tscn  # Prefab nhân vật 6 lớp Sprite3D đổ bóng thật
│   └── main/phase0_sandbox.tscn      # Sân thử nghiệm HD-2D 12x12 Phase 0 chạy được ngay
├── backend/cloudflare/               # Cloudflare D1 SQLite schema.sql, worker_api.ts & wrangler.toml.example
├── tools/                            # Script sinh sprite PNG chuẩn & bộ kiểm định tự động verify_phase0.py
└── .github/workflows/                # CI/CD kiểm định, xuất bản Godot 4.3 -> itch.io Butler & Cloudflare Pages
```

---

## 5. Bộ Tài Liệu Kiến Trúc / Documentation Blueprints (9 Files)

1. [**docs/DRAFT_PLAN.md**](docs/DRAFT_PLAN.md) — Bản kế hoạch tổng thể ban đầu (Tầm nhìn, bối cảnh bàn làm việc, trụ cột gameplay & lộ trình Phase 0–4).
2. [**docs/MAX_MASTER_PLAN.md**](docs/MAX_MASTER_PLAN.md) — Chỉ mục điều hành trung tâm (Executive Master Index), sơ đồ kết nối toàn hệ thống & quy trình AI Vibecoding.
3. [**docs/01_GDD_CORE.md**](docs/01_GDD_CORE.md) — Thiết kế Gameplay cốt lõi: Vòng lặp 3 tầng, thứ tự giải quyết lượt 6 bước, va chạm đẩy/kéo, ma trận tương tác nguyên tố 8x8, thế giới mở & Hideout.
4. [**docs/02_DATA_SCHEMAS.md**](docs/02_DATA_SCHEMAS.md) — Đặc tả JSON Schema (`schema_version: 1`), lớp `Resource` GDScript cho Items, Enemies, Cosmetics/Dyes, Hideout Snapshot & quy ước `i18n`.
5. [**docs/03_GODOT4_ARCHITECTURE.md**](docs/03_GODOT4_ARCHITECTURE.md) — Kiến trúc Godot 4.3+, cây Scene HD-2D, 7 Autoloads, sinh bản đồ tất định (`DeterministicRNG`) và đặc tả UI/UX bàn phím 100%.
6. [**docs/04_SPRITE_SHADER_CONTRACT.md**](docs/04_SPRITE_SHADER_CONTRACT.md) — Hợp đồng kỹ thuật Pixel-Art (`64x64` / `32x32`, pivot đáy giữa), thứ tự Z-layer Paper-Doll và shader nhuộm màu `paper_doll_dye.gdshader`.
7. [**docs/05_ASYNC_BACKEND_CICD.md**](docs/05_ASYNC_BACKEND_CICD.md) — Hạ tầng 0 VNĐ với **Cloudflare Workers + D1**, xác thực ẩn danh không cần email, REST API v1, chống gian lận tất định & CI/CD xuất bản tự động.
8. [**docs/06_IMPLEMENTATION_ROADMAP.md**](docs/06_IMPLEMENTATION_ROADMAP.md) — Lộ trình triển khai chi tiết từng mốc (Phase 0 đến Phase 4) kèm tiêu chí nghiệm thu rõ ràng (Definition of Done).
9. [**docs/07_VIBECODING_GUARDRAILS.md**](docs/07_VIBECODING_GUARDRAILS.md) — Kỷ luật lập trình cùng AI (Static Typing 100%, giới hạn dòng, tách biệt View/Logic, chống chuỗi cứng) và sổ đăng ký quản trị rủi ro.

---

## 6. Kiểm Định Nhanh & Khởi Chạy / Quick Verification & Godot 4.3+ Setup

### Bước 1: Sinh Sprite Placeholder & Chạy Bộ Kiểm Định Tự Động (Python 3 chuẩn, không cần cài thư viện ngoài)

```bash
python3 tools/generate_placeholders.py
python3 tools/verify_phase0.py
```

`tools/verify_phase0.py` sẽ kiểm tra toàn diện 6 hạng mục: đủ 9 tài liệu `docs/*.md`, tính toàn vẹn của `project.godot` & mọi đường dẫn `res://` trong `.tscn`, độ phủ 100% khóa dịch `translations.csv` + kỷ luật Zero-Mouse, kích thước nhị phân IHDR của các tệp PNG (`64x64` và `32x32`), các tệp JSON dữ liệu mẫu (`schema_version: 1`), và chạy kiểm thử `INSERT`/`SELECT` thực tế cho `backend/cloudflare/schema.sql` trên động cơ SQLite `:memory:`.

### Bước 2: Mở & Chạy Sân Thử Nghiệm Phase 0 trong Godot 4.3+

1. Tải **Godot Engine 4.3+** (bản chuẩn GDScript — nhẹ, không cần `.NET`).
2. Đảm bảo đã chạy `python3 tools/generate_placeholders.py` ít nhất một lần để 10 tệp PNG có sẵn trong `assets/sprites/placeholders/`.
3. Mở **Godot Project Manager** -> chọn **Import** -> trỏ tới tệp `project.godot` ở thư mục gốc của kho mã (hoặc chạy trực tiếp từ terminal: `godot --path .`).
4. Nhấn **`F5`** trong Godot Editor để khởi chạy `res://scenes/main/phase0_sandbox.tscn`:
   - Dùng `WASD` / phím mũi tên (hoặc nhấn `F3` để chuyển sang `HJKL`) di chuyển nhân vật Paper-Doll 6 lớp trên sân đá cổ tích 12x12.
   - Nhấn `F2` để đổi màu áo choàng/giáp/mũ theo thời gian thực, `Space` để chờ lượt kèm tự động lưu, và `Esc` để thử `PauseModal` điều hướng thuần bàn phím.

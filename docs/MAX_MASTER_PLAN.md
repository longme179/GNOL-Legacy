# GNOL Legacy — MAX MASTER PLAN (Tổng Đồ Kiến Trúc & Chỉ Mục Hệ Thống)

> **Tài liệu:** `docs/MAX_MASTER_PLAN.md` (Executive Master Index & System Blueprint)  
> **Dự án:** **GNOL Legacy** — *Cozy Fantasy Adventurer's Guild & Relic Archive*  
> **Thể loại:** HD-2D Tactical Grid-Based Turn-Based RPG / Roguelite Sandbox (*Into the Breach* $\times$ *Shiren the Wanderer* $\times$ *Elin* $\times$ *Octopath Traveler*)  
> **Nền tảng & Hạ tầng (0 VND):** Godot 4.3+ (`gl_compatibility`) $\rightarrow$ itch.io (HTML5 Single-Threaded + Windows + Linux) + Cloudflare Pages + Cloudflare Workers & D1 (SQLite Serverless)

---

## 1. Tầm Nhìn Điều Hành & Định Vị Sản Phẩm (Executive Vision)

**GNOL Legacy** được thiết kế chuyên biệt cho trải nghiệm **"Chơi sâu hàng trăm giờ ngay tại bàn làm việc"** (*Office Desk Ergonomics*):

1. **Tactical IQ > Stat Bloat**: Không đua chỉ số phần trăm rỗng tuếch. Mỗi lượt đi trên lưới 4 hướng là một bài toán không gian sắc gọn với **ý định kẻ địch hiển thị minh bạch 100% (`Telegraphed Intents`)**, kỹ năng đẩy/kéo/đổi chỗ (`Push`, `Pull`, `Swap`, `Wall Slam + Stagger`) và ma trận tương tác địa hình nguyên tố dây chuyền (Nước dẫn Điện, Rêu bén Lửa, Băng trượt quán tính, Cột Đá Nứt đổ sập).
2. **Zero-Mouse & Zero-Friction Office UX**: Điều khiển **100% bằng bàn phím** với hai bố cục chuyển nóng (`F3`): `STANDARD_WASD` và `VIM_HJKL`. Phím `Esc` đóng băng trò chơi tức thì ("Safe to Step Away") và mọi lượt đi đều được **lưu nguyên tử (`autosave.tmp` $\rightarrow$ `autosave.json`)** để người chơi có thể `Alt+Tab` hoặc đóng tab trình duyệt bất kỳ giây nào với 0% rủi ro mất tiến trình.
3. **Cosmetic, Paper-Doll & Personal Hideout Là Trụ Cột Số 1**: Động lực gắn bó dài hạn xoay quanh việc sưu tầm trang phục **Paper-Doll 8 lớp**, mở khóa **bảng màu nhuộm & chất liệu shader (`Matte`, `Metallic`, `Glow`, `Celestial`)**, phục dựng **Kho Lưu Trữ Cổ Vật (`Relic Archive`)**, tự tay bài trí căn cứ cá nhân `12x12` (`Personal Corner Hideout`) và phô diễn diện mạo nhân vật trên **Bảng Xếp Hạng Daily Seed & Tượng Vinh Danh (`Hall of Fame`)** hoàn toàn miễn phí vận hành (`0 VND`).

---

## 2. Bản Đồ Bộ 9 Tài Liệu Chuẩn (Single Source of Truth Index)

Toàn bộ thiết kế và hợp đồng kỹ thuật của dự án được phân tách thành **9 tài liệu mô-đun** trong thư mục `docs/`. Khi làm việc với AI agent trên một phân hệ cụ thể, chỉ cần nạp tài liệu chỉ mục này cùng 1–2 tài liệu chuyên ngành liên quan để giữ cửa sổ ngữ cảnh sắc bén nhất:

| STT | Tài liệu | Vai trò & Phạm vi hợp đồng (Scope of Authority) | Đối tượng đọc chính |
| :-: | :--- | :--- | :--- |
| 0 | [DRAFT_PLAN.md](./DRAFT_PLAN.md) | Bản định hướng gốc đã phê duyệt: bối cảnh sử dụng văn phòng, 9 trụ cột cốt lõi, quyết định hạ tầng 0 VND và lộ trình tổng quan Phase 0–4. | Toàn dự án / Product Owner |
| **M** | **[MAX_MASTER_PLAN.md](./MAX_MASTER_PLAN.md)** | *(Tài liệu này)* Tổng đồ hệ thống, sơ đồ kiến trúc đầu-cuối, bảng hằng số bất biến, ma trận hợp đồng chéo và quy trình phiên AI Vibecoding. | Mọi tác giả & AI Agent |
| 1 | [01_GDD_CORE.md](./01_GDD_CORE.md) | Vòng lặp 3 tầng (Micro/Meso/Macro), thứ tự giải quyết lượt 6 bước, phân loại `Telegraphed Intent`, công thức va chạm, ma trận nguyên tố `8x8`, hệ thống vật phẩm `T1..T10`, Cosmetic/Show-Off và Hideout. | Gameplay / Combat / Balance |
| 2 | [02_DATA_SCHEMAS.md](./02_DATA_SCHEMAS.md) | Đặc tả JSON Schema (`schema_version: 1`) & lớp GDScript `Resource` cho Items, Affixes, Enemies, Cosmetics, DyePalettes, Hideout Snapshot (`< 4 KB`), Quests và quy tắc đặt khóa `translations.csv`. | Data / Content / UI |
| 3 | [03_GODOT4_ARCHITECTURE.md](./03_GODOT4_ARCHITECTURE.md) | Kiến trúc repo Godot 4.3, cây Scene HD-2D, 7 Autoloads & `EventBus`, sinh thủ tục tất định (`FastNoiseLite` + POI + `DeterministicRNG`), đặc tả UX bàn phím 100%, ngăn xếp `Esc` và con trỏ lưới. | Core Engine / UI / ProcGen |
| 4 | [04_SPRITE_SHADER_CONTRACT.md](./04_SPRITE_SHADER_CONTRACT.md) | Hợp đồng pixel bất biến (`64x64` nhân vật, `32x32` địa hình, `pixel_size = 0.03125`, neo chân `Vector2(0, 32)`), thứ tự lớp Z Paper-Doll, mặt nạ RGB `paper_doll_dye.gdshader` và quy trình thay thế placeholder bằng art vẽ tay. | Technical Art / Shaders / Rig |
| 5 | [05_ASYNC_BACKEND_CICD.md](./05_ASYNC_BACKEND_CICD.md) | Lý do chọn Cloudflare Workers + D1 thay Supabase, mô hình xác thực ẩn danh băm SHA-256, DDL SQLite & chỉ mục đọc rẻ, hợp đồng REST API v1, chống gian lận Daily Seed và pipeline GitHub Actions $\rightarrow$ itch.io / Cloudflare Pages. | Backend / DevOps / CI-CD |
| 6 | [06_IMPLEMENTATION_ROADMAP.md](./06_IMPLEMENTATION_ROADMAP.md) | Lộ trình triển khai thực chiến từ **Phase 0 (Foundation)** đến **Phase 4 (Async Social & Polish)** chia thành các gói việc nhỏ 1–3 giờ kèm tiêu chí nghiệm thu rõ ràng. | Project Management / Sprint |
| 7 | [07_VIBECODING_GUARDRAILS.md](./07_VIBECODING_GUARDRAILS.md) | 7 luật thép khi AI Vibecoding (100% static typing, `<= 250` dòng/script, `tr("KEY")`, Zero-Mouse, `EventBus`, deterministic RNG, `verify_phase0.py`) và Hồ sơ quản trị 5 nhóm rủi ro lớn. | QA / Code Review / AI Agents |

---

## 3. Sơ Đồ Kiến Trúc Tổng Thể Đầu-Cuối (End-to-End System Architecture)

```mermaid
flowchart TB
    subgraph DATA["Data & Asset Contracts (res://data & res://assets)"]
        CSV["translations.csv (en)"]
        JSON["Versioned JSON Catalogs (Items, Enemies, Cosmetics, Hideout)"]
        PNG["64x64 Paper-Doll & 32x32 Tile PNGs"]
        SHD["paper_doll_dye.gdshader (RGB Mask + Material Finish)"]
    end

    subgraph CORE["Godot 4.3 Client — Autoload & Deterministic Core"]
        IM["InputManager (WASD / VIM_HJKL, Zero-Mouse)"]
        TM["TurnManager (Deterministic Turn Pipeline & Pause)"]
        GS["GameState (Run State & Snapshot Dict)"]
        EB["EventBus (Frozen Signal Hub)"]
        SM["SaveManager (Atomic .tmp -> autosave.json)"]
        TH["TranslationHelper (Direct CSV + TranslationServer)"]
        AC["AsyncClient (HTTPRequest + <4KB Offline Queue)"]
        LIB["scripts/core/ (GridCoords, DeterministicRNG, ResourceRegistry)"]
    end

    subgraph VIEW["HD-2D Presentation & Keyboard UI (gl_compatibility)"]
        RIG["PaperDollRig (8-Layer Sprite3D + Real 3D Shadows)"]
        CAM["HD2DCameraRig (-38 deg Pitch, 35 deg FOV)"]
        ACT["GridActorController (4-Dir Tactical Arena)"]
        UI["CanvasLayer (FocusGuard + HUDOverlay + PauseModal)"]
    end

    subgraph EDGE["0 VND Async Backend & Distribution"]
        CFW["Cloudflare Workers REST API (/api/v1/*)"]
        D1[("Cloudflare D1 Serverless SQLite")]
        CI["GitHub Actions (verify_phase0.py + godot-ci + Butler)"]
        ITCH["itch.io (Primary HTML5 Single-Threaded + Win/Linux)"]
        PAGES["Cloudflare Pages (Web Mirror)"]
    end

    CSV --> TH
    JSON --> LIB
    PNG --> RIG
    SHD --> RIG

    IM --> ACT
    IM --> UI
    ACT --> TM
    TM --> GS
    TM --> SM
    GS --> EB
    TM --> EB
    SM --> EB
    IM --> EB
    EB --> RIG
    EB --> CAM
    EB --> UI
    TH --> UI
    LIB --> ACT
    LIB --> TM

    AC <-->|"JSON < 4 KB + Bearer Token"| CFW
    CFW <--> D1
    CI -->|"Export & Push"| ITCH
    CI -->|"Deploy Web"| PAGES
```

---

## 4. Bảng Hằng Số Kỹ Thuật Bất Biến (Locked System Constants)

Mọi tài liệu, scene `.tscn`, shader, script `.gd` và bộ kiểm thử Python phải khớp tuyệt đối với bảng thông số gốc dưới đây:

| Hạng mục | Giá trị khóa cứng | Nơi định nghĩa chính thức |
| :--- | :--- | :--- |
| **Phiên bản Engine & Config** | Godot `4.3+` (`config_version=5`, GDScript 2.0 tĩnh 100%) | `project.godot` |
| **Renderer & Chế độ Web** | `gl_compatibility` / HTML5 Single-Threaded (`variant/thread_support=false`) | `project.godot`, `export_presets.cfg.example` |
| **Scene Khởi Chạy Phase 0** | `res://scenes/main/phase0_sandbox.tscn` | `project.godot` (`run/main_scene`) |
| **Đơn Vị Ô Lưới Chiến Thuật** | `1 cell = 1.0m` trên mặt phẳng `XZ` (`GridCoords.TILE_SIZE = 1.0`) | `scripts/core/grid_coords.gd` |
| **Mật Độ Điểm Ảnh 3D** | `pixel_size = 0.03125` (`1.0 / 32.0`, tức `32 px = 1.0m`) | `scripts/core/grid_coords.gd`, `paper_doll_rig.gd` |
| **Quy Cách Sprite Nhân Vật** | `64x64 px` RGBA, `centered = true`, `offset = Vector2(0, 32)`, `Nearest` | `docs/04_SPRITE_SHADER_CONTRACT.md` |
| **Quy Cách Tile Địa Hình** | `32x32 px` RGBA, `Nearest`, trải đúng ô `1.0m x 1.0m` | `docs/04_SPRITE_SHADER_CONTRACT.md` |
| **Thông Số Camera HD-2D** | `Camera3D` góc chúc `-38.0°`, `FOV = 35.0°`, offset `Vector3(0, 7.5, 9.5)` | `scripts/hd2d/hd2d_camera_rig.gd` |
| **Hai Preset Bàn Phím** | `&"STANDARD_WASD"` và `&"VIM_HJKL"` (chuyển nóng bằng `F3`) | `scripts/autoload/input_manager.gd` |
| **4 Bảng Màu Nhuộm Phase 0** | `DYE_GUILD_CLASSIC`, `DYE_EMBER_GOLD`, `DYE_CELESTIAL_MINT`, `DYE_TWILIGHT_ARCHIVE` (`F2`) | `scripts/autoload/game_state.gd`, `translations.csv` |
| **Đường Dẫn Auto-Save** | `user://saves/autosave.tmp` $\rightarrow$ `user://saves/autosave.json` (`F5` / mỗi lượt) | `scripts/autoload/save_manager.gd` |
| **Nguồn Chuỗi Giao Diện** | `res://data/i18n/translations.csv` (`keys,en`), gọi qua `TranslationHelper.t()` | `scripts/autoload/translation_helper.gd` |
| **Phiên Bản Schema JSON** | `"schema_version": 1` trên toàn bộ `data/*/*.json` | `scripts/core/resource_registry.gd` |
| **Ngân Sách Gói Tin Async** | Tối đa `4.096 bytes` (`< 4 KB`) mỗi payload gửi Cloudflare Workers + D1 | `scripts/autoload/async_client.gd`, `worker_api.ts` |

---

## 5. Ma Trận Tham Chiếu Nhanh Hợp Đồng 7 Autoloads

| Autoload | Phương thức / Thuộc tính công khai trọng yếu | Tín hiệu phát ra qua `EventBus` |
| :--- | :--- | :--- |
| `EventBus` | 7 tín hiệu toàn cục (không chứa biến trạng thái) | *(Chính là trạm phát)* |
| `GameState` | `current_mode`, `run_seed`, `current_turn`, `player_cell`, `player_facing`, `active_dye_index`, `DYE_PALETTE_IDS`, `cycle_dye_palette()`, `to_snapshot_dict()`, `apply_snapshot_dict()` | `dye_palette_changed`, `actor_moved` (khi khôi phục) |
| `InputManager` | `PRESET_STANDARD`, `PRESET_VIM`, `current_preset`, `toggle_preset()`, `get_cardinal_step_from_event()`, `get_preset_title_key()` | `input_preset_changed` |
| `TurnManager` | `commit_player_turn(action_type, payload)`, `set_paused(paused)`, `toggle_pause()` | `turn_started`, `actor_moved`, `turn_ended`, `pause_toggled` |
| `SaveManager` | `SAVE_DIR`, `AUTOSAVE_TMP`, `AUTOSAVE_PATH`, `autosave_turn_snapshot()`, `load_latest_snapshot()` | `autosave_completed` |
| `TranslationHelper` | `t(key: StringName, params: Dictionary = {}) -> String`, `has_key(key)` | *(Không phát tín hiệu)* |
| `AsyncClient` | `base_url`, `fetch_daily_seed()`, `submit_run()`, `fetch_leaderboard()`, `fetch_hideout()`, `publish_hideout()` | Tín hiệu cục bộ trên `AsyncClient` (`daily_seed_received`, ...) |

---

## 6. Tổng Quan Lộ Trình 5 Giai Đoạn (Phase 0 – Phase 4)

Chi tiết từng gói công việc (Work Packages) và tiêu chí nghiệm thu được quy định đầy đủ trong [06_IMPLEMENTATION_ROADMAP.md](./06_IMPLEMENTATION_ROADMAP.md):

| Giai đoạn | Tên cột mốc | Trọng tâm bàn giao cốt lõi |
| :---: | :--- | :--- |
| **Phase 0** | **Foundation & HD-2D Sandbox** *(Hiện tại)* | Bộ 9 tài liệu chuẩn, `project.godot`, 7 Autoloads, 12x12 Arena HD-2D, Paper-Doll 6 lớp + Dye Shader 4 màu (`F2`), chuyển preset `WASD`/`HJKL` (`F3`), Pause tức thì (`Esc`), Atomic Auto-Save, schema Cloudflare D1 & `verify_phase0.py` xanh 100%. |
| **Phase 1** | **Tactical IQ Combat Vertical Slice** | Vòng giải quyết lượt 6 bước đầy đủ, `Telegraphed Intents` hiển thị trên mặt sàn, cơ chế `Push`/`Pull`/`Swap` + `Wall Slam (+Stagger)`, ma trận nguyên tố `8x8` và Con Trỏ Chiến Thuật `Tab`. |
| **Phase 2** | **Infinite World, Tiered Loot & Paper-Doll Wardrobe** | Sinh Chunk `FastNoiseLite` + ghép nối Hand-Crafted POI có cổng BFS chống kẹt, kho vật phẩm `T1..T10` gắn `TacticalAffix`, phòng thay đồ Paper-Doll 8 lớp & thay thế dần sang pixel art vẽ tay. |
| **Phase 3** | **Personal Corner Hideout & Relic Archive** | Chế độ xây dựng căn cứ `12x12` bằng bàn phím (`Hideout Grid Build Mode`), bệ trưng bày cổ vật, ma-nơ-canh trang phục và chuỗi nhiệm vụ khôi phục `Relic Archive` nhiều bậc. |
| **Phase 4** | **Async Competitive, Hall of Fame & Public Launch** | Triển khai trực tiếp Cloudflare Workers + D1, chế độ **Daily Seeded Run** có chống gian lận `turn_log_checksum`, ghé thăm Hideout qua `share_code`, dựng tượng NPC **Hall of Fame** mặc đúng bộ đồ của Top Players và phát hành tự động lên **itch.io** + **Cloudflare Pages**. |

---

## 7. Quy Trình Chuẩn Cho Mỗi Phiên Solo AI Vibecoding (Recommended Session Loop)

Để phát triển bền vững qua nhiều tháng mà không bao giờ làm vỡ dự án, mỗi phiên làm việc từ **20–45 phút** với trợ lý AI nên tuân theo đúng 6 bước khép kín sau:

1. **Neo Ngữ Cảnh Đúng Tài Liệu (Context Pinning)**: Mở đầu phiên bằng cách chỉ định cho AI đọc `docs/MAX_MASTER_PLAN.md`, `docs/07_VIBECODING_GUARDRAILS.md` và **đúng 1 tài liệu chuyên môn** của tính năng sắp làm (ví dụ `docs/01_GDD_CORE.md` khi làm kỹ năng đẩy/kéo, hoặc `docs/04_SPRITE_SHADER_CONTRACT.md` khi thêm lớp trang phục mới).
2. **Khoanh Vùng Lát Cắt Hẹp (Single-Slice Scoping)**: Chỉ giao tối đa `1–3` tệp mới hoặc sửa đổi trong một lần lặp, giữ mỗi script nghiêm ngặt `<= 250` dòng và không tự ý đổi chữ ký tín hiệu đã khóa trên `EventBus`.
3. **Khai Báo Dữ Liệu & i18n Trước, Code Logic Sau**: Thêm khóa văn bản mới vào `data/i18n/translations.csv` và mục dữ liệu vào `data/*/*.json` (`"schema_version": 1`) trước khi viết mã GDScript tĩnh gọi tới chúng.
4. **Chạy Bộ Kiểm Định Tự Động (`Automated Gate`)**:
   ```bash
   python3 tools/generate_placeholders.py && python3 tools/verify_phase0.py
   ```
   Sửa triệt để mọi cảnh báo thiếu khóa dịch, sai đường dẫn `res://` trong `.tscn` hoặc sai kích thước ảnh PNG ngay lập tức.
5. **Kiểm Thử Bàn Phím Không Dùng Chuột (60-Second Zero-Mouse Smoke Test)**: Mở Godot 4.3+, rút/đẩy chuột sang một bên và tự tay thử trọn vòng: di chuyển bằng `WASD` $\rightarrow$ nhấn `F3` thử `HJKL` $\rightarrow$ nhấn `F2` đổi màu nhuộm $\rightarrow$ nhấn `Esc` mở/đóng Pause $\rightarrow$ tắt nóng cửa sổ và mở lại để xác nhận nhân vật đứng đúng ô của lượt vừa lưu.
6. **Chốt Commit Nguyên Tử (Atomic Git Commit)**: Commit ngay khi bài kiểm thử xanh với thông điệp quy chuẩn (`feat(combat): ...`, `feat(cosmetics): ...`, `docs: ...`) để luôn có điểm quay lui an toàn 100%.

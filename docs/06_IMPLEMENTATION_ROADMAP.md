# 06 — Implementation Roadmap & Atomic Vibecoding Backlog (`P0-T1` .. `P4-T6`)

> **Thuộc hệ thống tài liệu**: **GNOL Legacy — MAX Master Plan**  
> **Liên kết chéo**: [DRAFT_PLAN.md](./DRAFT_PLAN.md) | [MAX_MASTER_PLAN.md](./MAX_MASTER_PLAN.md) | [01_GDD_CORE.md](./01_GDD_CORE.md) | [02_DATA_SCHEMAS.md](./02_DATA_SCHEMAS.md) | [03_GODOT4_ARCHITECTURE.md](./03_GODOT4_ARCHITECTURE.md) | [04_SPRITE_SHADER_CONTRACT.md](./04_SPRITE_SHADER_CONTRACT.md) | [05_ASYNC_BACKEND_CICD.md](./05_ASYNC_BACKEND_CICD.md) | [07_VIBECODING_GUARDRAILS.md](./07_VIBECODING_GUARDRAILS.md)

---

## 1. Nguyên Tắc Chia Nhỏ Tác Vụ Vibecoding (Atomic Vibecoding Sizing Rules)

Toàn bộ lộ trình phát triển **GNOL Legacy** từ dòng code đầu tiên đến bản phát hành công khai v1.0 trên **itch.io** và **Cloudflare Pages** được chia thành **5 Giai đoạn (`Phase 0` – `Phase 4`) $\times$ 6 Tác vụ nguyên tử/giai đoạn = 30 Tác vụ (`P0-T1` đến `P4-T6`)**.

Mỗi tác vụ tuân thủ 4 quy chuẩn vận hành với AI Coding Agent (chi tiết kỷ luật tại [07_VIBECODING_GUARDRAILS.md](./07_VIBECODING_GUARDRAILS.md)):

1. **Kích thước Phiên (`1–2 Focused AI Sessions / Task`)**: Mỗi tác vụ chỉ chạm vào một lát cắt kiến trúc cô lập (`4–10 files`), giữ mọi tệp `.gd` dưới ngưỡng `<= 250 lines` để cửa sổ ngữ cảnh của AI luôn sắc bén 100%.
2. **Không Hồi Quy Hợp Đồng Cốt Lõi (`Zero Contract Drift`)**: Mọi tác vụ từ Phase 1 trở đi phải giữ bộ kiểm thử nền tảng `python3 tools/verify_phase0.py` luôn xanh (`exit code 0`), bảo toàn 100% static typing GDScript 2.0, `Zero-Mouse UX` và `Day-1 CSV i18n`.
3. **Thứ tự Phụ thuộc Đồ thị Có hướng (`DAG Dependency Order`)**: Chỉ bắt đầu tác vụ mới khi tất cả `Dependencies` của nó đã vượt qua bài kiểm thử `Definition of Done (DoD)`.
4. **Cổng Kiểm định Cuối Mỗi Phase (`Phase Exit Gate`)**: Mỗi Phase kết thúc bằng một script kiểm định tự động (`verify_phase0.py` .. `verify_release_build.py`) có thể chạy trực tiếp trên CI/CD không cần giao diện đồ họa.

```mermaid
flowchart TD
    subgraph P0["Phase 0: HD-2D & Zero-Mouse Foundation"]
        P0T1["P0-T1: Project, Math & RNG"] --> P0T2["P0-T2: CSV i18n & JSON Schemas"]
        P0T2 --> P0T3["P0-T3: WASD/HJKL Input & Atomic Save"]
        P0T2 --> P0T4["P0-T4: PNG Gen & 3-Channel Dye Shader"]
        P0T3 --> P0T5["P0-T5: 12x12 HD-2D Sandbox & Pause UI"]
        P0T4 --> P0T5
        P0T5 --> P0T6["P0-T6: Cloudflare D1, CI/CD & verify_phase0"]
    end

    subgraph P1["Phase 1: Tactical IQ Combat Vertical Slice"]
        P0T6 --> P1T1["P1-T1: Tactical Grid & 8 Tile States"]
        P1T1 --> P1T2["P1-T2: Push/Pull/Swap/Vault & Slam Math"]
        P1T2 --> P1T3["P1-T3: 8x8 Elemental BFS Chain Engine"]
        P1T3 --> P1T4["P1-T4: 7 Enemy Intents & 3D Telegraphs"]
        P1T4 --> P1T5["P1-T5: 6-Step Turn Pipeline & Tab Cursor"]
        P1T5 --> P1T6["P1-T6: Player 6-Skill Kit & Combat Arena"]
    end

    subgraph P2["Phase 2: T1-T10+ Loot, World & Archive"]
        P1T6 --> P2T1["P2-T1: T1-T10+ Generator & Affix Bus"]
        P2T1 --> P2T2["P2-T2: Keyboard Inventory & Rune Sockets"]
        P1T6 --> P2T3["P2-T3: Overworld FastNoiseLite & POIs"]
        P2T1 --> P2T4["P2-T4: Endless Archive Rifts & Waypoints"]
        P2T3 --> P2T4
        P2T4 --> P2T5["P2-T5: Relic Archive & Mastery Quests"]
        P2T2 --> P2T6["P2-T6: Guild Hall, Runesmith & World Save"]
        P2T5 --> P2T6
    end

    subgraph P3["Phase 3: 9-Slot Cosmetics, Hideout & D1 Async"]
        P2T5 --> P3T1["P3-T1: 9-Slot Rig, Pet & 4-Dir Sheets"]
        P3T1 --> P3T2["P3-T2: Wardrobe Transmog & Dye Studio"]
        P2T6 --> P3T3["P3-T3: Hideout 12x12..24x24 Build Mode"]
        P3T2 --> P3T4["P3-T4: Pedestals, Mannequins & <4KB JSON"]
        P3T3 --> P3T4
        P2T4 --> P3T5["P3-T5: Live D1 Worker, Auth & Daily Seed"]
        P3T4 --> P3T6["P3-T6: Hall of Fame, Visiting & Commend"]
        P3T5 --> P3T6
    end

    subgraph P4["Phase 4: Hand-Drawn Art, Audio & Launch"]
        P3T3 --> P4T1["P4-T1: Hand-Drawn Sprite Swap & Linter"]
        P4T1 --> P4T2["P4-T2: HD-2D Lighting & Web VFX Budget"]
        P3T6 --> P4T3["P4-T3: Cozy Audio & 1-Key Desk Mute (M)"]
        P3T5 --> P4T4["P4-T4: Resonance Prestige & Sim Balance"]
        P4T2 --> P4T5["P4-T5: HTML5 Single-Thread 60FPS Polish"]
        P4T3 --> P4T5
        P4T4 --> P4T5
        P4T5 --> P4T6["P4-T6: Production Butler + Pages Release"]
    end
```

---

## 2. Phase 0 — Khung Xương Kiến Trúc, HD-2D Sandbox, Zero-Mouse UX & Hạ Tầng 0 VNĐ (`P0-T1` .. `P0-T6`)

> **Mục tiêu Phase 0**: Dựng hoàn chỉnh bộ khung Godot 4.3 `gl_compatibility`, hệ thống phím `STANDARD_WASD` / `VIM_HJKL`, shader nhuộm màu Paper-Doll 3 kênh, lưu tự động nguyên tử sau mỗi lượt và bộ kiểm định tự động `verify_phase0.py`.

### `P0-T1` — Khởi tạo Dự án Godot 4.3 `gl_compatibility`, Hệ tọa độ Lưới 3D & Luồng RNG Tất Định
- **Objective**: Thiết lập cấu hình gốc Godot 4.3 khóa cứng `gl_compatibility` + lọc pixel `Nearest`, cấu hình Git chuẩn LF/LFS, xây dựng thư viện toán học chuyển đổi lưới `XZ` (`1 cell = 1.0m`, `pixel_size = 0.03125`), bộ sinh số giả ngẫu nhiên đa luồng tất định `DeterministicRNG` và hai Autoload nền tảng `EventBus` + `GameState`.
- **Files to Create/Modify**:
  - `project.godot`
  - `export_presets.cfg.example`
  - `.gitignore`
  - `.gitattributes`
  - `scripts/core/grid_coords.gd`
  - `scripts/core/deterministic_rng.gd`
  - `scripts/autoload/event_bus.gd`
  - `scripts/autoload/game_state.gd`
- **Dependencies**: `None`
- **Concrete Definition of Done (DoD) / Verification Test**:
  - `project.godot` khai báo `config_version=5`, `rendering_method="gl_compatibility"`, `default_texture_filter=0` và đúng thứ tự `[autoload]`.
  - Mọi biến và hàm trong `grid_coords.gd`, `deterministic_rng.gd`, `event_bus.gd`, `game_state.gd` có 100% kiểu dữ liệu tĩnh (`static typing`).
  - Kiểm chứng toán học: `GridCoords.world_to_cell(GridCoords.cell_to_world(Vector2i(7, 4))) == Vector2i(7, 4)`; cùng một chuỗi `run_seed` sinh ra dãy số nguyên giống hệt nhau trên `world_stream`, `poi_stream`, `combat_stream`, `loot_stream`.

### `P0-T2` — Hệ thống Quốc tế hóa `Day-1 CSV i18n`, Dữ liệu Seed JSON (`v1`) & `ResourceRegistry`
- **Objective**: Xây dựng bảng chuỗi dịch thuật chuẩn `translations.csv` (`keys,en`), trình nạp runtime trực tiếp vào `TranslationServer` qua `TranslationHelper.t()` (hoạt động ngay trước khi Godot tạo `.import`), cùng 4 tệp dữ liệu mẫu JSON (`schema_version: 1`) và bộ nạp kiểm kiểu `ResourceRegistry`.
- **Files to Create/Modify**:
  - `data/i18n/translations.csv`
  - `data/items/sample_items.json`
  - `data/enemies/sample_enemies.json`
  - `data/cosmetics/sample_cosmetics.json`
  - `data/hideout/default_hideout.json`
  - `scripts/autoload/translation_helper.gd`
  - `scripts/core/resource_registry.gd`
  - `docs/02_DATA_SCHEMAS.md`
- **Dependencies**: `P0-T1`
- **Concrete Definition of Done (DoD) / Verification Test**:
  - Chạy lệnh Python kiểm tra cú pháp CSV và 4 tệp JSON đạt `0` lỗi parse; cả 4 tệp JSON đều có khóa gốc `"schema_version": 1`.
  - Đủ 25 khóa `i18n` bắt buộc của Phase 0 (`GAME_TITLE`, `HUD_*`, `DYE_*`, `PAUSE_*`, `TILE_*`) cùng toàn bộ `name_key`/`desc_key` trong 4 tệp JSON đều có giá trị `en` khác rỗng trong `data/i18n/translations.csv`.
  - `TranslationHelper.t(&"HUD_TURN_COUNTER", {"turn": 12})` trả về chính xác `"Turn: 12"`.

### `P0-T3` — Bộ Điều Khiển Bàn Phím Zero-Mouse (`WASD` / `HJKL`), Khung Lượt Đi & Atomic Auto-Save
- **Objective**: Hiện thực hóa `InputManager` tự động đăng ký `InputMap`, ẩn con trỏ chuột khi gõ phím, chuyển đổi nóng bằng `F3` giữa `STANDARD_WASD` và `VIM_HJKL`; xây dựng `TurnManager.commit_player_turn()`, `SaveManager.autosave_turn_snapshot()` ghi nguyên tử qua `.tmp -> .json` và `FocusGuard` chống mất focus bàn phím trên UI.
- **Files to Create/Modify**:
  - `scripts/autoload/input_manager.gd`
  - `scripts/autoload/turn_manager.gd`
  - `scripts/autoload/save_manager.gd`
  - `scripts/ui/focus_guard.gd`
- **Dependencies**: `P0-T1`, `P0-T2`
- **Concrete Definition of Done (DoD) / Verification Test**:
  - Quét mã nguồn xác nhận `0` tham chiếu tới `MOUSE_BUTTON_*` hay `InputEventMouseButton`.
  - Ở preset `STANDARD_WASD`, `W/A/S/D` trả về vector bước đi 4 hướng và `J/K/L` ánh xạ vào `skill_1..3`; khi nhấn `F3` sang `VIM_HJKL`, `H/J/K/L` đổi sang di chuyển Tây/Nam/Bắc/Đông mà không xung đột phím kỹ năng.
  - Gọi `TurnManager.commit_player_turn(&"wait")` tăng `GameState.current_turn` lên `+1`, phát tín hiệu `EventBus.autosave_completed` và tạo tệp JSON hợp lệ tại `user://saves/autosave.json`.

### `P0-T4` — Công cụ Sinh Pixel Placeholder Tự Động & Tổ hợp `PaperDollRig` Shader Nhuộm 3 Kênh
- **Objective**: Viết script Python chuẩn không phụ thuộc thư viện ngoài để sinh 6 lớp sprite nhân vật `64x64` (chân căn đúng đáy-giữa, phân tách mặt nạ màu R/G/B + viền tối) và 4 tile môi trường `32x32`; viết spatial shader `paper_doll_dye.gdshader` và scene `paper_doll_actor.tscn` đổi màu thời gian thực qua `F2`.
- **Files to Create/Modify**:
  - `tools/generate_placeholders.py`
  - `assets/sprites/placeholders/spr_body_base.png` (+ `spr_armor_guild.png`, `spr_hair_archivist.png`, `spr_hat_beret.png`, `spr_cloak_traveler.png`, `spr_weapon_relic_staff.png`)
  - `assets/sprites/placeholders/tile_stone_floor.png` (+ `tile_moss_grass.png`, `tile_shallow_water.png`, `tile_ruin_pillar.png`)
  - `assets/shaders/paper_doll_dye.gdshader`
  - `scripts/hd2d/paper_doll_rig.gd`
  - `scenes/actors/paper_doll_actor.tscn`
  - `docs/04_SPRITE_SHADER_CONTRACT.md`
- **Dependencies**: `P0-T1`, `P0-T2`
- **Concrete Definition of Done (DoD) / Verification Test**:
  - Chạy `python3 tools/generate_placeholders.py` sinh đủ 10 tệp PNG; kiểm tra header nhị phân IHDR xác nhận 6 tệp `spr_*.png` đúng `64x64 px` và 4 tệp `tile_*.png` đúng `32x32 px`.
  - Mọi `Sprite3D` nhân vật đặt `pixel_size = 0.03125`, `offset = Vector2(0, 32)`, `alpha_cut = ALPHA_CUT_OPAQUE_PREPASS` và đổ bóng 3D sắc nét.
  - Nhấn `F2` xoay vòng mượt mà qua 4 bảng màu (`Guild Classic`, `Ember & Gold`, `Celestial Mint`, `Twilight Archive`) mà không làm biến màu da hay viền đen của nhân vật.

### `P0-T5` — Đấu Trường Thử Nghiệm HD-2D `12x12`, Góc Máy Nghiêng `-38°`, HUD & Màn Hình Pause Tức Thì
- **Objective**: Lắp ráp scene chính `phase0_sandbox.tscn` gồm sàn gạch 12x12 với vật cản `Cracked Ruin Pillar`, ánh sáng ấm Cozy Fantasy (`WorldEnvironment` + `DirectionalLight3D`), `HD2DCameraRig` bám mượt trên mặt phẳng `XZ`, `GridActorController`, `HUDOverlay` và `PauseModal` điều hướng 100% bằng bàn phím.
- **Files to Create/Modify**:
  - `scripts/hd2d/hd2d_camera_rig.gd`
  - `scripts/hd2d/grid_actor_controller.gd`
  - `scripts/ui/hud_overlay.gd`
  - `scripts/ui/pause_modal.gd`
  - `scenes/main/phase0_sandbox.tscn`
  - `docs/03_GODOT4_ARCHITECTURE.md`
- **Dependencies**: `P0-T3`, `P0-T4`
- **Concrete Definition of Done (DoD) / Verification Test**:
  - Mọi `[ext_resource]` trong `phase0_sandbox.tscn` và `paper_doll_actor.tscn` trỏ tới tệp tồn tại thực tế trên ổ đĩa.
  - Di chuyển nhân vật trên lưới `0..11` chặn chính xác các ô `Cracked Ruin Pillar`, cập nhật tức thì tọa độ `(x, z)`, hướng mặt, số lượt và thời điểm auto-save trên HUD thông qua `TranslationHelper.t()`.
  - Nhấn `Esc` bật ngay `PauseModal` (`process_mode = PROCESS_MODE_ALWAYS`), tự động `grab_focus()` vào nút `Resume` và cho phép dùng phím mũi tên / `WASD` / `HJKL` + `Enter` kích hoạt cả 4 nút chức năng.

### `P0-T6` — Hạ tầng Cloudflare Workers + D1 SQLite, `AsyncClient`, CI/CD & Cổng Kiểm Định `verify_phase0.py`
- **Objective**: Hoàn thiện lược đồ SQLite D1 (`schema.sql`), API Worker không phụ thuộc (`worker_api.ts`), client bất đồng bộ có hàng đợi ngoại tuyến (`async_client.gd`), workflow GitHub Actions xuất bản itch.io + Cloudflare Pages, bộ tài liệu kiến trúc tổng thể và công cụ kiểm định tự động toàn diện `tools/verify_phase0.py`.
- **Files to Create/Modify**:
  - `backend/cloudflare/schema.sql`
  - `backend/cloudflare/worker_api.ts`
  - `backend/cloudflare/wrangler.toml.example`
  - `scripts/autoload/async_client.gd`
  - `.github/workflows/export_and_deploy.yml`
  - `tools/verify_phase0.py`
  - `README.md`
  - `docs/DRAFT_PLAN.md`, `docs/MAX_MASTER_PLAN.md`, `docs/01_GDD_CORE.md`, `docs/05_ASYNC_BACKEND_CICD.md`, `docs/06_IMPLEMENTATION_ROADMAP.md`, `docs/07_VIBECODING_GUARDRAILS.md`
- **Dependencies**: `P0-T2`, `P0-T5`
- **Concrete Definition of Done (DoD) / Verification Test**:
  - Chạy `python3 tools/verify_phase0.py` vượt qua toàn bộ 6 hạng mục kiểm định (9 tài liệu `docs/`, toàn vẹn `project.godot` & `.tscn`, đối chiếu 100% khóa `i18n` + Zero-Mouse, kích thước nhị phân PNG `64x64`/`32x32`, JSON Schema `v1`, và chạy thử `schema.sql` kèm `INSERT`/`SELECT` trên `sqlite3 :memory:`) với mã thoát `exit code 0`.

---

## 3. Phase 1 — Lát Cắt Chiến Đấu Chiến Thuật Tất Định (`P1-T1` .. `P1-T6`)

> **Mục tiêu Phase 1**: Hiện thực hóa trọn vẹn cơ chế chiến đấu giải đố không gian kiểu *Into the Breach* + *Shiren*: máy trạng thái lượt đi 6 bước, 5 động từ dịch chuyển & va chạm đập tường, ma trận nguyên tố `8x8` và đọc Telegraph hoàn toàn bằng bàn phím.

### `P1-T1` — Mô Hình Lưới Chiến Thuật (`TacticalGrid`) & 8 Trạng Thái Ô Địa Hình Tương Tác
- **Objective**: Tách lớp dữ liệu ô chiến đấu độc lập khỏi mesh hiển thị (`TacticalGrid` lưu địa hình gốc, lớp bề mặt `SurfaceState`, thời gian tồn tại `ttl`, máu công trình `structural_hp` của `Cracked Ruin Pillar` và thực thể chiếm giữ); bổ sung đầy đủ 8 loại tile chiến thuật vào dữ liệu và bộ sinh sprite placeholder.
- **Files to Create/Modify**:
  - `scripts/combat/tactical_grid.gd`
  - `scripts/combat/tile_state.gd`
  - `data/tiles/tactical_tiles.json`
  - `tools/generate_placeholders.py` *(mở rộng sinh thêm `tile_burning_ember.png`, `tile_oil_slick.png`, `tile_sheet_ice.png`, `tile_chasm_pit.png`, `tile_resonance_rune.png` chuẩn `32x32`)*
  - `data/i18n/translations.csv` *(bổ sung `TILE_BURNING_EMBER`, `TILE_OIL_SLICK`, `TILE_SHEET_ICE`, `TILE_CHASM_PIT`, `TILE_RESONANCE_RUNE`)*
- **Dependencies**: `P0-T5`, `P0-T6`
- **Concrete Definition of Done (DoD) / Verification Test**:
  - `TacticalGrid` hỗ trợ tuần tự hóa đầy đủ sang `Dictionary` để lưu/khôi phục trong `autosave.json` giữa trận đấu.
  - Hàm `tick_environment_step1()` duyệt đúng thứ tự tất định `(z ASC, x ASC)`, giảm `ttl` của `Burning Ember` / `Smoke Cloud` và gây chính xác `1 Fire DMG` lên đơn vị không có tag `Flying`.

### `P1-T2` — Bộ Giải Toán Học Dịch Chuyển (`Push`, `Pull`, `Swap`, `Vault`, `Knock-Aside`) & Va Chạm
- **Objective**: Cài đặt thuật toán dịch chuyển rời rạc từng ô theo công thức mục 3.3 của `01_GDD_CORE.md`, xử lý chính xác **Standard Wall Slam** (`+1 DMG` + `Stagger`), **Heavy/Pillar Slam** (`+2 DMG` + `Stagger` + trừ máu cột), **Unit-into-Unit Collision** (`1 DMG` đôi bên + cờ `chain_momentum`) và quy tắc rơi `Chasm/Pit` theo tag (`Normal`, `Flying`, `Heavy`, `Player`).
- **Files to Create/Modify**:
  - `scripts/combat/displacement_solver.gd`
  - `scripts/combat/collision_event.gd`
  - `scripts/combat/combat_actor_state.gd`
  - `scripts/tests/test_displacement_solver.gd`
- **Dependencies**: `P1-T1`
- **Concrete Definition of Done (DoD) / Verification Test**:
  - Bộ unit test kịch bản tất định kiểm chứng đủ 10 ca biên: đẩy đập tường (`+1 DMG`, gắn `Stagger`), đẩy mạnh $F_{\text{rem}}=2$ vào cột nứt (`+2 DMG`, cột sập), kéo dừng an toàn trước mặt người kéo, truyền động lượng va chạm 3 quái liên tiếp (`billiard chain`), quái `Flying` bị `Stagger` trên ô `Chasm/Pit` rơi tử vong và văng túi loot lên bờ.

### `P1-T3` — Bộ Máy Phản Ứng Dây Chuyền Nguyên Tố `8x8` (BFS Sét-Nước, Trượt Băng, Đổ Cột & Khói Chặn LoS)
- **Objective**: Lập trình bảng tra cứu tương tác `8x8` (`ElementalMatrix`) và hàng đợi lan truyền sóng BFS có giới hạn độ sâu `MAX_CHAIN_DEPTH = 16` (`MAX_BFS_CELLS = 24`), bao gồm: **BFS Flood Lightning**, **Chain Oil Ignition**, **Momentum Ice Sliding**, **Directional Pillar Topple (`2-cell crush` + lấp hố thành cầu)** và kiểm tra đường ngắm `LosRaycaster` bị chặn bởi `Smoke Cloud`.
- **Files to Create/Modify**:
  - `scripts/combat/elemental_matrix.gd`
  - `scripts/combat/chain_reaction_resolver.gd`
  - `scripts/combat/los_raycaster.gd`
  - `scripts/tests/test_elemental_matrix.gd`
- **Dependencies**: `P1-T1`, `P1-T2`
- **Concrete Definition of Done (DoD) / Verification Test**:
  - Kiểm thử tự động xác nhận: đánh `Lightning` vào 1 góc hồ `Shallow Water` hình chữ U giật chính xác toàn bộ đơn vị đứng trong vùng nước liên thông đúng 1 lần theo thứ tự khoảng cách Manhattan; đẩy quái vào dải `Sheet Ice` dài 4 ô khiến quái trượt suốt 4 ô rồi đập vào bức tường cuối dải nhận `+1 Slam DMG` + `Stagger`; vòng lặp phản ứng chéo Lửa-Dầu-Nước luôn hội tụ dưới `<= 16` bước.

### `P1-T4` — AI Ý Đồ Kẻ Địch Tất Định, 7 Họ `IntentPattern` & Lớp Hiển Thị Lưới `TelegraphOverlay3D`
- **Objective**: Xây dựng bộ chấm điểm chọn nước đi cho AI dùng `DeterministicRNG.combat_stream`, cài đặt đầy đủ 7 họ hành vi (`MELEE_CLEAVE`, `LINEAR_CHARGE`, `LOBBED_MORTAR`, `GRAPPLING_FORCE`, `ELEMENTAL_SEED`, `REACTIVE_STANCE`, `SUMMON_ANCHOR`) cùng hệ thống decal/mesh phẳng `TelegraphOverlay3D` hiển thị màu sắc, họa tiết viền, mũi tên hướng đẩy và số thứ tự `[1]..[N]`.
- **Files to Create/Modify**:
  - `scripts/combat/enemy_ai_controller.gd`
  - `scripts/combat/intent_executor.gd`
  - `scripts/hd2d/telegraph_overlay_3d.gd`
  - `scenes/actors/enemy_actor.tscn`
  - `data/enemies/sample_enemies.json` *(mở rộng lên 6 quái vật đại diện đủ các họ Intent)*
  - `data/i18n/translations.csv`
- **Dependencies**: `P1-T2`, `P1-T3`
- **Concrete Definition of Done (DoD) / Verification Test**:
  - Kiểm chứng quy tắc **Friendly Fire 100%**: khi người chơi đẩy `Ruin Beetle` (`LINEAR_CHARGE`) lệch sang hàng của `Conduit Wisp`, ở Bước 5 con bọ húc thẳng vào `Conduit Wisp` gây sát thương và đẩy văng đồng bọn.
  - Kiểm chứng sự khác biệt khóa tọa độ: đẩy quái `MELEE_CLEAVE` (`ACTOR_RELATIVE`) làm dịch chuyển ô nhắm theo vị trí mới của quái, trong khi đẩy quái `LOBBED_MORTAR` (`WORLD_CELL_LOCKED`) giữ nguyên tâm pháo tại ô mặt đất cũ (trừ khi quái bị `Stagger` hủy bắn).

### `P1-T5` — Đường Ống Xử Lý Lượt 6 Bước (`CombatTurnPipeline`) & Con Trỏ Đọc Bàn Cờ Không Dùng Chuột (`Tab`)
- **Objective**: Kết nối khép kín 6 bước xử lý lượt vào `TurnManager`, ghi băm hành động vào bộ tạo `turn_log_checksum`, và xây dựng trải nghiệm đọc chiến thuật Zero-Mouse: phím `Tab` (`target_next`) duyệt tuần tự từng kẻ địch làm nổi bật telegraph riêng lẻ, cùng `TacticalCursor` đọc công thức dự báo va chạm trên `TelegraphReadoutBar`.
- **Files to Create/Modify**:
  - `scripts/combat/combat_turn_pipeline.gd`
  - `scripts/autoload/turn_manager.gd`
  - `scripts/ui/tactical_cursor_controller.gd`
  - `scripts/ui/telegraph_readout_bar.gd`
  - `data/i18n/translations.csv`
- **Dependencies**: `P1-T3`, `P1-T4`
- **Concrete Definition of Done (DoD) / Verification Test**:
  - Chạy lại cùng một chuỗi phím đầu vào với cùng `run_seed` cho ra trạng thái bàn cờ, máu từng thực thể và mã `turn_log_checksum` trùng khớp tuyệt đối 100%.
  - Nhấn `Tab` duyệt mượt qua tất cả quái trên sân, làm mờ các vùng telegraph không được chọn và in đúng dòng dự báo kết quả nhân quả bằng khóa dịch `translations.csv` mà không sử dụng bất kỳ sự kiện chuột nào.

### `P1-T6` — Bộ 6 Kỹ Năng Chiến Thuật Khởi Đầu, Nhịp Điệu Hoạt Ảnh HD-2D & Cổng Kiểm Định `verify_phase1.py`
- **Objective**: Trang bị cho người chơi bộ 6 kỹ năng không gian mẫu (`1..6` / `JKL`: Đòn đẩy trượng, Tia sét dẫn nước, Bước nhảy `Vault`, Móc kéo cổ ngữ, Hạt giống băng trượt, Hoán vị `Swap`), đạo diễn hoạt ảnh Tween nhanh gọn (`< 180ms/step`, có thể nhấn phím bỏ qua hoạt ảnh tức thì cho người chơi tốc độ cao) và đóng gói scene `phase1_combat_arena.tscn`.
- **Files to Create/Modify**:
  - `scripts/combat/player_skill_kit.gd`
  - `scripts/hd2d/combat_tween_director.gd`
  - `scenes/main/phase1_combat_arena.tscn`
  - `tools/verify_phase1.py`
  - `data/i18n/translations.csv`
- **Dependencies**: `P1-T5`
- **Concrete Definition of Done (DoD) / Verification Test**:
  - Người chơi hoàn thành trọn vẹn một trận đấu 3 đợt quái trên `phase1_combat_arena.tscn` chỉ bằng bàn phím (`STANDARD_WASD` hoặc `VIM_HJKL`); thử tắt nóng cửa sổ ở giữa Lượt 4 rồi mở lại game khôi phục chính xác vị trí từng ô lửa, vũng nước, máu quái và telegraph đã khóa.
  - `python3 tools/verify_phase1.py` và `python3 tools/verify_phase0.py` đều pass với `exit code 0`.

---

## 4. Phase 2 — Trang Bị Phân Tầng (`T1–T10+`), Thế Giới Mở Rộng & Nhiệm Vụ Relic Archive (`P2-T1` .. `P2-T6`)

> **Mục tiêu Phase 2**: Biến lát cắt chiến đấu thành vòng lặp Meso & Macro có chiều sâu hàng trăm giờ: kho đồ `T1–T10+` mở rộng động từ không gian, sinh thế giới Overworld + Endless Archive Rifts và hệ thống sưu tầm Relic Archive.

### `P2-T1` — Bộ Sinh Trang Bị Phân Tầng (`T1–T10+`), Luật Tương Thích Rarity & Trạm Điều Phối `TacticalAffix`
- **Objective**: Cài đặt `LootGenerator` dùng `DeterministicRNG.loot_stream` tổ hợp `BaseItem + Tier (T1..T10+) + Rarity (Common..Mythic) + TacticalAffixes` tuân thủ nghiêm ngặt 5 Định luật Chống Cày Chỉ Số (khóa trần sát thương gốc `1–3 DMG`, loại trừ các cặp affix xung đột nguyên tố), cùng `AffixHookDispatcher` gắn trực tiếp vào Bước 2–4 của `CombatTurnPipeline`.
- **Files to Create/Modify**:
  - `scripts/items/item_instance.gd`
  - `scripts/items/loot_generator.gd`
  - `scripts/items/affix_hook_dispatcher.gd`
  - `data/items/items_catalog.json` *(25+ base items trải đều vũ khí, cổ vật tay phụ, áo choàng, bùa)*
  - `data/items/tactical_affixes.json` *(24+ spatial & elemental affixes chia theo Pool A..E)*
  - `data/i18n/translations.csv`
- **Dependencies**: `P1-T6`
- **Concrete Definition of Done (DoD) / Verification Test**:
  - Sinh thử tự động `10,000` vật phẩm từ `T1` đến `T10` qua script kiểm định: `0` vật phẩm vượt trần sát thương luật định (`<= 3 DMG` gốc), `0` vật phẩm mang 2 affix xung đột tag, và 100% affix (`affix_knockback_boost`, `affix_wall_rebound`, `affix_swap_on_hit`, `affix_wet_lightning_arc`, `affix_slide_ice_trail`, v.v.) kích hoạt đúng hiệu ứng không gian trong combat.

### `P2-T2` — Giao Diện Túi Đồ Bàn Phím, Thẻ So Sánh Động Từ Không Gian & Khảm Ngọc Cộng Hưởng
- **Objective**: Xây dựng `InventoryModal` điều hướng hoàn toàn bằng lưới phím `WASD`/`HJKL`, chuyển tab bằng `Q/E`, hiển thị hai thẻ so sánh song song làm nổi bật các **Spatial Verbs mới mở khóa** và cho phép gắn ngọc cổ ngữ vào khe `Rune Sockets` của trang bị `T3–T10+`.
- **Files to Create/Modify**:
  - `scripts/ui/inventory_modal.gd`
  - `scripts/ui/item_compare_card.gd`
  - `scenes/ui/inventory_modal.tscn`
  - `scripts/autoload/game_state.gd`
  - `data/i18n/translations.csv`
- **Dependencies**: `P2-T1`, `P0-T3`
- **Concrete Definition of Done (DoD) / Verification Test**:
  - Mở túi đồ bằng phím `I`, duyệt trang bị, lắp ngọc vào socket, thay đổi vũ khí và đóng bằng `Esc` hoàn toàn không cần chuột; `FocusGuard` luôn giữ khung chọn sáng rõ ngay cả khi lọc hoặc vứt bỏ vật phẩm cuối danh sách.

### `P2-T3` — Bộ Nạp Chunk Overworld Tất Định (`FastNoiseLite`) & Khâu Nối Khuôn Mẫu Di Tích (POI Stitching)
- **Objective**: Xây dựng trình sinh thế giới kết hợp địa hình tự nhiên theo hạt giống `FastNoiseLite` (4 quần xã: *Mossy Guildlands*, *Sunken Aqueducts*, *Ember Basalt Ruins*, *Frostglass Conservatory*) với thuật toán khâu nối các đấu trường chiến thuật POI thiết kế tay đảm bảo luôn có đường đi thông suốt 4 hướng (kiểm chứng bằng flood-fill connectivity).
- **Files to Create/Modify**:
  - `scripts/world/overworld_generator.gd`
  - `scripts/world/chunk_streamer_3d.gd`
  - `scripts/world/poi_stitcher.gd`
  - `data/world/biomes.json`
  - `data/world/poi_templates.json` *(20+ khuôn mẫu phòng câu đố chiến thuật đa dạng)*
  - `scenes/main/overworld_expedition.tscn`
- **Dependencies**: `P0-T1`, `P1-T6`
- **Concrete Definition of Done (DoD) / Verification Test**:
  - Cùng một chuỗi `run_seed` dựng lên các chunk `32x32` và vị trí POI giống hệt nhau trên Linux, Windows và HTML5.
  - Bộ kiểm tra đồ thị xác nhận 100% điểm xuất phát và cổng thoát POI trong `500` hạt giống ngẫu nhiên đều thông nhau hoàn toàn (không bao giờ sinh phòng kín khóa cứng người chơi).

### `P2-T4` — Hầm Ngục Vô Tận `Endless Archive Rifts`, Trạm Trích Xuất Waypoint & Độ Khó Chiều Ngang
- **Objective**: Cài đặt chế độ leo tháp sâu vô tận (`Floor 1 -> Floor 100+`) nơi mỗi tầng chọn tổ hợp địa hình hiểm trở và nhóm quái phối hợp vai trò theo ngân sách chiến thuật (`Tactical Threat Budget`), kèm trạm nghỉ **Archive Waypoint** mỗi 3 tầng cho phép gửi chiến lợi phẩm về kho Guild an toàn và tự động lưu gián đoạn.
- **Files to Create/Modify**:
  - `scripts/world/rift_floor_generator.gd`
  - `scripts/world/waypoint_extractor.gd`
  - `data/world/rift_modifiers.json`
  - `scenes/main/archive_rift_run.tscn`
  - `data/i18n/translations.csv`
- **Dependencies**: `P2-T1`, `P2-T3`
- **Concrete Definition of Done (DoD) / Verification Test**:
  - Chạy mô phỏng sinh liên tiếp từ `Floor 1` tới `Floor 60` dưới 200ms: bậc rơi trang bị tăng đúng lộ trình `T1 -> T10`, máu quái vẫn giữ nguyên trong khung số nguyên nhỏ (`2–10 HP`) nhưng mật độ ô tương tác và tổ hợp Elite tăng đúng thiết kế.

### `P2-T5` — Thư Viện Cổ Vật `Relic Archive Catalog` & Bộ Theo Dõi Thử Thách `Monster / Biome Mastery`
- **Objective**: Xây dựng cơ sở dữ liệu tiến trình dài hạn lắng nghe tín hiệu chiến đấu từ `EventBus` (ví dụ sự kiện quái chết do đập cột, chuỗi sét nước >= 3 mục tiêu, thu hồi cổ vật mới) để mở khóa mục từ trong `ArchiveCodexModal`, trao thưởng mảnh trang phục Paper-Doll, màu nhuộm và điểm danh vọng mở rộng Hideout.
- **Files to Create/Modify**:
  - `scripts/progression/relic_archive_manager.gd`
  - `scripts/progression/mastery_tracker.gd`
  - `scripts/ui/archive_codex_modal.gd`
  - `data/progression/relic_archive.json`
  - `data/progression/mastery_quests.json`
  - `data/i18n/translations.csv`
- **Dependencies**: `P2-T1`, `P2-T4`
- **Concrete Definition of Done (DoD) / Verification Test**:
  - Khi người chơi hiến tặng cổ vật đầu tiên hoặc hoàn thành mốc Mastery chiến thuật, hệ thống lập tức lưu trạng thái mở khóa vĩnh viễn vào hồ sơ мета-progression và hiển thị thông báo mở khóa cosmetic tương ứng qua `TranslationHelper.t()`.

### `P2-T6` — Nâng Cấp Tiện Ích `Guild Hall`, Bàn Khắc Cổ Ngữ `Runesmith` & Cổng Kiểm Định `verify_phase2.py`
- **Objective**: Hiện thực hóa các nâng cấp chiều ngang tại sảnh Guild (*Cartographer's Astrolabe*, *Runesmith Workbench* tách/khắc `TacticalAffix`, *Quartermaster's Rack*), hoàn thiện cơ chế phân tách tệp lưu Hồ sơ Vĩnh viễn (`profile_meta.json`) và Tệp lưu Lượt Thám Hiểm Đang Dở (`autosave.json`) kèm bộ kiểm định `verify_phase2.py`.
- **Files to Create/Modify**:
  - `scripts/progression/guild_hall_manager.gd`
  - `scripts/ui/runesmith_modal.gd`
  - `scripts/autoload/save_manager.gd`
  - `tools/verify_phase2.py`
  - `data/i18n/translations.csv`
- **Dependencies**: `P2-T2`, `P2-T5`
- **Concrete Definition of Done (DoD) / Verification Test**:
  - Khắc chuyển thành công 1 `TacticalAffix` từ vũ khí cũ sang vũ khí mới trên `RunesmithModal` bằng bàn phím; kết thúc hoặc bỏ dở chuyến đi Rift bảo toàn nguyên vẹn tiến trình `profile_meta.json`.
  - `python3 tools/verify_phase2.py` kiểm tra toàn bộ danh mục JSON vật phẩm/quái/nhiệm vụ, khóa `i18n` mới và tính toàn vẹn save đạt `exit code 0`.

---

## 5. Phase 3 — Tủ Đồ 9-Slot Cosmetics, Personal Corner Hideout & Cloudflare D1 Async (`P3-T1` .. `P3-T6`)

> **Mục tiêu Phase 3**: Đưa trụ cột ưu tiên số 1 về cảm xúc (**9-Slot Paper-Doll Cosmetics & Personal Corner Hideout**) lên tầm cao nhất và kết nối trực tuyến chi phí 0 VNĐ với **Cloudflare Workers + D1** cho Daily Seeded Runs, Hall of Fame và ghé thăm Hideout bất đồng bộ.

### `P3-T1` — Mở Rộng Đầy Đủ 9-Slot Paper-Doll (`aura_vfx`, `pet`, `title_frame`) & Bộ Đạo Diễn Spritesheet 4 Hướng
- **Objective**: Nâng cấp `PaperDollRig` từ 6 lớp cơ bản lên đủ **9 khe ngoại hình** (`body`, `hair`, `hat`, `armor`, `cloak_wings`, `weapon`, `aura_vfx`, `pet`, `title_frame`), hỗ trợ cắt khung hoạt ảnh chuẩn lưới 4 hàng hướng (`S/W/E/N`) $\times$ 4 cột trạng thái (`idle`, `walk`, `action`, `hit`), tự động đảo chiều sâu Z của `cloak_wings` khi nhân vật quay lưng hướng Bắc, và thêm thực thể thú cưng `PetFollower3D` đi nối đuôi.
- **Files to Create/Modify**:
  - `scripts/hd2d/paper_doll_rig.gd`
  - `scripts/hd2d/pet_follower_3d.gd`
  - `scripts/ui/title_frame_badge.gd`
  - `scenes/actors/paper_doll_actor.tscn`
  - `data/cosmetics/cosmetics_catalog.json` *(45+ món ngoại hình trải đều cả 9 slot)*
  - `tools/generate_placeholders.py` *(hỗ trợ xuất lưới spritesheet 4x4 cho 9 slot & pet `32x32`)*
- **Dependencies**: `P0-T4`, `P2-T5`
- **Concrete Definition of Done (DoD) / Verification Test**:
  - Nhân vật xoay đủ 4 hướng không bao giờ xảy ra lỗi chồng lớp Z-fighting giữa tóc, mũ và áo choàng; `PetFollower3D` lẽo đẽo bước theo ô vừa rời đi của chủ nhân trong Hideout/Exploration và tự động thu gọn không cản trở ô lưới khi vào `TACTICAL_COMBAT`.

### `P3-T2` — Tủ Đồ `Wardrobe Transmog`, 5 Bộ Phối Lưu Sẵn & Phòng Thử Bảng Màu Nhuộm 4 Chất Liệu
- **Objective**: Xây dựng giao diện `WardrobeModal` tách biệt hoàn toàn ngoại hình hiển thị khỏi trang bị chiến đấu, cho phép lưu 5 bộ phối đồ nhanh (`Outfit Presets 1..5`), áp màu nhuộm độc lập cho từng món hoặc đồng bộ toàn thân qua 4 bậc chất liệu shader (`matte`, `metallic`, `glow`, `celestial`) với khung xem trước xoay nhân vật 3D trực tiếp bằng bàn phím.
- **Files to Create/Modify**:
  - `scripts/ui/wardrobe_modal.gd`
  - `scripts/cosmetics/transmog_profile.gd`
  - `scenes/ui/wardrobe_modal.tscn`
  - `assets/shaders/paper_doll_dye.gdshader`
  - `data/cosmetics/dye_palettes.json` *(20+ bảng màu nhuộm mở khóa từ Mastery/Archive/Daily)*
  - `data/i18n/translations.csv`
- **Dependencies**: `P3-T1`
- **Concrete Definition of Done (DoD) / Verification Test**:
  - Thay vũ khí chiến đấu mới trong túi đồ giữ nguyên 100% cây trượng ngoại hình đã khóa trong `TransmogProfile`; chuyển đổi giữa 5 bộ Outfit Preset cập nhật tức thì cả nhân vật trên sân lẫn dữ liệu `PlayerShowcasePayload`.

### `P3-T3` — Không Gian `Personal Corner Hideout` (`12x12` lên `24x24`) & Chế Độ Xây Dựng Bàn Phím (`HIDEOUT_BUILD`)
- **Objective**: Dựng căn phòng riêng tư ấm cúng của người chơi trong Guild hỗ trợ mở rộng kích thước lưới theo 4 cấp danh vọng (`12x12 -> 16x16 -> 20x20 -> 24x24`) và chế độ xây dựng 100% bàn phím: di chuyển ô đặt đồ bằng `WASD`/`HJKL`, xoay hướng `90°` bằng `R`, kiểm tra va chạm phân lớp (`Floor Rug`, `Solid Furniture`, `Wall Decor`, `Warm Light`) và thu hồi về kho.
- **Files to Create/Modify**:
  - `scripts/hideout/hideout_grid_manager.gd`
  - `scripts/hideout/hideout_build_cursor.gd`
  - `scripts/ui/hideout_catalog_bar.gd`
  - `data/hideout/furniture_catalog.json` *(30+ món nội thất thư viện, lò sưởi, thảm, đèn lồng, kệ sách)*
  - `scenes/main/personal_hideout.tscn`
  - `data/i18n/translations.csv`
- **Dependencies**: `P0-T5`, `P2-T6`
- **Concrete Definition of Done (DoD) / Verification Test**:
  - Bật chế độ `HIDEOUT_BUILD` bằng phím `B`, đặt thảm trải sàn dưới bàn gỗ, treo đèn lồng tường tỏa sáng `OmniLight3D` ấm áp, xoay ghế 4 hướng và lưu bố cục xuống `user://saves/hideout.json` không gặp lỗi kẹt lối đi cửa chính.

### `P3-T4` — Bệ Trưng Bày Cổ Vật `RelicPedestal3D`, Ma-nơ-canh `TrophyMannequin3D` & Trình Nén Snapshot `< 4 KB`
- **Objective**: Hiện thực hóa hai công trình trưng bày danh giá nhất trong Hideout: `RelicPedestal3D` đặt cổ vật thực tế đã mở khóa trong Archive (kèm bảng ghi chú lịch sử khi nhấn `Enter`) và `TrophyMannequin3D` dựng tượng `PaperDollActor` mặc bất kỳ bộ trang phục + bảng màu nhuộm nào của chủ phòng; đồng thời viết bộ tuần tự hóa `HideoutSerializer` kiểm tra kích thước JSON nghiêm ngặt `< 4096 bytes`.
- **Files to Create/Modify**:
  - `scripts/hideout/relic_pedestal_3d.gd`
  - `scripts/hideout/trophy_mannequin_3d.gd`
  - `scripts/hideout/hideout_serializer.gd`
  - `scenes/hideout/relic_pedestal.tscn`
  - `scenes/hideout/trophy_mannequin.tscn`
- **Dependencies**: `P3-T2`, `P3-T3`
- **Concrete Definition of Done (DoD) / Verification Test**:
  - Căn phòng tối đa `24x24` đặt kín `80` món nội thất, `12` Relic Pedestals và `6` Trophy Mannequins đủ 9-slot được `HideoutSerializer` xuất ra chuỗi UTF-8 JSON hợp lệ khớp `default_hideout.json` với dung lượng đo thực tế `< 3.6 KB`.

### `P3-T5` — Kết Nối Thực Thi Cloudflare Workers + D1, Định Danh Ẩn Danh & Đường Ống Daily Seeded Run
- **Objective**: Hoàn thiện luồng xác thực thiết bị ẩn danh không cần email (`player_id` + `device_token_hash` SHA-256 + mã khôi phục văn phòng tùy chọn), màn hình nhận hạt giống toàn cầu mỗi ngày `GET /api/v1/daily`, bộ ghi chuỗi băm chống gian lận `TurnChecksumLogger` trong suốt ván Daily Run và nộp kết quả kèm ngoại hình Paper-Doll qua `POST /api/v1/runs/submit` (hỗ trợ xếp hàng gửi bù khi mất mạng).
- **Files to Create/Modify**:
  - `backend/cloudflare/worker_api.ts`
  - `backend/cloudflare/schema.sql`
  - `scripts/autoload/async_client.gd`
  - `scripts/combat/turn_checksum_logger.gd`
  - `scripts/ui/daily_run_terminal_modal.gd`
  - `data/i18n/translations.csv`
- **Dependencies**: `P0-T6`, `P2-T4`
- **Concrete Definition of Done (DoD) / Verification Test**:
  - Chạy kiểm thử tích hợp end-to-end với Worker cục bộ / D1 SQLite: đăng ký thiết bị ẩn danh, tải Daily Seed, hoàn thành ván chơi nộp điểm hợp lệ nhận HTTP `200 OK`, trong khi payload giả mạo số lượt âm, vượt `4 KB` hoặc sai `turn_log_checksum` bị Worker từ chối ngay với HTTP `400/403`.

### `P3-T6` — Sảnh Danh Vọng `Hall of Fame` Dựng Tượng Paper-Doll, Thăm Hideout Qua `share_code` & Cozy Commendation
- **Objective**: Xây dựng sảnh triển lãm `HallOfFameGallery` tự động dựng tượng `PaperDollActor` 3D mặc đúng bộ đồ và màu nhuộm của Top người chơi từ `GET /api/v1/leaderboard`; cho phép nhập `share_code` (hoặc nhấn `Enter` từ tượng bảng xếp hạng) để tải `GET /api/v1/hideout/:share_code`, đi bộ tham quan phòng bạn bè và gửi tặng huy hiệu `POST /api/v1/hideout/:share_code/commend`.
- **Files to Create/Modify**:
  - `scripts/hideout/async_visitor_controller.gd`
  - `scripts/ui/hall_of_fame_modal.gd`
  - `scripts/ui/hideout_visit_hud.gd`
  - `scenes/main/hall_of_fame_gallery.tscn`
  - `tools/verify_phase3.py`
  - `data/i18n/translations.csv`
- **Dependencies**: `P3-T4`, `P3-T5`
- **Concrete Definition of Done (DoD) / Verification Test**:
  - Xuất bản Hideout nhận mã `share_code`, mở chế độ khách thăm nạp đúng vị trí từng món nội thất, đọc được biển tên cổ vật trên Pedestal của chủ nhà, gửi `1` Cozy Commendation thành công (lần bấm thứ 2 trong cùng ngày bị giới hạn lịch sự `1/day` tại cả client lẫn bảng `hideout_commendations` trên D1).
  - `python3 tools/verify_phase3.py` đạt `exit code 0`.

---

## 6. Phase 4 — Thay Thế Tranh Vẽ Tay, Âm Thanh Văn Phòng, Cân Bằng Prestige & Phát Hành v1.0 (`P4-T1` .. `P4-T6`)

> **Mục tiêu Phase 4**: Nâng tầm thẩm mỹ nghệ thuật cuối cùng mà không sửa logic code, tối ưu hiệu năng 60 FPS tuyệt đối trên trình duyệt HTML5 Single-Threaded và kích hoạt dây chuyền phát hành công khai lên **itch.io** cùng **Cloudflare Pages**.

### `P4-T1` — Thay Thế Tranh Pixel Art Vẽ Tay Zero-Code-Edit (`64x64` & `32x32`) & Công Cụ Kiểm Toán Mặt Nạ Màu
- **Objective**: Viết công cụ kiểm toán tự động `audit_sprite_contract.py` kiểm tra độ phân giải khung, khoảng hở chân đáy-giữa (`y = 63`), độ sạch kênh mặt nạ nhuộm R/G/B và độ sắc nét alpha; thực hiện chép đè bộ tranh vẽ tay pixel art hoàn chỉnh cho nhân vật 9-slot, quái vật, tile 4 quần xã và nội thất Hideout theo đúng tên tệp hợp đồng `04_SPRITE_SHADER_CONTRACT.md`.
- **Files to Create/Modify**:
  - `tools/audit_sprite_contract.py`
  - `assets/sprites/placeholders/*.png` *(hoặc ánh xạ tài nguyên chính thức trong `ResourceRegistry` giữ nguyên 100% ID)*
  - `.gitattributes`
- **Dependencies**: `P3-T1`, `P3-T3`
- **Concrete Definition of Done (DoD) / Verification Test**:
  - `python3 tools/audit_sprite_contract.py` xác nhận 100% tệp PNG đúng bội số `64x64` / `32x32`, không có pixel viền bán trong suốt gây răng cưa dưới `ALPHA_CUT_OPAQUE_PREPASS`, và toàn bộ 20+ bảng màu nhuộm `DyePalette` lên màu chuẩn xác không cần sửa 1 dòng mã `.gd`.

### `P4-T2` — Đánh Bóng Ánh Sáng HD-2D Theo Quần Xã & Tối Ưu Ngân Sách VFX Trên `gl_compatibility`
- **Objective**: Tinh chỉnh bảng màu môi trường `WorldEnvironment` riêng cho từng quần xã và thời khắc trong Hideout, thêm hạt bụi nắng thư viện nhẹ (`CPUParticles3D` / mesh particles tương thích hoàn hảo với WebGL2 `gl_compatibility`), mặt nước gợn sóng cổ điển và phản hồi rung camera vi mô (`micro screen-shake` có thể tắt trong cài đặt).
- **Files to Create/Modify**:
  - `scripts/hd2d/biome_lighting_director.gd`
  - `scenes/vfx/elemental_burst_vfx.tscn`
  - `scenes/vfx/cozy_dust_motes.tscn`
  - `assets/shaders/water_ripple_compat.gdshader`
- **Dependencies**: `P4-T1`
- **Concrete Definition of Done (DoD) / Verification Test**:
  - Tổng số draw calls trong trận đấu đông nhất (8 quái + hiệu ứng chuỗi Sét-Nước + bóng đổ 3D) luôn giữ dưới `< 150 draw calls` và `0` lỗi biên dịch shader trên WebGL2 (`gl_compatibility`).

### `P4-T3` — Hệ Thống Âm Thanh Cozy Văn Phòng & Phím Tắt Tắt Tiếng Tức Thì (`M` — Desk Stealth Mute)
- **Objective**: Xây dựng `AudioDirector` quản lý âm thanh phản hồi chiến thuật giòn giã (tiếng bước chân trên đá/nước, tiếng cột đá sập, tiếng lật trang sách Archive) cùng nhạc nền lo-fi fantasy êm dịu; trang bị phím tắt văn phòng **`M` (`action_toggle_mute`)** tắt/bật 100% âm thanh toàn cục ngay lập tức ở mọi màn hình (mặc định lưu trạng thái Mute vào cài đặt để lần sau mở game tại công ty không bao giờ phát tiếng bất ngờ!).
- **Files to Create/Modify**:
  - `scripts/autoload/audio_director.gd`
  - `project.godot`
  - `scripts/autoload/input_manager.gd`
  - `scripts/ui/pause_modal.gd`
  - `scripts/ui/hud_overlay.gd`
  - `data/i18n/translations.csv`
- **Dependencies**: `P0-T3`, `P3-T6`
- **Concrete Definition of Done (DoD) / Verification Test**:
  - Nhấn `M` đưa bus `Master` về trạng thái câm tuyệt đối trong `< 1 frame`, hiển thị biểu tượng `[Muted]` tinh tế trên HUD và ghi nhớ trạng thái này qua các lần tải lại trang trình duyệt HTML5.

### `P4-T4` — Chế Độ Thử Thách `Archive Resonance Prestige (Heat 1..10)` & Mô Phỏng Cân Bằng Chiến Đấu Tự Động
- **Objective**: Cài đặt bảng chọn 10 bậc biến số chiến thuật `Resonance Depth` cho người chơi kỳ cựu (thưởng khung danh hiệu và bảng màu `celestial`), đồng thời viết trình mô phỏng chiến đấu không giao diện `simulate_combat_balance.py` kiểm chứng toán học toàn bộ kho đồ `T1–T10+` và các tổ hợp quái vật.
- **Files to Create/Modify**:
  - `scripts/progression/resonance_prestige_modifier.gd`
  - `scripts/ui/prestige_selector_modal.gd`
  - `data/progression/prestige_tiers.json`
  - `tools/simulate_combat_balance.py`
  - `data/i18n/translations.csv`
- **Dependencies**: `P2-T4`, `P3-T5`
- **Concrete Definition of Done (DoD) / Verification Test**:
  - `python3 tools/simulate_combat_balance.py` xác nhận 100% quái và trang bị tuân thủ 5 Định luật Chống Cày Chỉ Số, không tồn tại tổ hợp affix nào tạo vòng lặp hành động vô hạn hoặc làm tràn số sát thương ngoài biên thiết kế.

### `P4-T5` — Gia Cố Bản Xuất HTML5 Single-Threaded, Độ Bền Lưu Trữ IndexedDB & Đạt Chuẩn 60 FPS
- **Objective**: Tạo khung trang HTML nhúng nhẹ, tự động lấy focus bàn phím vào khung canvas Godot ngay khi mở trên itch.io (không bắt người chơi phải click chuột liên tục mới nhận phím!), đồng bộ lệnh `FS.syncfs()` an toàn cho IndexedDB trên trình duyệt sau mỗi lượt `autosave.json`, và viết cổng kiểm tra bản build cuối `verify_release_build.py`.
- **Files to Create/Modify**:
  - `web/cozy_shell_template.html`
  - `scripts/autoload/save_manager.gd`
  - `export_presets.cfg.example`
  - `tools/verify_release_build.py`
- **Dependencies**: `P4-T2`, `P4-T3`, `P4-T4`
- **Concrete Definition of Done (DoD) / Verification Test**:
  - Bản xuất Web chạy ở chế độ Single-Threaded (`SharedArrayBuffer` bị tắt hoàn toàn) đạt ổn định `60 FPS`, bộ nhớ WASM `< 256 MB`, tải lại tab trình duyệt (`F5`) khôi phục nguyên vẹn lượt đi vừa thực hiện từ IndexedDB.

### `P4-T6` — Kích Hoạt Đường Ống Phát Hành Tự Động v1.0 (itch.io Butler + Cloudflare Pages + D1 Production)
- **Objective**: Hoàn tất tập lệnh migration phiên bản cho Cloudflare D1 production, khóa quy trình GitHub Actions tự động chạy toàn bộ chuỗi `verify_phase0..release` trước khi đóng gói bản HTML5 + Windows + Linux đẩy lên **itch.io** qua `butler` và đồng bộ bản gương lên **Cloudflare Pages** khi gắn thẻ `v1.0.0`.
- **Files to Create/Modify**:
  - `.github/workflows/export_and_deploy.yml`
  - `backend/cloudflare/migrations/0001_production_v1.sql`
  - `README.md`
  - `CHANGELOG.md`
- **Dependencies**: `P3-T6`, `P4-T5`
- **Concrete Definition of Done (DoD) / Verification Test**:
  - Đẩy tag phát hành kích hoạt workflow `.github/workflows/export_and_deploy.yml` xanh 100% cả 2 job (`verify` và `export-and-publish`); bản Web trên itch.io embed và Cloudflare Pages kết nối thông suốt tới API Cloudflare Workers + D1 với chi phí hạ tầng duy trì đúng **0 VNĐ/tháng**.

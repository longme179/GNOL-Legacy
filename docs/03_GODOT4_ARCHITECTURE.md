# 03 — Kiến Trúc Kỹ Thuật Godot 4.3, HD-2D Scene Tree & Zero-Mouse UX

> **Tài liệu:** `docs/03_GODOT4_ARCHITECTURE.md`  
> **Dự án:** **GNOL Legacy** — *Cozy Fantasy Adventurer's Guild & Relic Archive*  
> **Liên kết chéo:** [MAX_MASTER_PLAN.md](./MAX_MASTER_PLAN.md) | [01_GDD_CORE.md](./01_GDD_CORE.md) | [02_DATA_SCHEMAS.md](./02_DATA_SCHEMAS.md) | [04_SPRITE_SHADER_CONTRACT.md](./04_SPRITE_SHADER_CONTRACT.md) | [05_ASYNC_BACKEND_CICD.md](./05_ASYNC_BACKEND_CICD.md) | [07_VIBECODING_GUARDRAILS.md](./07_VIBECODING_GUARDRAILS.md)

---

## 1. Triết Lý Kiến Trúc Cốt Lõi (Architectural Principles)

Kiến trúc client của **GNOL Legacy** được thiết kế xoay quanh 4 ràng buộc thực tế của bối cảnh chơi tại bàn làm việc văn phòng (*Office Desk Context*) và quy trình phát triển độc lập bằng AI (*Solo AI Vibecoding*):

1. **Web-First & Desktop Parity (`gl_compatibility`)**: Sử dụng Godot 4.3+ với renderer `gl_compatibility` (OpenGL ES 3.0 / WebGL 2.0) ở chế độ **HTML5 Single-Threaded** (`variant/thread_support=false` / `threads/enabled=false`). Bản Web chạy mượt ngay trong iframe tiêu chuẩn của **itch.io** hoặc **Cloudflare Pages** mà không phụ thuộc vào `SharedArrayBuffer` hay header `Cross-Origin-Embedder-Policy`, đồng thời giữ đồng nhất thị giác 100% với bản `Linux/X11` và `Windows Desktop`.
2. **Instant Interruptibility (Atomic Turn-by-Turn Persistence)**: Mọi lượt đi (`Turn`) kết thúc bằng một thao tác ghi nguyên tử (`autosave.tmp` $\rightarrow$ `autosave.json`). Người chơi có thể `Esc` để đóng băng ngay lập tức, `Alt+Tab`, hoặc tắt trình duyệt/cửa sổ bất kỳ giây nào mà không mất dù chỉ 1 nước đi.
3. **100% Keyboard-Only (Zero-Mouse Invariant)**: Chuột bị loại bỏ hoàn toàn khỏi vòng lặp tương tác. Mọi hành động di chuyển, nhắm kỹ năng chiến thuật, kiểm tra `Telegraphed Intent`, điều hướng menu và xây dựng `Personal Corner Hideout` đều vận hành trọn vẹn qua bàn phím với hai preset chuyển nóng (`F3`): `STANDARD_WASD` và `VIM_HJKL`.
4. **Decoupled Signal-Driven Modules**: Tách bạch tuyệt đối giữa **State/Logic** (`GameState`, `TurnManager`, `DeterministicRNG`) và **View/Presentation** (`PaperDollRig`, `HD2DCameraRig`, `HUDOverlay`, `PauseModal`) thông qua `EventBus`. Không một script giao diện nào được phép ghi trực tiếp vào state trận đấu.

---

## 2. Cấu Trúc Thư Mục Repository & Chiến Lược Git / Git LFS

### 2.1 Bản Đồ Cây Thư Mục Chuẩn (Repository Blueprint)

```text
GNOL-legacy/
├── project.godot                     # Godot 4.3+ config_version=5, gl_compatibility, 7 Autoloads
├── export_presets.cfg.example        # Mẫu cấu hình export Web (Single-Threaded), Linux/X11, Windows
├── .gitignore                        # Loại bỏ .godot/, .import/, builds/, export_presets.cfg, secrets
├── .gitattributes                    # Chuẩn hóa LF cho text/scenes + cấu hình Git LFS cho binary cuối
├── README.md                         # Hướng dẫn khởi chạy nhanh & bảng điều khiển bàn phím
├── .github/
│   └── workflows/
│       └── export_and_deploy.yml     # CI kiểm định verify_phase0.py + build tự động đẩy itch.io / Pages
├── docs/                             # Bộ 9 tài liệu thiết kế & kiến trúc chuẩn (Single Source of Truth)
│   ├── DRAFT_PLAN.md
│   ├── MAX_MASTER_PLAN.md
│   ├── 01_GDD_CORE.md
│   ├── 02_DATA_SCHEMAS.md
│   ├── 03_GODOT4_ARCHITECTURE.md
│   ├── 04_SPRITE_SHADER_CONTRACT.md
│   ├── 05_ASYNC_BACKEND_CICD.md
│   ├── 06_IMPLEMENTATION_ROADMAP.md
│   └── 07_VIBECODING_GUARDRAILS.md
├── data/                             # Dữ liệu tĩnh tách rời khỏi logic (Data-Driven Catalogs)
│   ├── i18n/
│   │   └── translations.csv          # Bảng chuỗi đa ngôn ngữ chuẩn Godot (keys,en) nạp ngay từ boot
│   ├── items/
│   │   └── sample_items.json         # Vũ khí, trang bị T1..T10 và Tactical Affixes
│   ├── enemies/
│   │   └── sample_enemies.json       # Quái vật và mẫu IntentPattern (telegraph, displacement)
│   ├── cosmetics/
│   │   └── sample_cosmetics.json     # Danh mục lớp Paper-Doll & bảng màu DyePalette
│   └── hideout/
│       └── default_hideout.json      # Bố cục phòng căn cứ mặc định (< 4 KB JSON)
├── assets/
│   ├── shaders/
│   │   └── paper_doll_dye.gdshader   # Spatial shader đổi màu 3 kênh RGB + hiệu ứng chất liệu
│   ├── sprites/
│   │   └── placeholders/             # PNG pixel-art sinh tự động (64x64 nhân vật, 32x32 ô địa hình)
│   └── art_final/                    # (Phase 2+) Art vẽ tay đè trực tiếp theo hợp đồng đặt tên
├── scripts/
│   ├── autoload/                     # 7 Singleton toàn cục nạp theo thứ tự cố định
│   │   ├── event_bus.gd
│   │   ├── game_state.gd
│   │   ├── input_manager.gd
│   │   ├── turn_manager.gd
│   │   ├── save_manager.gd
│   │   ├── translation_helper.gd
│   │   └── async_client.gd
│   ├── core/                         # Thư viện thuần thuật toán (extends RefCounted, không phụ thuộc Scene)
│   │   ├── grid_coords.gd
│   │   ├── deterministic_rng.gd
│   │   └── resource_registry.gd
│   ├── hd2d/                         # Điều khiển không gian 3D, Camera, Paper-Doll Rig & Grid Actor
│   │   ├── paper_doll_rig.gd
│   │   ├── hd2d_camera_rig.gd
│   │   └── grid_actor_controller.gd
│   └── ui/                           # Hệ thống UI bàn phím 100%, FocusGuard, HUD & Modal
│       ├── focus_guard.gd
│       ├── hud_overlay.gd
│       └── pause_modal.gd
├── scenes/
│   ├── actors/
│   │   └── paper_doll_actor.tscn     # Prefab nhân vật HD-2D nhiều lớp Sprite3D
│   └── main/
│       └── phase0_sandbox.tscn       # Scene chính kiểm chứng vòng lặp Phase 0 (12x12 Arena)
├── backend/
│   └── cloudflare/                   # Hạ tầng Async 0 VND trên Cloudflare Workers + D1 SQLite
│       ├── schema.sql
│       ├── worker_api.ts
│       └── wrangler.toml.example
└── tools/
    ├── generate_placeholders.py      # Sinh PNG placeholder đúng chuẩn pixel/pivot bằng Python thuần
    └── verify_phase0.py              # Bộ kiểm thử tích hợp tự động 6 tầng cho CI & local
```

### 2.2 Chiến Lược `.gitignore`, `.gitattributes` & Git LFS

Để giữ lịch sử Git nhẹ, sạch xung đột merge trên `.tscn` và thân thiện với AI agent:

- **Chuẩn hóa dòng kết thúc (`eol=lf`)**: Toàn bộ tệp văn bản Godot (`.gd`, `.tscn`, `.tres`, `.gdshader`, `.cfg`), dữ liệu (`.json`, `.csv`, `.sql`) và mã nguồn phụ trợ (`.py`, `.ts`, `.md`) bắt buộc ép `text=auto eol=lf` trong `.gitattributes`.
- **Không commit thư mục sinh tự động**: `.godot/`, `.import/`, `builds/`, `.wrangler/`, `.dev.vars`, và `export_presets.cfg` (chỉ giữ `export_presets.cfg.example` trong Git để tránh lộ khóa ký hoặc đường dẫn cục bộ).
- **Phân tầng nhị phân & Git LFS**:
  - Ở **Phase 0–1**, các tệp `assets/sprites/placeholders/*.png` có kích thước cực nhỏ (`< 2 KB`/tệp, sinh từ `tools/generate_placeholders.py`) nên lưu trực tiếp trên Git thường để mọi clone mới hoặc runner CI chạy được ngay không tốn băng thông LFS.
  - Từ **Phase 2+**, khi đưa spritesheet vẽ tay độ phân giải cao và âm thanh `.ogg`/`.wav` vào `assets/art_final/**` và `assets/audio/**`, kích hoạt quy tắc Git LFS đã khai báo sẵn trong `.gitattributes` để giữ kích thước `.git` cốt lõi luôn dưới `50 MB`.

---

## 3. Phân Cấp HD-2D Scene Tree & Toán Học Không Gian

### 3.1 Quy Ước Hệ Tọa Độ Lưới Chiến Thuật (`GridCoords`)

Toàn bộ thế giới **GNOL Legacy** tuân thủ hệ quy chiếu mét chuẩn trong không gian 3D của Godot:

| Thông số | Giá trị khóa cứng | Ý nghĩa kỹ thuật |
| :--- | :--- | :--- |
| `GridCoords.TILE_SIZE` | `1.0` (`1.0m x 1.0m`) | Kích thước 1 ô chiến thuật trên mặt phẳng ngang **XZ** (`Y` là trục cao độ). |
| `GridCoords.PIXEL_SIZE` | `0.03125` (`1.0 / 32.0`) | Mật độ texel đồng nhất: `32 px = 1.0m` thế giới thực. |
| Tâm ô `(x, z)` | `Vector3(x * 1.0, y, z * 1.0)` | Hàm `GridCoords.cell_to_world(Vector2i(x, z), y)` đặt tâm ô ngay tại tọa độ nguyên. |
| Vector 4 hướng | `N(0,-1)`, `S(0,1)`, `W(-1,0)`, `E(1,0)` | `Z` âm hướng về phía Bắc (xa camera), `Z` dương hướng về phía Nam (gần camera). |
| Khung Sprite nhân vật | `64x64 px` (`2.0m x 2.0m`) | `centered = true`, `offset = Vector2(0, 32)` để gót chân chạm đúng mặt sàn `Y = 0.0`. |

### 3.2 Cây Phân Cấp Scene Chuẩn (Canonical HD-2D Scene Tree)

```text
Phase0Sandbox (Node3D)                         # Root scene (scenes/main/phase0_sandbox.tscn)
├── WorldEnvironment                           # ACES/Filmic tonemap, warm ambient, nhẹ glow ấm
├── DirectionalLight3D                         # Góc nắng nghiêng ấm, shadow_enabled = true (2048px)
├── ArenaGridRoot (Node3D)                     # Chứa sàn chiến thuật & vật cản 3D/billboard
│   ├── FloorTiles (Node3D / MultiMesh / GridMap)  # Các ô 1.0m x 1.0m (Stone, Moss, Shallow Water)
│   ├── Obstacles (Node3D)                     # Cracked Ruin Pillars đổ bóng thật xuống sàn
│   └── TelegraphOverlay (Node3D)              # (Phase 1+) Hiển thị vùng đe dọa & mũi tên va chạm
├── ActorsRoot (Node3D)
│   └── PlayerActor (Node3D)                   # scenes/actors/paper_doll_actor.tscn + grid_actor_controller.gd
│       └── PaperDollRig (Node3D)              # scripts/hd2d/paper_doll_rig.gd
│           ├── LayerCloakBack (Sprite3D)      # Z = -0.006m | ShaderMaterial(paper_doll_dye.gdshader)
│           ├── LayerBody (Sprite3D)           # Z =  0.000m | Gốc neo hình thể & màu da
│           ├── LayerArmor (Sprite3D)          # Z = +0.002m | Trang phục Hội / Giáp di vật
│           ├── LayerHair (Sprite3D)           # Z = +0.004m | Tóc nhân vật
│           ├── LayerHat (Sprite3D)            # Z = +0.006m | Mũ / Vương miện / Phụ kiện đầu
│           ├── LayerWeapon (Sprite3D)         # Z = +0.008m | Trượng cổ vật / Vũ khí chiến thuật
│           ├── LayerAuraVfx (Sprite3D)        # Z = +0.010m | Hào quang danh hiệu / hiệu ứng nguyên tố
│           └── LayerPetCompanion (Sprite3D)   # Offset cạnh bên | Thú cưng đi kèm (cosmetic slot #8)
├── HD2DCameraRig (Node3D)                     # scripts/hd2d/hd2d_camera_rig.gd (bám mượt trên mặt XZ)
│   └── Camera3D                               # Pitch = -38.0°, FOV = 35.0°, Offset = (0, 7.5, 9.5)
└── UILayer (CanvasLayer)                      # Tách biệt hoàn toàn khỏi biến dạng phối cảnh 3D
    ├── FocusGuard (Node)                      # scripts/ui/focus_guard.gd (bảo vệ focus bàn phím 100%)
    ├── HUDOverlay (Control)                   # scripts/ui/hud_overlay.gd (Turn, Cell, Keys, Dye, Save)
    └── PauseModal (Control)                   # scripts/ui/pause_modal.gd (PROCESS_MODE_ALWAYS, Esc)
```

### 3.3 Thông Số Quang Học Camera, Ánh Sáng & `Sprite3D`

- **Camera3D Diorama**: Đặt góc nghiêng `rotation_degrees.x = -38.0` với `fov = 35.0` và khoảng lùi `Vector3(0.0, 7.5, 9.5)` tính từ tâm nhân vật. Tiêu cự hẹp `35°` giảm méo phối cảnh ở rìa màn hình, giữ các ô lưới vuông vức dễ đọc quỹ đạo `Push`/`Pull` như bàn cờ diorama của *Octopath Traveler* kết hợp độ rõ chiến thuật của *Into the Breach*.
- **Cấu hình `Sprite3D` Paper-Doll (8 lớp)**:
  - `pixel_size = 0.03125`, `texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST`.
  - `alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS` (hoặc `render_mode depth_prepass_alpha` trong `paper_doll_dye.gdshader`) kết hợp `cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON` để nhân vật 2D nhận sáng và **đổ bóng 3D sắc nét xuống mặt sàn theo hướng đèn `DirectionalLight3D`**.
  - Khoảng tách trục `Z` cục bộ `0.002m` mỗi lớp ngăn hoàn toàn hiện tượng *Z-fighting* trên bộ đệm chiều sâu 16/24-bit của WebGL 2.0 mà không tạo độ lệch thị sai có thể nhận biết bằng mắt thường.

---

## 4. Kiến Trúc 7 Autoloads & Hợp Đồng Tín Hiệu `EventBus`

### 4.1 Thứ Tự Khởi Tạo Autoload Trong `project.godot`

Thứ tự khai báo trong `[autoload]` là **bất biến** vì Godot thực thi `_ready()` từ trên xuống dưới trước khi nạp `run/main_scene`:

| Thứ tự | Tên Singleton | Đường dẫn Script | `process_mode` | Trách nhiệm duy nhất (Single Responsibility) |
| :---: | :--- | :--- | :--- | :--- |
| 1 | `EventBus` | `res://scripts/autoload/event_bus.gd` | `INHERIT` | Trạm trung chuyển `signal` toàn cục, 0 state, 0 logic. |
| 2 | `GameState` | `res://scripts/autoload/game_state.gd` | `INHERIT` | Nguồn sự thật duy nhất của phiên chơi + tuần tự hóa snapshot `Dictionary`. |
| 3 | `InputManager` | `res://scripts/autoload/input_manager.gd` | `ALWAYS` | Đăng ký động `InputMap`, chuyển đổi `STANDARD_WASD` $\leftrightarrow$ `VIM_HJKL`, ẩn trỏ chuột. |
| 4 | `TurnManager` | `res://scripts/autoload/turn_manager.gd` | `ALWAYS` | Điều phối vòng đời lượt đi tất định, quản lý trạng thái `paused` của `SceneTree`. |
| 5 | `SaveManager` | `res://scripts/autoload/save_manager.gd` | `ALWAYS` | Ghi nguyên tử `.tmp` $\rightarrow$ `.json` cuối mỗi lượt & tự khôi phục khi khởi động. |
| 6 | `TranslationHelper` | `res://scripts/autoload/translation_helper.gd` | `INHERIT` | Đọc trực tiếp `translations.csv` ngay lần chạy đầu tiên + định dạng tham số `{token}`. |
| 7 | `AsyncClient` | `res://scripts/autoload/async_client.gd` | `ALWAYS` | Giao tiếp REST với Cloudflare Workers + D1, hàng đợi ngoại tuyến & Daily Seed dự phòng. |

> [!IMPORTANT]
> Nhờ `TranslationHelper` tự phân tích `res://data/i18n/translations.csv` bằng `FileAccess.get_csv_line()` và nạp đối tượng `Translation` trực tiếp vào `TranslationServer` trong `_ready()`, hàm `tr("KEY")` và `TranslationHelper.t(&"KEY")` luôn trả về đúng văn bản tiếng Anh ngay từ lần chạy đầu tiên (kể cả khi dự án vừa clone chưa từng mở Godot Editor để sinh tệp `.import` / `.translation`). Khi xuất bản bản release đóng gói `.pck`, `TranslationHelper` tự động fallback sang tài nguyên `translations.en.translation` đã biên dịch.

### 4.2 Hợp Đồng Tín Hiệu `EventBus` (Frozen Signal Signatures)

| Tín hiệu (`EventBus`) | Tham số kiểu tĩnh | Nguồn phát (Emitter) | Bên lắng nghe tiêu biểu (Subscribers) |
| :--- | :--- | :--- | :--- |
| `turn_started` | `(turn_index: int)` | `TurnManager.commit_player_turn` | `HUDOverlay`, hệ thống hiệu ứng đầu lượt |
| `turn_ended` | `(turn_index: int)` | `TurnManager.commit_player_turn` | `HUDOverlay`, bộ đếm chuỗi combo / nhiệm vụ |
| `actor_moved` | `(actor_id: StringName, from_cell: Vector2i, to_cell: Vector2i, facing: Vector2i)` | `TurnManager._apply_player_action`, `GameState` (khi khôi phục save) | `GridActorController`, `PaperDollRig`, `HD2DCameraRig`, `HUDOverlay` |
| `pause_toggled` | `(is_paused: bool)` | `TurnManager.set_paused` | `PauseModal`, `FocusGuard`, bộ lọc âm thanh nền |
| `autosave_completed` | `(turn_index: int, iso_time: String)` | `SaveManager.autosave_turn_snapshot` | `HUDOverlay` (hiển thị `HUD_AUTOSAVE_SAVED`) |
| `input_preset_changed` | `(preset_id: StringName)` | `InputManager.set_preset` | `HUDOverlay`, `PauseModal` |
| `dye_palette_changed` | `(palette_index: int, palette_id: StringName)` | `GameState.cycle_dye_palette`, `GameState` (khi khôi phục save) | `PaperDollRig` (cập nhật uniform shader), `HUDOverlay` |

### 4.3 Luồng Tuần Tự 1 Lượt Đi & Lưu Nguyên Tử (Turn & Atomic Save Sequence)

```mermaid
sequenceDiagram
    participant KB as Keyboard (InputEventKey)
    participant IM as InputManager
    participant AC as GridActorController
    participant TM as TurnManager
    participant GS as GameState
    participant EB as EventBus
    participant SM as SaveManager
    participant UI as Rig / Camera / HUD

    KB->>IM: Phím di chuyển (WASD / HJKL / Arrows)
    IM->>IM: Ẩn trỏ chuột (MOUSE_MODE_HIDDEN)
    KB->>AC: _unhandled_input(event)
    AC->>IM: get_cardinal_step_from_event(event) -> Vector2i
    AC->>AC: Kiểm tra biên lưới 12x12 & ô vật cản Ruin Pillar
    AC->>TM: commit_player_turn(&"move", {actor_id, to_cell, facing})
    TM->>GS: current_turn += 1
    TM->>EB: emit turn_started(turn_index)
    TM->>GS: Cập nhật player_cell & player_facing
    TM->>EB: emit actor_moved(&"player", from_cell, to_cell, facing)
    EB-->>UI: Tween vị trí 3D, đổi hướng sprite, cập nhật tọa độ HUD
    TM->>EB: emit turn_ended(turn_index)
    TM->>SM: autosave_turn_snapshot()
    SM->>GS: to_snapshot_dict()
    SM->>SM: Ghi user://saves/autosave.tmp + flush + rename_absolute -> autosave.json
    SM->>EB: emit autosave_completed(turn_index, iso_time)
    EB-->>UI: HUD hiển thị "Auto-Saved Turn #N (ISO_TIME)"
```

---

## 5. Sinh Thế Giới Thủ Tục Tất Định (Deterministic Procedural Generation)

Để chế độ **Infinite Overworld**, **Endless Archive Rifts** và **Daily Seeded Run** cho ra **cùng một bản đồ, cùng một vị trí quái và cùng một rương chiến lợi phẩm đến từng bit** trên cả HTML5 (WASM32), Linux x86_64 và Windows x86_64, hệ thống sinh thủ tục tuân thủ 4 lớp kiến trúc sau:

### 5.1 Tách Dòng Số Ngẫu Nhiên Độc Lập (`DeterministicRNG`)

Lớp `DeterministicRNG` (`res://scripts/core/deterministic_rng.gd`) **cấm hoàn toàn** việc gọi `randi()` / `randf()` toàn cục của Godot. Từ một chuỗi `run_seed` (ví dụ `"GNOL-DAILY-2026-12-11"`), hệ thống băm **SHA-256 kết hợp FNV-1a 32-bit** kèm nhãn phân tách miền (*domain separation tag*) để khởi tạo 4 luồng `RandomNumberGenerator` hoàn toàn cô lập:

1. `world_stream` (`seed + "::WORLD"`): Điều khiển địa hình vĩ mô, phân bố quần xã (Biome) và kết nối hành lang giữa các Chunk.
2. `poi_stream` (`seed + "::POI"`): Chọn và xoay các mẫu **Hand-Crafted POI** (Đền Cổ Vật, Tháp Rèn Bụi Sao, Trại Thương Nhân Hội) ghép vào lưới Chunk.
3. `combat_stream` (`seed + "::COMBAT"`): Quyết định thứ tự xuất hiện quái phụ trợ và các lựa chọn phá thế hòa (*tie-breaker*) của AI khi 2 ô có điểm ưu tiên ngang nhau.
4. `loot_stream` (`seed + "::LOOT"`): Quay bậc vật phẩm `T1..T10`, `TacticalAffix` và mảnh `Cosmetic/Dye`.

**Lợi ích cốt lõi**: Việc người chơi mở bảng đồ, xoay nhân vật tại chỗ, bật hiệu ứng hạt hay tiêu tốn thêm 20 lượt chiến đấu ở phòng trước (`combat_stream`) **không bao giờ làm trệch trạng thái** của `world_stream` hay `loot_stream` ở tầng tiếp theo. Toàn bộ `state` 64-bit của 4 luồng đều xuất ra chuỗi qua `export_stream_states()` để lưu gọn vào `autosave.json`.

### 5.2 Phân Mảnh Địa Hình `FastNoiseLite` + Ghép Nối Hand-Crafted POI

- **Đơn vị Chunk**: Overworld chia thành các Chunk kích thước `16x16` ô (`16.0m x 16.0m`). Chỉ `3x3` Chunk quanh ô `GameState.player_cell` được giữ trong cây `SceneTree`; các Chunk xa hơn được giải phóng Mesh và chỉ lưu delta thay đổi (rương đã mở, cột đá đã vỡ) dưới dạng từ điển tọa độ thưa (*sparse delta dictionary*).
- **Quy trình sinh 1 Chunk `(cx, cz)`**:
  1. Khởi tạo `FastNoiseLite` (`TYPE_SIMPLEX_SMOOTH`, ` seed = fnv1a_32(run_seed) ^ ((cx * 73856093) ^ (cz * 19349663))`) để lấy trường độ ẩm và cao độ cơ sở, ánh xạ sang các ô chiến thuật (`Ancient Stone Floor`, `Overgrown Moss Grass`, `Conductive Shallow Water`, `Cracked Ruin Pillar`).
  2. Khắc khung **Hand-Crafted POI Prefab** (`6x6` hoặc `8x8` ô thiết kế tay lưu dạng JSON grid) đè lên vùng trung tâm Chunk nếu `poi_stream` kích hoạt, đảm bảo câu đố chiến thuật đẩy/kéo luôn có địa hình ý đồ rõ ràng thay vì nhiễu ngẫu nhiên thuần túy.
  3. **Kiểm định liên thông bắt buộc (BFS Flood-Fill Gate)**: Chạy duyệt chiều rộng từ cửa vào đến mọi cửa ra và mọi rương/POI. Nếu bất kỳ điểm quan trọng nào bị cô lập bởi cụm `Ruin Pillar` hoặc `Chasm`, bộ sinh tự động đục hành lang `Ancient Stone Floor` tối thiểu 1 ô hoặc chuyển vật cản chặn đường thành `Cracked Ruin Pillar` có thể phá hủy để **triệt tiêu 100% lỗi kẹt bản đồ (soft-lock)**.

### 5.3 Mã Kiểm Chứng Chuỗi Lượt Đi (`turn_log_checksum`)

Mỗi khi `TurnManager.commit_player_turn` hoàn tất lượt `t` với hành động `action_tag` (ví dụ `"move:6,5"` hoặc `"skill_1:E"`), hàm tĩnh `DeterministicRNG.compute_turn_checksum(prev_hash, t, action_tag)` nối băm FNV-1a 32-bit dây chuyền. Giá trị cuối cùng được đính kèm vào gói nộp bảng xếp hạng (`POST /api/v1/runs/submit`) để Cloudflare Worker đối chiếu tính hợp lệ mà không cần truyền bản ghi replay nặng hàng trăm KB.

---

## 6. Đặc Tả UI/UX 100% Bàn Phím (Zero-Mouse UX Specification)

### 6.1 Bảng Ánh Xạ Phím Đầy Đủ (`STANDARD_WASD` vs `VIM_HJKL`)

`InputManager` (`res://scripts/autoload/input_manager.gd`) xây dựng toàn bộ `InputMap` bằng mã lệnh trong `_ready()` và tái tạo tức thì khi nhấn `F3` (`toggle_preset()`):

| Hành động (`InputMap` Action) | Preset `STANDARD_WASD` | Preset `VIM_HJKL` | Ngữ cảnh sử dụng |
| :--- | :--- | :--- | :--- |
| `move_north` / `ui_up` | `W`, `Up Arrow` | `K`, `Up Arrow` | Đi lên Bắc `(0, -1)` / Di chuyển focus UI lên |
| `move_south` / `ui_down` | `S`, `Down Arrow` | `J`, `Down Arrow` | Đi xuống Nam `(0, +1)` / Di chuyển focus UI xuống |
| `move_west` / `ui_left` | `A`, `Left Arrow` | `H`, `Left Arrow` | Đi sang Tây `(-1, 0)` / Di chuyển focus UI trái |
| `move_east` / `ui_right` | `D`, `Right Arrow` | `L`, `Right Arrow` | Đi sang Đông `(+1, 0)` / Di chuyển focus UI phải |
| `skill_1` .. `skill_3` | `1`, `2`, `3` **hoặc** `J`, `K`, `L` | `1`, `2`, `3` *(nhường J/K/L cho di chuyển)* | Kích hoạt / xem trước kỹ năng chiến thuật ô 1–3 |
| `skill_4` .. `skill_6` | `4`, `5`, `6` | `4`, `5`, `6` | Kích hoạt / xem trước kỹ năng hoặc vật phẩm ô 4–6 |
| `target_next` | `Tab` | `Tab` | Chuyển mục tiêu kẻ địch / nhảy con trỏ giữa các mối đe dọa |
| `action_confirm` | `Enter`, `KP_Enter`, `Space` | `Enter`, `KP_Enter`, `Space` | Xác nhận ô nhắm, tương tác POI, kích hoạt nút UI đang focus |
| `action_wait` | `Space`, `.` (Period) | `Space`, `.` (Period) | Đứng yên quan sát / qua lượt chủ động có lưu tự động |
| `action_pause` | `Esc` | `Esc` | Đóng tầng modal trên cùng hoặc bật/tắt `PauseModal` tức thì |
| `action_cycle_dye` | `F2` | `F2` | Đổi nóng bảng màu nhuộm Paper-Doll (4 bộ màu Phase 0) |
| `action_toggle_preset` | `F3` | `F3` | Chuyển nóng `STANDARD_WASD` $\leftrightarrow$ `VIM_HJKL` |
| `action_quick_save` | `F5` | `F5` | Cưỡng bức ghi nhanh snapshot lượt hiện tại ra đĩa |

> [!TIP]
> Ở chế độ `STANDARD_WASD`, các phím chữ cái được gắn qua `physical_keycode` để người dùng bàn phím **AZERTY / QWERTZ** giữ nguyên tư thế cụm ngón tay trái chuẩn mà không cần cấu hình lại. Ngược lại, ở chế độ `VIM_HJKL`, các phím `H/J/K/L` được gắn qua `keycode` logic để đúng ký tự Vim trên mọi bố cục bàn phím.

### 6.2 Quy Tắc Focus Neighbor & Bảo Vệ Tiêu Điểm (`FocusGuard`)

Một lỗi kinh điển của game Godot khi bỏ chuột là mất tiêu điểm UI (`Viewport.gui_get_focus_owner() == null`) sau khi đóng popup hoặc `Alt+Tab` quay lại cửa sổ, khiến phím bấm bị "liệt". **GNOL Legacy** giải quyết triệt để bằng 3 quy tắc:

1. **Mọi nút tương tác bắt buộc đặt `focus_mode = Control.FOCUS_ALL`** và tắt nhận nhấp chuột ngoài ý muốn (`gui/common/drop_mouse_on_gui_input_disabled=true` trong `project.godot`).
2. **Nối vòng `focus_neighbor_*` tường minh**: Mọi danh sách nút dọc (như 4 nút trong `PauseModal`) phải nối vòng khép kín: nhấn `Down` (`S`/`J`) ở nút cuối nhảy về nút đầu, nhấn `Up` (`W`/`K`) ở nút đầu nhảy xuống nút cuối.
3. **`FocusGuard` trực chiến (`scripts/ui/focus_guard.gd`)**: Lắng nghe `EventBus.pause_toggled` và sự kiện `NOTIFICATION_APPLICATION_FOCUS_IN`. Ngay khi một modal hiện ra (`visible == true`), `FocusGuard` lập tức gọi `grab_focus()` vào nút mặc định đầu tiên (`Resume Expedition`). Nếu đang ở trong modal mà `gui_get_focus_owner()` trả về `null`, `FocusGuard` tự động thu hồi focus về nút hợp lệ gần nhất trong cùng khung hình.

### 6.3 Ngăn Xếp Modal Với Phím `Esc` (Deterministic LIFO Modal Stack)

Phím `Esc` (`action_pause`) không bao giờ gây mơ hồ nhờ cơ chế ngăn xếp **LIFO (Last-In, First-Out)** theo mức ưu tiên:

1. **Tầng 3 — Chế độ Nhắm Kỹ Năng / Con Trỏ Kiểm Tra (`Tactical Cursor` / `Build Ghost`)**: Nếu người chơi đang mở xem trước vùng ảnh hưởng kỹ năng (`skill_1..6`) hoặc đang cầm vật nội thất chưa đặt, `Esc` hủy thao tác nhắm và trả về điều khiển nhân vật (không tốn lượt).
2. **Tầng 2 — Bảng Chức Năng Phụ (`Inventory`, `Wardrobe & Dye Mirror`, `Relic Archive`, `Leaderboard`)**: Nếu có bất kỳ cửa sổ phụ nào đang mở, `Esc` đóng cửa sổ trên cùng và trả `grab_focus()` về cửa sổ ngay bên dưới.
3. **Tầng 1 — Gameplay Tự Do $\leftrightarrow$ `PauseModal` ("Safe to Step Away")**: Khi không còn cửa sổ phụ nào mở, `Esc` gọi `TurnManager.toggle_pause()`. Ngay khi chuyển sang `paused = true`, `TurnManager` kích hoạt `SaveManager.autosave_turn_snapshot()`, đóng băng `SceneTree.paused = true` và bật `PauseModal` (`process_mode = Node.PROCESS_MODE_ALWAYS`). Nhấn `Esc` hoặc `Enter` thêm một lần nữa lập tức tiếp tục hành trình.

### 6.4 Con Trỏ Chiến Thuật Bàn Phím (Keyboard Tactical Cursor — Phase 1+)

Trong chế độ `TACTICAL_COMBAT`, người chơi đọc toàn bộ thông tin trận địa mà **không bao giờ cần rê chuột (mouse hover)**:

- **Nhảy nhanh bằng `Tab` (`target_next`)**: Lần lượt khóa con trỏ khung sáng lên từng kẻ địch đang có `Telegraphed Intent` và các ô bẫy nguyên tố nguy hiểm theo thứ tự khoảng cách Manhattan tăng dần.
- **Trượt tự do từng ô**: Khi giữ chế độ quan sát hoặc sau khi bấm phím kỹ năng `1..6`, các phím hướng (`WASD` / `HJKL` / `Arrows`) dịch chuyển khung trỏ trên mặt lưới `XZ`.
- **Thẻ Giải Nghĩa Tức Thì (Instant Telegraph Inspector Card)**: Tại ô con trỏ đang đứng, góc HUD hiển thị ngay tên địa hình (`TILE_*`), hướng & sát thương dự kiến của kẻ địch nhắm vào ô đó, vector va chạm `Push(N)` / `Wall Slam (+1 Stagger)` và phản ứng chuỗi nguyên tố dự kiến (ví dụ: `Conductive Shallow Water + Lightning -> Chain Stun 3 tiles`).

### 6.5 Con Trỏ Xây Dựng Căn Cứ (`Hideout Grid Build Mode` — Phase 3+)

Khi ở trong căn phòng cá nhân `12x12` (`GameState.Mode.HIDEOUT_BUILD`), toàn bộ thao tác trang trí nội thất, đặt bệ trưng bày cổ vật (`Relic Pedestal`) và dựng ma-nơ-canh khoe trang phục (`Trophy Mannequin`) cũng vận hành 100% bằng một bàn tay trên bàn phím:

- **Di chuyển khung bóng mờ (`Ghost Footprint Cursor`)**: `WASD` / `HJKL` / `Arrows` trượt khung đặt đồ từng ô `1.0m` trên lưới `12x12`; khung đổi màu xanh ngọc khi ô hợp lệ và hổ phách khi vướng vật thể khác.
- **Xoay góc 90°**: Phím `R` gọi `GridCoords.rotate_clockwise(dir)` xoay hướng món đồ qua 4 hướng chính (`N -> E -> S -> W`).
- **Đổi danh mục & mẫu nội thất**: `Q` / `E` chuyển tab danh mục (Bàn ghế Guild, Kệ Cổ Vật, Ma-nơ-canh Cosmetic, Đèn & Cây cảnh); `[` / `]` chọn món đồ kế tiếp trong kho.
- **Đặt / Nhấc / Cất kho**: `Enter` hoặc `Space` đặt món đồ xuống ô (hoặc nhấc món đồ đang đứng tại ô lên để dời chỗ); `Backspace` / `X` cất món đồ về kho lưu trữ.
- **Lưu & Xuất bản `< 4 KB`**: Nhấn `Esc` thoát chế độ xây dựng, tự động ghi bố cục vào `autosave.json` và cho phép đẩy lên Cloudflare D1 qua `AsyncClient.publish_hideout(snapshot)` để nhận mã chia sẻ `share_code` cho bạn bè ghé thăm.

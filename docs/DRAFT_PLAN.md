# GNOL Legacy — Draft Master Plan (Bản Kế Hoạch Tổng Thể Phê Duyệt)

> **Trạng thái tài liệu**: `APPROVED BASELINE v1.0`  
> **Định vị sản phẩm**: Cozy Fantasy Adventurer's Guild & Relic Archive — HD-2D Tactical Grid-Based Turn-Based RPG / Roguelite Sandbox  
> **Bản đồ tài liệu liên kết**: [MAX_MASTER_PLAN.md](./MAX_MASTER_PLAN.md) | [01_GDD_CORE.md](./01_GDD_CORE.md) | [02_DATA_SCHEMAS.md](./02_DATA_SCHEMAS.md) | [03_GODOT4_ARCHITECTURE.md](./03_GODOT4_ARCHITECTURE.md) | [04_SPRITE_SHADER_CONTRACT.md](./04_SPRITE_SHADER_CONTRACT.md) | [05_ASYNC_BACKEND_CICD.md](./05_ASYNC_BACKEND_CICD.md) | [06_IMPLEMENTATION_ROADMAP.md](./06_IMPLEMENTATION_ROADMAP.md) | [07_VIBECODING_GUARDRAILS.md](./07_VIBECODING_GUARDRAILS.md)

---

## 1.1 Tổng Quan Dự Án & Ngữ Cảnh Sử Dụng Tại Bàn Làm Việc (Overview & Office Usage Context)

**GNOL Legacy** là tựa game nhập vai chiến thuật theo lượt trên lưới ô vuông (**Grid-Based Turn-Based Tactical RPG / Roguelite Sandbox**) mang phong cách nghệ thuật **Cozy Fantasy HD-2D**. Trò chơi kết hợp bốn nguồn cảm hứng thiết kế kinh điển thành một trải nghiệm đồng nhất, ấm áp nhưng giàu chiều sâu trí tuệ:

- **Chiều sâu giải đố không gian tất định của *Into the Breach***: Mọi ý đồ tấn công của kẻ địch (**Telegraphed Intents**) đều hiển thị minh bạch trước 1 lượt; chiến thắng đến từ việc đẩy kẻ địch va vào cột đá cổ, dẫn dụ sét lan qua vũng nước nông hoặc hoán đổi vị trí khiến chúng tự triệt tiêu lẫn nhau.
- **Nhịp điệu thám hiểm theo bước đi của *Shiren the Wanderer***: Thế giới chỉ chuyển động đúng 1 nhịp (**Deterministic Step**) khi người chơi ra lệnh. Không có đồng hồ đếm ngược, không có áp lực phản xạ tay nhanh (Zero APM Tax).
- **Chiều sâu gắn bó dài hạn & xây dựng tổ ấm của *Elin***: Vòng lặp thu thập cổ vật cho **Relic Archive**, trang trí góc trú ẩn cá nhân (**Personal Corner Hideout**), sưu tầm trang phục **Paper-Doll** và cày cuốc kho vật phẩm phân tầng khổng lồ.
- **Thẩm mỹ ánh sáng nghiêng ấm áp của *Octopath Traveler***: Các lớp `Sprite3D` pixel art sắc nét đặt trong không gian 3D thực với đổ bóng động (`DirectionalLight3D`), chiều sâu trường ảnh nhẹ và bảng màu hoàng hôn thư viện cổ.

### Thiết kế chuyên biệt cho Ngữ cảnh Bàn Làm Việc Văn Phòng (Office Desk Context)

Khác với các tựa game PC truyền thống đòi hỏi tai nghe, chuột gaming và hàng giờ tập trung liên tục, **GNOL Legacy** được kiến trúc hóa ngay từ dòng code đầu tiên xoay quanh thói quen thực tế của dân văn phòng / lập trình viên:

1. **100% Keyboard-Only (`Zero-Mouse UX`)**:
   - Hai bàn tay đặt nguyên trên bàn phím làm việc; con trỏ chuột tự động ẩn ngay khi nhận phím (`Input.MOUSE_MODE_HIDDEN`), toàn bộ gameplay từ chiến đấu, đọc thông tin ô địa hình (`Tactical Cursor`), quản lý túi đồ, nhuộm màu trang phục cho đến sắp đặt nội thất Hideout đều vận hành 100% bằng bàn phím.
   - Hỗ trợ chuyển đổi nóng (`F3` — `action_toggle_preset`) giữa hai bố cục phím chuyên dụng:
     - `STANDARD_WASD`: Di chuyển 4 hướng bằng `WASD` hoặc `Arrow Keys`; kích hoạt kỹ năng nhanh bằng `1–6` hoặc cụm phím tay phải `J / K / L`.
     - `VIM_HJKL`: Di chuyển 4 hướng chuẩn lập trình viên bằng `H / J / K / L` hoặc `Arrow Keys`; kích hoạt kỹ năng bằng `1–6`.
   - Các phím công thái học cố định: `Tab` (`target_next`) duyệt mục tiêu & kiểm tra telegraph trên lưới, `Space` / `Enter` xác nhận hoặc đứng chờ 1 lượt (`action_wait`), `Esc` đóng modal / bật màn hình tạm dừng tức thì (`PAUSED — SAFE TO STEP AWAY`).
2. **Atomic Turn-by-Turn Auto-Save (`Zero Progress Loss`)**:
   - Cuối mỗi lượt hợp lệ (`TurnManager.commit_player_turn`), `SaveManager.autosave_turn_snapshot()` ghi trạng thái ván chơi ra tệp tạm `user://saves/autosave.tmp` rồi đổi tên nguyên tử sang `user://saves/autosave.json`.
   - Người chơi có thể `Alt-Tab` ngay lập tức khi có cuộc họp, đóng nắp laptop hoặc tắt tab trình duyệt bất kỳ giây nào mà không bao giờ mất dù chỉ 1 bước di chuyển hay gặp lỗi hỏng file save.
3. **Cozy Elastic Session Pacing (Phiên chơi Co giãn 2 Phút đến 200 Giờ)**:
   - Một phiên nghỉ giải lao 2–3 phút đủ để giải quyết trọn vẹn 1 điểm giao tranh chiến thuật (**Point of Interest — POI**) hoặc chỉnh sửa kệ trưng bày cổ vật trong Hideout.
   - Hệ thống **Overworld Chunk Streaming**, hầm ngục vô tận **Endless Archive Rifts** và nhiệm vụ sưu tầm dài hạn bảo đảm hàng trăm giờ nội dung không giới hạn cho những buổi tối hoặc cuối tuần rảnh rỗi.

---

## 1.2 Chín Trụ Cột Thiết Kế Cốt Lõi (Core Design Pillars)

| # | Trụ cột (Core Pillar) | Triết lý Thiết kế & Cam kết Cơ chế Cụ thể | Tài liệu Đặc tả Sâu |
| :-: | :--- | :--- | :--- |
| **1** | **Tactical IQ Over Stat-Checks** | Loại bỏ hoàn toàn lối cân bằng "lấy thịt đè người" (HP sponge). Nền kinh tế máu số nguyên nhỏ (**Player `8–12 HP`**, **Enemy `2–10 HP`**, sát thương đòn đánh `1–4 DMG`). Chiến thắng dựa trên đọc **Telegraphed Intent**, điều khiển vị trí (`Push`, `Pull`, `Swap`, `Vault`, `Knock-Aside`), va chạm địa vật (`Wall/Pillar Slam` gây `+1/+2 DMG` kèm `Stagger`) và ma trận tương tác nguyên tố `8x8` trên mặt đất. | [01_GDD_CORE.md](./01_GDD_CORE.md) |
| **2** | **100% Keyboard-Only (`Zero-Mouse UX`)** | Cấm tuyệt đối mọi phụ thuộc `InputEventMouseButton` / `MOUSE_BUTTON_*` trong mã nguồn `.gd`. Mọi giao diện (`HUDOverlay`, `PauseModal`, Wardrobe, Hideout Builder) đều được bảo vệ tiêu điểm bàn phím bởi `FocusGuard`, điều hướng mượt mà bằng cả `STANDARD_WASD` lẫn `VIM_HJKL`. | [03_GODOT4_ARCHITECTURE.md](./03_GODOT4_ARCHITECTURE.md) |
| **3** | **Cozy HD-2D Aesthetic** | Lưới không gian 3D chuẩn `1 cell = 1.0m` trên mặt phẳng `XZ`. Nhân vật và vật thể dựng bằng `Sprite3D` lọc `TEXTURE_FILTER_NEAREST`, `ALPHA_CUT_OPAQUE_PREPASS` để nhận ánh sáng và đổ bóng 3D thực sự từ `DirectionalLight3D`; góc máy `Camera3D` nghiêng `-38°` (`FOV = 35°`) kết hợp `WorldEnvironment` ấm áp. | [04_SPRITE_SHADER_CONTRACT.md](./04_SPRITE_SHADER_CONTRACT.md) |
| **4** | **World & Unlimited Playtime** | Thế giới kết hợp bản đồ **Overworld** sinh thủ tục theo hạt giống (`FastNoiseLite` chunk streaming ghép nối các khuôn mẫu POI thiết kế tay) với các vết nứt không gian vô tận **Endless Archive Rifts**. Mọi luồng ngẫu nhiên đi qua `DeterministicRNG` tách biệt (`world_stream`, `poi_stream`, `combat_stream`, `loot_stream`). | [01_GDD_CORE.md](./01_GDD_CORE.md), [03_GODOT4_ARCHITECTURE.md](./03_GODOT4_ARCHITECTURE.md) |
| **5** | **Large Tiered Item Pool (`T1–T10+`)** | Kho trang bị tổ hợp `Base Item + Tier (T1..T10+) + Rarity (Common..Mythic) + Tactical Affixes`. Thay vì tăng `+500% ATK` phá vỡ toán học chiến thuật, bậc vật phẩm cao mở khóa thêm **Spatial & Elemental Verbs** (tăng cự ly đẩy, dội tường, để lại vệt băng khi lướt, truyền hồ quang sét qua ô ướt, đổi chỗ sau khi đánh). | [01_GDD_CORE.md](./01_GDD_CORE.md), [02_DATA_SCHEMAS.md](./02_DATA_SCHEMAS.md) |
| **6** | **Long-Term Quests & Archive Mastery** | Hệ thống phục dựng thư viện cổ vật **Relic Archive Catalog**, sổ tay **Monster & Biome Mastery** nhiều cấp độ, chuỗi nâng cấp tiện ích **Guild Hall** và chế độ **Prestige / Archive Resonance Modifiers** mang lại mục tiêu phấn đấu xuyên suốt nhiều tháng. | [01_GDD_CORE.md](./01_GDD_CORE.md), [02_DATA_SCHEMAS.md](./02_DATA_SCHEMAS.md) |
| **7** | **Cosmetic & Show-Off (#1 Priority)** | **Ưu tiên số 1 về cảm xúc phần thưởng**: Hệ thống **9-slot Paper-Doll** (`body`, `hair`, `hat`, `armor`, `cloak_wings`, `weapon`, `aura_vfx`, `pet`, `title_frame`) tách rời hoàn toàn khỏi chỉ số chiến đấu (**Wardrobe Transmog**). Mở khóa 100% qua thành tựu kỹ năng, thám hiểm sâu và Daily Run (Zero Pay-to-Win). Hỗ trợ nhuộm màu 3 kênh R/G/B và 4 chất liệu bề mặt (`matte`, `metallic`, `glow`, `celestial`). | [01_GDD_CORE.md](./01_GDD_CORE.md), [04_SPRITE_SHADER_CONTRACT.md](./04_SPRITE_SHADER_CONTRACT.md) |
| **8** | **Personal Corner (Hideout)** | Mỗi người chơi sở hữu góc căn cứ riêng trong Guild có thể mở rộng từ lưới `12x12` lên `24x24`, tự do bố trí bàn ghế, thảm, đèn lồng, đặt cổ vật hiếm lên **Relic Pedestals** và dựng ma-nơ-canh **Trophy Mannequins** khoe các bộ phối đồ + bảng màu nhuộm quý giá. | [01_GDD_CORE.md](./01_GDD_CORE.md), [02_DATA_SCHEMAS.md](./02_DATA_SCHEMAS.md) |
| **9** | **Casual + Async Competitive** | Không bao giờ ép online đồng bộ hay PvP căng thẳng. Người chơi thi tài giải đố chiến thuật công bằng qua **Daily Seeded Runs** (cùng 1 seed toàn cầu mỗi ngày), lưu danh tượng nhân vật Paper-Doll trên **Hall of Fame**, chia sẻ mã `share_code` để bạn bè ghé thăm Hideout bất đồng bộ và tặng huy hiệu **Cozy Commendations**. | [01_GDD_CORE.md](./01_GDD_CORE.md), [05_ASYNC_BACKEND_CICD.md](./05_ASYNC_BACKEND_CICD.md) |

---

## 1.3 Kiến Trúc Kỹ Thuật & Hạ Tầng Chi Phí 0 VNĐ (Technical Architecture & 0 VND Infrastructure)

Toàn bộ ngăn xếp công nghệ được chốt cứng ngay từ Phase 0 nhằm đảm bảo **chi phí vận hành cố định = 0 VNĐ/tháng**, khả năng bảo trì bằng AI Vibecoding xuyên suốt nhiều tháng và trải nghiệm mượt mà ngay trên trình duyệt văn phòng:

### 1. Engine, Renderer & Đa nền tảng (`Godot 4.3+`)
- **Engine & Ngôn ngữ**: **Godot 4.3+** sử dụng **GDScript 2.0 với 100% Static Typing** (`var cell: Vector2i = Vector2i.ZERO`, kiểu trả về tường minh `-> void`), giúp phát hiện lỗi ngay lúc phân tích cú pháp và giữ mã nguồn cực kỳ an toàn khi mở rộng cùng AI agent.
- **Renderer `gl_compatibility`**: Khóa cứng `rendering/renderer/rendering_method="gl_compatibility"` để xuất bản đồng thời:
  - **HTML5 Web Single-Threaded (`threads/enabled=false`)**: Tương thích tối đa với khung nhúng iframe của **itch.io** và trình duyệt doanh nghiệp bị chặn `SharedArrayBuffer` / header COOP-COEP, vẫn giữ trọn vẹn ánh sáng 3D, bóng đổ và `paper_doll_dye.gdshader`.
  - **Windows Desktop (`x86_64`) & Linux (`x86_64`)**: Bản thực thi gốc nhẹ dưới 80 MB, khởi động dưới 1.5 giây.
- **Kiến trúc 7 Autoload Singletons tách biệt View và Logic**:
  `EventBus` -> `GameState` -> `InputManager` -> `TurnManager` -> `SaveManager` -> `TranslationHelper` -> `AsyncClient`.

### 2. Quốc tế hóa Ngay từ Ngày Đầu (`Day-1 CSV i18n`)
- Nghiêm cấm viết cứng chuỗi văn bản giao diện hay tên vật phẩm trực tiếp trong `.gd` hoặc `.tscn`.
- Mọi chuỗi hiển thị đi qua `TranslationHelper.t(&"KEY", params)` / `tr("KEY")` kết nối với bảng dữ liệu chuẩn Godot `res://data/i18n/translations.csv` (khởi tạo cột gốc `keys,en` chuẩn UTF-8).
- Đặc biệt, `TranslationHelper._ready()` nạp trực tiếp `translations.csv` vào `TranslationServer` ngay lúc runtime để dự án chạy hoàn hảo ngay từ lần clone đầu tiên trước cả khi mở Godot Editor tạo file `.import`.

### 3. Hợp đồng Pixel Art & Shader (`64x64` / `32x32` Bottom-Center Contract)
- **Tỷ lệ thế giới thực**: `pixel_size = 0.03125` (`1.0 / 32.0`), tương đương **1 ô địa hình `32x32 px` = `1.0m x 1.0m`** trên mặt phẳng `XZ`.
- **Khung nhân vật & phụ kiện Paper-Doll**: Chuẩn khung `64x64 px` (`2.0m x 2.0m`), cấu hình `centered = true` và `offset = Vector2(0, 32)` để điểm neo chân nhân vật luôn nằm chính xác tại mặt sàn `Y = 0.0` mà không bị chìm hay lơ lửng.
- **Pipeline Thay thế Nghệ thuật Zero-Code-Edit**: Giai đoạn Phase 0–3 sử dụng công cụ `tools/generate_placeholders.py` tự động sinh PNG chuẩn kích thước và kênh mặt nạ màu R/G/B (`spr_<slot>_<id>.png`, `tile_<id>.png`). Ở Phase 4, họa sĩ chỉ cần chép đè tranh vẽ tay cùng tên và kích thước là toàn bộ hoạt ảnh cùng shader nhuộm màu hoạt động tức thì.

### 4. Hạ tầng Async Backend & Phân phối 0 VNĐ (`Cloudflare Workers + D1` & `itch.io`)
- **Tại sao chọn Cloudflare Workers + D1 thay vì Supabase Free Tier?**
  - Supabase Free Tier tự động đóng băng (`auto-pause`) cơ sở dữ liệu sau 7 ngày không phát sinh truy vấn—một rủi ro chí mạng đối với game indie / dự án cá nhân vận hành lâu dài.
  - **Cloudflare Workers + D1 (SQLite Serverless)** hoàn toàn miễn phí (0 VNĐ), **không bao giờ tự động ngủ đông khi vắng người chơi**, cung cấp hạn mức miễn phí dư dả (`5,000,000` lượt đọc D1/ngày, `100,000` lượt ghi D1/ngày, `100,000` request Worker/ngày) với độ trễ Edge toàn cầu cực thấp.
- **Bảo mật Không Rào cản Đăng nhập (Frictionless Desk Auth)**:
  - Tự động sinh `player_id` kèm mã bí mật cục bộ, chỉ gửi băm SHA-256 `device_token_hash` lên Worker để xác thực quyền sở hữu bản ghi (`leaderboard_runs`, `hideout_snapshots`) mà không bắt người chơi nhập email hay mật khẩu tại nơi làm việc.
  - Payload snapshot Hideout và thông tin trang phục Paper-Doll trên bảng xếp hạng được nén gọn dưới `< 4 KB` mỗi bản ghi, kết hợp kiểm tra `turn_log_checksum` tất định cho Daily Seeded Runs.
- **Phân phối Kép & CI/CD Tự động**:
  - **GitHub Actions** (`.github/workflows/export_and_deploy.yml`) tự động chạy bộ kiểm thử `tools/verify_phase0.py` trên mỗi lượt push, xuất bản tự động lên **itch.io** (kênh phát hành chính cho Web HTML5 + Windows + Linux qua `butler`) và triển khai bản Web Mirror tốc độ cao trên **Cloudflare Pages**.

---

## 1.4 Lộ Trình Phát Triển Tổng Thể Phase 0 – Phase 4 (High-Level Roadmap)

```mermaid
flowchart LR
    P0["Phase 0\nHD-2D Foundation,\nZero-Mouse & Infra"] --> P1["Phase 1\nDeterministic Combat\nVertical Slice"]
    P1 --> P2["Phase 2\nT1-T10+ Loot, World\n& Long-Term Quests"]
    P2 --> P3["Phase 3\n9-Slot Cosmetics, Hideout\n& Cloudflare D1 Async"]
    P3 --> P4["Phase 4\nHand-Drawn Art Swap,\nPrestige & Launch"]
```

| Giai đoạn | Trọng tâm Kỹ thuật & Gameplay | Sản phẩm Bàn giao Cốt lõi (Key Deliverables) | Cổng Kiểm định Hoàn thành (Exit Gate) |
| :--- | :--- | :--- | :--- |
| **Phase 0**<br>*(Foundation & Architecture)* | Khung xương Godot 4.3 `gl_compatibility`, Zero-Mouse UX, Paper-Doll Dye Shader, Atomic Turn Save, D1 Schema & CI/CD. | 9 tài liệu kiến trúc `docs/`, 7 Autoloads, arena 12x12 HD-2D, `paper_doll_dye.gdshader`, 10 placeholder PNGs, `schema.sql`, `worker_api.ts`, `verify_phase0.py`. | `python3 tools/verify_phase0.py` pass `0` lỗi; di chuyển `WASD`/`HJKL`, đổi màu `F2`, đổi preset `F3`, pause `Esc`, auto-save `autosave.json` mượt 100%. |
| **Phase 1**<br>*(Tactical Combat Slice)* | Bộ máy chiến đấu theo lượt 6 bước tất định, Telegraphed Intents, Va chạm đẩy/kéo & Ma trận nguyên tố `8x8`. | `CombatResolver`, `TelegraphOverlay3D`, `TacticalCursor` (`Tab`), 5 công thức dịch chuyển (`Push`/`Pull`/`Swap`/`Vault`/`Knock-Aside`), 8 loại ô địa hình tương tác, 6 archetype quái vật. | Chơi trọn vẹn 1 trận giao tranh hoàn toàn không dùng chuột; chuỗi phản ứng Sét-Nước, Băng-Trượt và Đổ-Cột chạy tất định 100% theo seed. |
| **Phase 2**<br>*(World, Loot & Archive)* | Kho trang bị phân tầng `T1–T10+`, sinh bản đồ Overworld + Endless Archive Rifts, Relic Archive & Long-Term Quests. | Generator vật phẩm & `TacticalAffix`, trình nạp chunk `FastNoiseLite` + POI templates, hệ thống rơi cổ vật, sổ tay `RelicArchive` & nâng cấp `GuildHall`. | Thám hiểm vòng lặp Meso/Macro liên tục > 10 tầng Rift, nhặt trang bị mở khóa Spatial Verbs mới, đóng/mở game khôi phục đúng hạt giống & túi đồ. |
| **Phase 3**<br>*(Cosmetics, Hideout & Async)* | Tủ đồ **9-slot Paper-Doll Transmog**, xây dựng **Personal Corner Hideout** và kết nối **Cloudflare Workers + D1**. | Giao diện Wardrobe + 3-channel Dye Mixer, chế độ `HIDEOUT_BUILD` đặt nội thất/Pedestal/Mannequin, API Daily Seeded Run, Hall of Fame & thăm Hideout qua `share_code`. | Nộp điểm Daily Run kèm ngoại hình Paper-Doll lên D1 thành công; tải và đi dạo trong Hideout của người chơi khác kèm thả tim Cozy Commendation. |
| **Phase 4**<br>*(Art Swap, Polish & Release)* | Thay thế tranh vẽ tay pixel art, âm thanh Cozy SFX/OST (tắt nhanh bằng 1 phím tại văn phòng), Prestige/NG+ & Phát hành. | Bộ sprite vẽ tay hoàn chỉnh khớp hợp đồng `64x64`/`32x32`, VFX hạt nhẹ, nút Mute tức thì (`M`), cân bằng T1–T10+, bản phát hành chính thức trên itch.io & Cloudflare Pages. | Bản build HTML5 Single-Threaded chạy ổn định 60 FPS trên trình duyệt không lỗi âm thanh/shader; CI/CD tự động đẩy bản v1.0 lên itch.io & Pages. |

---

## 1.5 Danh Mục Tài Liệu Kiến Trúc Mô-đun (Modular Blueprint Index)

Bản kế hoạch tổng thể này được triển khai chi tiết thành bộ **8 tài liệu đặc tả kỹ thuật và thiết kế chuyên sâu** dưới cùng thư mục `docs/`:

1. [**MAX_MASTER_PLAN.md**](./MAX_MASTER_PLAN.md) — Bản chỉ mục điều hành tối cao (Executive Blueprint), sơ đồ liên kết toàn hệ thống và quy trình làm việc cho phiên Vibecoding độc lập.
2. [**01_GDD_CORE.md**](./01_GDD_CORE.md) — Đặc tả Game Design cốt lõi: Vòng lặp 3 tầng, thứ tự xử lý lượt 6 bước, phân loại Telegraph, công thức va chạm, ma trận nguyên tố `8x8`, hệ thống đồ `T1–T10+`, 9-slot Paper-Doll Cosmetics và Personal Corner Hideout.
3. [**02_DATA_SCHEMAS.md**](./02_DATA_SCHEMAS.md) — Đặc tả JSON Schema (`schema_version: 1`), lớp GDScript `Resource` tĩnh và quy ước khóa dịch thuật `translations.csv` (`i18n`).
4. [**03_GODOT4_ARCHITECTURE.md**](./03_GODOT4_ARCHITECTURE.md) — Kiến trúc dự án Godot 4.3, cây Scene HD-2D, giao thức 7 Autoloads + `EventBus`, thuật toán sinh thế giới tất định và đặc tả giao diện `100% Keyboard-Only`.
5. [**04_SPRITE_SHADER_CONTRACT.md**](./04_SPRITE_SHADER_CONTRACT.md) — Hợp đồng kỹ thuật Pixel Art (`64x64` / `32x32`, pivot đáy-giữa), thứ tự xếp lớp Paper-Doll và thuật toán shader nhuộm màu 3 kênh `paper_doll_dye.gdshader`.
6. [**05_ASYNC_BACKEND_CICD.md**](./05_ASYNC_BACKEND_CICD.md) — Kiến trúc Backend 0 VNĐ trên Cloudflare Workers + D1 SQLite, cơ chế chống gian lận Daily Run và đường ống CI/CD tự động lên itch.io + Cloudflare Pages.
7. [**06_IMPLEMENTATION_ROADMAP.md**](./06_IMPLEMENTATION_ROADMAP.md) — Lộ trình thực thi chi tiết gồm **30 tác vụ Vibecoding nguyên tử** (`P0-T1` đến `P4-T6`) kèm danh sách file, phụ thuộc và tiêu chí nghiệm thu (`Definition of Done`).
8. [**07_VIBECODING_GUARDRAILS.md**](./07_VIBECODING_GUARDRAILS.md) — Bộ quy tắc kỷ luật mã nguồn dành cho AI Agent và bảng quản trị rủi ro kỹ thuật dài hạn.

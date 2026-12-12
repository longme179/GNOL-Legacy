# 07 — Kỷ Luật AI Vibecoding & Hồ Sơ Quản Trị Rủi Ro (Guardrails & Risk Register)

> **Tài liệu:** `docs/07_VIBECODING_GUARDRAILS.md`  
> **Dự án:** **GNOL Legacy** — *Cozy Fantasy Adventurer's Guild & Relic Archive*  
> **Liên kết chéo:** [MAX_MASTER_PLAN.md](./MAX_MASTER_PLAN.md) | [02_DATA_SCHEMAS.md](./02_DATA_SCHEMAS.md) | [03_GODOT4_ARCHITECTURE.md](./03_GODOT4_ARCHITECTURE.md) | [04_SPRITE_SHADER_CONTRACT.md](./04_SPRITE_SHADER_CONTRACT.md) | [05_ASYNC_BACKEND_CICD.md](./05_ASYNC_BACKEND_CICD.md) | [06_IMPLEMENTATION_ROADMAP.md](./06_IMPLEMENTATION_ROADMAP.md)

---

## 1. Vì Sao Dự Án Vibecoding Dài Hạn Cần Kỷ Luật Thép?

Phát triển game bằng AI (*Vibecoding*) cho tốc độ dựng nguyên mẫu cực nhanh trong 48 giờ đầu, nhưng thường sụp đổ ở tuần thứ 3–6 nếu thiếu hàng rào kỹ thuật: script phình lên `1.000+` dòng vượt cửa sổ ngữ cảnh tối ưu, biến kiểu động (`Variant`) gây lỗi ngầm lúc runtime, chuỗi văn bản rải rác khắp UI không thể kiểm soát, và mỗi phiên AI tự bịa thêm tín hiệu hoặc phụ thuộc chéo làm gãy tính năng cũ.

Tài liệu này thiết lập **7 Luật Bất Biến (Hard Guardrails)** và **Hồ Sơ Quản Trị Rủi Ro (Risk Register)** bắt buộc áp dụng cho mọi dòng mã của **GNOL Legacy** từ Phase 0 đến Phase 4. Mọi PR hoặc phiên làm việc với AI vi phạm bất kỳ luật nào dưới đây đều bị chặn tự động bởi `tools/verify_phase0.py` trên CI.

---

## 2. Bảy Luật Bất Biến Khi Vibecoding Với GDScript 2.0

### Luật 1 — 100% Static Typing (Không Tồn Tại Biến Hoặc Hàm Khuyết Kiểu)

Trong `project.godot`, cờ cảnh báo `debug/gdscript/warnings/untyped_declaration=1` đã được bật. Mọi hằng số, biến thành viên, biến cục bộ, tham số hàm, vòng lặp `for` và giá trị trả về **bắt buộc** khai báo kiểu tường minh.

```gdscript
# SAI (CẤM TUYỆT ĐỐI — kiểu ngầm định Variant gây lỗi runtime khó truy vết):
var turn = 0
func move_actor(cell, dir):
    var next = cell + dir
    return next

# ĐÚNG (Chuẩn GNOL Legacy — GDScript 2.0 tĩnh 100%):
var current_turn: int = 0

func compute_next_cell(cell: Vector2i, dir: Vector2i) -> Vector2i:
    var next_cell: Vector2i = GridCoords.step_in_direction(cell, dir, 1)
    return next_cell
```

- Khi đọc dữ liệu từ `JSON.parse()`, phải ép kiểu an toàn qua bước kiểm tra `if value is Dictionary:` rồi gán vào biến tĩnh `var record: Dictionary = value as Dictionary`.
- Sử dụng `Array[StringName]`, `Array[Vector2i]`, `Array[int]`, `PackedStringArray` thay cho `Array` thô bất cứ khi nào các phần tử đồng nhất kiểu.

### Luật 2 — Trần Kích Thước Tệp `<= 250` Dòng / Script (Single-Responsibility Split)

Không một tệp `.gd` nào trong toàn bộ kho mã được vượt quá **250 dòng** (bao gồm cả chú thích). Khi một tệp chạm ngưỡng **200 dòng**, AI agent phải tách ngay theo 4 tầng trách nhiệm:

1. **Pure Math / Rule Engine (`scripts/core/*.gd`, `extends RefCounted`)**: Không gắn vào `SceneTree`, không giữ tham chiếu `Node3D`, dễ kiểm thử độc lập 100%.
2. **State & Persistence (`scripts/autoload/*.gd`)**: Chỉ giữ trạng thái phiên chơi, tuần tự hóa JSON và phát tín hiệu qua `EventBus`.
3. **Spatial / Scene Controllers (`scripts/hd2d/*.gd`, `extends Node3D`)**: Chuyển đổi tín hiệu logic thành chuyển động Tween 3D, hướng nhìn camera và cập nhật `ShaderMaterial`.
4. **Passive Keyboard Views (`scripts/ui/*.gd`, `extends Control` / `CanvasLayer`)**: Chỉ hiển thị dữ liệu từ `GameState` + `TranslationHelper.t(...)` và chuyển thao tác phím thành lời gọi `TurnManager` / `InputManager`.

### Luật 3 — Tuyệt Đối Không Hardcode Chuỗi Giao Diện Ngoài `translations.csv`

Mọi văn bản hiển thị cho người chơi (nhãn HUD, tiêu đề nút bấm, thông báo lưu, tên ô địa hình, tên vật phẩm, tên bảng màu nhuộm, mô tả kỹ năng) **bắt buộc** đi qua `TranslationHelper.t(&"KEY", params)` hoặc `tr("KEY")`:

- Tệp nguồn duy nhất ở Phase 0–4 là `res://data/i18n/translations.csv` (mã hóa UTF-8, ngôn ngữ chuẩn `en`).
- Khi thêm bất kỳ nhãn UI mới nào: **thêm khóa vào `data/i18n/translations.csv` trước**, sau đó mới gọi `TranslationHelper.t(&"NEW_KEY")` trong `.gd`.
- Script kiểm định `tools/verify_phase0.py` quét toàn bộ biểu thức chính quy `tr(...)` và `.t(...)` trong `scripts/` và **báo lỗi đỏ ngay lập tức** nếu phát hiện khóa chưa khai báo trong `translations.csv` hoặc có giá trị `en` rỗng.

### Luật 4 — Kỷ Luật Zero-Mouse Tuyệt Đối

- **Cấm hoàn toàn** `InputEventMouseButton` và mọi hằng số `MOUSE_BUTTON_*` trong tất cả tệp `.gd`.
- Không một tính năng nào được phép dựa vào thao tác rê chuột (`mouse_entered`, tooltip hover chuột, kéo-thả chuột) để lộ thông tin chiến thuật. Mọi thông tin phải truy cập được qua `Tab` (`target_next`), con trỏ lưới bàn phím hoặc danh sách nút có `Control.FOCUS_ALL`.
- Mọi modal mới bắt buộc đăng ký nút mặc định với `FocusGuard` để không bao giờ xảy ra trạng thái kẹt bàn phím.

### Luật 5 — Tách Biệt Tuyệt Đối View Và Logic Qua `EventBus`

- **Cấm đường dẫn tương đối giòn (`get_node("../../Player/Rig")`)** xuyên qua các nhánh Scene khác nhau.
- **Luồng một chiều**:
  `Input Event` $\rightarrow$ `Controller / TurnManager` $\rightarrow$ `GameState Mutation` $\rightarrow$ `EventBus Signal` $\rightarrow$ `Rig / Camera / HUD Update`.
- Một View (như `HUDOverlay` hay `PaperDollRig`) có thể bị tắt hoặc thay thế hoàn toàn mà `TurnManager` và `SaveManager` vẫn chạy đúng 100% không văng bất kỳ `NullReference` nào.

### Luật 6 — Kỷ Luật Hạt Giống Tất Định (`Deterministic Seed Discipline`)

- **Cấm gọi** `randomize()`, `randi()`, `randf()`, `randfn()`, `Array.pick_random()` hoặc `Array.shuffle()` mặc định của Godot trong mọi logic sinh bản đồ, chiến đấu, AI kẻ địch và rơi đồ.
- Mọi phép rút ngẫu nhiên trong gameplay phải đi qua đúng luồng miền chuyên biệt của `DeterministicRNG` (`world_stream`, `poi_stream`, `combat_stream`, `loot_stream`). Hiệu ứng hạt trang trí thuần thị giác (không ảnh hưởng gameplay) được phép dùng bộ sinh cục bộ riêng biệt để không làm lệch chuỗi số của trận đấu.
- Tránh sử dụng thứ tự duyệt khóa không xác định hoặc số thực dấu phẩy động (`float`) trong công thức sát thương/va chạm chiến thuật; toàn bộ máu, sát thương đẩy va tường (`Wall Slam`), tầm xa và tọa độ lưới phải tính bằng số nguyên (`int`, `Vector2i`).

### Luật 7 — Kiểm Định Tự Động Trước Mọi Commit (`Verify-Before-Commit`)

Trước khi kết thúc bất kỳ phiên vibecoding nào, tác giả (người hoặc AI agent) bắt buộc chạy sạch hai lệnh sau với mã thoát `0`:

```bash
python3 tools/generate_placeholders.py
python3 tools/verify_phase0.py
```

Không bao giờ sửa tay tệp `.tscn` mà không đối chiếu đầy đủ từng `[ext_resource]` ID, đường dẫn `res://...` thực tế trên đĩa và tổng số `load_steps`.

---

## 3. Hồ Sơ Quản Trị Rủi Ro & Giải Pháp Kỹ Thuật (Risk Register & Mitigations)

### 3.1 Ma Trận Tổng Hợp Rủi Ro

| Mã | Nhóm rủi ro | Mức độ ảnh hưởng | Xác suất nếu không phòng ngừa | Cơ chế chốt chặn trong kiến trúc GNOL Legacy |
| :---: | :--- | :---: | :---: | :--- |
| **R-01** | Tương thích Godot 4 HTML5 Single-Threaded trên itch.io | Nghiêm trọng | Cao | Khóa `gl_compatibility`, tắt luồng WASM (`variant/thread_support=false`), fallback ghi save trên IndexedDB, mở khóa WebAudio từ phím đầu tiên. |
| **R-02** | Kẹt bản đồ hoặc vòng lặp vô tận trong chiến thuật sinh thủ tục | Nghiêm trọng | Trung bình | Cổng kiểm định liên thông BFS Flood-Fill sau mỗi Chunk, cột đá nứt phá được, trần chuỗi phản ứng `MAX_CHAIN_DEPTH = 8`, lưu nguyên tử đầu/cuối lượt. |
| **R-03** | Vượt hạn mức miễn phí Cloudflare D1 & gian lận bảng xếp hạng | Trung bình | Trung bình | Composite SQLite Indexes, trần gói tin `< 4 KB`, Edge Cache 60s cho endpoint đọc nhiều, giới hạn tần suất + băm dây chuyền FNV-1a `turn_log_checksum`. |
| **R-04** | Phình phạm vi (Scope Creep) & trôi ngữ cảnh khi AI Vibecoding | Cao | Rất cao | Khóa hợp đồng 9 tài liệu SSOT, trần `<= 250` dòng/tệp, đóng băng chữ ký `EventBus`, phân cổng Phase 0 $\rightarrow$ 4 rõ ràng. |
| **R-05** | Lệch tỷ lệ, lệch tâm chân hoặc hỏng shader nhuộm khi thay Art vẽ tay | Cao | Cao | Khóa khung `64x64` / `32x32`, `pixel_size = 0.03125`, neo `offset = Vector2(0, 32)`, quy ước mặt nạ RGB & kiểm định header PNG tự động trong CI. |

---

### 3.2 Phân Tích Sâu & Playbook Xử Lý Từng Rủi Ro

#### R-01: Đặc Thù Bản Xuất Web Godot 4 (HTML5 Single-Threaded Quirks)

- **Bản chất sự cố**: Bản Godot 4 Web đa luồng yêu cầu `SharedArrayBuffer` (đòi hỏi máy chủ phản hồi header `Cross-Origin-Opener-Policy: same-origin` và `Cross-Origin-Embedder-Policy: require-corp`). Nhiều trình duyệt doanh nghiệp, chế độ ẩn danh hoặc khung nhúng tiêu chuẩn trên itch.io chặn hoặc gặp lỗi treo khung hình với chế độ này. Ngoài ra, hệ thống tệp ảo `user://` trên trình duyệt ánh xạ vào **IndexedDB (`IDBFS`)**, nơi `DirAccess.rename_absolute()` đôi khi trả về lỗi hoặc chưa đồng bộ kịp nếu tab bị đóng đột ngột.
- **Giải pháp đã khóa trong code**:
  1. **Renderer & Threading**: Cố định `renderer/rendering_method="gl_compatibility"` trong `project.godot` và `variant/thread_support=false` (`threads/enabled=false`, `progressive_web_app/ensure_cross_origin_isolation_headers=false`) trong `export_presets.cfg.example`.
  2. **SaveManager Web Fallback**: Trong `scripts/autoload/save_manager.gd`, nếu `DirAccess.rename_absolute(AUTOSAVE_TMP, AUTOSAVE_PATH)` trả về mã khác `OK`, hệ thống tự động ghi đè trực tiếp kèm `file.flush()` vào `autosave.json` và dọn tệp `.tmp`, đồng thời bắt thêm sự kiện `NOTIFICATION_APPLICATION_FOCUS_OUT` (khi người chơi chuyển tab trình duyệt) để chốt dữ liệu xuống IndexedDB ngay lập tức.
  3. **Shader & Âm thanh**: `paper_doll_dye.gdshader` chỉ sử dụng các chỉ thị chuẩn `diffuse_burley, specular_schlick_ggx, depth_prepass_alpha` tương thích 100% với trình biên dịch GLSL ES 3.0 của góc ANGLE/WebGL2; tránh hoàn toàn Compute Shaders, Decal3D hay Volumetric Fog (vốn chỉ có trên Forward+). Luồng nhạc nền khởi tạo ở mức âm lượng mềm ngay sau sự kiện nhấn phím đầu tiên để tuân thủ chính sách Autoplay của Chromium/Firefox.

#### R-02: Bẫy Kẹt Chiến Thuật Trong Bản Đồ Sinh Thủ Tục (Procedural Tactical Soft-Locks)

- **Bản chất sự cố**: Khi kết hợp địa hình ngẫu nhiên với cơ chế đẩy/kéo (`Push`, `Pull`, `Swap`) và phản ứng nguyên tố dây chuyền (Nước dẫn Điện, Dầu bén Lửa, Băng trượt liên hoàn), có hai nguy cơ làm hỏng lượt chơi: (a) thuật toán sinh phòng tạo vòng cột đá bịt kín lối ra hoặc đẩy rương di vật vào góc chết không thể tiếp cận; (b) hai ô nguyên tố kích hoạt qua lại tạo vòng lặp vô hạn làm treo luồng chính (đặc biệt nguy hiểm trên bản Web đơn luồng!).
- **Giải pháp kiến trúc**:
  1. **Connectivity Verification Gate**: Mọi bộ sinh phòng/Chunk phải chạy kiểm tra đồ thị liên thông 4 hướng (`GridCoords.CARDINAL_DIRS`) trước khi đặt người chơi vào bản đồ. Nếu không đạt 100% đường đi thông suốt giữa lối vào, lối ra và mục tiêu nhiệm vụ, bộ sinh tự hạ cấp các vật cản trên đường nối ngắn nhất thành `Ancient Stone Floor` hoặc `Cracked Ruin Pillar` (phá được bằng 1 đòn va chạm bất kỳ).
  2. **Bounded Chain-Reaction Budget**: Trong bộ giải quyết bước 4 của `TurnManager` (Phase 1), mọi chuỗi lan truyền nguyên tố và va chạm domino đi qua một hàng đợi hữu hạn có bộ đếm `chain_depth`. Khi `chain_depth >= 8` hoặc tổng số sự kiện phụ trong 1 lượt chạm `64`, chuỗi tự động hạ nhiệt an toàn và ghi nhận trạng thái cuối cùng.
  3. **Escape Valve**: Cung cấp vật phẩm/cơ chế dịch chuyển cứu hộ hợp lệ về trại gần nhất (*Guild Recall Sigil*) trong chế độ khám phá Overworld để người chơi không bao giờ mất hồ sơ dài hạn vì lỗi địa hình hiếm gặp.

#### R-03: Hạn Mức Miễn Phí Cloudflare D1 & Giới Hạn Chống Gian Lận Async

- **Bản chất sự cố**: Gói miễn phí **Cloudflare Workers + D1** rất hào phóng (`100.000` lượt gọi Worker/ngày, `5.000.000` dòng đọc D1/ngày, `100.000` dòng ghi D1/ngày, `5 GB` lưu trữ) và **không bao giờ tự ngủ đông sau 7 ngày vắng khách** như Supabase Free Tier. Tuy nhiên, một câu truy vấn SQL thiếu chỉ mục trên bảng `leaderboard_runs` có `50.000` dòng sẽ tiêu tốn `50.000` *rows read* chỉ cho **1 lần** mở bảng xếp hạng (chỉ cần 100 người mở là cạn quota 5 triệu dòng đọc!). Song song đó, vì client chạy trên trình duyệt/máy cá nhân, kẻ gian có thể gửi gói `curl` giả mạo điểm số cao vô lý lên API.
- **Giải pháp kiến trúc**:
  1. **Read-Optimized Indexing & Edge Caching**: Mọi truy vấn `GET /api/v1/leaderboard` bắt buộc đi qua composite index `(seed_date, category, score DESC, turns_taken ASC)` kèm `LIMIT 50`, đảm bảo mỗi lượt đọc chỉ quét đúng `<= 50` dòng D1. Kết quả `GET /api/v1/daily` và `GET /api/v1/leaderboard` được gắn header `Cache-Control: public, max-age=60` tại tầng Cloudflare Edge để hàng nghìn người chơi cùng đọc chỉ tốn 1 truy vấn D1 mỗi phút.
  2. **Hard Payload Cap (`< 4 KB`)**: Cả `AsyncClient._check_payload_budget()` ở client lẫn `worker_api.ts` ở biên mạng đều từ chối mọi request body vượt quá `4.096 bytes`. Bố cục `HideoutLayoutSnapshot` và `PlayerShowcasePayload` chỉ lưu mã ID ngắn (`"hat": "beret"`, `[x, z, rot]`), không bao giờ nhúng ảnh hay chuỗi mô tả dài.
  3. **Frictionless Ownership + Lightweight Deterministic Anti-Cheat**:
     - Xác thực quyền sở hữu dòng dữ liệu bằng cặp `player_id` + băm một chiều `SHA-256(device_token)` lưu trên D1 (không lộ token gốc, không bắt người chơi văn phòng đăng ký email).
     - Chặn gian lận bảng xếp hạng Daily bằng 3 lớp: (i) kiểm tra ngưỡng vật lý khả thi (`score_max_per_floor`, `min_turns_per_floor`, `turn_count > 0`); (ii) xác minh tính nhất quán của mã băm dây chuyền `turn_log_checksum` gắn với `daily_seed`; (iii) giới hạn tần suất nộp điểm (`rate limit` theo `player_id` mỗi ngày).

#### R-04: Phình Phạm Vi (Scope Creep) & Trôi Hợp Đồng Giữa Các Phiên AI

- **Bản chất sự cố**: Trong các dự án roguelite thế giới mở lấy cảm hứng từ *Elin* và *Shiren*, cám dỗ nhồi nhét thêm chế tạo phức tạp, hội thoại phân nhánh dài hay hàng chục chỉ số phần trăm lẻ (`+2.3% Crit`) rất dễ làm dự án sa lầy mãi ở giai đoạn khung sườn mà không có vòng lặp chiến thuật sắc gọn.
- **Giải pháp kiến trúc**:
  1. **Nguyên tắc "Spatial Mechanics Over Stat Bloat"**: Mọi vật phẩm mới trong `data/items/` phải trả lời được câu hỏi *"Nó thay đổi vị trí, hướng nhìn, địa hình hoặc chuỗi va chạm trên lưới 4 hướng như thế nào?"*. Nếu chỉ cộng chỉ số thụ động vô hồn, loại bỏ ngay.
  2. **Cosmetic & Show-Off là Phần Thưởng Hạng Nhất**: Thay vì làm phình độ phức tạp hệ thống chiến đấu, chiều sâu cày cuốc hàng trăm giờ được đổ vào việc mở khóa **lớp trang phục Paper-Doll**, **bảng màu nhuộm Dye/Finish**, **cổ vật trưng bày trong Hideout** và **tượng vinh danh Hall of Fame**.
  3. **Phase Gate Discipline**: Không viết code của Phase $N+1$ khi các bài kiểm thử tự động và mục tiêu chơi thử bằng bàn phím của Phase $N$ trong `docs/06_IMPLEMENTATION_ROADMAP.md` chưa xanh 100%.

#### R-05: Sai Lệch Tỷ Lệ & Hỏng Nhuộm Màu Khi Thay Placeholder Bằng Art Vẽ Tay

- **Bản chất sự cố**: Ở Phase 0–1, game chạy bằng 10 tệp PNG sinh tự động từ `tools/generate_placeholders.py`. Đến Phase 2–3, khi thay thế dần bằng pixel art vẽ tay (Aseprite / LibreSprite), chỉ cần họa sĩ xuất ảnh lệch kích thước (`48x48` thay vì `64x64`), đặt nhân vật lơ lửng cách đáy khung 4px, hoặc tô màu áo bằng màu pha không tuân thủ kênh mặt nạ R/G/B, toàn bộ nhân vật sẽ bị chìm chân xuống sàn, lệch khớp giữa áo và tóc, hoặc biến màu xám xịt dưới `paper_doll_dye.gdshader`.
- **Giải pháp kiến trúc**:
  1. **Drop-In Immutable Asset Contract** (chi tiết tại `docs/04_SPRITE_SHADER_CONTRACT.md`): Khóa cứng kích thước khung `64x64 px` cho mọi lớp Paper-Doll (gót chân chạm hàng pixel `y = 63`, trục giữa thân nằm tại cột `x = 31..32`) và `32x32 px` cho mọi ô sàn/vật cản đơn vị.
  2. **RGB Channel-Dominance Masking**: Vùng vải/giáp cần nhận màu nhuộm chính (`dye_primary`) vẽ bằng sắc độ kênh Đỏ trội (`R > G, B`); vùng viền trang trí phụ (`dye_secondary`) dùng kênh Lục trội (`G > R, B`); vùng ngọc/điểm nhấn (`dye_accent`) dùng kênh Lam trội (`B > R, G`); trong khi nét viền tối (`outline`) và màu da ấm trung tính được shader tự động bảo toàn độ sáng và sắc gốc.
  3. **Automated PNG Header Gate**: `tools/verify_phase0.py` đọc trực tiếp chunk nhị phân `IHDR` của toàn bộ tệp `.png` trong kho để cưỡng bức đúng kích thước pixel mà không cần mở trình sửa ảnh, chặn ngay từ vòng Pull Request nếu có tệp xuất sai quy cách.

---

## 4. Danh Sách Kiểm Tra Nhanh Cho Mọi Phiên Vibecoding (Pre-Commit Checklist)

- [ ] Mọi tệp `.gd` vừa tạo/sửa đều `<= 250` dòng và khai báo kiểu tĩnh 100% (biến, tham số, kiểu trả về).
- [ ] Không có chuỗi văn bản người dùng nào viết cứng ngoài `data/i18n/translations.csv`; mọi lời gọi `TranslationHelper.t(&"KEY")` đều khớp khóa có thật.
- [ ] Không xuất hiện `MOUSE_BUTTON_*` hay `InputEventMouseButton`; mọi nút UI mới có `focus_mode = Control.FOCUS_ALL` và điều hướng mượt bằng cả `WASD` lẫn `HJKL`.
- [ ] Không gọi `randi()` / `randf()` toàn cục trong gameplay; sử dụng đúng stream của `DeterministicRNG`.
- [ ] Mọi tệp JSON dữ liệu mới có `"schema_version": 1` và nạp sạch qua `ResourceRegistry`.
- [ ] Chạy `python3 tools/verify_phase0.py` trả về `EXIT CODE 0`.

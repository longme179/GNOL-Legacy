# 04 — Hợp Đồng Kỹ Thuật Sprite HD-2D, Paper-Doll Rig & Palette-Swap Shader (`04_SPRITE_SHADER_CONTRACT.md`)

> **Tài liệu liên kết trong bộ Blueprint GNOL Legacy**:
> - Tổng quan & Mục lục hệ thống: [`MAX_MASTER_PLAN.md`](./MAX_MASTER_PLAN.md) | [`DRAFT_PLAN.md`](./DRAFT_PLAN.md)
> - Thiết kế Gameplay & Tactical Grid: [`01_GDD_CORE.md`](./01_GDD_CORE.md)
> - Schema JSON cho `CosmeticItem` & `DyePalette`: [`02_DATA_SCHEMAS.md`](./02_DATA_SCHEMAS.md)
> - Kiến trúc Scene Tree Godot 4.3+ & `gl_compatibility`: [`03_GODOT4_ARCHITECTURE.md`](./03_GODOT4_ARCHITECTURE.md)
> - Payload Showcase trên Leaderboard & Hideout D1: [`05_ASYNC_BACKEND_CICD.md`](./05_ASYNC_BACKEND_CICD.md)
> - Lộ trình chuyển giao Placeholder sang Hand-Drawn Art: [`06_IMPLEMENTATION_ROADMAP.md`](./06_IMPLEMENTATION_ROADMAP.md) | [`07_VIBECODING_GUARDRAILS.md`](./07_VIBECODING_GUARDRAILS.md)

---

## 1. Triết Lý Mỹ Thuật HD-2D & Mục Tiêu "Zero-Code-Edit Art Swap"

Trong **GNOL Legacy**, hệ thống **Cosmetic & Show-Off (Paper-Doll + Dye Finish + Hideout Mannequin + Hall of Fame Statue)** là trụ cột ưu tiên số #1 về động lực dài hạn. Tuy nhiên, dự án được phát triển theo mô hình **Solo AI Vibecoding** từ Phase 0 đến Phase 2 trước khi thay thế bằng bộ pixel-art vẽ tay hoàn chỉnh ở Phase 3–4.

Để đảm bảo quá trình chuyển đổi từ **Scripted/AI Placeholders** sang **Final Hand-Drawn Pixel Art** không bao giờ làm lệch tâm nhân vật, không gây lỗi cắt xuyên sàn (`floor clipping`), không nhấp nháy chiều sâu (`Z-fighting`) và **không cần sửa bất kỳ một dòng GDScript hay `.tscn` nào**, toàn bộ pipeline hình ảnh phải tuân thủ tuyệt đối hợp đồng toán học trong tài liệu này.

---

## 2. Hợp Đồng Độ Phân Giải Pixel, Tỷ Lệ Không Gian 3D & Toán Học Điểm Neo (`Pivot Math`)

### 2.1. Hằng Số Không Gian Chuẩn (`GridCoords`)

Mọi tính toán giữa lưới chiến thuật 2D (`Vector2i`) và không gian diorama 3D (`Vector3` trên mặt phẳng `XZ`, trục `Y` hướng lên) đều khóa cứng vào hai hằng số bất biến trong `res://scripts/core/grid_coords.gd`:

- **`TILE_SIZE = 1.0` (mét)**: Mỗi ô lưới chiến thuật có kích thước đúng `1.0m x 1.0m` trên mặt phẳng `XZ`. Tâm của ô `(x, z)` nằm tại tọa độ `Vector3(x * 1.0, 0.0, z * 1.0)`.
- **`PIXEL_SIZE = 0.03125` (mét/pixel)**: Bằng đúng `1.0 / 32.0`. Nghĩa là **32 pixel nghệ thuật tương đương chính xác 1.0 mét** trong thế giới 3D.

### 2.2. Bảng Quy Chuẩn Kích Thước Khung Hình (`Resolution Contract`)

| Nhóm Tài Nguyên (`Asset Category`) | Kích Thước Khung (`px`) | Kích Thước Thế Giới (`m`) | Quy Tắc Alpha & Viền | Tiền Tố File Chuẩn |
| :--- | :---: | :---: | :--- | :--- |
| **Paper-Doll Character Layer** (`body`, `armor`, `hair`, `hat`, `cloak_wings`, `weapon`, `aura_vfx`) | `64 x 64 px` | `2.0m x 2.0m` | RGBA 8-bit, Binary Alpha (`0` hoặc `255`), viền tối `1px` (`#1A1420`) | `spr_<slot>_<id>.png` |
| **Environment Floor / Wall Tile** (`stone_floor`, `moss_grass`, `shallow_water`, `ruin_pillar`) | `32 x 32 px` | `1.0m x 1.0m` | RGBA 8-bit, Opaque (`A = 255`), seamless tiling 4 cạnh | `tile_<terrain_id>.png` |
| **Tall Props / Hideout Furniture / Mannequin** | `64 x 64 px` | `2.0m x 2.0m` | RGBA 8-bit, Binary Alpha (`0` hoặc `255`), đế chạm dòng `y = 63` | `prop_<category>_<id>.png` |
| **UI Skill / Item / Status / Telegraph Icons** | `32 x 32 px` | UI 2D (`1x` / `2x` integer scale) | RGBA 8-bit, Nearest filter, viền rõ trên nền tối `#1A1724` | `ico_<domain>_<id>.png` |

**Tại sao nhân vật dùng khung `64 x 64 px` trên ô đất `32 x 32 px`?**
Thân nhân vật thực tế chỉ cao khoảng `46–50 px` (`~1.5m`) và rộng `16–22 px` ở vùng trung tâm khung. Khoảng đệm xung quanh trong khung `64 x 64 px` (`2.0m x 2.0m`) cho phép vẽ vũ khí cán dài (`Relic Staff`, `Halberd`), mũ rộng vành, áo choàng bay, cánh (`Wings`) và hào quang (`Aura VFX`) vươn ra ngoài phạm vi `1.0m` của ô đứng mà **không bao giờ phải thay đổi kích thước khung hay viết mã bù trừ `offset` riêng cho từng món đồ**.

### 2.3. Công Thức Toán Học Bottom-Center Pivot Trên Godot 4 `Sprite3D`

Trong Godot 4, một node `Sprite3D` mặc định với `centered = true` và `offset = Vector2(0, 0)` sẽ đặt tâm hình học của bức ảnh `64 x 64 px` tại gốc tọa độ cục bộ `(0, 0, 0)`, khiến nửa dưới của bức ảnh (`32 px = 1.0m`) chìm xuyên xuống dưới mặt sàn `Y = 0.0`.

Để khóa cứng điểm chạm đất tại chính giữa cạnh đáy của khung `64 x 64 px`, mọi layer `Sprite3D` trong `PaperDollRig` BẮT BUỘC cấu hình như sau:

```gdscript
sprite.pixel_size = 0.03125 # 1.0 / 32.0
sprite.centered = true
sprite.offset = Vector2(0.0, 32.0) # Dịch lên +32 px (+1.0m) theo trục Y cục bộ
sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
sprite.shaded = true
```

**Chứng minh tọa độ pixel trong khung `64 x 64` (`x ∈ [0..63]`, `y ∈ [0..63]` từ trên xuống dưới)**:
- Khi dịch `offset = Vector2(0, 32)`, cạnh đáy của quad (`y_img = 64`) nằm chính xác tại:
  $$Y_{\text{world}} = \left(-\frac{64}{2} + 32\right) \times 0.03125 = 0.000\,\text{m}$$
- Hàng pixel cuối cùng của bức ảnh (`y = 63`, đế giày nhân vật) chiếm dải cao độ `[0.000m .. 0.03125m]`, chạm khít mặt đất `Y = 0.0` mà không lơ lửng cũng không cắt sàn.
- Trục đối xứng ngang đi qua khe giữa hai cột pixel **`x = 31` và `x = 32`**. Mọi layer trang phục phải lấy hai cột `x = 31..32` làm trục sống lưng/trung tâm bàn chân để khi lật ngang (`flip_h = true`) nhân vật không bị giật lệch vị trí!

### 2.4. Cấu Hình Render HD-2D & Bóng Đổ Thật (`gl_compatibility`)

Để tương thích 100% giữa bản **Web HTML5 Single-Threaded (`gl_compatibility`)** trên itch.io và bản **Windows/Linux Desktop**:
1. **`ALPHA_CUT_OPAQUE_PREPASS` + Shader `depth_prepass_alpha`**: Ghi thông tin độ sâu (`Z-depth`) cho các pixel đục (`alpha >= 0.5`) ngay trong bước prepass, đồng thời `discard` hoàn toàn các pixel trong suốt (`alpha < 0.5`). Nhờ đó nhân vật `Sprite3D` đổ bóng 3D sắc nét theo đúng hình dáng pixel lên mặt sàn đá và lên trụ `Cracked Ruin Pillar`, thay vì đổ bóng hình chữ nhật thô.
2. **Nghiêm cấm Semi-Transparent Fringe**: Nghệ sĩ / script xuất ảnh KHÔNG được dùng cọ mềm (`soft brush` hay `anti-aliasing` ở rìa ngoài cùng). Kênh Alpha của rìa ngoài nhân vật chỉ nhận giá trị nhị phân `0` (trong suốt hoàn toàn) hoặc `255` (đục hoàn toàn) để tránh viền halo xám khi bật `depth_prepass_alpha`.
3. **Camera Diorama Chuẩn**: `HD2DCameraRig` khóa góc nghiêng `pitch = -38.0°`, `fov = 35.0°`, `camera_offset = Vector3(0.0, 7.5, 9.5)`. Nhân vật `PaperDollActor` đứng thẳng (`rotation.x = 0°`, không dùng `Y-billboard` tự xoay lộn xộn) để giữ tỷ lệ diorama giấy cắt đặc trưng như *Octopath Traveler* và đảm bảo các lớp `Z-offset` luôn song song tuyệt đối với nhau.

---

## 3. Bố Cục Spritesheet Chuẩn, Thứ Tự Xếp Lớp `Z-Ordering` & Quy Tắc Đặt Tên

### 3.1. Ma Trận Spritesheet Hoạt Ảnh (`Phase 0 Single-Frame -> Phase 1+ Full Atlas`)

Hệ thống hỗ trợ tương thích ngược mượt mà giữa ảnh đơn `64 x 64 px` ở Phase 0 (`hframes = 1, vframes = 1`) và bảng Spritesheet đầy đủ `640 x 256 px` (`10 cột x 4 hàng`, mỗi ô `64 x 64 px`, `hframes = 10, vframes = 4`) từ Phase 1 trở đi:

| Hàng (`Row` / `vframe`) | Hướng Nhìn (`Cardinal Facing`) | Vector Lưới (`Vector2i`) | Ghi Chú Vẽ Tay |
| :---: | :--- | :---: | :--- |
| **Row 0** | **South** (Nhìn xuống camera — Mặc định Phase 0) | `(0, +1)` | Thấy rõ mặt, ngực áo giáp, huy hiệu Guild và vũ khí tay phải |
| **Row 1** | **West** (Nhìn sang trái) | `(-1, 0)` | Góc nghiêng 3/4 trái; Phase 0 có thể dùng tạm `flip_h` từ hướng cơ sở |
| **Row 2** | **East** (Nhìn sang phải) | `(+1, 0)` | Góc nghiêng 3/4 phải (vẽ riêng tay cầm trượng/khiên ở Phase 2+ để bất đối xứng đẹp mắt) |
| **Row 3** | **North** (Quay lưng về camera) | `(0, -1)` | Áo choàng `cloak_back` che lưng; vũ khí/tóc hiển thị phía sau |

**Phân bổ 10 cột hoạt ảnh (`Col 0..9` / `hframes = 10`) trên mỗi hàng**:
- **`Col 0..1` (`idle`, 2 frames @ 3 FPS)**: Nhịp thở nhẹ `1px` ở vai, mũ và chỏm cầu phép thuật.
- **`Col 2..5` (`walk`, 4 frames @ 8 FPS)**: Bước chân dứt khoát khi di chuyển giữa các ô hoặc trong chế độ khám phá.
- **`Col 6..8` (`action`, 3 frames @ 10 FPS)**: `Anticipation` (vung vũ khí) -> `Strike/Cast` (khung tung đòn đẩy/kéo) -> `Follow-through`.
- **`Col 9` (`hit` / `stagger`, 1 frame giữ 0.18s)**: Tư thế choáng khi bị dồn va chạm vào `Cracked Ruin Pillar` (`Wall Slam`).

> **Quy tắc đồng bộ khung (`Lockstep Frame Sync`)**: Khi `PaperDollRig` chuyển sang `frame_coords = Vector2i(col, row)`, TẤT CẢ các layer đang mặc (`Cloak`, `Body`, `Armor`, `Hair`, `Hat`, `Weapon`, `Aura`) đều được gán cùng một `frame_coords` trong cùng một frame render.

### 3.2. Thứ Tự Xếp Lớp Chiều Sâu (`Paper-Doll Z-Layer Stack`)

Dưới góc nhìn camera nghiêng `-38°` từ phía `+Z` nhìn về `-Z`, layer có tọa độ `position.z` lớn hơn sẽ nằm gần camera hơn. Khoảng cách bước nhảy `0.002m` (`2 mm`) đủ nhỏ để mắt người không thấy sự tách lớp khi nhìn nghiêng, nhưng đủ lớn trên bộ đệm `24-bit Depth Buffer` của WebGL2 (`gl_compatibility`, `near = 0.1`, `far = 120.0`) để **triệt tiêu 100% hiện tượng Z-fighting**:

```mermaid
flowchart LR
    Z0["Cloak / Wings\nz = -0.006 m\nspr_cloak_*"] --> Z1["Body Base\nz = 0.000 m\nspr_body_*"]
    Z1 --> Z2["Armor / Outfit\nz = +0.002 m\nspr_armor_*"]
    Z2 --> Z3["Hair\nz = +0.004 m\nspr_hair_*"]
    Z3 --> Z4["Hat / Helm\nz = +0.006 m\nspr_hat_*"]
    Z4 --> Z5["Weapon / Focus\nz = +0.008 m\nspr_weapon_*"]
    Z5 --> Z6["Aura VFX\nz = +0.010 m\nspr_aura_*"]
```

| Thứ Tự | Tên Node `Sprite3D` | Slot Schema (`02_DATA_SCHEMAS.md`) | `position.z` (`m`) | File Placeholder Phase 0 | Vai Trò Hiển Thị |
| :---: | :--- | :--- | :---: | :--- | :--- |
| 1 | `Cloak` | `cloak_wings` | `-0.006` | `spr_cloak_traveler.png` | Áo choàng lữ hành, ba lô cổ vật hoặc cánh phía sau lưng |
| 2 | `Body` | `body` | `0.000` | `spr_body_base.png` | Khung cơ thể gốc, màu da ấm, khuôn mặt và đồ lót mặc định |
| 3 | `Armor` | `armor` | `+0.002` | `spr_armor_guild.png` | Giáp vải/kim loại của Guild đè lên phần thân `Body` |
| 4 | `Hair` | `hair` | `+0.004` | `spr_hair_archivist.png` | Tóc mái và bím tóc học giả phủ trên cổ áo giáp |
| 5 | `Hat` | `hat` | `+0.006` | `spr_hat_beret.png` | Mũ nồi, mũ phù thủy, vương miện hoặc kính bảo hộ đè lên đỉnh tóc |
| 6 | `Weapon` | `weapon` | `+0.008` | `spr_weapon_relic_staff.png` | Trượng cổ vật, móc kéo chiến thuật hoặc khiên cầm phía trước |
| 7 | `AuraVFX` *(Phase 1+)* | `aura_vfx` | `+0.010` | `spr_aura_<id>.png` | Đom đóm cổ ngữ, vầng sáng nguyên tố hoặc hiệu ứng danh hiệu |

*(Lưu ý mở rộng hướng `North` ở Row 3: Khi nhân vật quay lưng `facing == Vector2i(0, -1)`, `PaperDollRig` có thể đảo dấu `Cloak.position.z = +0.007` để áo choàng phủ tự nhiên ra phía ngoài lưng áo giáp mà không cần tách thêm file ảnh).*

### 3.3. Quy Tắc Đặt Tên File Bất Biến (`Drop-In Naming Convention`)

- **Cấu trúc đường dẫn**:
  - Phase 0–2 (Placeholder tự động): `res://assets/sprites/placeholders/spr_<slot_short>_<item_slug>.png` và `tile_<terrain_slug>.png`.
  - Phase 3+ (Hand-drawn chính thức): Ghi đè trực tiếp cùng tên file hoặc đặt tại `res://assets/sprites/final/spr_<slot_short>_<item_slug>.png` thông qua `ResourceRegistry` mà không sửa logic `PaperDollRig`.
- **Quy ước `<slot_short>`**: `body`, `armor`, `hair`, `hat`, `cloak`, `weapon`, `aura`. Chỉ dùng chữ thường `snake_case` (`a-z`, `0-9`, `_`).

---

## 4. Đặc Tả Multi-Channel Palette-Swap & Material Finish Shader

File thực thi: `res://assets/shaders/paper_doll_dye.gdshader` (`shader_type spatial; render_mode depth_prepass_alpha, cull_disabled, diffuse_burley, specular_schlick_ggx;`).

### 4.1. Thuật Toán Nhận Diện Mặt Nạ 3 Kênh RGB (`Channel-Dominance Masking`)

Thay vì bắt họa sĩ phải xuất 2 file riêng biệt cho mỗi trang phục (1 ảnh gốc + 1 ảnh `_mask.png` làm tăng gấp đôi số lần lấy mẫu texture trên WebGL2), **GNOL Legacy** nhúng trực tiếp 3 kênh nhuộm màu vào các vùng vải/giáp/ngọc của file PNG gốc bằng các sắc độ Đỏ thuần (`R-mask`), Lục thuần (`G-mask`) và Lam thuần (`B-mask`), trong khi các vùng **viền đen, da người, gỗ trượng và khóa thép trung tính** được giữ nguyên 100%!

Trong không gian màu tuyến tính (`linear sRGB`, do Godot 4 tự chuyển đổi khi khai báo `uniform sampler2D albedo_texture : source_color, filter_nearest;`), với mỗi pixel `(r, g, b)`:
1. Tính kênh lớn nhất `max_c = max(r, max(g, b))`, kênh nhỏ nhất `min_c = min(r, min(g, b))`, và kênh lớn thứ nhì `second_c = (r + g + b) - max_c - min_c`.
2. **Điều kiện nhận diện pixel thuộc vùng nhuộm (`is_dyed_pixel`)**:
   $$\text{max\_c} > 0.04 \quad \land \quad \text{second\_c} < 0.30 \times \text{max\_c}$$
3. **Bảo toàn sắc độ đổ bóng Pixel-Art (`3-Tone Shading Preservation`)**:
   Chuyển `max_c` về thang cảm nhận `perceptual_val = pow(max_c, 1/2.2)` rồi chia cho mốc trung gian `MIDTONE_REF_SRGB = 200.0 / 255.0 ≈ 0.7843`:
   - Pixel vẽ ở mức **Mid-tone (`200`)** -> `shade = 1.0` -> tái tạo chính xác mã màu Hex của `DyePalette`!
   - Pixel vẽ ở mức **Highlight (`240`)** -> `shade ≈ 1.20` -> tạo mảng sáng bắt đèn 3D tự nhiên.
   - Pixel vẽ ở mức **Shadow (`150`)** -> `shade ≈ 0.75` -> tạo nếp gấp vải sâu và ấm.

### 4.2. Bảng Mã Màu Chuẩn Khi Vẽ Sprite Hỗ Trợ Dye (`Authoring Palette Swatches`)

Họa sĩ pixel-art (hoặc script `tools/generate_placeholders.py`) sử dụng đúng bảng swatch dưới đây trên Aseprite/LibreSprite để đảm bảo **0% nhận diện nhầm**:

| Nhóm Vùng Vẽ | Vai Trò Trong Game | Highlight (`sRGB`) | Mid-tone (`sRGB`) | Shadow (`sRGB`) | Tỷ Lệ Tuyến Tính `second_c / max_c` | Hành Vi Của Shader |
| :--- | :--- | :---: | :---: | :---: | :---: | :--- |
| **Kênh 1 — Primary (`R-Mask`)** | Thân áo choàng, vạt giáp chính, mũ nồi | `#F04040` `(240,64,64)` | `#C82828` `(200,40,40)` | `#961C1C` `(150,28,28)` | `0.037 – 0.059` (`< 0.30`) | Thay bằng `dye_primary` |
| **Kênh 2 — Secondary (`G-Mask`)** | Cầu vai, viền cổ áo, đai mũ, quần, màu tóc | `#40F040` `(64,240,64)` | `#28C828` `(40,200,40)` | `#1C961C` `(28,150,28)` | `0.037 – 0.059` (`< 0.30`) | Thay bằng `dye_secondary` |
| **Kênh 3 — Accent (`B-Mask`)** | Ngọc trượng cổ vật, huy hiệu Guild, ghim mũ | `#4040F0` `(64,64,240)` | `#2828C8` `(40,40,200)` | `#1C1C96` `(28,28,150)` | `0.037 – 0.059` (`< 0.30`) | Thay bằng `dye_accent` + `100% glow_strength` |
| **Preserved — Outline** | Viền pixel ngoài & mắt nhân vật | — | `#1A1420` `(26,20,32)` | — | `max_c = 0.014 < 0.04` | **Giữ nguyên 100%**, lì (`matte`) |
| **Preserved — Warm Skin** | Khuôn mặt, cổ, bàn tay | `#FCD6B4` `(252,214,180)` | `#F0BE96` `(240,190,150)` | `#CD9473` `(205,148,115)` | `0.486 – 0.690` (`>= 0.30`) | **Giữ nguyên 100%**, không bao giờ bị ám màu thuốc nhuộm |
| **Preserved — Wood & Steel** | Thân gỗ trượng, khóa thắt lưng thép | `#C4C6D0` `(196,198,208)` | `#785A3C` `(120,90,60)` | `#58402C` `(88,64,44)` | `0.525 – 0.940` (`>= 0.30`) | **Giữ nguyên 100%** |

### 4.3. Đặc Tả 4 Chất Liệu Bề Mặt (`Material Finishes`) & 4 Bảng Màu Phase 0

Shader áp dụng `METALLIC`, `ROUGHNESS` và `EMISSION` **chỉ lên các pixel đã nhuộm (`is_dyed_pixel == true`)**, giữ cho da mặt và đường viền mực luôn có độ nhám tự nhiên (`ROUGHNESS = 0.92`, `METALLIC = 0.0`). Đặc biệt, kênh `EMISSION` nhận hệ số `1.0 * glow_strength` tại các điểm `Accent (B-mask)` (như lõi pha lê trên `Relic Staff` và ngọc ghim mũ) và `0.22 * glow_strength` trên bề mặt vải phép thuật, kích hoạt hiệu ứng bloom dịu của `WorldEnvironment`:

| `enum_key` (`GameState`) | Chất Liệu (`material_finish`) | `primary_hex` | `secondary_hex` | `accent_hex` | `metallic` | `roughness` | `glow_strength` | Nguồn Mở Khóa (`Unlock Source`) |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :--- |
| `DYE_GUILD_CLASSIC` | `matte` (Dạ len cổ điển) | `#3B5B8C` | `#D9B36C` | `#C84B31` | `0.10` | `0.82` | `0.00` | Mặc định (`DEFAULT_STARTER`) |
| `DYE_EMBER_GOLD` | `metallic` (Giáp ánh kim rèn lửa) | `#9E2A2B` | `#E09F3E` | `#FFF3B0` | `0.65` | `0.32` | `0.12` | Thành tựu `QUEST_PILLAR_BREAKER` |
| `DYE_CELESTIAL_MINT` | `glow` (Lụa bụi tinh linh phát sáng) | `#4ECDC4` | `#E8F8F5` | `#FFE66D` | `0.25` | `0.40` | `0.45` | Thành tựu `QUEST_ARCHIVE_CONDUCTOR` |
| `DYE_TWILIGHT_ARCHIVE` | `celestial` (Tinh vân tím ánh kim + phát sáng) | `#4A306D` | `#A188A6` | `#F4A261` | `0.50` | `0.28` | `0.65` | Bảng vàng `DAILY_SEED_HALL_OF_FAME` |

---

## 5. Quy Trình Từ Scripted/AI Placeholder (Phase 0–2) Sang Hand-Drawn Pixel Art (Phase 3–4)

### 5.1. Giai Đoạn Phase 0–2: Deterministic Scripted & AI-Assisted Placeholders

1. **Sinh tài nguyên chuẩn hóa tức thì bằng Python thuần (`0 dependencies`)**:
   Chạy lệnh:
   ```bash
   python3 tools/generate_placeholders.py --check
   ```
   Script sử dụng `struct` và `zlib` thuần của Python 3 để xuất tất cả 6 layer Paper-Doll (`64x64`) và 4 ô địa hình (`32x32`) hoàn toàn tất định (`byte-for-byte deterministic`), tự động kiểm tra header nhị phân `IHDR` và xác nhận điểm neo đế giày tại `(31, 63)` và `(32, 63)` không bị rỗng.
2. **Quy trình mở rộng bằng AI Pixel-Art Concept (Phase 1–2)**:
   Khi dùng công cụ sinh ảnh AI để phác thảo nhanh hàng chục mẫu mũ, giáp, trượng hoặc nội thất Hideout mới trong giai đoạn thử nghiệm gameplay:
   - **Bước A (Downscale & Grid Snap)**: Đưa phác thảo về lưới pixel thật (`64x64` hoặc `32x32`) bằng thuật toán `Nearest Neighbor` (tuyệt đối không dùng Bicubic/Bilinear).
   - **Bước B (Clean Alpha & Outline)**: Xóa toàn bộ pixel bán trong suốt (`0 < A < 255` -> ép ngưỡng `A = 0` hoặc `A = 255`), bọc lại viền tối `1px` `#1A1420`.
   - **Bước C (Paint R/G/B Dye Masks)**: Tô lại các mảng cần hỗ trợ nhuộm màu bằng đúng 3 dải màu `MASK_R`, `MASK_G`, `MASK_B` ở Mục 4.2.

### 5.2. Checklist Nghiệm Thu 10 Điểm Khi Thay Bằng Hand-Drawn Pixel Art

Trước khi commit bất kỳ asset vẽ tay nào đè lên placeholder, họa sĩ hoặc AI Verifier phải đánh dấu đạt đủ 10 kiểm tra sau:

- [ ] **1. Đúng kích thước khung**: `64 x 64 px` cho một frame đơn (hoặc `640 x 256 px` cho full spritesheet 10x4 của Paper-Doll); `32 x 32 px` cho tile sàn/icon.
- [ ] **2. Căn chuẩn trục chân (`Foot Pivot Alignment`)**: Đế giày nhân vật chạm đúng hàng `y = 63` (hoặc `y = 63 + row * 64` trên sheet 4 hàng), tâm cơ thể nằm giữa hai cột `x = 31` và `x = 32`.
- [ ] **3. Alpha nhị phân sạch (`Binary Alpha`)**: Không tồn tại pixel nào có `1 <= alpha <= 254` ở viền ngoài cùng (tránh răng cưa xám khi bật `ALPHA_CUT_OPAQUE_PREPASS`).
- [ ] **4. Tách biệt Mask & Màu Trung Tính**: Vùng da, mắt, gỗ, thép có `second_c / max_c >= 0.30`; vùng nhuộm Primary/Secondary/Accent có `second_c / max_c < 0.30`.
- [ ] **5. Kiểm tra chồng lớp (`Layer Overlap Test`)**: Khi bật đồng thời `Body + Armor + Hair + Hat + Cloak + Weapon`, tóc mái không đâm xuyên qua vành mũ `Hat` (vì `Hat` nằm ở `+0.006` phía trước `Hair` `+0.004`; các mũ hở trán cần khoét vùng trong suốt để lộ tóc bên dưới).
- [ ] **6. Kiểm tra chu kỳ 4 màu nhuộm (`F2 Dye Cycle Test`)**: Mở `phase0_sandbox.tscn`, nhấn `F2` qua cả 4 bảng màu (`Guild Classic`, `Ember & Gold`, `Celestial Mint`, `Twilight Archive`) — xác nhận da mặt không đổi màu và điểm nhấn `B-mask` phát sáng mượt ở chế độ `glow` / `celestial`.
- [ ] **7. Kiểm tra bóng đổ 3D (`3D Shadow Silhouette`)**: Dưới ánh sáng `DirectionalLight3D`, bóng đổ trên sàn đá khớp đúng hình dáng pixel của nhân vật và vũ khí.
- [ ] **8. Giữ nguyên định dạng PNG RGBA 8-bit không nén mất dữ liệu**: Không dùng WebP lossy hay JPEG cho pixel-art có mặt nạ kênh màu.
- [ ] **9. Tuân thủ tên file `spr_<slot>_<id>.png`**: Khớp 100% với trường `"sprite_path"` trong `data/cosmetics/sample_cosmetics.json`.
- [ ] **10. Chạy xanh bộ kiểm thử tự động**: `python3 tools/verify_phase0.py` trả về `exit code 0`.

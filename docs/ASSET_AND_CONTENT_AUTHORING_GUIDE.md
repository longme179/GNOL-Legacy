# Hướng Dẫn Tạo & Mở Rộng Asset và Nội Dung — GNOL Legacy

> Tài liệu hướng dẫn thực hành đầy đủ bằng tiếng Việt dành cho họa sĩ pixel-art, game designer và lập trình viên muốn **thêm mới hoặc thay thế** sprite, trang phục Paper-Doll, bảng màu nhuộm, tile địa hình, nội thất Hideout, âm thanh, trang bị, kẻ địch, nhiệm vụ, lore và bảng rơi đồ (drop tables) trong **GNOL Legacy** mà **không làm gãy bộ kiểm định tự động**.

---

## Mục Lục
1. [Tổng Quan & Nguyên Tắc Vàng ("Zero-Code-Edit Swap")](#1-tổng-quan--nguyên-tắc-vàng-zero-code-edit-swap)
2. [Quy Chuẩn Sprite, Spritesheet, Pet, Frame, Tile & Prop](#2-quy-chuẩn-sprite-spritesheet-pet-frame-tile--prop)
3. [Shader Nhuộm Đa Kênh `paper_doll_dye.gdshader` & Mã Màu RGB](#3-shader-nhuộm-đa-kênh-paper_doll_dyegdshader--mã-màu-rgb)
4. [Paper-Doll 9 Slot (`cosmetics_catalog.json`) & Dye Palettes (`dye_palettes.json`)](#4-paper-doll-9-slot-cosmetics_catalogjson--dye-palettes-dye_palettesjson)
5. [Ô Địa Hình, Nội Thất Hideout & Ánh Sáng Quần Xã](#5-ô-địa-hình-nội-thất-hideout--ánh-sáng-quần-xã)
6. [Hệ Thống Âm Thanh (`default_bus_layout.tres`, `AudioDirector`, `AudioSynth`)](#6-hệ-thống-âm-thanh-default_bus_layouttres-audiodirector-audiosynth)
7. [Trang Bị, Phụ Tố & 5 Định Luật Chống Phình Chỉ Số](#7-trang-bị-phụ-tố--5-định-luật-chống-phình-chỉ-số)
8. [Kẻ Địch, Quần Xã, Nhiệm Vụ, Lore, Relic, Prestige & Drop Tables](#8-kẻ-địch-quần-xã-nhiệm-vụ-lore-relic-prestige--drop-tables)
9. [Kỷ Luật i18n CSV (`translations.csv`) & GDScript Guardrails](#9-kỷ-luật-i18n-csv-translationscsv--gdscript-guardrails)
10. [Quy Trình Kiểm Định Tự Động Trước Khi Commit](#10-quy-trình-kiểm-định-tự-động-trước-khi-commit)

---

## 1. Tổng Quan & Nguyên Tắc Vàng ("Zero-Code-Edit Swap")

GNOL Legacy được thiết kế theo kiến trúc **Data-Driven** trên **Godot 4.3+ (`gl_compatibility`, đã kiểm chứng trên `4.7.2`)**:

- **Thước đo lưới XZ (`scripts/core/grid_coords.gd`)**:
  - `TILE_SIZE = 1.0` (1 ô lưới = `1.0m` trong không gian 3D).
  - `PIXEL_SIZE = 0.03125` (`1.0 / 32.0`), nghĩa là **32 pixel = 1 mét**, nhân vật `64x64 px` cao bằng 2 ô lưới.
- **Lọc pixel sắc nét**: `project.godot` khóa `textures/canvas_textures/default_texture_filter=0` (**Nearest** — tuyệt đối không mờ nhòe bilinear).
- **100% Keyboard-Only**: Mọi tính năng mới (modal, tab, trang bị, lore, drop table) phải điều khiển hoàn toàn bằng bàn phím qua `InputManager` và `FocusGuard`.
- **Không được để file mồ côi**: Mọi tệp `.png` dưới `assets/sprites/` bắt buộc phải được khai báo trong JSON catalog hoặc `TILE_TEXTURE_PATHS` và có tệp `.png.import` lossless đi kèm.

---

## 2. Quy Chuẩn Sprite, Spritesheet, Pet, Frame, Tile & Prop

Mọi quy chuẩn dưới đây được kiểm tra tự động từng pixel bởi **`tools/audit_sprite_contract.py`**.

### 2.1 Bảng Kích Thước & Quy Tắc Thư Mục (`assets/sprites/`)

| Thư mục & Tiền tố | Kích thước ảnh | Bố cục lưới | Quy tắc Pivot / Pixel bắt buộc |
| :--- | :--- | :--- | :--- |
| `assets/sprites/sheets/spr_*.png` | **`256 x 256 px`** | `4 x 4` ô (`64 x 64 px`/ô) | Hàng `0..3`: **South / West / East / North**. Cột `0..3`: **idle / walk / action / hit**. Cả 4 cột trong mỗi hàng phải **khác nhau từng phần**. Lớp `spr_body_*` bắt buộc có pixel đục (`alpha = 255`) tại `(31, 63)` và `(32, 63)` trong **tất cả 16 ô**. Các lớp khác (`armor`, `hair`, `hat`, `cloak`, `weapon`, `aura`) phải có `>= 8` pixel đục mỗi ô. |
| `assets/sprites/placeholders/spr_*.png` | **`64 x 64 px`** | `1 x 1` frame đơn | `spr_body_base.png` bắt buộc có pixel đục tại `(31, 63)` và `(32, 63)` (bottom-center). |
| `assets/sprites/pets/pet_*.png` | **`128 x 128 px`** | `4 x 4` ô (`32 x 32 px`/ô) | `offset = Vector2(0, 16)`. Mỗi ô `32x32` bắt buộc có pixel đục chạm chân tại `(15, 31)` và `(16, 31)`, và 4 cột trong mỗi hàng phải khác nhau. |
| `assets/sprites/frames/frame_*.png` | **`32 x 32 px`** | `1 x 1` biểu tượng | Khung danh hiệu UI (`title_frame`), `supports_dye: false`. |
| `assets/sprites/props/prop_*.png` | **`64 x 64 px`** | `1 x 1` vật phẩm | Tối thiểu `>= 32` pixel đục. Nếu `layer` là `SOLID_FURNITURE` hoặc `WARM_LIGHT` với `blocks_movement: true`, phải chạm đất tại `(31, 63)` và `(32, 63)` và **không có khoảng trống ngang bị đứt đoạn** theo chiều dọc. Nếu `blocks_movement: false` (thảm/tranh/đèn tường), tâm khối ngang (`COM_x`) phải nằm trong `[20.0, 44.0]`. Riêng `WARM_LIGHT` treo tường (`blocks_movement: false`) **cấm vẽ pixel ở hàng đáy `y = 63`**. |
| `assets/sprites/placeholders/tile_*.png` | **`32 x 32 px`** | `1 x 1` ô lưới | **100% đục (`1024/1024` pixel có `alpha = 255`)** và nối liền mạch 4 cạnh (`seamless`). |

> **Lưu ý lịch sử tài liệu**: Tài liệu Phase 0 (`docs/04_SPRITE_SHADER_CONTRACT.md`) từng phác thảo layout `640x256` (`10x4`) cho tương lai, nhưng mã nguồn runtime thực tế (`scripts/hd2d/paper_doll_rig.gd`, `scripts/core/resource_registry_cosmetics.gd`) và `tools/audit_sprite_contract.py` khóa cứng chuẩn **`256x256` (`4x4`)** cho mọi sheets nhân vật.

### 2.2 Quy Chuẩn Định Dạng PNG & Tệp `.import`

1. **Định dạng PNG**: Bắt buộc **8-bit RGBA** (`bit_depth = 8`, `color_type = 6`, không interlaced).
2. **Binary Alpha tuyệt đối**: Chỉ chấp nhận `alpha = 0` (trong suốt hoàn toàn) hoặc `alpha = 255` (đục hoàn toàn). **Cấm mọi pixel bán trong suốt (`1 <= alpha <= 254`)** — tắt Anti-Aliasing và Feather khi xuất từ Aseprite/Photoshop/Krita.
3. **Cấu hình Import của Godot**: Mỗi tệp `.png` cần tệp `.png.import` tương ứng chứa `compress/mode=0` (Lossless) để không bị nén mờ VRAM. Khi mở `godot --headless --import --quit`, kiểm tra lại `.png.import` để bảo đảm `compress/mode=0`.
4. **Hàng 4 hướng (`South / West / East / North`)**:
   - Hàng `0`: Quay mặt xuống (**South**, hướng camera)
   - Hàng `1`: Quay mặt trái (**West**)
   - Hàng `2`: Quay mặt phải (**East**)
   - Hàng `3`: Quay mặt lên (**North**, quay lưng lại camera — `PaperDollRig` tự động đẩy lớp `Cloak` lên `z = +0.007` để áo choàng che lưng đúng chiều sâu!).

---

## 3. Shader Nhuộm Đa Kênh `paper_doll_dye.gdshader` & Mã Màu RGB

Shader `assets/shaders/paper_doll_dye.gdshader` đổi màu trang phục theo thời gian thực dựa trên kênh RGB tách biệt của ảnh gốc.

### 3.1 Công Thức Tách Kênh Trong Shader & Ngưỡng Kiểm Định

Trong không gian tuyến tính (`linear`), shader nhận diện một pixel là **vùng được nhuộm** khi:

```glsl
max_c > 0.04 && second_c < max_c * 0.30
```

Tuy nhiên, `tools/audit_sprite_contract.py` kiểm tra nghiêm ngặt hơn ở ngưỡng **`second_c / max_c < 0.18`** trên mọi pixel thuộc vùng nhuộm để chống lem màu khi chuyển đổi sRGB → Linear.

- **Kênh Red (`MASK_R`)** → Nhận màu `dye_primary` (`22%` glow nếu bảng màu có phát sáng).
- **Kênh Green (`MASK_G`)** → Nhận màu `dye_secondary` (`22%` glow).
- **Kênh Blue (`MASK_B`)** → Nhận màu `dye_accent` (**100% `glow_strength` + hiệu ứng `celestial_shimmer` nếu `glow_strength >= 0.55`**).

### 3.2 Bảng Mã Màu Vẽ Chuẩn (`tools/pixel_art_primitives.py`)

Hãy dùng chính xác các mã RGB sau khi vẽ pixel art để bảo đảm không bị `audit_sprite_contract.py` báo lỗi:

| Nhóm màu | Tên hằng | Bảng màu RGB (Highlight / Midtone / Shadow) | Tác dụng trong Shader |
| :--- | :--- | :--- | :--- |
| **Kênh Đỏ (Primary)** | `MASK_R` | `(240,64,64)` / `(200,40,40)` / `(150,28,28)` | Nhuộm theo `primary_hex` |
| **Kênh Lục (Secondary)** | `MASK_G` | `(64,240,64)` / `(40,200,40)` / `(28,150,28)` | Nhuộm theo `secondary_hex` |
| **Kênh Lam (Accent/Glow)** | `MASK_B` | `(64,64,240)` / `(40,40,200)` / `(28,28,150)` | Nhuộm theo `accent_hex` + phát sáng chính |
| **Viền tối bảo toàn** | `OUTLINE` / `OUTLINE_SOFT` | `(26,20,32)` / `(44,34,52)` | Giữ nguyên, không bao giờ bị nhuộm |
| **Da nhân vật** | `SKIN` | `(252,214,180)` / `(240,190,150)` / `(205,148,115)` | Giữ nguyên, luôn matte (`roughness = 0.92`) |
| **Gỗ tự nhiên** | `WOOD` | `(150,112,76)` / `(120,90,60)` / `(88,64,44)` | Giữ nguyên màu gỗ ấm |
| **Thép / Kim loại trung tính** | `METAL` | `(196,198,208)` / `(150,152,164)` / `(104,106,120)` | Giữ nguyên màu thép |
| **Trắng ngà** | `WHITE` | `(250,250,246)` | Giữ nguyên |

> **Cảnh báo `supports_dye: false`**: Tất cả các trang phục `body` (`spr_body_*.png`) đặt `supports_dye: false`, do đó **tuyệt đối không được chứa bất kỳ pixel nào rơi vào vùng R/G/B thuần** (bộ kiểm định kiểm tra `0` pixel nhuộm trên các sheet có `supports_dye: false`).

---

## 4. Paper-Doll 9 Slot (`cosmetics_catalog.json`) & Dye Palettes (`dye_palettes.json`)

### 4.1 7 Lớp Hiển Thị Trên `PaperDollRig` + 2 Slot Mở Rộng

Trong `scripts/hd2d/paper_doll_rig.gd` (`LAYER_SPECS`) và `scripts/core/resource_registry_cosmetics.gd` (`VALID_SLOTS`), hệ thống có tổng cộng **9 slot** (`cosmetics_catalog.json`):

1. `cloak_wings` — Node `Cloak` (`z = -0.006`, tự động đổi thành `+0.007` khi quay hướng North)
2. `body` — Node `Body` (`z = 0.000`, `supports_dye = false`)
3. `armor` — Node `Armor` (`z = +0.002`)
4. `hair` — Node `Hair` (`z = +0.004`)
5. `hat` — Node `Hat` (`z = +0.006`)
6. `weapon` — Node `Weapon` (`z = +0.008`)
7. `aura_vfx` — Node `AuraVFX` (`z = +0.010`)
8. `pet` — Thú cưng chạy theo qua `PetFollower3D` (`128x128`, tự ẩn trong Combat)
9. `title_frame` — Khung danh hiệu UI `TitleFrameBadge` (`32x32`, `supports_dye = false`)

### 4.2 Mẫu Khai Báo Trong `data/cosmetics/cosmetics_catalog.json`

```json
{
  "id": "cosmetic_hat_archivist_beret_v2",
  "slot": "hat",
  "name_key": "COSMETIC_HAT_BERET_V2_NAME",
  "desc_key": "COSMETIC_HAT_BERET_V2_DESC",
  "rarity": "RARE",
  "sprite_path": "res://assets/sprites/sheets/spr_hat_beret_v2.png",
  "frame_size_px": [64, 64],
  "sheet_grid": [4, 4],
  "pivot_offset_px": [0, 32],
  "z_layer_offset": 0.006,
  "supports_dye": true,
  "unlock_source": "MASTERY_BIOME_GUILDLANDS"
}
```

### 4.3 Mẫu Khai Báo Bảng Màu Trong `data/cosmetics/dye_palettes.json`

Hiện có **27 bảng màu** chia đều cho 4 chất liệu (`matte`, `metallic`, `glow`, `celestial`, tối thiểu 5 bảng mỗi loại). Riêng chất liệu `celestial` bắt buộc `glow_strength >= 0.55` để kích hoạt hiệu ứng lấp lánh trên kênh B:

```json
{
  "id": "dye_vermilion_scribe",
  "enum_key": "DYE_VERMILION_SCRIBE",
  "name_key": "DYE_VERMILION_SCRIBE",
  "desc_key": "DYE_VERMILION_SCRIBE_DESC",
  "primary_hex": "#A63A32",
  "secondary_hex": "#E2C078",
  "accent_hex": "#6EE7B7",
  "material_finish": "celestial",
  "metallic": 0.35,
  "roughness": 0.30,
  "glow_strength": 0.70,
  "unlock_source": "PRESTIGE_HEAT_6"
}
```

---

## 5. Ô Địa Hình, Nội Thất Hideout & Ánh Sáng Quần Xã

### 5.1 Ô Địa Hình (`data/tiles/tactical_tiles.json`)

Khi thêm hoặc sửa tile chiến thuật (`32x32 px`, 100% opaque, seamless):
1. Đặt ảnh vào `assets/sprites/placeholders/tile_<ten>.png`.
2. Khai báo trong `data/tiles/tactical_tiles.json`:
   ```json
   {
     "id": "moss_grass",
     "name_key": "TILE_MOSS_GRASS",
     "desc_key": "TILE_MOSS_GRASS_DESC",
     "category": "BASE_TERRAIN",
     "walkable": true,
     "blocks_los": false,
     "default_ttl": -1,
     "structural_hp": 0,
     "texture_path": "res://assets/sprites/placeholders/tile_moss_grass.png"
   }
   ```
3. **Quan trọng**: Nếu thêm loại tile mới hoàn toàn cho 3D renderer, hãy cập nhật từ điển **`TILE_TEXTURE_PATHS`** trong cả hai tệp:
   - `scripts/hd2d/arena_wave_builder.gd`
   - `scripts/world/chunk_streamer_3d.gd`

### 5.2 Nội Thất Hideout (`data/hideout/furniture_catalog.json`)

Mỗi món nội thất (hiện có 32 món) cần:
- Ảnh `64x64 px` trong `assets/sprites/props/prop_<id>.png`.
- `short_code` gồm **2–4 ký tự ASCII duy nhất** dùng cho `HideoutSerializer` để đóng gói snapshot chia sẻ dưới **4 KB** (`4096 bytes`).
- `layer` thuộc 1 trong 4 lớp: `FLOOR_RUG`, `SOLID_FURNITURE`, `WALL_DECOR`, `WARM_LIGHT`.
- Nếu là `WARM_LIGHT`, thêm `"light_color"`, `"light_energy"`, `"light_range"`.

```json
{
  "id": "furn_copper_lantern_stand",
  "short_code": "cls",
  "layer": "WARM_LIGHT",
  "footprint": [1, 1],
  "blocks_movement": true,
  "sprite_path": "res://assets/sprites/props/prop_copper_lantern_stand.png",
  "name_key": "FURNITURE_COPPER_LANTERN_STAND_NAME",
  "desc_key": "FURNITURE_COPPER_LANTERN_STAND_DESC",
  "light_color": "#FFC278",
  "light_energy": 1.15,
  "light_range": 5.5,
  "unlock_source": "DEFAULT_STARTER"
}
```

### 5.3 Ánh Sáng Quần Xã (`data/world/biomes.json` & `BiomeLightingDirector`)

Mỗi quần xã trong `data/world/biomes.json` quy định `recommended_loot_tier_range`, `tile_weights`, `hazard_affinities`, `noise_config` và khối `ambient_palette` cho `scripts/hd2d/biome_lighting_director.gd`:
- Tương thích WebGL2 / `gl_compatibility` (chỉ dùng `Environment.BG_COLOR`, `AMBIENT_SOURCE_COLOR`, `TONE_MAPPER_FILMIC`, không dùng SDFGI/SSAO nặng).
- 4 quần xã chuẩn (`test_overworld_generation.gd` kiểm tra `biome_ids.size() == 4`): `mossy_guildlands`, `sunken_aqueducts`, `ember_basalt_ruins`, `frostglass_conservatory`.

---

## 6. Hệ Thống Âm Thanh (`default_bus_layout.tres`, `AudioDirector`, `AudioSynth`)

GNOL Legacy dùng cấu hình 3 bus nhẹ tương thích Web HTML5 trong `default_bus_layout.tres`:

```text
Master (0.0 dB, tắt tiếng tức thì bằng phím M)
├── BGM (-8.0 dB khi chơi, tự hạ về -14.0 dB khi mở PauseModal)
└── SFX (-2.0 dB, pool 4 AudioStreamPlayer xoay vòng)
```

- **Âm thanh tổng hợp tất định (`scripts/core/audio_synth.gd`)**:
  - Toàn bộ 7 SFX hiện có (`step_stone`, `step_water`, `pillar_collapse`, `page_flip`, `combat_hit`, `ui_confirm`, `ui_chime`) và nhạc nền lo-fi được tổng hợp thành PCM16 `AudioStreamWAV` (`22050 Hz` cho SFX, `16000 Hz` cho BGM) từ `SYNTH_SEED = 0x474E4F4C` — giữ dung lượng bản build cực nhỏ và không lệ thuộc tệp MP3/OGG ngoài.
- **Tích hợp `AudioDirector` (`scripts/autoload/audio_director.gd`)**:
  - Tự động mở khóa WebAudio ngay ở lần bấm phím `InputEventKey` đầu tiên.
  - Phím **`M`** (`action_toggle_mute`) tắt/mở bus `Master` trong `< 1 frame` và lưu trạng thái vào `GameSettings` (`profile_meta.json`).
  - Muốn phát SFX mới ở bất kỳ hệ thống nào mà không tạo tham chiếu cứng:
    ```gdscript
    EventBus.sfx_requested.emit(&"ui_chime")
    ```
  - Muốn thay bằng tệp `.wav`/`.ogg` thu sẵn trong `assets/audio/`, chỉ cần nạp `load(...) as AudioStream` vào `_sfx_bank[&"<ten_sfx>"]` trong `AudioDirector._ready()` hoặc `AudioSynth.build_sfx_bank()`.

---

## 7. Trang Bị, Phụ Tố & 5 Định Luật Chống Phình Chỉ Số

Mọi trang bị và phụ tố được kiểm soát gắt gao bởi **`tools/simulate_combat_balance.py`**.

### 7.1 5 Định Luật Chống Phình Chỉ Số (Anti-Stat-Bloat Laws)

| Định luật | Giới hạn cứng được `simulate_combat_balance.py` ép buộc |
| :--- | :--- |
| **Law 1 — Sát thương & Máu nhỏ gọn** | `items_catalog.json`: **`0 <= base_damage <= 3`** (`sample_items.json`: `0..4`). Kẻ địch: **`2 <= max_hp <= 10`**, `0 <= armor <= 2`, `0 <= move_range <= 4`, intent `0 <= base_damage <= 4`. |
| **Law 2 — Không phần trăm ảo (`%`)** | **Cấm ký tự `"%"`** ở mọi file JSON cân bằng và **cấm tuyệt đối** các key: `crit_chance`, `crit_damage`, `crit_pct`, `evasion_pct`, `dodge_chance`, `damage_pct`, `attack_pct`, `hp_multiplier`, `atk_multiplier`. |
| **Law 3 — Kinh tế lượt & Cooldown** | `0 <= cooldown_turns <= 5` (vũ khí/kỹ năng giảm cooldown ở T9+ vẫn giữ sàn `>= 2`), `0 <= range_min <= range_max <= 6`, không có `cooldown_reduction`, `extra_turn`, `extra_action`, `reset_cooldown`, và không thể OTK `enemy_mortar_sentinel` / `enemy_archive_golem` ngay Lượt 1 bằng đòn trực diện. |
| **Law 4 — Giới hạn dây chuyền tất định** | Đẩy/kéo `0 <= displacement_distance <= 2`, `0 <= wall_slam_bonus_damage <= 2`, `free_dash <= 2`, độ sâu dây chuyền `<= 16`, BFS tối đa `24` ô, tối đa `64` sự kiện phụ mỗi lượt. |
| **Law 5 — Trần Burst Tổ Hợp (`<= 10`)** | Tổ hợp tối đa 3 phụ tố hợp lệ trên bất kỳ trang bị nào (và trần 4 slot trang bị) không được vượt quá **`10`** sát thương đơn mục tiêu. |

### 7.2 Cấu Trúc `data/items/items_catalog.json` (Hiện có 40 món)

4 giá trị hợp lệ duy nhất của `equip_slot` (`ItemInstance.VALID_SLOTS`): `"weapon"`, `"offhand"`, `"cloak"`, `"trinket"`.
> **Lưu ý**: `cosmetic_visual_id` phải trỏ tới một ID `256x256` sheet hợp lệ trong `cosmetics_catalog.json` (ví dụ `cosmetic_weapon_*`, `cosmetic_armor_*`, `cosmetic_cloak_*`, `cosmetic_hat_*` — **không** dùng `cosmetic_pet_*` `128x128` vì `RelicPedestal3D` hiển thị vật phẩm trên bệ bằng khung 4x4).

```json
{
  "id": "item_briar_thorn_rod",
  "base_id": "thorn_rod",
  "name_key": "ITEM_BRIAR_THORN_ROD_NAME",
  "desc_key": "ITEM_BRIAR_THORN_ROD_DESC",
  "equip_slot": "weapon",
  "category": "ROD",
  "min_tier": 1,
  "max_tier": 10,
  "base_damage": 2,
  "element": "WIND",
  "range_min": 1,
  "range_max": 3,
  "cooldown_turns": 1,
  "tactical_action": {
    "verb": "PULL",
    "target_shape": "CARDINAL_RAY",
    "displacement_distance": 1,
    "wall_slam_bonus_damage": 1,
    "stagger_on_wall_slam": true,
    "tile_effect": "NONE"
  },
  "cosmetic_visual_id": "cosmetic_weapon_gust_wand",
  "tags": ["displacement_pull", "element_wind"]
}
```

### 7.3 Cấu Trúc `data/items/tactical_affixes.json` (26 Phụ Tố, Pool `A..E`)

Mỗi phụ tố phải thuộc 1 trong 5 pool (`A..E`), có `tags` tương thích với `incompatible_tag_pairs` (ví dụ không ghép `element_fire` + `element_frost`, hay `anti_displacement` + `displacement_push`), và `allowed_categories` hợp lệ.

---

## 8. Kẻ Địch, Quần Xã, Nhiệm Vụ, Lore, Relic, Prestige & Drop Tables

### 8.1 Kẻ Địch (`data/enemies/sample_enemies.json`, Hiện có 12 Quái Vật)

- `max_hp` bắt buộc trong **`2..10`**, `armor` trong **`0..2`**, `move_range` trong **`1..4`**, mỗi intent có `base_damage` trong **`0..4`** và `cooldown_turns` trong **`0..4`**.
- `intent_family` phải thuộc 7 họ được hỗ trợ trong `IntentExecutor` (`LINEAR_CHARGE`, `MELEE_CLEAVE`, `ELEMENTAL_SEED`, `GRAPPLING_FORCE`, `REACTIVE_STANCE`, `LOBBED_MORTAR`, `SUMMON_ANCHOR`).
- **Tô màu tự động (`scripts/hd2d/enemy_actor.gd`)**: Thêm mã màu RGB + `metallic` / `roughness` / `glow` cho `enemy_id` mới vào hằng `ENEMY_PALETTES` trong `enemy_actor.gd` (nếu thiếu sẽ fallback về palette của `enemy_ruin_beetle`).
- **Hợp đồng chiến trường Rift (`data/world/rift_modifiers.json`)**: Có thể bổ sung `squad_synergies` gắn với `biome_id`, `enemy_ids` và `hazard_combo_id` mới.

### 8.2 Bảng Rơi Đồ & Nguồn Mở Khóa (`data/items/drop_tables.json`)

Tệp `data/items/drop_tables.json` (`schema_version: 1`) được nạp qua `ResourceRegistry` -> `LootDropTables` -> `LootGenerator.generate_item(..., biome_id)` và hiển thị trực tiếp trong tab **`DROPS`** của `ArchiveCodexModal`:
- **`biome_pools`**: ánh xạ từng quần xã (`mossy_guildlands`, `sunken_aqueducts`, `ember_basalt_ruins`, `frostglass_conservatory`) tới `tier_range`, danh sách `weighted_items` (`item_id`, `weight`), `preferred_affix_tags` và `featured_relic_ids`.
- **`rift_tier_bands`**: phân tầng rơi đồ theo tầng Rift (`T1-T2`, `T3-T4`, `T5-T6`, `T7-T8`, `T9-T10`), quy định `floor_min..floor_max`, `guaranteed_rarity_floor` và `unlock_source_tag`.

### 8.3 Nhiệm Vụ (`data/progression/mastery_quests.json`, 20 Quests)

- Các nhóm nhiệm vụ: `TACTICAL_MASTERY`, `MONSTER_MASTERY`, `BIOME_ECOLOGY`, `ARCHIVE_COLLECTION`, `STORY_EXPEDITION`.
- Các biến đếm được `scripts/progression/mastery_tracker.gd` tự động theo dõi:
  - `kills_<enemy_id>`, `biome_clears_<biome_id>`, `pillar_slam_kills`, `chasm_kills`, `wet_lightning_chain_3plus`, `relics_donated`, `oil_ignite_triggers`, `ice_slide_triggers`, `enemies_defeated_total`, `rift_floors_cleared`, `max_rift_floor_reached`, `prestige_clears`.
- Mỗi `reward_id` (`DYE_PALETTE`, `COSMETIC`, `HIDEOUT_EXPANSION`, `TITLE_KEY`) phải tồn tại thật trong catalog tương ứng (hoặc `translations.csv` đối với `TITLE_KEY`).

### 8.4 Cổ Vật (`data/progression/relic_archive.json`, 16 Relics) & Lore (`data/progression/lore_entries.json`, 12 Entries)

- **Cảnh báo thứ tự Relic**: **3 phần tử đầu tiên (`index 0..2`)** của `relic_archive.json` (`relic_oak_push_staff`, `relic_storm_conduit`, `relic_chronicle_hookblade`) **phải giữ nguyên vị trí** vì `scripts/tests/test_archive_and_mastery.gd` kiểm thử điều hướng con trỏ trên 3 relic này. Luôn thêm relic mới vào **cuối mảng `relics`**.
- **Lore Entries (`data/progression/lore_entries.json`)**: Mỗi entry trong mảng `"entries"` gồm `id`, `biome_id`, `chapter`, `i18n_name_key`, `i18n_desc_key`, `i18n_lore_key`, `linked_item_id`, `linked_enemy_id` — hiển thị trong tab **`LORE`** của `ArchiveCodexModal`. (Giữ 2 tab đầu tiên của `ArchiveCodexModal.TABS` là `&"RELICS"` và `&"MASTERY"` tại index `0` và `1` để không vỡ test điều hướng `Q`/`E`).

### 8.5 Prestige (`data/progression/prestige_tiers.json`, Heat `0..10`)

Mỗi bậc `heat_level` từ `0` đến `10` cấu hình `modifier_type`, `modifier_params`, `mythic_weight_bonus` và `rewards`, được `ResonancePrestigeModifier` áp dụng và `PrestigeSelectorModal` (phím **`P`**) chọn trực tiếp.

---

## 9. Kỷ Luật i18n CSV (`translations.csv`) & GDScript Guardrails

### 9.1 Quy Tắc `data/i18n/translations.csv`

- File CSV bắt buộc giữ header `keys,en` ở dòng 1.
- Mọi khóa `*_key`, `i18n_*_key`, `TITLE_KEY` trong JSON và mọi lời gọi `tr("KEY")` / `TranslationHelper.t(&"KEY", {...})` trong `.gd` **phải tồn tại** trong `translations.csv` với cột `en` không rỗng và không trùng lặp khóa.
- Placeholder chỉ dùng dạng **`{snake_case}`** (ví dụ `{turn}`, `{biome_name}`).

### 9.2 Kỷ Luật Mã Nguồn GDScript (`tools/verify_phase2.py`)

Nếu bạn viết hoặc sửa tệp `.gd` trong `scripts/`, mọi quy tắc sau đều là **bắt buộc**:
1. **Giới hạn độ dài**: Tối đa **`250` dòng / tệp `.gd`** (khuyến khích tách file helper khi chạm ~200 dòng).
2. **Static Typing 100%**: Khai báo rõ kiểu cho mọi `var`, `const`, tham số hàm và giá trị trả về (`-> Type`).
3. **Cấm `:=`**: Không dùng suy diễn kiểu `:=` (viết tường minh `var x: int = 1`).
4. **Cấm chuột**: Không dùng `MOUSE_BUTTON_*` hay `InputEventMouseButton`.
5. **RNG Tất Định 100%**: Cấm `randi()`, `randf()`, `randi_range()`, `randf_range()`, `randomize()`, `shuffle()`, `pick_random()` trong logic gameplay; luôn dùng `DeterministicRNG`.
6. **Quản lý Focus Modal**: Mọi modal mới phải đăng ký với `FocusGuard` và gọi `grab_focus()` an toàn khi đóng/mở.

---

## 10. Quy Trình Kiểm Định Tự Động Trước Khi Commit

Chạy đầy đủ chuỗi lệnh sau tại thư mục gốc dự án (`GNOL-legacy/`) sau mỗi lần thêm asset hoặc dữ liệu mới — **tất cả phải trả về mã thoát `0`**:

```bash
# 1. Nếu cần tái sinh placeholder / kiểm tra bộ sprite mẫu:
# python3 tools/generate_placeholders.py

# 2. Kiểm định 100% PNG, alpha nhị phân, pivot, RGB dye mask, tiles & dye palettes
python3 tools/audit_sprite_contract.py

# 3. Kiểm định 5 Định luật chống phình chỉ số, 10k loot sim & Prestige Heat 0..10
python3 tools/simulate_combat_balance.py

# 4. Kiểm định toàn bộ hợp đồng Phase 0 -> Phase 3 (verify_phase3.py tự gọi phase 2 -> 1 -> 0) + GDScript guardrails + i18n
python3 tools/verify_phase3.py

# 5. Kiểm định Worker + D1 SQLite cục bộ (Node.js 22+)
node --experimental-strip-types tools/local_worker_d1_harness.mjs --selftest

# 6. Cổng phát hành tổng thể (Export presets, SaveWebSync, Phase 4 tests gồm test_p4_t6_content_ci.gd & bundle < 256 MB)
python3 tools/verify_release_build.py
```

Nếu một trong các lệnh trên báo lỗi, đọc chính xác dòng thông báo (`[Check N]`) để sửa đúng tệp JSON/PNG/CSV trước khi tạo commit.

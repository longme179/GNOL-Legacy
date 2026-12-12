# 02. DATA SCHEMAS, TYPED RESOURCE CONTRACTS & i18n SPECIFICATION

> **Tài liệu thuộc hệ thống Blueprint GNOL Legacy**:
> - Tổng quan & Chỉ mục: [MAX_MASTER_PLAN.md](./MAX_MASTER_PLAN.md) | [DRAFT_PLAN.md](./DRAFT_PLAN.md)
> - Thiết kế Gameplay & Tactical IQ: [01_GDD_CORE.md](./01_GDD_CORE.md)
> - Kiến trúc Godot 4.3+ & Autoloads: [03_GODOT4_ARCHITECTURE.md](./03_GODOT4_ARCHITECTURE.md)
> - Quy chuẩn Sprite HD-2D & Dye Shader: [04_SPRITE_SHADER_CONTRACT.md](./04_SPRITE_SHADER_CONTRACT.md)
> - Hạ tầng Async Cloudflare Workers + D1: [05_ASYNC_BACKEND_CICD.md](./05_ASYNC_BACKEND_CICD.md)
> - Lộ trình Triển khai & Guardrails: [06_IMPLEMENTATION_ROADMAP.md](./06_IMPLEMENTATION_ROADMAP.md) | [07_VIBECODING_GUARDRAILS.md](./07_VIBECODING_GUARDRAILS.md)

---

## 1. Kiến trúc Quản lý Phiên bản Schema & Hợp đồng Nạp `Resource` Tĩnh (`schema_version: 1`)

### 1.1 Triết lý Data-Driven & Bảo mật Định dạng JSON

Toàn bộ dữ liệu tĩnh của **GNOL Legacy** (vật phẩm, phụ tố chiến thuật, kẻ địch, trang phục Paper-Doll, bảng màu nhuộm, bố cục góc trú ẩn cá nhân, nhiệm vụ dài hạn) đều được lưu trữ dưới dạng tệp **UTF-8 JSON thuần túy** trong thư mục `res://data/` kết hợp với bảng chuỗi đa ngôn ngữ `res://data/i18n/translations.csv`.

Thiết kế này giải quyết đồng thời 4 bài toán cốt lõi cho quy trình **AI Vibecoding dài hạn**:
1. **Dễ đọc, dễ kiểm thử tự động (Diff-friendly & CI-verifiable)**: Mọi thay đổi dữ liệu đều có thể kiểm tra tức thì bằng script Python chuẩn (`tools/verify_phase0.py`) trên GitHub Actions mà không cần khởi chạy Godot Editor có giao diện đồ họa.
2. **Chống lỗi thực thi mã độc từ tệp `.tres` (Zero Untrusted Script Injection)**: Trong Godot 4, việc gọi `ResourceLoader.load()` trực tiếp trên tệp `.tres` hoặc `.res` từ ổ đĩa người dùng (`user://`) hoặc từ mạng (`Hideout Visiting`) có nguy cơ kích hoạt `GDScript` nhúng bên trong tệp. Bằng cách khóa chặt định dạng trao đổi ở **JSON thuần túy** và ánh xạ thủ công qua lớp `ResourceRegistry` có kiểm tra kiểu tĩnh (`static typing`), dự án loại bỏ 100% bề mặt tấn công này.
3. **Tách biệt hoàn toàn Dữ liệu (Data), Hiển thị (View) và Chuỗi văn bản (`i18n`)**: Không một tệp JSON hay script `.gd` nào được phép chứa văn bản tiếng Anh hiển thị trực tiếp lên UI; mọi tên gọi và mô tả bắt buộc tham chiếu qua khóa `*_key` (ví dụ `ITEM_STORM_CONDUIT_ROD_NAME`) trong `data/i18n/translations.csv`.
4. **Đồng nhất giữa Local Gameplay và Cloudflare D1 Async Backend**: Cấu trúc `HideoutLayoutSnapshot` và `PlayerShowcasePayload` trong client Godot trùng khớp 1:1 với cột JSON lưu trên Cloudflare D1 (`< 4 KB`), giúp hiển thị tượng đài vinh danh (Hall of Fame statues) và ghé thăm phòng bạn bè mà không cần bước biên dịch trung gian phức tạp.

```mermaid
flowchart LR
    subgraph Disk["Tệp Nguồn Tĩnh (res://data/)"]
        CSV["i18n/translations.csv<br/>(keys, en)"]
        J_ITEM["items/sample_items.json<br/>(schema_version: 1)"]
        J_ENEMY["enemies/sample_enemies.json<br/>(schema_version: 1)"]
        J_COS["cosmetics/sample_cosmetics.json<br/>(schema_version: 1)"]
        J_HIDE["hideout/default_hideout.json<br/>(schema_version: 1)"]
    end

    subgraph Runtime["Tầng Nạp & Xác Thực (Godot 4.3+ Startup)"]
        TH["TranslationHelper<br/>(TranslationServer 'en')"]
        RR["ResourceRegistry<br/>(Schema & Type Validator)"]
    end

    subgraph TypedResources["Typed GDScript Resources (In-Memory)"]
        R1["ItemDefinition / TacticalAffix"]
        R2["EnemyDefinition / IntentPattern"]
        R3["CosmeticItem / DyePalette"]
        R4["HideoutLayoutSnapshot / PlayerShowcasePayload"]
    end

    subgraph Consumers["Hệ Thống Tiêu Thụ"]
        TM["TurnManager & Tactical Grid"]
        PD["PaperDollRig & Dye Shader"]
        AC["AsyncClient -> Cloudflare D1 (< 4 KB)"]
    end

    CSV --> TH
    J_ITEM & J_ENEMY & J_COS & J_HIDE --> RR
    RR --> R1 & R2 & R3 & R4
    R1 & R2 --> TM
    R3 --> PD
    R4 --> AC
    TH --> PD & TM
```

### 1.2 Quy tắc `schema_version` & Chiến lược Nâng cấp (Forward Migration)

Mọi tệp JSON gốc trong `res://data/`, tệp lưu tự động `user://saves/autosave.json`, và payload gửi lên Cloudflare Workers API bắt buộc có trường nguyên dương `schema_version` ở cấp cao nhất (hiện tại khóa ở `1`):

| Quy tắc Kiểm tra | Điều kiện Hợp lệ (`schema_version: 1`) | Hành vi khi Vi phạm (Debug / CI) | Hành vi khi Vi phạm (Release Build) |
| :--- | :--- | :--- | :--- |
| **Root Type** | Phải là JSON Object (`TYPE_DICTIONARY`) | Báo lỗi `push_error()` + fail `verify_phase0.py` | Bỏ qua tệp hỏng, dùng dữ liệu mặc định an toàn |
| **Schema Version** | `"schema_version": 1` (`TYPE_INT` / JSON Number nguyên `== 1`) | Dừng nạp nếu `version > CURRENT_SCHEMA_VERSION` | Nếu `version < CURRENT`, chạy chuỗi hàm `migrate_v1_to_v2(dict)` tuần tự |
| **ID Uniqueness** | `id` khớp regex `^[a-z][a-z0-9_]{2,47}$`, duy nhất toàn cục trong nhóm | Fail CI ngay lập tức nếu trùng `id` | Ghi đè mục cũ kèm cảnh báo `push_warning()` |
| **i18n Reference** | Mọi trường hậu tố `_key` khớp `^[A-Z][A-Z0-9_]+$` và tồn tại trong `translations.csv` | Fail `verify_phase0.py` (Check 3) | Hiển thị nguyên mã khóa `KEY` để dễ phát hiện lỗi |
| **Anti-Stat-Bloat Bounds** | `base_damage` trong `[0..6]`, `max_hp` kẻ địch thường trong `[1..15]` | Cảnh báo vượt ngưỡng kinh tế số nguyên nhỏ | Clamp giá trị vào ngưỡng hợp lệ `clampi()` |
| **Asset Path Integrity** | `sprite_path` bắt đầu bằng `res://assets/sprites/` và tồn tại trên đĩa | Fail kiểm tra tài nguyên | Fallback về placeholder mặc định của `slot` tương ứng |

### 1.3 Hợp đồng Bộ nạp `ResourceRegistry` (GDScript 2.0 Static Typing)

Trong Godot 4.3+, mọi lớp dữ liệu kế thừa `Resource` định nghĩa hai phương thức chuẩn:
- `static func from_dict(data: Dictionary) -> <ClassName>`: Đọc từ `Dictionary` đã phân tích qua `JSON.parse_string()`, ép kiểu tường minh từng trường với giá trị mặc định an toàn (`int(data.get("tier", 1))`).
- `func validate() -> PackedStringArray`: Trả về danh sách thông báo lỗi (rỗng nếu hợp lệ 100%) để `ResourceRegistry` kiểm tra ngay khi khởi động game hoặc chạy unit test.

---

## 2. `ItemDefinition` & `TacticalAffix` (Hệ thống Vật phẩm Chiến thuật T1..T10)

### 2.1 Triết lý Mở rộng Chiều ngang — Không Phình đại Chỉ số (Zero Stat-Bloat)

Khác với các RPG truyền thống cộng `+500% ATK` ở cấp cao làm mất giá trị tư duy bàn cờ, hệ thống trang bị của **GNOL Legacy** giữ **sát thương cơ bản luôn nằm trong dải số nguyên nhỏ (`1..4 DMG`)** từ `Tier 1` đến `Tier 10`. Thay vào đó, cấp bậc (`tier: 1..10`) và phẩm chất (`rarity`) mở khóa **động từ không gian mới (spatial verbs)**, **tương tác nguyên tố với địa hình**, **giảm hồi chiêu (`cooldown_turns`)**, và **số khe phụ tố chiến thuật (`max_affix_slots`)**:

| Bậc Tier | Phẩm chất Phổ biến (`rarity`) | Sát thương Cơ bản (`base_damage`) | Khe Phụ tố Tối đa (`max_affix_slots`) | Quyền năng Chiến thuật Mở khóa (Tactical Capability) |
| :---: | :--- | :---: | :---: | :--- |
| **T1 – T2** | `COMMON`, `UNCOMMON` | `1 – 2` | `1` | Đẩy/Kéo đơn hướng `1` ô (`PUSH` / `PULL`), tận dụng va chạm tường `+1 DMG`. |
| **T3 – T5** | `UNCOMMON`, `RARE` | `1 – 2` | `2` | Dẫn truyền nguyên tố qua địa hình (`CONDUCT_SHALLOW_WATER`, đóng băng đường trượt `SHEET_ICE`). |
| **T6 – T8** | `RARE`, `RELIC` | `2 – 3` | `3` | Hoán đổi tọa độ (`PULL_OR_SWAP`), bẻ góc phản xạ lực đẩy, xuyên chướng ngại thấp. |
| **T9 – T10** | `RELIC`, `MYTHIC` | `2 – 4` | `4` | Chuỗi combo đa pha trong 1 lượt (Kéo + Đóng băng vệt trượt + Kích nổ cột đá `Cracked Ruin Pillar`). |

### 2.2 Bảng Đặc tả Trường Dữ liệu `ItemDefinition`

| Tên trường (Field) | Kiểu JSON | Kiểu GDScript | Ràng buộc / Giá trị Hợp lệ | Mô tả Chi tiết |
| :--- | :--- | :--- | :--- | :--- |
| `id` | `string` | `StringName` | `^item_[a-z0-9_]+$` | Định danh duy nhất của phiên bản vật phẩm mẫu hoặc Relic cố định. |
| `base_id` | `string` | `StringName` | `^[a-z0-9_]+$` | Nhóm khung vũ khí gốc (ví dụ `gust_staff`, `conduit_rod`, `phase_hookblade`). |
| `name_key` | `string` | `StringName` | `^ITEM_[A-Z0-9_]+_NAME$` | Khóa `i18n` tên hiển thị của vật phẩm trong `translations.csv`. |
| `desc_key` | `string` | `StringName` | `^ITEM_[A-Z0-9_]+_DESC$` | Khóa `i18n` mô tả cơ chế chiến thuật của vật phẩm. |
| `equip_slot` | `string` | `StringName` | `"weapon"`, `"offhand"`, `"trinket"`, `"cloak"` | Ô trang bị chiến thuật trên nhân vật. |
| `category` | `string` | `StringName` | `"STAFF"`, `"ROD"`, `"HOOKBLADE"`, `"SHIELD"`, `"LANTERN"` | Phân loại vũ khí dùng để lọc tập `allowed_categories` của `TacticalAffix`. |
| `tier` | `integer` | `int` | `1 <= tier <= 10` | Cấp bậc vật phẩm (`T1` đến `T10`). |
| `rarity` | `string` | `StringName` | `"COMMON"`, `"UNCOMMON"`, `"RARE"`, `"RELIC"`, `"MYTHIC"` | Độ hiếm quyết định ngân sách khe phụ tố và hiệu ứng viền UI. |
| `base_damage` | `integer` | `int` | `0 <= base_damage <= 4` | Sát thương trực tiếp theo chuẩn kinh tế số nguyên nhỏ. |
| `element` | `string` | `StringName` | `"PHYSICAL"`, `"WIND"`, `"FIRE"`, `"LIGHTNING"`, `"FROST"`, `"ARCANE"`, `"FORCE"` | Tag nguyên tố kích hoạt ma trận tương tác địa hình 8x8. |
| `range_min` | `integer` | `int` | `0 <= range_min <= range_max` | Tầm sử dụng tối thiểu tính theo khoảng cách lưới Manhattan/Cardinal. |
| `range_max` | `integer` | `int` | `1 <= range_max <= 6` | Tầm sử dụng tối đa trên lưới XZ. |
| `cooldown_turns` | `integer` | `int` | `0 <= cooldown_turns <= 5` | Số lượt hồi trước khi có thể tái kích hoạt (`0` = dùng mỗi lượt). |
| `tactical_action` | `object` | `Dictionary` | Xem bảng con bên dưới | Cấu hình động từ không gian (`verb`, `target_shape`, `displacement_distance`, `wall_slam_bonus_damage`, `stagger_on_wall_slam`, `tile_effect`). |
| `max_affix_slots` | `integer` | `int` | `0 <= max_affix_slots <= 4` | Số lượng `TacticalAffix` tối đa gắn trên vật phẩm. |
| `default_affix_ids` | `array<string>` | `Array[StringName]` | Mỗi phần tử tham chiếu `affixes[].id` | Danh sách phụ tố đi kèm sẵn trên vật phẩm mẫu hoặc Relic đặc trưng. |
| `cosmetic_visual_id` | `string` | `StringName` | Tham chiếu `cosmetics[].id` | ID ngoại trang Paper-Doll mở khóa vào tủ đồ Transmog khi sở hữu lần đầu. |

### 2.3 Bảng Đặc tả Trường Dữ liệu `TacticalAffix`

| Tên trường (Field) | Kiểu JSON | Kiểu GDScript | Ràng buộc / Giá trị Hợp lệ | Mô tả Chi tiết |
| :--- | :--- | :--- | :--- | :--- |
| `id` | `string` | `StringName` | `^affix_[a-z0-9_]+$` | Định danh duy nhất của phụ tố chiến thuật. |
| `name_key` | `string` | `StringName` | `^AFFIX_[A-Z0-9_]+_NAME$` | Khóa `i18n` tên phụ tố (tiền tố/hậu tố hiển thị). |
| `desc_key` | `string` | `StringName` | `^AFFIX_[A-Z0-9_]+_DESC$` | Khóa `i18n` giải thích rõ quy tắc biến đổi không gian/nguyên tố. |
| `min_tier` | `integer` | `int` | `1 <= min_tier <= 10` | Bậc `tier` tối thiểu của vật phẩm để phụ tố này có thể xuất hiện trong bể loot. |
| `rarity_weight` | `integer` | `int` | `1 <= rarity_weight <= 1000` | Trọng số xác suất quay deterministic qua `loot_stream` của `DeterministicRNG`. |
| `trigger_phase` | `string` | `StringName` | `"ON_DISPLACEMENT_CALC"`, `"ON_ELEMENTAL_CHAIN"`, `"ON_UNIT_SLIDE_PATH"`, `"POST_HIT_RESOLUTION"` | Thời điểm kích hoạt chính xác trong chuỗi 6 bước xử lý lượt của `TurnManager`. |
| `spatial_modifier` | `object` | `Dictionary` | Phải chứa `modifier_type` | Tham số cơ học cụ thể (`delta_displacement`, `max_bfs_flood_cells`, `spawned_tile_state`, v.v.). |
| `allowed_categories` | `array<string>` | `Array[StringName]` | Tập con của `ItemDefinition.category` | Giới hạn loại vũ khí được phép gắn phụ tố để tránh tổ hợp vô nghĩa. |

### 2.4 Định nghĩa Lớp GDScript `TacticalAffix` & `ItemDefinition`

```gdscript
# res://scripts/data/tactical_affix.gd
class_name TacticalAffix
extends Resource

const VALID_TRIGGERS: Array[StringName] = [
	&"ON_DISPLACEMENT_CALC",
	&"ON_ELEMENTAL_CHAIN",
	&"ON_UNIT_SLIDE_PATH",
	&"POST_HIT_RESOLUTION",
]

@export var id: StringName = &""
@export var name_key: StringName = &""
@export var desc_key: StringName = &""
@export_range(1, 10) var min_tier: int = 1
@export_range(1, 1000) var rarity_weight: int = 100
@export var trigger_phase: StringName = &"ON_DISPLACEMENT_CALC"
@export var spatial_modifier: Dictionary = {}
@export var allowed_categories: Array[StringName] = []


static func from_dict(data: Dictionary) -> TacticalAffix:
	var affix: TacticalAffix = TacticalAffix.new()
	affix.id = StringName(str(data.get("id", "")))
	affix.name_key = StringName(str(data.get("name_key", "")))
	affix.desc_key = StringName(str(data.get("desc_key", "")))
	affix.min_tier = clampi(int(data.get("min_tier", 1)), 1, 10)
	affix.rarity_weight = maxi(1, int(data.get("rarity_weight", 100)))
	affix.trigger_phase = StringName(str(data.get("trigger_phase", "ON_DISPLACEMENT_CALC")))
	affix.spatial_modifier = (data.get("spatial_modifier", {}) as Dictionary).duplicate(true)

	var raw_cats: Array = data.get("allowed_categories", []) as Array
	for cat_val: Variant in raw_cats:
		affix.allowed_categories.append(StringName(str(cat_val)))
	return affix


func validate() -> PackedStringArray:
	var errors: PackedStringArray = PackedStringArray()
	if id.is_empty():
		errors.append("TacticalAffix.id must not be empty.")
	if not VALID_TRIGGERS.has(trigger_phase):
		errors.append("Invalid trigger_phase '%s' on affix '%s'." % [String(trigger_phase), String(id)])
	if not spatial_modifier.has("modifier_type"):
		errors.append("spatial_modifier.modifier_type missing on affix '%s'." % String(id))
	return errors
```

```gdscript
# res://scripts/data/item_definition.gd
class_name ItemDefinition
extends Resource

const VALID_RARITIES: Array[StringName] = [
	&"COMMON",
	&"UNCOMMON",
	&"RARE",
	&"RELIC",
	&"MYTHIC",
]

@export var id: StringName = &""
@export var base_id: StringName = &""
@export var name_key: StringName = &""
@export var desc_key: StringName = &""
@export var equip_slot: StringName = &"weapon"
@export var category: StringName = &"STAFF"
@export_range(1, 10) var tier: int = 1
@export var rarity: StringName = &"COMMON"
@export_range(0, 4) var base_damage: int = 1
@export var element: StringName = &"PHYSICAL"
@export_range(0, 6) var range_min: int = 1
@export_range(1, 6) var range_max: int = 1
@export_range(0, 5) var cooldown_turns: int = 0
@export var tactical_action: Dictionary = {}
@export_range(0, 4) var max_affix_slots: int = 1
@export var default_affix_ids: Array[StringName] = []
@export var cosmetic_visual_id: StringName = &""


static func from_dict(data: Dictionary) -> ItemDefinition:
	var item: ItemDefinition = ItemDefinition.new()
	item.id = StringName(str(data.get("id", "")))
	item.base_id = StringName(str(data.get("base_id", "")))
	item.name_key = StringName(str(data.get("name_key", "")))
	item.desc_key = StringName(str(data.get("desc_key", "")))
	item.equip_slot = StringName(str(data.get("equip_slot", "weapon")))
	item.category = StringName(str(data.get("category", "STAFF")))
	item.tier = clampi(int(data.get("tier", 1)), 1, 10)
	item.rarity = StringName(str(data.get("rarity", "COMMON")))
	item.base_damage = clampi(int(data.get("base_damage", 1)), 0, 4)
	item.element = StringName(str(data.get("element", "PHYSICAL")))
	item.range_min = clampi(int(data.get("range_min", 1)), 0, 6)
	item.range_max = clampi(int(data.get("range_max", 1)), maxi(1, item.range_min), 6)
	item.cooldown_turns = clampi(int(data.get("cooldown_turns", 0)), 0, 5)
	item.tactical_action = (data.get("tactical_action", {}) as Dictionary).duplicate(true)
	item.max_affix_slots = clampi(int(data.get("max_affix_slots", 1)), 0, 4)
	item.cosmetic_visual_id = StringName(str(data.get("cosmetic_visual_id", "")))

	var raw_affixes: Array = data.get("default_affix_ids", []) as Array
	for affix_id: Variant in raw_affixes:
		item.default_affix_ids.append(StringName(str(affix_id)))
	return item


func validate() -> PackedStringArray:
	var errors: PackedStringArray = PackedStringArray()
	if id.is_empty():
		errors.append("ItemDefinition.id must not be empty.")
	if not VALID_RARITIES.has(rarity):
		errors.append("Invalid rarity '%s' on item '%s'." % [String(rarity), String(id)])
	if default_affix_ids.size() > max_affix_slots:
		errors.append("default_affix_ids exceeds max_affix_slots on item '%s'." % String(id))
	return errors
```

### 2.5 Ví dụ JSON Thực tế (`data/items/sample_items.json` trích đoạn)

```json
{
  "schema_version": 1,
  "items": [
    {
      "id": "item_storm_conduit_rod",
      "base_id": "conduit_rod",
      "name_key": "ITEM_STORM_CONDUIT_ROD_NAME",
      "desc_key": "ITEM_STORM_CONDUIT_ROD_DESC",
      "equip_slot": "weapon",
      "category": "ROD",
      "tier": 4,
      "rarity": "RARE",
      "base_damage": 2,
      "element": "LIGHTNING",
      "range_min": 1,
      "range_max": 3,
      "cooldown_turns": 1,
      "tactical_action": {
        "verb": "FLOOD_STRIKE",
        "target_shape": "RANGED_CELL",
        "displacement_distance": 0,
        "wall_slam_bonus_damage": 0,
        "stagger_on_wall_slam": false,
        "tile_effect": "CONDUCT_SHALLOW_WATER"
      },
      "max_affix_slots": 2,
      "default_affix_ids": ["affix_wet_lightning_arc", "affix_ice_slide_trail"],
      "cosmetic_visual_id": "cosmetic_weapon_relic_staff"
    }
  ],
  "affixes": [
    {
      "id": "affix_wet_lightning_arc",
      "name_key": "AFFIX_WET_LIGHTNING_ARC_NAME",
      "desc_key": "AFFIX_WET_LIGHTNING_ARC_DESC",
      "min_tier": 3,
      "rarity_weight": 75,
      "trigger_phase": "ON_ELEMENTAL_CHAIN",
      "spatial_modifier": {
        "modifier_type": "WET_LIGHTNING_ARC",
        "required_tile": "SHALLOW_WATER",
        "arc_element": "LIGHTNING",
        "arc_damage": 1,
        "max_bfs_flood_cells": 6
      },
      "allowed_categories": ["STAFF", "ROD"]
    }
  ]
}
```

---

## 3. `EnemyDefinition` & `IntentPattern` (Ý định Báo trước & AI Tất định)

### 3.1 Thiết kế Telegraph Không Cần Chuột (Zero-Mouse Inspectable Intents)

Mọi kẻ địch trong **GNOL Legacy** công khai hoàn toàn hành động lượt kế tiếp ở Bước 6 (`Enemy Next-Turn Intent Telegraph`) của vòng lặp lượt. Vì trò chơi vận hành **100% bằng bàn phím**, dữ liệu `IntentPattern` phải chứa đủ siêu dữ liệu hình học (`telegraph_shape`, `telegraph_color_hex`, `displacement`, `collision_interaction`) để khi người chơi nhấn phím `Tab` (`target_next`) chuyển con trỏ chiến thuật qua từng kẻ địch, HUD lập tức hiển thị:
1. Vùng ô bị đe dọa trên mặt đất kèm mũi tên vector đẩy/kéo.
2. Tên và mô tả chi tiết lấy từ `TranslationHelper.t(intent.name_key)` / `t(intent.desc_key)`.
3. Hệ quả va chạm dây chuyền (ví dụ: nếu `Ruin Beetle` húc trúng `Cracked Ruin Pillar`, bản thân nó bị `Stagger`; nếu `Archive Golem` đập trúng cột đá, cột đá đổ sập đè `2` ô phía sau gây `3 DMG`).

Đặc biệt, khối `ai_priority_rules` sử dụng **chấm điểm trọng số tất định (deterministic utility scoring)** kèm thứ tự phá hòa cố định `["NORTH", "EAST", "SOUTH", "WEST"]` để cùng một `Daily Seed` trên trình duyệt HTML5, Windows hay Linux luôn sinh ra nước đi AI giống hệt nhau 100%.

### 3.2 Bảng Đặc tả Trường Dữ liệu `EnemyDefinition` & `IntentPattern`

| Đối tượng | Tên trường (Field) | Kiểu JSON | Kiểu GDScript | Ràng buộc / Giá trị Hợp lệ | Mô tả Chi tiết |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **Enemy** | `id` | `string` | `StringName` | `^enemy_[a-z0-9_]+$` | Định danh duy nhất của chủng loại kẻ địch. |
| **Enemy** | `name_key` / `desc_key` | `string` | `StringName` | `^ENEMY_[A-Z0-9_]+_(NAME\|DESC)$` | Khóa `i18n` tên và ghi chú sinh thái trong Archive. |
| **Enemy** | `archetype` | `string` | `StringName` | `"CHARGER"`, `"WATER_ZAPPER"`, `"PILLAR_SLAMMER"`, `"ARTILLERY"`, `"ANCHOR"` | Vai trò chiến thuật giúp bộ sinh phòng POI cân bằng đội hình quái. |
| **Enemy** | `biome_id` | `string` | `StringName` | Ví dụ `"sunken_archive"` | Quần xã sinh vật xuất hiện chính. |
| **Enemy** | `max_hp` | `integer` | `int` | `2 <= max_hp <= 12` | Máu tối đa theo luật kinh tế số nguyên nhỏ (không bao giờ bơm máu xốp). |
| **Enemy** | `move_range` | `integer` | `int` | `0 <= move_range <= 4` | Số ô di chuyển tối đa trước khi khóa hướng telegraph. |
| **Enemy** | `armor` | `integer` | `int` | `0 <= armor <= 2` | Giảm sát thương trực tiếp (không giảm sát thương va chạm cột/địa hình!). |
| **Enemy** | `weight_class` | `string` | `StringName` | `"NORMAL"`, `"FLYING"`, `"HEAVY"` | Quyết định tương tác hố sâu (`FLYING` bay qua hố/nước) và kháng đẩy (`HEAVY` giảm `1` ô bị đẩy). |
| **Enemy** | `tags` | `array<string>` | `Array[StringName]` | `"INSECT"`, `"ELEMENTAL"`, `"CONSTRUCT"`, ... | Nhãn sinh học/cơ học phục vụ nhiệm vụ Mastery & hiệu ứng phụ tố. |
| **Enemy** | `intent_patterns` | `array<object>` | `Array[IntentPattern]` | Tối thiểu `1` mẫu hành động | Danh sách đầy đủ các đòn đánh có báo trước của kẻ địch. |
| **Intent** | `id` | `string` | `StringName` | `^intent_[a-z0-9_]+$` | Định danh duy nhất của kỹ năng kẻ địch. |
| **Intent** | `name_key` / `desc_key` | `string` | `StringName` | `^INTENT_[A-Z0-9_]+_(NAME\|DESC)$` | Khóa `i18n` hiển thị trên thanh Telegraph Inspector khi nhấn `Tab`. |
| **Intent** | `telegraph_shape` | `string` | `StringName` | `"SINGLE_CARDINAL"`, `"DIRECTIONAL_LINE"`, `"MELEE_CLEAVE_3"`, `"LOBBED_CELL"`, `"FLOOD_CONNECTED_TILE"` | Hình dạng vùng cảnh báo vẽ trên mặt lưới 3D. |
| **Intent** | `telegraph_color_hex` | `string` | `String` | `^#[0-9A-Fa-f]{6}$` | Mã màu cảnh báo trên sàn (cam/đỏ cho sát thương vật lý, xanh ngọc cho điện giật). |
| **Intent** | `range_min` / `range_max` | `integer` | `int` | `1 <= range_min <= range_max <= 6` | Tầm ngắm hợp lệ để AI chọn kỹ năng này. |
| **Intent** | `aoe_radius` | `integer` | `int` | `0 <= aoe_radius <= 2` | Bán kính lan từ tâm ô mục tiêu (`0` = đơn ô / đường thẳng; `1` = quét rộng 3 ô). |
| **Intent** | `base_damage` | `integer` | `int` | `0 <= base_damage <= 4` | Sát thương gốc khi đòn telegraph thực thi ở Bước 5. |
| **Intent** | `element` | `string` | `StringName` | `"PHYSICAL"`, `"LIGHTNING"`, `"FIRE"`, `"FROST"`, `"FORCE"` | Nguyên tố kích hoạt phản ứng dây chuyền trên ô gạch. |
| **Intent** | `cooldown_turns` | `integer` | `int` | `0 <= cooldown_turns <= 4` | Số lượt nghỉ bắt buộc sau khi thi triển. |
| **Intent** | `displacement` | `object` | `Dictionary` | `mode`, `vector_relative`, `self_advance_max`, `target_push_distance` | Vector dịch chuyển bản thân kẻ địch (`CHARGE`) và mục tiêu (`PUSH` / `PULL` / `KNOCK_ASIDE`). |
| **Intent** | `collision_interaction` | `object` | `Dictionary` | `wall_slam_bonus_damage`, `self_stagger_if_hits_pillar`, `topples_cracked_pillar`, ... | Quy tắc va chạm vật lý với tường, cột nứt, đơn vị khác hoặc nước dẫn điện. |
| **Intent** | `ai_priority_rules` | `object` | `Dictionary` | `base_weight`, điều kiện LOS, `tie_breaker_order` | Luật chấm điểm ưu tiên tất định không phụ thuộc số thực dấu phẩy động ngẫu nhiên. |

### 3.3 Định nghĩa Lớp GDScript `IntentPattern` & `EnemyDefinition`

```gdscript
# res://scripts/data/intent_pattern.gd
class_name IntentPattern
extends Resource

const VALID_SHAPES: Array[StringName] = [
	&"SINGLE_CARDINAL",
	&"DIRECTIONAL_LINE",
	&"MELEE_CLEAVE_3",
	&"LOBBED_CELL",
	&"FLOOD_CONNECTED_TILE",
]

@export var id: StringName = &""
@export var name_key: StringName = &""
@export var desc_key: StringName = &""
@export var telegraph_shape: StringName = &"SINGLE_CARDINAL"
@export var telegraph_color_hex: String = "#E05A47"
@export_range(1, 6) var range_min: int = 1
@export_range(1, 6) var range_max: int = 1
@export_range(0, 2) var aoe_radius: int = 0
@export_range(0, 4) var base_damage: int = 1
@export var element: StringName = &"PHYSICAL"
@export_range(0, 4) var cooldown_turns: int = 0
@export var displacement: Dictionary = {}
@export var collision_interaction: Dictionary = {}
@export var ai_priority_rules: Dictionary = {}


static func from_dict(data: Dictionary) -> IntentPattern:
	var pattern: IntentPattern = IntentPattern.new()
	pattern.id = StringName(str(data.get("id", "")))
	pattern.name_key = StringName(str(data.get("name_key", "")))
	pattern.desc_key = StringName(str(data.get("desc_key", "")))
	pattern.telegraph_shape = StringName(str(data.get("telegraph_shape", "SINGLE_CARDINAL")))
	pattern.telegraph_color_hex = str(data.get("telegraph_color_hex", "#E05A47"))
	pattern.range_min = clampi(int(data.get("range_min", 1)), 1, 6)
	pattern.range_max = clampi(int(data.get("range_max", 1)), pattern.range_min, 6)
	pattern.aoe_radius = clampi(int(data.get("aoe_radius", 0)), 0, 2)
	pattern.base_damage = clampi(int(data.get("base_damage", 1)), 0, 4)
	pattern.element = StringName(str(data.get("element", "PHYSICAL")))
	pattern.cooldown_turns = clampi(int(data.get("cooldown_turns", 0)), 0, 4)
	pattern.displacement = (data.get("displacement", {}) as Dictionary).duplicate(true)
	pattern.collision_interaction = (data.get("collision_interaction", {}) as Dictionary).duplicate(true)
	pattern.ai_priority_rules = (data.get("ai_priority_rules", {}) as Dictionary).duplicate(true)
	return pattern


func get_relative_displacement_vector() -> Vector2i:
	var raw_vec: Array = displacement.get("vector_relative", [0, 0]) as Array
	if raw_vec.size() >= 2:
		return Vector2i(int(raw_vec[0]), int(raw_vec[1]))
	return Vector2i.ZERO
```

```gdscript
# res://scripts/data/enemy_definition.gd
class_name EnemyDefinition
extends Resource

const VALID_WEIGHTS: Array[StringName] = [&"NORMAL", &"FLYING", &"HEAVY"]

@export var id: StringName = &""
@export var name_key: StringName = &""
@export var desc_key: StringName = &""
@export var archetype: StringName = &"CHARGER"
@export var biome_id: StringName = &"sunken_archive"
@export_range(1, 15) var max_hp: int = 4
@export_range(0, 4) var move_range: int = 2
@export_range(0, 2) var armor: int = 0
@export var weight_class: StringName = &"NORMAL"
@export var tags: Array[StringName] = []
@export var sprite_id: StringName = &""
@export var intent_patterns: Array[IntentPattern] = []


static func from_dict(data: Dictionary) -> EnemyDefinition:
	var enemy: EnemyDefinition = EnemyDefinition.new()
	enemy.id = StringName(str(data.get("id", "")))
	enemy.name_key = StringName(str(data.get("name_key", "")))
	enemy.desc_key = StringName(str(data.get("desc_key", "")))
	enemy.archetype = StringName(str(data.get("archetype", "CHARGER")))
	enemy.biome_id = StringName(str(data.get("biome_id", "sunken_archive")))
	enemy.max_hp = clampi(int(data.get("max_hp", 4)), 1, 15)
	enemy.move_range = clampi(int(data.get("move_range", 2)), 0, 4)
	enemy.armor = clampi(int(data.get("armor", 0)), 0, 2)
	enemy.weight_class = StringName(str(data.get("weight_class", "NORMAL")))
	enemy.sprite_id = StringName(str(data.get("sprite_id", "")))

	for raw_tag: Variant in (data.get("tags", []) as Array):
		enemy.tags.append(StringName(str(raw_tag)))
	for raw_intent: Variant in (data.get("intent_patterns", []) as Array):
		if typeof(raw_intent) == TYPE_DICTIONARY:
			enemy.intent_patterns.append(IntentPattern.from_dict(raw_intent as Dictionary))
	return enemy


func validate() -> PackedStringArray:
	var errors: PackedStringArray = PackedStringArray()
	if id.is_empty():
		errors.append("EnemyDefinition.id must not be empty.")
	if not VALID_WEIGHTS.has(weight_class):
		errors.append("Invalid weight_class '%s' on enemy '%s'." % [String(weight_class), String(id)])
	if intent_patterns.is_empty():
		errors.append("Enemy '%s' must define at least one IntentPattern." % String(id))
	return errors
```

### 3.4 Ví dụ JSON Thực tế (`data/enemies/sample_enemies.json` trích đoạn)

```json
{
  "schema_version": 1,
  "enemies": [
    {
      "id": "enemy_archive_golem",
      "name_key": "ENEMY_ARCHIVE_GOLEM_NAME",
      "desc_key": "ENEMY_ARCHIVE_GOLEM_DESC",
      "archetype": "PILLAR_SLAMMER",
      "biome_id": "sunken_archive",
      "max_hp": 8,
      "move_range": 1,
      "armor": 1,
      "weight_class": "HEAVY",
      "tags": ["CONSTRUCT", "HEAVY", "KNOCKBACK_RESIST_1"],
      "sprite_id": "spr_enemy_archive_golem",
      "intent_patterns": [
        {
          "id": "intent_golem_seismic_slam",
          "name_key": "INTENT_GOLEM_SEISMIC_SLAM_NAME",
          "desc_key": "INTENT_GOLEM_SEISMIC_SLAM_DESC",
          "telegraph_shape": "MELEE_CLEAVE_3",
          "telegraph_color_hex": "#D62828",
          "range_min": 1,
          "range_max": 1,
          "aoe_radius": 1,
          "base_damage": 3,
          "element": "PHYSICAL",
          "cooldown_turns": 2,
          "displacement": {
            "mode": "PUSH",
            "vector_relative": [0, 1],
            "self_advance_max": 0,
            "target_push_distance": 2
          },
          "collision_interaction": {
            "wall_slam_bonus_damage": 2,
            "self_stagger_if_hits_pillar": false,
            "topples_cracked_pillar": true,
            "pillar_topple_line_length": 2,
            "pillar_crush_damage": 3,
            "unit_collision_damage": 1
          },
          "ai_priority_rules": {
            "base_weight": 125,
            "requires_cardinal_alignment": true,
            "requires_clear_line_of_sight": true,
            "bonus_if_adjacent_cracked_pillar": 50,
            "tie_breaker_order": ["NORTH", "EAST", "SOUTH", "WEST"]
          }
        }
      ]
    }
  ]
}
```

---

## 4. `CosmeticItem` & `DyePalette` (9-Slot Paper-Doll & 3-Channel Dye Shader)

### 4.1 Kiến trúc 9 Khe Ngoại trang & Quy ước Đường dẫn Sprite

Hệ thống **Cosmetic & Show-Off (#1 Motivation Pillar)** tách rời 100% chỉ số chiến đấu khỏi hình thức hiển thị thông qua 9 khe Paper-Doll chuẩn hóa. Mọi lớp nhân vật dùng khung `64x64 px` (`pixel_size = 0.03125`, tâm đáy `pivot_offset_px = [0, 32]`) để chân nhân vật tiếp xúc chính xác mặt sàn `Y = 0.0` và đổ bóng 3D thực (`ALPHA_CUT_OPAQUE_PREPASS`):

| Thứ tự Vẽ | Tên Slot (`slot`) | Quy ước Đường dẫn Sprite (`sprite_path`) | `z_layer_offset` (m) | Nhuộm 3 Kênh (`supports_dye`) | Ghi chú Hiển thị |
| :---: | :--- | :--- | :---: | :---: | :--- |
| 1 | `cloak_wings` | `res://assets/sprites/placeholders/spr_cloak_<id>.png` *(hoặc `spr_cloak_wings_<id>.png`)* | `-0.006` | `true` | Áo choàng / cánh nằm phía sau lưng (`body`). |
| 2 | `body` | `res://assets/sprites/placeholders/spr_body_<id>.png` | `0.000` | `false` | Lớp thân gốc bảo toàn tông màu da ấm và viền pixel tối. |
| 3 | `armor` | `res://assets/sprites/placeholders/spr_armor_<id>.png` | `+0.002` | `true` | Trang phục hội thám hiểm, áo giáp nhẹ, dây đeo túi. |
| 4 | `hair` | `res://assets/sprites/placeholders/spr_hair_<id>.png` | `+0.004` | `true` | Kiểu tóc hiển thị phía trên cổ áo giáp. |
| 5 | `hat` | `res://assets/sprites/placeholders/spr_hat_<id>.png` | `+0.006` | `true` | Mũ nồi, mũ pháp sư, vương miện cổ vật. |
| 6 | `weapon` | `res://assets/sprites/placeholders/spr_weapon_<id>.png` | `+0.008` | `true` | Vũ khí Transmog cầm tay độc lập với `ItemDefinition` đang trang bị. |
| 7 | `aura_vfx` | `res://assets/sprites/placeholders/spr_aura_vfx_<id>.png` | `+0.010` | `true` | Hào quang hạt bụi cổ thư / vòng rune dưới chân. |
| 8 | `pet` | `res://assets/sprites/placeholders/spr_pet_<id>.png` | Actor phụ `(-0.6, 0, -0.4)` | `true` | Thú cưng đi theo sau lưng ở góc phòng / sảnh Guild. |
| 9 | `title_frame` | `res://assets/sprites/placeholders/spr_title_frame_<id>.png` | UI Nameplate (`32x32` / 9-slice) | `false` | Khung huy hiệu danh hiệu trên bảng xếp hạng & tượng đài. |

> [!IMPORTANT]
> Khi họa sĩ thay thế ảnh placeholder bằng pixel-art vẽ tay ở Phase 3–4, chỉ cần ghi đè đúng đường dẫn `sprite_path` kích thước `64x64 px` với bảng mask kênh R (Primary), G (Secondary), B (Accent) theo [04_SPRITE_SHADER_CONTRACT.md](./04_SPRITE_SHADER_CONTRACT.md) — **không cần sửa bất kỳ dòng code GDScript hay tệp `.tscn` nào**.

### 4.2 Bảng Đặc tả Trường Dữ liệu `CosmeticItem` & `DyePalette`

| Đối tượng | Tên trường (Field) | Kiểu JSON | Kiểu GDScript | Ràng buộc / Giá trị Hợp lệ | Mô tả Chi tiết |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **Cosmetic** | `id` | `string` | `StringName` | `^cosmetic_[a-z0-9_]+$` | Định danh ngoại trang lưu trong hồ sơ và snapshot Cloudflare D1. |
| **Cosmetic** | `slot` | `string` | `StringName` | Một trong 9 slot chuẩn ở Bảng 4.1 | Khe gắn trên `PaperDollRig` hoặc UI Nameplate. |
| **Cosmetic** | `name_key` / `desc_key` | `string` | `StringName` | `^COSMETIC_[A-Z0-9_]+_(NAME\|DESC)$` | Khóa `i18n` tên và mô tả nguồn gốc thẩm mỹ. |
| **Cosmetic** | `rarity` | `string` | `StringName` | `"COMMON"`, `"UNCOMMON"`, `"RARE"`, `"RELIC"`, `"MYTHIC"` | Bậc hiếm hiển thị trong tủ đồ Wardrobe. |
| **Cosmetic** | `sprite_path` | `string` | `String` | `^res://assets/sprites/.*\.png$` | Đường dẫn tuyệt đối Godot tới texture `Nearest`. |
| **Cosmetic** | `frame_size_px` | `array<int>` | `Vector2i` | `[64, 64]` (hoặc `[32, 32]` cho icon/frame) | Kích thước một khung hình đơn vị bằng pixel. |
| **Cosmetic** | `pivot_offset_px` | `array<int>` | `Vector2` | `[0, 32]` cho Paper-Doll `64x64` | Độ lệch `Sprite3D.offset` đưa điểm chân về đúng `Y = 0.0`. |
| **Cosmetic** | `z_layer_offset` | `number` | `float` | `-0.02 <= z_layer_offset <= 0.02` | Khoảng dịch trục Z cục bộ chống nhấp nháy chiều sâu (Z-fighting). |
| **Cosmetic** | `supports_dye` | `boolean` | `bool` | `true` hoặc `false` | Bật/tắt uniform `enable_dye` trên `paper_doll_dye.gdshader`. |
| **Cosmetic** | `unlock_source` | `string` | `StringName` | `"DEFAULT_STARTER"`, mã `QUEST_*` hoặc `ARCHIVE_*` | Nguồn mở khóa minh bạch bằng kỹ năng/khám phá (zero pay-to-win). |
| **DyePalette** | `id` | `string` | `StringName` | `^dye_[a-z0-9_]+$` | Định danh bảng màu lưu trong `HideoutLayoutSnapshot`. |
| **DyePalette** | `enum_key` | `string` | `StringName` | Khớp `GameState.DYE_PALETTE_IDS` (`DYE_GUILD_CLASSIC`, ...) | Khóa đồng bộ trực tiếp với bộ chuyển màu nhanh `F2`. |
| **DyePalette** | `name_key` / `desc_key` | `string` | `StringName` | `^DYE_[A-Z0-9_]+$` | Khóa `i18n` tên và mô tả chất liệu màu nhuộm. |
| **DyePalette** | `primary_hex` | `string` | `String` | `^#[0-9A-Fa-f]{6}$` | Màu thay thế vùng pixel kênh Đỏ (R-dominant mask). |
| **DyePalette** | `secondary_hex` | `string` | `String` | `^#[0-9A-Fa-f]{6}$` | Màu thay thế vùng pixel kênh Lục (G-dominant mask). |
| **DyePalette** | `accent_hex` | `string` | `String` | `^#[0-9A-Fa-f]{6}$` | Màu thay thế vùng pixel kênh Lam (B-dominant mask). |
| **DyePalette** | `material_finish` | `string` | `StringName` | `"matte"`, `"metallic"`, `"glow"`, `"celestial"` | Hạng hoàn thiện bề mặt vật liệu HD-2D dưới ánh sáng 3D. |
| **DyePalette** | `metallic` | `number` | `float` | `0.0 <= metallic <= 1.0` | Tham số truyền vào uniform `metallic_finish` của shader. |
| **DyePalette** | `roughness` | `number` | `float` | `0.0 <= roughness <= 1.0` | Tham số truyền vào uniform `roughness_finish` của shader. |
| **DyePalette** | `glow_strength` | `number` | `float` | `0.0 <= glow_strength <= 2.0` | Cường độ phát sáng truyền vào uniform `glow_strength` (kích hoạt bloom HD-2D). |
| **DyePalette** | `unlock_source` | `string` | `StringName` | Nguồn thành tựu / nhiệm vụ mở khóa | Điều kiện sở hữu bảng màu. |

### 4.3 Định nghĩa Lớp GDScript `CosmeticItem` & `DyePalette`

```gdscript
# res://scripts/data/cosmetic_item.gd
class_name CosmeticItem
extends Resource

const VALID_SLOTS: Array[StringName] = [
	&"body",
	&"hair",
	&"hat",
	&"armor",
	&"cloak_wings",
	&"weapon",
	&"aura_vfx",
	&"pet",
	&"title_frame",
]

@export var id: StringName = &""
@export var slot: StringName = &"body"
@export var name_key: StringName = &""
@export var desc_key: StringName = &""
@export var rarity: StringName = &"COMMON"
@export var sprite_path: String = ""
@export var frame_size_px: Vector2i = Vector2i(64, 64)
@export var pivot_offset_px: Vector2 = Vector2(0.0, 32.0)
@export var z_layer_offset: float = 0.0
@export var supports_dye: bool = true
@export var unlock_source: StringName = &"DEFAULT_STARTER"


static func from_dict(data: Dictionary) -> CosmeticItem:
	var item: CosmeticItem = CosmeticItem.new()
	item.id = StringName(str(data.get("id", "")))
	item.slot = StringName(str(data.get("slot", "body")))
	item.name_key = StringName(str(data.get("name_key", "")))
	item.desc_key = StringName(str(data.get("desc_key", "")))
	item.rarity = StringName(str(data.get("rarity", "COMMON")))
	item.sprite_path = str(data.get("sprite_path", ""))

	var raw_size: Array = data.get("frame_size_px", [64, 64]) as Array
	if raw_size.size() >= 2:
		item.frame_size_px = Vector2i(int(raw_size[0]), int(raw_size[1]))

	var raw_pivot: Array = data.get("pivot_offset_px", [0, 32]) as Array
	if raw_pivot.size() >= 2:
		item.pivot_offset_px = Vector2(float(raw_pivot[0]), float(raw_pivot[1]))

	item.z_layer_offset = clampf(float(data.get("z_layer_offset", 0.0)), -0.05, 0.05)
	item.supports_dye = bool(data.get("supports_dye", true))
	item.unlock_source = StringName(str(data.get("unlock_source", "DEFAULT_STARTER")))
	return item


func validate() -> PackedStringArray:
	var errors: PackedStringArray = PackedStringArray()
	if id.is_empty():
		errors.append("CosmeticItem.id must not be empty.")
	if not VALID_SLOTS.has(slot):
		errors.append("Invalid cosmetic slot '%s' on '%s'." % [String(slot), String(id)])
	if not sprite_path.begins_with("res://assets/sprites/"):
		errors.append("Invalid sprite_path '%s' on '%s'." % [sprite_path, String(id)])
	return errors
```

```gdscript
# res://scripts/data/dye_palette.gd
class_name DyePalette
extends Resource

const VALID_FINISHES: Array[StringName] = [
	&"matte",
	&"metallic",
	&"glow",
	&"celestial",
]

@export var id: StringName = &""
@export var enum_key: StringName = &""
@export var name_key: StringName = &""
@export var desc_key: StringName = &""
@export var primary_hex: String = "#3B5B8C"
@export var secondary_hex: String = "#D9B36C"
@export var accent_hex: String = "#C84B31"
@export var material_finish: StringName = &"matte"
@export_range(0.0, 1.0) var metallic: float = 0.1
@export_range(0.0, 1.0) var roughness: float = 0.82
@export_range(0.0, 2.0) var glow_strength: float = 0.0
@export var unlock_source: StringName = &"DEFAULT_STARTER"


static func from_dict(data: Dictionary) -> DyePalette:
	var palette: DyePalette = DyePalette.new()
	palette.id = StringName(str(data.get("id", "")))
	palette.enum_key = StringName(str(data.get("enum_key", "")))
	palette.name_key = StringName(str(data.get("name_key", "")))
	palette.desc_key = StringName(str(data.get("desc_key", "")))
	palette.primary_hex = str(data.get("primary_hex", "#3B5B8C"))
	palette.secondary_hex = str(data.get("secondary_hex", "#D9B36C"))
	palette.accent_hex = str(data.get("accent_hex", "#C84B31"))
	palette.material_finish = StringName(str(data.get("material_finish", "matte")))
	palette.metallic = clampf(float(data.get("metallic", 0.1)), 0.0, 1.0)
	palette.roughness = clampf(float(data.get("roughness", 0.82)), 0.0, 1.0)
	palette.glow_strength = clampf(float(data.get("glow_strength", 0.0)), 0.0, 2.0)
	palette.unlock_source = StringName(str(data.get("unlock_source", "DEFAULT_STARTER")))
	return palette


func get_primary_color() -> Color:
	return Color.from_string(primary_hex, Color(0.23, 0.36, 0.55))


func get_secondary_color() -> Color:
	return Color.from_string(secondary_hex, Color(0.85, 0.70, 0.42))


func get_accent_color() -> Color:
	return Color.from_string(accent_hex, Color(0.78, 0.29, 0.19))
```

### 4.4 Ví dụ JSON Thực tế (`data/cosmetics/sample_cosmetics.json` trích đoạn)

```json
{
  "schema_version": 1,
  "cosmetics": [
    {
      "id": "cosmetic_armor_guild",
      "slot": "armor",
      "name_key": "COSMETIC_ARMOR_GUILD_NAME",
      "desc_key": "COSMETIC_ARMOR_GUILD_DESC",
      "rarity": "COMMON",
      "sprite_path": "res://assets/sprites/placeholders/spr_armor_guild.png",
      "frame_size_px": [64, 64],
      "pivot_offset_px": [0, 32],
      "z_layer_offset": 0.002,
      "supports_dye": true,
      "unlock_source": "DEFAULT_STARTER"
    }
  ],
  "dye_palettes": [
    {
      "id": "dye_celestial_mint",
      "enum_key": "DYE_CELESTIAL_MINT",
      "name_key": "DYE_CELESTIAL_MINT",
      "desc_key": "DYE_CELESTIAL_MINT_DESC",
      "primary_hex": "#4ECDC4",
      "secondary_hex": "#E8F8F5",
      "accent_hex": "#FFE66D",
      "material_finish": "glow",
      "metallic": 0.25,
      "roughness": 0.4,
      "glow_strength": 0.45,
      "unlock_source": "QUEST_ARCHIVE_CONDUCTOR"
    }
  ]
}
```

---

## 5. `HideoutLayoutSnapshot` & `PlayerShowcasePayload` (Hợp đồng `< 4 KB` cho Cloudflare D1)

### 5.1 Ngân sách Dung lượng Byte (`< 4096 Bytes` Hard Cap)

Để vận hành vĩnh viễn với chi phí **0 VND** trên gói miễn phí của **Cloudflare Workers + D1** (`5 triệu lượt đọc/ngày`, `100.000 lượt ghi/ngày`, giới hạn dung lượng lưu trữ `5 GB`), mỗi bản chụp góc trú ẩn cá nhân (`PUT /api/v1/hideout`) được kiểm soát nghiêm ngặt dưới ngưỡng **`4096 bytes` (`4 KB`)** ở cả tầng Godot `AsyncClient` lẫn tầng `worker_api.ts`:

| Thành phần trong `HideoutLayoutSnapshot` | Số lượng Phần tử Tối đa | Kích thước JSON Nén Trung bình | Tổng Byte Ước tính (Worst-Case) |
| :--- | :---: | :---: | :---: |
| Siêu dữ liệu gốc (`schema_version`, `room_id`, `grid_size`, `share_code`, ...) | `1` header | ~`180 B` | `180 B` |
| Danh sách nội thất `furniture` (`x`, `z`, `rot`, `furniture_id`, `footprint`) | Tối đa `24` món | ~`85 B` / món | `2,040 B` |
| Bệ trưng bày cổ vật `relic_pedestals` (`displayed_item_id`, `displayed_tier`, `affix_ids`) | Tối đa `6` bệ | ~`130 B` / bệ | `780 B` |
| Ma-nơ-canh trưng bày trang phục `mannequins` (6–9 slot cosmetic IDs + `dye_palette_id`) | Tối đa `3` tượng | ~`230 B` / tượng | `690 B` |
| Hồ sơ đại diện chủ phòng `owner_showcase` (`PlayerShowcasePayload`) | `1` object | ~`320 B` | `320 B` |
| **Tổng cộng (Full Loadout 16x16 Room)** | — | — | **`~4,010 Bytes (< 4 KB)`** |

*(Lưu ý: Tệp mẫu `data/hideout/default_hideout.json` định dạng đẹp có dung lượng ~`2.4 KB`, và khi gửi qua HTTP dưới dạng minified JSON chỉ tốn ~`1.55 KB`).*

### 5.2 Bảng Đặc tả Trường Dữ liệu `HideoutLayoutSnapshot` & `PlayerShowcasePayload`

| Đối tượng | Tên trường (Field) | Kiểu JSON | Kiểu GDScript | Ràng buộc / Giá trị Hợp lệ | Mô tả Chi tiết |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **Hideout** | `schema_version` | `integer` | `int` | `== 1` | Phiên bản cấu trúc snapshot lưu trong cột `snapshot_json` của bảng `hideout_snapshots`. |
| **Hideout** | `room_id` | `string` | `StringName` | `"guild_corner_tier1"` .. `"guild_corner_tier3"` | Hạng kích thước căn phòng hiện tại của người chơi. |
| **Hideout** | `room_name_key` | `string` | `StringName` | `^FURNITURE_ROOM_[A-Z0-9_]+$` | Khóa `i18n` tên gọi không gian phòng. |
| **Hideout** | `share_code` | `string` | `String` | `^GNOL-[A-Z0-9]{4}-[A-Z0-9]{4}$` | Mã chia sẻ thân thiện để đồng nghiệp ghé thăm góc phòng qua bàn phím. |
| **Hideout** | `grid_size` | `array<int>` | `Vector2i` | `[12, 12]` đến `[16, 16]` | Kích thước lưới XZ của căn phòng (`0 <= x < width`, `0 <= z < depth`). |
| **Hideout** | `floor_tile_key` | `string` | `StringName` | Ví dụ `"TILE_STONE_FLOOR"` | Chủ đề gạch lát nền của góc phòng. |
| **Hideout** | `furniture` | `array<object>` | `Array[Dictionary]` | `size() <= 24`; `rot` thuộc `{0, 90, 180, 270}` | Nội thất trang trí (`furniture_id`, `x`, `z`, `rot`, `footprint`, `blocks_movement`). Không có ô chồng lấn đối với vật cản! |
| **Hideout** | `relic_pedestals` | `array<object>` | `Array[Dictionary]` | `size() <= 6` | Bệ trưng bày vũ khí/cổ vật chiến thuật đã thu thập (`displayed_item_id`, `displayed_tier`, `displayed_rarity`, `affix_ids`). |
| **Hideout** | `mannequins` | `array<object>` | `Array[Dictionary]` | `size() <= 3` | Giá treo bộ sưu tập Paper-Doll + bảng màu nhuộm (`dye_palette_id`, `equipped_cosmetics`). |
| **Hideout** | `owner_showcase` | `object` | `PlayerShowcasePayload` | Bắt buộc có mặt | Ngoại hình Paper-Doll đại diện của chủ nhân căn phòng. |
| **Showcase** | `player_id` | `string` | `String` | `^plr_[a-z0-9_]+$` | ID ẩn danh công khai (không bao giờ chứa `device_token_hash` bí mật!). |
| **Showcase** | `display_name` | `string` | `String` | Độ dài `1..24` ký tự, lọc ký tự điều khiển | Biệt danh người chơi nhập trên bảng vinh danh. |
| **Showcase** | `title_key` | `string` | `StringName` | `^QUEST_TITLE_[A-Z0-9_]+$` (hoặc rỗng) | Khóa `i18n` danh hiệu mở khóa từ hệ thống nhiệm vụ dài hạn. |
| **Showcase** | `active_dye_palette_id` | `string` | `StringName` | Tham chiếu `dye_palettes[].id` | Bảng màu nhuộm 3 kênh áp lên tượng vinh danh & avatar bảng xếp hạng. |
| **Showcase** | `equipped_cosmetics` | `object` | `Dictionary` | Map `slot -> cosmetic_id` | Ánh xạ 9 khe Paper-Doll dùng chung cho cả Leaderboard và Hall of Fame NPC Statue. |
| **Showcase** | `featured_quest_id` | `string` | `StringName` | Tham chiếu `QuestDefinition.id` | Thành tựu tâm đắc nhất mà người chơi ghim lên thẻ hồ sơ. |
| **Showcase** | `commendations_count` | `integer` | `int` | `>= 0` | Tổng số lượt khen ngợi ấm cúng (`Cozy Commendations`) nhận được từ khách ghé thăm. |

### 5.3 Định nghĩa Lớp GDScript `PlayerShowcasePayload` & `HideoutLayoutSnapshot`

```gdscript
# res://scripts/data/player_showcase_payload.gd
class_name PlayerShowcasePayload
extends Resource

@export var player_id: String = ""
@export var display_name: String = "Archivist"
@export var title_key: StringName = &""
@export var title_frame_id: StringName = &""
@export var active_dye_palette_id: StringName = &"dye_guild_classic"
@export var equipped_cosmetics: Dictionary = {}
@export var featured_quest_id: StringName = &""
@export var commendations_count: int = 0


static func from_dict(data: Dictionary) -> PlayerShowcasePayload:
	var payload: PlayerShowcasePayload = PlayerShowcasePayload.new()
	payload.player_id = str(data.get("player_id", ""))
	payload.display_name = str(data.get("display_name", "Archivist")).left(24)
	payload.title_key = StringName(str(data.get("title_key", "")))
	payload.title_frame_id = StringName(str(data.get("title_frame_id", "")))
	payload.active_dye_palette_id = StringName(str(data.get("active_dye_palette_id", "dye_guild_classic")))
	payload.equipped_cosmetics = (data.get("equipped_cosmetics", {}) as Dictionary).duplicate(true)
	payload.featured_quest_id = StringName(str(data.get("featured_quest_id", "")))
	payload.commendations_count = maxi(0, int(data.get("commendations_count", 0)))
	return payload


func to_compact_dict() -> Dictionary:
	return {
		"player_id": player_id,
		"display_name": display_name,
		"title_key": String(title_key),
		"title_frame_id": String(title_frame_id),
		"active_dye_palette_id": String(active_dye_palette_id),
		"equipped_cosmetics": equipped_cosmetics.duplicate(true),
		"featured_quest_id": String(featured_quest_id),
		"commendations_count": commendations_count,
	}
```

```gdscript
# res://scripts/data/hideout_layout_snapshot.gd
class_name HideoutLayoutSnapshot
extends Resource

const MAX_PAYLOAD_BYTES: int = 4096
const VALID_ROTATIONS: Array[int] = [0, 90, 180, 270]

@export var schema_version: int = 1
@export var room_id: StringName = &"guild_corner_tier1"
@export var room_name_key: StringName = &"FURNITURE_ROOM_CORNER_T1_NAME"
@export var share_code: String = ""
@export var grid_size: Vector2i = Vector2i(12, 12)
@export var floor_tile_key: StringName = &"TILE_STONE_FLOOR"
@export var updated_at_iso: String = ""
@export var furniture: Array[Dictionary] = []
@export var relic_pedestals: Array[Dictionary] = []
@export var mannequins: Array[Dictionary] = []
@export var owner_showcase: PlayerShowcasePayload = null


static func from_dict(data: Dictionary) -> HideoutLayoutSnapshot:
	var snap: HideoutLayoutSnapshot = HideoutLayoutSnapshot.new()
	snap.schema_version = int(data.get("schema_version", 1))
	snap.room_id = StringName(str(data.get("room_id", "guild_corner_tier1")))
	snap.room_name_key = StringName(str(data.get("room_name_key", "FURNITURE_ROOM_CORNER_T1_NAME")))
	snap.share_code = str(data.get("share_code", ""))

	var raw_grid: Array = data.get("grid_size", [12, 12]) as Array
	if raw_grid.size() >= 2:
		snap.grid_size = Vector2i(
			clampi(int(raw_grid[0]), 8, 16),
			clampi(int(raw_grid[1]), 8, 16)
		)

	snap.floor_tile_key = StringName(str(data.get("floor_tile_key", "TILE_STONE_FLOOR")))
	snap.updated_at_iso = str(data.get("updated_at_iso", ""))

	for entry: Variant in (data.get("furniture", []) as Array):
		if typeof(entry) == TYPE_DICTIONARY:
			snap.furniture.append((entry as Dictionary).duplicate(true))
	for ped: Variant in (data.get("relic_pedestals", []) as Array):
		if typeof(ped) == TYPE_DICTIONARY:
			snap.relic_pedestals.append((ped as Dictionary).duplicate(true))
	for man: Variant in (data.get("mannequins", []) as Array):
		if typeof(man) == TYPE_DICTIONARY:
			snap.mannequins.append((man as Dictionary).duplicate(true))

	var raw_owner: Variant = data.get("owner_showcase", {})
	if typeof(raw_owner) == TYPE_DICTIONARY:
		snap.owner_showcase = PlayerShowcasePayload.from_dict(raw_owner as Dictionary)
	else:
		snap.owner_showcase = PlayerShowcasePayload.new()
	return snap


func serialize_compact_json() -> String:
	var out: Dictionary = {
		"schema_version": schema_version,
		"room_id": String(room_id),
		"room_name_key": String(room_name_key),
		"share_code": share_code,
		"grid_size": [grid_size.x, grid_size.y],
		"floor_tile_key": String(floor_tile_key),
		"updated_at_iso": updated_at_iso,
		"furniture": furniture,
		"relic_pedestals": relic_pedestals,
		"mannequins": mannequins,
		"owner_showcase": owner_showcase.to_compact_dict() if owner_showcase != null else {},
	}
	return JSON.stringify(out)


func is_within_d1_byte_budget() -> bool:
	return serialize_compact_json().to_utf8_buffer().size() <= MAX_PAYLOAD_BYTES
```

---

## 6. `QuestDefinition` & `ArchiveEntry` (Nhiệm vụ Dài hạn & Biên niên sử Cổ vật)

### 6.1 Thiết kế Động lực Dài hạn Mở khóa Ngoại trang & Danh hiệu

Để tạo ra hàng trăm giờ chơi không giới hạn (Unlimited Sandbox Playtime) mà không rơi vào vòng xoáy cày chỉ số nhàm chán, hệ thống nhiệm vụ dài hạn (`QuestDefinition`) và mục lục bảo tàng (`ArchiveEntry`) đo lường **độ tinh thông chiến thuật (Tactical IQ Mastery)** và **bề rộng khám phá thế giới**. Mỗi nhiệm vụ gồm nhiều mốc bậc thang (`milestones` Tier I / II / III), trao thưởng trực tiếp bằng `CosmeticItem`, `DyePalette`, nội thất `Hideout`, và danh hiệu `QUEST_TITLE_*`.

### 6.2 Bảng Đặc tả Trường Dữ liệu `QuestDefinition` & `ArchiveEntry`

| Đối tượng | Tên trường (Field) | Kiểu JSON | Kiểu GDScript | Ràng buộc / Giá trị Hợp lệ | Mô tả Chi tiết |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **Quest** | `id` | `string` | `StringName` | `^quest_[a-z0-9_]+$` | Định danh chuỗi nhiệm vụ dài hạn. |
| **Quest** | `category` | `string` | `StringName` | `"TACTICAL_MASTERY"`, `"ARCHIVE_COLLECTION"`, `"BIOME_ECOLOGY"`, `"DAILY_CHALLENGE"` | Nhánh phân loại trên bảng nhiệm vụ Guild Hall. |
| **Quest** | `name_key` / `desc_key` | `string` | `StringName` | `^QUEST_[A-Z0-9_]+_(NAME\|DESC)$` | Khóa `i18n` tiêu đề và hướng dẫn thử thách. |
| **Quest** | `stat_counter_key` | `string` | `StringName` | Ví dụ `"wet_lightning_multi_hits"`, `"pillar_slam_kills"` | Bộ đếm sự kiện lắng nghe từ `EventBus` để cộng dồn tiến độ xuyên suốt các chuyến thám hiểm. |
| **Quest** | `milestones` | `array<object>` | `Array[Dictionary]` | Mỗi mốc có `tier_index`, `target_count`, `reward_type`, `reward_id` | Chuỗi mốc phần thưởng (`reward_type` thuộc `"COSMETIC"`, `"DYE_PALETTE"`, `"FURNITURE"`, `"TITLE_KEY"`). |
| **Archive** | `id` | `string` | `StringName` | `^archive_[a-z0-9_]+$` | Định danh mục biên niên sử trong Bảo tàng Hội. |
| **Archive** | `wing_id` | `string` | `StringName` | `"RELIC_WING"`, `"BESTIARY_WING"`, `"MASONRY_LORE_WING"` | Khu trưng bày trong thư viện lớn. |
| **Archive** | `name_key` / `lore_key` | `string` | `StringName` | `^ARCHIVE_[A-Z0-9_]+_(NAME\|LORE)$` | Khóa `i18n` tên mục lục và đoạn văn bản khảo cổ mở khóa khi hoàn thành. |
| **Archive** | `unlock_condition` | `object` | `Dictionary` | `type` (`"COLLECT_ITEM_BASE"`, `"DEFEAT_ENEMY_COUNT"`, `"COMPLETE_QUEST"`), `target_id`, `count` | Điều kiện ghi danh vào sách cổ thư. |
| **Archive** | `reward_cosmetic_id` | `string` | `StringName` | Tham chiếu `cosmetics[].id` hoặc `dye_palettes[].id` (tùy chọn) | Kỷ vật thẩm mỹ tặng kèm khi phục dựng xong mục lưu trữ. |

### 6.3 Định nghĩa Lớp GDScript `QuestDefinition` & `ArchiveEntry`

```gdscript
# res://scripts/data/quest_definition.gd
class_name QuestDefinition
extends Resource

const VALID_CATEGORIES: Array[StringName] = [
	&"TACTICAL_MASTERY",
	&"ARCHIVE_COLLECTION",
	&"BIOME_ECOLOGY",
	&"DAILY_CHALLENGE",
]

@export var id: StringName = &""
@export var category: StringName = &"TACTICAL_MASTERY"
@export var name_key: StringName = &""
@export var desc_key: StringName = &""
@export var stat_counter_key: StringName = &""
@export var milestones: Array[Dictionary] = []


static func from_dict(data: Dictionary) -> QuestDefinition:
	var quest: QuestDefinition = QuestDefinition.new()
	quest.id = StringName(str(data.get("id", "")))
	quest.category = StringName(str(data.get("category", "TACTICAL_MASTERY")))
	quest.name_key = StringName(str(data.get("name_key", "")))
	quest.desc_key = StringName(str(data.get("desc_key", "")))
	quest.stat_counter_key = StringName(str(data.get("stat_counter_key", "")))

	for raw_ms: Variant in (data.get("milestones", []) as Array):
		if typeof(raw_ms) == TYPE_DICTIONARY:
			quest.milestones.append((raw_ms as Dictionary).duplicate(true))
	return quest
```

```gdscript
# res://scripts/data/archive_entry.gd
class_name ArchiveEntry
extends Resource

@export var id: StringName = &""
@export var wing_id: StringName = &"MASONRY_LORE_WING"
@export var name_key: StringName = &""
@export var lore_key: StringName = &""
@export var unlock_condition: Dictionary = {}
@export var reward_cosmetic_id: StringName = &""


static func from_dict(data: Dictionary) -> ArchiveEntry:
	var entry: ArchiveEntry = ArchiveEntry.new()
	entry.id = StringName(str(data.get("id", "")))
	entry.wing_id = StringName(str(data.get("wing_id", "MASONRY_LORE_WING")))
	entry.name_key = StringName(str(data.get("name_key", "")))
	entry.lore_key = StringName(str(data.get("lore_key", "")))
	entry.unlock_condition = (data.get("unlock_condition", {}) as Dictionary).duplicate(true)
	entry.reward_cosmetic_id = StringName(str(data.get("reward_cosmetic_id", "")))
	return entry
```

### 6.4 Ví dụ JSON Chuẩn cho `QuestDefinition` & `ArchiveEntry`

```json
{
  "schema_version": 1,
  "quests": [
    {
      "id": "quest_archive_conductor",
      "category": "TACTICAL_MASTERY",
      "name_key": "QUEST_ARCHIVE_CONDUCTOR_NAME",
      "desc_key": "QUEST_ARCHIVE_CONDUCTOR_DESC",
      "stat_counter_key": "wet_lightning_chain_hits",
      "milestones": [
        {
          "tier_index": 1,
          "target_count": 10,
          "reward_type": "DYE_PALETTE",
          "reward_id": "dye_celestial_mint"
        },
        {
          "tier_index": 2,
          "target_count": 50,
          "reward_type": "TITLE_KEY",
          "reward_id": "QUEST_TITLE_STORM_ARCHIVIST"
        }
      ]
    },
    {
      "id": "quest_pillar_breaker",
      "category": "TACTICAL_MASTERY",
      "name_key": "QUEST_PILLAR_BREAKER_NAME",
      "desc_key": "QUEST_PILLAR_BREAKER_DESC",
      "stat_counter_key": "pillar_collision_eliminations",
      "milestones": [
        {
          "tier_index": 1,
          "target_count": 15,
          "reward_type": "DYE_PALETTE",
          "reward_id": "dye_ember_gold"
        },
        {
          "tier_index": 2,
          "target_count": 60,
          "reward_type": "TITLE_KEY",
          "reward_id": "QUEST_TITLE_PILLAR_SOVEREIGN"
        }
      ]
    }
  ],
  "archive_entries": [
    {
      "id": "archive_sunken_conduit",
      "wing_id": "MASONRY_LORE_WING",
      "name_key": "ARCHIVE_SUNKEN_CONDUIT_NAME",
      "lore_key": "ARCHIVE_SUNKEN_CONDUIT_LORE",
      "unlock_condition": {
        "type": "COLLECT_ITEM_BASE",
        "target_id": "conduit_rod",
        "count": 1
      },
      "reward_cosmetic_id": "cosmetic_hat_beret"
    }
  ]
}
```

---

## 7. Quy ước Đặt tên Khóa `i18n`, Token Động & Luật Kiểm tra Tự động (CI Lint Rules)

### 7.1 Cấu trúc Tệp `data/i18n/translations.csv`

- **Định dạng chuẩn Godot 4 CSV**: Dòng tiêu đề đầu tiên bắt buộc là `keys,en` (mã hóa **UTF-8 không BOM**, ký tự xuống dòng `LF`). Trong toàn bộ Phase 0–3, dự án duy trì **duy nhất cột tiếng Anh (`en`)** để tập trung 100% tốc độ phát triển tính năng; khi cần bản địa hóa thêm ngôn ngữ (`vi`, `ja`, `zh`) ở giai đoạn phát hành mở rộng, chỉ cần thêm cột mới sang bên phải mà không sửa bất kỳ tệp code hay JSON nào.
- **Quy tắc trích dẫn dấu phẩy (RFC 4180)**: Bất kỳ chuỗi tiếng Anh nào có chứa dấu phẩy `,` (ví dụ `"Cell: ({x}, {z}) | Facing: {dir}"`) bắt buộc phải bọc trong cặp dấu ngoặc kép `"..."`. Nếu chuỗi có chứa dấu ngoặc kép bên trong, escape bằng hai dấu ngoặc kép liên tiếp `""`.
- **Cơ chế Nạp Kép (Dual-Boot Runtime Loader)**: Trước khi Godot Editor kịp sinh tệp nhị phân `.translation` qua hệ thống `.import`, autoload `TranslationHelper._ready()` đọc trực tiếp `res://data/i18n/translations.csv` bằng `FileAccess.get_csv_line(",")` và đăng ký đối tượng `Translation` cho locale `"en"` vào `TranslationServer`. Nhờ đó, `tr("KEY")` và `TranslationHelper.t(&"KEY", params)` luôn trả về văn bản chuẩn ngay từ lần chạy đầu tiên hoặc khi chạy kiểm thử headless.

### 7.2 Hệ thống Tiền tố Khóa (Namespace Prefix Taxonomy)

| Tiền tố (Prefix) | Phạm vi Sử dụng | Ví dụ Chuẩn trong `translations.csv` |
| :--- | :--- | :--- |
| `GAME_*` | Tên trò chơi, thông tin phiên bản toàn cục | `GAME_TITLE` |
| `HUD_*` | Nhãn giao diện chiến thuật & khám phá trên màn hình chính | `HUD_TURN_COUNTER`, `HUD_GRID_POS`, `HUD_CONTROLS_HINT` |
| `PAUSE_*` | Tiêu đề, phụ đề và nút điều khiển bàn phím của hộp thoại tạm dừng | `PAUSE_TITLE`, `PAUSE_BTN_RESUME`, `PAUSE_BTN_CYCLE_DYE` |
| `DYE_*` | Tên hiển thị và mô tả chất liệu của các bảng màu nhuộm Paper-Doll | `DYE_GUILD_CLASSIC`, `DYE_CELESTIAL_MINT_DESC` |
| `TILE_*` | Tên địa hình chiến thuật hiển thị khi di con trỏ kiểm tra ô | `TILE_STONE_FLOOR`, `TILE_SHALLOW_WATER`, `TILE_RUIN_PILLAR` |
| `ITEM_*` | Tên (`*_NAME`) và mô tả cơ chế (`*_DESC`) của trang bị chiến thuật | `ITEM_OAK_PUSH_STAFF_NAME`, `ITEM_STORM_CONDUIT_ROD_DESC` |
| `AFFIX_*` | Tên và mô tả phụ tố không gian/nguyên tố | `AFFIX_HEAVY_KNOCKBACK_NAME`, `AFFIX_SWAP_ON_HIT_DESC` |
| `ENEMY_*` | Tên và mô tả sinh thái kẻ địch | `ENEMY_RUIN_BEETLE_NAME`, `ENEMY_ARCHIVE_GOLEM_DESC` |
| `INTENT_*` | Tên và mô tả hành động báo trước (Telegraph Inspector) | `INTENT_BEETLE_HORN_CHARGE_NAME`, `INTENT_GOLEM_SEISMIC_SLAM_DESC` |
| `COSMETIC_*` | Tên và mô tả vật phẩm ngoại trang 9-slot Paper-Doll | `COSMETIC_ARMOR_GUILD_NAME`, `COSMETIC_HAT_BERET_DESC` |
| `FURNITURE_*` | Tên phòng, nội thất, bệ cổ vật và ma-nơ-canh trong Personal Corner | `FURNITURE_OAK_STUDY_DESK_NAME`, `FURNITURE_RELIC_PEDESTAL_DESC` |
| `QUEST_*` | Tên nhiệm vụ, mô tả mốc thử thách và danh hiệu (`QUEST_TITLE_*`) | `QUEST_ARCHIVE_CONDUCTOR_NAME`, `QUEST_TITLE_STORM_ARCHIVIST` |
| `ARCHIVE_*` | Tiêu đề và văn bản khảo cổ trong Bảo tàng Hội | `ARCHIVE_SUNKEN_CONDUIT_NAME`, `ARCHIVE_SUNKEN_CONDUIT_LORE` |

### 7.3 Quy tắc Token Động (`{placeholder}`) & Cấm Định dạng Vị trí

1. **Chỉ dùng Named Placeholders dạng `{snake_case}`**: Mọi biến số truyền động vào câu thông báo phải viết thường trong ngoặc nhọn đơn: `{turn}`, `{x}`, `{z}`, `{dir}`, `{preset}`, `{palette}`, `{time}`.
   - Ví dụ chuẩn: `TranslationHelper.t(&"HUD_GRID_POS", {"x": cell.x, "z": cell.y, "dir": facing_str})` khớp với `"Cell: ({x}, {z}) | Facing: {dir}"`.
2. **Nghiêm cấm `%s` / `%d` trong chuỗi `translations.csv`**: Toán tử `%` phụ thuộc chặt vào thứ tự từ ngữ tiếng Anh; khi dịch sang ngôn ngữ đảo trật tự vị ngữ (như tiếng Nhật hoặc tiếng Việt), `%s` sẽ gây sai nghĩa hoặc lỗi kiểu dữ liệu runtime. Phương thức `String.format(params: Dictionary)` của Godot 4 cho phép hoán đổi vị trí `{turn}` và `{time}` tự do theo ngữ pháp từng ngôn ngữ.

### 7.4 Bộ Luật Kiểm tra Tự động (`tools/verify_phase0.py` Lint Contract)

Mỗi lần commit hoặc mở Pull Request trên GitHub Actions, bộ kiểm chứng `tools/verify_phase0.py` thực thi 4 chốt chặn dữ liệu bắt buộc:
1. **Kiểm tra khóa bắt buộc & giá trị không rỗng**: Toàn bộ 25 khóa nền tảng Phase 0 và tất cả các dòng trong `data/i18n/translations.csv` phải có cột `keys` khớp `^[A-Z][A-Z0-9_]+$` và cột `en` khác rỗng sau khi `.strip()`.
2. **Đối chiếu ngược từ GDScript sang CSV**: Quét toàn bộ thư mục `scripts/**/*.gd` tìm mọi lời gọi `tr("...")`, `tr(&"...")`, `.t("...")`, `.t(&"...")`; nếu phát hiện bất kỳ khóa nào chưa khai báo trong `translations.csv`, pipeline CI trả về mã lỗi `1`.
3. **Đối chiếu ngược từ JSON sang CSV**: Quét đệ quy cả 4 tệp JSON trong `data/*/*.json`; mọi trường có tên kết thúc bằng `_key` (nếu không rỗng đối với trường tùy chọn) bắt buộc phải tồn tại trong `translations.csv`.
4. **Cấm chuỗi văn bản cứng trong UI & Dữ liệu**: Không chấp nhận trường `"name": "English Text"` hay `"description": "English Text"` trong bất kỳ schema vật phẩm, kẻ địch, ngoại trang hay nội thất nào (ngoại trừ `display_name` do chính người chơi tự đặt trong `PlayerShowcasePayload`).

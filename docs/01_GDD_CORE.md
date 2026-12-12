# 01 — Core Game Design Document (Đặc Tả Thiết Kế Gameplay Cốt Lõi)

> **Thuộc hệ thống tài liệu**: **GNOL Legacy — MAX Master Plan**  
> **Liên kết chéo**: [DRAFT_PLAN.md](./DRAFT_PLAN.md) | [MAX_MASTER_PLAN.md](./MAX_MASTER_PLAN.md) | [02_DATA_SCHEMAS.md](./02_DATA_SCHEMAS.md) | [03_GODOT4_ARCHITECTURE.md](./03_GODOT4_ARCHITECTURE.md) | [04_SPRITE_SHADER_CONTRACT.md](./04_SPRITE_SHADER_CONTRACT.md) | [05_ASYNC_BACKEND_CICD.md](./05_ASYNC_BACKEND_CICD.md) | [06_IMPLEMENTATION_ROADMAP.md](./06_IMPLEMENTATION_ROADMAP.md) | [07_VIBECODING_GUARDRAILS.md](./07_VIBECODING_GUARDRAILS.md)

---

## 1. Tầm Nhìn Thiết Kế & Bất Biến Ngữ Cảnh Văn Phòng (Design Vision & Office Desk Invariants)

**GNOL Legacy** được thiết kế dựa trên một định đề duy nhất: **mỗi lượt đi là một câu đố không gian minh bạch tuyệt đối, nơi trí tuệ chiến thuật (Tactical IQ) thay thế hoàn toàn sự cày cuốc chỉ số vô nghĩa, và trải nghiệm điều khiển bằng bàn phím đạt độ mượt mà công thái học như một trình soạn thảo code chuyên nghiệp**.

Bốn bất biến thiết kế (Design Invariants) không bao giờ bị phá vỡ ở bất kỳ bản cập nhật nào:

1. **Zero-Mouse Ergonomics (`100% Keyboard-Only`)**: Mọi thao tác đọc trạng thái trận đấu, ngắm kỹ năng, kiểm tra tầm đánh kẻ địch (`Tab` / `TacticalCursor`), hoán đổi trang bị hay đặt đồ trang trí Hideout đều thực thi qua hai preset phím `STANDARD_WASD` và `VIM_HJKL` (`F3` chuyển đổi tức thì).
2. **100% Deterministic Combat (`Zero Output RNG`)**: Khi một lượt đã bắt đầu, không bao giờ tồn tại tỷ lệ đánh trượt (`0% Miss`), không có né tránh ngẫu nhiên (`0% Dodge`) và không có bạo kích may rủi (`0% Random Crit`). Ngẫu nhiên (`DeterministicRNG`) chỉ được phép xuất hiện ở khâu sinh bản đồ, rơi vật phẩm và chọn ý đồ lượt kế tiếp của AI.
3. **Turn-Boundary Persistence (`Atomic Auto-Save`)**: Cuối Bước 6 của mỗi lượt, `SaveManager.autosave_turn_snapshot()` lưu nguyên tử toàn bộ trạng thái xuống `user://saves/autosave.json`. Đóng game hoặc `Alt-Tab` bất kỳ giây nào đều bảo toàn 100% tiến trình.
4. **Cosmetic Prestige Over Power Creep**: Phần thưởng danh giá nhất của trò chơi luôn là ngoại hình **9-slot Paper-Doll**, bảng màu nhuộm **3-Channel Dye Palettes**, hiệu ứng chất liệu shader (`matte`, `metallic`, `glow`, `celestial`) và cổ vật trưng bày trong **Personal Corner Hideout**.

---

## 2. Cấu Trúc Vòng Lặp Gameplay 3 Tầng (3-Tier Nested Gameplay Loop)

```mermaid
flowchart TD
    subgraph MACRO["MACRO LOOP (10 - 200+ Giờ: Di Sản & Vinh Danh)"]
        M1["Phục dựng Relic Archive Catalog\n& Nâng cấp Guild Hall"] --> M2["Mở khóa 9-Slot Paper-Doll Cosmetics,\n3-Channel Dyes & Mở rộng Hideout (12x12 -> 24x24)"]
        M2 --> M3["Thi đấu Daily Seeded Run, Lên tượng Hall of Fame\n& Ghé thăm Hideout qua share_code"]
        M3 --> M1
    end

    subgraph MESO["MESO LOOP (3 - 15 Phút: Chuyến Thám Hiểm Ngắn)"]
        E1["Chọn Điểm Đến từ Hideout:\nOverworld Chunk POI hoặc Endless Archive Rift"] --> E2["Giải 3-6 Phòng Câu Đố Chiến Thuật,\nSự kiện Cổ Ngữ & Thu thập Loot T1-T10+"]
        E2 --> E3["Trích xuất Cổ vật (Extract) tại Waypoint\nvề Guild / Cập nhật Loadout Spatial Verbs"]
        E3 --> E1
    end

    subgraph MICRO["MICRO LOOP (5 - 20 Giây: 1 Lượt Tất Định)"]
        T1["Đọc Telegraphed Intents & Địa hình\n(Tab / TacticalCursor - Zero Mouse)"] --> T2["Ra quyết định Không gian:\nMove 4 hướng / Skill 1-6 / Wait (Space)"]
        T2 --> T3["Xử lý Va chạm Đẩy-Kéo & Chuỗi Nguyên Tố 8x8\n-> AI Thực thi Intent -> Atomic Auto-Save"]
        T3 --> T1
    end

    MICRO ==> MESO
    MESO ==> MACRO
    MACRO -.->|"Mở khóa Verbs, Prestige Modifiers & Thẩm mỹ"| MESO
```

### 2.1 Micro Loop — Một Lượt Đi Tất Định (`5–20 giây`, An toàn `Alt-Tab` tuyệt đối)
1. **Quan sát & Đọc Telegraph (`Read Phase`)**: Trên mặt sàn `XZ`, mọi kẻ địch đều đã khóa cứng **Telegraphed Intent** từ cuối lượt trước (vùng ô nguy hiểm, vector đẩy, thứ tự hành động `[1]`, `[2]`, `[3]`). Người chơi nhấn `Tab` để duyệt nhanh từng kẻ địch hoặc bật `TacticalCursor` để đọc bản tóm tắt kết quả dự kiến ngay trên `HUDOverlay` mà không cần rê chuột.
2. **Cam kết Hành động Không gian (`Commit Phase`)**: Người chơi thực hiện tối đa `1 Move Step` (4 hướng Bắc/Nam/Tây/Đông) + `1 Tactical Action` (`skill_1..skill_6` hoặc dùng vật phẩm bỏ túi), hoặc nhấn `Space` (`action_wait`) để kết thúc lượt sớm.
3. **Phản ứng Dây chuyền & Lưu trữ Nguyên tử (`Resolve & Persist Phase`)**: `TurnManager.commit_player_turn()` kích hoạt chuỗi 6 bước xử lý tất định, kẻ địch khóa telegraph mới cho lượt sau, và `SaveManager` tự động ghi `autosave.json`. Ngay khoảnh khắc chữ `Auto-Saved Turn #N` hiện lên góc HUD, người chơi có thể rời bàn làm việc ngay lập tức.

### 2.2 Meso Loop — Một Chuyến Thám Hiểm POI hoặc Tầng Rift (`3–15 phút`)
- **Hai chế độ thám hiểm song song**:
  - **Overworld Chunk Expeditions**: Bản đồ thế giới chia thành các chunk `32x32` sinh thủ tục bằng `FastNoiseLite` (`DeterministicRNG.world_stream`), khâu nối các cụm di tích thiết kế tay (**Points of Interest — POIs**) trên lưới chiến đấu `12x12` đến `16x16`. Phù hợp cho việc săn nguyên liệu vùng miền (`Biome Mastery`) và giải mã nhiệm vụ cốt truyện thư viện cổ.
  - **Endless Archive Rifts**: Các vết nứt không gian phân tầng sâu vô tận (`Floor 1 -> Floor 100+`). Mỗi tầng là một bài kiểm tra chiến thuật cô đọng kéo dài `2–4 phút`, độ khó tăng theo mật độ tương tác địa hình và tổ hợp kỹ năng quái vật. Cứ mỗi `3 tầng` có một **Archive Waypoint** cho phép cất giữ chiến lợi phẩm an toàn và tạm nghỉ về Hideout.
- **Thích ứng Trang bị Tức thời**: Nhặt một cây trượng `T4` có affix `affix_wet_lightning_arc` ngay giữa tầng Rift sẽ lập tức thay đổi cách người chơi tận dụng các ô `Shallow Water` ở các phòng kế tiếp.

### 2.3 Macro Loop — Phục Dựng Thư Viện Cổ Vật, Khoe Phong Cách & Giao Lưu Bất Đồng Bộ (`10–200+ giờ`)
- Mang **Relic Shards**, **Unidentified Relics** và **Dye Pigments** về Guild để:
  1. Khôi phục bộ sưu tập **Relic Archive Catalog** và hoàn thành các mốc **Monster / Biome Mastery**.
  2. Mở khóa hàng trăm mảnh trang phục **9-slot Paper-Doll**, phối màu trên **Wardrobe Transmog** mà không ảnh hưởng chỉ số chiến đấu.
  3. Mở rộng diện tích **Personal Corner Hideout**, bày cổ vật lên **Relic Pedestals**, mặc đồ cho **Trophy Mannequins** và xuất bản lên **Cloudflare D1** để nhận mã `share_code`.
  4. Tham gia **Daily Seeded Run** toàn cầu (1 hạt giống duy nhất mỗi 24h UTC), ghi danh kèm hình tượng nhân vật Paper-Doll thật lên **Hall of Fame**.

---

## 3. Đặc Tả Hệ Thống Chiến Đấu Tactical IQ (Tactical IQ Combat Specification)

### 3.1 Thứ Tự Xử Lý Lượt 6 Bước Tất Định (6-Step Deterministic Turn Resolution Order)

Mọi lượt chiến đấu trong `TurnManager` bắt buộc tuân thủ nghiêm ngặt máy trạng thái hữu hạn 6 bước theo đúng thứ tự dưới đây. Khi nhiều ô hoặc nhiều thực thể cùng kích hoạt trong một bước, thứ tự ưu tiên luôn được sắp xếp tất định theo:
- **Ô địa hình (Tiles)**: Duyệt theo tọa độ lưới tăng dần `(cell.y_or_z ASC, cell.x ASC)` (từ Bắc xuống Nam, từ Tây sang Đông).
- **Thực thể (Actors)**: Duyệt theo `(initiative_rank ASC, spawn_index ASC)`.

```mermaid
sequenceDiagram
    participant P as "Player Input (Keyboard)"
    participant TM as "TurnManager"
    participant ENV as "1. Environment & Hazard"
    participant ACT as "2-3. Action & Displacement"
    participant ELM as "4. Elemental BFS Chains"
    participant AI as "5-6. Enemy Intent & Telegraph"
    participant SM as "SaveManager (autosave.json)"

    P->>TM: commit_player_turn(action_type, payload)
    TM->>ENV: Bước 1 — Tick Burning/Smoke/Rune theo thứ tự (z, x)
    TM->>ACT: Bước 2 — Thực thi Player Move / Skill & TacticalAffix hooks
    ACT->>ACT: Bước 3 — Giải quyết Push/Pull/Swap/Vault, Slam & Ice Slide
    TM->>ELM: Bước 4 — Lan truyền phản ứng nguyên tố BFS (max_depth = 16)
    TM->>AI: Bước 5 — Kẻ địch sống sót (không Stagger) thực thi Intent đã khóa
    AI->>ACT: Giải quyết va chạm/nguyên tố phát sinh từ đòn đánh của AI
    TM->>AI: Bước 6a — Xóa Stagger cũ, tính & vẽ Telegraph lượt kế tiếp
    TM->>SM: Bước 6b — autosave_turn_snapshot() + cập nhật turn_log_checksum
```

| Bước | Định danh Hệ thống | Quy tắc Xử lý Toán học & Trạng thái Chi tiết |
| :-: | :--- | :--- |
| **1** | **Environment & Hazard Tick** | Duyệt toàn bộ lưới theo thứ tự `(z ASC, x ASC)`:<br>• Ô `Burning Ember` gây `1 Fire DMG` cho đơn vị đứng trên nó (trừ tag `Fireproof` hoặc `Flying`), giảm `ttl -= 1` (về `0` thành `Ash Stone Floor`).<br>• Ô `Smoke Cloud` giảm `ttl -= 1`.<br>• Ô `Resonance Rune Tile` nếu có đơn vị đứng đè sẽ tích `+1 Charge` (đạt `2 Charge` phát xung cộng hưởng `+1 Range` / hồi `1 Cooldown`). |
| **2** | **Player Action** | Thực thi hành động người chơi đã chọn (`move_*`, `skill_1..6`, `item_use`, hoặc `action_wait`).<br>• Áp dụng sát thương trực tiếp (`1–4 DMG`), gắn nhãn nguyên tố sơ cấp (`Fire`, `Lightning`, `Frost`, `Wind`, `Physical`, `Water`, `Oil`, `Arcane`) lên mục tiêu và ô mục tiêu.<br>• Kích hoạt các hook `on_cast` và `on_hit` từ danh sách `TacticalAffix` đang trang bị. |
| **3** | **Displacement & Collision Resolution** | Giải quyết toàn bộ hàng đợi vector dịch chuyển (`Push(N)`, `Pull(N)`, `Swap`, `Vault`, `Knock-Aside`) từng nấc **`1 cell`** một.<br>• Kiểm tra tức thời: **Wall/Pillar Slam** (`+1` hoặc `+2 DMG` + `Stagger`), **Unit-into-Unit Collision** (cả hai nhận `1 DMG` + xét truyền động lượng), **Sheet Ice Momentum Slide** (trượt tiếp đến khi gặp vật cản) và **Chasm/Deep Water Fall**. |
| **4** | **Elemental & Tile Chain Reactions** | Chạy vòng lặp lan truyền theo đợt sóng BFS (`wave = 1 .. MAX_CHAIN_DEPTH` với `MAX_CHAIN_DEPTH = 16` chống lặp vô hạn):<br>• Sét lan truyền qua vùng `Shallow Water` liên thông 4 hướng; Lửa bắt cháy chuỗi `Oil Slick` và `Moss Grass` (sinh `Smoke Cloud`); Băng đóng băng `Shallow Water` thành `Sheet Ice`; Cột `Cracked Ruin Pillar` bị vỡ sập đổ dài `2 cells` theo hướng lực tác động. |
| **5** | **Telegraphed Enemy Intent Execution** | Duyệt từng kẻ địch còn sống theo `(initiative_rank ASC, spawn_index ASC)`:<br>• Nếu kẻ địch mang trạng thái `Staggered`: **Bỏ qua hành động**, hiển thị nhãn `[STAGGERED — INTENT CANCELLED]`.<br>• Nếu không bị `Staggered`: Thực thi **chính xác `IntentPattern` đã báo trước** từ **ô hiện tại** (hoặc ô khóa cứng trên mặt đất đối với `Lobbed Mortar`). **Friendly Fire bật 100%**: kẻ địch bị người chơi đẩy lệch hướng sẽ chém/húc thẳng vào đồng bọn của chúng! (Mọi dịch chuyển/nguyên tố sinh ra từ đòn của mỗi kẻ địch được khép kín qua trình giải Bước 3–4 ngay trước khi sang kẻ địch tiếp theo). |
| **6** | **Enemy Next-Turn Intent Telegraph & Atomic Auto-Save** | • Xóa cờ `Staggered` của lượt vừa qua; giảm thời gian hồi chiêu (`cooldown -= 1`).<br>• Mỗi kẻ địch còn sống gọi bộ chấm điểm AI tất định sử dụng `DeterministicRNG.combat_stream` để chốt `IntentPattern` mới + vector hướng/ô mục tiêu, vẽ trực quan lên `TelegraphOverlay3D`.<br>• Nối băm kết quả lượt vào chuỗi `turn_log_checksum` và gọi `SaveManager.autosave_turn_snapshot()` ghi nguyên tử xuống `user://saves/autosave.json`. |

---

### 3.2 Hệ Phân Loại Ý Đồ Kẻ Địch & Ngôn Ngữ Telegraph Không Dùng Chuột (Telegraphed Intent Taxonomy)

Để người chơi đọc bàn cờ trong vòng dưới 3 giây mà **không bao giờ cần rê chuột (Zero Mouse Hover)**, mọi `IntentPattern` được chuẩn hóa thành **7 họ hành vi** với bảng mã màu tương phản cao (thân thiện cả với người mù màu nhờ kết hợp **Màu sắc + Họa tiết viền + Biểu tượng vector**):

| Họ Intent (`intent_family`) | Ký hiệu & Mã màu Lưới (`TelegraphOverlay3D`) | Quy tắc Khóa Tọa độ (`lock_mode`) | Hành vi Thực thi ở Bước 5 | Cách Hóa giải Chiến thuật Điển hình |
| :--- | :--- | :--- | :--- | :--- |
| **1. `MELEE_CLEAVE`**<br>*(Chém Quét Cận Chiến)* | Đỏ San Hô `#FF5A5F`<br>Viền liền dày + Icon Kiếm chéo (`⚔`) | `ACTOR_RELATIVE`<br>*(Dịch chuyển theo vị trí mới của quái)* | Gây `1–3 Physical DMG` trên `1 ô` trước mặt, hình quạt ngang `1x3` hoặc chữ `L`. | `Push(1)` lùi kẻ địch ra xa 1 ô, `Knock-Aside` sang ngang để nó chém vào đồng bọn, hoặc đập tường gây `Stagger`. |
| **2. `LINEAR_CHARGE`**<br>*(Húc Thẳng Xung Kích)* | Cam Hổ Phách `#FF9F1C`<br>Mũi tên sọc kép (`⋙`) dọc tia `N` ô | `ACTOR_FACING_RAY`<br>*(Lao theo hướng mặt hiện tại từ ô mới)* | Lao thẳng tối đa `N` ô (`3–6 ô`), húc mục tiêu đầu tiên gây `2 DMG` + `Push(1)`. **Nếu lao thẳng vào tường/cột mà không trúng ai (hoặc sau khi húc), tự chịu `1 Self-Slam DMG` + `Stagger`!** | Bước ngang khỏi đường ray để quái tự húc sập `Cracked Ruin Pillar`, hoặc `Swap` một con quái khác vào giữa đường lao. |
| **3. `LOBBED_MORTAR`**<br>*(Pháo Cầu Vồng AoE)* | Vàng Nắng `#FFD166`<br>Tâm ngắm chữ thập đứt nét (`⊕`) | `WORLD_CELL_LOCKED`<br>*(Khóa cứng tọa độ mặt đất `(x, z)`)* | Phóng đạn vòng cung qua đầu vật cản thấp xuống đúng ô `(x, z)` (hoặc vùng chữ thập `5 ô`) đã khóa, gây `2 DMG` + hiệu ứng nguyên tố. *Lưu ý: Bị `Stagger` sẽ hủy phát bắn.* | Bước ra khỏi tâm ngắm rồi **`Push`/`Pull`/`Swap` chính kẻ địch vào ô tâm ngắm của đồng đội nó**! |
| **4. `GRAPPLING_FORCE`**<br>*(Móc Kéo / Sóng Đẩy)* | Tím Thạch Anh `#B565F7`<br>Mũi tên móc ngược (`↼`) hoặc sóng tỏa (` outward `) | `ACTOR_FACING_RAY` | Bắn dây móc thẳng `2–5 ô` kéo mục tiêu đầu tiên trên tia về sát mặt (`Pull(N)` + `1 DMG`), hoặc dậm đất đẩy văng mọi đơn vị đứng cạnh `Push(2)`. | Nấp sau `Cracked Ruin Pillar` (móc trúng cột sẽ kéo người con quái hoặc giật sập cột), hoặc đứng chặn trên `Moss Grass` cháy/khói. |
| **5. `ELEMENTAL_SEED`**<br>*(Gieo Địa Hình Nguyên Tố)* | Xanh Ngọc Lam `#2EC4B6`<br>Viền chấm lục giác + Icon Nguyên tố (`💧/🔥/❄/🛢`) | `WORLD_CELL_LOCKED` hoặc `ACTOR_RING` | Biến đổi `2–4 ô` mục tiêu thành `Shallow Water`, `Oil Slick`, `Burning Ember` hoặc `Sheet Ice` (kèm `1 Elemental DMG` nếu trúng trực tiếp). | Chiếm dụng ngay chính bãi địa hình quái vừa gieo (ví dụ lợi dụng vũng nước của `Conduit Wisp` để giật sét ngược lại cả đàn quái). |
| **6. `REACTIVE_STANCE`**<br>*(Thế Thủ Phản Đòn)* | Xanh Lam Thép `#4EA8DE`<br>Khiên bán nguyệt ở cạnh ô hướng mặt (`🛡`) | `ACTOR_FACING_EDGE`<br>*(Bảo vệ duy nhất cạnh hướng mặt)* | Giảm `100%` sát thương đòn đánh trực diện từ phía trước và lập tức phản đòn `Push(2)` + `1 DMG` vào kẻ tấn công cận chiến. | Đánh vòng từ cạnh bên/sau lưng (`Flank`), giật sét lan dưới chân qua `Shallow Water`, hoặc dùng lực đẩy ngang đập lưng nó vào tường (`Wall Slam` xuyên khiên!). |
| **7. `SUMMON_ANCHOR`**<br>*(Triệu Hồi / Cột Cộng Hưởng)* | Xanh Lá Cổ Ngữ `#80ED99`<br>Vòng tròn cổ ngữ xoay (`❖`) tại ô triệu hồi | `WORLD_CELL_LOCKED` + dây nối `Tether` | Sau 1 lượt niệm chú, gọi thêm 1 construct (`2 HP`) tại ô chỉ định hoặc cấp khiên `+1 Armor` cho đồng minh nối dây. **Hủy ngay nếu bị `Stagger` hoặc bị đẩy rời khỏi ô đứng niệm!** | Dùng bất kỳ kỹ năng `Push(1)`, `Pull(1)` hoặc `Swap` nào để dịch chuyển pháp sư lệch khỏi ô neo (`Anchor Break`), hoặc bước đè lên chính ô triệu hồi để nghiền nát vật triệu hồi (`Spawn Block = 1 DMG` cho vật triệu hồi & hủy gọi). |

#### Giao thức Kiểm tra Telegraph Không Cần Chuột (`Zero-Mouse Inspection Protocol`)
- **Chế độ Mặc định (`Overview Layer`)**: Hiển thị số thứ tự hành động `[1]`, `[2]`, `[3]` ngay trên đầu mỗi `PaperDollActor` / Enemy `Sprite3D` cùng màu viền ô mục tiêu.
- **Duyệt Nhanh Mục Tiêu bằng `Tab` (`target_next`)**: Mỗi lần nhấn `Tab` (hoặc `Shift+Tab` lùi), tiêu điểm khóa lần lượt vào kẻ địch `[1] -> [2] -> [3]`:
  - Làm mờ (`opacity 25%`) telegraph của các quái khác để tách bạch hoàn toàn các vùng AoE chồng lấn.
  - Thanh **Tactical Readout Bar** ở đáy `HUDOverlay` hiển thị công thức dự báo tường minh qua `TranslationHelper.t()`:
    > `[#2] Ruin Beetle (HP: 4/4) | Intent: LINEAR_CHARGE East (4 cells) -> Collides with Cracked Ruin Pillar at (8, 5): Pillar Topples East + Beetle takes 1 Slam DMG & Stagger!`
- **Con Trỏ Chiến Thuật Tự Do (`TacticalCursor`)**: Khi chọn kỹ năng định hướng hoặc bật chế độ quan sát bàn cờ, người chơi di chuyển khung sáng `1m x 1m` bằng `WASD` / `HJKL` để đọc thông tin chi tiết của bất kỳ ô `(x, z)` nào (loại tile, thời gian tồn tại hiệu ứng, danh sách mọi đòn đánh đang nhắm vào ô đó).

---

### 3.3 Công Thức Dịch Chuyển Không Gian & Toán Học Va Chạm (Displacement & Collision Formulas)

Gọi lưới chiến đấu là tập hợp các ô nguyên $G = \{(x, z) \in \mathbb{Z}^2 \mid 0 \le x < W, \; 0 \le z < H\}$.  
Mọi vector dịch chuyển cơ sở trên lưới 4 hướng thuộc tập đơn vị trực giao:
$$\hat{u} \in \{(0, -1)_{\text{North}}, \; (0, 1)_{\text{South}}, \; (-1, 0)_{\text{West}}, \; (1, 0)_{\text{East}}\}$$

#### A. Năm Phép Biến Đổi Vị Trí Cơ Bản (`5 Spatial Displacement Verbs`)

1. **`Push(target, u_hat, N)` — Đẩy Thẳng $N$ Ô**:
   - Lặp từng bước rời rạc $s = 1 \dots N$. Tại mỗi bước, xét ô kế tiếp $c_{\text{next}} = c_{\text{curr}} + \hat{u}$ với xung lượng còn lại $F_{\text{rem}} = N - s + 1$:
     - Nếu $c_{\text{next}} \notin G$ (biên đấu trường tường kín) hoặc chứa vật cản cứng (`Solid Wall`, `Cracked Ruin Pillar`, `Closed Gate`): **Dừng dịch chuyển tại $c_{\text{curr}}$** và kích hoạt **Wall / Pillar Slam** với lực $F_{\text{rem}}$.
     - Nếu $c_{\text{next}}$ đang có một đơn vị khác $B$ chiếm giữ: **Dừng tại $c_{\text{curr}}$** và kích hoạt **Unit-into-Unit Collision** giữa `target` và $B$ với lực $F_{\text{rem}}$.
     - Nếu $c_{\text{next}}$ trống: Di chuyển `target` sang $c_{\text{next}}$. Nếu $c_{\text{next}}$ là `Chasm/Pit` hoặc `Deep Water` (và $s = N$ hoặc đơn vị không có `Flying`), kích hoạt kiểm tra rơi hố ngay khi kết thúc xung lực (hoặc ngay lập tức nếu rơi vực sâu). Nếu $c_{\text{next}}$ là `Sheet Ice` và $s = N$, kích hoạt tiếp **Ice Momentum Slide** theo cùng vector $\hat{u}$.

2. **`Pull(target, u_hat_toward_source, N)` — Kéo Lại Gần $N$ Ô**:
   - Vector kéo $\hat{u} = \text{sign}(c_{\text{source}} - c_{\text{target}})$ (chỉ hợp lệ khi cùng hàng $x$ hoặc cùng cột $z$).
   - Lặp từng bước $s = 1 \dots N$ giống `Push`, **ngoại trừ quy tắc dừng an toàn trước mặt người kéo**: nếu $c_{\text{next}} == c_{\text{source}}$, đơn vị bị kéo dừng gọn gàng ở ô kề sát người kéo mà **không** gây va chạm Unit-into-Unit với chính người kéo (trừ phi kỹ năng ghi rõ `Over-Pull Slam`). Nếu bị chặn giữa đường bởi một kẻ địch thứ ba hoặc cột đá, vẫn kích hoạt đầy đủ **Collision / Pillar Slam**!

3. **`Swap(actor_a, actor_b)` — Hoán Đổi Tức Thời**:
   - Hoán vị nguyên tử tọa độ $(c_a, c_b) \leftarrow (c_b, c_a)$ mà không đi qua các ô trung gian (bỏ qua tường chắn giữa hai thực thể).
   - Điều kiện hợp lệ: Không thực thể nào mang cờ `Anchored` / `Immovable`.
   - Ngay sau khi đổi chỗ, cả $A$ và $B$ đều kích hoạt sự kiện `on_cell_entered` tại ô mới (ví dụ: đổi chỗ kẻ địch bay lơ lửng bằng một kẻ địch bộ binh đang đứng trên mặt đất để thả kẻ bộ binh rơi thẳng xuống `Chasm/Pit`!).

4. **`Vault(jumper, u_hat)` — Nhảy Vượt Qua Đầu (`Leap-Frog`)**:
   - Yêu cầu ô liền kề $c_{\text{pivot}} = c_{\text{jumper}} + \hat{u}$ có chứa một thực thể hoặc vật cản thấp (`Low Prop`, `Enemy`, `Ally`), và xét ô đáp $c_{\text{land}} = c_{\text{jumper}} + 2\hat{u}$:
     - Nếu $c_{\text{land}}$ trống và đi được: `jumper` đáp xuống $c_{\text{land}}$, quay mặt ngược lại $-\hat{u}$ (vào lưng `pivot`), đồng thời tùy theo kỹ năng có thể gây `Push(pivot, -u_hat, 1)` hoặc gắn `Exposed`.
     - Nếu $c_{\text{land}}$ là tường cứng: Không thể kích hoạt `Vault` (bị khóa trên UI preview).
     - Nếu $c_{\text{land}}$ có kẻ địch $B$ (với kỹ năng `Drop-Vault`): Cả `jumper` và $B$ nhận `1 Collision DMG` và $B$ bị đẩy `Push(B, u_hat, 1)` nhường chỗ!

5. **`Knock-Aside(target, attack_u_hat, side_sign)` — Hất Văng Vuông Góc**:
   - Với vector tấn công $\hat{u} = (u_x, u_z)$ và chiều hất $s \in \{-1_{\text{Left}}, +1_{\text{Right}}\}$, vector dịch chuyển vuông góc được định nghĩa chính xác là:
     $$\hat{u}_{\perp} = (-u_z \cdot s, \; u_x \cdot s)$$
   - Sau đó thực thi `Push(target, u_perp, N)` (thường $N = 1$ hoặc $2$). Cực kỳ hữu hiệu để hất kẻ địch đang chặn hành lang hẹp đập ngang vào vách tường hành lang hoặc rơi xuống rãnh nước hai bên cầu.

#### B. Quy Tắc Sát Thương Va Chạm & Rơi Địa Hình (`Slam, Collision & Fall Rules`)

| Tình huống Va chạm | Công thức Sát thương & Hiệu ứng Trạng thái | Tương tác Nâng cao / Ngoại lệ Tag |
| :--- | :--- | :--- |
| **Standard Wall Slam**<br>*(Đập tường cứng với $F_{\text{rem}} = 1$)* | Mục tiêu nhận **`+1 Collision DMG`** + trạng thái **`Stagger`** (hủy hoàn toàn `IntentPattern` ở Bước 5 của lượt hiện tại!). | Nếu người chơi có affix `affix_wall_rebound`, mục tiêu nảy ngược `1 ô` theo $-\hat{u}$ sau khi nhận sát thương đập tường. |
| **Heavy / Pillar Slam**<br>*(Đập với $F_{\text{rem}} \ge 2$ hoặc đập vào `Cracked Ruin Pillar`)* | Mục tiêu nhận **`+2 Collision DMG`** + **`Stagger`**. Nếu đập vào `Cracked Ruin Pillar`, cột đá bị trừ `1 Structural HP` (hoặc **sập đổ ngay lập tức** nếu $F_{\text{rem}} \ge 2$). | Cột đổ tiếp tục nghiền `2 ô` phía sau theo vector $\hat{u}$, tạo chuỗi sát thương domino kép. |
| **Unit-into-Unit Collision**<br>*(Đơn vị $A$ va vào đơn vị $B$ với $F_{\text{rem}} \ge 1$)* | **Cả $A$ và $B$ đều nhận `+1 Collision DMG`**. $A$ dừng tại ô ngay trước $B$. | **Truyền Động Lượng (`Chain Transfer`)**: Mặc định xung lực triệt tiêu ($F_{\text{rem}} \to 0$). Nếu kỹ năng/vật phẩm có cờ `chain_momentum = true` hoặc $A$ mang tag `Heavy` đâm vào $B$ (`Normal`), xung lực dư $F_{\text{rem}} - 1$ truyền sang $B$: gọi đệ quy `Push(B, u_hat, F_rem - 1)`! |
| **Rơi xuống `Chasm / Pit`**<br>*(Vực Thẳm Không Đáy)* | • Tag `Flying`: Bay lơ lửng an toàn; **NHƯNG** nếu nhận `Stagger` hoặc `Frozen` khi đang ở trên ô vực -> **Rơi tức thì!**<br>• Tag `Normal` (Quái): **Tiêu diệt tức khắc (`Ring-Out Kill`)**; túi đồ/mảnh Relic tự động văng lên ô đất liền gần nhất để người chơi không bao giờ mất loot!<br>• **Player**: Không chết oan 1 phát — mất **`2 HP` (`Grapple Recovery Penalty`)** và dùng dây móc leo trở lại ô đất liền cuối cùng.<br>• Tag `Heavy` / `Boss`: Nhận **`3 Crushing DMG`** + `Stagger` và nhảy bật lại mép vực (không bị one-shot boss). | Nếu `Cracked Ruin Pillar` đổ ngang qua `1 ô` `Chasm/Pit`, ô vực đó được lấp thành **`Stone Bridge` vĩnh viễn** trong trận đấu! |
| **Rơi xuống `Deep Water`**<br>*(Vực Nước Sâu)* | • Tag `Aquatic` / `Flying`: Đứng/bơi bình thường (gắn `Wet`).<br>• Tag `Normal` (Quái bộ binh): Chìm ngay (`Drown Kill`).<br>• **Player** & Tag `Heavy`: Mất **`2 HP`** (Heavy mất **`3 HP`** + đoản mạch nếu là Construct), gắn trạng thái `Wet` và dạt lại ô bờ gần nhất kèm `Stagger`. | Ô `Deep Water` trúng `Frost` bậc cao có thể đóng băng bề mặt tạm thời thành `Sheet Ice` (`ttl = 3 turns`) đi qua được! |

---

### 3.4 Ma Trận Tương Tác Nguyên Tố & Địa Hình `8x8` (8x8 Elemental & Tile Interaction Matrix)

Trái tim giải đố của **GNOL Legacy** nằm ở ma trận **8 Loại Ô Địa Hình (`8 Tactical Tiles`) $\times$ 8 Tác Nhân Nguyên Tố / Vật Lý (`8 Forces & Elements`) = 64 quy tắc tất định**. Mọi quy tắc đều không có xác suất ẩn:

| Ô Địa Hình \ Tác Nhân | 1. `Fire` (Lửa) | 2. `Lightning` (Sét) | 3. `Frost` (Băng) | 4. `Wind / Force` (Gió) | 5. `Physical Impact` (Va Đập) | 6. `Water / Hydro` (Nước) | 7. `Oil / Tar` (Dầu) | 8. `Arcane Resonance` (Cộng Hưởng) |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **1. `Shallow Water`**<br>*(`TILE_SHALLOW_WATER`)* | Bốc hơi thành `Steam Mist` (`1 turn`, chặn tầm nhìn xa, xóa nước) + gây `+1 Scald DMG`. | **BFS Flood Lightning**: Giật toàn bộ vùng nước liên thông 4 hướng (`+1 Lightning DMG` + `Shocked`). | Đóng băng tức thì thành **`Sheet Ice`**; đơn vị đang đứng trong nước bị gắn `Rooted (1 turn)`. | Đẩy gợn nước lan thêm `1 ô` theo hướng gió $\hat{u}$, làm `Wet` đơn vị ở ô kế tiếp. | Bắn nước tung tóe ra `4 ô` kề cạnh trực giao, gắn trạng thái `Wet` cho đơn vị xung quanh. | Giữ nguyên `Shallow Water`, làm mới trạng thái `Wet` và xóa `Burning` trên đơn vị. | Dầu nổi loang trên mặt nước thành `Oil-Slicked Water` (vừa dẫn điện vừa bắt lửa!). | Khuếch đại xung cổ ngữ truyền dọc mạch nước, hồi `+1 Energy/Cooldown` cho đồng minh đứng trong nước. |
| **2. `Moss Grass`**<br>*(`TILE_MOSS_GRASS`)* | Bắt cháy thành **`Burning Ember`** (`ttl = 2`) + sinh **`Smoke Cloud`** (`ttl = 2`, **chặn Ranged LoS**!). | Cháy xém nhẹ thành `Dry Grass` (lần dính `Fire` hoặc `Lightning` kế tiếp sẽ bùng lửa ngay). | Phủ sương giá thành `Frosted Grass` (đi vào tốn `2 Move` / làm chậm `Move -1` cho AI). | Thổi rạp cỏ, gom phấn hoa đẩy lùi đơn vị nhẹ `Push(1)` theo chiều gió. | Đập nát lớp rêu thành `Ancient Stone Floor` thường. | Tươi tốt thành `Lush Sanctuary Grass` (kết thúc lượt trên ô này xóa `Poison`/`Bleed`). | Thấm đẫm dầu thành **`Oil Slick`** dễ bắt lửa dây chuyền. | Nở hoa phát sáng `Luminous Moss` (`ttl = 3`), soi sáng mục tiêu tàng hình và `+1 DMG` đòn kế tiếp vào kẻ đứng trên đó. |
| **3. `Burning Ember`**<br>*(`TILE_BURNING_EMBER`)* | Làm mới `ttl = 3` và bùng nổ nhiệt `+1 Fire DMG` tức thời tại ô đó. | Tạo vụ nổ Plasma nhỏ (`Overload`): gây `+1 Fire/Lightning DMG` cho ô đó và `4 ô` kề cạnh rồi tắt lửa. | Dập tắt lửa ngay lập tức thành `Steam Mist` (`ttl = 1`, chặn Ranged LoS). | **Firestorm Spread**: Thổi tàn lửa lan sang `1–2 ô` tiếp theo theo chiều gió $\hat{u}$ (đốt cháy cỏ/dầu trên đường đi!). | Giẫm/đập mạnh bắn tia lửa gây `+1 Fire DMG` cho kẻ bị đập vào ô than hồng. | Dập tắt hoàn toàn thành `Steam Mist` (`ttl = 1`) + sàn đá ướt. | **Bùng Nổ Dầu (`Flash Detonation`)**: Gây **`+2 Fire DMG`** ngay lập tức và duy trì `Burning Ember` (`ttl = 3`)! | Biến thành `Astral Flame` màu lam tím: không đốt cháy Player nhưng gây `2 DMG` cho kẻ địch mỗi lượt (`ttl = 2`). |
| **4. `Oil Slick`**<br>*(`TILE_OIL_SLICK`)* | **Chain Ignition (BFS)**: Bắt lửa dây chuyền toàn bộ vũng dầu liên thông thành **`Burning Ember`** + `+1 Fire DMG` tức thời! | Không dẫn điện trực tiếp, nhưng tia lửa điện kích nổ ô dầu tại điểm đánh thành `Burning Ember`. | Đông đặc thành `Hardened Tar` (`ttl = 2`): khóa chân ngăn kẻ địch sử dụng `LINEAR_CHARGE` và giảm `Move = 1`. | Đẩy trôi vệt dầu dịch đi `1 ô` theo hướng gió $\hat{u}$. | Đơn vị bị đẩy đập xuống vũng dầu bị trượt thêm `1 ô` (`Oil Skid +1 cell`) và dính `Oiled` (`+1 Fire DMG` nhận vào). | Rửa trôi dầu đi `1 ô` ra rìa ngoài, thay thế tâm bằng `Shallow Water`. | Mở rộng bán kính vũng dầu tràn sang ô trống có độ cao thấp nhất kề cạnh. | Biến dầu thành `Alchemical Flux`: bất kỳ nguyên tố nào chạm vào tiếp theo đều tăng bán kính nổ thêm `+1 Ring`. |
| **5. `Sheet Ice`**<br>*(`TILE_SHEET_ICE`)* | Tan chảy ngay lập tức trở lại thành **`Shallow Water`** (gắn `Wet` cho đơn vị đang đứng). | Truyền tia sét trượt thẳng dọc dải băng theo tia trực giao (không tỏa ngang như nước) gây `+1 DMG`. | Gia cố thành `Reinforced Permafrost` (tăng sát thương va chạm khi trượt băng đập tường thêm `+1 DMG`). | **Gale Skate**: Đẩy mọi đơn vị đang đứng trên mặt băng trượt hết chiều dài dải băng theo hướng gió $\hat{u}$! | **Ice Shatter**: Va đập nặng ($F_{\text{rem}} \ge 2$ hoặc Pillar Topple) đập vỡ băng thành `Shallow Water` (hoặc `Deep Water` nếu gốc là vực nước) + `+1 Pierce DMG`. | Đóng băng bồi đắp thêm `1 ô` nước kề cạnh thành `Sheet Ice`. | Phủ dầu lên băng tạo `Slick Black Ice`: đơn vị trượt qua dính thêm `Oiled`. | Tạo gương phản chiếu `Mirror Ice`: khúc xạ tia kỹ năng tầm xa đổi hướng `90°` theo chiều mũi tên cổ ngữ. |
| **6. `Cracked Ruin Pillar`**<br>*(`TILE_RUIN_PILLAR`)* | Nung nóng cột đá thành `Superheated Pillar`: kẻ nào bị đập vào cột nhận thêm `+1 Fire DMG`. | Cột thu lôi cổ đại: hút tia sét đánh gần đó và phóng hồ quang sang kẻ địch gần nhất trong bán kính `2 ô` (`1 DMG`). | Đóng băng vết nứt (`Brittle Frost`): lần chịu lực `Physical Impact` kế tiếp chắc chắn làm cột sập ngay với chỉ `1 lực` + bắn mảnh băng `4 hướng` (`1 DMG`). | Gió lốc mạnh (`Force >= 2`) xô đổ cột đá dài `2 ô` theo chiều gió $\hat{u}$! | **Directional Pillar Topple**: Giảm `1 HP` cột (hoặc sập ngay nếu Slam $F_{\text{rem}} \ge 2$). Cột đổ đè **`2 ô` thẳng hàng** gây **`2 DMG` + `Stagger`**, để lại `Rubble Cover`! | Làm rêu ẩm bám chân cột, không đổi kết cấu nhưng dẫn điện nối cầu giữa 2 vũng nước cách cột. | Áo dầu lên cột: khi cột bị đánh lửa hoặc đổ qua `Burning Ember`, cả 2 ô đống đổ nát bốc cháy thành tường lửa! | Kích hoạt lõi cổ vật bên trong cột, biến cột thành `Active Obelisk` phát khiên `+1 Temp Shield` cho Player khi đứng kề. |
| **7. `Chasm / Pit`**<br>*(`TILE_CHASM_PIT`)* | Luồng khí nóng bốc lên từ vực (`Thermal Updraft`, `ttl = 2`): cho phép dùng `Vault` nhảy qua vực rộng `2 ô`! | Không đổi địa hình; đánh trúng đơn vị `Flying` đang bay trên vực làm nó `Stagger` -> **rơi thẳng xuống vực tử vong**! | Kết tinh cầu băng mỏng `Fragile Ice Bridge` (`ttl = 1`, chịu được đúng `1 lượt` bước qua rồi vỡ!). | Tạo xoáy gió hút (`Vortex Pull`): kéo các đơn vị đứng sát mép vực dịch `1 ô` vào lòng vực nếu không có `Anchored`! | Nếu `Cracked Ruin Pillar` đổ đè qua ô vực, lấp đầy ô vực thành **`Ancient Stone Bridge` đi qua vĩnh viễn**! | Không đổi (nước đổ xuống vực sâu mất hút). | Không đổi (dầu chảy xuống vực). | Dựng cầu ánh sáng `Aether Bridge` (`ttl = 3`) cho phép mọi đơn vị đi bộ qua vực an toàn. |
| **8. `Resonance Rune Tile`**<br>*(`TILE_RESONANCE_RUNE`)* | Nạp ấn `Solar Rune`: đơn vị bước lên nhận buff đòn đánh kế tiếp kèm hiệu ứng `Fire` + `Push(1)`. | Nạp ấn `Storm Rune`: lập tức phóng tia sét dây chuyền sang tất cả các `Resonance Rune Tile` khác trên bản đồ (`1 DMG` lên kẻ địch đứng trên ấn)! | Nạp ấn `Glacier Rune`: đóng băng `4 ô` trực giao quanh ấn thành `Sheet Ice`. | Nạp ấn `Zephyr Rune`: đơn vị bước vào được phóng miễn phí `2 ô` theo hướng di chuyển (`Free Dash 2` không tốn lượt!). | Dậm mạnh lên ấn (`Slam` hoặc `Drop-Vault`) giải phóng sóng chấn động đẩy lùi `4 ô` xung quanh `Push(1)`. | Nạp ấn `Tide Rune`: xóa toàn bộ debuff và hồi `1 HP` (giới hạn `1 lần / phòng`) khi Player kết thúc lượt trên ấn. | Làm bẩn mặt cổ ngữ (`Muted Rune`): khóa ấn không hoạt động cho đến khi được lửa đốt sạch hoặc nước rửa trôi. | **Overcharge Cascade**: Kích hoạt đồng thời toàn bộ hiệu ứng của mọi ấn cổ ngữ đang sáng trên đấu trường rồi chuyển ấn sang trạng thái nghỉ (`Cooldown 3 turns`). |

#### Bốn Thuật Toán Phản Ứng Dây Chuyền Cốt Lõi (Deterministic Chain Algorithms)
1. **BFS Flood Lightning trên Vùng Nước Liên Thông**: Khi ô $c_0$ có nước nhận nhãn `Lightning`, thuật toán chạy tìm kiếm theo chiều rộng (BFS) trên đồ thị 4 láng giềng trực giao qua các ô `Shallow Water` / `Oil-Slicked Water` (giới hạn tối đa `MAX_BFS_CELLS = 24`), sắp xếp thứ tự nhận sát thương theo khoảng cách Manhattan $d(c_0, c)$ tăng dần, rồi theo `(z ASC, x ASC)`. Mỗi thực thể trong vùng liên thông nhận đúng `1 lần` sát thương `+1 Lightning DMG` + `Shocked` (phá vỡ ngay `REACTIVE_STANCE`).
2. **Momentum Ice Sliding**: Thực thể tiến vào ô `Sheet Ice` theo vector đơn vị $\hat{u}$ sẽ lặp `while current_cell is Sheet Ice`: thử bước tới $c + \hat{u}$. Nếu gặp ô không phải băng thì dừng êm trên ô đó; nếu gặp tường/cột/thực thể khác thì kích hoạt ngay công thức **Wall Slam / Unit Collision** với $F_{\text{rem}} = 1$ rồi dừng lại trên ô băng cuối cùng trước vật cản!
3. **Directional Pillar Topple (`2-Cell Line Crush`)**: Khi `Cracked Ruin Pillar` tại $c_p$ sập theo vector $\hat{u}$, nó quét lần lượt $c_1 = c_p + \hat{u}$ và $c_2 = c_p + 2\hat{u}$: gây `2 Crushing DMG` + `Stagger` lên mọi thực thể tại $c_1, c_2$; ô gốc $c_p$ trở thành `Stone Floor` đi qua được; $c_1, c_2$ nếu là sàn thường sẽ đặt vật cản thấp `Rubble Low Cover` (chặn đi bộ nhưng pháo `LOBBED_MORTAR` và nhảy `Vault` vượt qua được), còn nếu là `Chasm/Pit` sẽ lấp thành `Stone Bridge` đi bộ được!
4. **Grass Fire $\to$ Smoke Cloud Chặn Tầm Nhìn (`LoS Occlusion`)**: Mọi kỹ năng bắn thẳng (`Direct Projectile / Grappling Ray`) kiểm tra đường ngắm Bresenham trực giao; nếu đi qua ô có `Smoke Cloud` hoặc `Steam Mist`, tia ngắm bị chặn tại ô khói—buộc cung thủ/pháp sư địch phải tự di chuyển lại gần vào bẫy của người chơi.

---

### 3.5 Năm Định Luật Sắt Chống Cày Chỉ Số (Anti-Stat-Check Balancing Laws)

> [!IMPORTANT]
> Bất kỳ thiết kế vật phẩm, quái vật hay nâng cấp Guild nào vi phạm 1 trong 5 định luật dưới đây đều bị từ chối ngay từ khâu kiểm duyệt Schema (`02_DATA_SCHEMAS.md` & `07_VIBECODING_GUARDRAILS.md`).

1. **Định luật Kinh tế Số nguyên Nhỏ (`Small-Integer HP & Damage Economy`)**:
   - **Player Max HP**: Khóa cứng trong khoảng **`8 – 12 HP`** từ phút đầu tiên đến giờ chơi thứ 200 (mặc định `10 HP`; giáp hạng nặng tối đa `12 HP`, ấn cổ ngữ liều lĩnh giảm còn `8 HP`).
   - **Enemy Max HP**: Quái thường (`Swarm / Grunt`) **`2 – 4 HP`**; Quái tinh nhuệ (`Elite / Construct`) **`5 – 8 HP`**; Thủ lĩnh tầng (`Mini-Boss`) **`9 – 10 HP`**; Trùm cuối khu vực (`Archive Warden Boss`) **`14 – 18 HP`** chia theo cơ chế phá giáp vị trí.
   - **Direct Attack Damage**: Mọi kỹ năng trực tiếp của cả Player lẫn Enemy chỉ gây **`1 – 4 DMG`**. Người chơi luôn tính nhẩm chính xác 100% chuỗi sát thương bằng mắt thường trong 2 giây mà không cần máy tính bỏ túi.
2. **Định luật Cấm Lạm phát Phần trăm (`Zero Percentage Bloat & Zero Crit/Dodge RNG`)**:
   - Cấm tuyệt đối các chỉ số `+X% Attack`, `+X% Crit Chance`, `+X% Crit Damage`, `+X% Evasion`. Một cú đập tường ở tầng 1 gây `+1 DMG` thì ở tầng 100 cũng gây chính xác `+1 DMG` (hoặc `+2 DMG` nếu dùng búa chuyên dụng đập tường có ghi rõ `+1 Wall Slam Bonus`).
3. **Định luật Bảo toàn Kinh tế Hành động (`Strict Action Economy Cap`)**:
   - Mỗi lượt người chơi luôn có `1 Move + 1 Main Tactical Action` (tối đa kèm `1 Swift Trigger` có hồi chiêu $\ge 3$ lượt từ vật phẩm bậc `Relic`/`Mythic`). Không bao giờ cho phép chuỗi giảm hồi chiêu về `0` gây thắng trong Lượt 1 mà không cần tương tác bàn cờ.
4. **Định luật Bình đẳng Sát thương Môi trường (`100% Friendly Fire Symmetry`)**:
   - Kẻ địch chịu cùng một mức sát thương lửa cháy, sét lan qua nước, trượt băng đập tường và cột đá đè giống hệt người chơi. Dùng chính sát thương của kẻ địch thứ nhất để tiêu diệt kẻ địch thứ hai là kỹ năng thượng thừa của **GNOL Legacy**.
5. **Định luật Độ khó Chiều ngang (`Horizontal Complexity Over Sponge Scaling`)**:
   - Ở các tầng sâu (`T6–T10+`), độ khó tăng thông qua **sự phối hợp vai trò của AI** (ví dụ: `Conduit Wisp` gieo vũng nước dưới chân bạn + `Grappler` kéo bạn vào vũng nước + `Storm Caster` khóa tia sét vào cùng lượt) thay vì nhân máu quái lên `x10`.

---

## 4. Hệ Thống Trang Bị Phân Tầng (`T1–T10+`), Mở Rộng Động Từ Không Gian & Tiến Trình Dài Hạn

### 4.1 Công Thức Cấu Thành Vật Phẩm & Triết Lý Mở Khóa Spatial Verbs

Mỗi trang bị chiến thuật (`Weapon`, `Offhand Relic`, `Tactical Cloak/Boots`, `Utility Charm`) được định nghĩa bởi công thức tổ hợp trong `ItemDefinition` ([02_DATA_SCHEMAS.md](./02_DATA_SCHEMAS.md)):

$$\text{ItemInstance} = \text{BaseItem} \oplus \text{Tier } (T_1 \dots T_{10+}) \oplus \text{Rarity} \oplus \text{TacticalAffixes}[0..3]$$

**Tại sao người chơi khao khát săn đồ `T10 Mythic` khi sát thương cơ bản không phình to lên `+500%`?**  
Bởi vì mỗi bậc **Tier (`T1–T10+`)** và **Rarity** mở khóa **Từ vựng Không gian mới (`New Spatial & Elemental Verbs`)**, độ linh hoạt vector ngắm, khe gắn ngọc cộng hưởng (`Resonance Sockets`) và hiệu ứng thị giác danh giá!

#### Bảng Phân Tầng Trang Bị `T1 – T10+` & Độ Hiếm (`Rarity Matrix`)

| Bậc Tier | Nguồn Rơi Chính | Sát thương Gốc Vũ khí | Bể `TacticalAffix` Mở Khóa (`Verb Complexity Pool`) | Số Khe Cổ Ngữ (`Rune Sockets`) | Tối ưu Hồi Chiêu Kỹ năng Vũ khí |
| :-: | :--- | :-: | :--- | :-: | :-: |
| **`T1 – T2`** | Vùng ven Guild, Rift Tầng `1–5` | `1 – 2 DMG` | **Pool A (Cơ bản)**: `Push(+1)`, gắn `Wet`/`Oiled` tại ô đánh, bước đệm `+1 Move` đầu trận. | `0` | `4 Turns` |
| **`T3 – T4`** | Di tích Rừng/Đầm, Rift Tầng `6–15` | `1 – 2 DMG` | **Pool B (Định hướng)**: Để lại vệt `Sheet Ice` khi lướt, truyền hồ quang sét qua ô ướt (`affix_wet_lightning_arc`), đổi sang đẩy ngang `Knock-Aside`. | `1` | `4 Turns` |
| **`T5 – T6`** | Thành cổ Ngầm, Rift Tầng `16–30` | `2 DMG` *(Max `3` cho Vũ khí Nặng chậm)* | **Pool C (Phản xạ & Đổi vị trí)**: Dội ngược khỏi tường (`affix_wall_rebound`), tự động `Swap` với mục tiêu sau đòn đánh (`affix_swap_on_hit`), ném xuyên khói. | `1` | `3 Turns` |
| **`T7 – T8`** | Thư viện Thất lạc, Rift Tầng `31–50` | `2 DMG` *(Nặng: `3`)* | **Pool D (Kiến tạo Địa hình & Động lượng)**: Truyền động lượng va chạm dây chuyền (`Kinetic Chain`), dựng cột đá tạm thời `1 HP`, bẻ góc tia bắn `90°` qua `Resonance Rune`. | `2` | `3 Turns` |
| **`T9 – T10+`** | Lõi Vết Nứt Cổ Đại, Rift Tầng `51+` & Prestige | `2 DMG` *(Nặng: `3`, khóa trần tuyệt đối!)* | **Pool E (Biến đổi Luật Không gian)**: `Echo-Cast` lặp lại kỹ năng từ vị trí bóng ma/Pedestal Anchor, `Phase-Vault` nhảy xuyên qua cột đá không làm vỡ cột, kích nổ cộng hưởng kép. | `2` (+1 Khe `Mythic Keystone`) | `2 – 3 Turns` *(Sàn cứng `2 Turns`)* |

#### Năm Cấp Độ Hiếm (`5 Rarity Tiers`)
1. **`COMMON` (Trắng Ngà)**: `0 Affix` phụ — chỉ chứa động từ gốc tinh gọn của `BaseItem` (ví dụ *Apprentice Push-Staff*: đánh `1 DMG` + `Push(1)`).
2. **`UNCOMMON` (Lục Bảo)**: `1 TacticalAffix` — thêm một tương tác địa hình rõ nét.
3. **`RARE` (Lam Ngọc)**: `2 TacticalAffixes` được bộ sinh loot kiểm tra tương thích tag (không bao giờ roll 2 affix triệt tiêu nhau như vừa tạo lửa vừa tạo băng trên cùng 1 ô!).
4. **`RELIC` (Vàng Cổ Vật)**: `2 TacticalAffixes` + **`1 Unique Relic Rule`** (quy tắc độc bản gắn liền với truyền thuyết cổ vật, đồng thời **mở khóa mẫu vật 3D trưng bày trên Relic Pedestal** và trang phục Transmog tương ứng!).
5. **`MYTHIC` (Tím Tinh Vân)**: `3 TacticalAffixes` (cho phép rút từ Pool E) + **`1 Mythic Spatial Keystone`** + tự động mở khóa lớp hiệu ứng hào quang `aura_vfx` / chất liệu nhuộm `celestial` trong tủ đồ Wardrobe.

#### Danh Mục Tham Chiếu Các `TacticalAffix` Tiêu Biểu (Khớp `data/items/sample_items.json`)
- `affix_knockback_boost`: Tăng cự ly đẩy/kéo của kỹ năng vũ khí thêm `+1 cell` (`Push(1) -> Push(2)`).
- `affix_wet_lightning_arc`: Khi đánh trúng mục tiêu đang `Wet` hoặc đứng trên `Shallow Water`, phóng tia sét kích hoạt BFS Flood Lightning (`+1 Lightning DMG`).
- `affix_slide_ice_trail`: Khi người chơi thực hiện kỹ năng lướt hoặc `Vault`, các ô đi qua phủ `Sheet Ice` (`ttl = 2 turns`).
- `affix_swap_on_hit`: Sau khi gây sát thương cận chiến, người chơi có thể nhấn `Space` để lập tức `Swap` vị trí với mục tiêu vừa đánh.
- `affix_wall_rebound`: Kẻ địch bị bạn đẩy đập tường (`Wall Slam`) sẽ nảy ngược lại `1 ô` và truyền `Stagger` cho kẻ địch đứng sát cạnh nó.
- `affix_kinetic_chain`: Va chạm Unit-into-Unit từ đòn đẩy của vũ khí này truyền toàn bộ xung lực còn dư $F_{\text{rem}} - 1$ sang đơn vị bị va phải.

---

### 4.2 Nhiệm Vụ Dài Hạn, Relic Archive & Hệ Thống Prestige (Long-Term Progression)

1. **Relic Archive Catalog (`ArchiveEntry` — Hơn 120 Cổ vật Phân theo 6 Nền Văn Minh)**:
   - Mỗi lần thu hồi cổ vật mới về Guild, người chơi hiến tặng bản gốc đầu tiên vào **Grand Relic Archive** để mở khóa: câu chuyện lịch sử thế giới, **bản sao mô hình đặt lên `Relic Pedestal` trong Hideout**, và điểm danh vọng mở rộng phòng riêng.
2. **Monster & Biome Mastery (`3 Bậc Thử thách Kỹ năng / Quái vật`)**:
   - Không bắt giết 10,000 con quái một cách vô hồn; các nhiệm vụ Mastery đòi hỏi **giải đố chiến thuật sáng tạo**, ví dụ:
     - *Ruin Beetle Mastery II*: *"Khiến 15 Ruin Beetles tự húc sập Cracked Ruin Pillar bằng chính đòn LINEAR_CHARGE của chúng"* $\to$ Thưởng màu nhuộm `Beetle Carapace Metallic` + mũ `spr_hat_beetle_crest`.
     - *Conduit Wisp Mastery III*: *"Hạ gục 3 kẻ địch trở lên trong cùng 1 đợt BFS Flood Lightning"* $\to$ Thưởng `aura_vfx` tia điện cổ ngữ + khung danh hiệu `Storm Conductor`.
3. **Guild Hall Upgrades (Mở rộng Chiều ngang & Tiện ích QoL)**:
   - **Cartographer's Astrolabe**: Xem trước dự báo thời tiết/địa hình chủ đạo của các Chunk trên Overworld trước khi xuất phát.
   - **Runesmith Workbench**: Cho phép tách 1 `TacticalAffix` từ vật phẩm cũ để khắc sang vật phẩm cùng họ khác (tiêu tốn `Archive Shards`), giảm thiểu sự phụ thuộc vào may rủi rơi đồ.
   - **Quartermaster's Rack**: Mở khóa giá treo vũ khí khởi đầu, cho phép chọn phong cách động từ không gian yêu thích trước khi bước vào Rift mới.
4. **Prestige / Archive Resonance Modifiers (`Heat Level 1 .. 10`)**:
   - Dành cho cao thủ đã làm chủ cơ chế cơ bản: người chơi tự nguyện bật các biến số chiến thuật trước chuyến đi (ví dụ: *Seismic Instability* — mỗi 3 lượt có 1 cột đá nứt xuất hiện; *Synchronized Wardens* — quái Elite đi theo cặp hỗ trợ nhau; *Fragile Perimeter* — viền ngoài đấu trường là `Chasm/Pit`).
   - Đổi lại, chuyến đi tăng mạnh tỷ lệ xuất hiện cổ vật bậc `Mythic` và mở khóa các bảng màu nhuộm ánh sao **`celestial`** độc quyền.

---

## 5. Đặc Tả Chuyên Sâu Hệ Thống Cosmetic (#1 Priority) & Personal Corner (Hideout)

### 5.1 Kiến Trúc 9-Slot Paper-Doll & Tách Biệt Hoàn Toàn Ngoại Hình (`Wardrobe Transmog`)

Trong **GNOL Legacy**, việc xây dựng phong cách nhân vật độc bản và khoe thành tựu kỹ năng là **trụ cột cảm xúc số 1**. Hệ thống **Wardrobe Transmog** tách rời tuyệt đối **Trang bị Chiến đấu (`Combat Loadout`)** khỏi **Ngoại hình Hiển thị (`Visual Paper-Doll Preset 1..5`)**: bạn có thể cầm cây búa đẩy tường `T8` về mặt cơ chế nhưng hiển thị bên ngoài là cây trượng đèn lồng đom đóm mà bạn mở khóa từ tầng 50 Endless Rift!

#### Bảng Phân Cấp 9 Khe Ngoại Hình Paper-Doll (`9-Slot Paper-Doll Hierarchy`)

| Thứ tự Slot | Mã Slot (`slot_id`) | Kích thước & Pivot (`Sprite3D` / UI) | Độ lệch Z-Depth (`local_z`) | Hỗ trợ Shader Nhuộm 3 Kênh (`R/G/B`) | Mô tả Vai trò Thị giác & Tương tác |
| :-: | :--- | :--- | :-: | :-: | :--- |
| **1** | `body` | `64x64 px`, `offset=(0, 32)` | `0.000 m` | Bảo toàn tông da & viền tối (tùy chỉnh tông da/mắt) | Khung cơ thể gốc đứng trên mặt sàn `Y = 0.0`, đồng bộ 4 hướng (`S/W/E/N`) và 4 trạng thái (`idle`, `walk`, `action`, `hit`). |
| **2** | `hair` | `64x64 px`, `offset=(0, 32)` | `+0.004 m` | Có (`Primary`: màu tóc, `Accent`: trâm/dây buộc) | Kiểu tóc tự động chuyển biến thể gọn (`tucked`) nếu đội mũ trùm kín, hoặc xõa tự nhiên dưới mũ beret. |
| **3** | `hat` | `64x64 px`, `offset=(0, 32)` | `+0.006 m` | Có (`Primary`: thân mũ, `Secondary`: vành, `Accent`: huy hiệu) | Mũ nồi học giả (`spr_hat_beret`), mũ chóp phù thủy, vương miện cổ ngữ, kính bảo hộ giả kim, sừng linh thú. |
| **4** | `armor` | `64x64 px`, `offset=(0, 32)` | `+0.002 m` | Có (Đầy đủ 3 kênh Vải chính / Giáp phụ / Khuy viền vàng) | Áo khoác Guild (`spr_armor_guild`), lễ phục thủ thư, giáp hiệp sĩ di tích, tạp dề thợ rèn cổ ngữ. |
| **5** | `cloak_wings` | `64x64 px`, `offset=(0, 32)` | `-0.006 m` *(Sau lưng khi nhìn S/W/E; `+0.007 m` khi quay lưng N)* | Có (3 kênh Áo choàng / Lớp lót / Hoa văn thêu) | Áo choàng lữ khách (`spr_cloak_traveler`), khăn choàng lông vũ, ba-lô cuộn giấy cổ, cánh tinh thể phát sáng. |
| **6** | `weapon` | `64x64 px`, `offset=(0, 32)` | `+0.008 m` | Có (`Primary`: cán/thân, `Secondary`: lưỡi, `Accent`: lõi ngọc) | Trượng cổ vật (`spr_weapon_relic_staff`), kiếm cổ ngữ, đèn lồng dẫn hồn, sách phép bay lơ lửng. |
| **7** | `aura_vfx` | `64x64 px` + `GPUParticles3D` nhẹ | `+0.010 m` *(hoặc vòng chân `+0.005 m` trên sàn)* | Nhuộm theo `Accent` & `glow_strength` | Vòng cổ ngữ xoay dưới chân, đom đóm thư viện, bụi sao lấp lánh, tia chớp tĩnh điện nhẹ. |
| **8** | `pet` | `32x32 px` (`1m x 1m`), `offset=(0, 16)` | Đi theo ô liền sau lưng (`trail_cell`) | Có (2–3 kênh màu lông/phụ kiện cổ) | Thú cưng phi chiến đấu lẽo đẽo bước theo sau lưng nhân vật trong Hideout & Exploration (Cú mèo học giả, Slime mực sách, Rùa đèn lồng)—không bao giờ cản đường hay nhận sát thương trong combat! |
| **9** | `title_frame` | `32x32` Badge + Nine-Patch UI Frame | Hiển thị trên HUD, Thẻ Hồ sơ, Tượng Hall of Fame & Thẻ khách thăm Hideout | Theo bảng màu danh hiệu | Khung viền huy hiệu danh giá kèm danh hiệu dịch qua `i18n` (ví dụ: *"Grand Archivist"*, *"Daily Seed Tactician"*). |

---

### 5.2 Nguồn Mở Khóa 100% Từ Kỹ Năng & Khám Phá + Hệ Thống Nhuộm Màu 3 Kênh (`Zero Pay-to-Win`)

- **Cam kết Tuyệt đối Không Bán Vật Phẩm (`0% Microtransactions / 0% Pay-to-Win`)**: Mọi trang phục và bảng màu trong game là chứng chỉ danh dự cho một trải nghiệm cụ thể:
  - **Exploration & Biome Secrets**: Tìm thấy phòng bí mật ẩn sau bức tường nứt phải dùng `Cracked Ruin Pillar` phá mở.
  - **Tactical Feats**: Hoàn thành trận đấu Boss mà không mất giọt máu nào (`Flawless Tactician`), hoặc thắng chỉ bằng sát thương va chạm môi trường (`Pacifist Engineer`).
  - **Daily Seeded Run Participation & Mastery**: Chuỗi tham gia tích lũy (`3 / 7 / 30 ngày`, không phạt nếu nghỉ cuối tuần!) và huy chương hạng cao trên bảng xếp hạng ngày.
  - **Archive & Community**: Hoàn thành cánh trưng bày Relic Archive hoặc nhận huy hiệu **Cozy Commendations** từ khách ghé thăm Hideout.

#### Bảng Màu Nhuộm 3 Kênh (`DyePalette`) & 4 Bậc Chất Liệu Shader (`paper_doll_dye.gdshader`)
Mỗi `DyePalette` cung cấp 3 màu `primary_hex` (áp vào pixel R-dominant), `secondary_hex` (G-dominant), `accent_hex` (B-dominant) kết hợp với **1 trong 4 bậc hoàn thiện vật liệu PBR nhẹ trên `gl_compatibility`** (chi tiết kỹ thuật tại [04_SPRITE_SHADER_CONTRACT.md](./04_SPRITE_SHADER_CONTRACT.md)):

| Bậc Vật liệu (`material_finish`) | Thông số Uniform Shader Chuẩn | Cảm nhận Thị giác HD-2D dưới Ánh Đèn 3D | Bảng Màu Khởi Đầu Phase 0 / Ví dụ Mở khóa |
| :--- | :--- | :--- | :--- |
| **`matte`** *(Vải Thô & Da Thuộc)* | `metallic = 0.05`<br>`roughness = 0.85`<br>`glow_strength = 0.0` | Ấm áp, mộc mạc, tán xạ ánh sáng đèn lồng dịu nhẹ như vải dạ lữ khách. | `DYE_GUILD_CLASSIC` (*Guild Classic*) |
| **`metallic`** *(Kim Loại Đánh Bóng)* | `metallic = 0.75`<br>`roughness = 0.28`<br>`glow_strength = 0.05` | Bắt sáng lấp lánh dọc viền giáp vàng/đồng khi nhân vật bước qua vùng sáng của `DirectionalLight3D`. | `DYE_EMBER_GOLD` (*Ember & Gold*) |
| **`glow`** *(Cổ Ngữ Phát Quang)* | `metallic = 0.20`<br>`roughness = 0.45`<br>`glow_strength = 0.45` | Các chi tiết kênh `Accent` tỏa ánh sáng ngọc dịu trong bóng râm hang động và góc phòng tối. | `DYE_CELESTIAL_MINT` (*Celestial Mint*) |
| **`celestial`** *(Tinh Vân Huyền Thoại)* | `metallic = 0.65`<br>`roughness = 0.22`<br>`glow_strength = 0.80` | Bậc danh giá nhất (Rift 50+ / Prestige): vừa phản chiếu ánh kim sâu vừa rực sáng hào quang hoàng hôn/tinh tú trên `WorldEnvironment` Glow. | `DYE_TWILIGHT_ARCHIVE` (*Twilight Archive*) |

---

### 5.3 Personal Corner (Hideout) & Vòng Lặp Giao Lưu Bất Đồng Bộ (`Async Visiting & Commendations`)

Ngay giữa các chuyến thám hiểm, người chơi trở về **Personal Corner Hideout** — không gian riêng tư ấm cúng nằm trong tòa tháp Adventurer's Guild:

1. **Mở Rộng Lưới Không Gian 4 Cấp (`Grid Expansion Tiers`)**:
   - Khởi đầu ở Phase 0/Phase 1 với căn phòng **`12x12` (`Initiate's Nook`)** -> mở rộng bằng `Archive Reputation` lên **`16x16` (`Journeyman's Study`)** -> **`20x20` (`Master Archivist's Wing`)** -> **`24x24` (`Grand Sky-Conservatory`)** có ban công nhìn ra biển mây HD-2D.
2. **Chế Độ Xây Dựng 100% Bàn Phím (`GameState.Mode.HIDEOUT_BUILD`)**:
   - Nhấn `B` trong Hideout để bật lưới xây dựng: di chuyển con trỏ ô bằng `WASD` / `HJKL`, mở ngăn đồ nội thất theo tab (`[ / ]` hoặc `Q / E`), xoay hướng vật thể `90°` bằng `R`, đặt xuống bằng `Enter`/`Space`, thu hồi về kho bằng `Backspace`/`X`.
   - Hỗ trợ phân lớp va chạm thông minh (`Floor Rugs` trải dưới gầm bàn -> `Solid Furniture & Pedestals` -> `Wall Tapestries & Windows` -> `Warm Lanterns` gắn `OmniLight3D` ấm áp).
3. **Hai Công Trình Khoe Thành Tựu Trung Tâm (`Show-Off Centerpieces`)**:
   - **Relic Pedestals (`relic_pedestals` trong `HideoutLayoutSnapshot`)**: Bệ đá/kính trưng bày chính những cổ vật hiếm (`Relic` / `Mythic`) mà người chơi đã tự tay mang về từ Rift sâu. Mỗi cổ vật tỏa ánh sáng màu đặc trưng và mở bảng ghi chú lịch sử + tầng/seed nơi người chơi tìm ra nó khi nhấn `Enter`.
   - **Trophy Mannequins (`mannequins` trong `HideoutLayoutSnapshot`)**: Đặt tối đa `4 – 8` tượng ma-nơ-canh `PaperDollActor` ngay trong phòng, mỗi tượng mặc trọn bộ **9-slot trang phục + bảng màu nhuộm 3 kênh** yêu thích kèm bảng tên bộ sưu tập (ví dụ *"Floor 50 Stormbreaker Set"*).
4. **Xuất Bản, Ghé Thăm Bất Đồng Bộ & Thả Tim Ấm Áp (`Async Social Loop` trên Cloudflare D1)**:
   - Toàn bộ bố cục phòng, danh sách cổ vật trên bệ, trang phục trên ma-nơ-canh và ngoại hình đại diện của chủ nhân (`owner_showcase`) được đóng gói thành JSON `HideoutLayoutSnapshot` siêu gọn nhẹ (**`< 4 KB`**, xem [02_DATA_SCHEMAS.md](./02_DATA_SCHEMAS.md)) và đồng bộ qua `PUT /api/v1/hideout` ([05_ASYNC_BACKEND_CICD.md](./05_ASYNC_BACKEND_CICD.md)).
   - Hệ thống trả về một mã phòng ngắn gọn dễ chia sẻ qua chat văn phòng (ví dụ `GNOL-8F2K`), đồng thời đính kèm liên kết ghé thăm ngay cạnh tên người chơi trên bảng xếp hạng **Daily Seeded Run** và tượng nhân vật tại sảnh **Hall of Fame**.
   - Khách ghé thăm nhập `share_code` (hoặc nhấn `Enter` từ dòng bảng xếp hạng) để tải snapshot về máy, trực tiếp điều khiển nhân vật của mình **đi dạo trong phòng Hideout của bạn bè bằng bàn phím**, ngắm nhìn cách bài trí ánh sáng, đọc lịch sử cổ vật trên Pedestal, thử soi công thức phối đồ trên Mannequin và gửi tặng **1 huy hiệu khen ngợi mỗi ngày (`Cozy Commendation`: *"Warm Hearth"*, *"Master Curator"*, *"Impeccable Drip"*)** — hoàn toàn tích cực, không có nút chê bai hay áp lực cạnh tranh độc hại.

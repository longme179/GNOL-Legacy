# 05 — Hạ Tầng Async Backend 0 VNĐ (Cloudflare Workers + D1) & CI/CD Đa Nền Tảng

> **Phạm vi tài liệu**: Quyết định kiến trúc chọn **Cloudflare Workers + D1 (Serverless SQLite)** thay thế Supabase Free Tier, mô hình xác thực ẩn danh không cần Email tại bàn làm việc, thiết kế lược đồ SQLite & chỉ mục đọc tối ưu, hợp đồng REST API v1 (bao gồm trưng bày **Paper-Doll + Dye** trên Bảng xếp hạng và tượng **Hall of Fame**), cơ chế chống gian lận tất định nhẹ (`turn_log_checksum`), cùng dây chuyền CI/CD GitHub Actions tự động kiểm định và xuất bản Godot 4.3 lên **itch.io (Butler)** + **Cloudflare Pages** với chi phí vận hành **0 VNĐ**.  
> **Liên kết chéo**: [`DRAFT_PLAN.md`](DRAFT_PLAN.md) · [`MAX_MASTER_PLAN.md`](MAX_MASTER_PLAN.md) · [`02_DATA_SCHEMAS.md`](02_DATA_SCHEMAS.md) · [`03_GODOT4_ARCHITECTURE.md`](03_GODOT4_ARCHITECTURE.md) · [`07_VIBECODING_GUARDRAILS.md`](07_VIBECODING_GUARDRAILS.md)

---

## 1. Quyết Định Kiến Trúc (ADR): Tại Sao Chọn Cloudflare Workers + D1 Thay Vì Supabase Free Tier?

**GNOL Legacy** là một tựa game đơn người chơi cốt lõi (Offline-First Singleplayer) kết hợp **cạnh tranh và khoe trang phục bất đồng bộ (Async Competitive & Cozy Social)**:
1. **Daily Seeded Runs & Endless Rift Leaderboards**: Mọi người chơi giải cùng một hạt giống chiến thuật mỗi ngày, so điểm và **khoe bộ trang phục Paper-Doll + màu nhuộm Dye** trên bảng xếp hạng cũng như **3 bức tượng Quán Quân (Hall of Fame NPC Statues)** đặt ngay tại đại sảnh Guild.
2. **Personal Corner Hideout Sharing**: Xuất bản góc căn cứ cá nhân (`< 4 KB` JSON) thành mã ngắn dễ gõ bằng bàn phím (`GNOL-8K4P2M`) để đồng nghiệp/bạn bè ghé thăm và thả biểu cảm tán thưởng (`Commendation`).

Không có đồng bộ vị trí thời gian thực (Zero WebSockets / Zero Tick Server), đồng thời ngân sách vận hành cứng là **0 VNĐ ($0/tháng)** xuyên suốt vòng đời indie.

### 1.1 Bảng Đối Chiếu Hạ Tầng 0 VNĐ Thực Tế

| Tiêu Chí Kỹ Thuật | **Cloudflare Workers + D1 (Lựa Chọn Chính Thức)** | Supabase Free Tier | Firebase Spark (Free) |
| :--- | :--- | :--- | :--- |
| **Ngủ đông khi vắng khách (Idle Auto-Pause)** | **KHÔNG BAO GIỜ NGỦ ĐÔNG**. Serverless V8 Isolate thức dậy `< 5ms` dù game nghỉ lễ 30 ngày không ai gọi API. | **Tự động Pause toàn bộ DB sau 7 ngày ít traffic**, làm hỏng tính năng Leaderboard/Hideout trên itch.io cho tới khi dev vào web bấm Restore thủ công. | Không ngủ đông, nhưng khóa nhiều tính năng Cloud Functions nếu không gắn thẻ tín dụng (Blaze). |
| **Hạn mức Miễn phí mỗi ngày** | **100,000 Worker req/ngày**, **5,000,000 D1 rows read/ngày**, **100,000 D1 rows written/ngày**, 5 GB lưu trữ. | 500 MB Postgres, giới hạn băng thông 5 GB/tháng, giới hạn kết nối pooler nhỏ. | 50,000 Firestore reads/ngày & 20,000 writes/ngày (**thấp hơn D1 tới 100 lần ở chiều đọc!**). |
| **Độ trễ tại Việt Nam & APAC** | Edge PoP trực tiếp tại Hà Nội / TP.HCM / Singapore (`15ms – 35ms` RTT cho API đã cache/edge). | Cụm Postgres đơn vùng (thường Singapore/US), tốn thêm vòng bắt tay TLS + PostgREST. | Cụm đơn vùng, SDK JS nặng không thân thiện với GDScript `HTTPRequest` thuần. |
| **Kiểm soát Bảo mật & Anti-Cheat** | Toàn quyền chạy logic TypeScript tùy biến (kiểm tra `turn_log_checksum`, giới hạn `< 4 KB`, rate-limit trong bộ nhớ Isolate) trước khi chạm DB. | Phụ thuộc PostgreSQL RLS + JWT Auth hoặc Edge Functions có giới hạn invocation riêng. | Security Rules DSL khó biểu diễn toán học kiểm tra checksum lượt đi. |
| **Tương thích Kiểm thử Cục bộ** | Chuẩn **SQLite 3** — chạy kiểm thử tích hợp trực tiếp bằng thư viện chuẩn `sqlite3` (`:memory:`) của Python trong `< 50ms` trên CI! | Cần Docker container PostgreSQL nặng nề nếu muốn test schema chuẩn xác. | Cần Java/Node Emulator Suite nặng. |

### 1.2 Bài Toán Định Lượng Hạn Mức Miễn Phí (Quota Capacity Math)

Với thiết kế chỉ mục bao phủ (covering composite index) và đệm biên `Cache-Control`:
- Mỗi lần gọi `GET /api/v1/daily` được Cloudflare Edge Cache lưu `max-age=300` (5 phút) $\rightarrow$ tối đa chỉ ~288 lượt chạm D1 mỗi ngày trên toàn cầu (`rows_read = 288`).
- Mỗi lần gọi `GET /api/v1/leaderboard?limit=50` được đệm `max-age=60` và quét đúng 50 dòng đầu tiên của chỉ mục `idx_leaderboard_daily_rank` (`rows_read = 50`). Kể cả có 20,000 lượt xem bảng xếp hạng không trúng cache mỗi ngày: $20,000 \times 50 = 1,000,000$ rows read (**chỉ mới dùng 20% hạn mức 5,000,000 reads/ngày**).
- Mỗi người chơi hoàn thành 1 Daily Run + cập nhật Hideout 1 lần + thả 3 lượt Commend tiêu thụ $\approx 6$ dòng ghi (`rows_written`). Hạn mức **100,000 writes/ngày** phục vụ dư dả **12,000 – 15,000 người chơi hoạt động mỗi ngày (DAU)** hoàn toàn miễn phí **0 VNĐ**.

---

## 2. Xác Thực Ẩn Danh Không Ma Sát & Bảo Mật Quyền Sở Hữu Dòng (Zero-Email Office-Desk Auth)

### 2.1 Triết Lý Thiết Kế Cho Bối Cảnh Bàn Làm Việc
Khi người chơi mở **GNOL Legacy** trong khung nhúng HTML5 trên itch.io hoặc bản thực thi gọn nhẹ trên máy tính văn phòng trong 10 phút giải lao:
- **Tuyệt đối không bắt đăng ký Email / Mật khẩu / OAuth Popup** (vốn gây đứt mạch cảm xúc, lộ thông tin cá nhân trên máy công ty, và dễ bị chặn bởi tường lửa hoặc trình chặn popup trong iframe HTML5).
- Nhưng hệ thống **bắt buộc phải chống giả mạo danh tính**: không kẻ nào biết `player_id` hoặc `share_code` của người chơi khác trên bảng xếp hạng có thể ghi đè Hideout hay gửi điểm mạo danh họ!

### 2.2 Giao Thức `device_token_hash` (Tương Đương RLS Tại Tầng Worker)

```mermaid
sequenceDiagram
    autonumber
    participant Client as Godot 4.3 (AsyncClient)
    participant Local as user://saves/identity.json
    participant Worker as Cloudflare Worker (worker_api.ts)
    participant D1 as Cloudflare D1 (SQLite)

    Note over Client,Local: Lần khởi chạy đầu tiên (0 thao tác chuột/email)
    Client->>Local: Kiểm tra identity.json (chưa tồn tại)
    Client->>Client: Sinh player_id ("plr_...") + 256-bit CSPRNG device_token
    Client->>Worker: POST /api/v1/players/register (X-Device-Token + display_name + showcase)
    Worker->>Worker: token_hash = SHA-256(X-Device-Token)<br/>Sinh recovery_code ("REC-...") & recovery_hash = SHA-256(recovery_code)
    Worker->>D1: INSERT INTO players (player_id, device_token_hash, recovery_code_hash, ...)
    Worker-->>Client: 201 Created { player_id, recovery_code }
    Client->>Local: Lưu nguyên tử player_id, device_token, recovery_code

    Note over Client,D1: Mọi yêu cầu ghi về sau (Submit Run / Publish Hideout / Commend)
    Client->>Worker: POST /api/v1/runs/submit (Header: X-Device-Token, Body: player_id + run)
    Worker->>D1: SELECT device_token_hash, is_banned FROM players WHERE player_id = ?1
    Worker->>Worker: timingSafeEqualHex(SHA-256(X-Device-Token), row.device_token_hash)
    alt Khớp mã băm & không bị khóa
        Worker->>D1: Kiểm tra Anti-Cheat & INSERT INTO leaderboard_runs
        Worker-->>Client: 201 Created { run_id, verification_status }
    else Sai hoặc thiếu X-Device-Token
        Worker-->>Client: 403 Forbidden { error: "DEVICE_TOKEN_MISMATCH" }
    end
```

**Các bảo đảm an toàn cốt lõi**:
1. **Không lưu khóa bí mật dạng rõ trên máy chủ**: Bảng `players` chỉ lưu chuỗi băm một chiều 64 ký tự hex `device_token_hash = SHA-256(device_token)` và `recovery_code_hash = SHA-256(recovery_code)`. Kể cả khi bản sao lưu cơ sở dữ liệu bị lộ, kẻ tấn công không thể suy ngược ra `X-Device-Token`.
2. **So sánh hằng thời gian (`timingSafeEqualHex`)**: Ngăn chặn tấn công đo thời gian phản hồi (timing side-channel) tại biên Worker.
3. **Mã Khôi Phục Chuyển Máy Không Cần Email (`REC-XXXXXXXXXXXXXXXX`)**: Trên trình duyệt HTML5 (itch.io), dữ liệu `user://` nằm trong `IndexedDB` có thể bị xóa nếu người chơi dọn bộ nhớ trình duyệt hoặc chuyển từ máy văn phòng về máy nhà. Trong menu `Pause / Guild Profile` (điều hướng 100% bằng bàn phím), người chơi có thể xem mã `player_id` + `recovery_code` và nhập lại trên máy mới thông qua trường `claim_recovery_code` của `POST /api/v1/players/register`. Worker xác thực `SHA-256(claim_recovery_code) == recovery_code_hash`, xoay vòng (rotate) `device_token` mới và vô hiệu hóa token cũ ngay lập tức.

---

## 3. Lược Đồ Cơ Sở Dữ Liệu Cloudflare D1 (SQLite) & Chiến Lược Chỉ Mục

Mã nguồn chuẩn đặt tại [`backend/cloudflare/schema.sql`](../backend/cloudflare/schema.sql) và được kiểm định tự động trong bộ nhớ `:memory:` bởi [`tools/verify_phase0.py`](../tools/verify_phase0.py) mỗi lần commit.

### 3.1 Cấu Trúc 5 Bảng Cốt Lõi

1. **`players`**:
   - Hồ sơ ẩn danh của mạo hiểm giả (`player_id`, `display_name`, `title_id`), cặp mã băm bảo mật (`device_token_hash`, `recovery_code_hash`), cờ `is_banned`, và cột `showcase_json` (`CHECK (length(showcase_json) <= 4096)`) chứa cấu hình **Paper-Doll 9 khe trang phục + bảng màu `DyePalette`** hiện hành.
2. **`daily_seeds`**:
   - Khóa chính `seed_date` (`YYYY-MM-DD` theo giờ UTC) ánh xạ tới `seed_string` duy nhất (ví dụ: `GNOL-DAILY-2026-12-11-A7F39C12E0`), `ruleset_version`, mảng biến số môi trường `modifier_tags_json` (như `["CONDUCTIVE_RAIN", "CRACKED_PILLARS"]`), cùng cặp cận vật lý `min_possible_turns` và `max_turn_budget` phục vụ bộ lọc chống gian lận.
   - Được khởi tạo lười (lazy deterministic upsert) ngay trong `GET /api/v1/daily` bằng `SHA-256(DAILY_SEED_SECRET + ":" + seed_date)` — nghĩa là **không cần cấu hình Cron Trigger tốn kém**, đồng thời không ai có thể đoán trước hạt giống của ngày mai!
3. **`leaderboard_runs`**:
   - Lưu kết quả các lượt chơi xếp hạng thuộc 3 hạng mục: `'DAILY_SEED'`, `'ENDLESS_RIFT'`, `'RELIC_MASTERY'`.
   - **Mẹo Ràng Buộc SQLite `UNIQUE (player_id, category, seed_date)`**: Trong chuẩn SQLite, các giá trị `NULL` được coi là khác biệt nhau trong ràng buộc `UNIQUE`. Nhờ kết hợp `CHECK (category != 'DAILY_SEED' OR seed_date IS NOT NULL)`:
     - Với `'DAILY_SEED'` (`seed_date = '2026-12-11'`), mỗi người chơi **chỉ được nộp đúng 1 lượt chơi duy nhất mỗi ngày** (đúng tinh thần công bằng của *Spelunky* / *Slay the Spire* Daily Climb — chống việc chơi thử nhiều lần rồi mới nộp điểm cao nhất).
     - Với `'ENDLESS_RIFT'` (`seed_date IS NULL`), người chơi được phép nộp nhiều kỷ lục leo tầng theo thời gian mà không bị chặn bởi ràng buộc `UNIQUE`!
   - **Cột `showcase_json` đóng băng theo lượt chơi**: Lưu chính xác bộ cánh Paper-Doll và màu nhuộm người chơi mặc lúc lập kỷ lục, đảm bảo bức tượng **Hall of Fame Top-3** tại Guild luôn giữ đúng diện mạo lịch sử của nhà vô địch ngày hôm đó.
4. **`hideout_snapshots`**:
   - Mỗi người chơi sở hữu tối đa 1 bản chụp căn cứ đang xuất bản (`player_id TEXT NOT NULL UNIQUE`), định danh công khai qua `share_code` ngắn gọn dễ nhập từ bàn phím (`GNOL-XXXXXX`, sử dụng bảng chữ cái Base32 loại bỏ ký tự dễ nhầm `0/O/1/I`).
   - Giới hạn cứng `CHECK (length(layout_json) <= 4096)` và `CHECK (length(owner_showcase_json) <= 4096)` đảm bảo 100,000 căn cứ đã xuất bản cũng chỉ chiếm chưa đầy `~600 MB` (nhỏ hơn nhiều so với trần 5 GB miễn phí của D1).
5. **`hideout_commendations`**:
   - Khóa chính tổ hợp `PRIMARY KEY (share_code, voter_player_id)` đảm bảo mỗi khách ghé thăm chỉ có thể tặng tối đa 1 huy hiệu cảm xúc ấm áp (`'COZY_TEA'`, `'MASTER_TACTICIAN'`, `'FASHION_ICON'`, `'RELIC_CURATOR'`) cho mỗi căn cứ, ngăn spam tăng điểm ảo.

### 3.2 Chiến Lược Chỉ Mục Tổ Hợp Tối Ưu Hóa Hạn Mức Đọc (`rows_read`)

Trong Cloudflare D1, hạn mức miễn phí tính theo **tổng số dòng mà SQLite phải chạm tới khi thực thi truy vấn (`rows_read`)**, không phải số dòng trả về cho client! Nếu thiếu chỉ mục thứ tự sắp xếp, một câu lệnh `ORDER BY score DESC LIMIT 50` trên bảng 20,000 dòng sẽ buộc SQLite quét toàn bộ 20,000 dòng (`rows_read = 20,000`) để dựng cây B-Tree tạm.

Do đó, `schema.sql` định nghĩa các **Composite Sort Indexes** khớp chính xác mệnh đề `WHERE` + `ORDER BY`:

```sql
-- Phục vụ tức thì truy vấn Daily Seed Leaderboard & Top-3 Hall of Fame Statues
-- EXPLAIN QUERY PLAN: SEARCH leaderboard_runs USING INDEX idx_leaderboard_daily_rank
-- Số dòng đọc thực tế (rows_read) chỉ đúng bằng LIMIT (ví dụ: 50 dòng)!
CREATE INDEX IF NOT EXISTS idx_leaderboard_daily_rank
    ON leaderboard_runs (
        category,
        seed_date,
        verification_status,
        score DESC,
        total_turns ASC,
        submitted_at ASC
    );

-- Phục vụ tức thì bảng xếp hạng leo tầng vô tận Endless Archive Rift
CREATE INDEX IF NOT EXISTS idx_leaderboard_endless_rank
    ON leaderboard_runs (
        category,
        verification_status,
        floors_cleared DESC,
        score DESC,
        total_turns ASC
    );

-- Phục vụ danh sách "Góc Căn Cứ Ấm Áp Nổi Bật" theo lượt tán thưởng
CREATE INDEX IF NOT EXISTS idx_hideout_popular
    ON hideout_snapshots (commendations_count DESC, updated_at DESC);
```

---

## 4. Hợp Đồng REST API v1, Khoe Paper-Doll & Chống Gian Lận Tất Định

Triển khai đầy đủ không phụ thuộc thư viện ngoài (zero npm runtime dependencies) tại [`backend/cloudflare/worker_api.ts`](../backend/cloudflare/worker_api.ts), kết nối trực tiếp với singleton `AsyncClient` (`res://scripts/autoload/async_client.gd`) phía Godot 4.3.

### 4.1 Bảng Tổng Hợp Endpoints & Rate-Limit

| Method & Path | Xác Thực | Rate-Limit (Mỗi IP) | Cache Biên | Mục Đích Nghiệp Vụ |
| :--- | :--- | :--- | :--- | :--- |
| `GET /api/v1/daily` | Public | `60 req / phút` | `public, max-age=300` | Lấy hạt giống `seed_string` (`seed`), luật hiệu ứng ngày hôm nay & trần số lượt. |
| `POST /api/v1/players/register` | Public / Bearer Token / Recovery | `10 req / phút` | Không cache | Đăng ký ẩn danh lần đầu, đồng bộ trang phục `showcase` hoặc khôi phục qua `claim_recovery_code`. |
| `POST /api/v1/runs/submit` | `Authorization: Bearer` (hoặc `X-Device-Token`) | `12 req / phút` | Không cache | Nộp kết quả Daily Run / Endless Rift kèm `turn_log_checksum` & bộ cánh Paper-Doll. |
| `GET /api/v1/leaderboard` | Public | `60 req / phút` | `public, max-age=60` | Tải Top 50 bảng xếp hạng + cờ `hall_of_fame_statue_slot` (`1..3`) để dựng tượng NPC tại Guild. |
| `PUT /api/v1/hideout` | `Authorization: Bearer` (hoặc `X-Device-Token`) | `10 req / phút` | Không cache | Xuất bản / cập nhật góc căn cứ cá nhân (`< 4 KB`) và nhận mã `GNOL-XXXXXX`. |
| `GET /api/v1/hideout/:share_code` | Public | `60 req / phút` | `public, max-age=60` | Tải bố cục nội thất, cổ vật và avatar chủ nhà để ghé thăm bất đồng bộ. |
| `POST /api/v1/hideout/:share_code/commend` | `Authorization: Bearer` (hoặc `X-Device-Token`) | `20 req / phút` | Không cache | Gửi huy hiệu khen ngợi căn cứ của người chơi khác (chặn tự khen chính mình). |

> **Chiến lược Rate-Limiting Không Tốn Quota Ghi D1**: Thay vì ghi bộ đếm IP vào bảng D1 mỗi lần có request (sẽ làm cạn sạch 100,000 writes/ngày nếu bị bot quét), `worker_api.ts` duy trì bảng băm cửa sổ trượt `RATE_BUCKETS` ngay trong bộ nhớ RAM của V8 Isolate (kèm cơ chế tự thu gom rác khi vượt 4,096 khóa) kết hợp `Cache-Control` ở tầng CDN của Cloudflare. Mọi request bị chặn `429 RATE_LIMITED` tiêu tốn **0 dòng đọc và 0 dòng ghi D1**.

### 4.2 Đặc Tả Chi Tiết JSON Request / Response Payloads

#### A. Lấy Hạt Giống Ngày — `GET /api/v1/daily`
**Response (`200 OK`)**:
```json
{
  "ok": true,
  "seed_date": "2026-12-11",
  "seed_string": "GNOL-DAILY-2026-12-11-A7F39C12E0",
  "ruleset_version": "v1.0.0",
  "modifier_tags": ["CONDUCTIVE_RAIN", "CRACKED_PILLARS"],
  "target_floors": 5,
  "min_possible_turns": 18,
  "max_turn_budget": 600
}
```

#### B. Đăng Ký / Đồng Bộ Hồ Sơ Ẩn Danh — `POST /api/v1/players/register`
**Request**:
```json
{
  "player_id": "plr_9f82c1e4a07b3d12e56091ab",
  "display_name": "ArchivistLyra",
  "title_id": "TITLE_STORM_DISPLACER",
  "showcase": {
    "schema_version": 1,
    "cosmetics": {
      "body": "spr_body_base",
      "hair": "spr_hair_archivist",
      "hat": "spr_hat_beret",
      "armor": "spr_armor_guild",
      "cloak_wings": "spr_cloak_traveler",
      "weapon": "spr_weapon_relic_staff",
      "aura_vfx": "cos_aura_amber_motes",
      "pet": "cos_pet_book_owl",
      "title_frame": "cos_frame_bronze_compass"
    },
    "dye_palette": {
      "palette_id": "DYE_EMBER_GOLD",
      "primary_hex": "#8B2635",
      "secondary_hex": "#E0A96D",
      "accent_hex": "#FFF3B0",
      "material_finish": "metallic",
      "metallic": 0.45,
      "roughness": 0.35,
      "glow_strength": 0.15
    }
  }
}
```
**Response lần đầu (`201 Created`)**:
```json
{
  "ok": true,
  "created": true,
  "player_id": "plr_9f82c1e4a07b3d12e56091ab",
  "display_name": "ArchivistLyra",
  "device_token": "4e1c9d0a7f6b...64_hex_chars_secret",
  "recovery_code": "REC-7A3F91C2B04D8E15"
}
```

#### C. Nộp Kết Quả Lượt Chơi — `POST /api/v1/runs/submit`
Headers bắt buộc: `X-Player-Id: plr_...`, `X-Device-Token: <64_hex_secret>`  
**Request**:
```json
{
  "player_id": "plr_9f82c1e4a07b3d12e56091ab",
  "category": "DAILY_SEED",
  "seed_date": "2026-12-11",
  "seed_string": "GNOL-DAILY-2026-12-11-A7F39C12E0",
  "ruleset_version": "v1.0.0",
  "score": 11420,
  "floors_cleared": 5,
  "total_turns": 58,
  "damage_taken": 1,
  "environmental_kills": 9,
  "outcome": "VICTORY",
  "turn_log_checksum": "3b7e91f0c4a285d19e67b043c12f8a9d5e047b21c839f612a40d7e8c91b23a4f",
  "turn_digest": [
    { "floor": 1, "turns": 10, "score": 2100, "hash8": "9a1c04f2" },
    { "floor": 2, "turns": 21, "score": 4450, "hash8": "3d8b71e0" },
    { "floor": 3, "turns": 33, "score": 6800, "hash8": "7f20a9c4" },
    { "floor": 4, "turns": 45, "score": 9010, "hash8": "c514e8b1" },
    { "floor": 5, "turns": 58, "score": 11420, "hash8": "3b7e91f0" }
  ],
  "showcase": {
    "schema_version": 1,
    "cosmetics": {
      "body": "spr_body_base",
      "hair": "spr_hair_archivist",
      "hat": "spr_hat_beret",
      "armor": "spr_armor_guild",
      "cloak_wings": "spr_cloak_traveler",
      "weapon": "spr_weapon_relic_staff"
    },
    "dye_palette": {
      "palette_id": "DYE_EMBER_GOLD",
      "primary_hex": "#8B2635",
      "secondary_hex": "#E0A96D",
      "accent_hex": "#FFF3B0",
      "material_finish": "metallic"
    }
  }
}
```
**Response (`201 Created`)**:
```json
{
  "ok": true,
  "run_id": "run_6c2d8f9104ab3e71c509a2d4",
  "verification_status": "VERIFIED",
  "seed_date": "2026-12-11"
}
```

#### D. Tải Bảng Xếp Hạng & Tượng Hall of Fame — `GET /api/v1/leaderboard?category=DAILY_SEED&seed_date=2026-12-11&limit=50`
**Response (`200 OK`)**:
```json
{
  "ok": true,
  "category": "DAILY_SEED",
  "seed_date": "2026-12-11",
  "entries": [
    {
      "rank": 1,
      "hall_of_fame_statue_slot": 1,
      "run_id": "run_6c2d8f9104ab3e71c509a2d4",
      "player_id": "plr_9f82c1e4a07b3d12e56091ab",
      "display_name": "ArchivistLyra",
      "title_id": "TITLE_STORM_DISPLACER",
      "score": 11420,
      "floors_cleared": 5,
      "total_turns": 58,
      "environmental_kills": 9,
      "outcome": "VICTORY",
      "showcase": {
        "schema_version": 1,
        "cosmetics": {
          "body": "spr_body_base",
          "hair": "spr_hair_archivist",
          "hat": "spr_hat_beret",
          "armor": "spr_armor_guild",
          "cloak_wings": "spr_cloak_traveler",
          "weapon": "spr_weapon_relic_staff"
        },
        "dye_palette": {
          "palette_id": "DYE_EMBER_GOLD",
          "primary_hex": "#8B2635",
          "secondary_hex": "#E0A96D",
          "accent_hex": "#FFF3B0",
          "material_finish": "metallic"
        }
      },
      "submitted_at": "2026-12-11T14:20:05Z"
    }
  ]
}
```
> **Tích hợp Trưng Bày Khoe Đồ (Cosmetic Show-Off Integration)**:
> - Khi người chơi di chuyển phím `Up/Down` (`W/S` hoặc `K/J`) duyệt từng dòng trên UI Bảng xếp hạng, một khung `SubViewport` HD-2D bên phải dựng trực tiếp prefab `PaperDollActor` áp dụng gói `entry.showcase` (đầy đủ 6–9 lớp trang phục và shader `paper_doll_dye.gdshader`) xoay nhẹ dưới ánh đèn ấm áp.
> - Tại Đại Sảnh Relic Archive của mọi người chơi, 3 bệ đá trung tâm đọc các bản ghi có `hall_of_fame_statue_slot` từ `1..3` của ngày hôm trước để dựng **3 bức tượng NPC Quán Quân** khoác đúng trang phục + hào quang màu nhuộm của 3 chiến thuật gia xuất sắc nhất!

#### E. Xuất Bản, Thăm & Tán Thưởng Căn Cứ — `PUT /api/v1/hideout`, `GET /api/v1/hideout/:share_code`, `POST /api/v1/hideout/:share_code/commend`
**`PUT /api/v1/hideout` Request**:
```json
{
  "player_id": "plr_9f82c1e4a07b3d12e56091ab",
  "hideout_name": "Lantern & Moss Study",
  "theme_id": "COZY_GUILD_OAK",
  "grid_width": 12,
  "grid_height": 12,
  "layout": {
    "schema_version": 1,
    "floor_tiles": "oak_parquet_rle:144",
    "placed_furniture": [
      { "id": "FURN_COZY_HEARTH", "x": 6, "z": 1, "rot": 0 },
      { "id": "FURN_RELIC_PEDESTAL", "x": 4, "z": 4, "rot": 1, "relic_id": "ITEM_SUNDIAL_CORE" },
      {
        "id": "FURN_TROPHY_MANNEQUIN",
        "x": 8,
        "z": 4,
        "rot": 3,
        "cosmetics": { "armor": "spr_armor_guild", "cloak_wings": "spr_cloak_traveler" },
        "dye_palette_id": "DYE_CELESTIAL_MINT"
      }
    ]
  },
  "owner_showcase": {
    "schema_version": 1,
    "cosmetics": { "body": "spr_body_base", "hat": "spr_hat_beret", "armor": "spr_armor_guild" },
    "dye_palette": { "palette_id": "DYE_TWILIGHT_ARCHIVE" }
  }
}
```
**`PUT /api/v1/hideout` Response (`200 OK`)**:
```json
{
  "ok": true,
  "share_code": "GNOL-8K4P2M",
  "player_id": "plr_9f82c1e4a07b3d12e56091ab"
}
```
**`POST /api/v1/hideout/GNOL-8K4P2M/commend` Request & Response**:
```json
// Request (kèm Header X-Device-Token của khách ghé thăm)
{ "voter_player_id": "plr_1a2b3c4d5e6f708192a3b4c5", "emote_tag": "FASHION_ICON" }

// Response (200 OK)
{ "ok": true, "share_code": "GNOL-8K4P2M", "newly_commended": true, "commendations_count": 42 }
```

### 4.3 Cơ Chế Chống Gian Lận Tất Định Nhẹ (Lightweight Deterministic Anti-Cheat)

Vì mã nguồn HTML5/GDScript chạy phía máy khách không bao giờ được tin tưởng tuyệt đối, nhưng chúng ta lại không muốn tốn tiền thuê máy chủ mô phỏng lại 100% mọi lượt chơi, **GNOL Legacy** áp dụng phễu phòng thủ 4 lớp chi phí bằng 0 tại `verifyDeterministicRunEnvelope()` trong `worker_api.ts`:

1. **Giới Hạn Kích Thước Gói Tin Cứng (`< 4 KB` / Blob)**:
   - Mọi trường JSON (`showcase`, `layout`, `owner_showcase`) bị kiểm tra `TextEncoder().encode(str).byteLength <= 4096` (và `turn_digest <= 2048`, tổng body HTTP `<= 8192` bytes). Chặn đứng hoàn toàn tấn công bơm phình dung lượng D1 (Storage Exhaustion DoS).
2. **Khóa Hạt Giống Phía Server & Luật Một Lần Thử (`Single-Attempt Lock`)**:
   - `seed_string` của ngày hôm nay được sinh từ bí mật `DAILY_SEED_SECRET` trên Worker; client nộp sai `seed_string` của `seed_date` bị từ chối `400 DAILY_SEED_MISMATCH`.
   - Ràng buộc `UNIQUE (player_id, category, seed_date)` trả về `409 DAILY_RUN_ALREADY_SUBMITTED` nếu client cố tình sửa file save cục bộ để nộp lại lần thứ hai trong ngày.
3. **Kiểm Tra Bao Hình Vật Lý Lượt Đi & Trần Điểm Lý Thuyết (Physical & Mathematical Envelope)**:
   - Kiểm tra `min_possible_turns <= total_turns <= max_turn_budget` từ bảng `daily_seeds`.
   - Trên mặt lưới chiến thuật `12x12`, mỗi tầng đòi hỏi tối thiểu 3 lượt di chuyển/tương tác vật lý (`total_turns >= floors_cleared * 3`), và trạng thái `'VICTORY'` bắt buộc `floors_cleared >= target_floors`.
   - Kiểm tra công thức trần điểm tối đa:
     $$\text{Score}_{\max} = \text{floors\_cleared} \times 2500 + \text{environmental\_kills} \times 450 + 5000$$
     Mọi gói tin chỉnh sửa bộ nhớ kiểu CheatEngine bơm `score = 9999999` hoặc `total_turns = 1` đều bị loại ngay lập tức với `422 ANTICHEAT_REJECTED`.
4. **Chuỗi Băm Lượt Đi Liên Kết (`Chained turn_log_checksum` + `turn_digest`)**:
   - Trong suốt quá trình chơi Daily Seed, `TurnManager` và `DeterministicRNG` cập nhật chuỗi băm SHA-256 nối tiếp sau mỗi bước giải quyết lượt tất định:
     $$H_0 = \text{SHA256}(\text{seed\_string} \parallel \text{player\_id} \parallel \text{ruleset\_version})$$
     $$H_t = \text{SHA256}(H_{t-1} \parallel t \parallel \text{action\_id} \parallel \text{dir\_x,dir\_z} \parallel \text{rng\_combat\_state\_u32})$$
   - Cuối trận, client gửi `turn_log_checksum = H_N` (64 ký tự hex) cùng mảng `turn_digest` ghi dấu mốc điểm/lượt/hash8 ở cuối mỗi tầng (`< 2 KB`).
   - Những bài nộp nằm trong vùng hợp lệ nhưng đạt thông số cực đoan hiếm gặp (`damage_taken == 0` và `total_turns < floors_cleared * 4`) không bị khóa oan mà được gắn nhãn `verification_status = 'FLAGGED'` để ẩn tạm khỏi Top-3 tượng Hall of Fame cho tới khi đối chiếu replay tất định.

### 4.4 Vận Hành Offline-First Tại Mạng Văn Phòng Bị Hạn Chế
`AsyncClient` (`res://scripts/autoload/async_client.gd`) luôn đặt `timeout = 5.0s` và **không bao giờ chặn luồng gameplay chính**:
- Nếu mạng công ty chặn kết nối ra ngoài hoặc người chơi mất Wi-Fi, chế độ Cốt truyện / Overworld / Hideout Build vẫn hoạt động 100%, và chế độ Daily Run tự động rơi về hạt giống tất định ngoại tuyến `GNOL-OFFLINE-YYYY-MM-DD` (gắn nhãn `Offline Practice`).
- Bản chụp Hideout mới chỉnh sửa được xếp hàng trong `user://saves/async_outbox.json` để tự động đồng bộ ngầm lần tiếp theo có mạng.

---

## 5. Dây Chuyền CI/CD 0 VNĐ: GitHub Actions $\rightarrow$ itch.io (Butler) & Cloudflare Pages

Định nghĩa hoàn chỉnh tại [`.github/workflows/export_and_deploy.yml`](../.github/workflows/export_and_deploy.yml).

```mermaid
flowchart LR
    A["git push / PR / tag v*"] --> B["Job 1: verify<br/>(ubuntu-latest, Python 3.11)"]
    B --> B1["generate_placeholders.py<br/>+ verify_phase0.py (6 Checks)"]
    B1 -->|"Tag v* hoặc workflow_dispatch"| C["Job 2: export-and-publish<br/>(barichello/godot-ci:4.3)"]
    C --> D1["Web HTML5 Single-Threaded<br/>(gl_compatibility, No SAB)"]
    C --> D2["Linux x86_64<br/>(gnol-legacy.x86_64)"]
    C --> D3["Windows x86_64<br/>(gnol-legacy.exe)"]
    D1 & D2 & D3 --> E["GitHub Actions Artifacts"]
    D1 & D2 & D3 -->|"butler push"| F["itch.io Channels<br/>(:html5, :linux-x64, :windows-x64)"]
    D1 -->|"wrangler pages deploy"| G["Cloudflare Pages<br/>(Optional Fast Web Mirror)"]
```

### 5.1 Tại Sao Bắt Buộc Xuất Bản HTML5 Single-Threaded (`gl_compatibility`)?
Trong Godot 4.3+, chế độ Web mặc định không luồng (`threads/enabled=false` kết hợp renderer `gl_compatibility` / WebGL 2) mang lại 3 lợi thế sống còn cho game bàn làm việc:
1. **Không phụ thuộc `SharedArrayBuffer` (COOP/COEP-Free)**: Bản xuất đa luồng của Godot 4 yêu cầu máy chủ web gắn cứng cặp header `Cross-Origin-Opener-Policy: same-origin` và `Cross-Origin-Embedder-Policy: require-corp`. Trên **itch.io**, bật cờ SharedArrayBuffer làm hỏng chế độ nhúng iframe trên Safari/macOS/iOS, chặn tương tác một số trình duyệt doanh nghiệp khóa chặt chính sách cross-origin, và bắt buộc người chơi phải mở tab riêng. Bản **Single-Threaded** nhúng chạy mượt ngay lập tức trên 100% trình duyệt hiện đại!
2. **Loại bỏ lỗi rè âm thanh (Web Audio Buffer Crackle)** vốn nổi tiếng trên bản Godot 4 Web đa luồng.
3. **Tương thích hoàn hảo với lối chơi Turn-Based**: Toàn bộ tính toán chiến thuật một lượt đi của **GNOL Legacy** tốn `< 0.5ms` CPU trên một luồng duy nhất — hoàn toàn không cần đa luồng WebWorker.

### 5.2 Danh Mục GitHub Secrets & Quy Trình Triển Khai Thực Tế

Để kích hoạt xuất bản tự động khi đẩy thẻ phiên bản (`git tag v0.1.0 && git push origin v0.1.0`), cấu hình các khóa bí mật sau trong **GitHub Repository $\rightarrow$ Settings $\rightarrow$ Secrets and variables $\rightarrow$ Actions**:

| Tên Secret / Variable | Bắt Buộc? | Giá Trị Mẫu & Công Dụng |
| :--- | :---: | :--- |
| `BUTLER_API_KEY` | Tùy chọn* | Khóa API sinh từ trang `itch.io -> User Settings -> API keys` để công cụ `butler` đẩy bản dựng tự động. |
| `ITCH_TARGET` | Tùy chọn* | Định danh dự án itch.io dạng `username/gnol-legacy` (tự động chia 3 kênh `:html5`, `:linux-x64`, `:windows-x64`). |
| `CLOUDFLARE_API_TOKEN` | Tùy chọn* | Token quyền `Cloudflare Pages: Edit` để đẩy bản gương Web tốc độ cao lên mạng biên Cloudflare. |
| `CLOUDFLARE_ACCOUNT_ID` | Tùy chọn* | Mã tài khoản Cloudflare 32 ký tự hex. |
| `vars.CF_PAGES_PROJECT` | Biến tùy chọn | Tên dự án Cloudflare Pages (mặc định tự dùng `gnol-legacy` nếu bỏ trống). |

*\*Lưu ý thiết kế an toàn: Trong `.github/workflows/export_and_deploy.yml`, các bước `butler push` và `cloudflare/wrangler-action@v3` đều có điều kiện bảo vệ `if: env.BUTLER_API_KEY != ''` / `if: env.CLOUDFLARE_API_TOKEN != ''`. Nhờ vậy, ngay cả khi kho mã mới khởi tạo chưa điền Secret, pipeline kiểm định `verify` và xuất gói `Upload Build Artifacts` trên GitHub Actions vẫn chạy xanh 100% không bao giờ báo lỗi đỏ!*

### 5.3 Lệnh Khởi Tạo Cloudflare Worker + D1 Lần Đầu (5 Phút, 0 VNĐ)

```bash
cd backend/cloudflare
cp wrangler.toml.example wrangler.toml

# 1. Tạo cơ sở dữ liệu D1 miễn phí và điền database_id vào wrangler.toml
npx wrangler d1 create gnol-legacy-prod

# 2. Áp dụng schema.sql lên môi trường giả lập cục bộ & môi trường Production
npx wrangler d1 execute gnol-legacy-prod --local --file=./schema.sql
npx wrangler d1 execute gnol-legacy-prod --remote --file=./schema.sql

# 3. Cài khóa bí mật sinh hạt giống hàng ngày và triển khai Worker lên Edge
npx wrangler secret put DAILY_SEED_SECRET
npx wrangler deploy
```

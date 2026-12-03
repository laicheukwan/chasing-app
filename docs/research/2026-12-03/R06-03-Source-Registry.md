# R06-03｜多藝人 Source Registry（CHASING-RES-006）

- 任務 ID：CHASING-RES-006-R06-03
- 研究日期：2026-12-03
- 基準研究 HEAD：`06b9eeb28b30a7ac70645e1b8aaa15106534f841`
- 研究分支：`research/data-sources`
- 狀態：RESEARCHED / PENDING REVIEW（未標記 APPROVED）
- 性質：僅為架構設計與配置原型，**不修改正式採集器 `scripts/fetch-events.mjs`、正式 `data/events.json`、正式 `data/state.json` 或 GitHub Actions**。
- 配置原型：`prototype/source-registry.json`（`registry_version: res-006-prototype-1`）

## 0. 現況（已驗證事實，00515f78，見 R06-02 審計）

現行採集器是「IVE 專用單藝人腳本」：7 個來源函式各自寫死 IVE 的帳號、頻道、社群 ID 與網址（X `@IVEstarship`、IG `ivestarship`、YouTube `@IVEstarship`／頻道 ID `UC-Fnix71vRP64WXeo0ikd0Q`、Berriz `communityId=7`、Starship GraphQL、IVE 官網）；`main()` 輸出 `stars: ['IVE']` 寫死；`makeAutoEvent` 寫死 `category: 'Kpop'` 與 `vote_url`（mubeat.tv）；`state.json` 只有 3 個鍵（`xUserId`／`xSinceId`／`igLastCheck`，快照當下全為 null），無藝人／來源命名空間；workflow 的 env 只接 4 個變數，`X_USERNAME` 等在 Actions 下永遠取預設值。新增一位藝人目前只能複製函式或改寫常量，無法以設定檔擴充。

## 1. 四層架構

```
Artist Registry（藝人身份，RES-005 方案 B）
    │ artist_id（slug，永久不變）／uuid／MBID／QID 外部映射
    ▼
Source Registry（藝人與官方來源映射，本文件）
    │ source_id／source_type／platform／adapter／official_url／
    │ platform_entity_id／artist_ids／license_status／cost／
    │ update_frequency／rate_limit／availability
    ▼
Platform Adapter（每種平台一份共用採集器）
    │ 參數全部來自 Registry，不再把帳號、communityId、頻道 ID 寫進程式碼
    ▼
Collection Engine（排程、節流、重試及狀態管理）
    │ 每來源、每藝人獨立狀態；失敗隔離；預算上限自動停用
```

### 1.1 Artist Registry

沿用 RES-005 方案 B：CHASING 自有 `artist_id`（人類可讀 slug，一經分配永久不變）為內部主鍵；`uuid`（UUID v4）與 slug 分離，僅供系統內部使用；MBID、Wikidata QID 為外部映射，可缺省。原型見 `prototype/artists.json`（RES-005）與 `prototype/artists-v2.json`（R06-01 補正）。

### 1.2 Source Registry

每條來源一筆紀錄，欄位見下表（完整原型見 `prototype/source-registry.json`）：

| 欄位 | 說明 |
|---|---|
| `source_id` | 獨立來源 ID，全域唯一（如 `berriz-ive`、`x-ivestarship`） |
| `source_type` | `official_platform`（官方粉絲平台）／`official_site`（公司／藝人官網）／`official_social`（官方社群帳號）／`ticketing`（售票／主辦方公告） |
| `platform` | 平台名（如 `berriz`、`x`、`youtube`） |
| `adapter` | 共用採集器名（如 `berriz-adapter`） |
| `official_url` | 官方 URL |
| `platform_entity_id` | 平台實體 ID（如 Berriz communityId `7`、YouTube 頻道 ID、X 帳號名）；查不到留空，禁止猜測 |
| `artist_ids` | 關聯藝人（artist_id slug 陣列）；公司／主辦方來源可掛多藝人 |
| `license_status` | `verified`（已核對使用條款，允許採集）／`review_needed`（條款未核對或有疑義）／`blocked`（條款禁止或需登入／付費，停用）；未核對前一律 `review_needed` |
| `cost` | `free`／`free_quota`／`paid_per_use`，另附 `cost_note` |
| `update_frequency` | `hourly`／`every_2h`／`daily`；未確認標 UNVERIFIED |
| `rate_limit` | 官方限流；未公開標 UNVERIFIED |
| `availability` | `active`／`degraded`／`pending_review`／`blocked_by_budget` |
| `timezone` | 來源時區（IANA）；Berriz 日曆為 `Asia/Seoul` |

只有 `official_*` 與公開售票公告可作行程事實來源；聚合網站、粉絲站、二手轉載不收。

### 1.3 Platform Adapter

每種平台一份共用採集器，參數全部來自 Source Registry：

| Adapter | 對應現行來源 | 參數化點 |
|---|---|---|
| `berriz-adapter` | 來源 6 公告＋來源 7 日曆（同一來源的兩個端點） | `communityId`、`api_base_url` |
| `starship-graphql-adapter` | 來源 3 Starship 官網 | GraphQL 端點、公告過濾關鍵字改為 `artist_ids` 清單 |
| `generic-html-adapter` | 來源 2 IVE 官網 | 官網 URL；行程頁結構每站獨立驗證，不得假設同一解析器通用 |
| `x-adapter` | 來源 1 X | `username`、`bearer_token`、`since_id`（每藝人獨立） |
| `youtube-adapter` | 來源 4 YouTube | `handle`、`channel_id`（以 forHandle 解析為準，寫死 ID 只作兜底） |
| `apify-instagram-adapter` | 來源 5 IG | `username`、`check_interval_hours`、`igLastCheck`（每帳號獨立） |
| `ticketmaster-adapter` | 新增候選（未啟用） | 查詢參數 `keyword`＋`attractionId`，須逐團核實，禁止猜測 |

### 1.4 Collection Engine

- **排程**：每來源獨立排程（hourly／every_2h／daily），不再全域每小時一次；分級採集頻率見 R06-07 §3.1。
- **節流**：每來源遵守其 `rate_limit`；超限時退避（exponential backoff），不重試風暴。
- **重試**：單來源失敗只記日誌、跳過該來源，不讓整個執行退出報錯（沿用現行失敗策略）；連續失敗達閾值（建議 24 小時）標記 `degraded` 並通知人工。
- **狀態**：每來源、每藝人獨立狀態 `{source_id, artist_id, last_cursor, last_seen_id, last_check_at, last_success_at, consecutive_failures}`。現行 `data/state.json` 只有全域 `xSinceId`／`igLastCheck`，擴展後必須拆分，否則多藝人互相覆蓋（見 R06-02 §1.2、§5 第 1 項）。
- **失敗隔離**：來源之間完全隔離；同一來源內，一位藝人失敗不影響同來源其他藝人。
- **停更監控**：每來源記錄 `last_success_at`；超過更新頻率 3 倍未成功即標記 `stale`。
- **預算上限**：每來源每月費用上限（見 R06-07）；達上限自動停用該來源（`blocked_by_budget`），不自動恢復，須人工確認。

## 2. 三種對應關係

- **同一平台多藝人**：X、YouTube、IG 每位藝人一個官方帳號／頻道，各自獨立一個 `source_id`、獨立狀態（`since_id`、`igLastCheck` 不可共用）。
- **同一藝人多平台**：IVE 掛 7 個來源（原型已列 6 筆現行來源＋1 筆 Ticketmaster 候選）；aespa、TWICE 的來源須待 R06-04 核實後逐團補入，不得預填平台 ID。
- **公司或主辦方來源涵蓋多藝人**：Starship GraphQL 公告板一次回傳旗下全部藝人公告，Collection Engine 按 `artist_ids` 逐藝人過濾，不得為每位藝人重複請求同一公告板；主辦方（如 Live Nation）同理。

## 3. 原型內容（`prototype/source-registry.json`）

原型含 7 筆來源：`berriz-ive`（active，免費，license_status 已依審查 Major-1 由 `verified` 更正為 `review_needed`，見下）、`starship-notice`（active，免費，license review_needed）、`ive-official-site`（degraded，免費，行程頁結構未核實）、`x-ivestarship`（active，$0.005／條，license_status 已更正為 `review_needed`）、`youtube-ivestarship`（active，免費額度，license_status 已更正為 `review_needed`）、`instagram-ivestarship`（degraded，Apify 付費，非官方抓取風險）、`ticketmaster-discovery`（pending_review，未掛任何藝人，未申請 key）。**審查修正（2026-12-03，Major-1）**：原三筆 `verified` 違反 R06-03 自定規則（verified＝已核對使用條款）；Berriz 條款第 8 條（僅個人非商業使用、禁未經授權複製／散布、禁未經授權存取伺服器）經審查直接讀取條款頁確認，現行每小時自動抓取並公開轉載在條文字面上已有直接衝突跡象，須另行合規決策，不得據此認定已核准；berriz-ive 附註中的「合理使用」斷言已刪除。

## 4. 待確認事項

- aespa、TWICE 的官方來源尚未寫入本 Registry，須待 R06-04 核實後逐團補入，不得預填平台 ID。
- Berriz 使用條款全文、Starship 官網使用條款全文未逐條核對商業使用條件。
- Ticketmaster 韓日港台覆蓋範圍、attractionId 逐團核實未完成。
- 每來源費用上限的具體數字須由產品方定案（見 R06-07 估算）。
- 現行 `data/state.json` 在快照時 3 鍵全為 null 的原因未核實（見 R06-02 §7）。

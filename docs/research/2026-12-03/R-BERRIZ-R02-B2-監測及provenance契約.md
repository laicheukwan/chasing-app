# R-BERRIZ-R02-B2 — 來源級監測及 Provenance 資料契約（設計）

- **任務 ID**：CHASING-BERRIZ-R02-B（任務 B 之第 6 項；第 7 項推薦方案見 B1 文件 §6–§7）
- **父任務基線**：`research/data-sources` 遠端 HEAD `d3cdbd58456943f9ddc0fe7a7b69630412836acc`（協調員已核對；本輪公開管道無法獨立複核，見 B1 §0.1）
- **決策依據**：D71–D76（2026-12-04 APPROVED）；D76 批准採集來源資料契約及監測方案設計，Coding 另審。D11 正式契約仍凍結。
- **研究日期**：2026-12-04（UTC；CST = UTC+8）
- **性質**：**研究設計，不實作**。本文件只定義資料契約（欄位、狀態機、錯誤分類、去重關係、新鮮度、儲存建議）；不寫正式程式、不改 `fetch-events.mjs`／workflow／前端／資料庫、不新增正式檔案。本文件本身存放於研究工作目錄根目錄，不進入 clone 樹。
- **研究方式**：唯讀研究。依據工作目錄唯讀 clone `chasing-app/` 的 `scripts/fetch-events.mjs`（884 行）、`.github/workflows/update-events.yml`、`data/events.json`、`data/state.json`，及 R01 報告 `R-BERRIZ-01-actions-核查.md`、B1 文件 `R-BERRIZ-R02-B1-排程稀疏研究.md`。未觸發 Actions、未修改正式檔案、未探測 Berriz 新端點。

> **標記慣例**：／／／「候選方案」定義同 B1。本文件所有「須」「應」皆為**契約設計要求**（待 Coding 審查批准後才成為實作要求），不是已生效的正式規範。

---

## 0. 設計動機：現況為何無法回答「來源有沒有成功」

R01 §6 的核心發現：

1. **warn-and-skip**：`fetch-events.mjs` 各來源獨立 `try/catch`＋`Promise.allSettled`；任一來源失敗只記 `warn` 後跳過，不拋異常；`main().catch` 最後防線亦 `process.exit(0)`。因此 job 成功**不能**推斷各來源成功。
2. **日誌不可及**：唯一能區分 Berriz 公告／日曆各自成敗的證據是 job 日誌中的 `Berriz 公告：最新 N 條公告中新增 M 條候選。`／`Berriz 日曆：新增 M 條候選。`及 `warn` 行；日誌下載須認證，且公開 repo 日誌保留預設 90 天，之後消失。
3. **輸出不保留來源資訊**：合併後的 `events.json` **不保留 `sourceLabel` 欄位**，輸出端只能以 `id` 前綴（如 `auto-berriz-*`）區分 Berriz 條目；其餘來源的條目在輸出中無法溯源。
4. **「無新活動」與「採集失敗」無法區分**：2026-11-30 後 Berriz 公告零新增條目，三種可能（無新行程公告／皆與人工檔去重／靜默失敗）無法區分（R01 §6.3）。同理適用全部 7 個來源。
5. **觸發本身不可觀測**：被 GitHub 排程丟棄的時段不產生任何 run（B1 §3.3），故「沒有運行」在現況下無任何記錄；觸發率須以外部量測（Runs API）才能得知。

**本契約的設計目標**：使以下問題在**不登入 GitHub、不下載日誌**的情況下，僅讀取 repo 內公開檔案即可回答——

- Q1：上次運行是何時、由何種觸發（排程／手動／dispatch）、延遲多久？
- Q2：7 個來源各自在上次運行中是成功、無新活動、部分成功、失敗、跳過，還是未配置？
- Q3：某來源最後一次**成功回傳數據**是何時（而非最後一次運行是何時）？
- Q4：某次運行的候選條目中，哪些被合併、哪些因何種去重關係被丟棄、與哪條人工事件合併？
- Q5：某來源連續失敗幾次、失敗原因分類為何、是否已達告警閾值？
- Q6：某條已發布事件的來源鏈為何（人工檔／哪個自動來源／哪次運行／原始連結）？

---

## 1. 來源註冊表（Source Registry）：7 個現行來源

本表為契約的**受控詞彙**：`source_id` 一經發布即為永久識別符，不得改名（改名須以新 ID＋`supersedes` 記錄，見 §7.4）。欄位值取自 `fetch-events.mjs` 註解與 R01，皆為（除標明推論者外）。

| `source_id` | 名稱 | 函數（`fetch-events.mjs`） | 存取方式／認證 | 抓取窗口（設計值） | 成本模型 | 狀態 |
|---|---|---|---|---|---|---|
| `src-x` | X @IVEstarship | `fetchX()` | X API v2，須 `X_BEARER_TOKEN` | `since_id` 續拉新帖 | 付費，$0.005／條 | 使用中（須 token，否則跳過） |
| `src-ive-site` | IVE 官網 | `fetchIveSite()` | 公開 HTML，無認證 | 官網公告／行程頁全文解析 | 免費 | 使用中；結構未核實（採集器註解），抓不到即跳過 |
| `src-starship` | Starship 官網公告 | `fetchStarship()` | GraphQL `starship-ent.com/graphql`，無認證 | 公告板查詢 | 免費 | 使用中，已實測 |
| `src-youtube` | YouTube @IVEstarship | `fetchYouTube()` | YouTube Data API，須 `YOUTUBE_API_KEY` | 頻道新影片 | 免費額度 | 使用中（須 key，否則跳過） |
| `src-instagram` | Instagram @ivestarship（Apify） | `fetchInstagram()` | Apify Actor `apify/instagram-profile-scraper`，須 `APIFY_TOKEN` | 每 2 小時查一次最新 12 條（`IG_CHECK_INTERVAL_HOURS`，預設 2） | 付費（Apify） | 使用中（須 token，否則跳過） |
| `src-berriz-notices` | Berriz 公告 | `fetchBerrizNotices()`（約 L604–651） | `svc-api.berriz.in/service/v1/community/7/notices`＋詳情，無登入；`Origin`／`Referer` 標頭 | **最新 10 條**（每頁固定 10 條，`size` 無效，`cursor` 直接 GET 時被忽略） | 免費 | 使用中；合規狀態待 D-B-01 決策（見 §8） |
| `src-berriz-calendar` | Berriz 日曆 | `fetchBerrizCalendar()`（約 L677–725） | `svc-api.berriz.in/service/v1/calendar/schedule?communityId=7&…&timeZone=…`，無登入 | 每月取**當月＋下月**；真實日期取 KST 日期 | 免費 | 使用中；合規狀態待 D-B-01 決策（見 §8） |

**補充設計欄位**（每個來源在註冊表中亦應登記，現況值為或待確認）：

| 欄位 | 說明 |
|---|---|
| `cadence` | 設計抓取頻率。本契約預設全部來源皆為「每次運行皆嘗試」（`every-run`），唯 `src-instagram` 為「每 2 小時至多一次」（以 `state.json` 的 `igLastCheck` 節流，未到間隔時記 `skipped` 而非 `failed`，見 §3）。 |
| `timeout_ms` | 單次請求逾時。現況 `fetchJson()` 為 20,000 ms（`AbortSignal.timeout(20000)`）。 |
| `license_status` | 合規狀態：`clear`／`review_needed`／`restricted`／`blocked`。現況：Berriz 兩來源為 `review_needed`（R07-05／R08-03／R-BERRIZ-03：條文字面有直接衝突跡象，待 D-B-01）；其餘 5 個來源為 `review_needed` 或未核實（X／YouTube／IG 條款未逐條核對，Starship 官網條款未核實，見 R-BERRIZ-03 §5 殘留項 U-B-05／U-B-06）。**本契約不作合規判定，只記錄狀態**。 |
| `enabled` | 是否啟用。停用（如 D-B-01 決定停用 Berriz）時狀態記 `disabled`，與 `failed` 嚴格區分（見 §3）。 |

---

## 2. 監測記錄結構總覽

每次 workflow 運行產生**一筆運行記錄（Run Record）**，內含 7 筆**來源嘗試記錄（Source Attempt）**與去重關係記錄。結構分三層：

```
RunRecord（每次運行 1 筆）
├── run：觸發、時間、結論、延遲（§4.1）
├── sources[]：每來源 1 筆嘗試記錄（§4.2）
├── dedup[]：本次運行的去重關係記錄（§5）
└── freshness：本次運行結束時的各來源新鮮度快照（§6）
```

**不變量（設計要求）**：

1. **運行記錄與 `events.json` 同一次提交產出**：監測檔與 `events.json`／`state.json` 由同一次運行寫入、同一提交推送，時間戳一致，否則監測與數據會脫鉤。
2. **失敗的運行也要盡量留下記錄**：若 `fetch-events.mjs` 本身異常退出（現況 `main().catch` 會 `process.exit(0)` 而非報錯），監測寫入應在 `finally` 性質的步驟中執行；若整台 runner 失效無法寫入，則該次運行在監測檔中**缺席**，缺席本身即為信號（以 Runs API 交叉核對，見 §6.4）。
3. **監測記錄不得包含憑證**：錯誤訊息須脫敏（token、key、cookie、完整請求標頭不得寫入）；只記錄錯誤分類、HTTP 狀態碼與訊息摘要（見 §4.3）。
4. **監測記錄本身須版本化**：`schema_version` 欄位（本設計為 `"1.0"`），升級須向後相容或以新檔名區分。

---

## 3. 狀態機：來源嘗試狀態（核心設計）

### 3.1 狀態定義

每個來源在每次運行中有且僅有一個狀態。狀態由**嘗試事實**決定，不由結果條目數決定——這正是「無新活動」與「採集失敗」得以區分的關鍵。

| 狀態 | 定義（判定條件） | 範例 |
|---|---|---|
| `ok` | 嘗試成功，且至少 1 條候選被合併進 `events.json`（`merged_count ≥ 1`） | Berriz 日曆回傳 3 條新活動，2 條合併 |
| `no-new` | 嘗試成功，但 0 條候選被合併（`merged_count = 0`）。**不等於失敗** | Berriz 公告最新 10 條皆無行程日期、或皆與人工檔去重 |
| `degraded` | 部分成功：主要請求成功、部分子請求失敗；或回傳數據不完整但仍可用 | Berriz 公告列表成功、其中 2 條詳情請求失敗（現況以標題解析補救）；日曆當月成功、下月失敗 |
| `failed` | 嘗試後未能取得可用數據（請求失敗、逾時、解析失敗、認證失敗等），`raw_count = 0` 或數據不可用 | Berriz 公告列表請求 403／逾時；Starship GraphQL 回傳非 JSON |
| `skipped` | 本次運行依設計**未嘗試**該來源（有明確的跳過原因，非錯誤） | IG 未到 2 小時間隔；某來源被管理員暫時關閉 |
| `not-configured` | 嘗試前即知無法執行：缺少必要的 token／key（現況「沒有對應 token 就跳過、不報錯」） | 未設 `X_BEARER_TOKEN` 時 `src-x`；未設 `YOUTUBE_API_KEY` 時 `src-youtube` |
| `disabled` | 來源被合規或營運決策停用（非技術原因） | D-B-01 若決定停用 Berriz，兩來源記 `disabled` |

**狀態判定優先順序**（互斥條件的裁決規則）：`disabled` ＞ `not-configured` ＞ `skipped` ＞ `failed` ＞ `degraded` ＞ `no-new`／`ok`（`ok` 與 `no-new` 以 `merged_count` 區分）。例如：來源被停用且同時缺 token，記 `disabled`（決策原因優先於技術原因）。

### 3.2 狀態轉換（跨運行的生命週期）

來源狀態是**每次運行獨立判定**的快照，不設跨運行的持久狀態機；但監測檔須保留**連續計數器**，使趨勢可判斷：

```
上次狀態 ──本次嘗試結果──▶ 本次狀態
（任意） ──成功且 merged ≥ 1──▶ ok（consecutive_failures 歸零）
（任意） ──成功且 merged = 0──▶ no-new（consecutive_failures 歸零）
（任意） ──部分成功──▶ degraded（consecutive_failures 歸零；degraded_streak +1）
（任意） ──失敗──▶ failed（consecutive_failures +1；達閾值即告警，見 §6.3）
（任意） ──未嘗試──▶ skipped / not-configured / disabled（consecutive_failures 不變，不歸零亦不累加）
```

**設計理由**：`consecutive_failures` 只在「嘗試且失敗」時累加、在「嘗試且成功」時歸零；未嘗試的運行不應稀釋失敗計數（否則 IG 每 2 小時一次的設計會把失敗計數沖淡），亦不應累加（否則缺 token 的來源會永久告警）。

### 3.3 「無新活動」與「採集失敗」的區分規則（本契約的核心要求）

| 情境 | 狀態 | 判斷依據（須同時記錄） |
|---|---|---|
| 請求成功（HTTP 2xx）、解析成功、0 條通過行程篩選 | `no-new` | `http_status`、`raw_count`、`candidate_count = 0`、`candidates_dropped_by_filter`（因無日期／無關鍵詞被丟棄的條數） |
| 請求成功、解析成功、有候選但全數與人工檔去重 | `no-new` | `candidate_count > 0`、`merged_count = 0`、`dedup[]` 逐條列出被丟棄的候選與匹配對象 |
| 請求失敗／逾時／解析失敗 | `failed` | `error_category`、`http_status`（如有）、`error_message`（脫敏摘要） |
| 請求成功但回傳空集合（例如公告列表為空） | `no-new`（附註 `raw_count = 0`） | 空集合是來源的正常回應，不是錯誤；但 `raw_count = 0` 連續多次出現時，監測應標註為「待人工確認」（見 §6.3 疑似靜默失敗規則） |
| 未嘗試（缺 token／未到間隔／被停用） | `not-configured`／`skipped`／`disabled` | `skip_reason`（受控詞彙，見 §4.2），**不得**記為 `failed` 或 `no-new` |

**反模式（現況問題，契約須消除）**：現況 `fetch-events.mjs` 的日誌只有成功時印 `新增 M 條候選`、失敗時印 `warn`；若某來源靜默失敗且無 `warn`（例如 `Promise.allSettled` 的 `rejected` 分支只印通用訊息），事後無法區分。本契約要求**每次運行、每個來源都必須有一筆嘗試記錄**（包括未嘗試者），缺筆即為監測本身缺失。

### 3.4 運行級結論與來源狀態的關係

| 運行結論 | 定義 | 與來源狀態的關係 |
|---|---|---|
| `success` | 全部步驟退出碼皆為 0（GitHub 原義） | **不蘊含**任一來源成功。運行結論與來源狀態是兩個獨立維度，須並列呈現，不得互相推斷。 |
| `success-with-degradation` | （契約新增的展示用結論）GitHub 結論仍為 `success`，但至少一來源為 `failed` 或 `degraded` | 供網站／監測展示使用；**不改變** GitHub 的 run 結論（現況 workflow 無自訂成功判定，見 R01 §1.3） |
| `failure` | 任一步驟退出碼非零（GitHub 原義） | 須記錄 `failed_step`（步驟名）；來源嘗試記錄可能不完整（以實際寫入為準，缺筆即缺筆） |
| `no-run` | 預期時段內未建立 run（排程被丟棄，B1 §3.3） | **無運行記錄**；以監測檔的「預期時段缺席」呈現（見 §6.4 的觸發監測） |

---

## 4. 資料契約：欄位與 JSON Schema

### 4.1 運行記錄（Run Record）

```jsonc
{
"schema_version": "1.0", // 契約版本，本設計為 "1.0"
"run_id": 47307193127, // GitHub run ID（數字；公開可查）
"run_number": 29, // workflow run number（#29）
"workflow": "update-events.yml", // workflow 檔名
"head_sha": "fc47335", // 運行時的 head commit（短 SHA；完整 SHA 另存 head_sha_full 可選）
"trigger_event": "schedule", // 受控詞彙：schedule | workflow_dispatch | repository_dispatch
"scheduled_for": "2026-12-04T09:00:00Z", // 排程預期觸發時刻（僅 trigger_event=schedule 時有值；dispatch 為 null）
"started_at": "2026-12-04T09:30:42Z", // run created_at（ISO 8601 UTC）
"ended_at": "2026-12-04T09:30:59Z", // run updated_at（ISO 8601 UTC）
"trigger_delay_seconds": 1842, // started_at - scheduled_for（秒；僅 schedule；dispatch 為 null）
"conclusion": "success", // GitHub 原義：success | failure | cancelled | skipped
"display_conclusion": "success-with-degradation", // 契約展示用結論（見 §3.4；無降級時與 conclusion 相同）
"failed_step": null, // 失敗時步驟名，否則 null
"events_total": 148, // 本次運行產出 events.json 的總條數
"events_curated": 147, // 其中人工檔條數
"events_auto_merged": 1, // 其中自動合併條數（= events_total - events_curated）
"events_json_updated_at": "2026-12-04T09:30:54.151Z", // events.json 的 updatedAt（與運行記錄互證）
"commit_sha": "21fc59a" // 本次運行產出的提交（無變化不提交時為 null；現況每次成功皆提交，見 R01 §7）
}
```

**欄位說明**：

| 欄位 | 類型 | 必填 | 說明 |
|---|---|---|---|
| `schema_version` | string | 是 | 契約版本。升級須向後相容；破壞性變更須改檔名或以 `schema_version` 區分解析邏輯。 |
| `run_id`／`run_number` | integer | 是 | GitHub run 的唯一識別；與 Actions 頁面互證。 |
| `trigger_event` | enum | 是 | `schedule`／`workflow_dispatch`／`repository_dispatch`。用於 B1 驗收：排程觸發率的分母只計 `schedule` 預期時段；dispatch 的成效另計。 |
| `scheduled_for` | string／null | 是 | 排程預期時刻。由 cron 表達式推算（例如 `0 * * * *` 的 09:00 時段）；dispatch 為 null。**須記錄**，否則延遲無法計算。 |
| `trigger_delay_seconds` | integer／null | 是 | 延遲秒數；B1 驗收指標「排程延遲 P50」的原始數據。 |
| `conclusion` | enum | 是 | GitHub 原義結論，不得改寫。 |
| `display_conclusion` | enum | 是 | 契約展示用結論：`success`／`success-with-degradation`／`failure`／`cancelled`。網站只展示此欄，不得只展示 `conclusion`（否則重蹈「job 成功＝來源成功」的誤讀）。 |
| `commit_sha` | string／null | 是 | 本次運行產出的提交；為 null 時表示無變化未提交（現況恆有提交，但契約須容納未來行為改變）。 |

### 4.2 來源嘗試記錄（Source Attempt，每來源每運行 1 筆）

```jsonc
{
"source_id": "src-berriz-notices",
"status": "no-new", // 見 §3.1：ok | no-new | degraded | failed | skipped | not-configured | disabled
"attempted_at": "2026-12-04T09:30:53Z",
"finished_at": "2026-12-04T09:30:54Z",
"latency_ms": 812, // 本次嘗試耗時（毫秒；含全部子請求）
"http_status": 200, // 主要請求的 HTTP 狀態碼；未發出請求時為 null
"error_category": null, // 見 §4.3；無錯誤時 null
"error_code": null, // 來源端錯誤碼（如有；例如 Berriz 回應內的錯誤碼，否則 null）
"error_message": null, // 脫敏後的一行摘要（不得含憑證、完整標頭、完整回應體）
"skip_reason": null, // 未嘗試時必填：no-token | interval-not-reached | disabled-by-decision | config-missing
"raw_count": 10, // 來源回傳的原始條目數（公告：列表 10 條；日曆：兩月條目總數）
"candidate_count": 0, // 通過行程篩選（關鍵詞＋明確日期）的候選數
"candidates_dropped_by_filter": 10, // 原始條目中因無日期／無關鍵詞被篩掉的條數（raw_count - candidate_count 的明細）
"merged_count": 0, // 本次合併進 events.json 的條數
"deduped_count": 0, // 候選中因去重被丟棄的條數（明細見 dedup[]）
"detail_failures": 0, // 子請求失敗數（例如公告詳情失敗數；日曆單月失敗數）
"last_success_at": "2026-11-30T16:08:28Z", // 該來源最後一次 status 為 ok／no-new／degraded 的時刻（跨運行累積）
"consecutive_failures": 0, // 連續 failed 次數（見 §3.2 計數規則）
"notes": null // 自由文字備註（例如「列表成功、2 條詳情失敗，已用標題解析」）
}
```

**欄位說明（重點）**：

| 欄位 | 類型 | 必填 | 說明 |
|---|---|---|---|
| `status` | enum | 是 | §3.1 七態之一；每次運行每來源必有 1 筆，缺筆即監測缺失。 |
| `http_status` | integer／null | 是 | 主要請求的 HTTP 狀態；子請求失敗以 `detail_failures` 計，明細可放 `notes`。多請求來源（日曆兩月、公告列表＋詳情）以「最主要請求」為準，次要請求失敗記 `degraded`＋`detail_failures`。 |
| `raw_count`／`candidate_count`／`merged_count` | integer | 是 | 三層漏斗：回傳 → 通過篩選 → 合併。`no-new` 與 `failed` 的區分即看此漏斗停在哪一層（見 §3.3）。 |
| `candidates_dropped_by_filter` | integer | 是 | 篩掉原因的量化：無明確日期、無行程關鍵詞、超出 45 天窗口（公告來源的 45 天舊行程排除規則）等；各原因的細分計數為可選擴充欄位（`filter_breakdown` 物件）。 |
| `last_success_at` | string／null | 是 | **來源新鮮度的錨點**：最後一次「成功回傳數據」的時刻，與「最後一次運行」嚴格區分。從未成功者為 null。 |
| `consecutive_failures` | integer | 是 | 跨運行累積；達閾值（建議 3，見 §6.3）即告警。 |
| `skip_reason` | enum／null | 條件必填 | `status` 為 `skipped`／`not-configured`／`disabled` 時必填；受控詞彙：`no-token`（缺 token／key）、`interval-not-reached`（未到 IG 2 小時間隔）、`disabled-by-decision`（合規／營運停用）、`config-missing`（其他配置缺失）、`upstream-paused`（來源端暫停服務，如有公告）。 |

**各來源的 `raw_count` 定義**（因來源形態不同，須明確定義，否則數字不可比）：

| 來源 | `raw_count` | `candidate_count` |
|---|---|---|
| `src-x` | 本次拉到的新帖數 | 通過行程篩選的帖數 |
| `src-ive-site` | 解析到的公告／行程條目數 | 通過篩選者 |
| `src-starship` | GraphQL 回傳的公告數 | 通過篩選者 |
| `src-youtube` | 新影片數 | 通過篩選者 |
| `src-instagram` | 本次拉到的最新帖數（最多 12） | 通過篩選者 |
| `src-berriz-notices` | 列表回傳條數（固定 10） | 標題／正文含行程關鍵詞＋明確日期者 |
| `src-berriz-calendar` | 兩月日曆條目總數 | 排除生日／紀念日、排除 45 天前舊行程後的候選數 |

### 4.3 錯誤分類（Error Taxonomy）

`error_category` 為受控詞彙；`error_message` 為脫敏摘要（只記一行，不可含憑證與完整回應體）。

| `error_category` | 定義 | 範例 | 是否計 `failed` |
|---|---|---|---|
| `timeout` | 單次請求逾時（現況 20 秒） | `fetchJson timeout after 20000ms` | 是 |
| `http-4xx` | 來源回 4xx | `403`（可能為存取被拒／需登入／被封鎖） | 是 |
| `http-5xx` | 來源回 5xx | `502 Bad Gateway` | 是 |
| `rate-limited` | 來源回 429 或明確限流 | `429 Too Many Requests`（附 `retry-after` 值於 `notes`） | 是 |
| `parse-error` | 回應非預期格式（JSON 解析失敗、HTML 結構改變） | `Starship GraphQL response is not JSON` | 是 |
| `auth-error` | 認證失敗（token 失效／權限不足） | `X API 401 Unauthorized` | 是 |
| `network-error` | DNS／連線失敗（非逾時） | `ENOTFOUND svc-api.berriz.in` | 是 |
| `empty-response` | 回應成功但為空／無數據（非預期） | `Berriz calendar returned empty schedule list` | 是（若屬非預期；若為來源正常空集合則記 `no-new`，見 §3.3） |
| `partial-failure` | 部分子請求失敗（主請求成功） | `2 of 10 notice details failed` | 否（記 `degraded`） |
| `config-error` | 配置錯誤（非缺 token，例如錯誤的 URL） | `Invalid IVE_SITE_URL` | 是 |
| `internal-error` | 合併／寫檔／狀態檔失敗 | `Failed to write events.json` | 是（運行級失敗，來源記錄可能缺筆） |
| `none` | 無錯誤 | — | —（`status` 為 `ok`／`no-new` 時用 `null` 而非 `none`，見 Schema） |

**脫敏規則（設計要求）**：`error_message` 不得包含 token／key／cookie／`Authorization` 標頭值／完整 URL 查詢參數（含憑證者）／完整回應體；HTTP 狀態碼與錯誤碼可以記錄；URL 只記錄到路徑層級（例如 `GET /service/v1/community/7/notices`），不記錄完整查詢字串中的敏感參數（本專案查詢參數無敏感值，但契約須作此要求以防未來）。

### 4.4 JSON Schema（草案，`monitoring.schema.json` 設計稿）

```json
{
"$schema": "https://json-schema.org/draft/2020-12/schema",
"$id": "https://example.invalid/chasing/monitoring.schema.json",
"title": "CHASING 來源級監測記錄",
"type": "object",
"required": ["schema_version", "run", "sources", "dedup", "freshness"],
"properties": {
"schema_version": { "type": "string", "const": "1.0"},
"run": {
"type": "object",
"required": ["run_id", "run_number", "workflow", "trigger_event", "started_at", "ended_at", "conclusion", "display_conclusion", "events_total"],
"properties": {
"run_id": { "type": "integer"},
"run_number": { "type": "integer"},
"workflow": { "type": "string"},
"head_sha": { "type": ["string", "null"]},
"trigger_event": { "type": "string", "enum": ["schedule", "workflow_dispatch", "repository_dispatch"]},
"scheduled_for": { "type": ["string", "null"], "format": "date-time"},
"started_at": { "type": "string", "format": "date-time"},
"ended_at": { "type": "string", "format": "date-time"},
"trigger_delay_seconds": { "type": ["integer", "null"], "minimum": 0},
"conclusion": { "type": "string", "enum": ["success", "failure", "cancelled", "skipped"]},
"display_conclusion": { "type": "string", "enum": ["success", "success-with-degradation", "failure", "cancelled"]},
"failed_step": { "type": ["string", "null"]},
"events_total": { "type": "integer", "minimum": 0},
"events_curated": { "type": "integer", "minimum": 0},
"events_auto_merged": { "type": "integer", "minimum": 0},
"events_json_updated_at": { "type": ["string", "null"], "format": "date-time"},
"commit_sha": { "type": ["string", "null"]}
}
},
"sources": {
"type": "array",
"minItems": 7,
"items": {
"type": "object",
"required": ["source_id", "status", "attempted_at", "raw_count", "candidate_count", "merged_count", "last_success_at", "consecutive_failures"],
"properties": {
"source_id": { "type": "string", "enum": ["src-x", "src-ive-site", "src-starship", "src-youtube", "src-instagram", "src-berriz-notices", "src-berriz-calendar"]},
"status": { "type": "string", "enum": ["ok", "no-new", "degraded", "failed", "skipped", "not-configured", "disabled"]},
"attempted_at": { "type": ["string", "null"], "format": "date-time"},
"finished_at": { "type": ["string", "null"], "format": "date-time"},
"latency_ms": { "type": ["integer", "null"], "minimum": 0},
"http_status": { "type": ["integer", "null"]},
"error_category": { "type": ["string", "null"], "enum": ["timeout", "http-4xx", "http-5xx", "rate-limited", "parse-error", "auth-error", "network-error", "empty-response", "partial-failure", "config-error", "internal-error", null]},
"error_code": { "type": ["string", "null"]},
"error_message": { "type": ["string", "null"], "maxLength": 300},
"skip_reason": { "type": ["string", "null"], "enum": ["no-token", "interval-not-reached", "disabled-by-decision", "config-missing", "upstream-paused", null]},
"raw_count": { "type": "integer", "minimum": 0},
"candidate_count": { "type": "integer", "minimum": 0},
"candidates_dropped_by_filter": { "type": "integer", "minimum": 0},
"merged_count": { "type": "integer", "minimum": 0},
"deduped_count": { "type": "integer", "minimum": 0},
"detail_failures": { "type": "integer", "minimum": 0},
"last_success_at": { "type": ["string", "null"], "format": "date-time"},
"consecutive_failures": { "type": "integer", "minimum": 0},
"notes": { "type": ["string", "null"], "maxLength": 500}
}
}
},
"dedup": { "type": "array", "items": { "$ref": "#/$defs/dedupRelation"}},
"freshness": {
"type": "object",
"required": ["computed_at", "sources"],
"properties": {
"computed_at": { "type": "string", "format": "date-time"},
"sources": {
"type": "object",
"additionalProperties": {
"type": "object",
"required": ["age_seconds", "level"],
"properties": {
"age_seconds": { "type": ["integer", "null"], "minimum": 0},
"level": { "type": "string", "enum": ["fresh", "stale", "critical", "unknown"]},
"last_success_at": { "type": ["string", "null"], "format": "date-time"}
}
}
}
}
}
},
"$defs": {
"dedupRelation": {
"type": "object",
"required": ["candidate_id", "decision"],
"properties": {
"candidate_id": { "type": "string"},
"decision": { "type": "string", "enum": ["merged", "dropped-same-id", "dropped-norm-title", "dropped-token-clash", "dropped-auto-duplicate"]},
"matched_event_id": { "type": ["string", "null"]},
"match_method": { "type": ["string", "null"], "enum": ["same-id", "norm-title", "token-clash", "auto-duplicate", null]},
"shared_tokens": { "type": "array", "items": { "type": "string"}},
"day_diff": { "type": ["integer", "null"]},
"platform_check": { "type": ["string", "null"], "enum": ["same-platform", "different-platform", "not-applicable", null]},
"kept_event_id": { "type": ["string", "null"]},
"source_id": { "type": "string"}
}
}
}
}
```

> 註：`$id` 用 `example.invalid` 佔位，正式採用時須改為專案實際網域；`minItems: 7` 假設 7 個來源皆須有記錄（含 `disabled`／`not-configured` 者），來源增減時須同步更新 Schema。

---

## 5. 去重關係記錄（Dedup Provenance）

### 5.1 現況去重邏輯（，`fetch-events.mjs` L730–884）

合併順序：人工檔優先；自動候選逐條比對：

1. **同 id**：自動條目 id 已存在 → 丟棄（人工優先）。
2. **標題歸一化比對**：同日＋標題歸一化（保留中韓文、去標點、取前 12 字元）相同 → 丟棄。
3. **tokenClash 跨語言比對**：日期相差 ≤1 天、拉丁／數字 token（≥3 字元、去停用詞）交集占較小一方一半以上、相差 1 天時交集須含非電視台 token、類型詞組須相容、兩場簽售會平台不同則不去重 → 視為同一行程，丟棄自動版（人工優先）。

現況問題：去重判定**只存在於當次運行的記憶體中**，未寫入任何檔案。事後無法回答「某條自動候選為何沒出現在網站上」。

### 5.2 契約要求：每條候選皆有去向

`dedup[]` 為本次運行**全部自動候選**的去向清單（不只被丟棄者；已合併者亦須記錄，以便追溯其來源鏈）：

| 欄位 | 說明 |
|---|---|
| `candidate_id` | 自動候選的 id（例如 `auto-berriz-2884`、`auto-berriz-cal-6b07a23690ffb213e402bf5d`） |
| `source_id` | 候選來源（7 個之一） |
| `decision` | `merged`（合併進 events.json）／`dropped-same-id`／`dropped-norm-title`／`dropped-token-clash`／`dropped-auto-duplicate`（與同次運行的另一自動候選重複，後者被丟棄） |
| `matched_event_id` | 匹配到的既有事件 id（`merged` 時為 null；被丟棄時為被保留的事件 id） |
| `match_method` | `same-id`／`norm-title`／`token-clash`／`auto-duplicate` |
| `shared_tokens` | tokenClash 判定的共享 token 列表（例如 `["renegade", "squad"]`）；非 tokenClash 時為空列表 |
| `day_diff` | 候選與匹配對象的日期差（天；tokenClash 允許 ≤1 天） |
| `platform_check` | 簽售會平台比對結果：`same-platform`／`different-platform`（不同平台即不去重，此欄為判定依據）／`not-applicable` |
| `kept_event_id` | 最終被保留的事件 id（`merged` 時等於 `candidate_id`；被丟棄時等於 `matched_event_id`） |

### 5.3 tokenClash 合併鏈（Merge Chain）

跨語言合併會產生「鏈」：同一真實活動可能先後以多種語言／多來源出現。契約要求以**鏈記錄**呈現，而非單次配對：

```jsonc
// 範例：R01 §6.2 已驗證的真實合併鏈（2026-11-30）
{
"candidate_id": "auto-berriz-cal-6b07a23690ffb213e402bf5d",
"source_id": "src-berriz-calendar",
"decision": "merged",
"matched_event_id": null,
"match_method": null,
"kept_event_id": "auto-berriz-cal-6b07a23690ffb213e402bf5d",
"supersedes": [
{
"candidate_id": "auto-berriz-2884",
"source_id": "src-berriz-notices",
"decision": "dropped-token-clash",
"matched_event_id": "auto-berriz-cal-6b07a23690ffb213e402bf5d",
"shared_tokens": ["squad", "renegade", "listening"],
"day_diff": 0
}
]
}
```

> 註：上例為**示意重建**（以 R01 §6.2 的已驗證歷史：`92b852c` 出現 `auto-berriz-2884`，`47a5a25` 改為 `auto-berriz-cal-…`，同一活動的公告版與日曆版被合併），`shared_tokens` 為示意值，非當時實際判定值。正式實作時須記錄真實判定值。

**鏈的語義**：`kept_event_id` 是該真實活動在 `events.json` 中的現行 id；`supersedes` 列出歷次被其合併／取代的候選 id。人工檔事件若吸收自動候選，亦同法記錄（`matched_event_id` 為人工事件 id）。鏈的保留期限與儲存位置見 §6.2（建議只保留最近 N 次運行的完整鏈，歷史鏈以 git 歷史追溯）。

### 5.4 完整範例：一次運行的監測記錄（示意）

以下為**示意範例**（非真實運行數據；數值為編造，僅示範格式與欄位用法）：

```json
{
"schema_version": "1.0",
"run": {
"run_id": 47307193127,
"run_number": 29,
"workflow": "update-events.yml",
"head_sha": "fc47335",
"trigger_event": "schedule",
"scheduled_for": "2026-12-04T09:00:00Z",
"started_at": "2026-12-04T09:30:42Z",
"ended_at": "2026-12-04T09:30:59Z",
"trigger_delay_seconds": 1842,
"conclusion": "success",
"display_conclusion": "success-with-degradation",
"failed_step": null,
"events_total": 148,
"events_curated": 147,
"events_auto_merged": 1,
"events_json_updated_at": "2026-12-04T09:30:54.151Z",
"commit_sha": "21fc59a"
},
"sources": [
{
"source_id": "src-x",
"status": "not-configured",
"attempted_at": null,
"finished_at": null,
"latency_ms": null,
"http_status": null,
"error_category": null,
"error_code": null,
"error_message": null,
"skip_reason": "no-token",
"raw_count": 0,
"candidate_count": 0,
"candidates_dropped_by_filter": 0,
"merged_count": 0,
"deduped_count": 0,
"detail_failures": 0,
"last_success_at": null,
"consecutive_failures": 0,
"notes": "未設 X_BEARER_TOKEN，依設計跳過"
},
{
"source_id": "src-berriz-notices",
"status": "no-new",
"attempted_at": "2026-12-04T09:30:53Z",
"finished_at": "2026-12-04T09:30:54Z",
"latency_ms": 812,
"http_status": 200,
"error_category": null,
"error_code": null,
"error_message": null,
"skip_reason": null,
"raw_count": 10,
"candidate_count": 0,
"candidates_dropped_by_filter": 10,
"merged_count": 0,
"deduped_count": 0,
"detail_failures": 0,
"last_success_at": "2026-11-30T16:08:28Z",
"consecutive_failures": 0,
"notes": "最新 10 條皆無行程日期或無關鍵詞"
},
{
"source_id": "src-berriz-calendar",
"status": "degraded",
"attempted_at": "2026-12-04T09:30:53Z",
"finished_at": "2026-12-04T09:30:54Z",
"latency_ms": 940,
"http_status": 200,
"error_category": "partial-failure",
"error_code": null,
"error_message": "1 of 2 months failed: 2027-01 calendar request timeout",
"skip_reason": null,
"raw_count": 18,
"candidate_count": 1,
"candidates_dropped_by_filter": 17,
"merged_count": 0,
"deduped_count": 1,
"detail_failures": 1,
"last_success_at": "2026-12-04T09:30:54Z",
"consecutive_failures": 0,
"notes": "當月成功、下月逾時；1 條候選與既有事件 tokenClash 去重"
}
],
"dedup": [
{
"candidate_id": "auto-berriz-cal-6b07a23690ffb213e402bf5d",
"source_id": "src-berriz-calendar",
"decision": "dropped-token-clash",
"matched_event_id": "auto-berriz-cal-6b07a23690ffb213e402bf5d",
"match_method": "token-clash",
"shared_tokens": ["renegade", "squad"],
"day_diff": 0,
"platform_check": "not-applicable",
"kept_event_id": "auto-berriz-cal-6b07a23690ffb213e402bf5d"
}
],
"freshness": {
"computed_at": "2026-12-04T09:30:59Z",
"sources": {
"src-berriz-notices": {
"age_seconds": 345306,
"level": "critical",
"last_success_at": "2026-11-30T16:08:28Z"
},
"src-berriz-calendar": {
"age_seconds": 5,
"level": "fresh",
"last_success_at": "2026-12-04T09:30:54Z"
}
}
}
}
```

> 範例中 `sources` 僅列 3 個來源作示範；正式記錄須含全部 7 個來源（`minItems: 7`）。`src-berriz-notices` 的 `last_success_at` 為示意值（R01 僅能確認 2026-11-30 16:08 有公告條目出現，之後每次運行是否成功回傳屬 UNVERIFIED；見 §8）。

---

## 6. 資料新鮮度定義、閾值與告警

### 6.1 兩個新鮮度：運行新鮮度 vs 來源新鮮度（必須區分）

| 概念 | 定義 | 錨點 | 用途 |
|---|---|---|---|
| 運行新鮮度（run freshness） | 現在 − 上次成功運行的 `ended_at` | `events.json` 的 `updatedAt` | 回答「網站數據多久沒更新」；受 B1 排程稀疏直接影響 |
| 來源新鮮度（source freshness） | 現在 − 該來源的 `last_success_at` | 來源嘗試記錄的 `last_success_at` | 回答「某來源多久沒成功回傳數據」；即使運行正常，某來源也可能已靜默失敗多日 |

現況只有運行新鮮度（`updatedAt`），沒有來源新鮮度；這正是 R01 無法判斷「Berriz 公告是否靜默失敗」的原因。本契約要求兩者**並列展示**，網站不得只顯示 `updatedAt` 就宣稱「數據新鮮」。

### 6.2 新鮮度等級與閾值（候選方案，須在 Coding 審查時確認）

以**設計抓取頻率每小時一次**為基準（現況 cron `0 * * * *`；若採 B1 方案 D 降頻，閾值須同步調整）：

| 等級 | 定義（`age_seconds`＝現在 − `last_success_at`） | 含義 | 展示建議 |
|---|---|---|---|
| `fresh` | ≤ 2 小時（7,200 秒） | 在設計頻率＋容差內成功過 | 綠色／正常 |
| `stale` | ＞2 小時且 ≤ 24 小時（86,400 秒） | 超過容差，未達嚴重 | 黃色／提醒 |
| `critical` | ＞24 小時 | 超過一日未成功回傳 | 紅色／須人工介入 |
| `unknown` | `last_success_at` 為 null（從未成功） | 無成功基線 | 灰色／未驗證 |

**閾值設定理由**：2 小時容差＝設計間隔 1 小時＋1 小時排程延遲／丟棄緩衝（B1 實測延遲 30–53 分鐘，單次丟棄即間隔 2 小時）；24 小時為「一日無新數據」的營運關注線。閾值為**候選方案**，須在 Coding 審查時確認；若 B1 方案 D（每 6 小時）被採納，`fresh` 閾值應改為 ≤12 小時、`stale` ≤48 小時，否則監測將長期誤報。

**特殊規則**：

- `not-configured`／`disabled` 的來源不參與新鮮度告警（其 `last_success_at` 凍結，`level` 記 `unknown` 並附註原因，不得記 `critical`）。
- `skipped`（如 IG 未到間隔）的運行不更新 `last_success_at`，亦不使新鮮度惡化（年齡計算以最後成功為準，與嘗試次數無關）。
- **疑似靜默失敗規則**：某來源連續 5 次運行皆為 `no-new` 且 `raw_count = 0`（來源回傳空集合），或連續 10 次 `no-new` 且 `candidate_count = 0`，監測應標註 `suspected-silent-failure: true`（附於 `notes` 或獨立旗標），提示人工以認證日誌或來源端核對。此規則為啟發式，不作失敗判定。

### 6.3 告警規則（設計建議，告警通道待決策）

| # | 條件 | 等級 | 說明 |
|---|---|---|---|
| AL-1 | 任一已啟用來源 `consecutive_failures ≥ 3` | 高 | 連續 3 次嘗試失敗；須人工檢查來源端或憑證 |
| AL-2 | 任一已啟用來源新鮮度 `critical`（＞24 小時未成功） | 高 | 即使運行正常，來源已一日無數據 |
| AL-3 | 運行新鮮度 ＞12 小時（無成功運行） | 高 | 觸發層失效（排程丟棄或 workflow 失敗）；對應 B1 驗收「最大間隔 ≤12 小時」 |
| AL-4 | 任一來源 `degraded` 連續 3 次 | 中 | 部分失敗成常態，須檢查子請求（例如公告詳情、單月日曆） |
| AL-5 | `display_conclusion = success-with-degradation` 連續 3 次運行 | 中 | 系統帶病運行，須排期處理 |
| AL-6 | 疑似靜默失敗（§6.2 特殊規則） | 低 | 提示人工核對，非故障判定 |

告警通道**本輪不指定**（候選方案，見 §7 待決策事項 D-12）：選項包括 UptimeRobot heartbeat（dead-man's switch，見 §6.4）、GitHub Issue 自動建立（須 workflow 寫入權限）、電子郵件（須發信服務，現況無）。**禁止**以「在網站上顯示紅字」作為唯一告警（使用者不一定每天看網站）。

### 6.4 觸發監測（排程丟棄的可觀測性）

監測檔只能記錄「已發生的運行」；排程被丟棄的時段**沒有運行記錄**，故須以「缺席」推斷：

- **方法一（檔內）**：每次運行記錄 `scheduled_for`；讀取監測檔者以 cron 表達式推算預期時段，對照實際運行記錄，缺席時段即為丟棄或未觸發。此方法不須新基礎設施，但須讀取者自行計算。
- **方法二（獨立心跳，推薦）**：workflow 最後一步在成功後 ping 一個 UptimeRobot heartbeat monitor（免費方案：50 個 monitor、每 5 分鐘檢查、含 heartbeat 類型；見 B1 §5.7）。Heartbeat 預期每小時到達一次；逾時未到即告警。此為**獨立於 GitHub 的交叉檢查**：即使 workflow 完全停止、監測檔停止更新，心跳仍能告警。Heartbeat URL 為敏感值（知道 URL 即可偽造心跳），**不得寫入公開 repo**，須以 GitHub Secret 存放（見 §7 D-13）。
- **方法三（外部量測）**：定期以 Runs API 核對 `total_count` 與最新 run 時間（R01 的方法）。適合作研究核查，不適合作日常監測（未認證 API 每小時 60 次且與出口 IP 共用，R01 §8.3 已遇限流）。

本契約要求方法一為**必備**（監測檔須含 `scheduled_for` 使缺席可計算），方法二為**推薦**（Coding 審查決策），方法三為研究核查手段。

---

## 7. 儲存位置建議（研究設計，不實作）

### 7.1 選項比較

| 選項 | 做法 | 優點 | 缺點 | 建議 |
|---|---|---|---|---|
| **S-1：repo 內監測檔（推薦）** | `data/monitoring.json`（最新 N 次運行的滾動記錄）＋每次運行以同一提交推送；完整歷史以 git 歷史追溯 | 零新基礎設施、零成本、公開透明（與 `events.json` 同為公開數據）、與數據同一提交、讀取不須認證 | 公開 repo 意味監測數據公開（錯誤訊息須脫敏，見 §4.3）；檔案會隨運行增長（須滾動截斷，見 §7.2）；每次運行多一次寫檔＋提交內容 | **主方案** |
| S-2：Actions Artifact | 每次運行以 `actions/upload-artifact` 上傳監測 JSON | 不污染 repo、不公開細節 | 保留預設 90 天、須認證下載、無法以公開連結讀取、與 `events.json` 脫鉤 | 不推薦為主方案；可作 S-1 的補充（存完整去重鏈） |
| S-3：Workflow Summary／Job 日誌 | 以 `$GITHUB_STEP_SUMMARY` 寫摘要、日誌印結構化 JSON | 零新檔案、GitHub 原生 | 日誌保留 90 天、須認證、無法程式化讀取歷史、不適合作網站展示 | 僅作除錯補充，不得為唯一監測 |
| S-4：外部免費 store（如 UptimeRobot／Cloudflare KV） | 監測數據寫入第三方免費服務 | 可告警、可視化 | 免費額度有限（KV 寫入每日 1,000 次）、新增依賴與憑證、數據不在 repo 內 | 不推薦；UptimeRobot 只作心跳（§6.4），不存監測數據 |
| S-5：Supabase／資料庫 | 寫入現有 Supabase 專案 | 可查詢、可告警 | 正式資料庫操作須授權（本輪禁止）、新增寫入路徑、與「靜態站＋GitHub Actions」架構不符 | 不推薦；超出本研究範圍，且正式遠端操作未批准 |

### 7.2 S-1 的檔案設計（推薦方案細節）

- **檔案**：`data/monitoring.json`（新檔，Coding 審查批准後才建立；本輪不建立）。
- **內容**：最近 **30 次運行**的完整記錄（運行＋7 來源＋去重鏈），加上**跨運行累積計數器**（各來源 `last_success_at`、`consecutive_failures`、`total_runs`、`total_failures`）。30 次約覆蓋現況 6–26 小時間隔下的 1–2 週；超過 30 次的舊記錄以 git 歷史追溯（每次提交皆為快照）。
- **大小預算**：單次運行記錄約 3–6 KB（含 7 來源＋去重鏈），30 次約 90–180 KB；`events.json` 現約數百 KB，監測檔量級相當，不構成推送負擔。去重鏈若過大，可只保留最近 10 次運行的完整鏈，更舊者只保留計數（`deduped_total`）。
- **寫入時機**：`fetch-events.mjs` 寫入 `events.json` 後、提交步驟前，由同一 job 寫入；寫入失敗**不得**使本次運行失敗（監測失效不應拖垮數據更新），但須以 `warn` 記錄並使 `display_conclusion` 標註監測缺失（可選欄位 `monitoring_write_ok: false`）。
- **公開性提醒**：`data/monitoring.json` 將隨 repo 公開；`error_message` 脫敏規則（§4.3）為強制要求；`run_id`／`head_sha`／`commit_sha` 皆為已公開資訊，無額外洩漏。
- **網站展示（可選，Coding 審查決策）**：前端可讀取 `monitoring.json` 展示「各來源狀態／最後成功時間／上次更新時間」，取代現況只顯示 `updatedAt` 的做法；展示文案須誠實（例如「Berriz 公告：上次成功 2026-11-30，狀態待確認」），不得以綠燈掩蓋 `no-new` 與 `failed` 的區別。

### 7.3 與 `state.json` 的關係

現況 `data/state.json` 存 X／IG 的續拉狀態（`xSinceId`、`igLastCheck`），隨倉庫提交。監測檔**不取代** `state.json`（狀態是續拉用的操作數據，監測是可觀測性數據），兩者職責分離：

| 檔案 | 職責 | 寫入者 | 讀取者 |
|---|---|---|---|
| `state.json`（現況） | 續拉狀態（X `since_id`、IG 上次檢查時間） | `fetch-events.mjs` | 下次運行的採集器 |
| `monitoring.json`（本契約新增，待批准） | 來源級監測＋provenance | 同一 job（同一提交） | 人工、網站前端、B1 驗收量測 |
| `events.json`（現況） | 合併後的行程數據 | `fetch-events.mjs` | 網站前端 |

R01 發現 `state.json` 的 `xSinceId`／`igLastCheck` 皆為 `null`（自始未寫入），此為現況缺陷，與監測無關；監測上線時應順帶核查 `state.json` 寫入是否正常（列為 Coding 審查待確認事項，見 §8 D-15），但**不得**在本研究中擅自修改。

---

## 8. 與 Berriz 合規的關係及殘留 UNVERIFIED 項

### 8.1 監測本身的合規影響

- 監測**不增加**對 Berriz 的請求量（只記錄既有請求的結果），亦不改變請求內容；合規風險等級與現況相同。
- 監測**有助於**合規決策：D-B-01（維持／限制／停用）須以「Berriz 兩來源實際成功／失敗／請求量」為依據，現況無此數據；監測上線後，決策者可據 `last_success_at`、`consecutive_failures`、`raw_count` 趨勢判斷來源健康度，而非憑印象。
- 若 D-B-01 決定停用 Berriz，監測契約已預留 `disabled` 狀態（§3.1）與 `skip_reason: disabled-by-decision`（§4.2），停用後的監測記錄將明確顯示「停用中」，而非誤報為失敗。
- **禁止**以監測為名擴大採集：監測不得新增對 Berriz 的探測請求（例如為量測延遲而單獨呼叫日曆端點）；監測數據只取自正式採集運行的副產品。

### 8.2 殘留 UNVERIFIED 項（本契約無法消除，須後續核查）

| # | 事項 | 說明 |
|---|---|---|
| U-1 | Berriz 公告／日曆各自的歷史成功／失敗次數 | 唯一證據在須認證的 job 日誌中（R01 §6.3）；監測上線前無法回補歷史，只能自上線日起累積 |
| U-2 | Berriz 公告零新增的三種可能（無新公告／皆去重／靜默失敗） | 監測上線後可以 `raw_count`／`candidate_count`／`deduped_count` 區分後兩者；「無新公告」仍須以 Berriz 官方頁面人工核對 |
| U-3 | Berriz 公告窗口漏收是否已發生 | 窗口固定 10 條；歷史漏收無法以監測回補，只能以人工檔與官方公告對照核查（屬 R02 溯源工作，非本契約範圍） |
| U-4 | `state.json` 的 X／IG 續拉狀態為何自始為 null | R01 §6.2 已記錄；與監測無關，列為 Coding 審查待確認（§9 D-15） |
| U-5 | GitHub 排程丟棄的歷史時段清單 | 可由 Runs API＋cron 推算（B1 方法），但 2026-11-28 之前的無數據；監測上線後以 `scheduled_for` 缺席自動記錄 |

---

## 9. Coding 另審時須決策的事項清單

| # | 事項 | 選項／備註 |
|---|---|---|
| D-1 | 監測檔位置與檔名 | 推薦 S-1（`data/monitoring.json`）；是否同時保留 Artifact 備份（S-2 作補充） |
| D-2 | 滾動保留筆數 | 推薦最近 30 次運行；去重鏈是否只保留最近 10 次完整鏈 |
| D-3 | 新鮮度閾值 | 推薦 `fresh ≤2h`／`stale ≤24h`／`critical ＞24h`（§6.2）；若採 B1 方案 D 降頻，須同步調整 |
| D-4 | 告警閾值 | 推薦連續失敗 ≥3 次（AL-1）；疑似靜默失敗規則（連續 5 次 `raw_count=0`／連續 10 次 `candidate_count=0`）是否採納 |
| D-5 | 告警通道 | 未指定；選項：UptimeRobot heartbeat（推薦，見 §6.4）、GitHub Issue 自動建立、電子郵件（須發信服務）；**禁止**只以網站紅字作唯一告警 |
| D-6 | 網站展示範圍 | 前端是否讀取 `monitoring.json` 展示各來源狀態；展示文案須誠實，不得以綠燈掩蓋 `no-new`／`failed` 區別 |
| D-7 | 錯誤訊息脫敏規則 | §4.3 的脫敏要求是否足夠；是否須人工審查首批監測記錄確認無憑證外洩 |
| D-8 | `display_conclusion` 的展示位置 | 網站／監測檔是否並列展示 `conclusion`（GitHub 原義）與 `display_conclusion`（契約展示用） |
| D-9 | Schema 版本管理 | `schema_version` 升級流程；破壞性變更是否改檔名 |
| D-10 | 監測寫入失敗的處理 | 推薦：寫入失敗不使運行失敗，但標註 `monitoring_write_ok: false`；是否接受監測缺失的運行 |
| D-11 | 來源增減流程 | 新增第 8 個來源時，`source_id` 命名、`minItems`、Schema enum 的同步更新流程；舊 ID 不得改名（須 `supersedes`） |
| D-12 | 歷史回補 | 監測上線前的歷史成功／失敗是否回補（本研究建議不回補，自上線日起累積；U-1／U-2 列為 UNVERIFIED） |
| D-13 | Heartbeat URL 存放 | UptimeRobot heartbeat URL 須以 GitHub Secret 存放，不得寫入公開 repo；誰持有 UptimeRobot 帳號、誰收告警 |
| D-14 | B1 驗收的量測責任 | B1 §7.1 的 14 天觀察期由誰執行、量測方法（監測檔＋Runs API 交叉核對）是否接受 |
| D-15 | `state.json` 寫入異常的順帶核查 | R01 發現 `xSinceId`／`igLastCheck` 自始為 null；監測上線時是否一併核查（不屬本契約範圍，僅列為待確認） |
| D-16 | Berriz 停用時的監測行為 | 若 D-B-01 決定停用，兩來源記 `disabled`；監測檔是否保留其歷史 `last_success_at`（推薦保留，凍結不更新） |

---

## 10. 驗收標準（監測契約本身）

本契約的驗收在 Coding 實作後執行；以下為**設計驗收標準**（供 Coding 審查時確認）：

| # | 驗收項 | 標準 |
|---|---|---|
| A-1 | 每次運行皆產出監測記錄 | 連續 7 天內，每次成功運行的提交皆含更新後的 `monitoring.json`，且 `run_id` 與 Actions 頁面一致 |
| A-2 | 7 個來源皆有嘗試記錄 | 監測記錄的 `sources` 陣列每次皆含 7 筆（含 `not-configured`／`disabled` 者），無缺筆 |
| A-3 | `no-new` 與 `failed` 可區分 | 人工構造測試：來源請求失敗時記 `failed`（附 `error_category`）；請求成功但零候選時記 `no-new`（附漏斗數字）；兩者不得混淆 |
| A-4 | 去重關係可追溯 | 任一自動候選皆可在 `dedup[]` 查到去向；tokenClash 判定附 `shared_tokens` 與 `day_diff` |
| A-5 | 新鮮度正確 | `last_success_at` 只在來源成功回傳時更新；`age_seconds` 與 `level` 計算正確；`not-configured`／`disabled` 來源不誤報 `critical` |
| A-6 | 脫敏 | 監測記錄全文不得含 token／key／cookie／完整標頭；以關鍵字掃描驗證 |
| A-7 | 觸發缺席可計算 | 以監測檔的 `scheduled_for` 可推算預期時段缺席數，與 Runs API 核對一致 |
| A-8 | 網站誠實展示（如實作 D-6） | 網站展示的來源狀態與監測檔一致；不得以「job 成功」掩蓋來源 `failed`／`degraded` |

---

## 11. 研究方法與證據清單

- 唯讀 clone 檔案：`scripts/fetch-events.mjs`（全文 884 行；來源清單 L1–70、Berriz 公告 L592–725、日曆 L653–725、去重 L730–884、`main()` L840–884）、`.github/workflows/update-events.yml`（全文）、`data/state.json`、`data/events.json`（結構抽查）。
- R01 報告 `R-BERRIZ-01-actions-核查.md`：29 次 runs 全表、warn-and-skip 核查（§6.1）、Berriz 數據面分析（§6.2）、每來源成敗 UNVERIFIED（§6.3）。
- B1 文件 `R-BERRIZ-R02-B1-排程稀疏研究.md`：官方排程條文、觸發率數據、改善方案比較、驗收標準。
- Berriz 條款定性沿用 R07-05／R08-03／R-BERRIZ-03（現行版生效日 2026-11-24；本輪未重讀條款原文）。
- 未執行事項：未寫正式程式、未改正式檔案、未觸發 Actions、未建立監測檔、未探測 Berriz 端點、未聯繫任何服務商。

---

*本文件為獨立研究設計，不構成法律意見；候選方案與閾值皆須批准後才可實作；Coding 另審。*

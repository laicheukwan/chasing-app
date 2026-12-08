# CHASING｜SRC-MULTI-ARTIST R02 變更說明（R02-CHANGES）

- 任務 ID：CHASING-SRC-MULTI-ARTIST-R02
- 研究日期：2026-12-08
- 研究分支：research/data-sources
- R01 固定提交：`e84bb08944dadbcf7b5089245be4ae6f373dd4f0`（父提交 `f060a5729a21463e0cccd4eef8bce9eed018d639`）
- R02 目錄：`docs/research/2026-12-08-R02/`
- 狀態：RESEARCHED / PENDING REVIEW（未批准，僅供 PM 獨立核查）
- 原則：R01 原文永久保留於 `docs/research/2026-12-08/`，禁止覆蓋；R02 只改動以下四項指定內容，其餘章節與 R01 原文逐字相同（以本文件附錄的完整 Unified Diff 為準）。

## 變更總覽

| 項 | 修正 | 涉及檔案 | 改動處數 |
|---|---|---|---|
| R02-01 | Ticketmaster 欄位映射：`sales` 為售票窗口，非參與截止 | 主回報、SRC-B | 主回報 2 處、SRC-B 2 處（含新增 2 段） |
| R02-02 | JYP Schedule 身份識別：Schedule 無事件級 ID，日期不得充當 `source_record_id` | 主回報、SRC-A | 主回報 2 處、SRC-A 5 處（含新增 2 段） |
| R02-03 | aespa 延期證據：三份公告區分，串流延期不得推斷線下延期 | 主回報、SRC-A | 主回報 3 處、SRC-A 5 處（含新增 1 段） |
| R02-04 | SRC-C U-1 存取描述：chasing-app 為公開 repo，403 為 API 限流 | 主回報、SRC-C | 主回報 1 處、SRC-C 7 處 |
| 通用 | 每檔文首加 R02 修訂聲明 block | 四檔 | 各 1 處 |

## R02-01｜Ticketmaster 欄位映射

官方依據：Ticketmaster Discovery API v2 官方文件（https://developer.ticketmaster.com/products-and-docs/apis/discovery-api/v2/ ，2026-12-08 核查，全文 11,155 行）——`sales.public.startDateTime` 為 "Public sale's start dates"（公開售票開始）、`sales.public.endDateTime` 為 "Public sale's end dates"（公開售票結束）、`sales.presales[]` 各項 `startDateTime`／`endDateTime` 為 "Presale's start/end dates"（預售開始／結束）；範例回應 `sales.public.startDateTime` "2015-10-02T11:00:00Z"、`endDateTime` "2016-03-06T23:00:00Z"。

規則：`participation_deadline_utc` 只接受獨立報名或抽選截止證據；沒有證據時保留 null；不得把售票結束時間冒充參與截止時間。

### 主回報 §4.2（`participation_deadline_utc` 列，Ticketmaster 欄）

- R01 原文：`sales 起訖（結構化）`
- R02 修正：`null（無獨立報名／抽選截止證據；`sales` 為售票窗口，不得冒充參與截止，見 R02-01）`

### 主回報 §4.2「核心缺口」句

- R01 原文：「除 Ticketmaster 外，沒有任何來源提供結構化的取消／延期狀態、票務狀態或參與截止時間；全部須以公告文本比對或人工檔補錄識別……」
- R02 修正：「沒有任何來源提供結構化的參與截止時間（Ticketmaster 的 `sales`／`presales` 為售票窗口，非參與截止，見 R02-01）；除 Ticketmaster `status`（未實測）外，沒有任何來源提供結構化的取消／延期狀態；票務狀態除 Ticketmaster 售票窗口外，全部須以公告文本比對或人工檔補錄識別……」

### SRC-B §1.6.2（新增「欄位語義」段）

- R02 新增一段，載明官方文件對 `sales.public.*` 與 `sales.presales[].*` 的定義原文、三者皆為售票窗口、範例回應值。

### SRC-B §2.2 Ticketmaster「欄位」段

- R01 原文：`sales`／`presales`（開售／預售起訖）
- R02 修正：`sales`／`presales`（售票窗口：公開售票／預售起訖，**不是**參與截止時間）
- R02 新增「欄位映射修正（R02-01）」段，載明四個欄位的中文映射、`participation_deadline_utc` 的 null 規則，並指明 R01 主回報 §4.2「sales 起訖（結構化）」為錯誤。

## R02-02｜JYP Schedule 身份識別

核查證據（2026-12-08）：

- Stray Kids Mobile Schedule（https://straykids.jype.com/Mobile/Schedule ，與 TWICE 頁同一 JYP 模板）：文字提取僅得月曆骨架與圖例，無事件標題／時間／連結／ID；可觀察層無事件級穩定 ID。
- TWICE Schedule 頁（https://twice.jype.com/schedule ）：R01 記錄與本輪重核一致（2026 年 12 月月曆骨架、圖例 T／E／A／R／S、「14 THURSDAY」、同一 CloudFront 行程圖片 2026/11/20 時間戳）。
- NoticeNumber 獨立再驗：官方 TWICE Notice 列表頁（https://twice.jype.com/notice?PgIndex=2 ）返回 `1441 TWICE 11TH ANNIVERSARY POP-UP STORE <TWICE THE THRILL> 2026-10-07`、`1440 同標題 2026-10-05`，與 R01 記錄一致。

規則：NoticeNumber 僅適用 Notice 公告；Schedule 無事件級 ID，`source_record_id` 保留 null；日期不得直接充當 `source_record_id`；衍生去重指紋與原生來源 ID 必須分開描述。

### 主回報 §2.1（JYP 官網 Schedule＋Notice 列，「穩定 ID」欄）

- R01 原文：`NoticeNumber（1440／1441 等）`
- R02 修正：`NoticeNumber（1440／1441 等，僅 Notice 公告；Schedule 無事件級 ID，見 R02-02）`

### 主回報 §4.2（`source_record_id` 列，JYP 官網欄）

- R01 原文：`NoticeNumber／Schedule 日期`
- R02 修正：`NoticeNumber（僅 Notice 公告）；Schedule 無事件級 ID，填 null（日期不得充當 source_record_id，見 R02-02）`

### SRC-A §3.3.1（Notice 頁實證段）

- R02 附加再驗註記：2026-12-08 以官方 Notice 列表頁 `twice.jype.com/notice?PgIndex=2` 獨立核實，1441／1440 及日期與本段一致。

### SRC-A §3.3.1（「是否提供穩定 ID」段）

- R01 原文：「**是**。Notice 有穩定編號……；Schedule 月份以圖片承載，無事件級 ID。」
- R02 修正：「**是（僅 Notice）**。……」並新增 R02 規則段（Schedule `source_record_id` 填 null、日期不得充當 ID、去重指紋與原生 ID 分開）及 Stray Kids Mobile Schedule 核查結果。

### SRC-A §9 U-A-02

- R02 補充 Stray Kids 同模板核查結果；事件內容仍須 live browser 實測，本項維持 UNVERIFIED。

### SRC-A §11.1（來源清單）

- R02 新增 Stray Kids Mobile Schedule 頁一行（含核查結果摘要與 URL）。

## R02-03｜aespa 延期證據

三份官方公告全文重讀（2026-12-08）：

| # | 公告 | 內容（要點） | 是否涉延期 |
|---|---|---|---|
| ① | 線下活動 https://weverse.io/aespa/notice/40306（見面會 Open Announcement） | 2026-11-28（六）18:00／11-29（日）16:00 KST，高麗大學華汀 Tiger Dome，指定席 ₩121,000，Melon Ticket Global；粉絲會預售驗證期 10/22–10/27（韓國）／10/22–10/28（全球），預售 10/27／10/28 20:00 KST，一般售票 10/29 20:00 KST | 全文無延期內容 |
| ② | 入場及售票 https://weverse.io/aespa/notice/40307 | 同場次資訊，Melon prodId=`214159`（KR／EN／CN／JP 連結） | 無延期內容 |
| ③ | 線上延遲串流 https://shop.weverse.io/en/shop/JPY/artists/133/notices/15201（Weverse Shop，2026-11-30） | 僅延遲串流原定 12/1 08:00 KST 因影片渲染問題改至 12/5 08:00 KST（12/4 15:00 PST／18:00 EST），觀看連結 `concerts.weverse.io/events/MY_BOGOSIPDA_AE_GA`；全文只談串流 | 僅串流改期 |

結論：11/28–29 線下見面會已舉行（Star News 2026-11-30 報導）；12/1→12/5 改期僅適用線上延遲串流；**不得以串流延期公告推斷線下活動延期**。R01 的 C-09 描述本身準確（延播 12/1→12/5），R02 是加限定語、防止誤讀，不是推翻 R01。

### 主回報 §2.1（Weverse 公告列，「取消／變更識別」欄）

- R01 原文：`**有官方延期公告實證**（延播 12/1→12/5）`
- R02 修正：`**有官方延期公告實證**（**線上延遲串流**延播 12/1→12/5；線下場次不受影響，見 R02-03）`

### 主回報 §4.2（`status` 列，Weverse 公告欄）

- R01 原文：`無結構化欄位；**有延期公告實證**`
- R02 修正：`無結構化欄位；**有線上延遲串流延播公告實證**（12/1→12/5，僅適用線上串流，不適用線下場次，見 R02-03）`

### 主回報 §7 R-7

- R01 原文：「Weverse 僅有延期公告實證」
- R02 修正：「Weverse 僅有線上延遲串流延播公告實證（12/1→12/5，不適用線下場次，見 R02-03）」

### SRC-A §1.2 C-09（影響欄）

- R02 附加限定：「（R02 限定：此延期僅適用線上延遲串流，**不得**以此推斷 11/28–29 線下見面會延期；見 R02-03）」

### SRC-A §3.2.1（「活動取消及變更識別能力」段）

- R02 附加限定句，並新增「R02-03 三份公告對照」段（40306／40307／15201 逐份要點＋結論）。

### SRC-A §5.1（Weverse 公告列，備註欄）

- R01 原文：「延期公告實證新增」
- R02 修正：「線上延遲串流延播公告實證新增（12/1→12/5；不適用線下場次，見 R02-03）」

### SRC-A §6（Weverse 公告列）

- R01 原文：「**有官方延期公告實證**（本輪新增）」／「新公告，標題含 "Postponement"（延播 12/1→12/5 實證）」
- R02 修正：兩處皆加「僅線上延遲串流」限定，變更發布方式欄加「線下場次不受影響」。

## R02-04｜SRC-C U-1 存取描述

修正要點：

- `laicheukwan/chasing-app` 為**公開 repo**，不是私人 repo。
- R01 固定提交 `e84bb089` 的 DECISIONS.md 可經 `raw.githubusercontent.com` 免登入直接讀取（全文 916 行；D84–D112 位於 L842–916，R02 已讀回全文）。
- R01 所稱「未認證存取回 403」實為未認證 GitHub API 的限流回應（共享 NAT IP 額度耗盡，Berriz R02 A2 已證），不是 repo 私有信號。
- 須區分兩個 repo：公開的是 chasing-app；私人的是證據倉 `laicheukwan/chasing-evidence`。
- 本地 clone 過舊（HEAD `d6b4188`，DECISIONS.md 僅 D001–D016、無 `docs/research/2026-12-05/`）是本地副本狀態，不代表遠端不可讀；SRC-C §0.2 U-2（Codex DATA-02／03 未能讀取）的原因是本地 clone 過舊，R02 未改其結論，只在相關處加註區分。
- D11 相關原文已讀回：DECISIONS.md L597「HQ-PM-D11 繼續凍結，F-14 正式身份契約不得實作」；L676「HQ-PM-D11：V0.2 採 A 過渡，保留現有 evt:／standalone:；V0.3 以 C 結構化欄位為方向，正式契約另審」；L913「D11 正式契約凍結」；L574 提及「F-14 結構化欄位或前綴選擇（HQ-PM-D11）尚未批准」。

### 主回報 §9（C 路 UNVERIFIED 彙總）

- R01 原文：「研究分支 HEAD／DECISIONS.md 原文（私人 repo，無認證存取）；D11 凍結原文與範圍；……」
- R02 修正：「研究分支 HEAD／DECISIONS.md 原文（R02 已結案：`laicheukwan/chasing-app` 為公開 repo，固定提交 `e84bb089` 的 DECISIONS.md 可免登入讀取，D84–D112 已讀回）；D11 凍結原文與範圍（R02 已結案：原文可公開讀取）；……」並在句首加「R02 已修正其中 2 項，見 R02-04」。

### SRC-C 基準 commit 行

- R01 原文：「任務提供；本機唯讀管道無法獨立複核」
- R02 修正：「任務提供；**R02 已複核**：R01 固定提交 `e84bb089` 經公開管道讀取，見 §0.2 修正」

### SRC-C §0.1（chasing-app clone 列）

- R02 附加：「（本地 clone 過舊，不代表遠端不可讀；見 §0.2 R02 修正）」

### SRC-C §0.2（研究分支 HEAD 列）

- R01 原文：「該 repo 為私人 repo（R-BERRIZ-R02-B1 §0.1 已驗證：未認證存取回 403）；本機無認證存取，本輪**未能獨立複核**該 HEAD 與 DECISIONS.md D01–D112 原文。……」
- R02 修正：全文改寫為公開 repo 說明＋916 行／D84–D112 位置＋403 真因（未認證 API 限流）＋「以固定提交讀回原文為準」。

### SRC-C §0.2（D11 凍結列）

- R01 原文：「任務書給定「D11 凍結」；研究分支 DECISIONS.md 未能讀取，D11 原文與凍結範圍本輪**未能獨立核實**。……」
- R02 修正：全文改寫為「研究分支 DECISIONS.md 可公開讀取；D11 相關原文已讀回（引 L597／L676／L913）」，保守解釋維持不變。

### SRC-C §5.1（D11 凍結列）

- R01 原文：「任務給定；原文未能獨立核實（§0.2）。……」／來源「任務書」
- R02 修正：「**R02 已核實原文**（§0.2）：D11 繼續凍結……」／來源「固定提交 e84bb089 的 DECISIONS.md 公開讀回」

### SRC-C §7 U-1

- R01 原文：「私人 repo，無認證存取；D26 以本地合規回報所引原文為準，D77–D83、D84–D112 以任務書所載為準」
- R02 修正：「**R02 已結案**：`laicheukwan/chasing-app` 為公開 repo；固定提交 `e84bb089` 的 DECISIONS.md 全文 916 行可免登入讀取，D84–D112（L842–916）已讀回；403 實為未認證 API 限流，非私有信號。**須區分**：公開的是 chasing-app；私人的是證據倉 `laicheukwan/chasing-evidence`。」

### SRC-C §7 U-3

- R01 原文：「研究分支 DECISIONS.md 未能讀取；本報告採保守解釋」
- R02 修正：「**R02 已結案**：DECISIONS.md 原文可公開讀取（見 §0.2 修正）；D11 凍結及 V0.2 採 A／V0.3 以 C 為方向已讀回。保守解釋維持不變。」

## 未改動聲明

除上述四項及每檔文首的 R02 修訂聲明 block 外，四檔其餘全部內容與 R01 原文逐字相同；以下附錄的完整 Unified Diff 為證（共 29 處編輯：主回報 9、SRC-A 9、SRC-B 3、SRC-C 8，皆以逐字比對斷言通過後寫入）。

## 附錄：完整 Unified Diff（R01 → R02）

```diff
===================================================================
--- a/docs/research/2026-12-08/CHASING-多藝人活動來源研究-回報.md
+++ b/docs/research/2026-12-08-R02/CHASING-多藝人活動來源研究-回報.md
@@ -1,5 +1,7 @@
 # CHASING｜多藝人活動來源研究回報
 
+> **R02 修訂（2026-12-08，任務 CHASING-SRC-MULTI-ARTIST-R02）**：本文件為 R01 固定提交 `e84bb08944dadbcf7b5089245be4ae6f373dd4f0`（父提交 `f060a57`）的修訂版，僅改動 R02-01～R02-04 四項指定內容（逐項對照見同目錄 `R02-CHANGES.md`）；其餘章節與 R01 原文逐字相同。R01 原文永久保留於 `docs/research/2026-12-08/`，本文件位於 `docs/research/2026-12-08-R02/`。狀態仍為 RESEARCHED / PENDING REVIEW（未批准，僅供 PM 與 Codex 後續決策）。
+
 - 任務 ID：CHASING-SRC-MULTI-ARTIST
 - 研究日期：2026-12-08
 - 研究分支：research/data-sources
@@ -53,10 +55,10 @@
 |---|---|---|---|---|---|---|---|
 | Berriz 公告＋日曆 | IVE | 有（公告每頁 10 條、日曆 API） | 免登入；無公開 API 文件 | communityId=7；公告／日曆 ID | 每小時排程（實測觸發僅約 8%，R02 B1） | 無結構化標記，須公告文本比對 | **C 紅**：維持現況，D26 待決策；403 原因 UNVERIFIED |
 | Starship 官網 | IVE | 無行程頁，僅專輯列表 | 免登入 | 無 | 不適用 | 不適用 | B 黃：公開可讀，無行程可採 |
-| Weverse 公告 | aespa | 有（公告免登入可讀；40306／40307 全文已讀） | 免登入讀；無公開 API | 社區 slug `aespa`；公告 ID 遞增（35057～40307） | 隨官方發布 | **有官方延期公告實證**（延播 12/1→12/5） | B 黃：條款禁機械存取，未批准前不得啟用正式採集 |
+| Weverse 公告 | aespa | 有（公告免登入可讀；40306／40307 全文已讀） | 免登入讀；無公開 API | 社區 slug `aespa`；公告 ID 遞增（35057～40307） | 隨官方發布 | **有官方延期公告實證**（**線上延遲串流**延播 12/1→12/5；線下場次不受影響，見 R02-03） | B 黃：條款禁機械存取，未批准前不得啟用正式採集 |
 | Weverse Shop 公告 | aespa | 有（簽售／中獎／延期／直播票務） | 免登入讀 | 藝人 ID `133` | 隨官方發布 | 有延期公告實證 | B 黃：同 Weverse 條款 |
 | SMTOWN App | aespa | App 內有 SCHEDULE 功能（第三方證據） | 登入／API 皆 UNVERIFIED | — | UNVERIFIED | UNVERIFIED | 灰：未驗證 |
-| JYP 官網 Schedule＋Notice | TWICE | 有（Schedule 月曆、Notice 列表） | 免登入讀 | NoticeNumber（1440／1441 等） | 隨官方發布 | UNVERIFIED（月度圖片，事件無法文字提取） | B 黃：robots.txt 禁 /api/、/_next/，不可作採集入口 |
+| JYP 官網 Schedule＋Notice | TWICE | 有（Schedule 月曆、Notice 列表） | 免登入讀 | NoticeNumber（1440／1441 等，僅 Notice 公告；Schedule 無事件級 ID，見 R02-02） | 隨官方發布 | UNVERIFIED（月度圖片，事件無法文字提取） | B 黃：robots.txt 禁 /api/、/_next/，不可作採集入口 |
 | JYP FANS App | TWICE | 有（公告／事件部分免登入可讀，3 則已驗） | 部分免登入；無公開 API | 社區 slug `twice`；notice/event ID | 隨官方發布 | UNVERIFIED | B 黃：自動化禁令最明確，禁腳本／bot／爬蟲 |
 | 零售商簽售公告 | aespa／TWICE | 有（Withmuu、JYP SHOP、日本零售商） | 報名須購專輯＋登入；中獎名單為個人資訊，不得採集 | 零售商公告板 | 隨零售商發布 | 公告板可回溯（推論） | B 黃：僅公告層可作來源，中獎名單禁採 |
 | 官方 X／YouTube／IG | 三團 | 有（唯一三團通用層） | 免登入讀；API 須 key（現有來源） | 帳號 handle；數字 ID UNVERIFIED | 隨官方發布 | 無結構化標記，須逐條解析 | B 黃：非結構化；X／IG 條款未逐條核對 |
@@ -117,17 +119,17 @@
 | 契約欄位 | Berriz 日曆 | Weverse 公告 | FANS 事件 | JYP 官網 | Ticketmaster Discovery |
 |---|---|---|---|---|---|
 | event_uuid／session_uuid | 須由 CHASING 生成（來源無 UUID） | 須生成 | 須生成 | 須生成 | 須生成（來源 ID 僅作映射） |
-| source_record_id | 日曆事件 ID（auto-berriz-*） | 公告 ID（40306 等） | notice／event ID | NoticeNumber／Schedule 日期 | 事件 ID |
+| source_record_id | 日曆事件 ID（auto-berriz-*） | 公告 ID（40306 等） | notice／event ID | NoticeNumber（僅 Notice 公告）；Schedule 無事件級 ID，填 null（日期不得充當 source_record_id，見 R02-02） | 事件 ID |
 | title／announcement_text | 公告標題＋內文 | 公告標題＋內文（全文可讀） | 公告標題＋內文 | Notice 標題（Schedule 事件標題無法文字提取） | name |
 | starts_at_utc／timezone_iana | startDate（isAllDay=true 時須 KST 換算，RES-006 已證） | 文本日期時間（如 2026-11-28 18:00），須解析＋標註 KST | 文本日期 | 月曆圖片，須人工讀取 | localDate＋時區（結構化） |
 | venue／spot | 日曆地點欄位（若有） | 公告內文 | 公告內文 | Notice 內文 | venue（地址、城市、國家、經緯度、時區） |
 | ticket_status／sales | 無 | Melon prodId（見面會） | 無 | 無 | priceRanges／sales／presales／ticketLimit／購票 url |
-| participation_deadline_utc | 無結構化欄位 | 公告內文（報名截止） | 公告內文 | 公告內文 | sales 起訖（結構化） |
-| status（取消／延期） | 無結構化標記 | 無結構化欄位；**有延期公告實證** | UNVERIFIED | UNVERIFIED | `status` 欄位（未實測） |
+| participation_deadline_utc | 無結構化欄位 | 公告內文（報名截止） | 公告內文 | 公告內文 | null（無獨立報名／抽選截止證據；`sales` 為售票窗口，不得冒充參與截止，見 R02-01） |
+| status（取消／延期） | 無結構化標記 | 無結構化欄位；**有線上延遲串流延播公告實證**（12/1→12/5，僅適用線上串流，不適用線下場次，見 R02-03） | UNVERIFIED | UNVERIFIED | `status` 欄位（未實測） |
 | evidence／credibility | 來源連結＋快照 | 來源連結＋全文快照 | 來源連結 | 來源連結 | 來源連結＋API 回應 |
 | license_note | review_needed（D26 待決策） | review_needed（條款禁機械存取） | review_needed（自動化禁令最明確） | review_needed | 須登記 Affiliate／署名要求（U-3 未結） |
 
-**核心缺口**：除 Ticketmaster 外，沒有任何來源提供結構化的取消／延期狀態、票務狀態或參與截止時間；全部須以公告文本比對或人工檔補錄識別（DATA-02 C04 sidecar 為已設計的補償方案，Coding 另審）。
+**核心缺口（R02 修正）**：沒有任何來源提供結構化的參與截止時間（Ticketmaster 的 `sales`／`presales` 為售票窗口，非參與截止，見 R02-01）；除 Ticketmaster `status`（未實測）外，沒有任何來源提供結構化的取消／延期狀態；票務狀態除 Ticketmaster 售票窗口外，全部須以公告文本比對或人工檔補錄識別（DATA-02 C04 sidecar 為已設計的補償方案，Coding 另審）。
 
 ## 5. 優先接入順序（僅供決策，未批准）
 
@@ -160,7 +162,7 @@
 | R-4 | TWICE 成員經紀約分裂 | 中 | 團體歸 JYP、成員個人約分散（Jihyo→EMITHAUS、Jeongyeon→BARO、Chaeyoung 去向 UNVERIFIED）；成員個人行程來源須按成員拆分，Registry 須登記成員所屬變更 |
 | R-5 | 身份資料錯誤外溢 | 中 | MusicBrainz Event 實測含日期錯誤（aespa SMTOWN LIVE 誤為 2016-01-31）與拆分不一致；成員 MBID／QID 寫入前須逐條複核，否則整批活動歸屬錯 |
 | R-6 | Ticketmaster 條款與覆蓋風險 | 中 | 第 10 條限流／封鎖保留權（定時抓取屬高風險類）；韓／日／港／台覆蓋 UNVERIFIED；`priceRanges` 回傳率、5／秒 vs 2／秒矛盾未解 |
-| R-7 | 取消／變更識別能力缺失 | 中 | 除 Ticketmaster `status`（未實測）外無結構化取消標記；Weverse 僅有延期公告實證；其餘來源皆 UNVERIFIED，須文本比對或人工補錄 |
+| R-7 | 取消／變更識別能力缺失 | 中 | 除 Ticketmaster `status`（未實測）外無結構化取消標記；Weverse 僅有線上延遲串流延播公告實證（12/1→12/5，不適用線下場次，見 R02-03）；其餘來源皆 UNVERIFIED，須文本比對或人工補錄 |
 | R-8 | 工具維護與成本風險 | 低–中 | Scrapling pre-1.0 破壞性變更；ScrapeCreators 廠商鎖定＋付費；grok-x-search 單一作者＋上游測試版已斷裂；三者皆不進正式鏈，風險已隔離 |
 
 ## 8. 本輪變化發現彙總（18 項，C-01～C-18）
@@ -177,7 +179,7 @@
 
 - **A 路（24 項，U-A-01～U-A-24）**：Berriz 日曆端點即時狀態；TWICE Schedule 事件內容（須 live browser 實測）；FANS 是否全部免登入可讀；X／YouTube 數字 ID；SMTOWN App 登入／API；行程完整率；三團公開錄製逐筆核對；aespa／TWICE Discovery K-ID；TWICE 官網／FANS 取消公告實例；其他 TWICE 成員個人 Weverse 社區；Ticketmaster 事件狀態欄位；Chaeyoung 去向；EMITHAUS 官方渠道；日本官網行程內容等（完整清單見 SRC-A §9）。
 - **B 路（24 項，U-1～U-24）**：Ticketmaster 韓／日／港／台覆蓋、品牌指南、註冊流程、`priceRanges` 回傳率、5／秒 vs 2／秒矛盾、快取「合理期間」、Kuromi 條款／限流／倉庫／營運者、MB 商標、KpopAPI 存在性、Kuromi `limit=5` 異常、MB 搜尋升級影響、三團 attractionId、成員 MBID／QID 逐條複核、FanGraph API（完整清單見 SRC-B §4）。
-- **C 路（15 項）**：研究分支 HEAD／DECISIONS.md 原文（私人 repo，無認證存取）；D11 凍結原文與範圍；Codex DATA-02／03 未能讀取；Scrapling 未結 issue 精確現值／破壞性變更／MCP CAPTCHA 指示；ScrapeCreators 免費 bonus credits（1,200 vs 7,000 不一）／服務條款全文；X／IG／Meta 條款官方原文；Grok Build 訂閱額度／定價（完整清單見 SRC-C §7）。
+- **C 路（15 項，R02 已修正其中 2 項，見 R02-04）**：研究分支 HEAD／DECISIONS.md 原文（R02 已結案：`laicheukwan/chasing-app` 為公開 repo，固定提交 `e84bb089` 的 DECISIONS.md 可免登入讀取，D84–D112 已讀回）；D11 凍結原文與範圍（R02 已結案：原文可公開讀取）；Codex DATA-02／03 未能讀取；Scrapling 未結 issue 精確現值／破壞性變更／MCP CAPTCHA 指示；ScrapeCreators 免費 bonus credits（1,200 vs 7,000 不一）／服務條款全文；X／IG／Meta 條款官方原文；Grok Build 訂閱額度／定價（完整清單見 SRC-C §7）。
 - **本輪結案**：Kuromi `/group` 三團實測成功（B 路 C-1／C-2）；A 路 8 項已解決（見 §8）。
 
 ## 10. 待決策事項（未批准，僅供 PM 與 Codex 決策）
===================================================================
--- a/docs/research/2026-12-08/SRC-A-官方來源.md
+++ b/docs/research/2026-12-08-R02/SRC-A-官方來源.md
@@ -1,5 +1,7 @@
 # SRC-A：IVE／aespa／TWICE 官方來源研究（A 路：官方來源）
 
+> **R02 修訂（2026-12-08，任務 CHASING-SRC-MULTI-ARTIST-R02）**：本文件為 R01 固定提交 `e84bb08944dadbcf7b5089245be4ae6f373dd4f0`（父提交 `f060a57`）的修訂版，僅改動 R02-01～R02-04 四項指定內容（逐項對照見同目錄 `R02-CHANGES.md`）；其餘章節與 R01 原文逐字相同。R01 原文永久保留於 `docs/research/2026-12-08/`，本文件位於 `docs/research/2026-12-08-R02/`。狀態仍為 RESEARCHED / PENDING REVIEW（未批准，僅供 PM 與 Codex 後續決策）。
+
 - **任務 ID**：CHASING-SRC-A
 - **研究日期**：2026-12-08（CST）
 - **研究員**：SRC-A 子研究員
@@ -70,7 +72,7 @@
 | C-06 | TWICE 快閃店 | **已解決**：官網 Notice 1440／1441（2026-10-05／10-07）刊載 11 週年快閃店〈TWICE THE THRILL〉（10/17–25，Platz 2）；另有 7/2–12 終場快閃店、NAYEON〈Baby Angel〉快閃店 | 解決 U-08-17；R08-06「展覽無據」改為快閃店 VERIFIED |
 | C-07 | TWICE 見面會／粉絲派對 | **新增**：2026 TWICE FAN PARTY〈ONCE UPON A THRI11〉2026-10-17（11 週年）；FANS 活動公告為報名渠道 | R08-06 TWICE 見面會格由 UNVERIFIED 改為部分 VERIFIED（粉絲派對；正式 fan meeting 仍待核實） |
 | C-08 | aespa 見面會 | **強化**：Weverse 公告 40306／40307 全文直接讀取（2026-11-28 18:00／11-29 16:00，高麗大學華汀 Tiger Dome，₩121,000，Melon Ticket Global，prodId=214159）；見面會已舉行（2026-11-30 報導） | R08-06 aespa 見面會格證據升級為全文 |
-| C-09 | 活動取消／延期識別 | **新增實證**：Weverse Shop 公告〈[Weverse Global] Postponement of Delayed Streaming for 2026 aespa FAN MEETING〉（2026-11-30）：延播由 12/1 08:00 KST 改至 12/5 08:00 KST | Weverse 取消／變更識別能力由「未驗證」改為「有官方延期公告實證」 |
+| C-09 | 活動取消／延期識別 | **新增實證**：Weverse Shop 公告〈[Weverse Global] Postponement of Delayed Streaming for 2026 aespa FAN MEETING〉（2026-11-30）：延播由 12/1 08:00 KST 改至 12/5 08:00 KST | Weverse 取消／變更識別能力由「未驗證」改為「有官方延期公告實證」（R02 限定：此延期僅適用線上延遲串流，**不得**以此推斷 11/28–29 線下見面會延期；見 R02-03） |
 | C-10 | FANS 條款 | **新增核實**：`app.fans/terms` 全文直接讀取；第 10 條第 3 款第 12 項明文禁止未經明示事前許可、以自動化手段（腳本、bot、爬蟲）存取或收集內容／數據；第 12 條限個人非商業使用 | 解決 R06-04 §3.3.2「FANS 條款 UNVERIFIED」；為三平台中最明確的自動化禁令 |
 | C-11 | FANS 公開可讀性 | **新增**：除公告 1 則外，另有 2 則 EVENT 公告免登入可讀全文（MOMOheji 2026-11-09；NAYEON〈Bunny's Farm〉2026-09-20）；FANS 隱私政策明文列出服務含「行程公告、見面會、公開放送、演唱會」 | U-V-03 由「一則可讀」升級為「三則可讀」；仍不能推定全部可讀 |
 | C-12 | TWICE 成員 Jeongyeon 個人 Weverse 社區 | **已解決**：Weverse 官方頁直接驗證，slug=`yujeongyeon`，公告 40366〈[Notice] YU JEONGYEON Community Opening & User Guide〉，2026-10-30 12:00 KST 開站；所屬 BARO Entertainment；社區含 Calendar（行程／直播／紀念日） | 解決 U-V-08／U-08-03；TWICE 團體仍無 Weverse 社區 |
@@ -189,7 +191,9 @@
 - **是否需登入／金鑰／付費**：**公告／Feed 免登入可讀**（本輪直接讀取 36692、40307 成功，未登入）。加入社區／發文／會員內容須登入；MY 會員須付費（Weverse Shop）。
 - **更新頻率**：官方公告隨發隨有，無公開更新頻率承諾；公告 ID 遞增（35057 → 36325 → 36692 → 40306／40307），可作新公告偵測的順序參考（**推論**：ID 單調遞增，但不得假設連續無跳號）。
 - **是否提供穩定 ID**：**是**。每則公告有穩定數字 ID（URL 路徑 `notice/<id>`）；舊公告長期可讀（36692 自 2026-06 發布，2026-12-08 仍全文可讀）。
-- **活動取消及變更識別能力**：**有官方延期公告實證（本輪新增，C-09）**：Weverse Shop 公告〈[Weverse Global] Postponement of Delayed Streaming for 2026 aespa FAN MEETING "MY 보고싶다 ae가"〉（2026-11-30 發布，經搜尋驗證）：延播原定 12/1 08:00 KST，因影片渲染問題改至 12/5 08:00 KST（12/4 15:00 PST／18:00 EST）。**判定**：Weverse 以新公告發布變更，標題含 "Postponement"；無結構化取消欄位，須以公告標題／文本比對識別；舊公告不改寫，歷史可追溯。
+- **活動取消及變更識別能力**：**有官方延期公告實證（本輪新增，C-09）**：Weverse Shop 公告〈[Weverse Global] Postponement of Delayed Streaming for 2026 aespa FAN MEETING "MY 보고싶다 ae가"〉（2026-11-30 發布，經搜尋驗證）：延播原定 12/1 08:00 KST，因影片渲染問題改至 12/5 08:00 KST（12/4 15:00 PST／18:00 EST）。**判定**：Weverse 以新公告發布變更，標題含 "Postponement"；無結構化取消欄位，須以公告標題／文本比對識別；舊公告不改寫，歷史可追溯。（R02 限定，見 R02-03：三份公告區分——線下見面會為 40306／40307（11/28–29，已舉行）；延期公告 15201 只談線上延遲串流改期，**不得**以串流延期公告推斷線下活動延期。）
+
+- **R02-03 三份公告對照（2026-12-08 重讀全文）**：① 線下活動 `weverse.io/aespa/notice/40306`（見面會 Open Announcement）：2026-11-28（六）18:00／11-29（日）16:00 KST，高麗大學華汀 Tiger Dome，指定席 ₩121,000，Melon Ticket Global；粉絲會預售驗證期 10/22–10/27（韓國）／10/22–10/28（全球），預售 10/27／10/28 20:00 KST，一般售票 10/29 20:00 KST；全文無延期內容。② 入場及售票 `weverse.io/aespa/notice/40307`：同場次資訊，Melon prodId=`214159`。③ 線上延遲串流 `shop.weverse.io/en/shop/JPY/artists/133/notices/15201`（Weverse Shop，2026-11-30）：僅延遲串流原定 12/1 08:00 KST 因影片渲染問題改至 12/5 08:00 KST（12/4 15:00 PST／18:00 EST），觀看連結 `concerts.weverse.io/events/MY_BOGOSIPDA_AE_GA`；全文只談串流，未提線下活動延期。**結論**：11/28–29 線下見面會已舉行（Star News 2026-11-30 報導）；12/1→12/5 改期僅適用線上延遲串流；**不得以串流延期公告推斷線下活動延期**。
 - **歷史保留**：**已驗證**。2026-06 的公告 36692 至 2026-12-08 仍全文可讀；公告列表頁（`weverse.io/aespa/notice`）文字提取僅得頁首，列表內容無法以文字提取（與 JYP Schedule 頁同類限制，見 §3.3.1）。
 - **條款、授權**：**無變化**（本輪重讀同一文件 URL `https://cdn-contents.wemember.io/public/terms-documents/weverse-1:en:3-1261d5b49eb34c6d85685f34949fd339.html`，360 行）：
   - 第 4 條(c)：公司可因「合理懷疑申請為機械存取系統」而延後／拒絕會員申請或終止合約。
@@ -272,10 +276,10 @@
   - 日本官網：`https://www.twicejapan.com/`（存在，行程內容未核實，沿用 R06-04；本輪未開啟）
 - **公開行程／活動公告**：**有（頁面存在），但事件內容仍無法以文字提取**（本輪重核，與 R07-06 §4.1 完全一致）：
   - Schedule 頁：2026 年 12 月月曆骨架（SUN–SAT）、圖例 T（ETC）、E（Event）、A（Anniversary）、R（Release）、S（Show）、月份切換、「14 THURSDAY」字樣、同一張行程圖片（`d1meds70430yck.cloudfront.net`，檔名含 2026/11/20 時間戳）。**未提取到任何具體事件標題／時間**。行程內容疑似由圖片或 JS 呈現（**推論**，未驗證）。
-  - Notice 頁：**本輪新增實證**——列表含 `1441 TWICE 11TH ANNIVERSARY POP-UP STORE <TWICE THE THRILL> 2026-10-07`、`1440 同標題 2026-10-05`（快閃店公告，見 §3.3.6）；另有 2026 Season's Greetings、NAYEON〈NA-sty〉相關公告（編號 1450／1451 沿用 R06-04）。
+  - Notice 頁：**本輪新增實證**——列表含 `1441 TWICE 11TH ANNIVERSARY POP-UP STORE <TWICE THE THRILL> 2026-10-07`、`1440 同標題 2026-10-05`（快閃店公告，見 §3.3.6）；另有 2026 Season's Greetings、NAYEON〈NA-sty〉相關公告（編號 1450／1451 沿用 R06-04）。（R02 再驗：2026-12-08 以官方 Notice 列表頁 `twice.jype.com/notice?PgIndex=2` 獨立核實，1441／1440 及日期與本段一致。）
 - **是否需登入／金鑰／付費**：**免登入可讀**（本輪直接讀取成功）。
 - **更新頻率**：Schedule 行程圖片檔名含 2026/11/20 時間戳，**推論為月度更新**（未驗證）；Notice 隨發隨有（編號遞增，最新為 1451，2026-11-17）。
-- **是否提供穩定 ID**：**是**。Notice 有穩定編號（`NoticeNumber`，如 1440／1441／1450／1451）與穩定 URL slug（`notice/<slug>?NoticeNumber=<n>`）；Schedule 月份以圖片承載，無事件級 ID。
+- **是否提供穩定 ID**：**是（僅 Notice）**。Notice 有穩定編號（`NoticeNumber`，如 1440／1441／1450／1451）與穩定 URL slug（`notice/<slug>?NoticeNumber=<n>`）；Schedule 月份以圖片承載，無事件級 ID。**R02 規則（R02-02）**：Schedule 的 `source_record_id` 保留 null，日期不得充當 `source_record_id`；衍生去重指紋與原生來源 ID 必須分開描述，不得混為一欄。R02 另核查同一 JYP 模板的 Stray Kids Mobile Schedule（`https://straykids.jype.com/Mobile/Schedule`，2026-12-08）：文字提取僅得月曆骨架與圖例，無事件標題／時間／連結／ID，與 TWICE 頁一致；可觀察層無事件級穩定 ID。
 - **活動取消及變更識別能力**：**未驗證**。Schedule 為月度圖片，無結構化取消標記；Notice 以新公告發布變更（推論）。**本輪未找到 TWICE 官網取消／延期公告實例，標 UNVERIFIED**（見 §9 U-A-12）。
 - **歷史保留**：Notice 列表可翻頁（`?PgIndex=2`、`?PgIndex=5`），舊公告可回溯（本輪搜尋返回多頁）；Schedule 可切換前月／次月（按鈕存在，內容未驗證）。
 - **條款、授權**：**本輪實測確認 robots.txt**（`https://twice.jype.com/robots.txt`，直接讀取）：
@@ -434,7 +438,7 @@
 | 來源 | 簽售 | 見面會 | 演唱會 | 快閃／展覽 | 公開錄製 | 其他 | 備註 |
 |---|---|---|---|---|---|---|---|
 | Berriz 公告＋日曆（IVE） | ✅ | ✅ | ✅ | ✅ | ❓ | ✅ | 唯一已正式採集的來源；合規待決策（D26）；本輪零新探測 |
-| Weverse 公告（aespa） | △（社區公告未見；Shop 公告層見 §3.2.3） | ✅ | ✅ | △（預約） | ❓ | ❓ | 公告免登入可讀；條款禁機械存取，未批准前不得啟用正式採集；延期公告實證新增 |
+| Weverse 公告（aespa） | △（社區公告未見；Shop 公告層見 §3.2.3） | ✅ | ✅ | △（預約） | ❓ | ❓ | 公告免登入可讀；條款禁機械存取，未批准前不得啟用正式採集；線上延遲串流延播公告實證新增（12/1→12/5；不適用線下場次，見 R02-03） |
 | Weverse Shop 公告（aespa） | ✅（新增） | ✅（直播票務） | △（直播票務） | — | ❓ | ✅（生日派對直播） | 本輪新增來源層；藝人 ID 133；免登入可讀 |
 | FANS 公告／事件（TWICE） | ❓ | ⚠️（粉絲派對） | △（間接） | ❓ | ❓ | ✅（生日會／成員特別活動） | 3 則免登入可讀；其餘未驗證；條款自動化禁令最明確 |
 | TWICE 官網 Schedule／Notice | ❓ | ❓ | ✅ | ✅（Notice 1440／1441） | ❓ | ❓ | 頁面存在；Schedule 事件內容無法文字提取 |
@@ -456,7 +460,7 @@
 | 來源 | 結構化取消／延期標記 | 變更發布方式 | 歷史保留 | 判定 |
 |---|---|---|---|---|
 | Berriz 公告＋日曆（IVE） | ❌ 無（沿用） | 新公告文本；日曆不載取消狀態 | 已收錄事件保留於 events.json（148 筆） | 須以公告文本比對識別；DATA-02 C04 sidecar 為補償設計 |
-| Weverse 公告（aespa） | ❌ 無結構化欄位；✅ **有官方延期公告實證**（本輪新增） | 新公告，標題含 "Postponement"（延播 12/1→12/5 實證）；舊公告不改寫 | 舊公告長期可讀（36692 自 2026-06 至 2026-12-08 仍全文可讀） | 以公告標題／文本比對識別；歷史可追溯 |
+| Weverse 公告（aespa） | ❌ 無結構化欄位；✅ **有官方延期公告實證**（本輪新增；**僅線上延遲串流**，見 R02-03） | 新公告，標題含 "Postponement"（線上延遲串流延播 12/1→12/5 實證；線下場次不受影響）；舊公告不改寫 | 舊公告長期可讀（36692 自 2026-06 至 2026-12-08 仍全文可讀） | 以公告標題／文本比對識別；歷史可追溯 |
 | Weverse Shop 公告（aespa） | ❌ 無結構化欄位；✅ 有延期公告實證 | 同上（Shop 公告層） | 列表可翻頁，舊公告可回溯 | 同上 |
 | FANS 公告／事件（TWICE） | ❌ 未驗證 | 新帖發布（推論） | 2026-06／09 公告至 2026-12-08 仍可讀 | UNVERIFIED（U-A-13） |
 | TWICE 官網 Schedule | ❌ 無（月度圖片） | 月度圖片更新（推論） | 可切前月／次月（內容未驗證） | UNVERIFIED（U-A-12） |
@@ -513,7 +517,7 @@
 | # | 項目 | 原因／下一步 | 沿用／新增 |
 |---|---|---|---|
 | U-A-01 | Berriz 日曆端點當前即時可用狀態 | 2026-12-04 公開抓取曾返 HTTP 403（R07-06 §4.2）；本輪依 D26／D81 **未重試**；正式採集環境的可用狀態未確認，不得以 403 推定端點失效或被封鎖 | 沿用 U-V-01 |
-| U-A-02 | TWICE 官網 Schedule 頁事件內容（JS 渲染與否、事件欄位） | 文字抓取未提取到，須 live browser 實測（本輪重核結果相同） | 沿用 U-V-02／U-08-18 |
+| U-A-02 | TWICE 官網 Schedule 頁事件內容（JS 渲染與否、事件欄位） | 文字抓取未提取到，須 live browser 實測（本輪重核結果相同）；R02 補充：Stray Kids Mobile Schedule 同模板核查亦僅得月曆骨架，無事件級 ID；事件內容仍須 live browser 實測，本項維持 UNVERIFIED | 沿用 U-V-02／U-08-18 |
 | U-A-03 | FANS 公告是否全部免登入可讀全文 | 本輪共驗證 3 則可讀（1 則 notice＋2 則 event）；其餘公告未驗證 | 沿用 U-V-03（升級為三則可讀） |
 | U-A-04 | aespa／TWICE 的 X 數字用戶 ID、YouTube 頻道數字 ID | 須以官方 API 解析後寫入，不得猜測 | 沿用 U-V-05 |
 | U-A-05 | TWICE 的 Ticketmaster Discovery attraction K-ID | 僅數字 artist ID `2548848` 已驗證；K-ID 須以 Discovery API 搜尋驗證 | 沿用 U-V-04（部分） |
@@ -556,6 +560,7 @@
 ### 11.1 本輪直接讀取（官方頁全文）
 
 - TWICE Schedule 頁（月曆骨架，無事件標題／時間，與 R07-06 一致）：https://twice.jype.com/schedule
+- Stray Kids Mobile Schedule 頁（R02 核查：同為 JYP Schedule 模板，文字提取僅得月曆骨架與圖例，無事件標題／時間／連結／ID；可觀察層無事件級穩定 ID）：https://straykids.jype.com/Mobile/Schedule
 - TWICE robots.txt（Allow `/`；Disallow `/api/`、`/_next/`）：https://twice.jype.com/robots.txt
 - Weverse aespa 公告 notice/36692（全文 154 行，與 R06-04／R07-06 逐字相符）：https://weverse.io/aespa/notice/36692
 - Weverse aespa 公告 notice/40307（全文 36 行，見面會售票公告，Melon prodId=214159）：https://weverse.io/aespa/notice/40307
===================================================================
--- a/docs/research/2026-12-08/SRC-B-聚合身份來源.md
+++ b/docs/research/2026-12-08-R02/SRC-B-聚合身份來源.md
@@ -1,5 +1,7 @@
 # SRC-B｜聚合／身份來源覆蓋核查（CHASING-SRC-B）
 
+> **R02 修訂（2026-12-08，任務 CHASING-SRC-MULTI-ARTIST-R02）**：本文件為 R01 固定提交 `e84bb08944dadbcf7b5089245be4ae6f373dd4f0`（父提交 `f060a57`）的修訂版，僅改動 R02-01～R02-04 四項指定內容（逐項對照見同目錄 `R02-CHANGES.md`）；其餘章節與 R01 原文逐字相同。R01 原文永久保留於 `docs/research/2026-12-08/`，本文件位於 `docs/research/2026-12-08-R02/`。狀態仍為 RESEARCHED / PENDING REVIEW（未批准，僅供 PM 與 Codex 後續決策）。
+
 - **任務 ID**：CHASING-SRC-B（B 路：聚合／身份來源覆蓋）
 - **研究日期**：2026-12-08
 - **記錄基準 commit**：`f060a57`（任務書所載研究分支 `research/data-sources` 最新 HEAD；本輪未在本地再驗該分支 HEAD，僅沿用任務書基準）
@@ -192,6 +194,7 @@
 - **新觀察 1（文件頁）**：新增「Event Sources」一節，說明 API 內容來自 **Ticketmaster、Universe、FrontGate Tickets、Ticketmaster Resale（TMR）** 四個來源，預設回傳全部來源，可用 `source` 參數指定。E2 未記錄此節；此為文件內容補充，不改變覆蓋結論。
 - **新觀察 2（文件頁）**：`latlong` 查詢參數標示為 deprecated，「maybe removed in a future release」，建議改用 `geoPoint`。若日後採用，應以 `geoPoint` 為準。
 - **端點與欄位不變**：`/events`、`/attractions`、`/venues`、`/classifications`、`/suggest`；事件回應仍含 id、名稱、日期時間（含時區）、場館（地址、城市、國家、經緯度、時區、貨幣）、`priceRanges`、`sales`／`presales`、`seatmap.staticUrl`、`ticketLimit`、購票 URL、圖片、分類。
+- **欄位語義（R02-01 補充，官方 Discovery API v2 文件，2026-12-08 核查，全文 11,155 行）**：`sales.public.startDateTime` 為 "Public sale's start dates"（公開售票開始）、`sales.public.endDateTime` 為 "Public sale's end dates"（公開售票結束）、`sales.presales[]` 各項 `startDateTime`／`endDateTime` 為 "Presale's start/end dates"（預售開始／結束）；三者皆為售票窗口，不是報名／抽選截止。範例回應：`sales.public.startDateTime` "2015-10-02T11:00:00Z"、`endDateTime` "2016-03-06T23:00:00Z"。
 
 來源：https://developer.ticketmaster.com/products-and-docs/apis/discovery-api/v2/ （2026-12-08 抓取，全文 11,155 行，抽查關鍵段落）
 
@@ -237,7 +240,8 @@
 
 **Ticketmaster Discovery API**
 
-- 欄位：事件 `id`（Ticketmaster 內部穩定 ID）、名稱、日期時間（含 `localDate`、時區）、`status`（可識別取消／延期）、場館（含地址、城市、國家代碼、經緯度、時區、貨幣）、`priceRanges`（文件列有，但 E2 記錄第三方實測稱多數演出無此欄位，本輪未再驗）、`sales`／`presales`（開售／預售起訖）、`seatmap.staticUrl`、`ticketLimit`、購票 `url`、圖片、分類。
+- 欄位：事件 `id`（Ticketmaster 內部穩定 ID）、名稱、日期時間（含 `localDate`、時區）、`status`（可識別取消／延期）、場館（含地址、城市、國家代碼、經緯度、時區、貨幣）、`priceRanges`（文件列有，但 E2 記錄第三方實測稱多數演出無此欄位，本輪未再驗）、`sales`／`presales`（售票窗口：公開售票／預售起訖，**不是**參與截止時間）、`seatmap.staticUrl`、`ticketLimit`、購票 `url`、圖片、分類。
+- **欄位映射修正（R02-01）**：`sales.public.startDateTime`＝公開售票開始、`sales.public.endDateTime`＝公開售票結束、`sales.presales[].startDateTime`＝預售開始、`sales.presales[].endDateTime`＝預售結束（官方 Discovery API v2 文件，2026-12-08 核查）；`participation_deadline_utc` 只接受獨立報名或抽選截止證據，無證據時保留 null，**不得**把售票結束時間冒充參與截止時間。R01 主回報 §4.2 將 Ticketmaster 的 `participation_deadline_utc` 寫為「sales 起訖（結構化）」為錯誤，已於 R02 主回報修正。
 - 更新頻率：官方未公布更新頻率；為售票系統直連目錄，歐美場次的上架／取消／變更理論上隨售票系統更新，但本輪未實測驗證，標為技術推論。
 - 穩定 ID：事件 ID 穩定；`attractionId` 可按藝人過濾，但須逐團核實（本輪未核實 IVE／aespa／TWICE 的 attractionId）。
 - 取消／變更識別：有 `status` 欄位（技術上可識別），但須實際呼叫驗證其回傳行為，本輪未驗證（無 key），標 UNVERIFIED。
===================================================================
--- a/docs/research/2026-12-08/SRC-C-採集工具評估.md
+++ b/docs/research/2026-12-08-R02/SRC-C-採集工具評估.md
@@ -1,8 +1,10 @@
 # SRC-C｜採集工具評估（CHASING-SRC-C）
 
+> **R02 修訂（2026-12-08，任務 CHASING-SRC-MULTI-ARTIST-R02）**：本文件為 R01 固定提交 `e84bb08944dadbcf7b5089245be4ae6f373dd4f0`（父提交 `f060a57`）的修訂版，僅改動 R02-01～R02-04 四項指定內容（逐項對照見同目錄 `R02-CHANGES.md`）；其餘章節與 R01 原文逐字相同。R01 原文永久保留於 `docs/research/2026-12-08/`，本文件位於 `docs/research/2026-12-08-R02/`。狀態仍為 RESEARCHED / PENDING REVIEW（未批准，僅供 PM 與 Codex 後續決策）。
+
 - **任務 ID**：CHASING-SRC-C
 - **研究日期**：2026-12-08（UTC；CST = UTC+8）
-- **基準 commit**：`f060a5729a21463e0cccd4eef8bce9eed018d639`（研究分支 `research/data-sources`，**任務提供；本機唯讀管道無法獨立複核**，見 §0.2）
+- **基準 commit**：`f060a5729a21463e0cccd4eef8bce9eed018d639`（研究分支 `research/data-sources`，任務提供；**R02 已複核**：R01 固定提交 `e84bb089` 經公開管道讀取，見 §0.2 修正）
 - **工作目錄**：`~/workspace/research/chasing-res-001-004/`
 - **狀態**：研究完成，未標記 APPROVED，不得據此修改程式碼、分支、migration、正式採集器或申請任何 API key
 - **方法與限制**：僅研究公開文件與授權條款。已讀取既有研究文件（§0.1）與三項工具的公開 repo／文件／授權頁（§8）。**未安裝任何生產依賴**（未執行 `pip install` 至產品環境）、未繞過登入／反爬／存取控制、未啟動任何真實自動採集、未修改產品程式碼、未申請 API key。凡未經直接讀取核實者一律標 `UNVERIFIED`，不推測填補。
@@ -34,15 +36,15 @@
 | R-BERRIZ-R02-B2-監測及provenance契約.md | 7 個現行來源註冊表；`license_status`：Berriz 兩來源為 `review_needed`，其餘 5 個為 `review_needed` 或未核實；監測不增加對 Berriz 的請求量 |
 | R06-04-三團跨平台可行性.md（補讀） | Weverse 條款：內容僅供會員「個人、非商業使用」，禁機械存取；無公開 Weverse API；Weverse 來源在合規未獲批准前不得啟用正式採集。Bubble／FANS：付費牆／登入牆內，付費私訊內容不得採集、轉載。Berriz 條款第 1 條確認營運方為 Kakao Entertainment Corp. |
 | CHASING-Berriz-合規專項-回報.md（補讀） | D26 原文（見 §5.1） |
-| chasing-app clone（`chasing-app/`，HEAD `d6b4188`，2026-12-03 歸檔） | `DECISIONS.md` 僅含 D001–D016；**不含 D26、D77–D83、D84–D112** |
+| chasing-app clone（`chasing-app/`，HEAD `d6b4188`，2026-12-03 歸檔） | `DECISIONS.md` 僅含 D001–D016；**不含 D26、D77–D83、D84–D112**（本地 clone 過舊，不代表遠端不可讀；見 §0.2 R02 修正） |
 
 ### 0.2 本輪未能讀取的既有成果（UNVERIFIED／缺口）
 
 | 項目 | 狀況 |
 |---|---|
-| 研究分支 `research/data-sources` HEAD `f060a57` | 該 repo 為私人 repo（R-BERRIZ-R02-B1 §0.1 已驗證：未認證存取回 403）；本機無認證存取，本輪**未能獨立複核**該 HEAD 與 DECISIONS.md D01–D112 原文。D26、D77–D83、D84–D112 的內容以任務書所載＋本地 `CHASING-Berriz-合規專項-回報.md` 所引 D26 原文為準 |
+| 研究分支 `research/data-sources` HEAD `f060a57` | **R02 修正**：`laicheukwan/chasing-app` 為**公開 repo**，非私人 repo。R01 固定提交 `e84bb089` 的 DECISIONS.md 可經 `raw.githubusercontent.com` 免登入直接讀取（全文 916 行；D84–D112 位於 L842–916，R02 已讀回）。R01 所稱「未認證存取回 403」實為未認證 GitHub API 的限流回應（共享 NAT IP 額度耗盡，Berriz R02 A2 已證），不是 repo 私有信號。D26、D77–D83、D84–D112 的內容以固定提交讀回原文為準。 |
 | Codex DATA-02／DATA-03 研究（`docs/research/2026-12-05/`） | 任務書稱位於 clone 副本 `chasing-app/` 內，但本機 clone 副本的 `docs/research/` 下**只有 `2026-12-03/` 目錄，無 `2026-12-05/` 目錄**（2026-12-08 以 `find` 核查）。DATA-03「七來源 adapter 隔離設計」內容本輪未能讀取，**不得重做、亦未重做**；本報告對 adapter 設計的引用以 R06-03 的 adapter 表為準 |
-| D11 凍結 | 任務書給定「D11 凍結」；研究分支 DECISIONS.md 未能讀取，D11 原文與凍結範圍本輪**未能獨立核實**。本報告採保守解釋：不改正式契約、不改正式採集器、不新增正式來源，僅作研究評估 |
+| D11 凍結 | **R02 修正**：研究分支 DECISIONS.md 可公開讀取；D11 相關原文已讀回（「HQ-PM-D11 繼續凍結，F-14 正式身份契約不得實作」；「HQ-PM-D11：V0.2 採 A 過渡，保留現有 evt:／standalone:；V0.3 以 C 結構化欄位為方向，正式契約另審」；固定提交 DECISIONS.md L913「D11 正式契約凍結」）。本報告採保守解釋不變：不改正式契約、不改正式採集器、不新增正式來源，僅作研究評估 |
 
 ---
 
@@ -309,7 +311,7 @@
 |---|---|---|
 | D26（Berriz 維持現況） | "Berriz 維持現況；未取得授權，合規風險仍未解除，**不得擴大採集、繞過拒絕或新增端點**。" | CHASING-Berriz-合規專項-回報.md 引 research 分支 DECISIONS.md D26 原文 |
 | Weverse／FANS 自動化禁令 | Weverse 條款：內容僅供會員個人非商業使用、禁機械存取；無公開 API；合規未獲批准前不得啟用正式採集。Bubble／FANS：付費牆／登入牆內，付費私訊不得採集、轉載 | R06-04 §3.2.2、§7 |
-| D11 凍結 | 任務給定；原文未能獨立核實（§0.2）。本報告採保守解釋：不改正式契約、不改正式採集器、不新增正式來源 | 任務書 |
+| D11 凍結 | **R02 已核實原文**（§0.2）：D11 繼續凍結，F-14 正式身份契約不得實作；V0.2 採 A 過渡，V0.3 以 C 結構化欄位為方向。本報告採保守解釋不變：不改正式契約、不改正式採集器、不新增正式來源 | 固定提交 e84bb089 的 DECISIONS.md 公開讀回 |
 | 免費優先 | 用戶月預算 ¥200（約 US$28）；現行免費來源（Berriz、Starship、官網）為零邊際成本；付費來源須計入預算 | MEMORY.md；R06-04 §3.1；R06-07 |
 | 來源准入規則 | 只有 `official_*` 與公開售票公告可作行程事實來源；聚合網站、粉絲站、二手轉載不收；`license_status` 未核對前一律 `review_needed` | R06-03 §1.2、§3 |
 | D77–D83（資料工程移交 Codex） | 任務給定；InstaBox 本輪只作研究，不作工程實作 | 任務書 |
@@ -380,9 +382,9 @@
 
 | # | 事項 | 說明 |
 |---|---|---|
-| U-1 | 研究分支 HEAD `f060a57` 與 DECISIONS.md D01–D112 原文 | 私人 repo，無認證存取；D26 以本地合規回報所引原文為準，D77–D83、D84–D112 以任務書所載為準 |
+| U-1 | 研究分支 HEAD `f060a57` 與 DECISIONS.md D01–D112 原文 | **R02 已結案**：`laicheukwan/chasing-app` 為公開 repo；固定提交 `e84bb089` 的 DECISIONS.md 全文 916 行可免登入讀取，D84–D112（L842–916）已讀回；403 實為未認證 API 限流，非私有信號。**須區分**：公開的是 chasing-app；私人的是證據倉 `laicheukwan/chasing-evidence`。 |
 | U-2 | Codex DATA-02／DATA-03 研究內容 | 本機 clone 副本無 `docs/research/2026-12-05/` 目錄；DATA-03 adapter 隔離設計未讀取 |
-| U-3 | D11 凍結的原文與凍結範圍 | 研究分支 DECISIONS.md 未能讀取；本報告採保守解釋 |
+| U-3 | D11 凍結的原文與凍結範圍 | **R02 已結案**：DECISIONS.md 原文可公開讀取（見 §0.2 修正）；D11 凍結及 V0.2 採 A／V0.3 以 C 為方向已讀回。保守解釋維持不變。 |
 | U-4 | Scrapling 未結 issue 精確現值 | 第三方整理頁稱約 5–6 個；GitHub Issues 頁本輪未直接讀取 |
 | U-5 | Scrapling pre-1.0 破壞性變更、無安全政策、MCP 工具指示通過 CAPTCHA | 皆為第三方評測（anchorterminal）觀察，本輪未逐項重讀 changelog／SECURITY／MCP 工具定義 |
 | U-6 | ScrapeCreators 免費層 bonus credits（1,200 vs 7,000） | 第三方來源說法不一；官方定價頁本輪未直接讀取 |

```

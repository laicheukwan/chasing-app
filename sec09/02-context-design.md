# SEC-09 任務 2：standalone 情境額度繞過＋context_key 一致性 — 修復設計

> 任務編號：SEC-09 A2（任務 2）｜設計工人 A2
> 日期：2026-12-04｜分支：`v0.2-accounts-sync`，HEAD `0a3b82c9`，工程基線 `0b92fa7a`
> 性質：**唯讀分析＋修復設計**。不改任何程式碼、不跑測試寫入、不推送。
> 凍結範圍：migration 0001–0013 凍結；新修復一律進新 migration **0014（`20261202000014_…`）**。
> 決策邊界：HQ-PM-D05（Artist UUID 永久關聯鍵）、D06（獨立永久 Event UUID，具體 Event／Context 契約須經 PM 聯合審批後實作）、D07（先核實 Berriz 條款，不得自行修改正式採集）、D08（限隔離環境、限已批准任務）、D11（F-14 結構化欄位或前綴選擇**尚未批准**，涉及 F-14 統一身份契約的任務暫緩，不得決定 `evt` 前綴三選一）。
> 核心原則：**額度跟著活動的永久身份走，不跟著字串走；未連結帖子的放行（D-3）不動，只收上限。**

---

## 0. 結論先行

1. **繞過是真實且已被現有測試無意中釘住的。** B07-14l（PASS）證明同一對、同一日、兩篇未連結帖子各建一條對話皆放行——這正是 R02 §5.2 的繞過路徑，只是當時被當成「D-3 fallback 正常行為」記錄下來。重發 N 篇未連結帖子即得 N 個情境鍵，上限只剩每帳號每日 15 條總上限兜底。
2. **活動重新關聯的拆分亦已被現有測試釘住。** B07-14o（PASS）證明管理員改 `posts.event_id` 後，舊對話鍵凍結不變、**新申請以新鍵派生且放行**——同一活動改名／糾正／補填即得第二個額度槽。0013 的凍結語義只凍結了「已建立對話的鍵」，沒有凍結「未來新建對話的鍵」。
3. **`context_key` 凍結覆蓋並不完整。** 一般使用者改鍵、改 `event_id`、改 `post_id`／對方皆被擋；但 service_role 經直接 SQL 有三條未覆蓋的改寫路徑：(a) 直接改 `posts.event_id`（無 DB 稽核、無別名、無限制）；(b) 直接改 `conversations.post_id`／`initiator_id`／`owner_id`（`guard_conversation_status` 開頭即對 service_role 提前放行，0003 的不可改檢查只擋一般使用者）；(c) 直接改 `conversations.context_key`（0013 UPDATE 分支明文豁免 service_role，回填用）。
4. **修復分三件，皆可進 0014，不碰 D11。** (a) standalone 每對每日上限 K（建議 2，須 PM 定值）：D-3 放行不變，只封頂重發倍增；(b) 活動重新關聯改走**版本化程序**：直接改寫禁止，須經 `relink_post_event()` 程序，改寫自動寫別名＋稽核，守衛計數時以 canonical（正規身份）歸併別名鍵；(c) 一致性驗證視圖＋稽核查詢，檢出所有無法解釋的鍵。0014 不改 `evt:` 前綴、不加結構化欄位、不寫 `evt-<slug>` 進 `posts.event_id`、不加 UUID 欄位。
5. **永久 Event UUID 在無 Registry 的現階段落地方式是「雙層身份＋過渡對照」。** UUID 是身份紀錄（過渡期以版本控管的 JSON sidecar 簽發與保留，Registry 落地時 1:1 匯入，永不重簽）；DB 內只放最小的文字別名表（`event_context_aliases`，僅供 F-14 額度歸併），不建 Registry、不做存在性檢查、不做來源同步。0014 的別名表是過渡表，不是 Registry。
6. **有一項已批准測試的預期必須翻轉，須 PM 批准。** B07-14o 現行預期「改鍵後新申請放行」正是 §5.4 的拆分本身；採版本化後，同一日舊對話（已關閉）仍計入新鍵額度，新申請改被 `[F14_CTX_DAILY]` 拒絕，次日才放行。14o 須重寫，不是「順手改測試」，是修復的定義本身。

---

## 1. 核查結果：0013 的 context_key 機制（親自讀取）

基準文件：`supabase/migrations/20261202000013_pair_limit_reviews_pause.sql`（255 行，SHA `2c4398f9…`）、`sec08/01-context-model.md`、DECISIONS.md D-1～D-7／HQ-PM-D05～D10、`dbtest/16-b07-tests.sql`（B07-14f～14t）、`dbtest/02c-pair-context.sql`、`supabase/migrations/20261202000003_posts_conversations.sql`。行號引自 R02 報告 §5.1～§5.4（已與 0013 原文逐項對過）。

### 1.1 派生邏輯（0013，INSERT 當下、伺服器端）

| 項目 | 實作 | 位置 |
|---|---|---|
| `posts.event_id` | `text`，可空，無 FK、無 CHECK；命名空間沿用 `data/events.json` 的 `id`（`ive-…`／`auto-…`） | 0013 L68 |
| 已連結帖子 | `new.context_key := 'evt:' \|\| v_event_id` | 0013 L133 |
| 未連結帖子（D-3 fallback） | `new.context_key := 'standalone:' \|\| new.post_id::text`，全自動派生、無管理員參與 | 0013 L136 |
| 客戶端自帶鍵 | 非 service_role 且 `new.context_key IS NOT NULL` → `[F14_CTX_TAMPER]`；service_role 自帶值亦一律被派生值覆寫 | 0013 L119–121 |
| 無向對 | 生成列 `party_lo`／`party_hi`（`least`／`greatest`），PostgreSQL 本身拒絕寫入 | 0013 生成列 |
| 日計數 | 同（對，鍵）同 UTC 日 1 條，四種狀態全計，關閉不退額度 | 0013 L151–178 計數段 |
| 未結束檢查 | `status IN ('pending','accepted')`，跨日有效 | 0013 同上 |
| 縱深防禦 | 部分唯一索引 `uq_conversations_context_open (context_key, party_lo, party_hi) WHERE status IN ('pending','accepted')`，違規 23505 | 0013 L226–228 |
| 建議鎖 | 第一鍵 `20261216`，第二鍵 `hashtext(context_key || ':' || party_lo || ':' || party_hi)` | 0013 L149–152 |
| 觸發器順序（字母序） | `force_created_at` → `guard_context_daily_limit` → `guard_daily_limit`（15 條，鎖 20261214）→ `guard_status` | 0013 檔頭註解 |

### 1.2 `posts.event_id` 寫入守衛（`guard_post_event_link`，0013 L198–210）

- 一般使用者 INSERT 自帶 `event_id`、或 UPDATE 改 `event_id` → `[F14_CTX_TAMPER]`（判斷用 `current_user`，非 `session_user`）。
- service_role 全面放行：發布時填寫、事後糾正、補填、斷開連結皆可，**無任何 DB 層限制**；檔頭註解要求「事後糾正須同步寫 `audit_log`，由管理流程負責」——**流程要求，未由 DB 強制**，無觸發器檢查稽核列是否存在。
- `guard_post_status`（0003）的 F-04 內容改動清單（title／body／kind／price／deal_type／venue／meet_where／meet_time／star_id）**不含 `event_id`**：管理員改 `event_id` 不觸發帖子轉 pending 重審。

### 1.3 `conversations.context_key` 凍結機制（0013 L107–113，UPDATE 分支）

- 一般使用者改 `context_key` → `[F14_CTX_TAMPER]`。
- service_role 改 `context_key` → 直接放行（回填用途，0013 檔頭「已有對話列的庫須先回填」即依賴此路徑）。
- 經 API（PostgREST／Data API）時 `session_user` 恆為 `authenticator`，故 service_role 豁免在 API 路徑上不生效（R02 §5.3，fail-closed 方向；見 §3.7）。

### 1.4 相關守衛與測試現況

| 測試 | 覆蓋內容 | 結果（SEC-08 回歸 333/333） |
|---|---|---|
| B07-14f | 同對同情境第 2 條 → `[F14_CTX_DAILY]`，關閉不退額度 | PASS |
| B07-14g | 不同情境兩條皆放行 | PASS |
| B07-14h | 反向申請：未結束 `[F14_CTX_OPEN]`，關閉後同日 `[F14_CTX_DAILY]`（雙向共用） | PASS |
| B07-14i／14j／14k | 跨日重置／昨日未結束跨日仍擋／昨日被拒關閉後今日放行 | PASS |
| **B07-14l** | **兩篇未連結帖子各建一條皆放行**（獨立鍵 `standalone:<post_id>`）；同一帖第 2 條 `[F14_CTX_DAILY]` | **PASS（此 PASS 即繞過的實證，見 §2.1）** |
| B07-14m／14n | 自帶 `context_key`／自帶或改 `event_id` → `[F14_CTX_TAMPER]` | PASS |
| **B07-14o** | **直接改 `context_key` 被拒；管理員改 `event_id` 後舊鍵不變、新申請以新鍵派生放行** | **PASS（此 PASS 即拆分的實證，見 §2.2）** |
| B07-14p | 關閉不退額度 | PASS |
| B07-14q | 下架不退額度；已連結帖子軟刪後同情境另一帖重申請 `[F14_CTX_DAILY]` | PASS（**僅覆蓋已連結帖子**，未覆蓋未連結重發） |
| B07-14r／14s | service_role 豁免（同情境同日 2 條放行、稽核列 2 筆；跨日未結束由唯一索引 23505 擋下） | PASS（皆為直連 `psql -U service_role`，未覆蓋 API 路徑） |
| B07-14t | 16 個不同情境：前 15 條放行，第 16 條被 15 條總上限拒絕（非情境上限） | PASS |
| B07-PAR-02／03 | 同向／反向並行建同情境對話，恰一條成功 | PASS |
| B07-PAR-05 | 對話總上限並行競態 | PASS |
| 02c 夾具 | P1–P5 各寫不同 `event_id`（`test-ctx-p1`～`p5`），使基線 C1–C5 同日 5 條合法；P6／P7 保持 `event_id NULL`（走 D-3 fallback） | 僅 B07 庫 |

### 1.5 凍結覆蓋檢查：所有改寫路徑逐項核對

| 改寫路徑 | 一般使用者 | service_role（直接 SQL） | service_role（經 API） | 判定 |
|---|---|---|---|---|
| UPDATE `conversations.context_key` | `[F14_CTX_TAMPER]`（0013 L107–113） | **放行**（回填用，明文豁免） | 被拒（`session_user` 恆為 `authenticator` ≠ `service_role`，R02 §5.3） | 部分覆蓋；直接 SQL 路徑有意保留，但無稽核強制 |
| INSERT／UPDATE `posts.event_id` | `[F14_CTX_TAMPER]`（0013 L198–210） | **放行，無限制、無 DB 稽核**（僅流程要求寫 audit_log） | 放行（`current_user` 判斷，API 下 service_role key 的 `current_user` 即 service_role） | **未覆蓋：唯一的靜默改寫入口，見 §2.2** |
| UPDATE `conversations.post_id`／`initiator_id`／`owner_id` | 拒絕（0003 `guard_conversation_status` UPDATE 分支） | **放行**（該函數開頭即 `if current_user = 'service_role' then return new;`，不可改檢查對 service_role 不生效） | 放行（同上，`current_user` 判斷） | **未覆蓋：對話可被整條改指到另一帖子／另一對，`context_key` 卻保持凍結原值，鍵與帖子脫鉤** |
| UPDATE `conversations.status`／`was_accepted`／`contact_revealed_at`／`created_at` | 狀態機＋各欄位檢查（0003） | 狀態可改（維運）；`contact_revealed_at` 只走管理流程 | 同左 | 覆蓋；與情境鍵無關 |
| `party_lo`／`party_hi` | 生成列，PostgreSQL 拒絕寫入 | 同左（但改 `initiator_id`／`owner_id` 會使生成列自動重算，見上一列） | 同左 | 覆蓋（欄位本身），但上游改寫會連帶重算 |
| DELETE `posts`（硬刪） | 無 DELETE 政策 | `conversations.post_id` 為 `ON DELETE RESTRICT`，有對話的帖子刪不掉 | 同左 | 覆蓋 |
| 軟刪帖子（`deleted_at`） | 不影響鍵；日計數不看 `deleted_at`（14q） | 同左 | 同左 | 覆蓋（下架不退額度） |
| `anonymize_user`（0008／0009） | — | 只改 `author_id`／`title`／`body`／`venue` 等，不觸及 `event_id`／`context_key`（R02 §5.1 已核） | — | 覆蓋 |
| 0013 回填（已有對話列的庫） | — | service_role 按當下 `posts.event_id` 派生舊列鍵 | — | 一次性程序；0013 檔頭註解，未設防誤用 |

**凍結缺口結論：** 凍結只對「一般使用者」完整。對 service_role（直接 SQL），`posts.event_id` 可任意改寫且不留 DB 痕跡，`conversations` 可被改指到另一帖子／另一對而鍵不變。這兩條路徑在現行設計中被當成「管理流程」信任，但 R02 §5.4 的拆分正是經由其中第一條發生的——管理員的**合法糾正操作本身**就是拆分向量，不需要任何惡意。

---

## 2. 繞過向量精確刻畫

### 2.1 V1：未連結帖子重發取全新額度（R02 §5.2，主向量）

**完整路徑（無須管理員、無須特殊權限）：**

1. 作者 A 發未連結帖子 P1（`event_id` 預設 NULL），買家 B 建對話 → 鍵 `standalone:<P1>`，佔用該情境當日額度。
2. A 將同一內容重發為 P2（新 `post_id`；標題／內文改不改皆可，鍵只看 `event_id`／`post_id`，不看內容）→ B 再建對話 → 鍵 `standalone:<P2>`，全新情境，守衛放行。
3. 重複 N 次 → 同一對（A，B）同日就「同一內容」持有 N 條對話，每條被接受後各發 10 條訊息。

**證據：** B07-14l 的 PASS 斷言本身就是此路徑的最小實例（兩篇未連結帖子，同一對，皆放行）。B07-14q 只覆蓋「已連結帖子軟刪後重申請」，其帖子是已連結（`test-ctx-14q`），不覆蓋本路徑。全庫無任何測試覆蓋「重發相同內容的未連結新帖」。

**邊界（有界，非無限）：**
- 每發起人每日 15 條對話總上限（0003 `guard_conversation_daily_limit`）仍生效：同一發起人對同一受害者最多 15 條／日，即 150 條訊息／日——恰好是 F-14-PAIR 原本要消除的騷擾向量（DECISIONS.md F-14-PAIR 條目）。
- 每作者每日 35 帖上限（`guard_post_daily_limit`）限制單一作者的重發數。
- 但 35 帖上限是**按作者**計：不同作者抄襲同一內容重發（V2）時，各自的 35 帖額度獨立，15 條／發起人亦按發起人計；受害者一側沒有任何按「受害者」計的上限。V1 的上限是「每對 15 條／日」，V2 的上限是「每發起人 15 條／日 × 發起人數」。

### 2.2 V2：活動重新關聯拆分額度（R02 §5.4，主向量）

**三種改寫，同一機制（舊鍵凍結＋新鍵派生）：**

| 改寫 | 操作 | 額度效果 |
|---|---|---|
| 補填 `NULL → evt:X` | 帖子先未連結、已有對話後，管理員補填活動 | 舊對話留 `standalone:<post_id>`，新對話取 `evt:X`：同一帖子、同一對、同一日出現兩個額度槽。舊的未結束對話只擋 `standalone` 鍵的新申請，不擋 `evt:X` 的新申請 |
| 改寫 `evt:A → evt:B` | 糾正誤填、改名、合併（管理員打錯字、或 events.json 兩個 id 合併為一） | 同上。B07-14o 第三段親證：關閉舊對話後，新申請以 `evt:test-ctx-14o-changed` 派生且**放行** |
| 斷開 `evt:A → NULL` | 取消連結 | 新對話取 `standalone:<post_id>`，與舊 `evt:A` 槽並存 |

**持續時間：** 日計數的拆分最多一個 UTC 日（次日重置），但未結束檢查的拆分持續到舊對話被關閉——舊鍵的 pending／accepted 對話擋不住新鍵的新申請。部分唯一索引 `uq_conversations_context_open` 亦以 `context_key` 分組，同樣擋不住跨鍵的兩條未結束對話。

**管理員誤填即拆分：** 同一活動的兩篇帖子被填成兩個不同 `event_id`（打錯字、或一篇填活動一篇填獨立鍵）時，兩個鍵各自獨立計數，DB 無法發現。01 §3.2 已揭露為殘留缺口；緩解只有 01 §5.6 建議的定期稽核查詢（未實作）。

### 2.3 V3：軟刪重建（01 §3.3 宣稱與實作不符的第二例）

- 已連結帖子：軟刪不退額度（14q PASS），重發新帖須管理員簽發 `event_id`，管理員填同一 id 即同一鍵——01 §3.3「刪除重建：擋下」**只對此情形成立**。
- 未連結帖子：軟刪舊帖、重發內容相同的新帖 → 新 `post_id` → 新 `standalone` 鍵 → 全新額度。軟刪本身不釋放舊額度（舊對話仍計當日數），但**新帖創造新額度**，淨效果是繞過。01 §3.3 的封堵表沒有區分兩種情形，其「刪除重建：是（擋下）」對未連結帖子不成立。
- 標題／內文改寫不影響鍵（鍵只看 `event_id`／`post_id`），故「改寫標題再重發」與「原文重發」在 DB 眼中完全相同；反之，內容相似度偵測在 DB 層不存在（01 §2.3 已明確否決模糊文字比對作情境識別）。

### 2.4 V4：跨帖合併／別名缺失（同一活動，多個字面 id）

- 活動合併、id 糾正、events.json 人工 id 與自動 id（`auto-berriz-cal-<id>`）並存時，同一真實活動可對應多個字面 `event_id`。
- 不存在任何表或程式能表達「id A 即 id B」：無別名映射、無 `known_events`、無同步（R02 §5.4 全庫 grep 確認）。
- 附帶證據：0012 收藏快照比對同樣以 `e ->> 'id' = event_id` 字串相等，id 改名亦會使快照對不上——同一脆弱性的另一體現（超出本任務範圍，僅供參考；屬 A3／Registry 範圍）。

### 2.5 V5：對話改指（service_role 直接 SQL 路徑，§1.5 第二缺口）

- `UPDATE conversations SET post_id = <另一帖子>`（service_role 直接 SQL）：`guard_conversation_status` 開頭即放行 service_role；`guard_conversation_context_daily_limit` 的 UPDATE 分支只檢查 `context_key` 本身是否變動，不檢查 `post_id`／`party` 是否變動。結果：對話指向新帖子，但 `context_key` 仍是舊帖子的鍵——鍵與帖子脫鉤，之後的計數查詢以脫鉤的鍵為準。
- 同理 `UPDATE conversations SET initiator_id／owner_id`：生成列 `party_lo`／`party_hi` 自動重算，對話被靜默改指到另一對，而鍵不變。
- 現行 migration 中沒有任何語句如此操作（全庫 grep `update public.conversations set` 零命中），故此向量目前只有「誤操作／惡意維運」才會觸發；但凍結語義宣稱「鍵不可改」時，此路徑是未封口的例外，0014 應一併封口（見 §3.5）。

### 2.6 不成立／已封堵的路徑（核查後排除，避免誤修）

| 嘗試 | 結論 |
|---|---|
| 客戶端自帶 `context_key`／`event_id` | 已封堵（14m／14n PASS；0013 L119、L198–210） |
| 反向申請 B→A 另開一條 | 已封堵（14h PASS；生成列＋鎖鍵皆用無向對） |
| 並行雙開同一情境 | 已封堵（PAR-02／03 PASS；建議鎖 20261216＋部分唯一索引） |
| 偽造 `created_at` 洗到昨日 | 已封堵（F-25，`force_created_at_now`；0001） |
| 關閉舊對話洗掉未結束阻擋後同日重開 | 部分成立但符合設計：關閉解除未結束阻擋，但日計數仍擋同日重開（14f／14p PASS） |
| 多帳號倍增 | 已知邊界，不屬本任務（0013／01 §3.3 已登記，V0.3 再處理；本設計不得宣稱解決） |
| 管理員惡意填錯 `event_id` | DB 無法驗證「正確性」，只能做到可稽核＋可歸併（見 §3.4）；值域正確性在 Registry 落地前仍依賴管理員簽發（D-4） |

### 2.7 影響面量化（最壞情形，現行機制下）

| 情境 | 同一對同一日可建對話數 | 訊息數上限 |
|---|---|---|
| 同一活動、已連結、單一 `event_id` | 1（設計目標） | 10 |
| 同一內容、未連結、重發 N 篇（V1） | min(N, 15) | min(N, 15) × 10 |
| 同一帖子、改寫／補填／斷開各一次（V2） | 2（每改寫一次多一個槽；多次改寫累積） | 20（每次改寫多 10） |
| 同一活動、誤填兩個 `event_id`（V4） | 2 | 20 |
| 上述疊加（重發＋改寫） | 15（總上限封頂） | 150 |

---

## 3. 修復設計（migration 0014）

### 3.1 原則與邊界

1. **不動 D-3。** 未連結帖子的對話繼續放行，不引入 `[F14_CTX_UNLINKED]` 拒絕（該拒絕須先修訂 D-3，屬 PM 決策，不屬本輪）。收緊只做「封頂倍增」，不做「禁止未連結」。
2. **不動 D11。** 不改 `evt:` 前綴（不選 A／B／C 三選一中的任何一項）、不加結構化欄位（`conversations` 不新增身份欄位）、不把 `evt-<slug>` 寫入 `posts.event_id`（R02 C5-1 警告：`evt:evt-…` 與新舊命名空間混用）。
3. **不建 Registry。** 不新增 `known_events`／活動主檔／來源同步／存在性檢查（D-4／D06：具體 Event／Context 契約須經 PM 聯合審批後實作）。0014 只建一個過渡用的最小別名表（§3.4），且明文標註為過渡表。
4. **0013 檔案不動。** 0014 以 `CREATE OR REPLACE` 取代兩個守衛函數（`guard_conversation_context_daily_limit`、`guard_post_event_link`）並新增物件；0001–0013 檔案本身零修改。
5. **不動 F-14 數字。** 帖子 35／舉報 10／對話 15、UTC 日邊界、service_role 豁免規則（`session_user` 判斷）皆不動。`session_user`／`auth.role()` 的 API 路徑問題屬任務 A1 範圍，本設計不改任何 `session_user` 判斷（見 §3.7）。
6. **fail-closed 優先。** 別名解析失敗（成環、超深、查無）時拒絕新建對話，不預設放行。

### 3.2 永久 Event UUID 在無 Registry 的現階段如何落地（D05／D06）

**身份模型（依 D05／D06＋RES-006 方案 B，兩層分離）：**

| 層 | 身份 | 格式 | 用途 | 簽發／存放（現階段） |
|---|---|---|---|---|
| 永久身份 | Event UUID | UUID v4，全域唯一，與 slug 一一對應 | 內部唯一鍵；改名／合併／拆分皆不變；永不重用、永不重分配 | 過渡期：版本控管的 JSON sidecar（見下）；Registry 落地時 1:1 匯入 |
| 關聯標籤 | Event slug／`event_id` | 人類可讀 slug（現行為 `data/events.json` 的 `id`：`ive-…`／`auto-…`；Registry 落地後為 `evt-<slug>`） | 關聯欄位（`posts.event_id`、`user_favorites.event_id`）與 `context_key` 派生來源 | 現行人工＋採集流程；0014 不改變其值域 |
| 歷史對照 | `legacy_event_ids`／別名 | 舊 id 字串清單 | 改名／合併／糾正後，舊 id 仍可查、可歸併 | DB 別名表（§3.4，僅供 F-14 歸併）＋ JSON sidecar 的 `history` |

**關鍵定案：`context_key` 繼續由 slug 派生，不由 UUID 派生。** 理由：(a) UUID 在 DB 內尚不存在，派生來源無從讀取；(b) 改由 UUID 派生等於改變情境鍵格式與 D11 決策有關，D11 未批准；(c) D05 的 Artist 模式亦是「UUID 作內部唯一鍵、slug 作關聯值」（RES-006 `association_rule`：關聯一律用 slug，uuid 不得出現在任何關聯欄位），Event 沿用同一模式。UUID 是 Registry 層的身份，slug 是 DB 層的關聯標籤；兩者以對照表銜接，不互相取代。

**過渡期 UUID 簽發（無 Registry 時的具體落地，不屬 0014 migration，屬後續任務）：**

- 新增版本控管檔案 `data/event-identity.json`（與 `data/events.json` 並列，不由每小時抓取流程自動寫入——D07 禁止自行修改正式採集；簽發須經人工覆核後提交）：
  ```json
  {
    "schema_version": "event-identity-1",
    "events": [
      {
        "event_uuid": "<UUID v4，首次出現時簽發，此後永久不變>",
        "canonical_event_id": "<現行 events.json 的 id；Registry 落地後改為 evt-<slug>>",
        "legacy_event_ids": ["<全部舊 id，含人工 id 與 auto-… id，不得刪除>"],
        "status": "active | merged | cancelled",
        "merged_from": ["<被合併進本筆的舊 event_uuid，附 merged_at>"],
        "history": [{"type": "renamed | postponed | merged | split_from", "at": "<UTC>", "source": "<公告／日曆來源>", "note": ""}]
      }
    ]
  }
  ```
- 簽發規則（比照 R06-05 §1.4～§1.6＋C1-4／C4-4）：新活動首次出現即簽發一個 UUID v4（版本位 4、variant 位 8／9／a／b，靜態檢查）；延期／取消／改名／場館變更皆不換 UUID（舊標題移入 `previous_titles`）；合併保留較早建立者的 UUID，被合併筆標 `merged`、不物理刪除、其 `canonical_event_id` 寫入主筆的 `merged_from`；拆分時原 UUID 留給第一場／主活動，新場次配新 UUID，以 `split_from` 關聯；UUID 永不重用。
- 來源映射保留：每筆的 `legacy_event_ids` 須覆蓋其全部歷史 id（含 `ive-…` 人工 id 與 `auto-berriz-cal-<id>` 等自動 id）；`source_record_id`（Berriz 日曆 id／公告 id）寫入 `history` 的 `source`，不另建表。
- 現況提醒：七個 Artist UUID（D05）目前只存在於 RES-006 研究原型 `artists-v2.json`，DB 內無藝人表——Event UUID 的過渡存放方式與此完全對稱（研究／版本控管 JSON 先行，DB 表後行）。七個 UUID 值（供對照，不屬本任務實作範圍）：`ive` 6a5d3421-d604-446d-9d8b-e2d5de08166a、`anyujin` aedcfac7-7016-4e6b-a1f3-67cdd6784bba、`gaeul` a407dc12-5774-441d-8e92-d43190abed2c、`wonyoung` 525d91b9-6238-44d9-a597-26125237356b、`liz` ee1de04d-5064-4017-8663-9ccc9a66b048、`rei` e861d2ce-a42e-47ca-b99d-efe3f5a62efa、`leeseo` 80ca3b72-1148-4f79-9839-a4e16260fa8e。
- Registry 落地時：匯入此 JSON（UUID 1:1 採用，永不重簽）＋匯入 §3.4 的 DB 別名表（轉為 Registry 的 legacy／alias 映射）；`posts.event_id` 切換為 Registry `event_id`（`evt-<slug>`）須另立遷移任務並經 PM 批准，切換前禁止把 `evt-<slug>` 寫入 `posts.event_id`（R02 C5-1）。
- 未決（須 PM 聯合審批，不屬 0014）：`evt-<slug>` 的 slug 生成規則（是否含藝人／類型／日期、多場次後綴、`tour_id` 分配），見 R02 §6.7 第 7 點。

### 3.3 standalone 額度收緊方案（與 D-3 相容）

**方案：每對每日 standalone 槽位上限 K（建議 K＝2），DB 強制。**

- 規則：在既有「同對同情境同日 1 條」（每鍵 1 條）之上，加一層「同對同日、全部 `standalone:` 鍵合計最多 K 條」。K 建議為 **2**，理由：(a) B07-14l（兩篇未連結帖子皆放行）必須繼續 PASS，K≥2 是硬約束；(b) 正常使用是一對在同一日就 1–2 件無活動物品聯絡（例如兩件不同周邊），K＝2 不誤傷；(c) 重發攻擊的收益由 min(N,15) 壓到 2，即 20 條訊息／日／對，回到接近 F-14-PAIR 的設計目標（10 條／日／對，餘 1 條為合法第二件物品的餘裕）；(d) K＝1 會把 14l 打成 FAIL 且誤殺合法第二件物品，K＝3 則把攻擊面放寬 50% 而正常使用幾乎用不到第三槽。
- K 是產品參數，須 PM 批准（比照 F-14 的 35／10／15 經 SEC-07 批准的程序）。若 PM 選 K＝3，機制不變，只改常數與測試預期。
- 實作位置：0014 取代後的 `guard_conversation_context_daily_limit()` 內新增一步驟（僅當派生鍵為 `standalone:` 時執行），在既有未結束／日計數檢查之前或之後皆可（皆為同一函數內、同一交易內；建議放在日計數檢查之後，錯誤前綴區分清楚）。
- 計數：`WHERE context_key LIKE 'standalone:%' AND party_lo／party_hi 相同 AND created_at >= date_trunc('day', now())`，`COUNT(*) >= K` 即拒。由於每鍵每日最多 1 條（既有日計數），此計數等於「當日已用的不同 standalone 鍵數」，無須 `DISTINCT`。
- 並行：取專用建議鎖（見 §3.6），否則兩筆不同鍵的並行寫入可同時通過計數。
- 新錯誤前綴（D-5：DB 只定前綴，文案由 UI V2 契約另定）：**`[F14_CTX_STANDALONE_DAILY]`**（技術訊息：`同一對今日已就多則未連結活動的帖子建立過對話`）。UI 映射須與 `[F14_CTX_DAILY]` 區分（前者是「跨帖合計」，後者是「同情境」）。
- 與既有測試的相容性：14l（2 條）PASS 不變；14t（16 個 `evt:` 情境）不受影響（計數只看 `standalone:` 鍵）；02c 的 P6／P7（未連結）不受影響（基線 C1–C5 皆為 `evt:` 鍵）。

**不採用的方案（附理由）：**

| 方案 | 為何不採用 |
|---|---|
| 未連結帖子一律拒絕 `[F14_CTX_UNLINKED]`（01 §5.1 的 fail-closed 分支） | 須先修訂 D-3（PM 已批准 fallback 放行，理由為多數帖子本就無對應活動）；拒絕會阻斷既有正常對話功能，超出本輪批准範圍。若 PM 日後修訂 D-3，此方案可直接取代本節的 K 上限 |
| standalone 鍵改由內容雜湊派生（`standalone:<author>:<hash(title+body)>`） | 同一作者重發相同內容即同一鍵，理論上最徹底；但 (a) 作者改一個字即換鍵（F-04 允許改內容，改後轉 pending 重審——每次改寫都要重審才換鍵，繞過成本雖高但仍存在）；(b) 兩件不同物品用同一模板文案會誤併（合法對話被誤殺）；(c) 改變派生式會使既有 `standalone:<post_id>` 鍵與新鍵並存於過渡期，舊鍵的未結束對話擋不住新鍵（須另做過渡對照）；(d) 雜湊正規化規則（大小寫／空白／標點）本身須產品定案。列為 V0.3 候選（內容相似度偵測），不屬 0014 |
| 按作者計 standalone 上限（例如每作者每日最多 K 則未連結對話） | 擋不住跨作者抄襲（V2）；且熱門賣家的正常流量會被誤傷。粒度錯誤：騷擾向量是「每對」，上限亦應是「每對」 |
| 只加稽核查詢、不加 DB 上限 | 稽核是事後發現，擋不住當日 150 條訊息；01 §5.6 的稽核查詢至今未實作，單靠它等於不修 |

**殘留風險邊界（採 K 上限後仍存在，須登記）：**
- R-1a：同一對仍可就同一內容建 2 條／日（20 條訊息），不是 1 條。K 是取捨，不是根治；根治須內容層偵測（V0.3）或修訂 D-3。
- R-1b：跨作者抄襲（V2）不受 K 約束：不同作者各有自己的 K。偵測手段只有 §3.5 的重複內容信號查詢（人工覆核），DB 不自動阻擋。
- R-1c：換對（不同買家帳號）不受約束；多帳號倍增仍是已知邊界（V0.3 再處理）。
- R-1d：作者改寫標題／內文後重發，若未觸發任何上限，DB 無法識別為重發（內容比對已否決，見 §2.6）。

### 3.4 活動重新關聯的處理：三選一 → 版本化（推薦）

| 選項 | 內容 | 判定 |
|---|---|---|
| **A. 禁止改寫** | service_role 改 `posts.event_id` 時，若該帖子已有任何對話，即拒絕 | 不推薦為預設。額度保證最強，但阻斷合法糾正（打錯字無法修正、事後補填無法執行），且與 B07-14o 已批准的語義直接衝突；管理員的唯一出路是關閉舊帖、另開新帖——新帖本身就是新 `post_id`，拆分只是換個地方發生。可作「PM 否決別名表時」的退路（見 §5），不作主方案 |
| **B. 版本化（推薦）** | 允許改寫，但必須經版本化程序：改寫自動寫別名＋稽核；守衛計數時以 canonical 歸併別名鍵 | **採用。** 糾正功能保留，額度跟著 canonical 身份走，改寫全程留痕。代價是 B07-14o 的預期必須翻轉（見 §3.4.4），須 PM 批准 |
| **C. 重新派生** | 改寫時把既有對話的 `context_key` 一併改為新鍵 | **拒絕。** (a) 違反 0013 凍結語義（14o 第二段親證舊鍵不變）；(b) 重寫歷史額度紀錄，稽核軌跡被銷毀；(c) 多個舊鍵收斂為一鍵時可能觸發部分唯一索引 23505，使整個改寫交易失敗；(d) 經 API 改 `context_key` 會被 `session_user` 檢查擋下（R02 §5.3），重新派生只能走直接 SQL，與管理流程的 API 路徑不一致；(e) 改寫後再改回會反覆重寫歷史，無法收斂 |

#### 3.4.1 過渡別名表 `public.event_context_aliases`（0014 新增，過渡性質）

```sql
create table public.event_context_aliases (
  alias_event_id     text not null primary key,  -- 舊字面 event_id（例如打錯的 id、被合併的 id）
  canonical_event_id text not null,              -- 正規身份（現行：較早／正確的字面 id；Registry 落地後：evt-<slug>）
  reason             text not null,              -- 改寫原因（合併／糾正／改名），必填
  created_at         timestamptz not null default now(),
  check (alias_event_id <> canonical_event_id)
);
create index if not exists idx_event_context_aliases_canonical
  on public.event_context_aliases (canonical_event_id);
alter table public.event_context_aliases enable row level security;
-- 不建任何 authenticated／anon 政策：預設拒絕；service_role 繞過 RLS（同 audit_log 寫入模式）。
-- 唯讀查詢由管理員／service_role 執行；一般使用者無須讀此表（context_key 派生在守衛內完成）。
```

- **寫入路徑唯一：** 只有 `relink_post_event()`（§3.4.2）可 INSERT。另設觸發器：UPDATE／DELETE 一律拒絕（append-only；canonical 本身日後被合併時，改為新增一列「舊 canonical → 新 canonical」，不改舊列——比照 C4-3／C4-4）。
- **不是 Registry：** 此表只有兩欄身份對照＋原因，不存活動元數據（標題、時間、場館、藝人、來源），不做存在性檢查，不同步 events.json。Registry 落地時，此表全量匯入 Registry 的 legacy／alias 映射後即可退役（由屆時的遷移任務決定，不屬 0014）。
- **解析函數** `resolve_event_canonical(p_event_id text) returns text`（普通函數，`search_path = public`，`STABLE`）：沿 `alias_event_id → canonical_event_id` 追鏈，最多 10 跳，visited 集合防成環；成環或超深即 `raise exception`（fail-closed，拒絕新建對話，不預設放行）；查無別名即回傳原值。
- **等價鍵集合：** 計數查詢須覆蓋「canonical＋全部指向它的別名（含傳遞）」，以 `context_keys_for_canonical(canonical) returns text[]`（或遞迴 CTE）取得，查詢用 `context_key = ANY(v_keys)`。新對話的派生鍵一律取 canonical（`'evt:' || canonical`），故新寫入的鎖鍵（20261216，第二鍵）本身已是 canonical，別名鍵只出現在舊列中。

#### 3.4.2 版本化程序 `relink_post_event(p_post_id uuid, p_new_event_id text, p_reason text)`

`SECURITY DEFINER`，`search_path = public`；開頭檢查 `session_user = 'service_role'` 否則拒絕（見 §3.7 的 API 路徑限制——現階段此程序只走直接 SQL／管理流程）。

1. 取帖子級建議鎖（第一鍵 20261218，第二鍵 `hashtext(p_post_id::text)`），與守衛的讀取互斥（見 §3.6）。
2. 讀舊 `event_id`；帖子不存在即拋錯；新舊相同即冪等返回（不寫別名、不寫稽核）。
3. `p_reason` 為空即拒絕（原因必填；DB 無原因欄位，故原因寫入 action 文字與別名表 `reason` 欄）。
4. 若帖子已有任何對話（不論狀態）且舊值非 NULL：INSERT 別名列（舊 → 新，`reason`＝`p_reason`）。舊值為 NULL（補填）時無別名可寫，跳過（跨家族殘留由 §3.4.3 的檢查覆蓋）。
5. 設交易級標記 `set_config('app.relink_via_procedure', 'true', true)` 與 `set_config('app.relink_reason', p_reason, true)`，再 `UPDATE posts SET event_id = p_new_event_id`。此 UPDATE 觸發 §3.4.3 的連結守衛：守衛見標記即放行，並以同一標記取原因寫稽核列；無標記的直接改寫按 §3.4.3 被拒。標記是程序護欄、不是安全邊界（service_role 本可自行設標記；但任何路徑的改寫皆由守衛寫稽核列，靜默改寫不存在）。
6. 返回新 canonical。

#### 3.4.3 連結守衛取代（0014 `CREATE OR REPLACE guard_post_event_link()`）

保留 0013 的全部規則（一般使用者 INSERT 自帶／UPDATE 改 `event_id` → `[F14_CTX_TAMPER]`），新增：

- service_role UPDATE 改 `event_id` 時：
  - 若帖子已有任何對話，且無 `app.relink_via_procedure` 標記 → 拒絕，新錯誤前綴 **`[F14_CTX_RELINK]`**（技術訊息：`活動重新關聯須經版本化程序 relink_post_event，禁止直接改寫`）。此為管理員路徑的錯誤，一般使用者永遠見不到；UI V2 契約只需登記前綴，不須配用戶文案。
  - 若帖子尚無對話：直接改寫放行（初次連結／發布前糾正，無額度歷史可拆分）。
  - 無論哪條放行路徑，守衛本身 INSERT 一列 `audit_log`（`action = 'post.event_link.changed: <舊> -> <新> | reason: <原因或「直接改寫（無對話）」>'`，`target_type = 'posts'`，`target_id = post_id`，`actor_id = auth.uid()`）。稽核列由守衛寫，不依賴呼叫方記得寫入（同 0013 的 service_role 豁免稽核模式）。`actor_id` 為 NULL 的限制與 R02 §5.3 相同（直連 SQL 無 JWT、service_role key 無 `sub`），須登記。
- 0013 檔頭「事後糾正須同步寫 audit_log，由管理流程負責」的流程要求，自 0014 起改為 **DB 強制**：任何 `event_id` 改寫皆留痕，無例外。

#### 3.4.4 對 B07-14o 的影響（預期翻轉，須 PM 批准）

現行 14o 第三段：關閉舊對話後，新申請以新鍵派生且**放行**。採版本化後：

- 14o 的管理員改鍵步驟必須改走 `relink_post_event()`（直接 UPDATE 改為 `[F14_CTX_RELINK]` 拒絕，見新測試 14x）。
- 程序自動寫別名 `test-ctx-14o → test-ctx-14o-changed`；新申請派生 canonical 鍵 `evt:test-ctx-14o-changed`，日計數查詢以等價鍵集合 `{evt:test-ctx-14o, evt:test-ctx-14o-changed}` 計數，舊對話（當日已關閉）仍計 1 條 → 新申請改被 **`[F14_CTX_DAILY]` 拒絕**。
- 次日（回填昨日對話的夾具方式，見 14i／14k 模式）重申請放行，鍵為 canonical。
- 這是修復的定義本身，不是測試調整：若 14o 保持「放行」預期，則 §5.4 的拆分原封不動。**14o 重寫須與 0014 同批批准**，不可只批 migration、不批測試預期變更。

#### 3.4.5 跨家族檢查：同一帖子、同一對，不論鍵為何只算一個名額

別名歸併覆蓋 `evt:` 家族內部的改寫，但覆蓋不了 `standalone:` ↔ `evt:` 的轉換（standalone 鍵是帖子綁定、不是活動字面，無法寫別名）。0014 在取代後的情境守衛中加兩道檢查（與既有檢查同一函數、同一交易內）：

- 未結束檢查（跨家族）：同一 (對，帖子) 在**等價鍵集合之外**已有 `pending`／`accepted` 對話 → `[F14_CTX_OPEN]`。
- 日計數檢查（跨家族）：同一 (對，帖子) 在等價鍵集合之外當日已有任何狀態對話 → `[F14_CTX_DAILY]`。
- 覆蓋情形：補填 `NULL → evt:X` 後同日新申請（舊 standalone 對話仍計）、斷開 `evt:A → NULL` 後同日新申請、0014 部署前遺留的無別名舊鍵（fail-closed）。
- 與 14o 的關係：14o 無 standalone 歷史，故此檢查不影響 14o 的翻轉判定（翻轉由別名歸併造成）；與 14l 的關係：14l 是兩篇**不同**帖子，每帖各自檢查，不受影響；與 14t 的關係：皆為 `evt:` 鍵、不同帖子，不受影響。

### 3.5 情境守衛取代（0014 `CREATE OR REPLACE guard_conversation_context_daily_limit()`）

在 0013 邏輯基礎上改動（其餘逐字保留，含 service_role 豁免＋稽核、鎖 20261216、日計數、未結束檢查、NOT NULL 不變）：

1. **UPDATE 分支擴充（封口 §2.5）：** 除 `context_key` 改動外，`post_id`／`initiator_id`／`owner_id` 改動亦一律拒絕，**含 service_role**（`[F14_CTX_TAMPER]`）。依據：全庫 grep 確認現行 migration 沒有任何語句 UPDATE 這三欄（回填走 INSERT、匿名化不碰對話三欄、刪除流程只改狀態）；日後維運若真有需要，須另立 migration＋批准，不得以直接 SQL 改指。若實作核對發現 Edge Function 或刪除流程有此類 UPDATE，須先列出並取得例外批准，不得靜默放行。
2. **INSERT 派生 canonical 化：** 讀 `posts.event_id` 後，`v_canonical := resolve_event_canonical(v_event_id)`，`new.context_key := 'evt:' || v_canonical`。`standalone:` 分支不變。
3. **計數查詢等價鍵化：** 未結束檢查與日計數檢查的 `context_key = new.context_key` 改為 `context_key = ANY(v_keys)`，其中 `v_keys := context_keys_for_canonical(v_canonical)`（含 canonical 本身＋全部傳遞別名）。新寫入的鎖鍵仍為 `new.context_key`（已是 canonical），故同一 canonical 的並行寫入仍序列化於同一把鎖（見 §3.6）。
4. **跨家族檢查：** §3.4.5 的兩道檢查，置於既有檢查之後、返回之前。
5. **standalone 上限檢查：** §3.3 的 K 上限，置於日計數檢查之後（僅 `standalone:` 分支執行）。
6. **service_role 豁免不變：** 豁免仍只跳過檢查（未結束／日計數／跨家族／K 上限），不跳過派生（派生改為 canonical 化後，service_role 建立的對話亦取 canonical 鍵——14r／14s 的夾具無別名，鍵值不變，PASS 不受影響）。豁免稽核列寫入不變。

### 3.6 鎖順序（新增兩把鎖，順序固定）

現況第一鍵：`20261202`（訊息）、`20261208`／`20261210`（刪除流程）、`20261214`（日上限三守衛）、`20261216`（情境）。0014 新增：

| 第一鍵 | 粒度 | 用途 | 取鎖點 |
|---|---|---|---|
| `20261218` | 帖子（第二鍵 `hashtext(post_id::text)`） | 序列化「同一帖子的重新關聯」與「同一帖子的對話建立」，使守衛讀到的 `event_id` 與計數不被中途改寫 | 情境守衛 INSERT 分支最先；`relink_post_event()` 開頭 |
| `20261217` | 無向對（第二鍵 `hashtext('standalone:' \|\| party_lo \|\| ':' \|\| party_hi)`） | 序列化「同一對的 standalone 上限計數」，否則兩筆不同鍵的並行寫入可同時通過 K 計數 | 情境守衛 INSERT 分支，僅 `standalone:` 分支、於 20261216 之前 |
| `20261216` | （情境鍵，無向對） | 既有 | 不變 |
| `20261214` | 發起人 | 既有 15 條總上限 | 不變（在情境守衛之後的既有觸發器內） |

**全域取鎖順序（所有交易一致）：** `20261218` → `20261217`（僅 standalone 分支）→ `20261216` → `20261214`。無任何路徑以相反順序取其中兩把鎖，故無死結循環。代價：同一帖子的對話建立在帖子鎖上序列化（不同對亦同），以本站量級可忽略；須在回歸中以 PAR-06～08 驗證無死結（見 §6）。

### 3.7 與任務 A1 的邊界（service_role／`session_user`，本設計不動）

- 0014 不改任何 `session_user` 判斷：情境守衛的豁免、`relink_post_event()` 的身份檢查皆沿用 `session_user = 'service_role'`。經 API 以 service_role key 呼叫時 `session_user` 恆為 `authenticator`，故 (a) API 路徑的管理員代發仍受限額約束（R02 §5.3，fail-closed，現況保留）；(b) `relink_post_event()` 經 API（RPC）呼叫會被身份檢查拒絕，**現階段只走直接 SQL／管理流程**。是否改為 `auth.role() = 'service_role' OR session_user = 'service_role'` 雙條件，屬任務 A1 的設計範圍，本設計不預設、不代決；A1 定案後，0014 的實作須同步跟進（屆時以追蹤 migration 調整，不改 0014 檔案）。
- 同理，`guard_post_event_link` 沿用 `current_user` 判斷（0013 原樣），經 API 的 service_role 寫 `event_id` 不受影響（R02 §5.1 已核：兩守衛在 API 路徑行為不一致是已知現況）。
- `audit_log.actor_id` 為 NULL 的限制（R02 §5.3 3b）同樣適用於 §3.4.3 的改寫稽核列：列只證明「發生過一次改寫」，無法歸屬到管理員個人；原因寫入 action 文字彌補一半，歸屬須由管理流程的外部紀錄補足。

### 3.8 部署時一次性回填（0014 套用說明，非 schema）

- 0014 首次套用在已有對話列的庫上時，須先執行一次性 service_role 腳本：對每篇已有對話的帖子，取其對話 `context_key` 中全部不同的舊字面 `event_id`（`evt:` 後綴），凡與當下 `posts.event_id` 不同者，寫入別名列（舊 → 當下，`reason = '0014 backfill：部署前歷史鍵歸併'`）。此後 §3.5 的一致性視圖應為空（見新測試 14ac 的部署版斷言）。
- 0013 檔頭的回填註解（已有對話列須先回填 `context_key` 再收緊 NOT NULL）不受 0014 影響；0014 不改 `context_key` 的 NOT NULL 約束。
- 若 0014 與 0001–0013 同批首次套用（D-7 未定），庫內尚無對話列，回填腳本無事可做，但仍須執行一次以證明視圖為空。

---

## 4. SQL 草案（0014，設計草稿——不是可執行的 migration）

> 檔名建議：`supabase/migrations/20261202000014_context_integrity.sql`（檔名由協調員確認）。
> 以下為邏輯草稿，供實作員逐行轉寫為 migration；實作時須另行批准並完整回歸。
> 草稿刻意省略與 0013 相同的段落（以「沿用 0013」標示），只寫新增／改動處。

```sql
-- ============ 0014：standalone 上限＋活動重新關聯版本化＋context_key 一致性 ============
-- 決策：D-3 不動（未連結繼續放行）；D-4／D06（Registry 介面未定，本檔不建 Registry）；
--   D11 未批准（不改 evt: 前綴、不加結構化欄位、不寫 evt-<slug> 進 posts.event_id）。
-- 0001–0013 檔案不動；本檔以 CREATE OR REPLACE 取代 0013 的兩個守衛函數。

-- ---------- (a) 過渡別名表：僅供 F-14 額度歸併，不是 Registry ----------
create table if not exists public.event_context_aliases (
  alias_event_id     text not null primary key,
  canonical_event_id text not null,
  reason             text not null,
  created_at         timestamptz not null default now(),
  check (alias_event_id <> canonical_event_id)
);
create index if not exists idx_event_context_aliases_canonical
  on public.event_context_aliases (canonical_event_id);
alter table public.event_context_aliases enable row level security;
-- 無 authenticated／anon 政策（預設拒絕）；service_role 繞過 RLS。
-- 寫入只走 relink_post_event()；UPDATE／DELETE 由下方觸發器一律拒絕（append-only）。

-- 別名解析：追鏈最多 10 跳；成環或超深即拋錯（fail-closed）。
create or replace function public.resolve_event_canonical(p_event_id text)
returns text language plpgsql stable set search_path = public as $$
declare v_current text := p_event_id; v_next text; v_seen text[] := '{}'; i int := 0;
begin
  if v_current is null then return null; end if;
  loop
    if v_current = any(v_seen) then
      raise exception '活動別名成環，無法解析：% ', p_event_id;
    end if;
    v_seen := v_seen || v_current;
    select canonical_event_id into v_next
      from public.event_context_aliases where alias_event_id = v_current;
    if not found or v_next is null then return v_current; end if;
    v_current := v_next; i := i + 1;
    if i > 10 then raise exception '活動別名鏈過深，無法解析：%', p_event_id; end if;
  end loop;
end; $$;

-- 等價鍵集合：canonical 本身＋全部（傳遞）指向它的別名，轉為 context_key 陣列。
-- 實作：遞迴 CTE 由 canonical 反向展開 alias_event_id；回傳 text[]（含 'evt:' 前綴）。
create or replace function public.context_keys_for_canonical(p_canonical text)
returns text[] language sql stable set search_path = public as $$
  with recursive eq(x) as (
    select p_canonical
    union
    select a.alias_event_id from public.event_context_aliases a join eq on a.canonical_event_id = eq.x
  )
  select array_agg('evt:' || x) from eq;
$$;

-- ---------- (b) 版本化程序：活動重新關聯的唯一入口 ----------
create or replace function public.relink_post_event(
  p_post_id uuid, p_new_event_id text, p_reason text)
returns text language plpgsql security definer set search_path = public as $$
declare v_old text; v_has_conv boolean;
begin
  if session_user <> 'service_role' then
    raise exception '只有 service_role 可以重新關聯活動';
  end if;
  if p_reason is null or btrim(p_reason) = '' then
    raise exception '重新關聯須填寫原因';
  end if;
  perform pg_advisory_xact_lock(20261218, hashtext(p_post_id::text));
  select event_id into v_old from public.posts where id = p_post_id;
  if not found then raise exception '找不到對應帖子'; end if;
  if v_old is not distinct from p_new_event_id then return p_new_event_id; end if; -- 冪等
  select exists (select 1 from public.conversations where post_id = p_post_id) into v_has_conv;
  if v_has_conv and v_old is not null then
    insert into public.event_context_aliases (alias_event_id, canonical_event_id, reason)
    values (v_old, p_new_event_id, p_reason)
    on conflict (alias_event_id) do nothing; -- 已有別名列時不覆寫（append-only）
  end if;
  perform set_config('app.relink_via_procedure', 'true', true);
  perform set_config('app.relink_reason', p_reason, true);
  update public.posts set event_id = p_new_event_id where id = p_post_id;
  return p_new_event_id;
end; $$;
-- 註：UPDATE 觸發取代後的 guard_post_event_link（見 (c)），守衛見標記即放行並寫稽核列。
-- 經 API（RPC）呼叫時 session_user 恆為 authenticator，身份檢查會拒絕——現階段只走直接 SQL，
-- 雙條件修正屬任務 A1 範圍（見 §3.7），本檔不代決。

-- ---------- (c) 連結守衛取代：一般使用者規則不變；service_role 直接改寫受限＋一律稽核 ----------
-- （沿用 0013 guard_post_event_link 的非 service_role 分支，逐字保留。）
-- 新增（UPDATE 分支，service_role）：
--   if new.event_id is distinct from old.event_id then
--     if exists (select 1 from public.conversations where post_id = new.id)
--        and current_setting('app.relink_via_procedure', true) is distinct from 'true' then
--       raise exception '[F14_CTX_RELINK] 活動重新關聯須經版本化程序 relink_post_event，禁止直接改寫';
--     end if;
--     insert into public.audit_log (actor_id, action, target_type, target_id) values (
--       auth.uid(),
--       'post.event_link.changed: ' || coalesce(old.event_id, '(未連結)') || ' -> '
--         || coalesce(new.event_id, '(未連結)') || ' | reason: '
--         || coalesce(current_setting('app.relink_reason', true), '直接改寫（無對話）'),
--       'posts', new.id);
--   end if;
-- 註：稽核列寫入點在 BEFORE 觸發器內；若本次 UPDATE 隨後被其他守衛拒絕，交易回滾一併撤銷本列，
--   與 0013 的 service_role 豁免稽核同一模式。

-- ---------- (d) 別名表守衛：append-only＋INSERT 稽核 ----------
create or replace function public.guard_event_context_aliases()
returns trigger language plpgsql set search_path = public as $$
begin
  if tg_op = 'INSERT' then
    insert into public.audit_log (actor_id, action, target_type, target_id) values (
      auth.uid(),
      'event.alias.created: ' || new.alias_event_id || ' -> ' || new.canonical_event_id
        || ' | reason: ' || new.reason, 'event_context_aliases', null);
    -- 註：audit_log.target_id 為 uuid，別名表主鍵為 text，故 target_id 取 NULL，
    --   身份寫入 action 文字；若屆時 audit_log 有 target 欄位擴充，再行調整（D11 範圍外）。
    return new;
  end if;
  raise exception '活動別名一經建立不得修改或刪除';
end; $$;
create trigger trg_event_context_aliases_guard
  before insert or update or delete on public.event_context_aliases
  for each row execute function public.guard_event_context_aliases();

-- ---------- (e) 情境守衛取代：0013 邏輯＋四處改動 ----------
-- 改動 1（UPDATE 分支）：除 context_key 外，post_id／initiator_id／owner_id 改動亦拒絕（含 service_role）。
--   if new.post_id is distinct from old.post_id
--      or new.initiator_id is distinct from old.initiator_id
--      or new.owner_id is distinct from old.owner_id then
--     raise exception '[F14_CTX_TAMPER] 不允許修改對話關聯';
--   end if;
-- 改動 2（INSERT 派生）：v_canonical := resolve_event_canonical(v_event_id)；
--   new.context_key := 'evt:' || v_canonical；standalone 分支不變。
-- 改動 3（INSERT 檢查）：未結束／日計數的 `context_key = new.context_key`
--   改為 `context_key = ANY(v_keys)`，v_keys := context_keys_for_canonical(v_canonical)；
--   鎖鍵仍用 new.context_key（已是 canonical）。
--   另加跨家族檢查（同一 (對，帖子)、等價鍵集合之外）：
--     open_other：status in ('pending','accepted') and post_id = new.post_id
--       and context_key <> ALL(v_keys) → '[F14_CTX_OPEN]'；
--     today_other：created_at >= date_trunc('day', now()) and post_id = new.post_id
--       and context_key <> ALL(v_keys) → '[F14_CTX_DAILY]'。
-- 改動 4（INSERT 檢查，僅 standalone 分支）：取鎖 20261217 後計數
--   select count(*) into v_standalone from public.conversations
--     where context_key like 'standalone:%' and party_lo = ... and party_hi = ...
--       and created_at >= date_trunc('day', now());
--   if v_standalone >= 2 then raise exception
--     '[F14_CTX_STANDALONE_DAILY] 同一對今日已就多則未連結活動的帖子建立過對話'; end if;
--   （常數 2 即 K，須 PM 批准；見 §3.3。）
-- 鎖順序（固定）：20261218（帖子，最先）→ 20261217（僅 standalone 分支）
--   → 20261216（情境，既有）→ 20261214（15 條總上限，既有觸發器）。
-- 其餘（拒絕自帶鍵、service_role 豁免＋稽核、NOT NULL）沿用 0013，逐字保留。

-- ---------- (f) 一致性驗證視圖（唯讀） ----------
create or replace view public.v_context_key_audit as
select c.id as conversation_id, c.post_id, c.context_key,
       p.event_id as current_event_id,
       case
         when c.context_key not like 'evt:%' and c.context_key not like 'standalone:%'
           then '未知前綴'
         when c.context_key like 'standalone:%'
              and c.context_key <> 'standalone:' || c.post_id::text
           then 'standalone 鍵與帖子不符'
         when c.context_key like 'evt:%'
              and substr(c.context_key, 5) <> public.resolve_event_canonical(p.event_id)
              and not (substr(c.context_key, 5) = any (
                select alias_event_id from public.event_context_aliases
                where canonical_event_id = public.resolve_event_canonical(p.event_id)))
           then 'evt 鍵既非當下 canonical、亦非其別名'
         else null end as anomaly
from public.conversations c join public.posts p on p.id = c.post_id;
-- 用法：select * from public.v_context_key_audit where anomaly is not null;
-- 正常狀態應為 0 列。說明：0014 部署前遺留的舊鍵若無別名列，會落入第三類——
-- 部署時先跑 §3.8 的一次性回填腳本再驗收。
-- 註：視圖依賴 resolve_event_canonical；p.event_id 為 NULL 時 resolve 回傳 NULL，
--   第三類條件中的 substr(...) <> NULL 為 NULL（不成立），故當下未連結帖子的舊 evt 鍵
--   不會被第三類檢出——該情形由跨家族檢查在寫入時攔截，視圖另以「當下未連結但鍵為 evt:」
--   列入月度稽核查詢（見 §4 查詢 Q-04）。
```

---

## 5. 分類：0014 可做／Registry／D11 暫緩

| 項目 | 分類 | 說明 |
|---|---|---|
| standalone 每對每日上限 K（建議 2）＋`[F14_CTX_STANDALONE_DAILY]` | **0014** | D-3 相容；只改守衛函數＋鎖 |
| 過渡別名表＋解析＋等價鍵計數 | **0014** | 最小過渡表，明文標註非 Registry；Registry 落地時匯入後退役 |
| `relink_post_event()` 程序＋直接改寫禁令 `[F14_CTX_RELINK]`＋改寫稽核（DB 強制） | **0014** | 取代 `guard_post_event_link`；程序身份檢查沿用 `session_user`（A1 另議） |
| 跨家族檢查（standalone ↔ evt） | **0014** | 同一函數內新增檢查 |
| 對話改指封口（`post_id`／`party` 不可改，含 service_role） | **0014** | 情境守衛 UPDATE 分支擴充 |
| 一致性視圖 `v_context_key_audit`＋月度稽核查詢 | **0014** | 唯讀；部署回填腳本見 §3.8 |
| B07-14o 預期翻轉（新申請同日改拒） | **0014（須 PM 批准）** | 修復定義本身；見 §3.4.4 |
| Event UUID 簽發＋`data/event-identity.json` sidecar＋`legacy_event_ids` 保留 | **0014 設計、實作另立任務** | 不由 migration 做；JSON 不進 DB；簽發須人工覆核後提交，不走每小時抓取 |
| 活動註冊表（`known_events`、存在性檢查／FK、來源同步、slug 生成規則） | **Event Registry（等 PM 介面）** | D06 明言具體契約須 PM 聯合審批；0014 不得先建 |
| `posts.event_id` 切換為 `evt-<slug>`、收藏關聯切換 | **Registry 切換任務（等 PM 批准）** | 切換前禁止寫入（R02 C5-1）；R06-05 §1.6 遷移期規則 |
| `evt:` 前綴三選一（A 維持／B 改 `f14-ctx:`／C 結構化欄位） | **D11 未批准，暫緩** | 0014 不決定、不預設、不寫成已定案；canonical 欄位、UUID 欄位皆不加 |
| `[F14_CTX_UNLINKED]` 拒絕未連結帖子 | **須修訂 D-3 後才可做** | 不屬 0014；若 PM 修訂 D-3，可取代 K 上限 |
| 內容雜湊／相似度偵測、重複內容自動阻擋 | **V0.3 候選** | 見 §3.3 不採用表；0014 只給信號查詢（§4 Q-05） |
| 多帳號倍增 | **已知邊界，V0.3** | 不屬本任務；不得宣稱解決 |
| `session_user` → `auth.role()` 雙條件 | **任務 A1** | 本設計不動；A1 定案後以追蹤 migration 跟進 |

---

## 6. 受影響測試 ID 及新增測試計畫

### 6.1 受影響的既有測試

| 測試 | 影響 | 0014 後預期 |
|---|---|---|
| **B07-14o** | **預期翻轉（須 PM 批准）** | 直接 UPDATE 改 `event_id` → `[F14_CTX_RELINK]`；改走程序＋別名後，同日新申請 → `[F14_CTX_DAILY]`（舊對話已關閉仍計）；次日放行，鍵為 canonical。測試檔須重寫三段式結構 |
| B07-14l | 預期不變；K 值的下界證明 | 2 條皆放行 PASS（K＝2 時恰好通過；K＝1 會 FAIL，故 K≥2 是硬約束） |
| B07-14f／14g／14h／14i／14j／14k／14p／14q | 預期不變 | 皆為 `evt:` 單鍵、無改寫、無 standalone 歷史；別名表為空時等價鍵集合即單鍵，邏輯與 0013 一致 |
| B07-14m／14n | 預期不變 | 偽造拒絕路徑未動；14n 另須確認：一般使用者改 `event_id` 仍為 `[F14_CTX_TAMPER]`（非 `[F14_CTX_RELINK]`，後者只針對 service_role 直接改寫） |
| B07-14r／14s | 預期不變 | service_role 豁免檢查不變；派生改 canonical 化，但夾具無別名，鍵值不變；稽核列 2 筆不變 |
| B07-14t | 預期不變 | 16 個 `evt:` 情境；K 上限只計 `standalone:` 鍵 |
| B07-PAR-02／03 | 預期不變（結果），鎖順序備註 | 恰一條成功；須確認新增的 20261218 帖子鎖不改變結果（只增加序列化） |
| B07-PAR-05 | 預期不變 | 總上限競態與 standalone 上限正交 |
| R-85（SECURITY DEFINER 清單） | 須更新 | 17 → **18**（新增 `relink_post_event`；`resolve_event_canonical`／`context_keys_for_canonical`／`guard_event_context_aliases` 為普通函數） |
| 物件計數（全量重建實測） | 須重算 | 表 18 → **19**；函數 42 → **44**；觸發器 distinct 62 → **63**（新增別名表守衛）；索引（遷移層）51 → **53**（別名 PK＋canonical 索引）；視圖 ＋1（`v_context_key_audit`，不計入既有物件計數口徑，另行登記）。**以上皆為預估，以實作後全量重建實測為準，不得照抄** |
| 02c 夾具 | 不變 | P1–P5 各不同 `event_id`；P6／P7 保持 NULL |
| G-17（reviews INSERT 收回探針） | 不變 | 0014 不碰 reviews |

### 6.2 新增測試（新檔 `dbtest/17-sec09-context-tests.sql`，接在 16 號套件之後執行）

夾具約定（實作前須全庫 grep 確認無重用；本節所列 ID 已於 2026-12-04 對 `dbtest/*.sql`、`dbtest/*.sh`、`supabase/migrations/*.sql` 核對無衝突，`stage-b/` 下的歷史副本除外）：
- 新用戶：U20＝`20202020-2020-4202-8202-020202020202`、U21＝`21212121-2121-4212-8212-121212121212`、U22＝`23232323-2323-4232-8232-323232323232`（須先寫入 `02a-users.sql` 模式的 profiles／preferences 列，或於 17 號檔首以 service_role 建置——由實作員定，須與既有建置方式一致）。
- 新帖子：`aaaaaaaa-16a1-…`～`aaaaaaaa-16xx-…`（`16` 前綴段）；新對話：`bbbbbbbb-16a1-…`～`bbbbbbbb-16xx-…`。
- 每日預算：新測試一律用新對（U20→U21、U22→U21、U21→U20），不用 U6／U7——U6 在 14 系列已用 14／15 條（見 16-b07-tests.sql 檔頭預算註解），再用即撞 15 條總上限。每個新測試的對話數須在檔頭逐項列預算（比照 16 號檔做法）。
- 情境鍵命名：新測試用 `test-ctx-15x`／`test-ctx-16x` 前綴（已核對 `test-ctx-15`／`test-ctx-16` 在現行測試檔中無使用）。

| ID | 目的 | 步驟摘要 | 預期 |
|---|---|---|---|
| B07-14u | 重發封頂（V1 主測試） | 同作者、同內容、三篇未連結帖；同對（U20→U21）同日各建一條 | 第 1、2 條 PASS（鍵各為 `standalone:<post>`）；第 3 條 `[F14_CTX_STANDALONE_DAILY]` |
| B07-14v | 跨作者抄襲為殘留（V2） | 兩作者各發一篇內容相同未連結帖；同買家分別向兩人各建一條 | 兩條皆 PASS（K 按對計，不同對不受限）；重複內容信號查詢（§4 Q-05）回傳 ≥2 列（偵測不斷言阻擋） |
| B07-14w | 版本化改寫＋別名歸併（V2 主測試） | 帖子 `evt:A`，對話建好關閉；service_role 經 `relink_post_event(A→B)`；同日新申請；另以昨日回填方式驗證次日 | 同日新申請 `[F14_CTX_DAILY]`；別名表有 `A→B` 列；audit_log 有改寫列；次日新申請 PASS，鍵 `evt:B` |
| B07-14x | 直接改寫禁令 | 有對話的帖子：service_role 直接 UPDATE `event_id`；無對話的帖子：同樣操作 | 前者 `[F14_CTX_RELINK]`，值不變、無稽核列；後者放行（初次連結路徑保留） |
| B07-14y | 別名鏈＋稽核＋成環拒絕 | 程序連續改寫 A→B→C；查別名表、audit_log；再試 C→A | 解析 A 得 C；兩筆別名列＋兩筆稽核列皆在；C→A 的程序呼叫被拒（成環，fail-closed），值不變 |
| B07-14z | 跨帖合併歸併（V4） | 帖 1 `evt:A`、帖 2 `evt:B`；註冊別名 A→B（經程序改寫帖 1 或直接由管理流程註冊——實作時定，須與 §3.4.2 一致）；帖 1 對話建好關閉後，同對在帖 2 同日申請；另測未結束情形 | 關閉後同日 `[F14_CTX_DAILY]`；未結束時 `[F14_CTX_OPEN]` |
| B07-14aa | 補填跨家族（NULL→evt） | 未連結帖，對話建好關閉；程序補填 `NULL→evt:X`；同日新申請；次日重申請 | 同日 `[F14_CTX_DAILY]`（跨家族檢查）；次日 PASS，鍵 `evt:X` |
| B07-14ab | 斷開跨家族（evt→NULL） | 已連結帖，對話建好關閉；程序斷開 `evt:X→NULL`；同日新申請 | 同日 `[F14_CTX_DAILY]`（跨家族檢查）；新鍵為 `standalone:<post_id>`（次日） |
| B07-14ac | 改指封口＋視圖為空 | service_role 直接 UPDATE `conversations.post_id`／`initiator_id`／`owner_id`；查 `v_context_key_audit` | 三者皆 `[F14_CTX_TAMPER]`；視圖 `anomaly is not null` 為 0 列 |
| B07-14ad | service_role 派生 canonical 化 | 帖子經程序改寫 A→B 後，service_role 在該帖建對話 | 鍵為 `evt:B`（非字面 A）；豁免稽核列照常寫入 |
| B07-PAR-06 | standalone 上限並行競態 | 同對當日已有 1 條 standalone 對話；兩會話同時在兩篇新未連結帖各建一條 | 恰一條成功，另一條 `[F14_CTX_STANDALONE_DAILY]` |
| B07-PAR-07 | 別名等價並行競態 | 帖 1 `evt:A`（別名 A→B）、帖 2 `evt:B`；兩會話同時為同對各建一條 | 恰一條成功，另一條 `[F14_CTX_OPEN]` 或 `[F14_CTX_DAILY]`（以先提交者為準，兩者皆為正確拒絕） |
| B07-PAR-08 | 改寫與建立並行 | 一會話執行 `relink_post_event`，另一會話同時為同帖同對建對話 | 無死結、無例外崩潰；事後視圖為空；最終狀態為兩種合法結果之一（建立先於改寫：舊鍵；建立後於改寫：新 canonical 鍵），不得出現第三種鍵 |

**回歸總數預估：** 333（SEC-08 基準）＋ 13（14u～14ad 計 10 項＋PAR-06～08 計 3 項）＝ **346**，14o 為改寫不計新增。**預估須以實作後全量重建實測為準**，且須跑標準、重複、反序三輪（比照 SEC-08），另加 baseline-last 探針（預期維持 5 項 FAIL：R-27、R-35、R-48、G-01、R-88，D-FINALQA-01 登記不變）。

### 6.3 夾具與執行順序注意事項

- 17 號檔須接在 16 號檔之後執行（`rebuild-b07.sh` 迴圈參數化加入 17；基線先順序不變，D-FINALQA-01 選項 A）。
- 14w／14aa／14ab 的「次日」驗證沿用 14i／14k 模式：service_role 以昨日日期建立並關閉對話（`created_at = now() - interval '1 day'`），tester 今日重申請。
- 14y 的成環測試須注意：程序內的別名 INSERT 用 `on conflict do nothing`，成環的拒絕發生在**解析**時（`resolve_event_canonical` 拋錯），不是寫入時——測試應斷言「寫入 C→A 後，解析 A 拋錯」或「程序拒絕寫入成環列」二者之一，實作時擇一並寫明（本設計建議：寫入時即檢查——`relink_post_event` 在 INSERT 別名前先解析 `resolve_event_canonical(新值)` 是否回指舊值，若是即拒絕；此檢查列入實作清單）。
- 02b／02c 不動；14 系列的 U6 預算註解須在 16 號檔頭補一句「17 號檔不用 U6／U7」（或由實作員在 17 號檔頭載明）。

---

## 7. 風險及殘留（0014 後仍存在者）

| 編號 | 事項 | 性質 |
|---|---|---|
| R-1a | 同一對仍可就同一內容建 2 條 standalone 對話／日（20 條訊息） | 已知殘留（K＝2 的取捨）；根治須內容層偵測（V0.3）或修訂 D-3 |
| R-1b | 跨作者抄襲不受 K 約束；只有信號查詢＋人工覆核 | 已知殘留；見 §3.3 |
| R-2 | service_role 豁免與 `relink_post_event()` 經 API 不生效（`session_user` 恆為 `authenticator`） | 已知限制（R02 §5.3）；雙條件修正屬 A1；0014 程序現階段只走直接 SQL |
| R-3 | 改寫稽核列 `actor_id` 永為 NULL、無管理員歸屬 | 已知限制（R02 §5.3 3b）；原因寫入 action 文字彌補一半 |
| R-4 | 過渡別名表與未來 Registry 的 alias 模型可能分歧 | 過渡風險；緩解：表極小、用途單一、匯入路徑已寫明（§3.2）；Registry 設計時須以本表為匯入源，不得另起一套 |
| R-5 | 14o 行為變更：改寫後同日新申請由放行改拒絕 | 行為變更，須 PM 批准；緩解：管理員代發（service_role，稽核）可作緊急出路；次日即恢復 |
| R-6 | 部分唯一索引仍為字面鍵分組：別名等價的未結束檢查只靠守衛＋鎖，不靠索引 | 縱深防禦缺口（D11 結構化欄位可補，但未批准）；service_role 可繞過守衛檢查建出兩條等價未結束對話，由視圖檢出（事後） |
| R-7 | 帖子鎖（20261218）使同一帖子的對話建立序列化 | 效能影響可忽略（本站量級）；PAR-08 驗證無死結 |
| R-8 | 0014 部署前遺留的無別名舊鍵 | 部署回填腳本處理（§3.8）；若跳過，視圖會列出待 triage 清單，不阻塞套用 |
| R-9 | 多帳號倍增 | 已知邊界（V0.3）；本設計不宣稱解決 |
| R-10 | `evt:`（情境鍵前綴）vs `evt-<slug>`（Registry 活動 id）命名空間混用風險 | 未解決（R02 R-10）；切換方案未定案；定案前禁止把 `evt-<slug>` 寫入 `posts.event_id` |

---

## 8. 待決策事項（須 PM／協調員批准，0014 實作前）

| 編號 | 事項 | 建議 | 阻擋 |
|---|---|---|---|
| P-01 | standalone 上限 K 值 | K＝2（§3.3 理由） | 是：決定守衛常數與 14u 預期 |
| P-02 | B07-14o 預期翻轉（改寫後同日新申請改拒） | 批准翻轉（修復定義本身） | 是：決定 14o 重寫方向 |
| P-03 | 過渡別名表（0014 內建）vs 全部延後至 Registry | 批准 0014 內建過渡表（退路：禁止改寫＋全部延後，見 §3.4） | 是：決定 0014 是否含別名表 |
| P-04 | `data/event-identity.json` 過渡簽發（誰執行、首次簽發時點、覆核流程） | 另立任務；首次簽發以當下 `data/events.json` 全量為準，UUID 一次簽發、永不重簽 | 否：不阻擋 0014（DB 層不依賴 JSON） |
| P-05 | 新錯誤前綴 `[F14_CTX_STANDALONE_DAILY]`／`[F14_CTX_RELINK]` | 批准前綴（DB 側）；用戶文案由 UI V2 契約另定（D-5） | 否：不阻擋 DB 實作，但 UI 映射須跟進 |
| P-06 | 14x 的「無對話帖子可直接改寫」保留 | 批准保留（初次連結路徑）；否則連發布前糾正亦須走程序 | 否：影響管理流程便利性 |
| P-07 | 月度稽核查詢的執行責任與紀錄位置 | 管理員每月執行 §4 Q-01～Q-05，結果記入 TEST_PLAN 或運維紀錄 | 否：不阻擋實作 |

---

## 9. 稽核查詢草稿（月度，唯讀，供管理員定期執行）

```sql
-- Q-01：無法解釋的情境鍵（應為 0 列）
select * from public.v_context_key_audit where anomaly is not null;

-- Q-02：同一對、等價鍵集合下有兩條未結束對話（應為 0 列；service_role 繞過守衛所致者）
select c1.party_lo, c1.party_hi, c1.context_key as key1, c2.context_key as key2,
       c1.id as conv1, c2.id as conv2
from public.conversations c1 join public.conversations c2
  on c1.party_lo = c2.party_lo and c1.party_hi = c2.party_hi
 and c1.id < c2.id
 and c1.status in ('pending','accepted') and c2.status in ('pending','accepted')
 and (c1.context_key = c2.context_key
      or substr(c1.context_key,5) = any (select alias_event_id from public.event_context_aliases
          where canonical_event_id = substr(c2.context_key,5))
      or substr(c2.context_key,5) = any (select alias_event_id from public.event_context_aliases
          where canonical_event_id = substr(c1.context_key,5)));

-- Q-03：同一作者同日多個不同 event_id 的已發布帖子（疑似同一活動被拆成多情境，抽查用）
select author_id, created_at::date as d, count(distinct event_id) as n_events,
       array_agg(distinct event_id) as event_ids
from public.posts where status = 'published' and event_id is not null
group by author_id, created_at::date having count(distinct event_id) > 1;

-- Q-04：當下未連結、但歷史對話鍵為 evt: 的帖子（補填／斷開遺留，抽查用）
select distinct p.id, p.author_id, c.context_key
from public.posts p join public.conversations c on c.post_id = p.id
where p.event_id is null and c.context_key like 'evt:%';

-- Q-05：重複內容信號（同一作者、同日、正規化標題＋內文相同、兩篇以上未連結帖子；人工覆核用，不自動阻擋）
select author_id, created_at::date as d,
       lower(regexp_replace(title || ' ' || body, '\s+', ' ', 'g')) as norm,
       count(*) as n_posts, array_agg(id) as post_ids
from public.posts where event_id is null
group by author_id, created_at::date, norm having count(*) > 1;
-- 註：正規化只處理大小寫與空白；模板化文案（兩件不同物品用同一模板）會誤報，故只作信號。
```

---

## 10. 核查方法與證據索引

- 0013 全文親自讀取（255 行）；行號引自 R02 §5.1～§5.4，已與原文逐項對過。
- `sec08/01-context-model.md` 全文親自讀取（§2.1 獨立鍵定義、§3.3 封堵表、§4.2 凍結語義、§5.1～§5.6 守衛草稿與稽核查詢）。
- `dbtest/16-b07-tests.sql` B07-14f～14t 全段親自讀取（含 14l、14o 三段式、14q、14r／14s 的 service_role 直連、14t）；檔頭 U6 預算註解（14 條）已核。
- `dbtest/02c-pair-context.sql` 全文親自讀取（19 行）；`16-b07-concurrency.sh` PAR-02／03／05 段落已核。
- 0003 `guard_conversation_status`（service_role 提前放行、UPDATE 不可改欄位）與 `guard_post_status`（F-04 清單不含 `event_id`）親自讀取；全庫 grep `update public.conversations set` 零命中（改指路徑無現行使用者）。
- DECISIONS.md D-1～D-7、F-14、F-14-PAIR、HQ-PM-D05～D10 及 D11 未批准註記親自讀取。
- R06-05（`evt-<slug>`、合併保留較早 id、拆分規則、`legacy_event_ids` 保留、遷移期禁令）及 `artists-v2.json` 七筆 UUID 親自讀取（本地研究副本；RES-006 遠端狀態未驗證，見 R02 §6.7 第 1 點）。
- 建議鎖第一鍵佔用核查：`20261202`／`20261208`／`20261210`／`20261214`／`20261216` 已用；`20261217`／`20261218` 在 `supabase/migrations/*.sql` 與 `dbtest/*.sql` 中零命中。
- 新夾具 UUID 核查：U20／U21／U22、帖子 `aaaaaaaa-16xx`、對話 `bbbbbbbb-16xx`、`test-ctx-15x`／`test-ctx-16x` 於 2026-12-04 對 `dbtest/*.sql`、`dbtest/*.sh`、`supabase/migrations/*.sql` grep 無衝突（`stage-b/` 歷史副本除外；實作前須再全庫 grep 一次）。
- 本文件未修改任何檔案、未執行任何 SQL、未連接任何資料庫、未推送、未碰遠端。SQL 草案為設計草稿，不得直接套用。

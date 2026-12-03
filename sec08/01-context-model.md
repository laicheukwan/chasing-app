# SEC08-01 情境模型調查 — F-14-PAIR 情境化計數能否由服務端可靠識別

> 任務：V02-SEC-08 第一階段前置調查（SEC08-01）
> 性質：**唯讀調查與方案設計**。本文件不實作、不改 migration、不改測試、不推送。
> 基準：分支 `v0.2-accounts-sync` HEAD `00515f782d4360e6e3db6f66be66718ef4311fc3`；
> main `c9a49c72`（chasing-bot 例行採集，非衝突）。0001–0012 已凍結。
> 依據：`branch/AGENTS.md`、V02-SEC-07-IMPACT.md §4（§4.1–§4.4）與 §10、
> `supabase/migrations/20261202000002_user_collections.sql`（0002）、
> `20261202000003_posts_conversations.sql`（0003）、
> `20261202000004_claims_reviews_reports.sql`（0004）、
> `20261202000005_notifications_audit.sql`（0005，僅 audit_log 表結構）、
> `push-src/DECISIONS.md` F-14／F-14-PAIR 條目、`push-src/TEST_PLAN.md` 相關段落、
> `push-src/dbtest/02b-fixtures.sql`（夾具 P1–P7、對話 C1–C5）。
> 遵守：GitHub-first、低 Token、最小改動、繁體中文註解。禁止遠端寫入。

## 結論（先說）

| 問題 | 答案 |
|---|---|
| 現有模型能否可靠識別「情境」 | **否。現有模型無法可靠識別情境。** 須最小 schema 擴充（見 §4），否則情境化計數不可實作。 |
| 採用的情境定義 | **情境 =（無向對，情境鍵）**。情境鍵是伺服器端派生的不透明鍵：已連結共享活動的帖子為 `evt:<event_id>`；未連結活動的帖子由管理員在發布時指定獨立鍵（見 §2）。 |
| 最小擴充需求 | **有**：0013 新增 `posts.event_id text`、`conversations.context_key text`、正規化無向對生成列 `party_lo`／`party_hi`，以及 2 個守衛觸發器與 2 個索引（見 §4.1）。不新增表、不新增 RLS 政策。 |
| 不得退回的方案 | 不得退回 SEC-07 全域 pair 限制（每對每日 1 條，不分情境），不得簡化成按帖子限制（每帖子每日 1 條）。兩者皆與用戶已定案的情境化規則衝突，理由見 §4.4。 |
| 守衛草稿 | 見 §5：一個情境守衛函數（日計數＋未結束檢查＋context_key 派生，三合一）、一個帖子連結守衛函數、觸發器順序與鎖順序已定、錯誤碼前綴契約已定（供 UI V2 用）。 |

---

## §1 現有模型事實

### §1.1 `posts` 欄位（0003）

| 欄位 | 型別／約束 | 與情境的關係 |
|---|---|---|
| `id` | uuid PK，預設 `gen_random_uuid()` | 帖子身份。對話經 `post_id` 關聯帖子，僅此一條關聯。 |
| `author_id` | uuid NOT NULL，FK `auth.users`，ON DELETE RESTRICT | 帖子作者；對話的 `owner_id` 必須等於它（F-02，見 §1.2）。 |
| `kind` | text NOT NULL，CHECK 僅 `info`／`free`／`goods` 三值 | 只有三種粗分類，不是活動身份。同一活動可橫跨三種 kind（例如同一演唱會的情報帖＋無料帖＋周邊帖）。 |
| `star_id` | text，可空，無 CHECK、無代碼表 | 自由文字。0002 檔頭明載現有前端代碼 s1–s10 是本機序號、增刪藝人時序號會位移，「不可直接寫入關注紀錄」。不能作情境鍵。 |
| `title`、`body` | text（title NOT NULL） | 自由文字，作者可改（已發布帖改內容 → 轉 pending 重審，F-04）。無正規化，不可作身份鍵。 |
| `status` | text，`pending`／`published`／`rejected`／`closed` | 只有 `published` 且未軟刪的帖子可被發起對話（F-02）。 |
| `price` | numeric(12,2)，可空 | 自由數值，無活動語義。 |
| `deal_type` | text，可空，**無 CHECK、無枚舉** | 自由文字，寫入值不受控，不能作情境鍵。 |
| `venue`、`meet_where`、`meet_time` | text，可空 | 自由文字（`meet_time` 甚至不是時間型別）。同一場館／時間有多種寫法（「首爾／首尔／Seoul」、「19:00／晚上七點」），無正規化。 |
| `deleted_at` | timestamptz，可空 | 軟刪除標記。一般使用者無 DELETE 政策，只能軟刪。 |
| `created_at`、`updated_at` | timestamptz NOT NULL，預設 `now()` | `created_at` 由 `force_created_at_now`（0001）強制覆寫為 `now()`（非 service_role），不可偽造（F-25）。 |

**關鍵事實：`posts` 沒有 `event_id`，沒有任何指向共享活動的欄位。** 全庫 grep `event_id`
只命中 0002 的 `user_favorites.event_id`（text）與 `user_events.linked_event_id`（text），
以及 0012 的快照邏輯；兩者皆為**使用者自己的集合資料**，不是帖子屬性，且皆為無 FK 的自由文字。
活動本身不在資料庫內——共享行程只存在於 `data/events.json`（0002 檔頭明載「行程內容永遠以
data/events.json 共享 JSON 為準」），資料庫內沒有活動表、沒有活動註冊表。

### §1.2 `conversations` 欄位（0003）

| 欄位 | 型別／約束 | 與情境的關係 |
|---|---|---|
| `id` | uuid PK | 對話身份。 |
| `post_id` | uuid NOT NULL，FK `posts(id)`，ON DELETE RESTRICT | 唯一的交易／活動關聯，且粒度是**帖子**，不是活動。同一活動的多篇帖子在此是互不相干的不同 `post_id`。 |
| `initiator_id` | uuid NOT NULL，FK `auth.users` | 申請人。RLS INSERT 政策要求 `auth.uid() = initiator_id`。 |
| `owner_id` | uuid NOT NULL，FK `auth.users` | 帖子作者（F-02 要求 `owner_id = posts.author_id`）。 |
| `status` | text，`pending`／`accepted`／`declined`／`closed` | 四種狀態，無 `rejected`／`cancelled`（任務書中的 rejected 即 declined，cancelled 以 closed 表達，與 SEC-07 §4.2 一致）。 |
| `was_accepted` | boolean NOT NULL，預設 false | 衍生欄位：只由 `guard_conversation_status` 在合法接受時置 true；使用者自帶 true 即明確拒絕（F-09）。與情境無關，但證明了「伺服器端派生欄位」已有先例。 |
| `contact_revealed_at` | timestamptz，可空 | 只能由 service_role 寫入；使用者自行寫入／修改即明確拒絕（M1／S11）。 |
| `created_at`、`updated_at` | timestamptz NOT NULL | `created_at` 由 `force_created_at_now` 強制為 `now()`（非 service_role），日計數的日期邊界因此可信。 |
| CHECK `initiator_id <> owner_id` | — | 自己不能向自己發起對話。 |

**現有唯一約束**（部分唯一索引 `uq_conversations_open`）：
`UNIQUE (post_id, initiator_id) WHERE status <> 'closed'`。
語義是「同一帖子、同一申請人，同時最多一條未關閉對話」。它有三個缺口與情境化規則相關：

1. 只認 `(post_id, initiator_id)`，不認活動：同一活動的不同帖子各開一條完全不受限。
2. 只認單向 `initiator_id`：反向申請（A→B 已有一條未關閉，B→A 再開一條）不受限——
   反向申請的 `initiator_id` 不同，索引看不見它。
3. `status <> 'closed'` 包含 `declined`：被拒後未關閉的對話仍佔住該帖子的名額，
   直到有人把它改為 `closed`（見 §5.4 對「未結束」的定義討論）。

### §1.3 現有守衛如何計數

**`guard_conversation_daily_limit()`（0003，F-14 每帳號每日 15 條）**：

- 觸發時機：`BEFORE INSERT ON conversations`（`trg_conversations_guard_daily_limit`）。
- 豁免：`session_user = 'service_role'` 直接放行（SECURITY DEFINER 函數內用 `session_user`
  判斷，因 `current_user` 是函數擁有者；見 0003 註解）。管理員（`is_admin()`）**不豁免**。
- 並行：先取交易級建議鎖 `pg_advisory_xact_lock(20261214, hashtext(initiator_id::text))`，
  再計數。鎖鍵第一鍵 `20261214` 與帖子／舉報守衛共用，第二鍵是發起人雜湊。
- 計數：`WHERE initiator_id = NEW.initiator_id AND created_at >= date_trunc('day', now())`，
  `COUNT(*) >= 15` 即 `raise exception '每人每日最多建立 15 條對話'`。
- 計數範圍：**只看發起人單向**（不含反向）、**全部四種狀態皆計**（含已關閉；關閉不退額度）、
  **只看當日建立**（跨日舊對話不計入今日額度）、**失敗的 INSERT 不產生列故不計數**。
- 日期邊界：`date_trunc('day', now())`，即資料庫時區日（Supabase 為 UTC 日，用戶體感每日
  08:00 CST 重置；SEC-07 §3 已登記為已知限制，pair／情境限額沿用同一邊界）。

**`guard_conversation_status()`（0003，狀態機守衛）**：INSERT 只准 `pending`（自帶
`accepted`／`contact_revealed_at`／`was_accepted=true` 即明確拒絕，S2）；
INSERT 時驗證目標帖子 `published`、未軟刪、且 `author_id = owner_id`（F-02）；
UPDATE 只准帖主把 `pending` 改為 `accepted`／`declined`，非 pending 後只准改為 `closed`；
`post_id`／`initiator_id`／`owner_id`／`created_at` 皆不可改（S2 明確拒絕）。

**`guard_post_daily_limit()`（0003，F-14 每人每日 35 帖）**與
**`guard_report_daily_limit()`（0004，F-14 每人每日 10 舉報）**：同一模式
（建議鎖＋按日計數＋service_role 豁免），與情境無關，僅列出以確認鎖鍵命名空間：
已用第一鍵 `20261214`（三守衛共用）、`20261202`（messages 守衛）。

**0002、0004 與情境相關的其餘事實**：

- 0002 `user_favorites (user_id, event_id)`：`event_id` 是 text、無 FK、無正規化；
  命名空間與 `data/events.json` 的 `id` 相同，是全專案唯一已存在的「活動識別碼」慣例，
  §4 的擴充沿用同一命名空間與同一 text 型別，不另造新命名空間。
- 0004 `claim_codes.post_id`：領取碼關聯帖子（非活動），且**不開放使用者直接寫入**
  （只走 service_role／Edge Function）。它不能作情境鍵：領取碼在對話建立時尚未產生，
  且一帖可有多碼、一碼只對一帖。
- 0004 `reports`：`target_post_id` 同樣是帖子粒度，無活動欄位。
- 0005 `audit_log (id, actor_id, action, target_type, target_id uuid, created_at)`：
  僅管理員可讀；可作為 service_role 例外的人工稽核載體（見 §3.5），但它不存原因欄位，
  原因須寫進 `action` 文字或由呼叫流程另行記錄。

### §1.4 TEST_PLAN 相關段落（現況）

- B07-14d：U1→U2 同日 15 條（16 篇不同帖子）——在情境化規則下，這 15 條是否合法，
  取決於 16 篇帖子的情境鍵是否各不相同；夾具若不給情境鍵，無法判定（見 §6）。
- B07-09d／09g：U3→U2 同日 2 條（不同帖子）——同上，合法性取決於情境鍵。
- 02b 夾具 C1–C5：B→A 同日 5 條，分別對帖子 P1–P5（kind 分別為 free、goods、info、
  free、free，`star_id` 皆為 `'IVE'`，標題皆為「P1 無料帖」等無活動資訊的佔位文字）。
  五篇帖子之間**沒有任何欄位能證明它們是同一活動還是五個不同活動**——這正是現有模型
  無法識別情境的最小反例：同一對、同一日、五篇帖子，DB 層無法判定該算 1 個情境還是 5 個。
- SEC-07 §10.2 已規劃的新增測試 B07-14f～14j、B07-PAR-02 是按**全域 pair 方案**
  設計的；情境化方案取代全域方案後，這批測試須重寫（見 §6），回歸總數 317 須重算
  （SEC-07 任務書已註明「目標回歸數按情境化方案重算（原 317 基於舊方案）」）。

---

## §2 情境定義建議

### §2.1 採用的定義

> **情境 =（無向對，情境鍵）。**
> 無向對 = `{initiator_id, owner_id}` 不分方向（A→B 與 B→A 共用額度）。
> 情境鍵 = 伺服器端派生的不透明鍵，存於 `conversations.context_key`（見 §4），
> 由對話建立當下所指帖子的 `posts.event_id` 派生：
>
> - 帖子已連結共享活動：`context_key = 'evt:' || event_id`；
> - 帖子未連結共享活動：管理員在發布時指定獨立鍵（見 §2.2），
>   獨立鍵格式為 `'standalone:' || post_id`（即單帖子情境，由管理員簽發，非作者自選）。

**為什麼鍵必須是不透明字串而非結構化欄位**：情境鍵只用於「相等比較」（同一／不同），
不需要 DB 解析其內部結構；前綴 `evt:`／`standalone:` 只是為了讓人工稽核時一眼區分來源，
不參與任何邏輯分支（守衛只做 `context_key = NEW.context_key` 相等比較）。

### §2.2 什麼算「同一情境」

| 情形 | 是否同一情境 | 理由／處理 |
|---|---|---|
| 同一對、同一活動、同一篇帖子 | 是 | 同一情境鍵；現有 `uq_conversations_open` 已擋未關閉重複，本守衛另擋當日已關閉重建（見 §5.4）。 |
| 同一對、同一活動、**不同帖子** | **是** | 兩帖的 `event_id` 相同 → 同一情境鍵 → 共用每日 1 條額度。**這是情境化規則的核心要求**；同一活動多帖不得自然獲得新額度，靠 `event_id` 相同來強制，而非靠帖子數量。 |
| 同一對、不同活動（不同 `event_id`） | 否 | 各自計數。同一日可各建 1 條（仍受每帳號每日 15 條總上限約束）。 |
| 同一對、不同合法交易，但屬同一活動 | **是（同一情境）** | 採用活動級粒度：同一活動內的兩件不同商品／兩份無料，視為同一情境，共用額度。這是**有意的 fail-closed 選擇**：伺服器端無法區分「同一物品重複發帖」與「同一活動的兩件不同物品」（兩者在現有模型中長得一模一樣——兩篇帖子、同一 `event_id`）。放寬為按物品計數會讓重複發帖繞過限額；收緊為按活動計數只會讓第二件物品的對話等到次日或走管理員代發。見 §2.4 未決事項 D-1（若用戶日後要求物品級粒度，須新增交易物件，見 §4.3 M2）。 |
| 同一對、無共享活動的獨立交易（例如賣舊專輯，與任何活動無關） | 各帖獨立情境 | 管理員在發布時為該帖簽發 `'standalone:' || post_id` 獨立鍵；不同帖子鍵不同 → 各自計數。獨立性由**管理員簽發時判定**（審核佇列中看得到同一作者的待審帖），不是由作者自稱。 |
| 同一對、情報類帖子（kind=`info`） | 與交易類同一規則 | 不按 kind 分流（見 §2.3）。情報帖同樣須在發布時取得情境鍵（同一活動的情報帖連結同一 `event_id`；無活動的情報帖取獨立鍵）。 |
| 不同對 | 否 | 情境鍵相同但對不同 → 各自計數。情境永遠以「對」為第一維度。 |

### §2.3 不按 `kind` 分流、不按 `star_id`／場館／時間分流

- **不按 `kind` 分流**：`kind` 只有三值且由作者自選；攻擊者可把交易內容寫成 `info`
  帖規避交易類的嚴格規則。分流只會製造規避路徑，不增加識別能力。
- **不按 `star_id` 分流**：`star_id` 是無代碼表的自由文字（見 §1.1），同一藝人有多種寫法；
  且同一藝人同一日可有多個不同活動（簽售＋演出＋直播），只按藝人分會誤殺合法的不同活動。
- **不按 `venue`／`meet_where`／`meet_time`／標題正規化分流**：四者皆為自由文字，
  無正規化、作者可改（F-04 重審只審內容是否違規，不審「是否與另一帖同一活動」）；
  模糊比對（例如標題相似度）會有誤判（兩場同場館不同日的活動）與漏判（改寫標題即繞過），
  且比對邏輯無法寫成可測試的確定性守衛。**明確否決模糊文字比對作為情境識別手段。**
- **不按 `price`／`deal_type` 分流**：`deal_type` 無枚舉、`price` 可空，皆無活動語義。

### §2.4 未決事項（須用戶／協調員定案，見 §7）

- **D-1 活動級 vs 物品級粒度**：§2.2 採用活動級（同一活動不同物品共用額度）。若用戶認為
  同一活動的兩件不同商品應各計 1 條，須另立交易物件（見 §4.3 M2），本輪不自行放寬。
- **D-2 情報帖是否可豁免連結**：本文件採用統一規則（情報帖亦須情境鍵）。若產品認為情報帖
  的對話是「問問題」而非交易、應放寬，須另行定案；放寬即在情報帖上重開按帖子計數的缺口。

---

## §3 服務端驗證方案

### §3.1 信任邊界：情境鍵絕不信任客戶端

- `conversations.context_key` 是**伺服器端派生欄位**，與 `was_accepted`（F-09）、
  `contact_revealed_at`（M1）同一模式：客戶端 INSERT 自帶 `context_key` 即明確拒絕
  （S2），守衛在 `BEFORE INSERT` 觸發器內從 `posts` 表讀取 `event_id` 再寫入
  `NEW.context_key`。PostgREST／Data API／直接 SQL 三路皆經過同一觸發器，與現有守衛一致。
- `posts.event_id` 是**管理員簽發欄位**：一般使用者 INSERT／UPDATE 帶 `event_id`
  即明確拒絕（S2，見 §5.2 的帖子連結守衛）；只有 `service_role`（管理流程／發布流程）
  可以寫入。作者如需把帖子連結到活動，在發帖時只能用自由文字說明（標題／內文），
  由管理員在發布審核時填入規範的 `event_id`。這利用了現有流程中已存在的關卡——
  全部帖子一律先進 `pending`、只有管理員可以發布（`guard_post_status`）——
  連結活動不新增任何關卡，只是在發布時多填一個欄位。
- `event_id` 的值域：沿用 0002 `user_favorites.event_id` 的命名空間，即
  `data/events.json` 的 `id`。DB 內無活動表、故無 FK 可掛；值域正確性由「只有管理員可寫」
  保證，不由約束保證（見 §4.3 M2 的升級路徑：日後若建活動註冊表，再補 FK／存在性檢查）。

### §3.2 同一活動不同帖子不得自然獲得新額度

- 機制：兩篇帖子 `event_id` 相同 → 派生的 `context_key` 相同 → 日計數查詢命中同一鍵 →
  第二條對話被拒。發帖數量與額度脫鉤：發 10 篇同一活動的帖子，額度仍是每日 1 條。
- 獨立交易不被誤殺：不同 `event_id` → 不同鍵 → 各自計數；無活動的獨立交易取獨立鍵 →
  各自計數（見 §2.2）。
- 殘留缺口（誠實揭露）：管理員若把同一活動的兩篇帖子誤填成兩個不同的 `event_id`
  （或一篇填了活動、一篇填了獨立鍵），DB 層無法發現——這是人工簽發錯誤，不是 DB 繞過。
  緩解：發布審核介面應顯示同一作者待審帖的 `event_id` 候選（流程建議，非 DB 規則）；
  定期稽核查詢可列出同一作者、同一日、多個不同情境鍵的已發布帖子供管理員抽查（見 §5.6）。

### §3.3 繞過嘗試逐項封堵

| 繞過嘗試 | 是否擋下 | 機制 |
|---|---|---|
| 客戶端 INSERT 對話時自帶 `context_key`（偽造一個全新的鍵） | 是 | 情境守衛：`NEW.context_key IS NOT NULL` 即明確拒絕（S2）；守衛一律自行派生。 |
| 客戶端 INSERT／UPDATE 帖子時自帶 `event_id`（每帖一個假活動） | 是 | 帖子連結守衛（0013 新增，見 §5.2）：非 service_role 帶 `event_id` 即明確拒絕；UPDATE 改 `event_id` 亦同。 |
| 重複發帖：同一活動發多篇帖子，每篇開一條對話 | 是 | 多篇帖子共享同一 `event_id` → 同一情境鍵 → 日計數擋下第 2 條。 |
| 修改帖子：把已用過情境的帖子改成另一個 `event_id` 再開對話 | 是 | 一般使用者改 `event_id` 即被拒（§5.2）；`title`／`body` 等內容改動不影響情境鍵（鍵只看 `event_id`，不看自由文字）。 |
| 刪除重建：軟刪舊帖、重發內容相同的新帖 | 是 | 新帖的 `event_id` 須管理員簽發；管理員看到同一活動即填同一 `event_id`（或拒絕重複發帖）。軟刪本身不釋放額度：日計數只看 `created_at` 與四種狀態，不看 `deleted_at`（見 §5.4）。硬刪只有 service_role 可行，且 `conversations.post_id` 是 ON DELETE RESTRICT——帖子刪不掉，對話列與計數不受影響。 |
| 反向申請：A→B 被拒／已建後，B→A 再開一條 | 是 | 計數用正規化無向對（`party_lo`／`party_hi`，見 §4.1），雙向同一鍵、同一計數。現有 `uq_conversations_open` 擋不住反向申請（見 §1.2），新守衛補上。 |
| 並行競態：同一時刻雙開兩條同一情境對話 | 是 | 交易級建議鎖（見 §3.4）＋同一交易內計數；另有部分唯一索引作縱深防禦（見 §5.3）。 |
| 偽造 `created_at` 洗到昨日、騰出今日額度 | 是 | `force_created_at_now`（0001）已強制非 service_role 的 INSERT `created_at = now()`；日計數邊界可信（F-25 既有防護）。 |
| 關閉舊對話再重開，洗掉「未結束」阻擋 | 部分是 | 關閉確實解除「未結束」阻擋（符合「關閉後可重開」的語義），但**不退回當日額度**：日計數看當日全部四種狀態，closed 仍計數，故同日重開仍被日計數擋下；次日才放行（見 §5.4）。 |
| 多帳號倍增 | 否（已知邊界） | 與 F-14 相同（SEC-07 §3）：無裝置／IP 層限制，多帳號可倍增額度，V0.3 再處理。本守衛不宣稱解決。 |
| 管理員誤填／惡意填錯 `event_id` | 否（流程風險） | DB 無法驗證管理員填的值是否「正確」；見 §3.2 殘留缺口與稽核查詢。 |

### §3.4 原子性：鎖、計數、寫入在同一交易內

沿用現有三守衛的模式（advisory lock＋計數），並固定鎖順序以絕死結：

- 新鎖第一鍵：`20261216`（與 `20261214` 帖子／舉報／對話日守衛、`20261202` 訊息守衛區分）。
  第二鍵：`hashtext(NEW.context_key || ':' || party_lo::text || ':' || party_hi::text)`，
  即「同一情境、同一無向對」一把鎖。
- 觸發器執行順序即鎖取得順序。PostgreSQL 的 `BEFORE INSERT` 觸發器按**名稱字母序**執行，
  故新觸發器命名須落在既有觸發器之間（見 §5.3）：
  `trg_conversations_force_created_at`（先，正規化 `created_at`）
  → `trg_conversations_guard_context_daily_limit`（取情境鎖、計數）
  → `trg_conversations_guard_daily_limit`（取發起人鎖、計 15 條）
  → `trg_conversations_guard_status`（狀態機檢查，不取鎖）。
  兩把鎖的取得順序在所有交易中一致，無死結循環。
- 計數查詢與 INSERT 在同一交易內：第二個並行交易在第一個提交前被建議鎖擋住，
  取得鎖後再計數，必能看到第一條已提交的列；同一交易內連續兩次 INSERT，
  第二次計數看得到第一次的未提交列（同一交易可見性）。失敗的 INSERT 不產生列、不消耗額度。
- `context_key` 的寫入與計數在同一 `BEFORE INSERT` 觸發器函數內完成：
  先派生 `NEW.context_key` → 再取鎖 → 再計數 → 再放行。派生與計數不可拆成兩個函數，
  否則觸發器順序一旦被改動，計數可能讀到未派生的鍵。

### §3.5 service_role 受控例外：明確、可稽核

- **例外規則**：只有 `session_user = 'service_role'` 豁免情境守衛（與全部現有守衛一致）；
  管理員（`is_admin()`）**不豁免**——管理員以 `authenticated` 身份發起對話時同樣受限
  （SEC-07 §4.2 已定）。
- **例外用途**：僅限管理流程——管理員代發（申訴代提交 S-0 模式）、夾具／測試資料寫入、
  匿名化／維運流程。不得用作日常用戶流程的後門。
- **可稽核**：DB 觸發器無法知道 service_role 呼叫的「原因」，故原因不由 DB 驗證，
  改由流程＋事後稽核約束：
  1. 每次以 service_role 建立對話的管理流程，呼叫方須同步寫入 `audit_log` 一列
     （`action` 例如 `'conversation.create.service_role'`，`target_type='conversations'`，
     `target_id` 為對話 id，`actor_id` 為實際操作的管理員帳號 id；`audit_log` 表結構見 0005，
     `target_id` 為 uuid，對話 id 可直接寫入）。
  2. 每月定期稽核查詢（見 §5.6）：列出 service_role 建立且無對應 `audit_log` 列的對話、
     以及 service_role 建立的對話總數。無對應稽核列即視為異常，須追查。
  3. 測試層：新增探針驗證 service_role 豁免確實存在（沿用 B07-09f 模式），
     但探針本身須標註為「豁免存在性證明」，不得被誤讀為「用戶可繞過」。

---

## §4 最小 schema 擴充方案

### §4.1 採用的最小擴充（0013 內容，僅設計、本輪不實作）

以下全部置於追蹤 migration 0013（0001–0012 凍結，不得就地改）。物件清單：

| # | 物件 | 定義要點 | 為何最小／為何必要 |
|---|---|---|---|
| 1 | `posts.event_id` | `text`，可空，無 FK，無 CHECK | 情境鍵的唯一來源。text 沿用 0002 `user_favorites.event_id` 的命名空間（`data/events.json` 的 `id`）；無 FK 是因為活動不在 DB 內（見 §1.1），掛 FK 無表可掛。 |
| 2 | `conversations.context_key` | `text`，觸發器寫入，最終 `NOT NULL`（見下方註） | 日計數與未結束檢查的相等比較鍵。存成欄位而非每次 JOIN 推導：計數查詢須高效且可建索引；且鍵在建立當下凍結（見 §4.2），事後改 `event_id` 不溯及既往。 |
| 3 | `conversations.party_lo`、`party_hi` | 生成列：`least(initiator_id, owner_id)`／`greatest(initiator_id, owner_id)`，STORED，uuid | 無向對的正規化形式。沒有它，雙向計數須寫 `OR` 查詢，索引難用、易錯；生成列由伺服器端計算，客戶端不可寫入。`least`／`greatest` 作用於 uuid 為 immutable，可用於生成列與索引。 |
| 4 | 函數 `guard_conversation_context_daily_limit()` | SECURITY DEFINER，`search_path = public`，見 §5.1 草稿 | 派生 `context_key`＋日計數＋未結束檢查，三合一（見 §3.4，不可拆）。 |
| 5 | 函數 `guard_post_event_link()` | 普通函數（同 `guard_post_status` 模式），見 §5.2 草稿 | 擋一般使用者寫入／修改 `posts.event_id`。 |
| 6 | 觸發器 `trg_conversations_guard_context_daily_limit` | BEFORE INSERT，掛 `conversations` | 執行函數 4。名稱經字母序排在 `guard_daily_limit` 之前，固定鎖順序（見 §3.4）。 |
| 7 | 觸發器 `trg_posts_guard_event_link` | BEFORE INSERT OR UPDATE，掛 `posts` | 執行函數 5。 |
| 8 | 索引 `idx_conversations_context_pair_created` | `(context_key, party_lo, party_hi, created_at)` | 日計數查詢的支撐索引。資料量小時非必需，但成本低，應一併做（同 SEC-07 §4.1 對 pair 索引的判斷）。 |
| 9 | 部分唯一索引 `uq_conversations_context_open` | `(context_key, party_lo, party_hi) WHERE status IN ('pending','accepted')` | 「同一情境同時最多一條未結束對話」的縱深防禦（見 §5.3）。注意：它對 service_role 同樣生效（索引無角色例外，與既有 `uq_conversations_open` 一致）。 |

**註：`context_key` 的 NOT NULL**。0013 首次套用時生產庫尚無對話列（0001–0012 尚未遠端套用），
故可在 0013 末尾以 `ALTER TABLE ... ALTER COLUMN context_key SET NOT NULL` 收緊；
但若 0013 日後套用在已有對話列的庫上，須先跑回填（以 service_role 按當下 `posts.event_id`
派生舊列的 `context_key`，未連結者回填 `'standalone:' || post_id`）再收緊。
回填步驟須寫入 0013 檔頭註解作為套用前置檢查，不得假設庫一定是空的。

**不新增的東西**：不新增表（無活動註冊表、無情境表）、不新增 RLS 政策（沿用既有對話／帖子政策）、
不改 `uq_conversations_open`（保留，見 §1.2）、不改 15 條總上限守衛、不改 `was_accepted`／
`contact_revealed_at` 邏輯、不改 messages 10 條上限。

### §4.2 凍結語義：情境鍵在建立當下凍結

- `context_key`、`party_lo`、`party_hi` 在 INSERT 當下由觸發器寫入／生成，此後不可改。
  `guard_conversation_status` 的不可改欄位清單須在 0013 的守衛中擴充 `context_key`
  （以新觸發器函數檢查，或由 0013 另立小守衛——實作時決定；本文件只定規則：改 `context_key`
  即明確拒絕，S2）。
- 管理員事後改 `posts.event_id`（例如糾正誤填），**不溯及**已建立對話的 `context_key`：
  已建立對話的日計數與未結束檢查繼續用建立當下的鍵。事後糾正只影響未來新建的對話。
  這是刻意的選擇：溯及既往需要重寫歷史列的鍵並重算額度，複雜度與風險不成比例；
  誤填的影響期最多一個 UTC 日（日計數次日重置），未結束檢查則由管理員關閉舊對話解除。
- `event_id` 本身亦須凍結語義：管理員／service_role 改已發布帖子的 `event_id`，
  屬 moderation 操作，須同步寫 `audit_log`（同 §3.5 模式）；一般使用者改 `event_id` 即拒絕，
  無論帖子狀態（pending 亦同——作者在待審期間改 `event_id` 同樣是偽造情境鍵的嘗試）。

### §4.3 升級路徑（本輪不做，只登記方向）

- **M2 活動註冊表**：若日後要 DB 層驗證 `event_id` 的值確實存在（而非僅憑「管理員可寫」），
  須新增 `public.known_events (event_id text PRIMARY KEY, ...)` 並由既有每小時抓取流程同步
  `data/events.json` 的 id 進表，再給 `posts.event_id` 加 FK 或存在性檢查。
  這涉及抓取流程改動（GitHub Actions → Supabase 寫入），超出 0013 的範圍，屬 V0.3 工作。
  在 M2 之前，`event_id` 值域正確性完全依賴管理員簽發（見 §3.1）。
- **M2 物品級粒度**：若 D-1（§2.4）日後定案為物品級，須新增交易物件（例如以
  `claim_codes` 為錨、或新表 `deals`），情境鍵改為 `deal:<deal_id>`；本輪的 `event_id`
  設計不阻擋此升級（`context_key` 是不透明鍵，鍵的派生來源可換，計數邏輯不變）。

### §4.4 阻斷原因：為何不退回全域限制、不簡化成按帖子限制

| 退回方案 | 為何不可 |
|---|---|
| 全域 pair 限制（SEC-07 §4.1：每對每日 1 條，不分情境） | 與用戶已定案的情境化規則直接衝突：「不同合法活動或交易情境各自計數」。全域限制會誤殺合法行為——同一對、同一日、兩個不同活動的兩條對話，第二條被拒。SEC-07 §4 的全域方案已被用戶定案取代（任務書明載「取代 SEC-07 全域 pair 方案，不得照搬」），不得以「實作較簡單」為由恢復。 |
| 按帖子限制（每帖子每日 1 條，或沿用 `uq_conversations_open` 的帖子粒度） | 與「同一活動不同帖子不得自然獲得新額度」直接衝突。攻擊者發 N 篇同一活動的帖子即得 N 條額度，騷擾向量（SEC-07 §4.2：15 條對話 × 10 條訊息 = 150 條／日）只被削弱、未被堵住。按帖子限制是「看起來做了限制」，實際放過了規則真正要擋的情形。 |
| 模糊文字比對（標題／場館／時間相似度定情境） | 見 §2.3：無正規化、誤判與漏判並存、無法寫成確定性守衛、無法測試。不是最小擴充，是不可驗證的擴充。 |
| 零擴充、只用現有欄位拼湊情境鍵（例如 `kind + star_id + venue`） | 全部候選欄位皆為作者可控的自由文字（見 §1.1 表格）：改寫一個字即換一個情境，計數可被任意洗出；同時不同活動也可能撞鍵（同場館、同藝人、不同日），誤殺合法對話。拼湊鍵既不可靠（漏）也不安全（誤），等於沒有識別。 |

**阻斷的本質**：現有模型中不存在任何一個「作者不可控、活動級、確定性」的識別符。
`post_id` 作者不可控但是帖子級（太細）；`kind`／`star_id`／`venue`／`meet_time` 是活動級
附近的粒度但是作者可控（不可信）；活動本身不在 DB 內（無表可 FK）。
三者缺一不可，現有模型三者皆無——故**沒有零擴充的可靠方案**，最小擴充是必要的，不是可選的。

---

## §5 守衛設計草稿

> 本節為設計草稿（函數簽名、邏輯、索引、錯誤碼），供 0013 實作與 UI V2 契約參考。
> **不是可執行的 migration**，不得直接套用；實作時須另行批准並完整回歸。

### §5.1 情境守衛函數草稿 `guard_conversation_context_daily_limit()`

- 屬性：`SECURITY DEFINER`、`SET search_path = public`、`LANGUAGE plpgsql`、
  `RETURNS trigger`（同 `guard_conversation_daily_limit` 模式；SECURITY DEFINER 的原因是
  計數須以函數擁有者身份執行，不受呼叫者 SELECT 權限影響——0003 註解已述）。
- 豁免：開頭 `IF session_user = 'service_role' THEN RETURN NEW; END IF;`
  （用 `session_user` 而非 `current_user`，同現有守衛；管理員不豁免）。
- 步驟（同一函數內、按此順序，不可拆）：
  1. **拒絕客戶端自帶鍵**：`IF NEW.context_key IS NOT NULL THEN RAISE EXCEPTION ...（F14_CTX_TAMPER）`。
     同時拒絕自帶 `party_lo`／`party_hi`（生成列本不可寫入，PostgreSQL 會直接報錯；
     草稿仍列出以備實作核對：生成列寫入應報 `cannot insert a non-DEFAULT value`，無須另寫檢查）。
  2. **讀帖派生鍵**：以 `SELECT kind, event_id FROM public.posts WHERE id = NEW.post_id`
     讀取帖子（SECURITY DEFINER 身份讀，不受 RLS 影響；帖子不存在時——FK 已保證存在，
     但防禦性處理：讀不到即拋 `F14_CTX_UNLINKED` 類錯誤，不得預設放行）。
     - `event_id IS NOT NULL` → `NEW.context_key := 'evt:' || event_id`。
     - `event_id IS NULL` → `NEW.context_key := 'standalone:' || NEW.post_id::text`
       **且**只有 `posts.event_id` 由管理員簽發的前提成立時，此分支才是「管理員已判定為獨立情境」；
       若 0013 實作時決定「未連結帖子一律不得建立對話」（fail-closed 到底），則此分支改為
       拋 `F14_CTX_UNLINKED`。兩種選擇的差別見 §7 D-3，**本文件不擅自定案**，只要求實作前定案其一。
       （本文件 §2.1 的定義採「管理員簽發獨立鍵」分支，即此處的 fallback 分支；
       若 D-3 選另一分支，§2.1 須同步修訂。）
  3. **取建議鎖**：`PERFORM pg_advisory_xact_lock(20261216,
     hashtext(NEW.context_key || ':' || least(NEW.initiator_id, NEW.owner_id)::text
     || ':' || greatest(NEW.initiator_id, NEW.owner_id)::text));`
     （鎖鍵須與計數查詢的鍵完全一致；`least`／`greatest` 與生成列定義一致。）
  4. **未結束檢查**（跨日有效）：`SELECT count(*) ... WHERE context_key = NEW.context_key
     AND party_lo = least(...) AND party_hi = greatest(...)
     AND status IN ('pending', 'accepted')`；`>= 1` 即拋 `F14_CTX_OPEN`。
     （狀態集合的選擇見 §5.4：`declined` 不視為未結束。）
  5. **當日計數檢查**：同一鍵＋同一無向對＋`created_at >= date_trunc('day', now())`，
     全部四種狀態皆計；`>= 1` 即拋 `F14_CTX_DAILY`。
     （`created_at` 已由先執行的 `trg_conversations_force_created_at` 正規化為 `now()`，
     見 §3.4 觸發器順序；計數查詢不看 `deleted_at`，軟刪不釋放額度。）
  6. `RETURN NEW;`。
- 注意：步驟 4 與 5 是兩次查詢，不可合併為一次（條件不同：步驟 4 不限日期、狀態限
  pending／accepted；步驟 5 限當日、狀態不限）。兩次查詢共用同一索引（§5.3）。

### §5.2 帖子連結守衛函數草稿 `guard_post_event_link()`

- 屬性：普通函數（同 `guard_post_status` 模式，非 SECURITY DEFINER；它只檢查 `NEW`／`OLD`
  的值，不須跨表讀取）。
- 規則（S2 明確拒絕，不靜默還原）：
  - INSERT：`current_user <> 'service_role'` 且 `NEW.event_id IS NOT NULL` → 拋 `F14_CTX_TAMPER`
    （「只有管理員可以在發布時連結活動」）。
  - UPDATE：`current_user <> 'service_role'` 且 `NEW.event_id IS DISTINCT FROM OLD.event_id`
    → 拋 `F14_CTX_TAMPER`。
  - service_role 全面放行（含發布時填寫與事後糾正；事後糾正須同步寫 `audit_log`，見 §4.2）。
- 掛載：`trg_posts_guard_event_link`，`BEFORE INSERT OR UPDATE ON public.posts`。
  與既有 `trg_posts_guard_status` 並存；兩者皆不改寫 `NEW.event_id`（只拒絕），故無觸發器互相覆寫問題。

### §5.3 觸發器與索引建議

**觸發器（`conversations`，字母序即執行序）**：

| 順序 | 觸發器 | 函數 | 說明 |
|---|---|---|---|
| 1 | `trg_conversations_force_created_at`（既有） | `force_created_at_now()` | 正規化 `created_at = now()`，計數邊界可信。 |
| 2 | `trg_conversations_guard_context_daily_limit`（新增） | `guard_conversation_context_daily_limit()` | 取情境鎖（第一鍵 20261216）→ 未結束檢查 → 當日計數。 |
| 3 | `trg_conversations_guard_daily_limit`（既有） | `guard_conversation_daily_limit()` | 取發起人鎖（第一鍵 20261214）→ 計 15 條總上限。兩守衛並存、各自獨立判定，取較嚴者。 |
| 4 | `trg_conversations_guard_status`（既有） | `guard_conversation_status()` | 狀態機與 F-02 檢查，不取鎖。 |

**索引（新增 2 個）**：

- `idx_conversations_context_pair_created ON public.conversations
  (context_key, party_lo, party_hi, created_at)`——支撐 §5.1 步驟 4、5 的兩次查詢。
- `uq_conversations_context_open ON public.conversations
  (context_key, party_lo, party_hi) WHERE status IN ('pending', 'accepted')`——
  部分唯一索引，縱深防禦：即使守衛函數被繞過（例如未來有人以 service_role 以外的
  超級使用者路徑寫入），同一情境同時最多一條未結束對話的物理約束仍在。
  違規時 PostgreSQL 拋 `unique_violation`（SQLSTATE 23505）；UI V2 契約須把 23505
  對映到 `F14_CTX_OPEN`（見 §5.5）。注意此索引對 service_role 同樣生效（見 §4.1 #9）；
  既有 `uq_conversations_open` 保留不動。

**物件計數影響預估**（供回歸計畫重算參考，須以最終全量重建實測為準，不得照抄）：
函數 ＋2（`guard_conversation_context_daily_limit` 為 SECURITY DEFINER，
`guard_post_event_link` 不是）→ SECURITY DEFINER 總數 16→17（與 SEC-07 §10.2
對 pair 守衛的預估一致，巧合但數值相同）；
觸發器 distinct ＋2（`trg_conversations_guard_context_daily_limit`、
`trg_posts_guard_event_link`）；索引 ＋2。
SEC-07 §10 的 317 總數預估（函數 40→41、觸發器 60→61）是按**全域 pair 方案（1 函數 1 觸發器 1 索引）**
算的，情境化方案的物件數不同，**回歸總數與物件計數皆須重算**（見 §6）。

### §5.4 計數語義（對照用戶已定案規則逐項落實）

| 用戶規則 | 落實方式 |
|---|---|
| 同一對、同一情境、同一 UTC 日最多成功建立 1 條 | §5.1 步驟 5：當日計數 `>= 1` 即拒。 |
| A→B 與 B→A 共用額度 | 正規化無向對（生成列＋鎖鍵＋計數查詢皆用 `least`／`greatest`）。 |
| 不同合法活動或交易情境各自計數 | 不同 `context_key` → 不同計數分組；不同 `event_id`／不同獨立鍵互不干擾。 |
| pending、accepted、declined、closed 均計入 | 當日計數查詢**不加狀態條件**（四種全計）。 |
| 成功建立後關閉或取消不退回當日額度 | 同上：closed 仍計入當日計數；關閉只解除「未結束」阻擋（步驟 4），不解除日計數（步驟 5）。 |
| 未成功建立的請求不消耗額度 | 被拒的 INSERT 不產生列；計數只數已存在的列。 |
| 當日被拒後不得在同一情境反覆申請 | 當日計數已 `>= 1`（第一條成功建立的列仍在當日）→ 任何重試皆被拒。註：若第一條從未成功建立（例如每次都在 F-02 被拒），則無列可數，重試不受本守衛擋——這是正確的：本守衛計的是「成功建立」，不是「嘗試次數」。 |
| 次日可重新申請，但仍受權限、安全限制及未結束對話約束 | 次日 `created_at >= date_trunc('day', now())` 重新計算，日計數歸零；但步驟 4 的未結束檢查**不限日期**，昨日未結束的對話仍擋。 |
| 同一情境仍有未結束對話時，跨日亦不得重複建立 | §5.1 步驟 4：`status IN ('pending','accepted')` 且不限日期。 |
| 保留每帳號每日 15 條新對話總上限 | 既有 `guard_conversation_daily_limit` 保留並存；兩守衛取較嚴者。 |
| 不影響既有對話正常回覆及獨立訊息上限 | 本守衛只掛 `BEFORE INSERT`；UPDATE（狀態流轉）與 `messages` 寫入完全不受影響；訊息 10 條上限（`guard_message_limit`）不動。 |

**「未結束」的定義（須特別說明）**：本文件定義未結束 = `status IN ('pending','accepted')`，
**不含 `declined`**。理由：declined 是帖主已作出的終局決定；若 declined 亦視為未結束，
則被拒後、次日重申請的用戶規則（「次日可重新申請」）會被架空——declined 的對話若無人手動
改為 closed，將永久阻擋該情境的一切重申請。既有 `uq_conversations_open` 用的是
`status <> 'closed'`（含 declined），那是**帖子粒度**的舊約束，本文件不改它；
但在**情境粒度**的新檢查中，declined 必須視為已結束，否則與用戶規則衝突。
此差異須在實作測試中明確覆蓋（declined 後次日重申請成功；declined 同日重申請仍被日計數擋下）。

### §5.5 錯誤碼建議（供 UI V2 契約用）

既有守衛用 plain `RAISE EXCEPTION '中文訊息'`（SQLSTATE 預設 P0001），無機器可讀碼。
本文件建議 0013 的新錯誤沿用 P0001、但在訊息開頭加機器可讀前綴 `[CODE]`，
UI V2 以前綴匹配映射文案；**不改既有守衛的訊息**（0003 凍結），舊錯誤由 UI 繼續以既有方式處理。

| 錯誤碼（前綴） | 拋出點 | 建議 DB 訊息（技術文字，非最終用戶文案） | UI V2 建議映射（文案由產品定稿，此處僅示意） |
|---|---|---|---|
| `[F14_CTX_DAILY]` | §5.1 步驟 5 | `同一情境今日已建立過對話，請明日再試` | 「你們今天已就這件事聯絡過一次，請明天再試。」 |
| `[F14_CTX_OPEN]` | §5.1 步驟 4（或唯一索引 23505） | `同一情境已有未結束的對話` | 「你們關於這件事的對話還沒結束，請先在原對話中繼續。」 |
| `[F14_CTX_UNLINKED]` | §5.1 步驟 2（D-3 若選 fail-closed 分支） | `此帖子尚未連結活動情境，無法建立對話` | 「這則帖子還沒確認是哪個活動，請稍後再試或聯絡管理員。」 |
| `[F14_CTX_TAMPER]` | §5.1 步驟 1、§5.2 | `不允許自行設定情境識別` | 不向用戶顯示細節，記日誌；前端不應送出此類欄位。 |
| （既有，無前綴） | `guard_conversation_daily_limit` | `每人每日最多建立 15 條對話` | 既有文案不變。 |
| （既有，無前綴） | `guard_conversation_status`／F-02 | `只能向已發布帖子的作者提出聯絡申請` | 既有文案不變。 |

契約注意事項：

- UI 不得解析中文訊息全文做分支（文案可能改）；只以前綴 `[F14_CTX_*]` 分支。
- 唯一索引違規（23505）無前綴：UI／Edge 層須把 `uq_conversations_context_open` 的 23505
  對映到 `F14_CTX_OPEN`（以後端錯誤碼對映表實作，不在 DB 內）。
- 最終用戶文案由產品定稿（SEC-07 §4.4 第 6 問的待決事項）；DB 訊息只保證技術正確與前綴穩定。
- `F14_CTX_TAMPER` 是客戶端程式錯誤信號：正常前端永遠不應觸發；觸發即記日誌調查，
  不向用戶顯示可操作的重試指引。

### §5.6 稽核查詢建議（唯讀，供管理員定期執行）

- 同一作者、同一日、多個不同 `event_id` 的已發布帖子（疑似同一活動被拆成多情境）：
  按 `(author_id, created_at::date)` 分組，計不同 `event_id` 數，列出可疑組供抽查。
- service_role 建立且無對應 `audit_log` 列的對話（見 §3.5）：
  `conversations` 中 `created_at` 當日新增、且無 `audit_log`（`target_type='conversations'`、
  `target_id = conversations.id`）對應者。
- 同一情境鍵被多對共用是否異常：`context_key` 相同但無向對不同的對話數——正常情況下
  一個活動可有多對對話，此查詢只作分佈觀察，不作異常判定。

---

## §6 對 TEST_PLAN／夾具的影響（只列影響，不改測試）

- SEC-07 §10.2 的新增測試 B07-14f～14j、B07-PAR-02 是按全域 pair 方案設計的，
  情境化方案下**須重寫**：14f 改為「同對＋同情境同日第 2 條被拒」；新增「同對＋不同情境
  同日各 1 條放行」、「同對＋同情境不同帖子同日第 2 條被拒」、「同情境未結束跨日重建被拒」、
  「declined 後次日重申請放行」、「未連結帖子（D-3 分支）被拒／放行」、
  「客戶端自帶 `context_key`／`event_id` 被拒」等項。**回歸總數 317 須重算**，
  不得沿用全域方案的數字。
- 夾具重設（SEC-07 §4.3 的 6 處衝突仍在，另加情境鍵）：
  02b 的 C1–C5（B→A 同日 5 條，對 P1–P5）——在情境化規則下是否合法，
  取決於 P1–P5 的 `event_id`：若五帖各取不同情境鍵，C1–C5 全部合法、無須重設；
  若五帖被定為同一活動，則只剩 1 條合法。**建議夾具為 P1–P5 指定五個不同的情境鍵**
  （不同 `event_id` 或不同獨立鍵，皆由 service_role 在發布步驟寫入），
  以保留既有覆蓋；另立新夾具專門覆蓋「同一情境多帖」的拒絕路徑。
  同理 B07-14d（U1→U2 同日 15 條，16 篇帖子）須為 16 篇帖子指定互不相同的情境鍵，
  否則第 2 條起即被情境守衛拒絕；B07-09d／09g（U3→U2 同日 2 條）亦同。
- 測試帳號 UUID 不得重用（既有規則）：新夾具的對與情境鍵須全庫 grep 確認無衝突。
- R-85（SECURITY DEFINER 清單）與 T-REV-03（物件計數）：見 §5.3 末段預估，須以最終
  全量重建實測為準，不得照抄本文件的預估數字。

---

## §7 未決事項清單（須用戶／協調員定案後方可實作）

| 編號 | 問題 | 本文件建議 | 阻擋 |
|---|---|---|---|
| D-1 | 活動級 vs 物品級粒度（§2.4） | 活動級（同一活動不同物品共用額度） | 是：決定情境鍵的粒度，影響 §5.1 派生邏輯是否須交易物件。 |
| D-2 | 情報帖是否可豁免連結 | 不豁免，統一規則 | 否：若豁免，情報帖改走按帖子計數，須另寫規則。 |
| D-3 | 未連結帖子（`event_id IS NULL`）的對話：放行（fallback 獨立鍵）或拒絕（`F14_CTX_UNLINKED`） | 管理員在發布時簽發獨立鍵，故正常流程下不應出現 NULL；NULL 出現時建議拒絕（fail-closed，問題可被發現、可被管理員修復），但本文件不擅自定案 | 是：決定 §5.1 步驟 2 的分支。 |
| D-4 | `event_id` 值域驗證是否升級為活動註冊表（M2，§4.3） | 本輪不做；管理員簽發已足夠起步 | 否：不影響 0013 實作。 |
| D-5 | 錯誤文案最終定稿（UI V2 用戶可見文字） | DB 只定前綴與技術訊息；用戶文案由產品定稿 | 否：不影響 DB 實作，但影響 UI V2 契約。 |
| D-6 | 夾具重設授權（§6：P1–P5／16 篇帖子的情境鍵指定＋新夾具） | 指定互不相同的情境鍵保留既有覆蓋；另立新夾具覆蓋同情境拒絕路徑 | 是：重設本身即改測試檔，須單獨批准（SEC-07 §4.4 第 8 問同理）。 |
| D-7 | 0013 是否與 0001–0012 同批首次遠端套用（沿用 SEC-07 §10.4 M-02） | 建議同批（尚未遠端套用，無既有資料要遷移；回填註解見 §4.1） | 是：影響 dry-run 預期檔數與套用清單。 |

---

## 附錄 A：候選情境鍵逐一否決表（證據）

| 候選鍵 | 否決原因 |
|---|---|
| `post_id` | 帖子級，太細。同一活動多帖各得新額度（違反核心要求）。 |
| `kind` | 僅三值，太粗；同一活動可橫跨三種 kind；作者自選，可規避。 |
| `star_id` | 自由文字、無代碼表（0002 明載前端序號不可靠）；同一藝人一日多活動會誤殺。 |
| `venue`／`meet_where`／`meet_time` | 自由文字、無正規化、作者可改；同場館不同日會誤殺，改寫即繞過。 |
| `title`／`body` 模糊比對 | 誤判＋漏判並存，無法寫成確定性守衛，無法測試（見 §2.3）。 |
| `price`／`deal_type` | `deal_type` 無枚舉、`price` 可空，皆無活動語義。 |
| `claim_codes.post_id` | 對話建立時尚未產生；一帖可多碼；且為帖子粒度（見 §1.3）。 |
| `user_favorites.event_id` | 使用者自己的收藏資料，不是帖子屬性；且同一活動可被多人收藏、同一人可收藏多活動，無法反推帖子情境。 |
| 無向對（pair）本身 | 即全域方案，已被用戶定案取代（見 §4.4）；誤殺不同活動的合法對話。 |

## 附錄 B：核查方法

- 全庫 grep `event_id`／`linked_event`（0001–0012）：僅 0002、0012 命中，皆為使用者集合資料，
  無帖子／對話側命中——`posts` 無 `event_id` 的結論來自原始檔案全文閱讀與 grep 交叉核對。
- `posts`／`conversations` 欄位表逐欄抄自 0003 原文；守衛計數邏輯逐行抄自
  `guard_conversation_daily_limit`／`guard_conversation_status` 原文；
  `force_created_at_now` 抄自 0001 原文；`audit_log` 表結構抄自 0005 原文。
- 夾具 P1–P5 的 kind／`star_id`／標題抄自 `push-src/dbtest/02b-fixtures.sql` 原文。
- 本文件未執行任何 SQL、未連接任何資料庫、未修改任何 migration 或測試檔。

# SEC-09 任務 4：新增 migration 0014 相容性驗證計畫

> 文件編號：`sec09/04-migration-compat.md`
> 任務：SEC-09 設計工人 A4（任務 4）
> 性質：**唯讀分析＋驗證計畫**。本文件不含任何可執行 migration、不修改程式碼、不跑寫入測試、不推送。
> 狀態：設計稿（DRAFT）。0014 實作內容由 SEC-09 任務 1–3 定案後，本計畫須先對照 0014 實際 diff 做一次「實例化核對」（見 §0.3），才能執行。

## §0 前提與邊界

### §0.1 基線

| 項目 | 值 |
|---|---|
| Repo／分支 | `laicheukwan/chasing-app`，`v0.2-accounts-sync` |
| HEAD | `0a3b82c9b2b627fbbe36be01b49d4309f68d1066`（遠端為準） |
| 工程基線 | `0b92fa7a` |
| 凍結範圍 | migration 0001–0013（blob SHA 已鎖定，12/12 凍結＋0013 SHA `2c4398f9…`） |
| 新 migration | 一律 `20261202000014_….sql`（檔名時間戳 `20261202000014`），不得就地修改 0001–0013 |
| 隔離環境 | 全新 PostgreSQL **17.12** 隔離庫（與遠端 Supabase 同版，見 `branch/TEST-ENV-README.md`） |
| 回歸基線 | 完整回歸 **333/333**（基線 126/126 保留），見 R02 報告 |

### §0.2 決策邊界（HQ-PM-D05–D10／D11）

- **D05**：Artist UUID 為永久關聯鍵，保留既有七個 UUID；slug、外部 ID、別名為映射。**0014 不得更名、重編或重鍵任何既有 Artist UUID。**
- **D06**：獨立永久 Event UUID，保留來源映射及歷史身份；**具體 Event／Context 契約須經 PM 聯合審批後實作**。0014 不得自行建立活動註冊表、不得為 `posts.event_id` 加 FK（活動不在 DB 內、無表可掛，見 0013 註解）、不得改寫既有 `event_id` 值。
- **D07**：先核實 Berriz 條款再決定是否停用；**不得自行修改正式採集**。0014 不得動抓取流程或 `data/events.json`。
- **D08**：SEC-09 限隔離環境修復及測試、限已批准任務。
- **D09／D10**：RES-007 研究分支；IVE、aespa 及一組對照藝人——與 0014 相容性驗證無直接關係，0014 不得為多藝人預留未批准的結構。
- **D11（未批准）**：F-14 結構化欄位或前綴選擇尚未批准，**涉及 F-14 統一身份契約的任務暫緩**。0014 不得改 `context_key` 前綴格式（`evt:`／`standalone:`）、不得改情境鍵派生規則、不得引入結構化情境欄位。若 SEC-09 任務 1–3 的修復觸及上述範圍，須先停下、等 D11 批准，不得以「相容性驗證」名義先行實作。

### §0.3 本計畫的前提假設與實例化核對

0014 的實際修復內容在撰寫本計畫時**尚未定案**（由 SEC-09 任務 1–3 產出）。因此本計畫是**內容無關（content-agnostic）的驗證框架**：所有測試 ID、預期物件計數變化、回填步驟皆以「0014 觸及 X 時」為條件式寫法。

**執行前強制關卡（缺一不可，否則測試不得開始）：**

1. 0014 草稿已存在於隔離分支，檔名符合 `20261202000014_*.sql`，且 0001–0013 blob SHA 與基線一致（重核 12/12＋0013）。
2. 填寫附錄 A「0014 實例化核對表」：逐條勾選 0014 實際觸及的物件（表／欄位／函數／觸發器／索引／政策／授權），並把 §1 風險點中「不適用」者逐項劃除、註明理由；**不得以「全部適用」帶過，也不得以「全部不適用」跳過矩陣。**
3. 依核對表結果，更新 §3 對照實驗的「預期變化」欄（函數／觸發器／索引／SECURITY DEFINER 的精確增量），並更新 R-85 預期清單（見 MC-27）。
4. 執行者須與 0014 撰寫者為不同人（第二層獨立性，見 AGENTS.md 三層品質控制）。

---

## §1 0001–0013 結構要點與 0014 相容性風險點

### §1.1 結構要點總表（0001–0013，隔離庫全量重建實測）

| 層 | 實測值（0001–0013，含 00b 測試鏡像） | 來源 |
|---|---|---|
| 表 | **18 張**，RLS 全開 | R02 §物件計數 |
| 政策 | **34 條**（30 public＋4 storage） | 同上 |
| 觸發器 | **62 個 distinct**（89 個 event 列；另 `auth.users` 1 個 `on_auth_user_created`） | 同上 |
| 函數 | **42 個** | 同上 |
| 索引 | **51 個**（遷移層；重建庫量得 53，多出 2 個為測試 scaffolding：`test_results_pkey`、`test_b02_jobs_pkey`） | 同上 |
| 外鍵 | **29 個，全部 `ON DELETE RESTRICT`** | 同上 |
| SECURITY DEFINER | **17 個**（R-85 清單，見 §3.2） | 同上 |
| 視圖（public） | **0** | R-85 |

重點物件（按 migration）：

- **0001**：`profiles`（`user_id REFERENCES auth.users(id) ON DELETE RESTRICT`）、`user_preferences`；`set_updated_at()`、`is_admin()`、`protect_profile_server_fields()`、`guard_avatar_path()`、`handle_new_user()`（SECURITY DEFINER）。
- **0002**：`user_follows`、`user_favorites`（`event_id text`，**無 FK**，命名空間即 `data/events.json` 的 id）、`user_events`、`user_fanclubs`；四表皆 `user_id REFERENCES auth.users(id) ON DELETE RESTRICT`。
- **0003**：`posts`、`conversations`（`post_id REFERENCES posts(id) ON DELETE RESTRICT`；`initiator_id`／`owner_id REFERENCES auth.users(id) ON DELETE RESTRICT`）、`messages`（`conversation_id REFERENCES conversations(id) ON DELETE RESTRICT`）；部分唯一索引 `uq_conversations_open`（同一無向對同時最多一條未結束對話）；守衛 `guard_post_status`、`guard_post_daily_limit`、`guard_conversation_status`、`guard_conversation_daily_limit`（SECURITY DEFINER，建議鎖 20261214）、`guard_message_limit`（SECURITY DEFINER）。
- **0004**：`claims`、`reviews`、`reports`；reviews INSERT 政策保留（0004:95–112），但 0013 已收回表級 INSERT（見下）。
- **0005**：`notifications`、`audit_log`（append-only 慣例；見風險 R-COMP-12）。
- **0006**：Storage `avatars` bucket（512 KB、image/jpeg、png、webp）。
- **0007**：顯式表級授權＋`ALTER DEFAULT PRIVILEGES`（**只對未來新建的表生效**，不會恢復已收回的既有表權限）。
- **0008**：`anonymize_user()`（SECURITY DEFINER，擁有者須為 service_role；只能由 service_role JWT 呼叫）；`mask_contact_on_write()`（SECURITY DEFINER，寫入遮罩）。
- **0009**：稽核假名化；回填 helper `backfill_audit_pseudonyms`（**非** SECURITY DEFINER，以 GRANT 限 service_role）。
- **0010**：帳號刪除工作（`advance_deletion_job`、`start_deletion_job`、`is_user_deletion_in_progress`，皆 SECURITY DEFINER；刪除狀態機）。
- **0011**：日誌保留（`cleanup_audit_logs`、`log_retention_exception_change`，SECURITY DEFINER）。
- **0012**：`user_favorites` 快照欄位（見 §1.2）；`backfill_favorite_snapshots(jsonb)`（SECURITY DEFINER，擁有者 service_role，執行權僅 service_role）；`protect_favorite_snapshot()`（欄位粒度、首次為準）；`force_favorite_snapshot_defaults()`；`chk_user_favorites_snapshot_status`；索引 `idx_user_favorites_snapshot_status`。
- **0013**（255 行，SHA `2c4398f9…`）：`posts.event_id text`（可空、無 FK）；`conversations.context_key text`（**已收緊 NOT NULL**）；生成列 `party_lo`／`party_hi`（`GENERATED ALWAYS AS (least/greatest(...)) STORED`）；守衛 `guard_conversation_context_daily_limit()`（SECURITY DEFINER，建議鎖 20261216）＋觸發器 `trg_conversations_guard_context_daily_limit`；`guard_post_event_link()`（**普通函數**，不在 R-85 清單）＋觸發器 `trg_posts_guard_event_link`；索引 `idx_conversations_context_pair_created`；部分唯一索引 `uq_conversations_context_open`；`REVOKE INSERT ON public.reviews FROM authenticated`（F-09 暫停，V0.4 前）。

### §1.2 0012 快照欄位的相容性要點（0014 若觸及 `user_favorites` 必讀）

- `snapshot_taken_at timestamptz NOT NULL DEFAULT now()`、`snapshot_status text NOT NULL DEFAULT 'active'`（其餘 9 個快照內容欄位可空）；CHECK 約束 `snapshot_status IN ('active','cancelled','changed','removed')`。
- 守衛 `protect_favorite_snapshot()`：非 service_role 改任一 `snapshot_*` 即拒；service_role 僅 `snapshot_status` 隨時可改，其餘 9 欄「按欄位粒度、首次為準」（舊值 NULL 才能填補）；**`snapshot_taken_at` 例外**：service_role 可寫（NOT NULL 且舊值永不為 NULL，凍結它會擋回填）。
- 回填函數只處理 `snapshot_title IS NULL` 的列；單列失敗只計 `errors`、不中斷整批；重跑冪等（`filled`／`removed` 歸零）；`snapshot_starts_at` 只認純 `HH:MM`（或 `HH:MM:SS`）＋`YYYY-MM-DD`，以 **Asia/Seoul** 換算，`「未公布」`或自由文字一律存 NULL，原文保留在 `snapshot_date_text`。
- migration 本身讀不到 `events.json`，回填不在檔內自動執行；未回填前 `snapshot_title IS NULL` 的列前端視為「快照尚未建立」，不得當作已移除。

### §1.3 相容性風險點清單

| ID | 風險點 | 觸及的既有結構 | 後果（若未處理） | 對應測試 |
|---|---|---|---|---|
| R-COMP-01 | **新 NOT NULL 欄位無預設值／無回填**：在已有列的表上 `ADD COLUMN … NOT NULL`（無 DEFAULT）直接失敗 | 任何既有表（`conversations`、`posts`、`user_favorites` 等） | 0014 整檔套用失敗；若在交易中途失敗，須按 §5 走部分失敗恢復 | MC-11～MC-14 |
| R-COMP-02 | **0013 已收緊 `context_key NOT NULL`**：0014 不得假設 `context_key` 可空；任何重建／回填／複製 `conversations` 列的邏輯須先派生鍵 | `conversations.context_key`（0013 末尾 `SET NOT NULL`） | 回填或資料搬移寫入 NULL 即違反約束；0013 檔頭已載明「已有對話列的庫須先回填再收緊」——0014 若改派生規則，舊列與新規則不一致 | MC-07、MC-15 |
| R-COMP-03 | **生成列 `party_lo`／`party_hi` 不可寫、不可任意 DROP**：`GENERATED ALWAYS` 欄位寫入即報錯；DROP 會連帶失效 `uq_conversations_context_open` 與守衛函數的參照 | `conversations.party_lo`／`party_hi`、部分唯一索引、守衛函數 | 0014 誤寫生成列或誤 DROP 導致守衛失效、F-14-PAIR 計數崩壞 | MC-08、MC-22 |
| R-COMP-04 | **部分唯一索引雙重約束**：`uq_conversations_open`（0003）與 `uq_conversations_context_open`（0013）並存；service_role 亦受索引約束（索引無角色例外） | 兩條部分唯一索引 | 0014 新增寫入路徑（如管理員代發、回填、資料修復）若繞過守衛仍會撞 23505；錯誤須對映至 `[F14_CTX_OPEN]`，不得把 23505 原文洩漏給客戶端 | MC-09、MC-16 |
| R-COMP-05 | **觸發器執行順序由名稱字母序決定**：`conversations` BEFORE INSERT 順序為 `force_created_at` → `guard_context_daily_limit` → `guard_daily_limit` → `guard_status`；建議鎖取得順序須全域一致（20261216 → 20261214） | 4 個 BEFORE INSERT 觸發器、建議鎖 20261216／20261214／20261202 | 0014 新觸發器名稱若插隊（如字母序在 `guard_context` 之前卻取鎖），可能改變鎖順序、引發死結，或在 `created_at` 正規化前讀到未正規化的時間 | MC-10、MC-21 |
| R-COMP-06 | **建議鎖鍵空間碰撞**：新守衛若沿用 20261216／20261214 或以相同第二鍵雜湊不同語義，會與既有計數互斥或誤互斥 | `pg_advisory_xact_lock`（20261202／20261214／20261216） | 誤鎖導致正常對話被拒，或漏鎖導致並行繞過日限額 | MC-10、MC-21 |
| R-COMP-07 | **FK 全部 `ON DELETE RESTRICT`**（29 個）：0014 不得假設可級聯刪除；任何資料清理／回填／刪除狀態機異動須先處理子表 | 全部 FK（`posts`、`conversations`、`messages`、`user_*` 等） | 誤加 `ON DELETE CASCADE` 或清理順序錯誤會刪子表資料或整批失敗 | MC-17、MC-22 |
| R-COMP-08 | **`posts.event_id` 無 FK、值域靠管理員簽發**（D-4）：0014 不得為其加 FK、不得以「活動不存在即拒絕」改變 D-3 fallback 語義；R02 §5.4：event_id 改名／合併／別名無程序，限額會被拆分 | `posts.event_id`、`context_key` 派生 | 誤加 FK 會使既有未連結帖子寫入失敗；誤改派生會拆分既有限額、舊 `context_key` 成孤兒鍵 | MC-15、MC-23 |
| R-COMP-09 | **D11 未批准**：0014 不得改 `context_key` 前綴格式、不得引入結構化情境欄位、不得改情境鍵派生規則 | `evt:`／`standalone:` 前綴契約、UI V2 前綴匹配 | 前綴一改，UI V2 文案對映失效；已建立對話的 `context_key` 與新規則脫鉤 | MC-23（閘門） |
| R-COMP-10 | **F-09 REVOKE 的靜默恢復風險**：0007 模式的 `GRANT … ON ALL TABLES` 會悄悄恢復 `reviews` INSERT；0007 預設授權只對未來表生效，不會恢復既有表 | `reviews` 表級 INSERT、G-17 常駐探針 | 0014 若含任何廣義 GRANT（如 `ON ALL TABLES`、`ON ALL FUNCTIONS`），F-09 暫停即被無聲解除 | MC-18、MC-26 |
| R-COMP-11 | **快照不可變守衛**：0014 若回填／修復 `user_favorites`，須遵守「欄位粒度、首次為準」；`snapshot_taken_at` 例外僅 service_role 可寫；回填函數擁有者須為 service_role（否則守衛以 `current_user` 判斷會擋下寫入） | `protect_favorite_snapshot()`、`backfill_favorite_snapshots()` | 回填被守衛整句拒絕、資料列卡在不完整快照（F-RV-01 復發）；函數由 postgres 擁有時回填全失敗 | MC-13、MC-19 |
| R-COMP-12 | **稽核與刪除狀態機**：`audit_log` append-only 慣例；0008 `anonymize_user`、0010 刪除工作、0011 日誌保留互相牽制；R02 §5.3：service_role 豁免經 API 可能靜默失效、audit_log `actor_id` 恆為 NULL | `audit_log`、`anonymize_user`、刪除狀態機 | 0014 若刪／改稽核列、或以 `session_user` 單一條件判斷豁免，稽核鏈斷裂或豁免靜默失效（fail-closed 方向） | MC-20、MC-24 |
| R-COMP-13 | **時區語義分裂**：日限額用資料庫時區日（即 UTC 日，`date_trunc('day', now())`）；快照時間換算用 Asia/Seoul；`isAllDay` 條目另有 UTC＋1 天規則（Berriz 採集層） | 守衛函數日邊界、`snapshot_starts_at` | 0014 若混用 KST 日邊界計日限額，當日計數在 UTC／KST 交界錯算；快照若編造未公布時間，顯示錯誤 | MC-14、MC-19 |
| R-COMP-14 | **0007 預設授權與新物件**：0014 新增表／函數若依賴 0007 的 `ALTER DEFAULT PRIVILEGES` 自動放行，會對 anon／authenticated 意外開放；新增函數須顯式 REVOKE＋GRANT（0012 模式） | 0007 預設授權 | 新表／新函數未經授權審查即暴露給 anon／authenticated | MC-18、MC-25 |
| R-COMP-15 | **0013 回填缺口是前車之鑑**：0013 的 `context_key` 回填**不在檔內**（檔頭註明須人工先回填）；R02 保留 REMOTE TEST REQUIRED：B01／B05／0013 回填皆未實證 | 0013 檔頭前置檢查 | 0014 若把回填寫成「檔外人工步驟」卻無檢查清單，遠端套用時同一缺口重演（NOT NULL 收緊失敗才發現） | MC-12、MC-15 |
| R-COMP-16 | **長交易與大表鎖**：`conversations`／`messages`／`user_favorites` 回填若單一交易全表 UPDATE，會長時間持有列鎖，與建議鎖疊加可能阻塞正常寫入；`CREATE INDEX CONCURRENTLY` 不能在交易區塊內執行（Supabase migration 在交易內跑） | 回填函數、大表 | 套用期間寫入阻塞、逾時；或為求併發而誤用 `CONCURRENTLY` 導致整檔報錯 | MC-19、MC-21 |
| R-COMP-17 | **D05 永久鍵**：0014 不得更名／重編 Artist UUID；多藝人（D10）對照組結構未經批准，不得預留 | 既有七個 Artist UUID | UUID 一改，既有收藏／關注／快照的關聯鍵全斷 | MC-23（閘門） |

---

## §2 驗證矩陣

### §2.1 矩陣總覽

| 維度 | 場景 A：空庫全新套用 | 場景 B：既有資料庫套用 | 場景 C：NOT NULL／回填 | 場景 D：回滾／前向修復 | 場景 E：部分失敗恢復 |
|---|---|---|---|---|---|
| 起始狀態 | 全新空庫（無任何 migration） | 0001–0013 已套用＋模擬使用者資料（見 §2.2） | B 的子集，聚焦新 NOT NULL 欄位 | A 或 B 套用 0014 後發現問題 | 0014 執行中途報錯 |
| 套用方式 | `0001→0014` 依序一次套完 | 僅套用 `0014`（單檔） | 同 B，分步（先加可空欄→回填→收緊） | 不執行 down migration；以前向修復 migration（0015 候選）處理 | 視失敗點按 §5.3 分支處理 |
| 通過標準 | 全部 14 檔成功、物件計數符合 §3 預期、完整回歸 333／333＋新增 MC 項全 PASS | 0014 成功、既有資料零遺失／零改寫（雜湊比對）、既有守衛行為不變、回歸 333／333＋MC 全 PASS | 回填前後計數一致、NOT NULL 收緊成功、回填冪等（重跑差量為零） | 前向修復後回歸全 PASS、問題行為消失、資料無損 | 恢復後庫狀態可判定（全有或全無）、可重跑 0014 至成功 |
| 測試 ID | MC-01～MC-06 | MC-07～MC-10、MC-15～MC-21 | MC-11～MC-14、MC-19 | MC-22～MC-24 | MC-25～MC-26（＋MC-22） |

### §2.2 場景 B 模擬使用者資料（夾具要求）

夾具須覆蓋以下既有資料型態（沿用 `dbtest/02b-fixtures.sql`、`02c-pair-context.sql` 模式，不得用真實使用者資料）：

1. **對話**：已連結帖子（`event_id` 非 NULL）與未連結帖子（`event_id` NULL）的對話各至少 3 條；狀態覆蓋 pending／accepted／declined／closed；同一無向對、同一情境、同日與跨日各一組；含一條 service_role 代發對話（稽核列存在）。
2. **帖子**：含 `event_id` 已填、未填、以及**重複／錯填 `event_id`** 各一（R02 §5.4：遠端套用前須以稽核查詢確認既有 `event_id` 無重複或錯填——本計畫把該查詢列為 MC-15 前置檢查）。
3. **收藏**：`user_favorites` 含已回填快照列、未回填列（`snapshot_title IS NULL`）、`snapshot_status='removed'` 列、以及 title 為空字串的異常列（F-RV-02 案例）。
4. **評價／舉報**：`reviews` 含歷史評價（F-09 暫停後仍須可讀）；`reports` 含各狀態。
5. **帳號刪除進行中**：至少一組刪除工作進行中列（0010 狀態機），驗證 0014 不干擾刪除流程。
6. **稽核**：`audit_log` 含 service_role 豁免列（`action='conversation.create.service_role'`）與假名化列。
7. **規模檔**（僅 MC-19 大資料量項）：`conversations` ≥ 10,000 列、`user_favorites` ≥ 10,000 列（生成式夾具，見 MC-19），驗證回填耗時與鎖行為；**不得**把規模檔混入其他測試的夾具（會拖慢回歸）。

### §2.3 NOT NULL 新增欄位策略（0014 撰寫規範，驗證時逐條核對）

0014 若新增 NOT NULL 欄位，**只接受以下兩種寫法**，其餘寫法視為設計缺陷、驗證直接 FAIL：

- **策略 N1（有安全預設值）**：`ADD COLUMN … NOT NULL DEFAULT <常量>`——預設值須為與業務語義一致的常量（如 `'active'`、`now()`），不得用佔位字串（如 `'unknown'`）掩蓋缺失。驗證：空庫與既有庫皆一次成功；既有列皆得預設值（MC-11）。
- **策略 N2（分步回填）**：① `ADD COLUMN … NULL` → ② 回填（冪等函數或單句 UPDATE，見 §2.4）→ ③ 驗證無 NULL 殘留（`SELECT count(*) … WHERE col IS NULL` = 0，須留存查詢結果）→ ④ `ALTER COLUMN … SET NOT NULL`。**③ 與 ④ 之間不得有其他寫入**（否則新寫入的 NULL 列會使 ④ 失敗）。驗證：MC-12。
- **禁止**：`ADD COLUMN … NOT NULL` 無 DEFAULT（R-COMP-01）；先收緊再回填；以 `UPDATE … SET col = NULL` 之類繞過。

### §2.4 回填函數規範（0014 撰寫規範，驗證時逐條核對）

沿用 0012 `backfill_favorite_snapshots` 已驗證的模式：

1. 只處理「尚未回填」的列（以可判定條件，如目標欄位 IS NULL 或狀態標記），已有值者不動。
2. 單列失敗只計 `errors`、不中斷整批；回傳 `{filled, removed, errors, error_ids}` 結構化結果（或等效）。
3. 冪等：重跑第二次 `filled`／`removed` 皆為 0（MC-19 驗證）。
4. 執行權僅 service_role（REVOKE FROM public／anon／authenticated＋GRANT TO service_role）；函數內以 `auth.jwt() ->> 'role'` 判斷呼叫者（SECURITY DEFINER 函數內 `current_user` 是擁有者，不能用來分辨呼叫者）。
5. 函數擁有者須為 service_role（若回填觸及受守衛保護的表，如 `user_favorites`，否則守衛擋寫入，見 R-COMP-11）。
6. 時區：日期邊界用 UTC 日；顯示用時間換算用 Asia/Seoul；未公布時間存 NULL、不得編造（R-COMP-13）。
7. 大資料量：逐列迴圈＋單列例外捕捉；不得單一長交易全表鎖死（MC-19 量測套用耗時與鎖等待）。

### §2.5 場景 D／E 原則（詳見 §5）

- **無可執行 down migration**：Supabase migration 歷史不可逆；0014 出錯一律以前向修復（新 migration 0015 候選）處理，不得 `DROP` 後重跑舊檔、不得手動改 `schema_migrations`。
- 部分失敗恢復的判定標準只有兩種終態：**「0014 全有」（重跑至成功）或「0014 全無」（前向修復至等效未套用）**，中間態不得留置過夜。

---

## §3 對照實驗：主庫（0014）vs 對照庫（0001–0013）

### §3.1 方法

1. **雙庫平行重建**：同一台 PG 17.12、同一 `rebuild` 腳本、同一夾具，建兩個隔離庫：
   - 對照庫 `chasing_mc_ctrl`：套用 0001–0013＋00b 測試鏡像。
   - 主庫 `chasing_mc_main`：套用 0001–0014＋00b 測試鏡像。
   兩庫除 0014 外**零差異**（同一夾具、同一 00b、同一時區 `UTC`、同一角色集合）。不得共用叢集外的既有測試庫（避免 D-FINALQA-01 類順序相依污染）。
2. **三輪比對**：標準順序、重複跑、反序（沿用 Final QA／SEC-08 的三輪＋反序做法）；每輪先跑完整回歸（333 項基線）再跑 MC 項。
3. **比對維度**：
   - （a）物件計數（§3.2 預期變化表，須在實例化核對後填精確增量）；
   - （b）R-85 清單（SECURITY DEFINER 函數名單，字母序）；
   - （c）政策／觸發器／函數／索引的**名稱清單 diff**（不得只比數量——數量一致但名稱被換掉即是回歸）；
   - （d）既有行為探針：G 系列（授權）、R 系列（RLS）、B07 系列（並行／限額）、F09-PAUSE-02——主庫與對照庫結果須**完全一致**，差異只允許出現在 0014 設計文件事先聲明的項目（須逐項列出，見 MC-28）。
   - （e）既有資料雜湊：場景 B 夾具在套用 0014 前後，對 `conversations`、`posts`、`user_favorites`、`reviews`、`audit_log` 做欄位級雜湊比對（除 0014 設計聲明會改寫的欄位外，須零差異）。

### §3.2 基線物件計數（對照庫預期值，0001–0013 實測）

| 物件 | 對照庫預期 | 主庫預期（待實例化核對後填） |
|---|---|---|
| 表 | 18（RLS 全開） | 18＋（0014 新增表數；預期 0，若新增表須另行批准） |
| 政策 | 34（30 public＋4 storage） | 34＋（0014 新增政策數；預期 0） |
| 觸發器 distinct | 62（89 event 列；另 auth 1 個） | 62＋（0014 新增觸發器數） |
| 函數 | 42 | 42＋（0014 新增函數數；須區分 SECURITY DEFINER 與普通函數） |
| 索引（遷移層） | 51（重建庫量得 53，含 2 個 scaffolding） | 51＋（0014 新增索引數；部分唯一索引須註明 WHERE 條件） |
| 外鍵 | 29（全 RESTRICT） | 29＋（0014 新增 FK 數；新增 FK 須註明 ON DELETE 動作，CASCADE 須另行批准） |
| SECURITY DEFINER | **17**（R-85 清單如下） | 17＋（0014 新增 SECURITY DEFINER 數；R-85 預期須同步更新，見 MC-27） |
| public views | 0 | 0（0014 不得新增視圖；視圖會繞過 RLS 審查） |

**R-85 清單（對照庫，17 個，字母序）**：`advance_deletion_job`、`anonymize_user`、`avatar_paths_for_user`、`backfill_favorite_snapshots`、`cleanup_audit_logs`、`guard_conversation_context_daily_limit`、`guard_conversation_daily_limit`、`guard_message_limit`、`guard_post_daily_limit`、`guard_report_daily_limit`、`handle_new_user`、`is_user_deletion_in_progress`、`list_orphan_avatar_prefixes`、`log_retention_exception_change`、`mark_avatar_manual_cleaned`、`mask_contact_on_write`、`start_deletion_job`。
（`guard_post_event_link` 為普通函數，不在清單；`backfill_audit_pseudonyms` 非 SECURITY DEFINER，不在清單。歷次教訓：各輪數字因套用範圍不同而異，**不得照抄舊數字，須以最終全量重建實測為準**。）

### §3.3 預期變化登記規則

- 任何一項計數變化（＋1 函數、＋1 觸發器、＋1 索引、＋1 政策）都須在 0014 設計文件中有對應的設計條目；**無設計條目的變化即為未授權變更**，驗證 FAIL。
- 反之，設計文件聲明的變化若未在主庫出現（漏建），亦為 FAIL。
- 0014 不得刪除或更名任何既有物件（函數改以 `CREATE OR REPLACE` 同名覆寫者，須在核對表註明「同名覆寫」並列出行為差異）。

---

## §4 驗證測試 ID 清單

編號規則：沿用既有慣例（`R-` 回歸、`B07-` 並行、`G-` 授權探針、`F09-` 政策項），新增前綴 **`MC-`**（Migration Compat）。MC 項不計入 333 基線總數，獨立計數（目標 MC 全 PASS 後，總數表述為「333／333＋MC-n／n」）。

執行順序：MC-01→MC-28 依序執行；**閘門項（MC-15、MC-23）失敗即全輪停止**，不得跳過續跑。

| ID | 測試 | 場景 | 預期結果 | 隔離要求 |
|---|---|---|---|---|
| MC-01 | 空庫全新套用 0001–0014 依序成功，無報錯 | A | 14 檔皆成功；`schema_migrations` 含 14 條版本記錄 | 全新 PG 17.12 隔離庫 `chasing_mc_main` |
| MC-02 | 空庫物件計數符合 §3.2 主庫預期 | A | 表／政策／觸發器／函數／索引／外鍵／SECURITY DEFINER 數量與名稱清單皆與預期一致 | 同 MC-01 |
| MC-03 | 空庫 R-85 清單符合更新後預期 | A | SECURITY DEFINER 名單與更新後 R-85 一致（字母序）；public views 為 0 | 同 MC-01 |
| MC-04 | 空庫完整回歸 333／333 | A | 基線 126／126 保留；三輪＋反序皆 333／333 | 同 MC-01；三輪＋反序 |
| MC-05 | 空庫基本寫入路徑（建帖→建對話→發訊息→收藏） | A | 各路徑成功；`context_key` 由守衛派生、非 NULL；`party_lo`／`party_hi` 自動生成 | 同 MC-01 |
| MC-06 | 空庫 F-09 暫停仍生效 | A | authenticated INSERT reviews → 42501；SELECT 歷史評價正常；service_role 寫入正常 | 同 MC-01 |
| MC-07 | 既有資料庫單檔套用 0014 成功 | B | 僅套用 0014 成功，無報錯；0001–0013 未被重跑 | 隔離庫 `chasing_mc_main`（場景 B 夾具，見 §2.2） |
| MC-08 | 既有 `conversations` 列不受損 | B | 套用前後雜湊一致（除設計聲明改寫的欄位外）；`context_key` 全為非 NULL；生成列值與 `least`／`greatest` 一致 | 同 MC-07 |
| MC-09 | 既有部分唯一索引仍生效 | B | 同情境同對再建未結束對話 → 23505（對映 `[F14_CTX_OPEN]`）；service_role 亦受索引約束 | 同 MC-07 |
| MC-10 | 觸發器執行順序與鎖順序不變 | B | BEFORE INSERT 觸發器字母序與基線一致；建議鎖取得順序 20261216→20261214 無死結（並行探針 B07 模式重跑） | 同 MC-07；並行探針 |
| MC-11 | N1 策略：有預設值的 NOT NULL 新欄位 | C | 空庫與既有庫皆一次成功；既有列皆得預設值；新寫入不帶該欄亦得預設值 | A、B 雙庫 |
| MC-12 | N2 策略：分步回填後收緊 NOT NULL | C | ①加可空欄→②回填→③零 NULL 驗證（留存查詢結果）→④收緊，皆成功；③④之間無其他寫入 | B 庫；步驟留存日誌 |
| MC-13 | 回填函數權限與擁有者 | C | 非 service_role 呼叫回填 → 42501 或明確拒絕；函數擁有者為 service_role；`user_favorites` 回填不受 `protect_favorite_snapshot` 誤擋 | B 庫 |
| MC-14 | 日邊界時區一致 | C | 日限額計數用 UTC 日；快照時間換算用 Asia/Seoul；UTC／KST 交界（23:00–01:00 UTC）計數正確 | B 庫；跨時區探針 |
| MC-15 | **閘門**：`posts.event_id` 稽核查詢 | B | 套用前查詢確認既有 `event_id` 無重複、無錯填、無非法前綴；有異常者先人工處理、**不得**由 0014 自動改寫 | B 庫；閘門失敗即停 |
| MC-16 | 既有守衛行為對照（主庫 vs 對照庫） | B | G／R／B07／F09-PAUSE-02 探針結果兩庫完全一致；差異只允許設計聲明項（MC-28 清單） | 雙庫平行 |
| MC-17 | FK RESTRICT 不變 | B | 刪除有子列的父列 → RESTRICT 拒絕；0014 未引入 CASCADE（或引入者有另行批准記錄） | B 庫 |
| MC-18 | 授權無廣義恢復 | B | 0014 不含 `ON ALL TABLES`／`ON ALL FUNCTIONS` 廣義 GRANT；G-17 探針：reviews INSERT 仍為收回狀態；新物件授權顯式登記 | B 庫；G-17 重跑 |
| MC-19 | 回填冪等性及大資料量行為 | C | 回填重跑第二次 `filled`／`removed` 皆為 0；單列異常不中斷整批（`errors` 計數正確）；10,000 列規模套用耗時與鎖等待留存記錄，無逾時阻塞 | B 庫＋規模檔（§2.2 第 7 項） |
| MC-20 | 稽核與刪除狀態機不受損 | B | `audit_log` 無刪除／改寫；service_role 豁免列仍可寫入；刪除進行中工作不受 0014 影響；匿名化流程重跑通過 | B 庫 |
| MC-21 | 並行寫入不繞過限額 | B | 雙人同情境並行建對話，僅 1 條成功；並行回填＋並行寫入無死結 | B 庫；並行探針（B07 模式） |
| MC-22 | 前向修復演練（模擬故障） | D | 以隔離庫模擬 0014 缺陷（如誤建索引），前向修復 migration 使問題行為消失、回歸全 PASS、資料無損；**全程無 down migration、無手改 `schema_migrations`** | 隔離庫（演練專用，不得用主庫） |
| MC-23 | **閘門**：D06／D11 範圍檢查 | D | 0014 diff 不含活動註冊表、event_id FK、`context_key` 前綴或派生規則變更、結構化情境欄位、Artist UUID 更名；任一命中即停輪、退回設計 | 靜態檢查（diff 審閱）；閘門失敗即停 |
| MC-24 | R02 殘留風險未擴大 | B | §5.2 standalone 重發繞過仍有界（15 條總上限兜底）；§5.3 豁免靜默失效未擴大（仍 fail-closed）；§5.4 event_id 拆分未新增案例 | B 庫 |
| MC-25 | 部分失敗恢復：語法／約束錯誤中途失敗 | E | 模擬 0014 中段報錯（如約束衝突），恢復後庫狀態可判定為「全無」，重跑 0014 至成功；`schema_migrations` 無半套版本記錄 | 隔離庫（演練專用） |
| MC-26 | 部分失敗恢復：授權語句失敗 | E | 模擬 GRANT／REVOKE 段失敗，恢復流程同 MC-25；G-17 探針確認 F-09 暫停狀態未被半套授權改變 | 隔離庫（演練專用） |
| MC-27 | R-85 與物件計數文件同步更新 | A/B | TEST_PLAN.md R-85 預期、ROLLBACK.md 物件計數、HANDOFF.md 已按主庫實測更新（數字以實測為準，不得照抄） | 文件檢查 |
| MC-28 | 差異聲明清單完整 | A/B | 主庫 vs 對照庫的**全部**行為差異皆已列入設計聲明清單；無未聲明差異 | 雙庫 diff 報告 |

### 執行順序與輪次

1. **第 0 輪（靜態）**：MC-23（D06／D11 閘門）＋附錄 A 實例化核對。失敗即停，不建庫。
2. **第 1 輪（空庫）**：MC-01→MC-06（場景 A）。
3. **第 2 輪（既有庫）**：MC-15（閘門）→MC-07→MC-14、MC-16→MC-21、MC-24（場景 B／C）。
4. **第 3 輪（對照）**：MC-16、MC-28 雙庫比對；MC-02／MC-03／MC-27 計數與文件同步。
5. **第 4 輪（故障演練）**：MC-22、MC-25、MC-26（演練專用隔離庫，與主庫分離）。
6. 每輪結束留存完整日誌（`dbtest/stage-b/sec09/` 下，命名 `mc-run<n>-<輪次>.log`）；任一 MC FAIL 即停輪、記錄、不續跑後續輪次。

---

## §5 回滾方案（前向修復原則）

### §5.1 原則：沒有可執行 down migration

- Supabase migration 歷史不可逆；**0014 不設 down migration**，不得 `DROP` 後重跑舊檔，不得手動改 `schema_migrations`，不得以 `supabase db reset` 處理已套用的遠端庫（reset 會清空資料，僅隔離庫可用）。
- 0014 出錯一律以前向修復處理：立新 migration（0015 候選，檔名 `20261202000015_…`）把庫修到正確狀態。
- 0013 檔頭所列的回滾語句（drop trigger／function／index／column、grant insert 恢復）**僅供隔離庫演練參考**，不得直接對已套用 0013 的庫執行——0013 的物件是凍結基線的一部分，0014 的前向修復不得以「還原 0013」為手段。

### §5.2 前向修復步驟（0014 出錯時，按出錯類型選分支）

| 出錯類型 | 前向修復步驟（0015 候選） | 驗證 |
|---|---|---|
| A. 新欄位 NOT NULL 收緊失敗（既有列有 NULL） | ① 停止寫入新欄位相關功能；② 以 0015 補回填（冪等函數，見 §2.4）；③ 驗證零 NULL 後再收緊；④ 若回填資料本身有誤，先修資料、再收緊 | MC-12 重跑；回歸全 PASS |
| B. 新索引／約束誤拒正常寫入 | ① 0015 `DROP INDEX IF EXISTS <新索引>`（只 Drop 0014 新增者）；② 若為 CHECK 約束，0015 `DROP CONSTRAINT` 後重建正確版本；③ 恢復被誤拒的寫入（以 service_role 補寫，留稽核） | MC-09／MC-16 重跑；被拒寫入補齊 |
| C. 新守衛函數誤拒／誤放 | ① 0015 `CREATE OR REPLACE FUNCTION <同名>` 修正邏輯（同名覆寫，不改觸發器）；② 若邏輯無法同名修復，0015 先 `DROP TRIGGER` 再重建；③ 誤放期間產生的違規列以 service_role 清查、留稽核 | MC-16／MC-21 重跑；違規列清查報告 |
| D. 授權誤放（新物件意外開放） | ① 0015 立即 `REVOKE` 誤放的權限（顯式、逐物件）；② 以 G-17 模式探針確認收回；③ 若為廣義 GRANT 誤恢復 F-09，0015 重新 `REVOKE INSERT ON public.reviews FROM authenticated` | MC-18／G-17 重跑 |
| E. 回填寫錯資料 | ① 0015 以冪等修正回填覆寫錯誤值（須遵守快照「首次為準」等守衛——若守衛擋覆寫，須先以 0015 調整守衛邏輯並經批准，不得繞過）；② 無法修正者標記狀態、人工處理；③ **不得**以 DELETE 清掉整批回填列 | MC-19 重跑；錯誤列清單留存 |
| F. 效能劣化（新索引缺失／回填鎖表） | ① 0015 補建缺失索引（不用 `CONCURRENTLY`，見 R-COMP-16）；② 回填改分批；③ 驗證查詢計畫與鎖等待 | MC-19／MC-21 重跑 |

### §5.3 部分失敗（中途報錯）恢復流程

1. **停**：立即停止後續套用與寫入；記錄報錯的精確語句、SQLSTATE、已套用的語句數（以 `schema_migrations` 與日誌為準）。
2. **判**：判定庫狀態屬於以下哪一種（只能有一種）：
   - （i）**交易內全滾回**（Supabase migration 預設單一交易）：`schema_migrations` 無 0014 記錄，物件計數與對照庫一致 → 終態「全無」，可直接修復 0014 後重跑（MC-25 驗證此分支）。
   - （ii）**交易外半套**（0014 含不可交易語句或手動分段執行）：部分物件已建 → 終態未定，**不得**直接重跑（重跑會撞 `already exists` 或重複授權）。須先以唯讀查詢列出已建物件清單，再以前向修復（§5.2）把庫修到「全無」等效狀態或「全有」正確狀態，二選一，留存決策記錄。
3. **修**：按 §5.2 分支修復；修復 migration 須經獨立審查（第二層）後才套用。
4. **驗**：修復後重跑 MC-07→MC-10＋完整回歸；全 PASS 才算恢復完成。
5. **報**：留存失敗語句、判定結果、修復 migration SHA、重跑日誌；寫入 HANDOFF.md 與 TEST_PLAN.md。

### §5.4 停止條件（出現任一即停輪、升級協調員／PM）

- 前向修復兩次仍未使回歸全 PASS。
- 修復涉及 0001–0013 凍結物件的 DROP／更名（須 PM 批准，不得自行決定）。
- 修復須改 `context_key` 派生、前綴或情境規則（D11 未批准，不得修）。
- 修復須動正式資料（非隔離庫）或遠端庫。
- 發現 0014 缺陷屬於設計錯誤（非實作筆誤），須退回 SEC-09 任務 1–3 重新設計，不得以測試遷就。

---

## §6 NOT RUN 項目（須遠端實證者）

以下項目**本計畫不覆蓋、不驗證**，執行時須標記 NOT RUN，不得寫成已驗證：

| ID | 項目 | 原因／實證條件 |
|---|---|---|
| NR-01 | 真實 Supabase 遠端套用 0014（chasing-dev） | 須使用者批准＋Mac link→備份→dry-run→套用；雲端出口攔截 Postgres，無法代跑；D-7（0013 是否同批）未定亦影響批次 |
| NR-02 | Vault 金鑰／service_role 經 API 的豁免實證 | R02 §5.3 3a：本地直連 PASS，生產 API 路徑未實證；須首次管理員代發前以 service_role key 經 API 實證 |
| NR-03 | A02 Edge Function 端到端（含 `anonymize_user` 經 API 呼叫） | T-S0-02 仍 BLOCKED；須 A02 部署後實證 |
| NR-04 | Resend 階段一真實郵件驗證 | 須使用者完成註冊＋SMTP 設定＋發驗證信；與 0014 無直接關係，但 T-V02-13 維持 BLOCKED |
| NR-05 | 真實抓取流程＋遠端快照狀態更新（0012 第 5 點） | 須真實每小時抓取流程；REMOTE TEST REQUIRED |
| NR-06 | 0013 已有對話列回填（`context_key` 人工回填） | 0013 檔頭前置檢查；須在有真實對話列的庫上以 service_role 執行，隔離庫無真實對話列可驗 |
| NR-07 | B01 金鑰／版本一致回填、T-F18-REMOTE-01、T-F23-FE-01、CORS R-01～R-06 | 皆為既有 REMOTE TEST REQUIRED 項目，0014 不改變其狀態 |
| NR-08 | 中國內地無代理連線測試 | 須使用者協助；與 migration 相容性無關 |

---

## 附錄 A：0014 實例化核對表（執行前必填）

| 檢查項 | 0014 實際情況（執行者填） | 影響的風險點／測試 |
|---|---|---|
| 0014 檔名／時間戳 | `20261202000014_…` ☐是 ☐否 | — |
| 0001–0013 blob SHA 重核 | 12/12＋0013 一致 ☐是 ☐否 | 全輪前提 |
| 新增表（名稱） | | R-COMP-14、MC-02 |
| 新增欄位（表／欄位／NULL／DEFAULT） | | R-COMP-01、MC-11／MC-12 |
| 修改既有欄位（表／欄位／前後定義） | | R-COMP-02／03 |
| 新增函數（名稱／SECURITY DEFINER？／owner） | | MC-02／MC-03／MC-27 |
| 同名覆寫函數（名稱／行為差異） | | §3.3、MC-16 |
| 新增觸發器（名稱／表／時機／字母序位置） | | R-COMP-05、MC-10 |
| 新增索引（名稱／欄位／WHERE 條件／唯一？） | | R-COMP-04、MC-09 |
| 新增／修改政策（表／角色／條件） | | MC-02 |
| 新增／修改授權（GRANT／REVOKE 逐條） | | R-COMP-10／14、MC-18 |
| 新增 CHECK／FK（FK 的 ON DELETE 動作） | | R-COMP-07、MC-17 |
| 回填函數（名稱／冪等？／owner／授權） | | §2.4、MC-13／MC-19 |
| 回填是否在檔內自動執行 | ☐是 ☐否（否者須附檔外步驟＋檢查清單） | R-COMP-15、MC-12 |
| 觸及 D06／D11 範圍？ | ☐是（停輪，等批准） ☐否 | MC-23 |
| 預期物件計數變化（函數／觸發器／索引／政策／SECURITY DEFINER） | 函數＋__ 觸發器＋__ 索引＋__ 政策＋__ DEFINER＋__ | §3.2、MC-27 |
| 不適用的風險點（逐項劃除＋理由） | | §1.3 |
| 不適用的 MC 項（逐項劃除＋理由） | | §4 |

---

## 附錄 B：證據與文件更新要求

- 日誌存放：`dbtest/stage-b/sec09/`（`mc-run<n>-<輪次>.log`、物件計數 diff、雙庫 diff 報告、回填結果 JSON）。
- 通過標準：MC-01～MC-28（扣除附錄 A 核准劃除項）全 PASS，且完整回歸 333／333（三輪＋反序）維持。
- 文件更新（本輪不由設計工人執行，列為執行者待辦）：TEST_PLAN.md（R-85 預期、MC 項結果）、ROLLBACK.md（物件計數、§5.2 前向修復分支）、HANDOFF.md（0014 狀態）、DECISIONS.md（若 0014 涉及新決策，須先批准）。
- 本文件本身為設計稿：執行結果不得回寫為「已驗證」，須另立執行報告。

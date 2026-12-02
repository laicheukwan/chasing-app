# B05 成果文件 — 收藏活動快照（F-17）

> 任務：V02-SEC-06 階段 B 之 B05（第一層開發）。分支 `v0.2-accounts-sync`，
> 遠端 HEAD 已核對：`06f76b390db4a0b0006414948bf7c64fc7e201d0`（`git ls-remote`，
> 與任務起點一致）；main `c8bc2b1`，未碰 main、未合併、未 force push。
> 完成日期：2026-12-02。測試環境：本機 PostgreSQL 17.12，
> 隔離庫 `chasing_test_b05`（port 5433，socket /tmp，與共用 `chasing_test` 分離）。

## 1. 改了哪些檔案

| 檔案 | 說明 | git hash-object SHA |
| --- | --- | --- |
| `supabase/migrations/20261202000012_favorite_snapshots.sql`（新增） | 快照欄位＋守衛＋回填函數（見 §2） | `fa7d6a6455645e1c2f0b25c3884f5758c7dffd6d` |
| `dbtest/15-b05-tests.sql`（新增） | B05-01～B05-14 新測試（見 §5） | `f6c72be7864481c072a39acb4ecbffb53e19cdd2` |

- Migration 編號 0012（已分配給 B05）。STAGE-B-PREP §2.5 建議的 0009 已改分配給 B01，本輪未用。
- 不需要第二個 migration（0013 未用）：欄位、CHECK 約束、索引、守衛觸發器、回填函數皆在 0012 內一次完成，無需拆分。
- 未改任何其他任務的檔案、未改共享文件（DECISIONS.md／TEST_PLAN.md／TODO_LIST.md／CHANGELOG.md／HANDOFF.md／ROLLBACK.md／ARCHITECTURE.md／PRODUCT.md／REMOTE_APPLY.md／STAGE-B-PREP.md）。需更新的文字見 §8「待合併文件文字」。
- 注意（工作區競態，非本輪改動）：本輪執行期間，平行工作線在同一工作區新增了 `supabase/migrations/20261202000009_audit_pseudonym.sql`（B01，S0-L3）、`20261202000010_account_deletion_jobs.sql`、`20261202000011_log_retention.sql`，並更新了 `dbtest/06-s0-tests.sql`（改為 0009 三參數版）。本輪未碰上述檔案；其對基線的影響見 §6。

## 2. 欄位與守衛設計

### 2.1 快照欄位（`user_favorites` 新增 11 欄）

| 欄位 | 類型 | 約束 | 說明 |
| --- | --- | --- | --- |
| `snapshot_title` | text | 可空 | 活動名稱（收藏時的 title） |
| `snapshot_star` | text | 可空 | 藝人（收藏時的 star） |
| `snapshot_starts_at` | timestamptz | 可空 | 活動時間；time 為「未公布」或自由文字時存 NULL，不得編造時間 |
| `snapshot_date_text` | text | 可空 | 日期／時間原文（date＋time 原字串，保留「未公布」等原文） |
| `snapshot_location` | text | 可空 | 場館（location） |
| `snapshot_city` | text | 可空 | 城市（city） |
| `snapshot_address` | text | 可空 | 地址（address） |
| `snapshot_source_url` | text | 可空 | 來源連結（ticket_url） |
| `snapshot_tags` | text[] | 可空 | 活動標籤（tags） |
| `snapshot_taken_at` | timestamptz | **NOT NULL，default now()** | 快照建立時間（收藏當下） |
| `snapshot_status` | text | **NOT NULL，default 'active'**＋CHECK 約束 | `active`／`cancelled`／`changed`／`removed` |

- CHECK 約束 `chk_user_favorites_snapshot_status`：狀態只能是上述四種之一。
- 索引：`idx_user_favorites_snapshot_status`（snapshot_status，供狀態查詢／清理用）。
- 不存的欄位（已落實，無對應欄位）：desc 全文、guide／route 全文、任何其他使用者的個人資料、聯絡方式。回填函數只從事件 JSON 取上述 11 欄對應的來源欄位（title／star／date／time／location／city／address／ticket_url／tags），其餘一律不複製（測試 B05-09 以標記字串驗證）。

### 2.2 快照不可變守衛（D014 風格，明確拒絕）

函數 `public.protect_favorite_snapshot()`＋觸發器 `trg_user_favorites_protect_snapshot`（BEFORE UPDATE）：

- **(a) 非 service_role**：改動任一 `snapshot_*` 欄位（含 `snapshot_status`）即 `RAISE EXCEPTION '不允許修改此欄位'`。使用者經 Data API 自行改寫快照或狀態一律擋下。
- **(b) service_role**：只可改 `snapshot_status`；其餘快照內容欄位只有在該列尚未建立快照（`old.snapshot_title IS NULL`，回填路徑）時可寫入；快照已建立後，連 service_role 亦不得改寫歷史快照（首次收藏的快照為準，最早者勝出）。
- 合法操作不受影響：收藏新增／刪除、非快照欄位的 UPDATE 不受本守衛限制（測試 B05-14）。

### 2.3 INSERT 正規化

函數 `public.force_favorite_snapshot_defaults()`＋觸發器 `trg_user_favorites_force_snapshot_defaults`（BEFORE INSERT，沿用 0001 F-25 `force_created_at_now` 的做法）：

- 非 service_role 新增收藏時，`snapshot_taken_at` 強制為 `now()`、`snapshot_status` 強制為 `'active'`（不採信客戶端自帶時間與狀態；新收藏的快照一律有效起算，狀態只由同步流程更新）。
- 快照內容欄位照客戶端所傳寫入：內容取自公開的 `events.json`，且只影響寫入者自己的列，偽造只影響寫入者自己的顯示。
- service_role 豁免（回填／管理匯入保留控制權）。

### 2.4 RLS（無新增政策）

快照欄位隨收藏列受既有政策「favorites 只能讀寫自己的列」（`auth.uid() = user_id`）保護，預設僅擁有者可讀；**未新增任何允許他人讀取快照的政策**（測試 B05-06：他人讀 0 列、匿名讀 0 列、擁有者可讀）。

### 2.5 回填函數 `public.backfill_favorite_snapshots(p_events jsonb)`

- 用途：0012 套用後，由同步流程（A03）以當時 `events.json` 的 events 陣列呼叫一次，為 0012 前已存在的收藏列補快照。**migration 本身讀不到 `events.json`，故回填不在 migration 內自動執行**；套用後未回填前，既有列的 `snapshot_title` 為 NULL，前端須把 `snapshot_title` 為 NULL 的列視為「快照尚未建立」，不得當作已移除（見 §8 前端顯示規則）。
- 只處理 `snapshot_title IS NULL` 的列；已有快照的列不動（快照不可變）。
- 找得到活動：填入快照欄位；`snapshot_taken_at` 取該列 `created_at`（收藏當下）；狀態為 `active`。
- 找不到活動：`snapshot_status = 'removed'`，其餘快照欄位留 NULL；`snapshot_taken_at` 同取 `created_at`。
- `snapshot_starts_at` 換算：date 為 `YYYY-MM-DD` 且 time 為純 `HH:MM`（或 `HH:MM:SS`）時，以 Asia/Seoul 活動當地時間存入 timestamptz；time 為「未公布」或自由文字（如「紅毯 15:00 · 頒獎禮 17:00」）時一律存 NULL；原文永遠保留在 `snapshot_date_text`。
- 單列解析失敗（如 tags 格式異常）只跳過該列、計入 errors，不讓整批回填回滾；該列保持 `snapshot_title` 為 NULL，下次重跑可再試。
- 回傳：`{filled, removed, errors, error_event_ids}`。重跑是冪等的：已填入者不再處理（filled=0）；仍無活動對應的 removed 列會再次被計為 removed（狀態不變；若該活動日後重新上架，重跑回填可再填入）。
- 權限（兩層，沿用 0008 `anonymize_user`）：
  - (a) 執行權：`REVOKE EXECUTE FROM public, anon, authenticated`，只 `GRANT` 給 service_role（一般使用者在權限層即被拒 42501）。
  - (b) 函數內守衛：以呼叫者的 JWT role（`auth.jwt() ->> 'role'`）判斷是否為 service_role。
  - 函數為 SECURITY DEFINER，擁有者須為 service_role（`ALTER FUNCTION ... OWNER TO service_role`；本地測試環境 migrations 本就以 service_role 執行，此句為無操作；遠端以 postgres 套用時才生效——否則守衛觸發器以 `current_user` 判斷時會擋下回填寫入，理由同 0008 註解）。
  - `p_events` 非陣列時明確拒絕（`回填參數須為活動陣列`）。
- 回滾：另立新 migration，以 `ALTER TABLE user_favorites DROP COLUMN` 各快照欄位＋`DROP FUNCTION backfill_favorite_snapshots(jsonb)` 還原，不可直接修改已套用的 0012；回滾不恢復被 DROP 的快照資料（回滾前須先備份）；回滾後 T-V02-06 回到未通過狀態。

## 3. 時區與狀態更新觸發點定案

### 3.1 snapshot_starts_at 時區換算規則（定案）

- date＋time 皆有、且 time 為純 `HH:MM`（或 `HH:MM:SS`）時，以 **Asia/Seoul 活動當地時間**存入 timestamptz，顯示時再轉 CST。
- time 為「未公布」或自由文字時一律 NULL，不得編造時間；`snapshot_date_text` 永遠保留原文，顯示時以原文為準。
- 已知限制（記錄，非阻斷）：韓／日活動皆為 UTC+9，Asia/Seoul 換算數值一致；UTC+9 以外場館（如高雄，UTC+8）的純時間換算會差 1 小時。顯示時以 `snapshot_date_text` 原文為準，日後同步流程可按場館時區精修；本輪照已批准的 Asia/Seoul 規則實作，不自行改規則。

### 3.2 狀態更新觸發點（定案）

- **每小時抓取流程**比對 `events.json` 時更新 `snapshot_status`（活動消失→`removed`；官方公告取消→`cancelled`；時間／場館變更→`changed`），以 service_role 執行，不得由使用者經 Data API 自行改寫。
- 觸發點歸屬：**抓取流程直寫**（每小時抓取工作流程在比對出差異時，以 service_role 直接 UPDATE `snapshot_status`）；不另立獨立 Edge Function——抓取流程已有 service_role 執行環境，獨立 Edge Function 屬多餘的中間層。抓取流程的狀態更新寫入本身屬 **A03 同步流程實作範圍**，本輪 0012 只提供欄位與守衛；實際寫入程式碼及遠端驗證見 REMOTE TEST REQUIRED（§7）。
- 多設備同步衝突規則：快照隨收藏列同步，衝突沿用後寫入者勝出，但快照欄位以首次收藏時的快照為準、不以後寫入覆蓋歷史快照（`snapshot_taken_at` 最早者勝出）。資料庫層由本檔守衛保證（§2.2(b)：已有快照者拒絕改寫，連 service_role 亦然）；**A03 同步流程寫入時亦須遵守**，不得以後到的快照覆蓋已存在的快照（見 §8 待合併文字，不得默默假設）。

## 4. 歷史快照與最新狀態區分（顯示規則，見 §8 前端文字）

- `cancelled` → 顯示「已取消」，灰化，不提供「前往」導引。
- `changed` → 顯示最新時間＋「原定時間」（快照的 `snapshot_date_text`）對照。
- `removed` → 顯示「此活動已從行程列表移除，以下為你收藏時的紀錄」，只顯示快照，不顯示為可前往的有效行程。
- 活動仍在 `events.json` 時，列表預設顯示最新 title／時間／場館（以 `events.json` 為準，快照僅作備援）。
- 已取消／改期的活動不得把舊快照顯示為當前有效資訊。前端實作屬後續（A03），規則已寫進 §8 待合併文字，不得遺漏。

## 5. 測試結果

測試環境：本機 PostgreSQL 17.12，隔離庫 `chasing_test_b05`。建置流程照 `rebuild-pg17.sh`，但分兩階段套用 migration（先 0001–0008 → 插入 0012 前已存在的收藏列 → 再套用 0012，驗證 ADD COLUMN NOT NULL DEFAULT 在非空表上正確套用），其餘照原流程。寫死 `chasing_test` 的檔案以 sed 副本執行（`/tmp/b05-dbtest/`，只改庫名；diff 已核對無其他差異）。建置腳本見 `/tmp/b05-build.sh`，完整日誌見 `/tmp/b05-build3.log`（exit=0）。

### 5.1 0012 在非空表上的套用驗證

- 0012 套用前已存在的 2 列收藏：套用後 `snapshot_taken_at` 非空 2／2、`snapshot_status` 為 `active` 2／2、`snapshot_title` 為 NULL（待回填）2／2。符合預期。

### 5.2 新測試：B05-01～B05-14＋B05-S0，15／15 PASS，0 FAIL

| 編號 | 內容 | 結果 |
| --- | --- | --- |
| B05-01 | 收藏寫入快照欄位正確（KST 17:00＝UTC 08:00，全部 11 欄核對） | PASS |
| B05-02 | time「未公布」時 `snapshot_starts_at` 為 NULL，`snapshot_date_text` 保留原文 | PASS |
| B05-03 | 使用者 UPDATE `snapshot_title` 被明確拒絕，值不變，錯誤訊息無結構資訊 | PASS |
| B05-04 | 使用者 UPDATE `snapshot_status` 被明確拒絕，狀態維持 `active` | PASS |
| B05-05 | service_role 可更新 `snapshot_status` 為 `cancelled`（同步流程路徑） | PASS |
| B05-06 | 他人讀他人快照 0 列、匿名 0 列；擁有者可讀自己的快照 | PASS |
| B05-07 | 回填規則：filled=4／removed=2／errors=0；找得到者填入（含 KST 換算、未公布／自由文字時間為 NULL），找不到者 `removed` 且其餘快照欄位留 NULL，快照時間取收藏建立時間 | PASS |
| B05-08 | 重跑回填不覆蓋已有快照（filled=0，標題維持首次快照，未被竄改標題覆蓋）；removed 列重計 2 筆、狀態不變 | PASS |
| B05-09 | 快照資料隔離：無 desc／guide／route／聯絡方式欄位；回填列不含 desc／guide／route 標記字串；來源只存 ticket_url（不含 vote_url） | PASS |
| B05-10 | INSERT 正規化：自帶 2020 快照時間被覆寫為 now()、自帶 `removed` 被強制為 `active`，快照內容照寫入值 | PASS |
| B05-11 | service_role 改已有快照被明確拒絕（值不變）；未建立快照者可由 service_role 寫入（回填路徑） | PASS |
| B05-12 | 回填函數權限三層：authenticated 在權限層被拒（42501）；臨時授權後 JWT 守衛拒絕（訊息正確）；anon 在權限層被拒（42501） | PASS |
| B05-13 | 非法 `snapshot_status`（deleted）被 CHECK 約束拒絕，狀態維持 `active` | PASS |
| B05-14 | 合法操作不受影響：可新增收藏（無快照亦可，預設 active）、他人不可刪、擁有者可刪除自己的收藏 | PASS |
| B05-S0 | 針對性驗證：`anonymize_user` 硬刪帶快照的收藏列成功（狀態 `ready_for_auth_deletion`，收藏殘留 0 列，profiles 已刪） | PASS |

- 註：第一輪執行時 B05-12／B05-14 各有 1 項 FAIL，皆為**測試寫法問題**（非 migration 問題），已修正並重跑通過：B05-12 原先假設 tester 有函數執行權，實際上 `REVOKE FROM public` 連 tester 一併收回，改為沿用 06 的 S0-05 做法（臨時授權測 JWT 層）；B05-14 原先以 B 身份驗證計數，RLS 使 A 的列不可見，改為切回 A 身份再計數。修正後完整重建重跑，15／15 PASS。

### 5.3 回歸套件（受影響的基線）

| 套件 | 階段 A 基線 | 本輪實測 | 說明 |
| --- | --- | --- | --- |
| RLS 03＋03c（R-01～R-55） | 54／54 | **54 PASS／0 FAIL** | 無回歸 |
| 授權 05（G-01～G-09） | 9／9 | **9 PASS／0 FAIL** | 無回歸 |
| S2 07（R-56～R-70） | 15／15 | **15 PASS／0 FAIL** | 無回歸 |
| 第 6 輪 08（R-71～R-85） | 15／15 | **14 PASS／1 FAIL（R-85）** | 見下方，預期的枚舉差異，非缺陷 |
| 第 6 輪 08（G-10～G-14） | 5／5 | **5 PASS／0 FAIL** | 無回歸 |
| 第 6 輪第二輪 09（R-86～R-90） | 5／5 | **5 PASS／0 FAIL** | 無回歸 |
| 第 6 輪第二輪 09（G-15～G-16） | 2／2 | **2 PASS／0 FAIL** | 無回歸 |
| 第 6 輪第三輪 10（R-91～R-102） | 12／12 | **12 PASS／0 FAIL** | 無回歸 |
| 並行上限 04（C3） | 通過 | **通過**（會話1 exit=0、會話2 exit=1「每人每會話最多 10 條訊息」，測試後 10 條） | 無回歸 |
| S0 06（S0-00～S0-08） | 9／9 | **NOT RUN** | 見 §6 阻斷項；以針對性驗證 B05-S0（PASS）代替，證明 0012 不破壞 `anonymize_user` 硬刪收藏路徑 |

- `test_results` 全表：132 列，131 PASS／1 FAIL（僅 R-85）。
- **R-85 FAIL（預期，非缺陷）**：08 的 R-85 斷言 public schema 的 SECURITY DEFINER 函數「恰好是核准的 4 個」（`anonymize_user,guard_message_limit,handle_new_user,mask_contact_on_write`）。0012 新增的 `backfill_favorite_snapshots` 是第 5 個 SECURITY DEFINER 函數（與 `anonymize_user` 同一模式：SECURITY DEFINER＋只授權 service_role＋擁有者 service_role，否則守衛觸發器以 `current_user` 判斷時會擋下回填寫入）。本輪實測清單為 `anonymize_user,backfill_favorite_snapshots,guard_message_limit,handle_new_user,mask_contact_on_write`。此為基線斷言須隨合法新增函數更新（由協調員更新 08 測試檔及物件計數：函數由 11 個增為 12 個），不是 B05 的缺陷。守衛觸發器函數（`protect_favorite_snapshot`、`force_favorite_snapshot_defaults`）皆非 SECURITY DEFINER，R-85 的第三項檢查仍通過。

## 6. 剩餘風險／阻斷項

1. **06 S0 套件 NOT RUN（阻斷，跨工作線範圍問題，非 B05 造成）**：工作區現況的 `dbtest/06-s0-tests.sql` 已由平行工作線（B01，S0-L3）更新為 0009 三參數版 `anonymize_user(uuid, text, int)`（含 HMAC 金鑰），而 B05 指派的 migration 範圍是 0001–0008＋0012（0008 的 `anonymize_user` 為一參數版）。以 B05 範圍執行 06 會在 `grant execute on function public.anonymize_user(uuid, text, int)` 處以「function does not exist」中斷（本輪第一輪建置實測 exit=3 即停在此處）。本輪未自行修 06（屬其他任務範圍），改以針對性驗證 B05-S0（PASS）證明 0012 不破壞 S0 刪除路徑。待協調員決定：S0 完整回歸應在 B01 的 0009 套用後以三參數版 06 重跑；或保留一參數版 06 供 0001–0008 範圍使用。
2. **R-85 基線斷言待協調員更新**（見 §5.3）：08 的 SECURITY DEFINER 函數枚舉須加入 `backfill_favorite_snapshots`（函數總數 11→12）。
3. **回填須在遠端套用後手動觸發一次**：0012 套用後，既有收藏列的快照為 NULL，須由同步流程（A03）以當時 `events.json` 呼叫一次 `backfill_favorite_snapshots(events 陣列)`（service_role）。未回填前前端須把 `snapshot_title` 為 NULL 的列視為「快照尚未建立」（見 §8）。若部署時漏掉此步，舊收藏在活動下架前仍可顯示（以 `events.json` 為準），但活動下架後無快照可顯示，T-V02-06 仍不通過。
4. **UTC+9 以外場館的純時間換算可能差 1 小時**（見 §3.1）：顯示以 `snapshot_date_text` 原文為準可緩解；日後同步流程可按場館時區精修。
5. **平行工作線競態**：本輪執行期間，B01（0009）、另一工作線（0010）、S0-L6 工作線（0011）在同一工作區新增 migration 檔；本輪未碰上述檔案，但遠端最終 migration 清單須由協調員在階段 B 完成後統一整理（部署順序已定為先完成階段 B 資料庫工作再整理最終清單），0012 與 0009–0011 之間無依賴（0012 只依賴 0002 的 `user_favorites` 表），合併順序不影響 0012。

## 7. REMOTE TEST REQUIRED（須真實 Supabase 才能驗證，本輪 NOT RUN，絕不冒充 PASS）

- **T-V02-06 完整驗收**：收藏一條活動後，該活動從 `events.json` 移除，收藏歷史仍可查看快照。前置：遠端 0001–0008＋0012 已套用、回填已執行、A03 已實作、T-V02-01 通過。對應草稿 `dbtest/stage-b/05-f17-favorite-snapshot.sql` 的 F-B01～F-B05（其中 F-B01／F-B02／F-B04／F-B05 的資料庫層部分已由本輪 B05-01／B05-03／B05-04／B05-06／B05-07 覆蓋；F-B02／F-B03 的**前端顯示**部分——「已取消」灰化、「時間已變更」原定時間對照、「已移除」只顯示快照——須待 A03 前端實作後以真實帳號驗證）。
- **抓取流程更新 `snapshot_status` 端到端**：每小時抓取流程比對 `events.json` 時，以 service_role 更新 `snapshot_status`（消失→`removed`、官方公告取消→`cancelled`、時間／場館變更→`changed`）。本機無法驗證真實抓取流程；須遠端套用＋抓取流程實作（A03）後驗證。
- **A03 多設備同步端到端**：快照隨收藏列同步；衝突時快照欄位以首次收藏者為準、不以後寫入覆蓋（`snapshot_taken_at` 最早者勝出）。資料庫層守衛已驗證（B05-08／B05-11）；同步流程的寫入行為須真實多設備驗證。
- **真實 JWT／Data API 行為**：本機以 session 變數模擬 `auth.uid()`／`auth.jwt()`；GoTrue 簽發、真實 JWT 下的 RLS／守衛／函數權限行為須遠端驗證（草稿 05 的 curl 範本即為此用途）。
- **遠端 migration 套用本身**：0012 在遠端 Supabase（PostgreSQL 17.12）上的套用、回填呼叫及 `supabase/REMOTE_APPLY.md` 的 dry-run 流程，仍待使用者在 Mac 上執行 link→備份→dry-run 後批准（正式套用須另行批准；本輪未執行任何遠端寫入）。

## 8. 待合併文件文字（本輪未直接改共享文件，以下文字供協調員合併）

### 8.1 前端顯示規則（供 PRODUCT.md／ARCHITECTURE.md／A03 前端實作）

> **收藏列表快照顯示規則（F-17）**：
>
> - 活動仍在 `events.json` 時，收藏列表預設顯示**最新活動狀態**：最新 title／時間／場館以 `events.json` 為準，快照僅作備援。
> - `snapshot_status = 'cancelled'` → 顯示「已取消」，灰化，不提供「前往」導引；不得將舊快照顯示為可前往的有效行程。
> - `snapshot_status = 'changed'` → 顯示最新時間＋「原定時間」對照（原定時間取快照的 `snapshot_date_text`，不得覆蓋）。
> - `snapshot_status = 'removed'` → 顯示「此活動已從行程列表移除，以下為你收藏時的紀錄」，只顯示快照，不顯示為可前往的有效行程。
> - `snapshot_title` 為 NULL 的收藏列視為「快照尚未建立」（0012 套用後、回填執行前的過渡狀態），不得當作已移除；顯示時以 `events.json` 的最新資料為準。
> - 時間顯示：有 `snapshot_starts_at` 時以該時間轉 CST 顯示；無 `snapshot_starts_at`（time「未公布」或自由文字）時一律顯示 `snapshot_date_text` 原文，不得編造時間。
> - 快照內容一經建立即為歷史資訊，前端不得提供編輯快照的介面；狀態變更只由同步流程更新。

### 8.2 DECISIONS.md — F-17 實作狀態（取代「實作狀態：階段 B（快照欄位／migration），未實作。」）

> 實作狀態：階段 B 已實作並通過本機驗證（2026-12-02，B05）：migration `20261202000012_favorite_snapshots.sql` 新增 11 個 `snapshot_*` 欄位（僅 `snapshot_taken_at`、`snapshot_status` 為 NOT NULL）、CHECK 約束（四種狀態）、`snapshot_status` 索引、快照不可變守衛（D014 風格明確拒絕：使用者不得改寫任何快照欄位；service_role 只可改 `snapshot_status`，已有快照的內容欄位連 service_role 亦不得改寫）、INSERT 正規化（非 service_role 的 `snapshot_taken_at` 強制 now()、`snapshot_status` 強制 `active`）、回填函數 `backfill_favorite_snapshots(jsonb)`（只授權 service_role；0012 套用後由同步流程以當時 `events.json` 呼叫一次）。本機測試 15／15 PASS（`dbtest/15-b05-tests.sql`，B05-01～B05-14＋B05-S0）；回歸：RLS 54／54、授權 9／9、S2 15／15、第 6 輪第二輪 5／5＋2／2、第三輪 12／12、並行通過；R-85 1 項 FAIL 為預期（SECURITY DEFINER 函數枚舉須加入新函數，待協調員更新斷言）；S0 06 套件 NOT RUN（測試檔已改為 B01 的 0009 三參數版，超出 B05 範圍，見成果文件 §6）。遠端套用＋T-V02-06 完整驗收待遠端套用及 A03 實作後執行。

### 8.3 TEST_PLAN.md — 新增測試編號（B05）

> | B05-01～B05-14 | F-17 快照欄位／守衛／回填／隔離 | 本機（`dbtest/15-b05-tests.sql`） | 15／15 PASS（2026-12-02，PG 17.12，隔離庫 `chasing_test_b05`） |
> | B05-S0 | 0012 不破壞 `anonymize_user` 硬刪收藏路徑 | 本機（建置腳本針對性驗證） | PASS |
> | R-85 | SECURITY DEFINER 函數枚舉（08） | 本機回歸 | FAIL（預期）：枚舉須加入 `backfill_favorite_snapshots`（函數總數 11→12），由協調員更新 08 測試檔 |
> | S0 06（S0-00～S0-08） | 帳號刪除回歸 | 本機 | NOT RUN：測試檔已改為 B01 的 0009 三參數版，超出 B05 範圍；S0 完整回歸待 B01 的 0009 套用後重跑 |
>
> 對照草稿 `dbtest/stage-b/05-f17-favorite-snapshot.sql`：F-B01→B05-01／B05-06／B05-07（資料庫層），F-B02→B05-07／B05-08（資料庫層；前端顯示待 A03），F-B03→B05-05／B05-07（資料庫層；前端顯示待 A03），F-B04→B05-03／B05-04／B05-06，F-B05→B05-07。草稿檔本身為 DRAFT，本輪未改；遠端驗收時以草稿的 curl 範本執行。

### 8.4 T-V02-06 前置條件更新（STAGE-B-PREP.md §4.1／TEST_PLAN.md）

> | T-V02-06 | A03 | T-V02-01 通過 | 收藏一條活動後，該活動從 events.json 移除 | 收藏歷史仍可查看快照（已結束／已移除） | 待跑 | BLOCKED | 前置更新（2026-12-02，B05）：F-17 快照欄位已上線——migration **0012**（非原建議的 0009；0009 已改分配給 B01），本機測試 15／15 PASS；遠端套用後須由同步流程以當時 `events.json` 呼叫一次 `backfill_favorite_snapshots` 回填既有收藏；前端顯示規則見 §8.1，須 A03 實作後驗證 |

### 8.5 其他待合併事項

- **ROLLBACK.md**：0012 的反向操作為另立新 migration，以 `ALTER TABLE user_favorites DROP COLUMN` 各快照欄位＋`DROP FUNCTION backfill_favorite_snapshots(jsonb)` 還原；回滾不恢復被 DROP 的快照資料（回滾前須先備份）；回滾後 T-V02-06 回到未通過狀態。§6 物件計數更新：函數 11→12（新增 `backfill_favorite_snapshots`）、觸發器 17→19（新增 `trg_user_favorites_protect_snapshot`、`trg_user_favorites_force_snapshot_defaults`）、索引 18→19（新增 `idx_user_favorites_snapshot_status`）。（註：上述計數以 0001–0008＋0012 為準；0009–0011 為平行工作線新增，須由協調員在最終清單統一重計。）
- **REMOTE_APPLY.md**：遠端套用清單加入 0012（在 0008 之後）；套用後執行回填的步驟：以 service_role 呼叫 `select public.backfill_favorite_snapshots('<events.json 的 events 陣列>'::jsonb);`（須帶 service_role JWT，不可經匿名／一般使用者呼叫），確認回傳 `errors` 為 0，再核對 `snapshot_status = 'removed'` 的列數是否合理（即套用前已收藏、但 `events.json` 已無該活動的列數）。
- **A03 同步流程**：寫入收藏快照時遵守「快照欄位以首次收藏時的快照為準、不以後寫入覆蓋歷史快照（`snapshot_taken_at` 最早者勝出）」；每小時抓取流程比對 `events.json` 時以 service_role 更新 `snapshot_status`（見 §3.2）；新收藏寫入快照時，`snapshot_starts_at` 的換算照 §3.1（Asia/Seoul；time「未公布」或自由文字時存 NULL，顯示用 `snapshot_date_text` 原文）。

## 9. 本輪未處理（屬其他任務範圍，僅記錄）

- B01 的 0009（S0-L3 HMAC 假名化）及 06 測試檔的三參數化：未碰，見 §6 第 1 項。
- 0010（account_deletion_jobs）、0011（log_retention）：平行工作線檔案，未碰、未驗證。
- 抓取流程的 `snapshot_status` 更新寫入、A03 前端收藏快照寫入與顯示：屬 A03 範圍，本輪只定規則（§3.2／§8.1），未實作。
- R-85 斷言更新、TEST_PLAN／DECISIONS 等共享文件合併：屬協調員，文字已備妥於 §8。

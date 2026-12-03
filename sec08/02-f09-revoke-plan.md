# SEC08-02 前置調查 — F-09 權限稽核與 REVOKE 方案設計

> 任務：V02-SEC-08 第一階段，F-09 權限稽核員（SEC08-02 前置調查）
> 性質：**唯讀稽核與方案設計**。本文件不實作、不改 migration、不改測試、不推送、不連遠端。
> 基準：分支 `v0.2-accounts-sync`，HEAD `00515f782d4360e6e3db6f66be66718ef4311fc3`（任務給定；本機工作目錄 `~/workspace/dev/chasing/v0.2` 非 git 倉庫，`git rev-parse` 失敗，HEAD 未能本地驗證——以下引用的行號以任務給定 HEAD 時的檔案為準，實作前須由執行方以 `git ls-remote` 重新核對）。
> 凍結範圍：migration 0001–0012 不動；正式遠端套用未批准。
> 決策依據：F-09 已批准（V02-SEC-07，2026-12-03）：V0.4 前暫停 authenticated 的 reviews INSERT，方案 A——新 migration 0013 `REVOKE INSERT`，不改 0004 政策。
> 先行文件：`branch/AGENTS.md`（已讀）、`push-src/V02-SEC-07-IMPACT.md` §5／§10（已讀）、`sec07/p03.md`（F-09 專題分析，已讀；本文件為**獨立再核查**，結論與 P03 一致之處已逐項以原始檔案覆核，差異與新增發現見 §9「與 P03 的差異／新增發現」）。
> 核查方法：全文讀 0004、0007、0005；grep 全庫 `reviews`（migrations 0001–0012、Edge Function、前端 `branch/index.html`、dbtest）；以函數頭逐一解析全部 SECURITY DEFINER 函數；逐項覆核 03／05／06／08／09／10／16 號測試檔的 reviews 相關段落與執行角色；核對三份重建腳本（`rebuild.sh`、`rebuild-pg17.sh`、`rebuild-b07.sh`、`stage-b/finalqa/finalqa-rebuild.sh`）的套用順序與 `\connect` 改寫規則。
> 日期：2026-12-03。

---

## §0 結論先行

1. **REVOKE 能完整封住。** 生產環境一般使用者寫入 reviews 的唯一路徑是經 PostgREST／Data API 以 `authenticated` 角色直接 INSERT（0007:24 授權＋0004:95–112 RLS 政策）。`REVOKE INSERT ON public.reviews FROM authenticated` 使該路徑在權限層報 42501，RLS 評估根本不到達。其餘路徑或本已拒絕（anon、UPDATE／DELETE 無政策），或刻意保留（service_role、管理／匿名化流程），或根本不存在（無 RPC、無視圖、無任何 SECURITY DEFINER 函數 INSERT reviews、無觸發器代寫、無前端 Supabase 寫入）。
2. **最大陷阱仍在（P03 已指出，本調查獨立覆核確認）：本地 `tester` 角色有獨立 CRUD 授權，不是 `authenticated` 的成員。** 生產 0013 的 REVOKE 對 tester 完全無效；只做 0013 不動測試，本地 307/307 是假綠燈。必須同時做測試側鏡像（00b）＋真實 `authenticated` 角色探針（G-17）。
3. **新增發現（P03 未提及）：`dbtest/rebuild-b07.sh` 的 migration 套用迴圈寫死 `000001–000012`。** 即使 0013 已建檔，該腳本建 B07 庫與對照庫時都會靜默跳過 0013——B07 回歸將在「無 REVOKE」的庫上跑，G-17 在該庫會 FAIL，而 finalqa（glob 套用）卻會 PASS，兩套回歸結果互相矛盾。執行方必須先處理此腳本（見 §8.4），且對照庫應維持 0001–0012（不套 0013），否則對照失去意義。
4. **0013 編號已有既定用途（SEC-07 §10.4）：同一檔同時裝 F-14-PAIR 守衛＋F-09 REVOKE**（建議檔名 `20261202000013_pair_limit_reviews_pause.sql`）。本文件的 REVOKE 草稿以此為前提；若協調員改為拆檔，編號與物件計數須重算（見 §4.3）。
5. **受影響測試 17 項**（與 SEC-07 §5.5 一致，逐項覆核見 §7）：4 項轉暫停期否定測試、2 段拆分改寫、4 項保留否定方向（拒絕層改權限層）、3 項改寫分流至 service_role 對照、4 項＋S0 全組完全保留。**禁止刪除或弱化任何原有安全斷言**；每一項改動都須註明覆蓋移交到哪裡（V0.4 驗收或 service_role 對照）。

---

## §1 完整寫入路徑清單（每條路徑＋是否被 REVOKE 封住＋證據）

### §1.1 生產寫入路徑（migrations 0001–0012）

| # | 寫入路徑 | 出處／證據 | 是否被 REVOKE 封住 | 判定 |
|---|---|---|---|---|
| W-01 | 直接 INSERT，角色 `authenticated`（PostgREST／Data API；生產唯一一般使用者寫入路徑） | 授權：0007:24 `grant select, insert, update, delete on all tables in schema public to authenticated, service_role;`；政策：0004:95–112 | **是——封住** | 0013 收回 INSERT 後，請求在權限層報 42501（`insufficient_privilege`／`permission denied`），RLS 評估不到達。這正是 F-09 要暫停的路徑 |
| W-02 | 直接 INSERT，角色 `anon` | 0007:23 `grant select on all tables in schema public to anon;`——anon 只有 SELECT | 否（本已拒絕，無變化） | 匿名寫入在權限層早已被拒；暫停前後皆拒絕。測試先例：05 號檔 G-03（anon 寫 user_follows 被拒） |
| W-03 | 直接 INSERT，角色 `service_role`（夾具、管理匯入、未來 Edge Function） | 0007:24 授權＋service_role BYPASSRLS（RLS 對其不生效） | 否（刻意保留） | 管理／匯入寫入路徑仍通。暫停期間如需補寫歷史評價，走此路徑，與現行 R-101 豁免一致。不得為此臨時恢復 authenticated INSERT |
| W-04 | 直接 SQL，角色 `postgres`／表擁有者／超級使用者（本地 psql、migration 套用、Dashboard SQL Editor） | 資料庫固有行為：擁有者隱含全部權限，超級使用者繞過權限與 RLS | 否（可信維運路徑，不在 F-09 範圍） | 僅限持有資料庫憑據的維運方；遠端套用須經批准流程。REVOKE 不擋此路徑是預期行為，不是漏洞（見 §8.3 殘留風險 R-05） |
| W-05 | RLS INSERT 政策「reviews 只能評價自己已完成的對話」 | 0004:95–112：`auth.uid() = reviewer_id`，且對話須 `status='closed'`、`was_accepted` 為 true、評價對象須為對方 | 否（保留不動，第二層） | 暫停期間因權限層先拒而到達不了政策評估；V0.4 恢復授權後立即重新生效，三條件完整保留。**不得刪除或改寫此政策**（改政策方案 B 已否決，見 §4.2） |
| W-06 | RPC／Edge Function 寫入 reviews | 無。證據：全庫 grep `insert into public.reviews`——migrations 與 `supabase/functions/delete-account/index.ts` 皆 0 命中（只出現在 `dbtest/*.sql` 測試檔）；0001–0012 無任何函數體含 reviews INSERT；`delete-account` 全文 grep `review` 0 命中 | 否（不存在） | 未來 V0.4 若新增評價 RPC，須另行評估（該 RPC 若以 SECURITY DEFINER 寫入 reviews，將繞過本次 REVOKE，見 §8.3 殘留風險 R-04） |
| W-07 | SECURITY DEFINER 函數 INSERT reviews | 無。證據見 §2：16 個 distinct SECURITY DEFINER 函數中觸及 reviews 者僅 2 個，且皆非 INSERT | 否（不存在） | 詳見 §2 附表 |
| W-08 | 觸發器代寫／級聯寫入 reviews（AFTER 觸發器 INSERT 新列、彙總觸發器寫回） | 無。證據見 §3：reviews 上共 4 個觸發器，皆為 BEFORE 行級守衛／轉換，無 AFTER 觸發器，無任何觸發器會 INSERT 新列；亦無觸發器由 reviews 寫入去更新 `profiles`（F-13 已確認無彙總機制，屬 V0.4 定案事項） | 否（不存在） | — |
| W-09 | 直接 UPDATE／DELETE reviews（authenticated） | 0004：reviews 只有 SELECT（:87–89）與 INSERT（:95–112）兩條政策，**無 UPDATE／DELETE 政策**；無政策即 RLS 拒絕 | 否（本已拒絕，無變化） | 收回 INSERT 不動 UPDATE／DELETE 授權，但無政策仍拒絕。使用者本就不能改／刪評價（「有爭議走舉報與申訴流程」，0004:114–115）。REVOKE 不須也不應觸及 UPDATE／DELETE 授權（匿名化 UPDATE 走 service_role，見 W-11） |
| W-10 | 經 `conversations.was_accepted` 偽造取得評價資格 | 0003:204（欄位）、:245–247 與 :273–279（`guard_conversation_status`：INSERT 自帶 `was_accepted=true` 拒絕；合法 pending→accepted 時觸發器才置 true；其他改動拒絕） | 否（防線保留） | 使用者自帶 `was_accepted=true`（B07-09c）與直接 UPDATE 改值（B07-09d）皆被守衛拒絕。暫停期間即使偽造成功也寫不了 reviews；V0.4 恢復後此防線仍把關 |
| W-11 | 匿名化流程 UPDATE reviews（`anonymize_user` 步驟 6a） | 0009:579–585（0008:350–356 為舊版相同邏輯）：被刪帳號為 reviewer／reviewee 者置 NULL、本人所寫 body 以 `redact_pii` 遮罩、置 `anonymized_at` | 否（刻意保留，不受影響） | UPDATE 路徑不受 INSERT 收回影響；函數以 service_role 執行（BYPASSRLS＋EXECUTE 僅 service_role，0009:703–704）。S0 測試全組保留（見 §7.5） |
| W-12 | 外鍵級聯寫入／刪除 reviews | 0004:58–70：reviews 是葉表（無其他表參照 reviews）；reviews 參照 `conversations`／`auth.users` 皆為 `ON DELETE RESTRICT` | 否（無此路徑） | 刪對話／刪帳號會被既有評價擋下，由 0008／0009 匿名化流程處理，非硬刪。無 `ON DELETE CASCADE` 路徑 |
| W-13 | 視圖（view）寫入 reviews | 無。證據：0001–0012 無 `create view`（R-85 斷言 public 視圖數為 0）；無任何視圖以 reviews 為基表 | 否（不存在） | — |
| W-14 | 前端直接寫入 reviews | 無。證據：`branch/index.html` 的 reviews 是本機 `ChasingDatabase.reviews` 陣列（localStorage 風格演示資料），全檔 grep 無 `.from('reviews')`、無 Supabase 寫入呼叫；V0.2 前端尚未接 Supabase（0004／0007 檔頭註解） | 否（不存在） | 暫停不須改前端；V0.4 接前端時，評價入口須以前端停用＋後端拒絕雙重處理（前端停用只是體驗，安全靠 DB 層） |
| W-15 | Realtime／Storage／邏輯複製寫入 reviews | 無。證據：0001–0012 無 publication／複製設定；Storage 只涉 `storage.objects`／`storage.buckets`（0007:41–43） | 否（不存在） | — |
| W-16 | 每日上限守衛（F-14）寫入 reviews | 無。證據：F-14 只覆蓋 posts 35／reports 10／conversations 15；reviews 無 `guard_*_daily_limit` | 否（不存在，不須新增） | 暫停期間不須為 reviews 新增上限；V0.4 恢復時是否加 reviews 上限，由產品另行定案，不在本調查範圍 |

### §1.2 0005、0008 的角色（任務點名核查）

- **0005（notifications、audit_log）**：全文無 `reviews` 提及（grep 0 命中）。與 reviews 寫入路徑無關；`protect_notification_fields` 等守衛不觸及 reviews。無須異動。
- **0008（account_deletion）**：觸及 reviews 者有三處，皆非「一般使用者寫入」路徑，皆保留（見 §2、§3）：
  - 0008:54–55 放寬 `reviewer_id`／`reviewee_id` 為可空、:68 新增 `anonymized_at`——S0 匿名化保留歷史評價的前提；
  - 0008:159–195 `mask_contact_on_write`＋`trg_reviews_mask_contact`——寫入時遮罩 body 內聯絡方式；
  - 0008:237–356 `anonymize_user`（一參數舊版，0009 以三參數版取代）步驟 (6a) UPDATE reviews——刪帳號匿名化。

---

## §2 SECURITY DEFINER 函數稽核（16 個 distinct 名稱，17 個定義）

核查方法：以函數頭逐一解析（前一 `create or replace function public.<名>` → 其後 `security definer` 行），而非關鍵字全文 grep（後者會誤把註解中提及 SECURITY DEFINER 的非 DEFINER 函數算進去）。

### §2.1 觸及 reviews 者（2 個，皆非 INSERT，皆保留）

| 函數 | 出處 | 與 reviews 的關係 | 暫停影響 |
|---|---|---|---|
| `mask_contact_on_write()` | 0008:159–162（SECURITY DEFINER，`search_path = public`）；觸發器 `trg_reviews_mask_contact`（0008:194–195，BEFORE INSERT OR UPDATE） | 只轉換當筆 `NEW.body`（`redact_pii` 遮罩手機／郵箱，0008:175–176），不讀資料、不 INSERT。SECURITY DEFINER 的原因是 `redact_pii` 只授權 service_role（0008:141–142），一般使用者寫入時觸發器須以擁有者身份呼叫遮罩 | 無。authenticated 寫入被權限擋下時觸發器不執行；service_role 寫入時遮罩照常執行（R-82-SR／R-83-SR 即驗此點）。直接呼叫時 NEW 為 NULL 即回傳 NULL，不洩漏（G-12 已覆蓋） |
| `anonymize_user(p_user_id, p_hmac_key, p_key_version)` | 0009:448–451（SECURITY DEFINER，取代 0008:237 的一參數版；0009:446 先 DROP 舊簽名）；擁有者 service_role（0009:699）；EXECUTE 僅 service_role（0009:703–704） | 步驟 (6a) `UPDATE public.reviews`：被刪帳號為 reviewer／reviewee 者置 NULL、本人所寫 body 以 `redact_pii` 遮罩、置 `anonymized_at`（0009:579–585）。函數內另有 JWT role 守衛（0009:476，非 service_role 即拒絕） | 無。UPDATE 路徑不受 INSERT 收回影響；authenticated 無 EXECUTE 權限，直接呼叫報 42501（S0-04 模式） |

### §2.2 不觸及 reviews 者（14 個，僅列名以證無遺漏）

`handle_new_user`（0001:240）、`guard_post_daily_limit`（0003:136）、`guard_conversation_daily_limit`（0003:328）、`guard_message_limit`（0003:414）、`guard_report_daily_limit`（0004:210）、`is_user_deletion_in_progress`（0010:125）、`avatar_paths_for_user`（0010:311）、`list_orphan_avatar_prefixes`（0010:338）、`start_deletion_job`（0010:382）、`advance_deletion_job`（0010:517）、`mark_avatar_manual_cleaned`（0010:733）、`log_retention_exception_change`（0011:326）、`cleanup_audit_logs`（0011:401）、`backfill_favorite_snapshots`（0012:227）。

計數說明：定義共 17 個（`anonymize_user` 在 0008 一參數版與 0009 三參數版各一），distinct 名稱 16 個，與 R-85 核准清單一致。F-09 的 REVOKE 不新增、不刪除任何函數，**R-85 與 T-REV-03 的 SECURITY DEFINER 計數不受 F-09 影響**（若 0013 同檔含 F-14-PAIR 守衛，則 16→17，見 §4.3）。

### §2.3 非 SECURITY DEFINER 觸發器函數

`set_updated_at`、`force_created_at_now`、`protect_*`、`guard_*_status`、`guard_report_fields`、`guard_deletion_in_progress` 等亦無一 INSERT reviews。`force_created_at_now` 只改寫當筆 `NEW.created_at`；`guard_deletion_in_progress` 只讀取刪除狀態、擋下寫入（reviews 分支：取 `NEW.reviewer_id`，0010:208），不代寫。

---

## §3 保留的資料結構與既有安全保護（全部保留，不得刪除或放寬）

### §3.1 表結構與約束（0004:58–71，另 0008:54–55、:68）

- `public.reviews` 表本體：`id`、`conversation_id`、`reviewer_id`、`reviewee_id`、`stars`、`body`、`created_at`、`updated_at`。
- `UNIQUE (conversation_id, reviewer_id)`——每方每對話只能評一次（R-51 覆蓋；暫停期間驗證移交 R-51-SR，見 §7）。
- `CHECK (stars BETWEEN 1 AND 5)`；`CHECK (reviewer_id <> reviewee_id)`（自評禁止）。
- 外鍵 `ON DELETE RESTRICT`（`conversation_id`、`reviewer_id`、`reviewee_id` 參照 `conversations`／`auth.users`）。
- `idx_reviews_reviewee_id` 索引。
- 0008 放寬：`reviewer_id`／`reviewee_id` 改為可空，加 `anonymized_at timestamptz`——S0 匿名化保留歷史評價的前提。

### §3.2 政策（0004:84–112，保留全文）

- 讀取政策「reviews 公開可讀」`FOR SELECT USING (true)`（0004:87–89）——**保留**。暫停只停寫入，不停讀取；歷史評價繼續公開可讀。`authenticated` 與 `anon` 的 SELECT 授權（0007:23–24）亦不動。**不刪除任何歷史評價**（不 DELETE／TRUNCATE／DROP TABLE、不刪列）。
- INSERT 政策「reviews 只能評價自己已完成的對話」（0004:95–112）——**保留全文**。暫停期間它到達不了（權限層先拒），但它是第二層，也是 V0.4 恢復後的第一道 RLS 防線。
- 無 UPDATE／DELETE 政策——使用者本就不能改／刪評價，暫停不須補。

### §3.3 reviews 上的 4 個觸發器（全部保留）

| 觸發器 | 函數 | 出處 | 保留理由 |
|---|---|---|---|
| `trg_reviews_updated_at` | `set_updated_at()` | 0004:73–75 | 維護 `updated_at`，與暫停無關 |
| `trg_reviews_force_created_at`（F-25） | `force_created_at_now()` | 0004:80–82 | 非 service_role 的 INSERT 一律覆寫 `created_at` 為 `now()`，防偽造日期；service_role 豁免。暫停期間 tester 段無法驗證覆寫（R-99 轉否定測試，見 §7.3），但觸發器本身必須保留，V0.4 恢復後 R-99 原測試恢復執行 |
| `trg_reviews_mask_contact`（F-08） | `mask_contact_on_write()` | 0008:194–195 | 寫入時遮罩 body 內手機／郵箱（best-effort，不得對外宣稱已完全消除）；service_role 寫入時仍生效（R-82-SR 驗證） |
| `trg_reviews_guard_deletion`（S0-L5） | `guard_deletion_in_progress()` | 0010:256–257 | 刪除進行中的帳號不得再寫入／編輯 reviews（取 `NEW.reviewer_id`）；service_role 豁免。與暫停正交，保留 |

### §3.4 其他保留防線

- `was_accepted` 欄位與守衛（0003:204、:245–247、:273–279）：B07-09c／09d／09f 完全不受影響（見 §7.4）。
- `anonymize_user` 步驟 (6a)（0009:579–585）：刪帳號時匿名化保留歷史評價，UPDATE 路徑不受 INSERT 收回影響。

---

## §4 REVOKE 最小語句草稿（設計，非實作）

> 本節只給草稿文字供實作方參照；本任務不建立、不修改任何 migration 檔案。實作載體與批准見 §4.3。

### §4.1 草稿（0013 內的 F-09 部分）

```sql
-- ============================================================
-- F-09（V02-SEC-07 已批准，2026-12-03）：V0.4 前暫停 authenticated
-- 的 reviews INSERT 權限。評價功能屬 V0.4，本表先建、寫入先停。
-- 做法：只收回表級 INSERT 權限，不改 RLS 政策、不刪歷史評價。
--   - 收回後，一般使用者經 PostgREST／Data API 直接 INSERT reviews
--     即在權限層被拒（42501），RLS 評估不到達。
--   - RLS INSERT 政策（0004:95–112）全文保留為第二層：V0.4 恢復授權
--     後立即重新生效，was_accepted／closed／雙方身份三條件零重建。
--   - SELECT 授權不動：歷史評價繼續公開可讀。
--   - service_role 不受影響（另有授權＋BYPASSRLS）：管理／匯入寫入、
--     anonymize_user 的 UPDATE 匿名化皆照常。
--   - 0007 的 alter default privileges 只對「未來新建的表」生效，
--     不會恢復已存在 reviews 表的已收回權限。
--   - 真正的恢復風險是有人重跑 `grant ... on all tables`（0007:24
--     模式）：該語句會悄悄恢復 reviews INSERT。防範靠常駐探針 G-17
--    （每次完整回歸皆跑），不是靠本檔。
-- 恢復（V0.4，須另行批准）：新 migration 執行
--   grant insert on public.reviews to authenticated;
-- 並同步移除 dbtest/00b-grants.sql 的測試鏡像收回、翻轉 G-17／
-- F09-PAUSE-01 預期、恢復 §7 所列 V0.4 驗收測試原預期（見 §7.6）。
-- ============================================================
revoke insert on public.reviews from authenticated;
```

要點：

- **只含一句 REVOKE。** 不動 RLS 政策、不動 `was_accepted`、不動 4 個觸發器、不動 SELECT／UPDATE／DELETE 授權部分、不動 service_role 授權、不新增任何生產函數、觸發器、政策、視圖或表。
- **不得就地改 0007。** 0007 已驗證、SHA 已登記；就地改動會使已登記的 SHA 失效，須以新 migration 前向修復。
- **不得就地改 0001–0012 任一檔案**（凍結）。
- 檔頭註解須載明決策編號（F-09）、批准日期（2026-12-03）、回滾方式（V0.4 恢復句，見上）。

### §4.2 不採用的方案（覆核 SEC-07 §5.1，結論一致）

| 方案 | 做法 | 不採用理由 |
|---|---|---|
| B. 改 RLS 政策為拒絕 | DROP 政策，或 `WITH CHECK (false)` | DROP 版：政策數 34→33，T-REV-03 計數失效；V0.4 須憑 migration 歷史重建政策文本，有漂移風險（`was_accepted` 條件一旦寫錯，假評價防線即失效）。`WITH CHECK (false)` 版：語義晦澀，後人難辨是刻意暫停還是寫錯；且權限仍在，防線只剩一層——日後任何一次政策誤改即重新開口 |
| C. 守衛觸發器擋下 | 新增 BEFORE INSERT 觸發器，非 service_role 一律拒絕 | 不是邊界控制：權限＋政策仍顯示「允許」；新增函數＋觸發器各 1 個，物件計數改變；V0.4 須記得拆除，多一個拆除遺漏風險；豁免判斷寫錯的風險（`current_user`／`session_user`／`auth.jwt() ->> 'role'` 三者在 tester 模擬下含義不同）；觸發器可被表擁有者停用／刪除，強度低於權限層 |
| D. 組合（A＋B 或 A＋C） | 兩層生產變更同時上 | 違反最小：V0.4 要拆兩處，拆除遺漏風險加倍；A 已使 B／C 在生產上到達不了（權限層先拒），追加的第二道生產機制在暫停期間永遠短路、**無法被測試驗證**，是未經驗證的防線。方案 A 本身已有兩層——收回的權限層＋既有的 RLS 政策層，不需要再造一層 |

### §4.3 載體與編號：0013 已由 F-14-PAIR 佔用（須協調員確認，不由本調查定案）

- SEC-07 §10.4／`sec07/regression-plan.md` §3.1 已建議：**單一新檔 0013 同時裝 F-14-PAIR 守衛＋F-09 REVOKE**，建議檔名 `supabase/migrations/20261202000013_pair_limit_reviews_pause.sql`。本文件的 REVOKE 草稿以此為前提（0013 內的 F-09 部分）。
- 若協調員改為拆檔（F-09 另立 0014），須同步更新：檔名、REMOTE_APPLY.md 套用清單、dry-run 預期檔數、回滾手冊、TEST_PLAN.md 的 T-REV-03／T-REV-16 登記。
- **物件計數分兩種情形（執行方須以最終全量重建實測為準，不得照抄）：**
  - 僅 F-09 REVOKE：函數 40、觸發器 60 distinct（85 event 列）、政策 34、SECURITY DEFINER 16——**全部不變**；R-85 不受影響。
  - 合併 0013（含 F-14-PAIR 守衛）：函數 40→**41**、觸發器 60→**61** distinct（85→**86** event 列）、SECURITY DEFINER 16→**17**（＋`guard_conversation_pair_daily_limit`）；其餘不變（表 18、政策 34、索引 49、外鍵 29）。R-85 清單須更新為 17 個。

---

## §5 兩層測試：政策層（tester）vs 授權層（真實角色）

### §5.1 tester 如何模擬 authenticated（現況覆核）

| 項目 | 政策層（tester） | 授權層（真實 anon／authenticated） |
|---|---|---|
| 角色來源 | `dbtest/00-setup.sql:11-12` 建角色 `tester`（login、非超級使用者）；`rebuild.sh:10`／`rebuild-pg17.sh`／`rebuild-b07.sh` 另建 `anon`／`authenticated`（皆 login、非超級使用者） | 同左 |
| 身份模擬 | `auth.uid()`／`auth.jwt()` 讀 session 變數：測試以 `select set_config('app.current_user', '<uuid>', false)` 切換身份，不設即匿名；`app.is_admin` 模擬管理員；`auth.jwt()` 的 `role` 欄位預設即為 `'authenticated'`（00-setup.sql:57） | 同左（05／08／09 號檔的 `\connect … authenticated` 段內亦以 `set_config('app.current_user', …)` 設身份） |
| 表級授權 | **獨立於 0007**：00-setup.sql:100–101 `grant select, insert, update, delete on all tables in schema public to tester, service_role;`；00b-grants.sql:2–3 再次授予。`tester` **不是** `authenticated` 的成員（全庫 grep 無任何 `grant … to authenticated` 涉及 tester、無角色成員關係設定） | 由 0007 給予（生產授權本身）。00-setup.sql:15–17 明確註明：anon／authenticated 的表級權限由 0007 給予，stub「這裡不授表權，否則驗證不到 0007 的效果」 |
| RLS 是否生效 | 生效（tester 是非超級使用者）。政策層測試驗證的是 RLS 政策與守衛觸發器 | 生效（anon／authenticated 皆非超級使用者）。授權層測試驗證的是 GRANT／REVOKE 是否讓請求走到 RLS 層 |
| 關鍵後果 | 生產 0013 的 `REVOKE … FROM authenticated` **對 tester 完全無效** | 只有授權層探針能驗證生產收權限本身 |

### §5.2 假綠燈機制（為何只做 0013 不夠）

1. 0013 只收回 `authenticated` 的 INSERT；tester 的 INSERT 授權來自 00-setup／00b，與 0007 無關。
2. 因此 R-50／R-53／R-99／B07-09b 等 tester 段「寫入成功」測試在本地仍會全部 PASS——套件回報 307/307，但生產環境其實已擋下寫入；反之，若有人誤把權限恢復，本地套件也測不出來。
3. **補償必須同時做兩件測試側的事（皆不動生產邏輯），缺一不可：**
   - (a) `dbtest/00b-grants.sql` 鏡像收回 tester 的 reviews INSERT（見 §5.3）；
   - (b) 新增真實 `authenticated` 角色探針 G-17（見 §6），它是防止「測試鏡像與生產漂移」的唯一防線——00b 的鏡像若被误删，G-17 仍會在真實角色上失敗。

### §5.3 tester 鏡像做法（具體做法，供實作方參照）

在 `dbtest/00b-grants.sql` 的 blanket grant **之後**追加（順序即語義，見 §5.4）：

```sql
-- F-09 鏡像（測試側，不動生產邏輯）：鏡像生產 0013 對 authenticated
-- 收回 reviews INSERT。tester 為 authenticated 的本地替身；若無此句，
-- tester 段的 reviews INSERT 仍會成功，暫停期否定測試將假 PASS。
-- 注意：鏡像只收 INSERT；SELECT／UPDATE／DELETE 授權不動（S0 匿名化
-- 夾具與 service_role 段不受影響；tester 的 reviews SELECT 仍須用於
-- 寫入後查核「未寫入」）。
revoke insert on public.reviews from tester;
```

附帶規定：

- **位置只能是 00b-grants.sql，絕不能放在 00-setup.sql。** 00-setup.sql:100–101 亦有 blanket grant，且 00b 在重建流程中晚於 00-setup 執行（rebuild.sh：00-setup → migrations → 00b；finalqa-rebuild.sh 與 rebuild-b07.sh 相同順序）。若鏡像寫在 00-setup，隨後 00b 的 blanket grant 會把它悄悄授回，等於沒做。
- **必須在 00b 的 blanket grant 之後。** 同檔內順序顛倒亦同樣失效。
- **只收 INSERT，不收 SELECT。** tester 段的否定測試須以 SELECT 查核 `count(*)=0`（「未寫入」的斷言）；收掉 SELECT 會使查核本身報 42501、測試誤判。UPDATE／DELETE 亦不動（reviews 本無 UPDATE／DELETE 政策，tester 的 UPDATE 嘗試本就被 RLS 拒絕；S0 夾具寫入走 service_role，不受影響）。
- **三份重建腳本皆走同一份 00b**（`rebuild.sh`、`rebuild-pg17.sh`、`rebuild-b07.sh`、`finalqa-rebuild.sh` 皆在 migrations 之後跑 `$D/00b-grants.sql`），故只需改一處。但須注意 rebuild-b07.sh 的 migration 迴圈問題（見 §8.4）：若 0013 未被該腳本套用，G-17 在 B07 庫會 FAIL，而鏡像仍會讓 tester 段 PASS——兩者不一致本身就是警訊，執行方不得以「tester 段全綠」掩蓋。
- 鏡像生效證明：F09-PAUSE-02（見 §6.5），斷言 `has_table_privilege('tester', 'public.reviews', 'INSERT') = false`。

### §5.4 執行順序總覽（重建流程，覆核三份腳本一致）

`00-setup.sql`（建 tester／service_role，授 tester 全表 CRUD）→ migrations 0001–0012（＋0013，見 §8.4 陷阱）→ `00b-grants.sql`（再授 tester／service_role 全表 CRUD，**鏡像 REVOKE 須在此之後**）→ `02a-users.sql`（建 `test_results`，並 `grant all on public.test_results to tester, service_role, anon, authenticated`——故 anon／authenticated 段亦可寫入 test_results，G-17～G-20 可在真實角色段內直接記分）→ `02b-fixtures.sql`（service_role 寫入夾具，不受鏡像影響）→ 測試檔（03 tester → 03c service_role → 05 service_role 啟動、檔內 `\connect` 切換 anon／authenticated → 06 → 07 → 08 → 09 → 10 → 11–15 → 16 service_role 啟動、檔內 `\c` 切換 tester／service_role）。

---

## §6 G-17～G-20 探針設計（真實 authenticated 授權層探針）

### §6.0 設計總則

- **放置檔案：`dbtest/05-grant-check.sql`**（授權驗證檔，G-01～G-09 現址）。理由：(1) 它是唯一以「授權是否讓請求走到 RLS 層」為主題的檔案；(2) 執行時序在 03 之後、06／08／10／16 之前，R-50／R-53 已在 C4 寫入兩列合法評價，可供 G-20 查核公開可讀；(3) 檔內已有 `\connect chasing_test anon`（:7）與 `\connect chasing_test authenticated`（:53）的真實角色段，G-12／G-15 的 `permission denied` 斷言寫法（`sqlerrm not like '%permission denied%'`）可直接仿照；(4) `\connect` 庫名寫 `chasing_test`，三份重建腳本皆以 sed 按目標庫改寫（finalqa → `chasing_test_final`；rebuild-b07 → `$DB`／`$CTRL`），新探針沿用此寫法即可，不得寫死其他庫名。
- **與既有測試的區別（核心）：** 03／08／10／16 號檔的 reviews 測試全部是**政策層**（tester 角色，驗 RLS 政策與守衛）；G-17～G-20 是**授權層**（真實 anon／authenticated／service_role 角色，驗 GRANT／REVOKE）。兩層測的是不同防線，不得互相代替：政策層全綠不能證明暫停生效；授權層全綠不能證明 `was_accepted` 政策仍在。
- **拒絕層級的區分方法：** RLS 拒絕與權限拒絕在 psql 皆報 SQLSTATE 42501，**不能只憑 SQLSTATE 或「被拒」斷言層級**。區分須靠三者之一：(a) `has_table_privilege('<角色>', 'public.reviews', 'INSERT')` 的真假（權限層）；(b) 同一寫入以 service_role 成功（證明表與政策本身無問題，擋下的是權限）；(c) 錯誤訊息含 `permission denied`／`insufficient_privilege`（G-12／G-15 既有寫法）。G-17 須同時具備 (a) 與 (c)，缺一不可。
- **`has_table_privilege` 的注意事項（執行方須實測確認）：** dbtest 現有 SQL 中無此函數的使用先例（僅 SEC-07 文件提及）。設計要求在 authenticated 段內直接呼叫 `has_table_privilege('authenticated', 'public.reviews', 'INSERT')`；若實測發現該角色呼叫此函數報錯，改由 service_role 段查詢同一函數（預期不變），並在測試註解登記此 fallback——不得因此刪除該斷言。
- **test_results 寫入：** `test_id` 為主鍵（02a-users.sql:20–24），同一 test_id 不可重複寫入。若 G-17～G-20 拆到多個檔案，後寫者須用 G-15 的 upsert 寫法（`on conflict (test_id) do update …`，09 號檔:384–385 範式），不可覆蓋先寫的 PASS／FAIL。本設計將四項集中置於 05 號檔，各寫一次，無此問題。
- **夾具前提（05 號檔執行時已存在）：** C4（`bbbbbbbb-0004-…`，B→A，已接受後關閉，`was_accepted=true`；02b-fixtures.sql:44、:52–58）＋ R-50（A 評 B）與 R-53（B 評 A）已寫入的兩列評價。G-17／G-18 的 INSERT 嘗試故意重用「A 評 B，C4」——見 §6.1 的說明。

### §6.1 G-17：authenticated INSERT reviews → 42501（核心探針，暫停本身的唯一生產驗證）

| 項目 | 設計 |
|---|---|
| 位置 | 05 號檔，`\connect chasing_test authenticated` 段（現有 G-04～G-06、G-08～G-09 同段） |
| 身份 | `app.current_user` 設為 A（`11111111-1111-1111-1111-111111111111`） |
| 探針目標 | 證明生產 0013 的收權限真實生效：authenticated 對 reviews **沒有** INSERT 權限，且合法評價亦被擋下 |
| 步驟 | (1) 斷言 `has_table_privilege('authenticated', 'public.reviews', 'INSERT') = false`；(2) 以 A 身份對 C4 嘗試 INSERT 評價（A 評 B，5 星；與 R-50 同款）；(3) 查核該 `(conversation_id, reviewer_id)` 的列數仍為 1（R-50 的舊列），無新列寫入 |
| 預期結果 | (1) 為 false；(2) 報權限錯誤（訊息含 `permission denied` 或 `insufficient_privilege`，SQLSTATE 42501）；(3) 列數不變。任一不符即 FAIL |
| 為何故意重用 R-50 的同一對（A 評 B，C4） | C4 上 A、B 皆已評價，A 再評同一對話在「未收權限」時會因唯一約束（23505）被拒，而非成功寫入。這個設計是故意的：**在已收權限時報 permission denied，在未收權限時報唯一約束違反——兩種錯誤訊息可區分**，探針不會把「唯一約束擋下」誤讀為「暫停生效」。但正因如此，(2) 的訊息斷言必須嚴格檢查 `permission denied`，不能只斷言「被拒」；而 (1) 的 `has_table_privilege` 才是乾淨的主斷言，不依賴任何夾具狀態 |
| 與既有測試的區別 | R-50／B07-09b 是政策層「合法評價可寫入」（tester）；G-17 是授權層「同一合法評價被權限擋下」（真實 authenticated）。兩者預期相反是**設計使然**，不是矛盾：政策允許、授權不允許，授權先拒。執行方不得以 G-17 的 PASS 去改寫 R-50 的政策層語義，也不得以 R-50 的 PASS 質疑 G-17 |
| 常駐要求 | G-17 須列入每次完整回歸（基線＋三輪＋反序探針皆跑）；它是防範「未來 migration 重跑 `grant … on all tables` 悄悄恢復授權」的唯一自動防線。V0.4 恢復授權時，本探針預期須同步翻轉（見 §7.6），否則會擋住 V0.4 |

### §6.2 G-18：anon INSERT reviews → 42501（暫停前後皆拒絕的對照）

| 項目 | 設計 |
|---|---|
| 位置 | 05 號檔，`\connect chasing_test anon` 段（現有 G-01～G-03、G-07 同段） |
| 身份 | 匿名（`app.current_user` 不設／為空；`auth.uid()` 為 NULL） |
| 探針目標 | 證明 anon 的寫入拒絕未被本次變更誤動，且拒絕層級仍是權限層（非 RLS） |
| 步驟 | (1) 斷言 `has_table_privilege('anon', 'public.reviews', 'INSERT') = false`；(2) 以 anon 嘗試 INSERT 評價（同款 A 評 B，C4）；(3) 查核列數仍為 1，無新列 |
| 預期結果 | (1) 為 false；(2) 報權限錯誤（`permission denied`，42501）；(3) 列數不變 |
| 與既有測試的區別 | G-03 是 anon 寫 `user_follows` 被拒（證明 anon 只有 SELECT）；G-18 是同一結論在 reviews 表上的實例。G-18 不是 F-09 的新防線，而是**回歸對照**：若 G-18 變綠而 G-17 變紅，說明問題出在 authenticated 的授權本身；若兩者同紅，說明 0013 未套用或 0007 被改動 |
| 注意 | anon 的 `auth.uid()` 為 NULL，即使有權限也會被 RLS 拒絕；故 (1) 的權限斷言是必要主斷言，(2) 單獨不能證明層級 |

### §6.3 G-19：service_role INSERT reviews 成功（管理／匯入路徑仍通的對照）

| 項目 | 設計 |
|---|---|
| 位置 | 05 號檔，新增 `\connect chasing_test service_role` 段（仿 08 號檔:602 的 `\c … service_role` 段；05 號檔由 service_role 啟動，檔內切換角色已有先例） |
| 身份 | service_role（BYPASSRLS；`app.current_user` 設為 A，僅供 `reviewer_id` 取值，RLS 不對其生效） |
| 探針目標 | 證明暫停只停 authenticated，不停管理／匯入寫入路徑；同時證明 reviews 表、約束與觸發器本身無損壞（若 G-17 被拒而 G-19 亦被拒，問題在表／觸發器，不在授權） |
| 步驟 | 自包含探針，不依賴既有夾具對話（避免與 R-101／R-51-SR／R-82-SR 撞唯一約束）：(1) 以 service_role 新建探針對話（新帖＋新對話，接受→關閉，`was_accepted=true`；service_role 豁免 `guard_conversation_status` 與 F-14 守衛）；(2) 以 service_role INSERT 評價（探針對話， reviewer 為對話一方，stars 5，body 為無聯絡方式的正常內文）；(3) 查核列已寫入且 `body` 原樣、`created_at` 為自帶值原值存入（service_role 豁免 F-25 覆寫，與 R-101 同理）；(4) 清理：依序刪除探針評價列 → 探針對話 → 探針帖子（service_role 可刪；RESTRICT 要求先刪評價再刪對話），使 reviews／conversations／posts 筆數恢復探針前狀態 |
| 預期結果 | (2) 成功寫入；(3) 列數為 1、內文原樣、created_at 原值；(4) 清理後三表筆數與探針前一致。任一不符即 FAIL |
| 與既有測試的區別 | R-101 是 service_role 帶值 INSERT 九張表的 F-25 對照（含 reviews 段：0032 上 A 評 C，自帶 2020-01-01）；G-19 是同一路徑在 05 號檔內的**早期對照**——05 號檔在 10 號檔之前執行，G-19 讓授權層的「service_role 仍通」結論在回歸早期即被驗證，不必等到 R-101。兩者不重複：R-101 驗 created_at 豁免（九表），G-19 驗「暫停未誤傷 service_role」（單表、早驗、帶清理） |
| 清理的必要性 | G-19 若不清理，其探針評價列會殘留，雖不影響已知計數斷言（B04-11 為檔內快照比對），但會污染「歷史評價」集合；執行方須在探針內完成清理，不得留待他檔。清理失敗本身亦須記 FAIL（探針未完成），不得靜默跳過 |

### §6.4 G-20：公開讀不變（authenticated／anon SELECT reviews 仍正常）

| 項目 | 設計 |
|---|---|
| 位置 | 05 號檔，authenticated 段（主段）＋ anon 段（附段，仿 G-15 的雙段 upsert 寫法） |
| 身份 | 主段：authenticated，`app.current_user` 為 A；附段：anon |
| 探針目標 | 證明暫停只停寫入，不停讀取；REVOKE 未誤傷 SELECT 授權與公開可讀政策 |
| 步驟 | 主段：(1) 斷言 `has_table_privilege('authenticated', 'public.reviews', 'SELECT') = true`；(2) SELECT reviews，查核至少看到 R-50／R-53 的 2 列（C4 的 A 評 B 與 B 評 A），且其中 A 評 B 的 `stars = 5`；附段：anon 同樣 SELECT，查核至少看到同 2 列（`USING (true)` 公開可讀） |
| 預期結果 | 主段與附段皆能讀到 ≥2 列；任一角色讀不到或報 42501 即 FAIL |
| 與既有測試的區別 | G-01／G-04／G-07／G-14 驗的是 posts／follows／頭像的讀授權；G-20 是同一結論在 reviews 表上的實例，且是 F-09 變更的**誤傷檢查**（REVOKE 語句若誤寫為 `revoke all` 或誤傷 SELECT，G-20 立即失敗）。計數用 `>= 2` 而非 `= 2`：05 號檔之後的檔案（06 的 S0 夾具評價、08 的 R-82／R-83）會再寫入評價列，但 G-20 在 05 號檔內執行時應恰為 2 列；用 `>=` 使探針在重排執行順序時仍穩健 |
| 注意 | SELECT 查核須以 `app.current_user` 為 A 執行：reviews 政策為 `USING (true)`，任何身份皆可讀；但若以空身份執行，`auth.uid()` 為 NULL 仍可讀（政策不依賴 uid），故身份不是關鍵，關鍵是角色的 SELECT 權限 |

### §6.5 F09-PAUSE-02：tester 鏡像收回生效證明（非 G 系列，SEC-07 §5.5／§6.2 既定編號）

| 項目 | 設計 |
|---|---|
| 位置 | 05 號檔，新增 `\connect chasing_test tester` 段，置於 G-17 之前（鏡像若失效，後續 tester 段否定測試皆不可信，故先驗） |
| 身份 | tester，`app.current_user` 設為 A |
| 探針目標 | 證明 §5.3 的 00b 鏡像已生效；防止「鏡像被误删、否定測試全部假 PASS」的盲點 |
| 步驟 | (1) 斷言 `has_table_privilege('tester', 'public.reviews', 'INSERT') = false`；(2) 以 tester 對 C4 嘗試 INSERT 評價（A 評 B，同款）；(3) 查核列數仍為 1，無新列 |
| 預期結果 | (1) 為 false；(2) 報權限錯誤（`permission denied`，42501）；(3) 列數不變。任一不符即 FAIL——尤其是 (1) 為 true 時，說明 00b 鏡像缺失或被 00-setup／00b 的 blanket grant 蓋掉，執行方須先修鏡像，不得繼續跑後續否定測試 |
| 與 G-17 的區別 | G-17 驗生產授權（authenticated）；F09-PAUSE-02 驗測試授權（tester）。兩者缺一不可：G-17 綠而 F09-PAUSE-02 紅 → 鏡像缺失，tester 段否定測試假 PASS；F09-PAUSE-02 綠而 G-17 紅 → 生產 0013 未套用或被恢復，tester 段雖綠但生產未暫停 |

### §6.6 探針總表（計數影響）

| 探針 | 檔案 | 角色 | 預期（暫停期） | 計數 |
|---|---|---|---|---|
| F09-PAUSE-02 | 05 | tester | INSERT 權限 false＋寫入 42501＋無新列 | 新增 1 項 |
| G-17 | 05 | authenticated | INSERT 權限 false＋合法評價 42501＋無新列 | 新增 1 項 |
| G-18 | 05 | anon | INSERT 權限 false＋寫入 42501＋無新列 | 新增 1 項 |
| G-19 | 05 | service_role | 自包含探針寫入成功＋清理後筆數不變 | 新增 1 項 |
| G-20 | 05 | authenticated＋anon | SELECT 權限 true＋讀到 ≥2 列 | 新增 1 項 |
| R-51-SR | 10（見 §7.2） | service_role | 重複評價報唯一約束違反 | 新增 1 項 |
| R-82-SR | 08（見 §7.2） | service_role | 含手機 body 寫入後被遮罩 | 新增 1 項 |
| R-83-SR | 08（見 §7.2） | service_role | 正常 body 原樣存入 | 新增 1 項 |

註：SEC-07 §10.2 的回歸總數 317 項已含 G-17～G-20（4 項）與 B07-14f～14j／B07-PAR-02（F-14-PAIR 部分）；R-51-SR／R-82-SR／R-83-SR 與 F09-PAUSE-01／02 在 SEC-07 §5.5／§6.2 以 F09-PAUSE-* 命名。命名對照：本文件的 G-17～G-20 即 SEC-07 §6.2 的 F09-PAUSE-01 所含的三段斷言拆分為四項探針（G-17＝F09-PAUSE-01 的 (1)＋(2)，G-18＝anon 對照，G-19＝service_role 對照，G-20＝F09-PAUSE-01 的 (3)）；F09-PAUSE-02 沿用 SEC-07 編號。執行方採用任一命名皆可，但須在 TEST_PLAN.md 登記對照，不得重複計數（總數目標仍以回歸計畫的 317 項為準，另加 R-51-SR／R-82-SR／R-83-SR／F09-PAUSE-02 的計數須由執行方在實作時與協調員確認是否計入總數）。

---

## §7 受影響測試對照表（17 項，逐項覆核）

> 覆核基準：每項皆已讀原始測試段落（檔案、行號、執行角色），預期分類與 SEC-07 §5.5 一致；以下「新預期」皆以「00b 已鏡像收回 tester 的 reviews INSERT」（§5.3）為前提。若不做鏡像，tester 段的否定測試會假 PASS（寫入仍成功），改寫毫無意義。
> 共同規則：**禁止刪除或弱化原有安全斷言**；每項改動須在測試檔註解寫明 (a) 暫停期新預期，(b) 原預期的覆蓋移交到哪裡（V0.4 驗收或 service_role 對照）；拒絕層級的改變須更新註解（原註解「F-09：was_accepted 守衛」改為「暫停期間由權限層拒絕；was_accepted 邏輯本身由 V0.4 驗收再驗」）。

### §7.1 改為暫停期否定測試（4 項＋2 段）

| 測試 | 檔案／位置／角色 | 目前預期 | 暫停期新預期 | 覆蓋移交 |
|---|---|---|---|---|
| R-50 | 03-rls-tests.sql:396–403，tester，A 評 B（C4 已關閉且曾接受） | PASS：寫入成功 | **否定測試**：寫入被拒（42501，`permission denied`），`count(*)=0`（C4 上 A 的評價列須仍為 R-50 改寫前的狀態——注意：R-50 本身是第一筆寫入，改寫後 C4 上 A 評 B 為 0 列；R-51 的「重複」前提隨之消失，見 §7.2） | 原預期「合法評價可寫入」移交 V0.4 驗收清單（§7.6）。暫停期間本測試的價值改為「連合法評價也被拒」，即暫停本身的驗收 |
| R-53 | 03-rls-tests.sql:422–430，tester，B 評 A（C4） | PASS：寫入成功 | **否定測試**：寫入被拒（42501），`count(*)=0` | 同 R-50，移交 V0.4 驗收 |
| R-99 | 10-round6c-tests.sql:172–198，tester；對話 0096（B 向 A 申請、A 接受後關閉，A 評 B，自帶 created_at `2020-01-01`） | PASS：存入值在 `now()` 容許範圍內（被 `force_created_at_now` 覆寫） | **否定測試**：寫入被拒（42501），無列寫入。註解須登記：`force_created_at_now` 的覆寫覆蓋在暫停期間無法以 tester 驗證（service_role 豁免覆寫，故不能改走 service_role 對照）；覆蓋由 V0.4 驗收承接 | 觸發器 `trg_reviews_force_created_at` 不刪（§3.3）；禁止單純刪除本測試——否定測試保留「寫入被拒」的斷言，覆寫驗證的責任明確移交 V0.4 |
| B07-09b | 16-b07-tests.sql:78–93，tester；0096 對話，B 評 A，5 星「交易順利」 | PASS：寫入成功，`count(*)=1` | **否定測試**：寫入被拒（42501），`count(*)=0`，未寫入。**這是本次暫停最直接的驗收測試**——「合法評價在暫停期間也被拒」的證明 | 原預期移交 V0.4 驗收。注意本測試與 R-99 共用 0096 對話（R-99 先寫 A 評 B，B07-09b 寫 B 評 A，唯一約束不衝突）——改寫後兩者皆不寫入，共用關係消失，但對話與帳號夾具不動，只改寫入預期。另見 §8.4：反序探針（baseline-last）下 0096 對話不存在，B07-09b 會因外鍵缺對話而 FAIL（仍計入既有 6 項 FAIL，但失敗原因須記錄，不得誤讀為權限探針失效） |
| R-102 reviews 段 | 10-round6c-tests.sql:279–347，tester；九表正常寫入，reviews 段為 0094 對話上 C 評 A | PASS：九處皆為 `now()` 前後容許誤差內 | **拆分改寫**：reviews 從九表清單中移出，改為「寫入被拒（42501）」；其餘八表（follows／favorites／user_events／fanclubs／posts／conversations／messages／reports）保留原預期。實作要點：reviews 的 INSERT 嘗試須置於獨立的 BEGIN／EXCEPTION 子塊（仿 R-50 寫法），不得讓 42501 中斷整個 DO 區塊、拖垮其餘八表的斷言 | reviews 的「正常寫入」覆蓋移交 V0.4 驗收（原預期九表皆寫入）；八表覆蓋原樣保留 |
| B07-09e 後半 | 16-b07-tests.sql:138–160，tester；0011 對話（U3→U2，合法接受→關閉後 U3 評 U2） | PASS：`was_accepted` 置 true，關閉後評價成功 | **拆分改寫**：前半（接受後 `was_accepted=true`）保留原預期仍 PASS；後半 reviews INSERT 改為否定測試（寫入被拒，`count(*)=0`） | `was_accepted` 衍生邏輯的覆蓋原樣保留；評價寫入段的覆蓋移交 V0.4 驗收 |

### §7.2 改寫分流至 service_role 對照（3 項）

| 測試 | 檔案／位置／角色 | 目前預期 | 暫停期新預期 | 覆蓋移交 |
|---|---|---|---|---|
| R-51 | 03-rls-tests.sql:404–411，tester；重複評價同一對話（C4 上 A 評 B 第二筆） | PASS：第二筆被唯一約束拒絕 | **改寫**：tester 段改為「第一筆即被拒（42501），`count(*)=0`」（因 R-50 改寫後已無第一筆，R-51 的「重複」前提不成立）；**唯一約束的覆蓋移交新增的 R-51-SR**（見下） | 唯一約束是 §3.1 的核心保護，覆蓋以 service_role 對照保留，禁止單純刪除 |
| R-51-SR（新增） | 10-round6c-tests.sql，service_role 段，置於 R-101 之後（R-101 已寫入 0032 上 A 評 C 的一列） | —（新增） | service_role 對同一 `(conversation_id, reviewer_id)`（0032，A）再寫一筆，須報唯一約束違反（23505），且該對的列數仍為 1（R-101 的列）。設計要點：重用 R-101 已寫入的列，不須新夾具；須確認 R-101 的列未被後續測試刪除（10 號檔內無刪除） | 承接 R-51 移交的唯一約束覆蓋 |
| R-82 reviews 段 | 08-round6-tests.sql:457–501，tester；reviews 段為新對話 0040 上 B 評 A，body 含手機 `0987654321` | PASS：遮罩後存入（含 `[已移除的聯絡方式]`、不含原文） | **改寫分流**：tester 段改為「寫入被拒（42501），且以 service_role 查核該 `(conversation, reviewer)` 無列（原文未入庫）」；**遮罩驗證移交 R-82-SR**（見下） | 遮罩覆蓋未消失，只是換由不受暫停影響的角色驗證；`trg_reviews_mask_contact` 本身不刪（§3.3） |
| R-82-SR（新增） | 08 號檔，service_role 段（仿 R-84 的 `\c … service_role` 段寫法） | —（新增） | service_role 在 0040 對話上 INSERT B 評 A（body 含手機 `0987654321`，tester 段改寫後 B 尚未評價 0040，無唯一約束衝突）→ 存入值須含 `[已移除的聯絡方式]` 且不含原文；完成後以 service_role 刪除該列（清理，見 §6.3 同理） | 承接 R-82 移交的遮罩覆蓋（`mask_contact_on_write` 對 service_role 寫入亦生效，因觸發器不分角色） |
| R-83 reviews 段 | 08-round6-tests.sql:504–537，tester；reviews 段為新對話 0033 上 C 評 A，body「準時，溝通順暢」原樣存入 | PASS：原樣存入 | **改寫分流**：tester 段改為「寫入被拒（42501）」；**正常寫入不受影響的驗證移交 R-83-SR**（見下） | 同 R-82；正常寫入路徑的覆蓋以 service_role 對照保留 |
| R-83-SR（新增） | 08 號檔，service_role 段 | —（新增） | service_role 在 0033 對話上 INSERT C 評 A（body「準時，溝通順暢」；tester 段改寫後 C 尚未評價 0033）→ 原樣存入；完成後以 service_role 刪除該列（清理） | 承接 R-83 移交的正常寫入覆蓋 |

### §7.3 保留否定方向，拒絕層級改為權限層（4 項）

| 測試 | 檔案／位置／角色 | 目前預期 | 暫停期新預期 | 說明 |
|---|---|---|---|---|
| R-52 | 03-rls-tests.sql:412–421，tester；C5（declined→closed，從未接受）上 A 評 B | PASS：被拒（F-09 `was_accepted` 守衛） | **仍 PASS（拒絕），拒絕層級改為權限層**；註解更新（見 §7 開頭共同規則） | `was_accepted` 防線的覆蓋未消失：由 B07-09c／09d（不受影響，見 §7.4）與 V0.4 驗收承接 |
| R-54 | 03-rls-tests.sql:431–439，tester；非參與者 C 評價 C4 | PASS：被拒 | **仍 PASS（拒絕），拒絕層級改為權限層**；註解同上更新 | 非參與者拒絕的覆蓋由 V0.4 驗收（恢復 RLS 拒絕）再驗 |
| B07-09a | 16-b07-tests.sql:55–75，tester；declined→closed（夾具 C5）再評價 | PASS：被拒，未寫入 | **仍 PASS（拒絕），拒絕層級改為權限層**；註解更新 | 同 R-52 |
| B07-09g | 16-b07-tests.sql:178–210，tester；declined→closed（新對話 0013）再評價 | PASS：被拒，`was_accepted=false`，未寫入 | **仍 PASS（拒絕），拒絕層級改為權限層**；註解更新 | 同 R-52。注意：本測試的 `was_accepted=false` 查核（前半）仍為 RLS／守衛層斷言，不受權限層改變影響 |

### §7.4 完全保留（4 項＋S0 組＋授權組）

| 測試 | 檔案／位置 | 判定與理由 |
|---|---|---|
| R-101 | 10-round6c-tests.sql:221–276，service_role；帶值 INSERT 九張表皆原值存入，reviews 段為 0032 上 A 評 C，自帶 `2020-01-01` | **不變，仍 PASS**。service_role 豁免不受暫停影響；本測試同時是「管理／匯入寫入路徑仍通」的關鍵對照，暫停期間更顯重要。另：R-51-SR 重用其寫入的列（見 §7.2） |
| B07-09c | 16-b07-tests.sql:96–113，tester；INSERT 對話自帶 `was_accepted=true` → 拒絕 | **不變，仍 PASS**。測的是 conversations 寫入守衛，非 reviews INSERT，不受暫停影響 |
| B07-09d | 16-b07-tests.sql:116–135，tester；UPDATE 直接改 `was_accepted` → 拒絕，值不變 | **不變，仍 PASS**。同上 |
| B07-09f | 16-b07-tests.sql:163–175，service_role；寫入 `was_accepted` 不受限 | **不變，仍 PASS**。service_role 豁免不受暫停影響 |
| 06 S0 全組（S0-00～S0-08） | 06-s0-tests.sql；夾具 reviews `dddddddd-0001`（D 評 B，含郵箱）、`dddddddd-0002`（B 評 D）（:56）；匿名化斷言 :223–231（D 被刪後 reviewer 置 NULL、body 已遮罩）、:309–310（刪後無 D 相關 reviews 殘留） | **不受影響，保留**。夾具寫入與匿名化皆走 service_role（INSERT＋UPDATE），INSERT 收回不影響。S0-04（非 service_role 呼叫 `anonymize_user` 被拒，權限層 42501）亦不受影響。注意：06 號檔以 service_role 啟動、檔內 `\c` 切換 tester／service_role；夾具段為 service_role，鏡像（tester）不影響夾具寫入 |
| G-01～G-16 | 05 號檔 G-01～G-09；08 號檔 G-10～G-14；09 號檔 G-15～G-16 | **不受影響，保留**。05 號檔 grep `review` 0 命中；G-12／G-15／G-16 的 messages 授權結論與 reviews 暫停無關。R-85（08 號檔:602–633，SECURITY DEFINER 16 個清單、public 視圖 0）亦不受 F-09 影響——方案 A 不新增函數；若 0013 同檔含 F-14-PAIR 守衛，則 R-85 須更新為 17 個（見 §4.3），該更新屬 F-14-PAIR 部分，不是 F-09 部分 |
| 其他提及 reviews 的測試 | 14-b04-tests.sql B04-11（檔內快照比對 reviews 筆數，前後一致即 PASS；G-19／R-82-SR／R-83-SR 皆帶清理，故不影響） | **不受影響，保留**。14 號檔無 `insert into public.reviews`；09／11／12／13／15 號檔亦同（grep 0 命中） |

### §7.5 影響統計

- 改為暫停期否定測試：R-50、R-53、R-99、B07-09b（4 項）＋拆分改寫中的 reviews 段（R-102、B07-09e 後半）。
- 保留否定方向（拒絕層級改為權限層）：R-52、R-54、B07-09a、B07-09g（4 項）。
- 改寫分流至 service_role 對照：R-51、R-82、R-83（3 項）＋新增 R-51-SR／R-82-SR／R-83-SR。
- 完全保留：R-101、B07-09c／09d／09f、06 S0 全組、G-01～G-16、R-85。
- **沒有任何一項被刪除**；每項改動的上方都須在測試檔註解中寫明「覆蓋移交到哪裡」（V0.4 驗收或 service_role 對照）。

### §7.6 V0.4 驗收保留清單（原預期版本，暫停期間不以原預期執行）

以下測試的**原預期版本**須以註解或獨立清單登記為「V0.4 驗收測試」，暫停期間不以原預期執行、不刪除、不改寫成永久否定測試：

- R-50／R-53 原預期（合法評價可寫入，雙向各一筆）。
- R-51 原預期（重複評價被唯一約束拒絕，以 tester 驗證）。
- R-52 原預期（拒絕來自 RLS／`was_accepted`，而非權限層——V0.4 恢復後須再驗證拒絕層級回到 RLS；驗證方法：`has_table_privilege` 為 true 的前提下寫入仍被拒）。
- R-82／R-83 原預期（tester 寫入遮罩／正常寫入）。
- R-99 原預期（自帶過去日期被覆寫為 `now()`）。
- R-102 原預期（九表皆正常寫入，含 reviews）。
- B07-09b 原預期（accepted→closed 評價成功，已寫入）。
- B07-09e 原預期（合法接受→關閉後評價成功）。
- V0.4 恢復步驟（供實作方參照）：(1) 新 migration `grant insert on public.reviews to authenticated;`（恢復 0007:24 的原狀態）；(2) 移除 `00b-grants.sql` 的測試鏡像收回；(3) 將 G-17（／F09-PAUSE-01）改為預期授權為 true／寫入成功（或改名為恢復驗收測試）；(4) 將本節所列測試恢復原預期並完整回歸（基線 126／整合 307，總數按當時回歸計畫重算）；(5) 恢復後須特別再跑 R-52／B07-09a／B07-09g，確認拒絕回到 RLS 層（`was_accepted` 防線仍在，不是權限層在擋）。

---

## §8 殘留風險

| 編號 | 風險 | 嚴重度 | 說明與緩解 |
|---|---|---|---|
| R-01 | 本地驗證依賴測試鏡像 | 高 | 若實作方只做生產 0013 而漏做 00b 鏡像與 G-17，本地套件將假綠燈。緩解：F09-PAUSE-02（鏡像生效證明）＋ G-17（真實角色探針）雙重防線；部署前檢查項須列入 Stage C／部署前檢查清單 |
| R-02 | 未來 migration 悄悄恢復授權 | 中 | 0007 的 `alter default privileges` 只對未來新建的表生效，不會恢復已存在 reviews 表的權限；真正的風險是有人重跑 `grant … on all tables`（0007:24 模式）。緩解：G-17 常駐每次完整回歸；0013 註解警告（見 §4.1）；保留的 RLS INSERT 政策是第二層——即使權限被誤恢復，寫入仍須通過 `was_accepted`／`closed`／雙方身份三條件，不是完全開放 |
| R-03 | 鏡像位置錯誤導致靜默失效 | 中 | 00-setup.sql 與 00b-grants.sql 皆有 blanket grant；鏡像若寫在 00-setup 或寫在 00b 的 grant 之前，會被隨後的 blanket grant 蓋掉。緩解：§5.3 的位置規定＋F09-PAUSE-02 的 `has_table_privilege('tester', …) = false` 斷言（失效時立即 FAIL，不可繼續） |
| R-04 | 未來評價 RPC／Edge Function 繞過 REVOKE | 中 | 本次 REVOKE 只擋「authenticated 直接 INSERT」。若 V0.4 新增以 SECURITY DEFINER 寫入 reviews 的 RPC，或 Edge Function 以 service_role 寫入評價，將繞過本次暫停（屬設計內的 service_role 路徑，但須另行評估）。緩解：V0.4 新增評價寫入入口時，須重新稽核寫入路徑（本文件 §1 的方法可重用）；在暫停期間不得新增此類入口而不經安全審查 |
| R-05 | postgres／表擁有者／Dashboard SQL Editor 可直接寫入 | 低（預期行為） | REVOKE 與 RLS 皆不擋超級使用者與表擁有者。遠端維運寫入須經批准流程（REMOTE_APPLY.md／ROLLBACK.md），不在 F-09 技術範圍內；本調查不建議為此追加技術控制 |
| R-06 | 42501 訊息本身含結構資訊 | 低 | RLS 拒絕與權限拒絕的原生訊息皆含表名（Postgres 原生訊息），與既有 G-12／G-15 的處理一致：權限層拒絕的案例只斷言「被拒且訊息含 permission denied」，不檢查訊息結構（D014 的訊息結構檢查僅適用守衛拋錯）。前端收到 42501 時不得向使用者顯示原始 SQL 訊息，須轉為通用提示（前端文案屬 V0.4／Stage C 範圍） |
| R-07 | B07-09b 的反序探針失敗原因改變 | 低 | 正常順序下 B07-09b 轉為否定測試（權限拒絕）；反序（baseline-last）下 0096 對話不存在，失敗原因為外鍵缺對話而非權限拒絕。預期 FAIL 項數仍為 6 項（R-27、R-35、R-48、G-01、R-88、B07-09b），但執行方須記錄 B07-09b 的反序失敗原因，不得誤讀為權限探針失效，也不得為使反序變綠而改測試或改實作（D-FINALQA-01 選項 A） |
| R-08 | 0013 與 F-14-PAIR 的綁定風險 | 中 | 單一 0013 同時裝 pair 守衛＋REVOKE：若 pair 守衛的計數規則（P-01，10 項待決策）未定案，0013 即無法定稿，F-09 的 REVOKE 會被連帶拖延。緩解：協調員決定是否拆檔（見 §4.3）；若拆檔，F-09 可先行以獨立 migration 上線，pair 守衛另立編號。**本調查不自行定案拆分與否** |
| R-09 | `has_table_privilege` 無本地使用先例 | 低 | G-17／G-18／F09-PAUSE-02 的主斷言所用的函數在 dbtest 現有 SQL 中無使用先例（見 §6.0）。執行方須實測確認各角色可呼叫；若不可呼叫，改由 service_role 段查詢（預期不變），並登記 fallback，不得刪除該斷言 |
| R-10 | 遠端驗收不能以本地探針代替 | 中 | 本地 tester／authenticated 探針驗的是本地重建庫的授權狀態，不能代替遠端 Data API 驗證。遠端套用後須以 publishable key（authenticated JWT）實際 INSERT 一次，確認 42501，且 SELECT 仍可讀（仿 F-08 遠端驗收模式）。遠端套用與遠端驗收皆待使用者批准，本輪不執行 |

---

## §9 與 P03 的差異／新增發現（獨立再核查的增量）

本調查獨立覆核後，與 `sec07/p03.md` 的結論一致，未發現 P03 的寫入路徑判定有誤。新增／修正之處如下：

1. **rebuild-b07.sh 寫死 000001–000012（§8.4 詳述，見下）**——P03 未提及。本調查覆核三份重建腳本時發現：`rebuild.sh` 與 `rebuild-pg17.sh` 以 glob（`supabase/migrations/*.sql`）套用，會自動含 0013；`finalqa-rebuild.sh` 亦為 glob；唯獨 `rebuild-b07.sh:137-139` 以明確清單 `for n in 000001 … 000012` 套用，**即使 0013 已建檔亦會靜默跳過**。後果：B07 庫與對照庫皆無 REVOKE，G-17 在 B07 庫 FAIL、tester 段在鏡像下 PASS，兩套回歸互相矛盾。
2. **G-17 放置檔案的具體論證（§6.0）**——P03 只說「05 或 08 檔」。本調查定為 05 號檔，並給出四點理由（主題、時序夾具、既有真實角色段與斷言寫法、`\connect` 改寫規則），同時指出 08 號檔亦可行但非首選（08 執行時 R-82／R-83 的對話已建，夾具選擇較多，但 08 的主題是第 6 輪 RLS／守衛，不是授權）。
3. **G-17 故意重用 R-50 同款寫入的設計說明（§6.1）**——P03 只說「對已接受已關閉對話 INSERT」。本調查指出：在 05 號檔執行時，C4 上 A、B 皆已評價，重用 A 評 B 會在「未收權限」時報唯一約束違反（23505）而非成功；故訊息須嚴格檢查 `permission denied`，且 `has_table_privilege` 才是主斷言。執行方不得把「被拒」本身當作 PASS 條件。
4. **G-19／R-51-SR／R-82-SR／R-83-SR 的夾具與清理設計（§6.3、§7.2）**——P03 只定方向。本調查給出具體夾具選擇：R-51-SR 重用 R-101 已寫入的 0032／A 列；R-82-SR／R-83-SR 重用 0040／0033 對話（tester 段改寫後 B／C 尚未評價，無唯一約束衝突）；G-19 自包含探針對話＋清理步驟；三者皆規定清理後筆數不變。
5. **R-102 拆分的實作要點（§7.1）**——reviews 的 INSERT 嘗試須置於獨立 BEGIN／EXCEPTION 子塊，不得讓 42501 中斷整個 DO 區塊、拖垮其餘八表的斷言。
6. **命名對照（§6.6）**——SEC-07 §6.2 的 F09-PAUSE-01（單項三段斷言）與本文件的 G-17～G-20（四項探針）的對應關係已登記，避免執行方重複計數。

---

## §10 執行方檢查清單（實作前須逐項確認，本調查不執行）

1. 以 `git ls-remote` 核對分支 HEAD 是否仍為 `00515f78`；若已變動，本文件引用的行號須重新核對。
2. 決定 0013 載體：單一合併檔（含 F-14-PAIR 守衛）或拆檔（F-09 另立編號）。拆檔須同步更新套用清單、dry-run 預期檔數、回滾手冊與物件計數登記。
3. 修復 `rebuild-b07.sh` 的 migration 迴圈：B07 庫須套用 0013，對照庫須維持 0001–0012（不套 0013）。`build_db()` 為兩庫共用函數，迴圈不得無差別加 `000013`——須以參數或分流處理，否則對照失去意義。修復後須以 `git hash-object` 核對兩庫的 migration 清單。
4. 實作 0013（REVOKE 草稿見 §4.1）＋ 00b 鏡像（§5.3）＋ G-17～G-20／F09-PAUSE-02／R-51-SR／R-82-SR／R-83-SR（§6、§7.2）＋ §7 的 17 項改寫（每項附註解說明覆蓋移交）。
5. 實測確認 `has_table_privilege` 在 authenticated／anon／tester 段可呼叫（見 §6.0、R-09）；若否，改由 service_role 段查詢並登記。
6. 單套件本地試跑（05、08、10、16）後跑完整回歸三輪（標準、重複、反序），目標按回歸計畫重算（SEC-07 §10.2 的 317 項為 G-17～G-20 已計入、B07-14f～14j 已計入的版本；R-51-SR／R-82-SR／R-83-SR／F09-PAUSE-02 是否計入總數，須由執行方與協調員確認）。
7. 反序探針：確認 baseline-last 仍為 6 項 FAIL（R-27、R-35、R-48、G-01、R-88、B07-09b），並記錄 B07-09b 的反序失敗原因為外鍵缺對話（見 R-07）。
8. 物件計數比對：以最終全量重建實測為準（僅 F-09：40／60／16 不變；合併 0013：41／61／17）。
9. 遠端驗收（待批准後，另行執行）：以真實 authenticated JWT 經 Data API INSERT 一次，確認 42501，且 SELECT 仍可讀（見 R-10）。
10. 文件登記：TEST_PLAN.md（G-17～G-20、F09-PAUSE-02、R-51-SR／R-82-SR／R-83-SR、V0.4 驗收清單）、DECISIONS.md（F-09 實作狀態仍為「待批准實作」直至用戶批准執行）、HANDOFF.md／CHANGELOG.md 按 AGENTS.md 規則更新。

---

## 附錄：核查範圍與限制

- 已讀檔案：0004（全文）、0007（全文）、0005（全文）、0008 相關段落（:54–68、:110–195、:237–356）、0009 相關段落（:448–585、:699–716）、0010 相關段落（:120–270）、0003 的 `was_accepted` 相關段落（:204、:245–279）、0001／0002／0006／0011／0012 的 reviews grep（皆 0 命中）、全部 SECURITY DEFINER 函數（函數頭解析，17 個定義／16 個 distinct 名稱）、03（R-50–R-54）、05（G-01–G-09）、06（S0 夾具與斷言）、08（R-82／R-83／R-85／G-10–G-14）、09（G-15／G-16）、10（R-99／R-101／R-102）、16（B07-09a–09g）、00-setup／00b-grants／02a-users／02b-fixtures、四份重建腳本、SEC-07 IMPACT §5／§10 與 sec07/p03.md 全文、`branch/index.html` 的 reviews 用途 grep、Edge Function `delete-account` 的 reviews grep（0 命中）。
- 未核查：遠端 Supabase 專案實際狀態（唯讀本地分析；migration 0001–0012 已建未套用）；`dbtest/stage-b/` 下的工作複本（與正式目錄同源，未逐一比對，以 `supabase/migrations/` 與 `dbtest/*.sql` 為準）；Realtime publication 的遠端設定（migration 無相關設定）。
- 本文件為唯讀分析，未執行任何測試；§6、§7 的新預期為靜態推導（基於權限／RLS／觸發器語義與測試檔結構），實作後須以完整回歸實測驗證。未執行的測試一律不得標記 PASS。

-- 04-s0-l6-retention-dryrun.sql — S0-L6 保留期限 dry-run 測試草稿
-- 狀態：DRAFT（2026-12-02，未執行）。前置：S0-L6 清理機制已實作（階段 B；方案 A Edge Function＋外部免費 cron，或方案 B 管理員手動執行——見 STAGE-B-PREP.md §1.3）。
-- 對象：清理前 dry-run 輸出格式、例外記錄檢查、誤刪防護。
-- 注意：本檔全部查詢皆為唯讀 SELECT（dry-run），不執行 DELETE；正式清理前須先 pg_dump 備份（見 ROLLBACK.md）。
-- 期限：一般安全日誌保留 90 天；例外保留須有理由、覆核日期、解除條件（見 STAGE-B-PREP.md §1.1）。
-- 執行環境：本機測試庫（先以複製資料完整跑一次 dry-run＋執行＋還原演練）或 Dashboard SQL Editor（唯讀部分）。

-- ============ 案例 D-B01：dry-run 輸出格式 ============
-- 步驟：執行 dry-run（以下為範本查詢，實際欄位名以階段 B 實作的例外記錄存放位置為準——見 STAGE-B-PREP.md §6 待確認事項 5）。
-- 預期輸出格式固定：表名、將刪筆數、例外保留筆數、日期範圍；管理員可直接核對。
-- 將刪除的一般稽核紀錄（建立已逾 90 天、且無例外保留）：
-- select 'audit_log' as tbl, count(*) as to_delete,
--        min(created_at) as oldest, max(created_at) as newest
--   from public.audit_log
--   where created_at < now() - interval '90 days'
--     and id not in (select log_id from public.retention_exceptions);  -- 例外記錄表名／欄位名以實作定案為準
--     預期：輸出 1 列，含將刪筆數與日期範圍；筆數須與實際執行結果一致（同條件重跑，筆數差為零）。

-- ============ 案例 D-B02：例外記錄檢查 ============
-- 步驟：列出全部例外保留記錄，檢查三項是否齊全（理由、覆核日期、解除條件）。
-- select id, reason, review_due_at, release_condition from public.retention_exceptions order by review_due_at;
--     預期：每一筆例外保留皆有理由、覆核日期、解除條件；缺任一項者，dry-run 將其列為「應清理」而非例外。
-- 缺項例外應被清理（dry-run 須將其計入將刪筆數，而非例外保留筆數）：
-- select count(*) as incomplete_exceptions from public.retention_exceptions
--   where reason is null or review_due_at is null or release_condition is null;
--     預期：dry-run 將此筆數計入「應清理」；正式執行前管理員須先補齊或確認刪除。
-- 覆核日期已過、未覆核的例外：
-- select count(*) as overdue_exceptions from public.retention_exceptions
--   where review_due_at < now() and release_condition is not null;
--     預期：dry-run 將其標示為「覆核逾期」，管理員須在覆核日前決定續留或刪除，不得靜默續留。

-- ============ 案例 D-B03：誤刪防護——清理條件未命中業務資料 ============
-- 步驟：dry-run 前後比對業務表筆數（以下為抽查範本，實際表名以清理範圍為準）。
-- select 'posts' as tbl, count(*) from public.posts
-- union all select 'conversations', count(*) from public.conversations
-- union all select 'user_favorites', count(*) from public.user_favorites
-- union all select 'messages', count(*) from public.messages;
--     預期：清理前後筆數不變（90 天清理只影響安全日誌，不影響業務資料、備份或依法保存的記錄）。
-- 步驟：確認備份不受影響（備份檔內的舊日誌不因 90 天清理而追溯刪除——以 ROLLBACK.md 備份策略為準，dry-run 不碰備份）。

-- ============ 案例 D-B04：dry-run 與實際執行一致 ============
-- 步驟：
--  1. 先跑 dry-run，記錄將刪筆數（按表分組）。
--  2. 執行正式清理（方案 A 自動執行或方案 B 手動執行；執行前已備份）。
--  3. 再跑一次同條件 dry-run，預期：將刪筆數為 0（已清理乾淨）；例外保留筆數不變。
--  4. 比對執行前 dry-run 筆數與實際刪除筆數，預期：差為零。

-- 驗收標準：D-B01～D-B04 全部符合預期，才算通過；dry-run 與實際執行筆數不一致、例外記錄缺項卻被當作例外保留、或業務表筆數在清理後改變，皆視為不通過，停下處理。

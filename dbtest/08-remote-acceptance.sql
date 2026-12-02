-- 08-remote-acceptance.sql — 遠端套用後驗收腳本（草稿）
-- 狀態：DRAFT（2026-12-02 夜間任務準備）。待遠端 migration 0001–0008 套用後、在 chasing-dev 上執行。
-- 第 1 部分可在 Dashboard SQL Editor 以 postgres 身份執行（唯讀 SELECT，不寫入）。
-- 第 2 部分須以兩個測試帳號的 JWT 經 PostgREST 呼叫（SQL Editor 的 postgres 身份會繞過 RLS，
--   不能用來驗證 RLS）；以下只列 curl 範本與預期結果，執行時把 <JWT_A>／<JWT_B> 換成測試帳號登入後取得的 access_token。
-- 測試帳號用專用測試郵箱，絕不用真實使用者資料；測試完成後走 A02 刪除流程刪掉測試帳號。
-- 預期數字（與 ROLLBACK.md 第 0／5.1 節一致）：public 表 14、RLS 全開 14、public 政策 28、storage.objects 政策 4、
--   觸發器 17（public 16＋auth 1）、函數 11、索引 18、外鍵 25。

-- ============ 第 1 部分：物件清單核對（唯讀，SQL Editor 可執行） ============

-- 1. public 表（預期 14 張）
select tablename from pg_tables where schemaname = 'public' order by 1;

-- 2. RLS 已啟用（預期 14 張皆為 true）
select tablename, rowsecurity from pg_tables where schemaname = 'public' order by 1;

-- 3. 政策數量（預期 public 28 條；另 storage.objects 上 4 條）
select count(*) as public_policies from pg_policies where schemaname = 'public';
select policyname from pg_policies where schemaname = 'storage' and tablename = 'objects' order by 1;

-- 4. 觸發器（預期 public schema 16 個）與函數（預期 11 個）
select count(*) as public_triggers from information_schema.triggers where trigger_schema = 'public';
select proname from pg_proc p join pg_namespace n on n.oid = p.pronamespace
  where n.nspname = 'public' and (p.proname like 'guard_%' or p.proname in
  ('handle_new_user','is_admin','set_updated_at','anonymize_user','redact_pii')) order by 1;

-- 5. CLI migration 歷史（用 CLI db push 執行時應有 8 條；用 Dashboard SQL Editor 逐檔執行時此表為空，屬正常）
select version from supabase_migrations.schema_migrations order by version;

-- 6. Storage bucket（預期有 avatars，公開）
select id, public from storage.buckets;

-- 7. 外鍵（預期 25 個，全部 on delete restrict）
select count(*) as fks from information_schema.table_constraints
  where constraint_schema = 'public' and constraint_type = 'FOREIGN KEY';

-- ============ 第 2 部分：雙帳號越權測試（curl 範本，換 JWT 後執行） ============
-- 專案 URL：https://arzmicnoslhdjmhpfjqk.supabase.co
-- Publishable key（公開金鑰）：sb_publishable_2c4bJFdhxApyIerjejRJHA_5JKnwi2-
-- 前置：測試帳號 A 與 B 已註冊並登入，取得 <JWT_A>／<JWT_B>；A 已建立一則收藏／對話／個人行程。

-- 2a. B 讀 A 的收藏（預期：空陣列 []，不是 A 的資料）
-- curl -s "https://arzmicnoslhdjmhpfjqk.supabase.co/rest/v1/user_favorites?select=*" \
--   -H "apikey: sb_publishable_2c4bJFdhxApyIerjejRJHA_5JKnwi2-" -H "Authorization: Bearer <JWT_B>"

-- 2b. B 讀 A 的對話（預期：空陣列 []）
-- curl -s "https://arzmicnoslhdjmhpfjqk.supabase.co/rest/v1/conversations?select=*" \
--   -H "apikey: sb_publishable_2c4bJFdhxApyIerjejRJHA_5JKnwi2-" -H "Authorization: Bearer <JWT_B>"

-- 2c. 訪客（無 JWT，只帶 apikey）寫入帖子（預期：403／permission denied）
-- curl -s -X POST "https://arzmicnoslhdjmhpfjqk.supabase.co/rest/v1/posts" \
--   -H "apikey: sb_publishable_2c4bJFdhxApyIerjejRJHA_5JKnwi2-" -H "Content-Type: application/json" \
--   -d '{"title":"test","content":"test"}'

-- 2d. A 把自己的帖子狀態改為 published（預期：被拒；狀態只能由守衛／流程變更）
-- curl -s -X PATCH "https://arzmicnoslhdjmhpfjqk.supabase.co/rest/v1/posts?id=eq.<POST_ID>" \
--   -H "apikey: sb_publishable_2c4bJFdhxApyIerjejRJHA_5JKnwi2-" -H "Authorization: Bearer <JWT_A>" \
--   -H "Content-Type: application/json" -d '{"status":"published"}'

-- 2e. 訪客讀已發布帖子（預期：200，只看到已發布的帖子）
-- curl -s "https://arzmicnoslhdjmhpfjqk.supabase.co/rest/v1/posts?select=id,title&status=eq.published" \
--   -H "apikey: sb_publishable_2c4bJFdhxApyIerjejRJHA_5JKnwi2-"

-- 2f. 訪客讀舉報佇列（預期：空陣列 [] 或 403）
-- curl -s "https://arzmicnoslhdjmhpfjqk.supabase.co/rest/v1/reports?select=*" \
--   -H "apikey: sb_publishable_2c4bJFdhxApyIerjejRJHA_5JKnwi2-"

-- 驗收標準：以上 6 項全部符合預期，且第 1 部分數字全數一致，才算通過；
-- 任一項不通過即視為驗收未完成，回到對應階段處理，不要標記為完成。

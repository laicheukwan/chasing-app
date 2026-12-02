-- 01-s0-l5-delete-retry.sql — S0-L5 帳號刪除失敗重試測試草稿
-- 狀態：DRAFT（2026-12-02，未執行）。前置：遠端 0001–0008 已套用；delete-account Edge Function 已部署。
-- 對象：S0-L5 冪等可重試流程；F-12 情境；T-S0-02 必須覆蓋本檔全部案例。
-- 測試帳號：專用測試郵箱建立的測試帳號（絕不用真實使用者資料）；<JWT_TEST> 於執行時換成測試帳號登入後取得的 access_token。
-- 注意：本檔含 Edge Function 呼叫的 curl 範本（須在終端機執行，非 SQL）；SQL 部分為唯讀檢查（Dashboard SQL Editor 以 postgres 身份執行）。
-- 專案 URL：https://arzmicnoslhdjmhpfjqk.supabase.co
-- publishable key（公開金鑰）：sb_publishable_2c4bJFdhxApyIerjejRJHA_5JKnwi2-

-- ============ 案例 R-B01：anonymize 後刪 Auth 失敗 → 重試 → 成功（冪等） ============
-- 步驟：
--  1. 測試帳號登入，取得 <JWT_TEST>；確認 profiles 列存在。
--  2. 呼叫 delete-account Edge Function（須先完成身份再驗證；呼叫方式見 A02-EDGE-FUNCTION.md §2.1）。
--     預期：第一次呼叫若在刪 Auth 步驟失敗，回 AUTH_DELETE_FAILED，前端顯示「請聯絡管理員」。
--  3. 確認半完成狀態：profiles 列已刪（anonymize 已執行），auth.users 列仍在。
--     （以下為唯讀檢查，<TEST_USER_ID> 換成測試帳號 UUID）
-- select count(*) as profiles_gone from public.profiles where id = '<TEST_USER_ID>';  -- 預期 0
-- select count(*) as auth_still_there from auth.users where id = '<TEST_USER_ID>';   -- 預期 1
--  4. 按 A02-EDGE-FUNCTION.md §2.6 手冊清理殘留參照（若有），再重呼叫 delete-account。
--     預期：anonymize 回「已匿名化」視為成功、繼續刪 Auth；第二次呼叫回成功；不得重跑 anonymize（重跑應被守衛拒絕，屬預期）。
--  5. 確認 auth.users 列已刪。
-- select count(*) as auth_gone from auth.users where id = '<TEST_USER_ID>';  -- 預期 0

-- ============ 案例 R-B02：F-12 情境——anonymize 後、刪 Auth 前有新寫入 ============
-- 步驟：
--  1. 測試帳號登入，取得 <JWT_TEST>。
--  2. 呼叫 delete-account（Edge Function 須在呼叫 anonymize 前撤銷該用戶 session／refresh token）。
--  3. 以已被撤銷的 <JWT_TEST> 嘗試寫入（例如新增一則收藏），預期被拒（401／403）。
-- curl 範本（預期：401／403，不是 201）：
-- curl -s -X POST "https://arzmicnoslhdjmhpfjqk.supabase.co/rest/v1/user_favorites" \
--   -H "apikey: sb_publishable_2c4bJFdhxApyIerjejRJHA_5JKnwi2-" -H "Authorization: Bearer <JWT_TEST>" \
--   -H "Content-Type: application/json" -d '{"event_id":"ive-aaa-1205"}'
--  4. 若人工模擬殘留參照使刪 Auth 失敗（例如以 service_role 在 anonymize 前寫入一則指向該帳號的 posts 列，再執行刪除）：
--     預期：刪 Auth 回 AUTH_DELETE_FAILED；按 §2.6 手冊清理殘留參照後重呼叫刪除成功；全程不重跑 anonymize。
--  5. 殘留參照唯讀檢查（執行前須先以 service_role 建立模擬殘留列；檢查完須清理乾淨）：
-- select 'posts' as tbl, count(*) from public.posts where author_id = '<TEST_USER_ID>'
-- union all select 'messages', count(*) from public.messages where sender_id = '<TEST_USER_ID>'
-- union all select 'claim_codes', count(*) from public.claim_codes where claimer_id = '<TEST_USER_ID>' and status = 'pending';
--     預期：清理後全部為 0，刪 Auth 才能成功。

-- ============ 案例 R-B03：半完成狀態登入行為 ============
-- 步驟：
--  1. 製造半完成狀態：anonymize 已執行、Auth 帳號仍在（例如 R-B01 步驟 2 失敗後、重試前）。
--  2. 以該帳號重新登入（密碼不變），預期：可登入（Auth 帳號仍在），但看不到個人資料（profiles 列已刪，handle_new_user 不會重建 profile）。
--  3. 登入後嘗試讀取自己的收藏／關注，預期：空（私人表已硬刪）。
--  4. 公開內容顯示：該帳號已發布的帖子／對話顯示為「已刪除的使用者」，不是原暱稱。
-- select author_id, anonymized_at from public.posts where author_id is null and anonymized_at is not null limit 5;
--     預期：保留列的 author_id 為 NULL、anonymized_at 非空（以實際測試帳號的保留列為準）。

-- ============ 案例 R-B04：並行刪除請求 ============
-- 步驟：同一測試帳號同時發起兩次 delete-account 呼叫。
-- 預期：第一次執行，第二次回 DELETION_IN_PROGRESS（或等效的「刪除進行中」錯誤）；最終只刪一次帳號，不重複破壞已處理資料。

-- ============ 案例 R-B05：重複刪除（帳號已刪後再呼叫） ============
-- 步驟：帳號已刪除後，再以同一帳號身份呼叫 delete-account（或以已失效 JWT 呼叫）。
-- 預期：401（JWT 已失效）或明確的「帳號已刪除」錯誤；不得建立新的刪除狀態記錄、不得誤刪他人資料。

-- 驗收標準：R-B01～R-B05 全部符合預期，才算通過；任一項不通過即視為驗收未完成，回到對應階段處理，不要標記為完成。

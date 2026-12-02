-- 03-s0-l3-audit-pseudonym.sql — S0-L3 假名化 Audit Log 驗證測試草稿
-- 狀態：DRAFT（2026-12-02，未執行）。前置：遠端 0001–0008 已套用；S0-L3 假名化實作已落地（階段 B）。
-- 對象：普通使用者讀取拒絕、跨帳號越權拒絕、刪除後 UUID 關聯檢查。
-- 測試帳號：專用測試郵箱建立的測試帳號 A、B（絕不用真實使用者資料）；<JWT_A>／<JWT_B> 於執行時換成測試帳號登入後取得的 access_token。
-- 注意：本檔不寫金鑰、不含真實憑證；假名化識別碼的格式與驗證方式以階段 B 實作定案為準（見 STAGE-B-PREP.md §6 待確認事項 1）。
-- 專案 URL：https://arzmicnoslhdjmhpfjqk.supabase.co
-- publishable key（公開金鑰）：sb_publishable_2c4bJFdhxApyIerjejRJHA_5JKnwi2-

-- ============ 案例 P-B01：普通使用者無法讀取完整 Audit Log ============
-- 步驟：以測試帳號 A 的 JWT 經 Data API 讀取 audit_log，預期：空陣列 [] 或 403（不是 A 的紀錄、不是全部紀錄）。
-- curl -s "https://arzmicnoslhdjmhpfjqk.supabase.co/rest/v1/audit_log?select=*" \
--   -H "apikey: sb_publishable_2c4bJFdhxApyIerjejRJHA_5JKnwi2-" -H "Authorization: Bearer <JWT_A>"
-- 步驟：以訪客身份（無 JWT，只帶 apikey）讀取 audit_log，預期：空陣列 [] 或 403。
-- curl -s "https://arzmicnoslhdjmhpfjqk.supabase.co/rest/v1/audit_log?select=*" \
--   -H "apikey: sb_publishable_2c4bJFdhxApyIerjejRJHA_5JKnwi2-"

-- ============ 案例 P-B02：跨帳號無法越權 ============
-- 步驟：
--  1. 測試帳號 A 執行一項會寫 audit_log 的操作（例如刪除一則自己的帖子草稿，或由管理員代 A 執行一項稽核操作——方式由階段 B 定案）。
--  2. 以測試帳號 B 的 JWT 查詢 audit_log 中與 A 有關的紀錄（例如以 A 的假名化識別碼為條件，若 B 已知該識別碼），預期：空陣列 [] 或 403。
-- curl -s "https://arzmicnoslhdjmhpfjqk.supabase.co/rest/v1/audit_log?select=*&actor_id=eq.<PSEUDONYM_A>" \
--   -H "apikey: sb_publishable_2c4bJFdhxApyIerjejRJHA_5JKnwi2-" -H "Authorization: Bearer <JWT_B>"
--  3. 以 B 的 JWT 嘗試寫入 audit_log（INSERT），預期：被拒（audit_log 只寫不改，普通使用者不可寫入）。
-- curl -s -X POST "https://arzmicnoslhdjmhpfjqk.supabase.co/rest/v1/audit_log" \
--   -H "apikey: sb_publishable_2c4bJFdhxApyIerjejRJHA_5JKnwi2-" -H "Authorization: Bearer <JWT_B>" \
--   -H "Content-Type: application/json" -d '{"action":"test","target_type":"test"}'

-- ============ 案例 P-B03：帳號刪除後不存在不必要的直接 UUID 關聯 ============
-- 步驟：
--  1. 測試帳號 A 執行若干操作（產生 audit_log 紀錄），再走 delete-account 刪除 A 的帳號。
--  2. 以管理員／service_role 身份唯讀抽查 A 的 audit_log 紀錄（Dashboard SQL Editor，postgres 身份；<TEST_USER_ID> 換成 A 的 UUID）：
-- select count(*) as raw_uuid_left from public.audit_log
--   where actor_id::text = '<TEST_USER_ID>' or target_id::text = '<TEST_USER_ID>';
--     預期：0（原始 UUID 已改寫為假名化識別碼，無殘留直接關聯）。
-- select actor_id, target_id, action, created_at from public.audit_log
--   where action = 'account_deleted' order by created_at desc limit 5;
--     預期：account_deleted 紀錄的 actor_id／target_id 為假名化識別碼（格式由階段 B 定案），不是原始 UUID。
--  3. 預期：同一使用者在不同紀錄中的假名化識別碼一致（稽核鏈可追溯）；假名化識別碼不可由無金鑰雜湊反推（檢查：識別碼不是 SHA-256（UUID）等簡單雜湊——驗證方式由階段 B 實作時定案，不得在測試檔中寫入金鑰）。

-- ============ 案例 P-B04：假名化紀錄不含敏感內容 ============
-- 步驟：以管理員／service_role 身份唯讀抽查 audit_log 近期紀錄，確認無密碼、Token、完整聯絡方式、無必要的原始訊息。
-- select action, target_type from public.audit_log order by created_at desc limit 20;
--     預期：動作與對象類型皆為必要欄位；抽查紀錄內容（以實際欄位為準）無密碼、Token、完整郵箱或手機。

-- 驗收標準：P-B01～P-B04 全部符合預期，才算通過；普通使用者可讀取完整 Audit Log 或跨帳號越權成功，視為 P0 缺陷，立即停下處理。
-- 誠實表述：假名化資料仍可能屬於個人資料，不得宣稱已完全匿名；對外說明須寫為「假名化處理」。

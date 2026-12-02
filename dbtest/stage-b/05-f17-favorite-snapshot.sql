-- 05-f17-favorite-snapshot.sql — F-17 收藏快照測試草稿
-- 狀態：DRAFT（2026-12-02，未執行）。前置：migration 0009 快照欄位已套用（階段 B，見 STAGE-B-PREP.md §2.5）；遠端 0001–0008 已套用。
-- 對象：快照欄位讀取、舊快照不誤顯示為最新、快照欄位不可由使用者改寫。
-- 測試帳號：專用測試郵箱建立的測試帳號 A、B（絕不用真實使用者資料）；<JWT_A>／<JWT_B> 於執行時換成測試帳號登入後取得的 access_token。
-- 注意：本檔查詢的快照欄位（snapshot_title 等）須待 0009 套用後才存在；0009 未套用前執行本檔會報錯，屬預期（前置條件未滿足）。
-- 活動範例：以 events.json 實際活動為準（例如 id 'ive-aaa-1205' 高雄 AAA；id 'ive-pubg-1202' PUBG 聽歌會），執行時以當時 events.json 內的活動 id 為準。

-- ============ 案例 F-B01：快照欄位讀取（擁有者可讀） ============
-- 步驟：
--  1. 測試帳號 A 收藏一則活動（例如 event_id 'ive-aaa-1205'），收藏時快照欄位由伺服器端／同步流程寫入（寫入方式由階段 B 實作時定案）。
--  2. 以 A 的 JWT 經 Data API 讀取自己的收藏，預期：回傳列含快照欄位（snapshot_title、snapshot_star、snapshot_starts_at／snapshot_date_text、snapshot_location、snapshot_city、snapshot_address、snapshot_source_url、snapshot_tags、snapshot_taken_at、snapshot_status）。
-- curl -s "https://arzmicnoslhdjmhpfjqk.supabase.co/rest/v1/user_favorites?select=*" \
--   -H "apikey: sb_publishable_2c4bJFdhxApyIerjejRJHA_5JKnwi2-" -H "Authorization: Bearer <JWT_A>"
--  3. 唯讀檢查（Dashboard SQL Editor，postgres 身份；<TEST_USER_ID> 換成 A 的 UUID）：
-- select event_id, snapshot_title, snapshot_star, snapshot_date_text, snapshot_location, snapshot_status, snapshot_taken_at
--   from public.user_favorites where user_id = '<TEST_USER_ID>';
--     預期：快照欄位皆有值（snapshot_starts_at 可為 NULL，僅當 time 為「未公布」時）；snapshot_taken_at 為收藏當下時間；snapshot_status 為 'active'。

-- ============ 案例 F-B02：活動從 events.json 移除後，快照仍可查看 ============
-- 步驟：
--  1. 測試帳號 A 收藏一則活動；隨後該活動從 events.json 移除（測試環境模擬：以測試用的 events.json 副本移除該活動，或由抓取流程標記 snapshot_status 為 'removed'——模擬方式由階段 B 定案）。
--  2. 以 A 的 JWT 讀取收藏，預期：收藏列仍在，快照欄位仍可讀；顯示規則為「此活動已從行程列表移除，以下為你收藏時的紀錄」（見 STAGE-B-PREP.md §2.3）。
--  3. 唯讀檢查：
-- select event_id, snapshot_status from public.user_favorites where user_id = '<TEST_USER_ID>' and event_id = '<REMOVED_EVENT_ID>';
--     預期：snapshot_status 為 'removed'；snapshot_title 等歷史快照欄位值不變（不被清空、不被改寫為最新值）。

-- ============ 案例 F-B03：舊快照不誤顯示為有效最新資訊 ============
-- 步驟：
--  1. 活動取消：測試帳號 A 收藏的活動被官方取消（snapshot_status 更新為 'cancelled'）。
--     預期：收藏列表顯示「已取消」、灰化，不提供「前往」導引；不得將舊快照顯示為可前往的有效行程。
--  2. 時間變更：活動時間變更（snapshot_status 更新為 'changed'）。
--     預期：列表顯示最新時間＋「原定時間」對照；快照的 snapshot_date_text（原時間原文）仍保留，不被覆蓋。
--  3. 唯讀檢查（以實際測試活動 id 為準）：
-- select event_id, snapshot_status, snapshot_date_text from public.user_favorites
--   where user_id = '<TEST_USER_ID>' and snapshot_status in ('cancelled','changed','removed');
--     預期：狀態與快照原文一致；無任何一列把舊快照當作有效最新資訊（檢查方式：前端顯示邏輯須按 snapshot_status 分支，見 STAGE-B-PREP.md §2.3）。

-- ============ 案例 F-B04：快照欄位不可由使用者改寫 ============
-- 步驟：以測試帳號 A 的 JWT 嘗試 UPDATE 自己收藏列的快照欄位（例如把 snapshot_title 改成任意文字），預期：被拒（RLS with check 或觸發器守衛明確拒絕，風格沿用 D014，不靜默還原）。
-- curl -s -X PATCH "https://arzmicnoslhdjmhpfjqk.supabase.co/rest/v1/user_favorites?user_id=eq.<TEST_USER_ID>&event_id=eq.<EVENT_ID>" \
--   -H "apikey: sb_publishable_2c4bJFdhxApyIerjejRJHA_5JKnwi2-" -H "Authorization: Bearer <JWT_A>" \
--   -H "Content-Type: application/json" -d '{"snapshot_title":"forged title"}'
-- 步驟：以測試帳號 B 的 JWT 讀取 A 的收藏（含快照），預期：空陣列 []（收藏及快照預設僅擁有者可讀取）。

-- ============ 案例 F-B05：回填規則檢查（0009 套用後） ============
-- 步驟：0009 套用後，檢查套用前已存在的收藏列是否已按回填規則處理。
-- select event_id, snapshot_status, snapshot_taken_at from public.user_favorites where snapshot_taken_at is null;
--     預期：0（snapshot_taken_at 已回填，預設 now()）；找得到活動者快照欄位有值，找不到者 snapshot_status 為 'removed'、其餘快照欄位可為 NULL。
-- select count(*) as removed_backfilled from public.user_favorites where snapshot_status = 'removed' and snapshot_title is null;
--     預期：此數即為套用前已收藏、但 events.json 已無該活動的列數（以實際資料為準，執行時記錄實際數字，不得預設為 0）。

-- 驗收標準：F-B01～F-B05 全部符合預期，才算通過；舊快照被誤顯示為有效最新資訊、或快照欄位可由使用者改寫，視為不通過，停下處理。

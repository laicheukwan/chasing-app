-- ============================================================
-- CHASING V0.2 / A01 後端基礎設施
-- 0007：顯式授權（API 角色權限）
-- 來源：chasing-dev 專案設定「自動授予 API 權限：關閉」
-- 背景：0001–0006 未含任何 GRANT。Supabase 專案若關閉自動授權，
-- PostgREST 的 anon／authenticated 角色對新表沒有任何權限——
-- RLS 政策再正確，請求也會在權限層被拒（42501 insufficient_privilege），
-- 前端看到的是 403 而非 RLS 的空結果。
-- 本檔補上 Supabase 預設自動授權會給的權限；行級存取仍由 RLS 政策決定。
-- 授權模型：寬授權＋RLS 把關（Supabase 預設模型）。
--   anon：僅 SELECT（公開讀取靠 RLS 過濾；匿名寫入在權限層即被拒）。
--   authenticated／service_role：完整 CRUD（寫入仍須通過 RLS 政策與守衛觸發器）。
--   函數 EXECUTE：auth.uid()／auth.jwt() 在政策內被呼叫，查詢角色必須有執行權。
-- 注意：service_role 另有 BYPASSRLS，本檔的授權對它只是補齊表級權限。
-- ============================================================

-- schema 用量
grant usage on schema public to anon, authenticated, service_role;
grant usage on schema auth to anon, authenticated, service_role;
grant usage on schema storage to anon, authenticated, service_role;

-- public schema 全部表：匿名僅讀，登入者與服務端可寫
grant select on all tables in schema public to anon;
grant select, insert, update, delete on all tables in schema public to authenticated, service_role;

-- storage 表：同上（頭像公開可讀、自己的資料夾可寫，皆由 RLS 再把關）
grant select on all tables in schema storage to anon;
grant select, insert, update, delete on all tables in schema storage to authenticated, service_role;

-- 序列（目前皆為 uuid、尚無序列；先授權，後續表若用序列不需再補檔）
grant usage, select on all sequences in schema public to anon, authenticated, service_role;
grant usage, select on all sequences in schema storage to anon, authenticated, service_role;

-- 函數執行權（auth.uid()／auth.jwt() 在 RLS 政策內被呼叫）
grant execute on all functions in schema public to anon, authenticated, service_role;
grant execute on all functions in schema auth to anon, authenticated, service_role;
grant execute on all functions in schema storage to anon, authenticated, service_role;

-- 未來新建的表／序列／函數：預設授權（避免下次新增 migration 又漏授權）
alter default privileges in schema public
  grant select on tables to anon;
alter default privileges in schema public
  grant select, insert, update, delete on tables to authenticated, service_role;
alter default privileges in schema public
  grant usage, select on sequences to anon, authenticated, service_role;
alter default privileges in schema public
  grant execute on functions to anon, authenticated, service_role;
alter default privileges in schema storage
  grant select on tables to anon;
alter default privileges in schema storage
  grant select, insert, update, delete on tables to authenticated, service_role;
alter default privileges in schema storage
  grant usage, select on sequences to anon, authenticated, service_role;
alter default privileges in schema storage
  grant execute on functions to anon, authenticated, service_role;

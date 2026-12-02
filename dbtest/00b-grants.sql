-- CHASING V0.2 本地測試環境：權限授予（必須在 migration 套用後執行，
-- 因為 grant on all tables 只覆蓋執行當下已存在的表）
-- 對應 Supabase 專案建立時預設授予 anon/authenticated/service_role 的權限。
grant usage on schema public to tester, service_role;
grant select, insert, update, delete on all tables in schema public to tester, service_role;
grant usage on schema storage to tester, service_role;
grant select, insert, update, delete on all tables in schema storage to tester, service_role;
grant usage on schema auth to tester, service_role;

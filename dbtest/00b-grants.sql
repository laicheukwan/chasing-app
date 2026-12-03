-- CHASING V0.2 本地測試環境：權限授予（必須在 migration 套用後執行，
-- 因為 grant on all tables 只覆蓋執行當下已存在的表）
-- 對應 Supabase 專案建立時預設授予 anon/authenticated/service_role 的權限。
grant usage on schema public to tester, service_role;
grant select, insert, update, delete on all tables in schema public to tester, service_role;
grant usage on schema storage to tester, service_role;
grant select, insert, update, delete on all tables in schema storage to tester, service_role;
grant usage on schema auth to tester, service_role;

-- F-09 鏡像（測試側，不動生產邏輯）：鏡像生產 0013 對 authenticated
-- 收回 reviews INSERT。tester 為 authenticated 的本地替身；若無此句，
-- tester 段的 reviews INSERT 仍會成功，暫停期否定測試將假 PASS。
-- 位置只能是本檔 blanket grant 之後（寫在 00-setup 會被本檔的 blanket
-- grant 蓋掉；寫在本檔 grant 之前亦同樣失效）。只收 INSERT；
-- SELECT／UPDATE／DELETE 授權不動（tester 段的否定測試須以 SELECT 查核
-- 「未寫入」；S0 匿名化夾具與 service_role 段不受影響）。
-- 鏡像生效證明：F09-PAUSE-02（05 號檔）。V0.4 恢復授權時同步移除本句。
revoke insert on public.reviews from tester;

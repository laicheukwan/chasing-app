-- CHASING V0.2 階段 B — SEC-09 部分失敗恢復演練（授權段驗證）：21d-mc26-drill.sql
-- 執行於演練專用隔離庫 chasing_sec09_drill26：0001–0013＋夾具（02a／02b）。
-- MC-26：模擬 GRANT／REVOKE 段失敗，恢復流程同 MC-25；G-17 探針確認 F-09
-- 暫停狀態未被半套授權改變。
-- 演練流程（由 rebuild-sec09.sh 編排，本檔只做最終驗證）：
--   (1) 以 psql -1（單一交易）套用「授權損壞版 0014」（0014 全文＋文末一條
--       向不存在角色授權的 GRANT）→ 中途報錯、整檔滾回；
--   (2) 查驗「全無」＋F-09 未變：0014 關鍵物件不存在、schema_migrations 無
--       0014 記錄、reviews INSERT 對 authenticated 仍為收回（編排腳本查驗，
--       記入日誌）；
--   (3) 重跑真正 0014 至成功；本檔驗證最終狀態並記錄 MC-26。
-- 注意：本檔以 service_role 執行；資料庫名寫死 chasing_sec09_drill26。

\c chasing_sec09_drill26 service_role

do $$
declare v_versions int; v_dup int; v_14 int;
  v_tables int; v_funcs int; v_views int;
  v_rev_insert boolean; v_g17 text;
begin
  select count(*) into v_versions from test_admin.schema_migrations;
  select count(*) into v_dup from (select version from test_admin.schema_migrations group by version having count(*) > 1) s;
  select count(*) into v_14 from test_admin.schema_migrations where version like '%000014%';
  select count(*) into v_tables from information_schema.tables
  where table_schema = 'public' and table_name in ('event_context_aliases', 'venue_timezones');
  select count(*) into v_funcs from pg_proc
  where pronamespace = 'public'::regnamespace
    and proname in ('is_service_role','resolve_event_canonical','context_keys_for_canonical','relink_post_event','guard_event_context_aliases','parse_snapshot_time','backfill_favorite_snapshots_v2','mark_legacy_snapshot_times');
  select count(*) into v_views from pg_views where schemaname = 'public' and viewname = 'v_context_key_audit';
  select has_table_privilege('authenticated', 'public.reviews', 'INSERT') into v_rev_insert;
  select status into v_g17 from public.test_results where test_id = 'G-17' limit 1;
  if v_versions = 14 and v_dup = 0 and v_14 = 1 and v_tables = 2 and v_funcs = 8 and v_views = 1
    and not v_rev_insert then
    insert into public.test_results values ('MC-26','PASS','部分失敗恢復（授權段）通過：授權損壞版 0014 中途報錯後整檔滾回（全無，見編排日誌）；重跑真正 0014 至成功（14 條版本記錄、每版恰一條、關鍵物件齊全）；G-17 探針確認 F-09 暫停狀態未被半套授權改變（reviews INSERT 仍收回'||case when v_g17 is null then '，本演練庫未跑基線故無 G-17 列，以權限查詢為準' else '，G-17='||v_g17 end||'）');
  else
    insert into public.test_results values ('MC-26','FAIL','版本記錄='||v_versions||'（重複 '||v_dup||' 組、0014 記錄 '||v_14||' 條）；新表='||v_tables||'／新函數='||v_funcs||'／視圖='||v_views||'；reviews INSERT 權限='||v_rev_insert||'；G-17='||coalesce(v_g17, 'NULL'));
  end if;
exception when others then
  insert into public.test_results values ('MC-26','FAIL','意外錯誤：'||sqlerrm);
end $$;

select 'MC-26（演練庫）統計' as suite,
  count(*) filter (where status = 'PASS') as pass,
  count(*) filter (where status = 'FAIL') as fail,
  count(*) as total
from public.test_results where test_id = 'MC-26';

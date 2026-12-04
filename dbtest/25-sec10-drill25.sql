-- CHASING V0.2 階段 B — SEC-10 部分失敗恢復演練（驗證段）：25-sec10-drill25.sql
-- 執行於演練專用隔離庫 chasing_sec10_drill25：0001–0014＋夾具（02a／02b）。
-- MC-25：模擬 0015 中段報錯（參照不存在的表），恢復後庫狀態可判定為「全無」，
-- 重跑 0015 至成功；schema_migrations 無半套版本記錄。
-- 演練流程（由 rebuild-sec10.sh 編排，本檔只做最終驗證）：
--   (1) 以 psql -1（單一交易）套用「損壞版 0015」（0015 全文＋文末一條
--       參照不存在表的語句）→ 中途報錯、整檔滾回；
--   (2) 查驗「全無」：uq_conversations_open 謂詞仍為舊版、AFTER 觸發器不
--       存在、schema_migrations 無 0015 記錄（編排腳本查驗，記入日誌）；
--   (3) 重跑真正 0015 至成功；本檔驗證最終狀態並記錄 MC-25。
-- 注意：本檔以 service_role 執行；資料庫名寫死 chasing_sec10_drill25。

\c chasing_sec10_drill25 service_role

do $$
declare v_versions int; v_dup int; v_15 int; v_def text;
  v_audit int; v_guard_insert int;
begin
  select count(*) into v_versions from test_admin.schema_migrations;
  select count(*) into v_dup from (select version from test_admin.schema_migrations group by version having count(*) > 1) s;
  select count(*) into v_15 from test_admin.schema_migrations where version like '%000015%';
  select indexdef into v_def from pg_indexes where indexname = 'uq_conversations_open';
  select count(*) into v_audit from pg_trigger where tgname = 'trg_event_context_aliases_audit'
    and tgrelid = 'public.event_context_aliases'::regclass and not tgisinternal;
  select coalesce(sum(case when tgtype::int & 4 <> 0 then 1 else 0 end), 0) into v_guard_insert
  from pg_trigger where tgname = 'trg_event_context_aliases_guard'
    and tgrelid = 'public.event_context_aliases'::regclass and not tgisinternal;
  if v_versions = 15 and v_dup = 0 and v_15 = 1 and v_audit = 1 and v_guard_insert = 0
     and v_def like '%pending%' and v_def like '%accepted%' then
    insert into public.test_results values ('MC-25','PASS','部分失敗恢復通過：損壞版 0015 中途報錯後整檔滾回（全無：無 AFTER 觸發器、舊索引謂詞未動、無半套版本記錄，見編排日誌）；重跑真正 0015 至成功（15 條版本記錄、每版恰一條、索引謂詞已收窄、觸發器已拆分）');
  else
    insert into public.test_results values ('MC-25','FAIL','版本記錄='||v_versions||'（重複 '||v_dup||' 組、0015 記錄 '||v_15||' 條）；AFTER 觸發器='||v_audit||'；guard INSERT 事件='||v_guard_insert||'；索引='||coalesce(left(v_def, 160), 'NULL'));
  end if;
exception when others then
  insert into public.test_results values ('MC-25','FAIL','意外錯誤：'||sqlerrm);
end $$;

select 'MC-25（演練庫）統計' as suite,
  count(*) filter (where status = 'PASS') as pass,
  count(*) filter (where status = 'FAIL') as fail,
  count(*) as total
from public.test_results where test_id = 'MC-25';

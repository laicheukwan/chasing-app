-- CHASING V0.2 階段 B — SEC-10 MC-01／MC-02 預期值更新：26-sec10-mc02.sql
-- 執行於主庫 chasing_sec10（0001–0015）與對照庫（0001–0014）。
-- MC-01／MC-02 預期值變更說明（非放寬，是隨 schema 變更的精確更新，與 SEC-09
--   0014 更新 MC-02 預期值的做法相同）：0015 不新增函數（guard 函數本體
--   不動、兩觸發器共用同一函數），故函數維持 50；新增 1 個 distinct 觸發器
--   （trg_event_context_aliases_audit），故 distinct 63→64；event 列不變
--   （舊觸發器 3 事件＝新兩觸發器 2＋1 事件），維持 92；表／政策／索引／
--   外鍵／DEFINER／視圖皆不變（索引為 DROP 後重建，總數不變）；版本記錄
--   14→15（新增 0015 一條）。
-- 僅在 0015 已套用時（trg_event_context_aliases_audit 存在）以 0015 預期值
--   重評 MC-01／MC-02（upsert）；對照庫無 0015，保留 21 號檔的結果不動。
-- 注意：本檔以 service_role 執行；資料庫名寫死 chasing_sec10，對照庫複本
-- 由重建腳本以 sed 換名（原檔不動）。

\c chasing_sec10 service_role

-- ---------- MC-01 upsert：僅在 0015 已套用時以 15 條版本記錄重評 ----------
do $$
declare v_versions int; v_15 int; v_has15 boolean;
begin
  select exists (select 1 from pg_trigger where tgname = 'trg_event_context_aliases_audit'
    and tgrelid = 'public.event_context_aliases'::regclass and not tgisinternal) into v_has15;
  if not v_has15 then
    insert into public.test_results values ('S10-MC01-01','PASS','本庫未套用 0015，MC-01 保留 21 號檔結果（14 條版本記錄），不覆寫')
    on conflict (test_id) do update set status = 'PASS', detail = excluded.detail;
    return;
  end if;
  select count(*) into v_versions from test_admin.schema_migrations;
  select count(*) into v_15 from test_admin.schema_migrations where version like '%000015%';
  if v_versions = 15 and v_15 = 1 then
    insert into public.test_results values ('MC-01','PASS','空庫全新套用 0001–0015 依序成功：schema_migrations 含 15 條版本記錄，無報錯（0015 預期值重評；21 號檔舊預期 14 條在本庫為 FAIL，屬預期值過期，非回歸）')
    on conflict (test_id) do update set status = 'PASS', detail = excluded.detail;
    insert into public.test_results values ('S10-MC01-01','PASS','MC-01 預期值隨 0015 更新（版本記錄 14→15）')
    on conflict (test_id) do update set status = 'PASS', detail = excluded.detail;
  else
    insert into public.test_results values ('MC-01','FAIL','schema_migrations 含 '||v_versions||' 條版本記錄（0015 記錄 '||v_15||' 條），預期 15／1')
    on conflict (test_id) do update set status = 'FAIL', detail = excluded.detail;
    insert into public.test_results values ('S10-MC01-01','FAIL','MC-01 以 0015 預期值重評未通過：版本記錄='||v_versions||'（0015 記錄 '||v_15||' 條）')
    on conflict (test_id) do update set status = 'FAIL', detail = excluded.detail;
  end if;
exception when others then
  insert into public.test_results values ('S10-MC01-01','FAIL','意外錯誤：'||sqlerrm)
  on conflict (test_id) do update set status = 'FAIL', detail = excluded.detail;
end $$;

do $$
declare v_tables int; v_policies int; v_trg_distinct int; v_trg_events int;
  v_funcs int; v_indexes int; v_fks int; v_definer int; v_views int;
  v_has15 boolean; ok boolean := true; why text := '';
begin
  select exists (select 1 from pg_trigger where tgname = 'trg_event_context_aliases_audit'
    and tgrelid = 'public.event_context_aliases'::regclass and not tgisinternal) into v_has15;
  if not v_has15 then
    insert into public.test_results values ('S10-MC02-01','PASS','本庫未套用 0015，MC-02 保留 21 號檔結果（0014 預期值），不覆寫')
    on conflict (test_id) do update set status = 'PASS', detail = excluded.detail;
    return;
  end if;
  select count(*) into v_tables from information_schema.tables
  where table_schema = 'public' and table_type = 'BASE TABLE'
    and table_name not in ('test_results', 'test_b02_jobs', 'test_r84_sr', 'test_s0_result');
  select count(*) into v_policies from pg_policies where schemaname in ('public', 'storage');
  select count(distinct tgname),
    coalesce(sum((case when tgtype::int & 4 <> 0 then 1 else 0 end)
               + (case when tgtype::int & 8 <> 0 then 1 else 0 end)
               + (case when tgtype::int & 16 <> 0 then 1 else 0 end)
               + (case when tgtype::int & 32 <> 0 then 1 else 0 end)), 0)
    into v_trg_distinct, v_trg_events
  from pg_trigger
  where tgrelid in (select oid from pg_class where relnamespace = 'public'::regnamespace)
    and not tgisinternal;
  select count(*) into v_funcs from pg_proc where pronamespace = 'public'::regnamespace;
  select count(*) into v_indexes from pg_indexes where schemaname = 'public'
    and tablename not in ('test_results', 'test_b02_jobs', 'test_r84_sr', 'test_s0_result');
  select count(*) into v_fks from pg_constraint where contype = 'f' and connamespace = 'public'::regnamespace;
  select count(*) into v_definer from pg_proc where pronamespace = 'public'::regnamespace and prosecdef;
  select count(*) into v_views from pg_views where schemaname = 'public';
  if v_tables <> 20 then ok := false; why := why || '表='||v_tables||' 預期 20；'; end if;
  if v_policies <> 35 then ok := false; why := why || '政策='||v_policies||' 預期 35；'; end if;
  if v_trg_distinct <> 64 then ok := false; why := why || '觸發器 distinct='||v_trg_distinct||' 預期 64；'; end if;
  if v_trg_events <> 92 then ok := false; why := why || '觸發器 event 列='||v_trg_events||' 預期 92；'; end if;
  if v_funcs <> 50 then ok := false; why := why || '函數='||v_funcs||' 預期 50；'; end if;
  if v_indexes <> 56 then ok := false; why := why || '索引='||v_indexes||' 預期 56；'; end if;
  if v_fks <> 29 then ok := false; why := why || '外鍵='||v_fks||' 預期 29；'; end if;
  if v_definer <> 20 then ok := false; why := why || 'SECURITY DEFINER='||v_definer||' 預期 20；'; end if;
  if v_views <> 1 then ok := false; why := why || '視圖='||v_views||' 預期 1；'; end if;
  if ok then
    insert into public.test_results values ('MC-02','PASS','物件計數符合 SEC-10 主庫預期（遷移層）：表 20／政策 35／觸發器 distinct 64（event 列 92）／函數 50／索引 56／外鍵 29／SECURITY DEFINER 20／視圖 1（0015 預期值重評；21 號檔舊預期 distinct 63 在本庫為 FAIL，屬預期值過期，非回歸）')
    on conflict (test_id) do update set status = 'PASS', detail = excluded.detail;
    insert into public.test_results values ('S10-MC02-01','PASS','MC-02 預期值隨 0015 更新（觸發器 distinct 63→64，新增 trg_event_context_aliases_audit；函數維持 50，event 列維持 92；其餘不變）')
    on conflict (test_id) do update set status = 'PASS', detail = excluded.detail;
  else
    insert into public.test_results values ('MC-02','FAIL',left(why, 400))
    on conflict (test_id) do update set status = 'FAIL', detail = excluded.detail;
    insert into public.test_results values ('S10-MC02-01','FAIL','MC-02 以 0015 預期值重評未通過：'||left(why, 300))
    on conflict (test_id) do update set status = 'FAIL', detail = excluded.detail;
  end if;
exception when others then
  insert into public.test_results values ('S10-MC02-01','FAIL','意外錯誤：'||sqlerrm)
  on conflict (test_id) do update set status = 'FAIL', detail = excluded.detail;
end $$;

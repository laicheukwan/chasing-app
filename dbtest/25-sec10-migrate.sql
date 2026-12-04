-- CHASING V0.2 階段 B — SEC-10 遷移驗證：25-sec10-migrate.sql
-- 執行於主庫 chasing_sec10（0001–0015）、對照庫（0001–0014）、場景 B 庫
-- （0001–0014＋夾具→僅套用 0015）與規模檔庫（0001–0015＋10k 規模檔）。
-- S10-MIG-01：schema_migrations 含 15 條版本記錄（每版恰一條；0015 恰一條）。
-- S10-MIG-02：觸發器已拆分——trg_event_context_aliases_audit 為 AFTER INSERT，
--   trg_event_context_aliases_guard 為 BEFORE UPDATE／DELETE（無 INSERT 事件）。
-- S10-MIG-03：別名列筆數＝別名建立稽核列筆數（幽靈列為 0）。
-- S10-MIG-04：既有資料不受損（僅場景 B／規模檔庫有 mc15_pre_hash 時比對）。
-- S10-MIG-05：無未知視圖異常（已知殘留僅 O-D20-A-1，V0.3 範圍）。
-- MC-01／MC-02 預期值更新見 26-sec10-mc02.sql（僅主庫／對照庫執行）。
-- 注意：本檔以 service_role 執行；資料庫名寫死 chasing_sec10，各庫複本
-- 由重建腳本以 sed 換名（原檔不動）。

\c chasing_sec10 service_role

-- ---------- S10-MIG-01：schema_migrations 含 15 條版本記錄 ----------
do $$
declare v_versions int; v_dup int; v_15 int;
begin
  select count(*) into v_versions from test_admin.schema_migrations;
  select count(*) into v_dup from (select version from test_admin.schema_migrations group by version having count(*) > 1) s;
  select count(*) into v_15 from test_admin.schema_migrations where version like '%000015%';
  if v_versions = 15 and v_dup = 0 and v_15 = 1 then
    insert into public.test_results values ('S10-MIG-01','PASS','schema_migrations 含 15 條版本記錄（每版恰一條，0015 恰一條；0001–0014 未被重跑）');
  else
    insert into public.test_results values ('S10-MIG-01','FAIL','版本記錄='||v_versions||'（重複 '||v_dup||' 組、0015 記錄 '||v_15||' 條），預期 15／0／1');
  end if;
exception when others then
  insert into public.test_results values ('S10-MIG-01','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- S10-MIG-02：觸發器已拆分（AFTER INSERT 稽核＋BEFORE U/D 守衛） ----------
do $$
declare v_audit_before int; v_audit_insert int; v_audit_events int;
  v_guard_before int; v_guard_insert int; v_guard_update int; v_guard_delete int;
  v_total int;
begin
  select count(*), coalesce(sum(case when tgtype::int & 2 <> 0 then 1 else 0 end), 0),
    coalesce(sum(case when tgtype::int & 4 <> 0 then 1 else 0 end), 0)
    into v_total, v_audit_before, v_audit_insert
  from pg_trigger where tgname = 'trg_event_context_aliases_audit'
    and tgrelid = 'public.event_context_aliases'::regclass and not tgisinternal;
  select coalesce(sum(case when tgtype::int & 2 <> 0 then 1 else 0 end), 0),
    coalesce(sum(case when tgtype::int & 4 <> 0 then 1 else 0 end), 0),
    coalesce(sum(case when tgtype::int & 16 <> 0 then 1 else 0 end), 0),
    coalesce(sum(case when tgtype::int & 8 <> 0 then 1 else 0 end), 0)
    into v_guard_before, v_guard_insert, v_guard_update, v_guard_delete
  from pg_trigger where tgname = 'trg_event_context_aliases_guard'
    and tgrelid = 'public.event_context_aliases'::regclass and not tgisinternal;
  if v_total = 1 and v_audit_before = 0 and v_audit_insert = 1
     and v_guard_before = 1 and v_guard_insert = 0 and v_guard_update = 1 and v_guard_delete = 1 then
    insert into public.test_results values ('S10-MIG-02','PASS','觸發器已拆分：audit 為 AFTER INSERT（1 事件），guard 為 BEFORE UPDATE／DELETE（無 INSERT 事件，D23）');
  else
    insert into public.test_results values ('S10-MIG-02','FAIL','audit 觸發器='||v_total||'（BEFORE='||v_audit_before||'／INSERT='||v_audit_insert||'）；guard（BEFORE／INSERT／UPDATE／DELETE）='||v_guard_before||'／'||v_guard_insert||'／'||v_guard_update||'／'||v_guard_delete);
  end if;
exception when others then
  insert into public.test_results values ('S10-MIG-02','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- S10-MIG-03：別名列筆數＝別名建立稽核列筆數（幽靈列為 0） ----------
-- 注意：本項只驗幽靈稽核列（D23 範圍）。v_context_key_audit 的視圖異常
-- 不在本項斷言——並行 relink 的等價關係靜默丟失（O-D20-A-1，V0.3 範圍）
-- 會在視圖上留一筆已知殘留異常，見 S10-MIG-05。
do $$
declare v_alias int; v_audit int;
begin
  select count(*) into v_alias from public.event_context_aliases;
  select count(*) into v_audit from public.audit_log where action like 'event.alias.created:%';
  if v_alias = v_audit then
    insert into public.test_results values ('S10-MIG-03','PASS','別名列 '||v_alias||' 筆＝別名稽核列 '||v_audit||' 筆（並行後亦一致，幽靈列 0）');
  else
    insert into public.test_results values ('S10-MIG-03','FAIL','別名列／稽核列='||v_alias||'／'||v_audit||'（預期相等；稽核多於別名即幽靈列）');
  end if;
exception when others then
  insert into public.test_results values ('S10-MIG-03','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- S10-MIG-05：無未知視圖異常（已知殘留僅 O-D20-A-1 一筆） ----------
-- v_context_key_audit 的異常列若全屬 S10-AL-02 並行 relink 家族
-- （evt:s10-al-c2，落敗帖的鍵既非當下 canonical、亦非其別名），即為已知
-- 殘留 O-D20-A-1（等價關係靜默丟失，V0.3 範圍，非幽靈稽核問題）；家族外
-- 的任何異常皆為未知，記 FAIL。
do $$
declare v_known int; v_unknown int;
begin
  select count(*) into v_known from public.v_context_key_audit
  where anomaly is not null
    and context_key = 'evt:s10-al-c2'
    and post_id in ('aaaaaaaa-e702-4000-8000-000000000001', 'aaaaaaaa-e702-4000-8000-000000000002');
  select count(*) into v_unknown from public.v_context_key_audit
  where anomaly is not null
    and not (context_key = 'evt:s10-al-c2'
      and post_id in ('aaaaaaaa-e702-4000-8000-000000000001', 'aaaaaaaa-e702-4000-8000-000000000002'));
  if v_unknown = 0 then
    insert into public.test_results values ('S10-MIG-05','PASS','無未知視圖異常（已知殘留 O-D20-A-1 共 '||v_known||' 筆，皆屬 S10-AL-02 並行 relink 家族，V0.3 範圍）');
  else
    insert into public.test_results values ('S10-MIG-05','FAIL','未知視圖異常 '||v_unknown||' 筆（已知殘留 '||v_known||' 筆）');
  end if;
exception when others then
  insert into public.test_results values ('S10-MIG-05','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- S10-MIG-04：既有資料不受損（僅場景 B／規模檔庫：有 mc15_pre_hash 時比對）
-- 0015 只 DROP／CREATE 索引與觸發器，不寫入、不刪除、不改任何列；五表
-- （conversations／posts／user_favorites／reviews／audit_log）的列數與
-- 全列雜湊須與套用前一致。無 prehash 的庫（主庫／對照庫）記 SKIP。
do $$
declare r record; ok boolean := true; why text := '';
  v_cnt int; v_hash text;
begin
  if not exists (select 1 from information_schema.tables where table_schema = 'public' and table_name = 'mc15_pre_hash') then
    insert into public.test_results values ('S10-MIG-04','SKIP','無 mc15_pre_hash（非場景 B／規模檔庫），既有資料比對留待場景 B 庫');
    return;
  end if;
  for r in select * from public.mc15_pre_hash order by tbl loop
    execute format('select count(*), md5(coalesce(string_agg(t::text, %L order by t::text), %L)) from public.%I t', '', '', r.tbl)
      into v_cnt, v_hash;
    if v_cnt <> r.cnt or v_hash <> r.hash then
      ok := false; why := why || r.tbl || ' 列數／雜湊 ' || r.cnt || '→' || v_cnt || '；';
    end if;
  end loop;
  if ok then
    insert into public.test_results values ('S10-MIG-04','PASS','既有資料不受損：五表列數與全列雜湊與 0015 套用前一致');
  else
    insert into public.test_results values ('S10-MIG-04','FAIL',left(why, 400));
  end if;
exception when others then
  insert into public.test_results values ('S10-MIG-04','FAIL','意外錯誤：'||sqlerrm);
end $$;

select 'S10-MIG 統計' as suite,
  count(*) filter (where status = 'PASS') as pass,
  count(*) filter (where status = 'FAIL') as fail,
  count(*) as total
from public.test_results where test_id like 'S10-%';

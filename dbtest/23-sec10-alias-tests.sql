-- CHASING V0.2 階段 B — SEC-10 別名稽核測試：23-sec10-alias-tests.sql
-- 執行於主庫 chasing_sec10（0001–0015）與對照庫（0001–0014），同一檔案、
-- 同一夾具，修復前後對照：主庫須全 PASS；對照庫 S10-AL-01 須 FAIL
-- （循序幽靈列重現），S10-AL-03／04 須 PASS（守衛與正常寫入未變）。
-- S10-AL-02（並行 relink 幽靈列）不在本檔，見 23-sec10-alias-parallel.sh。
-- S10-AL-01：循序 ON CONFLICT 落敗者不產生幽靈稽核列（別名列＝稽核列）。
-- S10-AL-03：UPDATE／DELETE 別名列仍被拒絕（BEFORE 守衛保留）。
-- S10-AL-04：正常別名 INSERT 恰寫 1 筆稽核列。
-- 注意：本檔以 service_role 執行；資料庫名寫死 chasing_sec10，對照庫複本
-- 由重建腳本以 sed 換名（原檔不動）。

\c chasing_sec10 service_role

-- ---------- S10-AL-01：循序 ON CONFLICT 落敗者不產生幽靈稽核列 ----------
do $$
declare v_alias int; v_audit int;
begin
  insert into public.event_context_aliases (alias_event_id, canonical_event_id, reason)
  values ('s10-al-c1', 's10-al-x1', 'S10-AL-01 首次寫入')
  on conflict (alias_event_id) do nothing;
  -- 同一 alias 再次寫入不同 canonical，ON CONFLICT DO NOTHING 丟棄
  insert into public.event_context_aliases (alias_event_id, canonical_event_id, reason)
  values ('s10-al-c1', 's10-al-y1', 'S10-AL-01 衝突寫入')
  on conflict (alias_event_id) do nothing;
  select count(*) into v_alias from public.event_context_aliases where alias_event_id = 's10-al-c1';
  select count(*) into v_audit from public.audit_log where action like 'event.alias.created: s10-al-c1 -> %';
  if v_alias = 1 and v_audit = 1 then
    insert into public.test_results values ('S10-AL-01','PASS','循序衝突寫入無幽靈列：別名列 1 筆＝稽核列 1 筆（D23／D20-I-03）');
  else
    insert into public.test_results values ('S10-AL-01','FAIL','別名列／稽核列='||v_alias||'／'||v_audit||'（預期 1／1；稽核多於別名即幽靈列）');
  end if;
exception when others then
  insert into public.test_results values ('S10-AL-01','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- S10-AL-03：UPDATE／DELETE 別名列仍被拒絕 ----------
do $$
declare v_upd_ok boolean := false; v_del_ok boolean := false;
begin
  begin
    update public.event_context_aliases set canonical_event_id = 's10-al-zzz'
    where alias_event_id = 's10-al-c1';
    v_upd_ok := true;
  exception when others then
    if sqlerrm like '%不得修改或刪除%' then v_upd_ok := false;
    else raise; end if;
  end;
  begin
    delete from public.event_context_aliases where alias_event_id = 's10-al-c1';
    v_del_ok := true;
  exception when others then
    if sqlerrm like '%不得修改或刪除%' then v_del_ok := false;
    else raise; end if;
  end;
  if not v_upd_ok and not v_del_ok then
    insert into public.test_results values ('S10-AL-03','PASS','UPDATE／DELETE 別名列皆被拒絕（BEFORE 守衛保留，D23）');
  else
    insert into public.test_results values ('S10-AL-03','FAIL','UPDATE 通過='||v_upd_ok||'；DELETE 通過='||v_del_ok||'（預期皆拒絕）');
  end if;
exception when others then
  insert into public.test_results values ('S10-AL-03','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- S10-AL-04：正常別名 INSERT 恰寫 1 筆稽核列 ----------
do $$
declare v_before int; v_after int; v_alias int;
begin
  select count(*) into v_before from public.audit_log where action like 'event.alias.created: s10-al-c4 -> %';
  insert into public.event_context_aliases (alias_event_id, canonical_event_id, reason)
  values ('s10-al-c4', 's10-al-x4', 'S10-AL-04 正常寫入');
  select count(*) into v_after from public.audit_log where action like 'event.alias.created: s10-al-c4 -> %';
  select count(*) into v_alias from public.event_context_aliases where alias_event_id = 's10-al-c4';
  if v_alias = 1 and v_after - v_before = 1 then
    insert into public.test_results values ('S10-AL-04','PASS','正常別名 INSERT 恰寫 1 筆稽核列（AFTER 觸發器仍寫稽核）');
  else
    insert into public.test_results values ('S10-AL-04','FAIL','別名列='||v_alias||'；稽核增量='||(v_after - v_before)||'（預期 1／1）');
  end if;
exception when others then
  insert into public.test_results values ('S10-AL-04','FAIL','意外錯誤：'||sqlerrm);
end $$;

select 'S10-AL(SQL) 統計' as suite,
  count(*) filter (where status = 'PASS') as pass,
  count(*) filter (where status = 'FAIL') as fail,
  count(*) as total
from public.test_results where test_id like 'S10-AL-%';

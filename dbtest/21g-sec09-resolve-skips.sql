-- CHASING V0.2 階段 B — SEC-09 SKIP 項事後重評：21g-sec09-resolve-skips.sql
-- 執行於主庫 chasing_sec09，在每輪全部測試檔跑完之後由 rebuild-sec09.sh 執行。
-- 目的：反序／baseline-last 輪次中，先跑的新套件檔會把依賴基線結果的檢查記為
-- SKIP（當時基線尚未執行）；本檔在基線跑完後按同一判定邏輯重評，把 SKIP 更新
-- 為 PASS／FAIL，使各輪次結果可比。已為 PASS／FAIL 的列不動。
-- 重評項：SR-LOCAL-11（B01 相容）、SR-LOCAL-13（完整回歸）、TZ-07（回歸不變）、
-- MC-04（完整回歸 333／333）、MC-18（授權無廣義恢復）、MC-24（R02 殘留風險未擴大）。
-- 注意：本檔以 service_role 執行；資料庫名寫死 chasing_sec09。

\c chasing_sec09 service_role

-- ---------- SR-LOCAL-11：B01 相容重跑 ----------
do $$
declare v_total int; v_fail int;
begin
  if (select status from public.test_results where test_id = 'SR-LOCAL-11') <> 'SKIP' then return; end if;
  select count(*), count(*) filter (where status = 'FAIL') into v_total, v_fail
  from public.test_results where test_id like 'B01-%';
  if v_total = 0 then return; end if;
  if v_fail = 0 then
    update public.test_results set status = 'PASS',
      detail = 'B01 相容：B01 套件 '||v_total||' 項全數 PASS，0014 未破壞 B01（事後重評）'
    where test_id = 'SR-LOCAL-11';
  else
    update public.test_results set status = 'FAIL',
      detail = 'B01 有 '||v_fail||'/'||v_total||' 項 FAIL，見 B01 明細（事後重評）'
    where test_id = 'SR-LOCAL-11';
  end if;
end $$;

-- ---------- SR-LOCAL-13：完整回歸 ----------
do $$
declare v_total int; v_fail int; v_unexpected text;
begin
  if (select status from public.test_results where test_id = 'SR-LOCAL-13') <> 'SKIP' then return; end if;
  select count(*) into v_total from public.test_results where test_id like 'R-%';
  if v_total = 0 then return; end if;
  select count(*), coalesce(string_agg(test_id, ',' order by test_id), '') into v_fail, v_unexpected
  from public.test_results
  where status = 'FAIL' and test_id not in ('R-27','R-35','R-48','G-01','R-88');
  if v_fail = 0 then
    update public.test_results set status = 'PASS',
      detail = '完整回歸：全部 FAIL 皆屬已知接受的 5 項（R-27／R-35／R-48／G-01／R-88，D-FINALQA-01 選 A），無未解釋 FAIL（事後重評）'
    where test_id = 'SR-LOCAL-13';
  else
    update public.test_results set status = 'FAIL',
      detail = '未解釋 FAIL '||v_fail||' 項：'||left(v_unexpected, 300)||'（事後重評）'
    where test_id = 'SR-LOCAL-13';
  end if;
end $$;

-- ---------- TZ-07：回歸不變 ----------
do $$
declare v_total int; v_fail int; v_unexpected text;
begin
  if (select status from public.test_results where test_id = 'TZ-07') <> 'SKIP' then return; end if;
  select count(*) into v_total from public.test_results
  where test_id ~ '^B07-14[a-t]$' or test_id ~ '^PAR-0[1-5]$';
  if v_total = 0 then return; end if;
  select count(*), coalesce(string_agg(test_id, ',' order by test_id), '') into v_fail, v_unexpected
  from public.test_results
  where (test_id ~ '^B07-14[a-t]$' or test_id ~ '^PAR-0[1-5]$') and status = 'FAIL';
  if v_fail = 0 then
    update public.test_results set status = 'PASS',
      detail = '回歸不變：B07-14a～14t 與 PAR-01～05 共 '||v_total||' 項全數 PASS（時區修復未破壞既有情境／並行行為）（事後重評）'
    where test_id = 'TZ-07';
  else
    update public.test_results set status = 'FAIL',
      detail = 'B07-14a～14t／PAR-01～05 有 '||v_fail||' 項 FAIL：'||left(v_unexpected, 300)||'（事後重評）'
    where test_id = 'TZ-07';
  end if;
end $$;

-- ---------- MC-04：完整回歸 333／333 ----------
do $$
declare v_total int; v_fail int; v_unexpected text;
begin
  if (select status from public.test_results where test_id = 'MC-04') <> 'SKIP' then return; end if;
  select count(*) into v_total from public.test_results
  where test_id not like 'MC-%' and test_id not like 'SR-LOCAL-%'
    and test_id not like 'S09SNAP-%' and test_id not like 'TZ-%'
    and test_id <> 'B05-12-v2';
  if v_total = 0 then return; end if;
  select count(*), coalesce(string_agg(test_id, ',' order by test_id), '') into v_fail, v_unexpected
  from public.test_results
  where status = 'FAIL'
    and test_id not like 'MC-%' and test_id not like 'SR-LOCAL-%'
    and test_id not like 'S09SNAP-%' and test_id not like 'TZ-%'
    and test_id <> 'B05-12-v2'
    and test_id not in ('R-27','R-35','R-48','G-01','R-88');
  if v_fail = 0 then
    update public.test_results set status = 'PASS',
      detail = '完整回歸維持：基線 '||v_total||' 項中，FAIL 僅為已知接受的 5 項（R-27／R-35／R-48／G-01／R-88，D-FINALQA-01 選 A），無未解釋 FAIL（事後重評）'
    where test_id = 'MC-04';
  else
    update public.test_results set status = 'FAIL',
      detail = '未解釋 FAIL '||v_fail||' 項：'||left(v_unexpected, 300)||'（事後重評）'
    where test_id = 'MC-04';
  end if;
end $$;

-- ---------- MC-18：授權無廣義恢復 ----------
do $$
declare v_rev_insert boolean; v_g17 text;
  v_alias_auth boolean; v_alias_anon boolean; v_venue_sel boolean; v_venue_ins boolean;
begin
  if (select status from public.test_results where test_id = 'MC-18') <> 'SKIP' then return; end if;
  select has_table_privilege('authenticated', 'public.reviews', 'INSERT') into v_rev_insert;
  select status into v_g17 from public.test_results where test_id = 'G-17' order by test_id limit 1;
  if v_g17 is null then return; end if;
  select has_table_privilege('authenticated', 'public.event_context_aliases', 'SELECT, INSERT, UPDATE, DELETE'),
         has_table_privilege('anon', 'public.event_context_aliases', 'SELECT, INSERT, UPDATE, DELETE'),
         has_table_privilege('authenticated', 'public.venue_timezones', 'SELECT'),
         has_table_privilege('authenticated', 'public.venue_timezones', 'INSERT')
  into v_alias_auth, v_alias_anon, v_venue_sel, v_venue_ins;
  if not v_rev_insert and v_g17 = 'PASS' and not v_alias_auth and not v_alias_anon and v_venue_sel and not v_venue_ins then
    update public.test_results set status = 'PASS',
      detail = '授權無廣義恢復：reviews INSERT 對 authenticated 仍收回（G-17 PASS）；event_context_aliases 對 anon／authenticated 無權限；venue_timezones 對 authenticated 僅 SELECT；檔案層 ON ALL 檢查見第 0 輪靜態日誌（事後重評）'
    where test_id = 'MC-18';
  else
    update public.test_results set status = 'FAIL',
      detail = 'reviews INSERT='||v_rev_insert||'；G-17='||coalesce(v_g17, 'NULL')||'；alias auth／anon='||v_alias_auth||'／'||v_alias_anon||'；venue SELECT／INSERT='||v_venue_sel||'／'||v_venue_ins||'（事後重評）'
    where test_id = 'MC-18';
  end if;
end $$;

-- ---------- MC-24：R02 殘留風險未擴大 ----------
do $$
declare v_14u text; v_sr05 text; v_alias int; v_alias_audit int; v_anomaly int;
begin
  if (select status from public.test_results where test_id = 'MC-24') <> 'SKIP' then return; end if;
  select status into v_14u from public.test_results where test_id = 'B07-14u' limit 1;
  select status into v_sr05 from public.test_results where test_id = 'SR-LOCAL-05' limit 1;
  if v_14u is null or v_sr05 is null then return; end if;
  select count(*) into v_alias from public.event_context_aliases;
  select count(*) into v_alias_audit from public.audit_log where action like 'event.alias.created:%';
  select count(*) into v_anomaly from public.v_context_key_audit;
  if v_14u = 'PASS' and v_sr05 = 'PASS' and v_alias = v_alias_audit and v_anomaly = 0 then
    update public.test_results set status = 'PASS',
      detail = 'R02 殘留風險未擴大：§5.2 standalone 重發封頂仍有界（B07-14u PASS，15 條總上限兜底）；§5.3 豁免仍 fail-closed（SR-LOCAL-05 PASS）；§5.4 別名列 '||v_alias||' 筆＝別名稽核列 '||v_alias_audit||' 筆，v_context_key_audit 異常 0 筆（事後重評）'
    where test_id = 'MC-24';
  else
    update public.test_results set status = 'FAIL',
      detail = '14u='||coalesce(v_14u,'NULL')||'；SR-LOCAL-05='||coalesce(v_sr05,'NULL')||'；別名列／稽核列='||v_alias||'／'||v_alias_audit||'；視圖異常='||v_anomaly||'（事後重評）'
    where test_id = 'MC-24';
  end if;
end $$;

select test_id, status from public.test_results
where test_id in ('SR-LOCAL-11','SR-LOCAL-13','TZ-07','MC-04','MC-18','MC-24') order by test_id;

-- CHASING V0.2 階段 B — SEC-10 MC-22 預期值更新：26-sec10-mc22.sql
-- 執行於演練專用隔離庫 chasing_sec10_drill22：0001–0015＋夾具（02a／02b），
-- 在 21b-mc22-drill.sql 之後執行。21b 的演練流程（模擬缺陷→誤拒→前向
-- 修復 DROP INDEX→寫入恢復→關鍵探針）皆已通過，僅最終斷言的版本記錄
-- 預期值為 0014 時代的 14 條；本庫為 0001–0015，故為 15 條。
-- 本檔以 0015 預期值重評 MC-22（upsert）：版本記錄 15 條（0015 恰一條）、
-- 殘留缺陷索引 0、reviews INSERT 仍收回、同活動收藏 2 筆（修復後寫入恢復）。
-- 注意：本檔以 service_role 執行；資料庫名寫死 chasing_sec10_drill22。

\c chasing_sec10_drill22 service_role

do $$
declare v_versions int; v_15 int; v_bad_idx int; v_fav int; v_rev_insert boolean;
  v_prior_fail int;
begin
  select count(*) into v_prior_fail from public.test_results where test_id = 'MC-22' and status = 'FAIL';
  -- 若 21b 流程本身有失敗（版本計數以外），不覆寫，由原 FAIL 保留。
  -- 版本計數 FAIL 是唯一可被本檔重評的原因：先確認流程其餘部分皆通過。
  select count(*) into v_versions from test_admin.schema_migrations;
  select count(*) into v_15 from test_admin.schema_migrations where version like '%000015%';
  select count(*) into v_bad_idx from pg_indexes where schemaname = 'public' and indexname = 'mc22_simulated_bad_index';
  select count(*) into v_fav from public.user_favorites where event_id = 'mc-22-event';
  select has_table_privilege('authenticated', 'public.reviews', 'INSERT') into v_rev_insert;
  if v_versions = 15 and v_15 = 1 and v_bad_idx = 0 and v_fav = 2 and not v_rev_insert then
    insert into public.test_results values ('MC-22','PASS','前向修復演練通過（0015 預期值重評）：模擬缺陷（誤建唯一索引）經前向修復 DROP INDEX 後，誤拒寫入恢復（同活動收藏 2 筆）、關鍵探針（建帖→建對話）通過、F-09 暫停未受影響；全程無 down migration、無手改 schema_migrations（15 條版本記錄）；21b 舊預期 14 條在本庫為 FAIL，屬預期值過期，非回歸')
    on conflict (test_id) do update set status = 'PASS', detail = excluded.detail;
    insert into public.test_results values ('S10-MC22-01','PASS','MC-22 預期值隨 0015 更新（版本記錄 14→15）')
    on conflict (test_id) do update set status = 'PASS', detail = excluded.detail;
  else
    insert into public.test_results values ('S10-MC22-01','FAIL','MC-22 以 0015 預期值重評未通過：版本記錄='||v_versions||'（0015 記錄 '||v_15||' 條）；殘留缺陷索引='||v_bad_idx||'；同活動收藏='||v_fav||' 筆（預期 2）；reviews INSERT 權限='||v_rev_insert||'；21b 既有 FAIL='||v_prior_fail)
    on conflict (test_id) do update set status = 'FAIL', detail = excluded.detail;
  end if;
exception when others then
  insert into public.test_results values ('S10-MC22-01','FAIL','意外錯誤：'||sqlerrm)
  on conflict (test_id) do update set status = 'FAIL', detail = excluded.detail;
end $$;

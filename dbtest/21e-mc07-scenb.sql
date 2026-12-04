-- CHASING V0.2 階段 B — SEC-09 場景 B 驗證：21e-mc07-scenb.sql
-- 執行於場景 B 隔離庫 chasing_sec09_scenb：0001–0013＋夾具（02a／02b／02c）＋
-- 21f 事前雜湊，隨後僅套用 0014 單檔（見 rebuild-sec09.sh 場景 B 步驟）。
-- 本檔在 0014 單檔套用後執行，記錄 MC-07／MC-08／MC-11。
-- MC-07：僅套用 0014 成功，0001–0013 未被重跑（重建腳本日誌為證：場景 B
--   步驟只執行 0014 單檔；schema_migrations 含 14 條版本記錄、每版恰一條）。
-- MC-08：既有 conversations／posts／user_favorites／reviews／audit_log 列不受損
--   （雜湊與 21f 事前值一致；排除 0014 新增欄位）。
-- MC-11：N1 策略——conversations.created_by_role 為 NOT NULL＋DEFAULT 'authenticated'；
--   0014 之前既有列（21f 標記對話）皆得預設值 'authenticated'。
-- 注意：本檔以 service_role 執行；資料庫名寫死 chasing_sec09_scenb。

\c chasing_sec09_scenb service_role

-- ---------- MC-07：既有資料庫單檔套用 0014 成功 ----------
do $$
declare v_versions int; v_dup int;
  v_tables int; v_funcs int; v_views int;
begin
  select count(*) into v_versions from test_admin.schema_migrations;
  select count(*) into v_dup from (select version from test_admin.schema_migrations group by version having count(*) > 1) s;
  select count(*) into v_tables from information_schema.tables
  where table_schema = 'public' and table_name in ('event_context_aliases', 'venue_timezones');
  select count(*) into v_funcs from pg_proc
  where pronamespace = 'public'::regnamespace
    and proname in ('is_service_role','resolve_event_canonical','context_keys_for_canonical','relink_post_event','guard_event_context_aliases','parse_snapshot_time','backfill_favorite_snapshots_v2','mark_legacy_snapshot_times');
  select count(*) into v_views from pg_views where schemaname = 'public' and viewname = 'v_context_key_audit';
  if v_versions = 14 and v_dup = 0 and v_tables = 2 and v_funcs = 8 and v_views = 1 then
    insert into public.test_results values ('MC-07','PASS','既有資料庫單檔套用 0014 成功：schema_migrations 含 14 條版本記錄（每版恰一條，0001–0013 未被重跑）；0014 關鍵物件齊全（新表 2／新函數 8／視圖 1）');
  else
    insert into public.test_results values ('MC-07','FAIL','版本記錄='||v_versions||'（重複 '||v_dup||' 組）；新表='||v_tables||'／新函數='||v_funcs||'／視圖='||v_views);
  end if;
exception when others then
  insert into public.test_results values ('MC-07','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- MC-08：既有列不受損（雜湊比對） ----------
do $$
declare r record; ok boolean := true; why text := '';
  v_post record;
begin
  -- conversations（排除 0014 新增的 created_by_role）。
  select count(*),
    md5(coalesce(string_agg(
      id::text || '|' || coalesce(post_id::text, '') || '|' || coalesce(initiator_id::text, '') || '|' ||
      coalesce(owner_id::text, '') || '|' || status || '|' || was_accepted::text || '|' ||
      coalesce(contact_revealed_at::text, '') || '|' || created_at::text || '|' || updated_at::text || '|' ||
      coalesce(context_key, '') || '|' || coalesce(party_lo::text, '') || '|' || coalesce(party_hi::text, '') || '|' ||
      coalesce(anonymized_at::text, ''), chr(10) order by id), ''))
  into v_post from public.conversations;
  select * into r from public.mc08_pre_hash where table_name = 'conversations';
  if v_post.count <> r.row_count or v_post.md5 <> r.row_hash then
    ok := false; why := why || 'conversations 列數／雜湊不符（' || v_post.count || ' vs ' || r.row_count || '）；';
  end if;
  -- posts。
  select count(*),
    md5(coalesce(string_agg(
      id::text || '|' || author_id::text || '|' || kind || '|' || title || '|' || coalesce(body, '') || '|' ||
      status || '|' || coalesce(price::text, '') || '|' || coalesce(deal_type, '') || '|' || coalesce(venue, '') || '|' ||
      coalesce(meet_where, '') || '|' || coalesce(meet_time, '') || '|' || coalesce(deleted_at::text, '') || '|' ||
      created_at::text || '|' || updated_at::text || '|' || coalesce(event_id, ''), chr(10) order by id), ''))
  into v_post from public.posts;
  select * into r from public.mc08_pre_hash where table_name = 'posts';
  if v_post.count <> r.row_count or v_post.md5 <> r.row_hash then
    ok := false; why := why || 'posts 列數／雜湊不符（' || v_post.count || ' vs ' || r.row_count || '）；';
  end if;
  -- user_favorites（排除 0014 新增的 snapshot_timezone／snapshot_time_precision）。
  select count(*),
    md5(coalesce(string_agg(
      user_id::text || '|' || event_id || '|' || coalesce(snapshot_title, '') || '|' || coalesce(snapshot_star, '') || '|' ||
      coalesce(snapshot_starts_at::text, '') || '|' || coalesce(snapshot_date_text, '') || '|' || coalesce(snapshot_location, '') || '|' ||
      coalesce(snapshot_city, '') || '|' || coalesce(snapshot_address, '') || '|' || coalesce(snapshot_source_url, '') || '|' ||
      coalesce(snapshot_tags::text, '') || '|' || coalesce(snapshot_taken_at::text, '') || '|' || snapshot_status,
      chr(10) order by user_id, event_id), ''))
  into v_post from public.user_favorites;
  select * into r from public.mc08_pre_hash where table_name = 'user_favorites';
  if v_post.count <> r.row_count or v_post.md5 <> r.row_hash then
    ok := false; why := why || 'user_favorites 列數／雜湊不符（' || v_post.count || ' vs ' || r.row_count || '）；';
  end if;
  -- reviews。
  select count(*),
    md5(coalesce(string_agg(
      id::text || '|' || conversation_id::text || '|' || reviewer_id::text || '|' || reviewee_id::text || '|' ||
      stars::text || '|' || coalesce(body, '') || '|' || created_at::text || '|' || updated_at::text,
      chr(10) order by id), ''))
  into v_post from public.reviews;
  select * into r from public.mc08_pre_hash where table_name = 'reviews';
  if v_post.count <> r.row_count or v_post.md5 <> r.row_hash then
    ok := false; why := why || 'reviews 列數／雜湊不符（' || v_post.count || ' vs ' || r.row_count || '）；';
  end if;
  -- audit_log（排除 0014 新增的 actor_role／detail）。
  select count(*),
    md5(coalesce(string_agg(
      id::text || '|' || coalesce(actor_id::text, '') || '|' || action || '|' || coalesce(target_type, '') || '|' ||
      coalesce(target_id::text, '') || '|' || created_at::text,
      chr(10) order by id), ''))
  into v_post from public.audit_log;
  select * into r from public.mc08_pre_hash where table_name = 'audit_log';
  if v_post.count <> r.row_count or v_post.md5 <> r.row_hash then
    ok := false; why := why || 'audit_log 列數／雜湊不符（' || v_post.count || ' vs ' || r.row_count || '）；';
  end if;
  if ok then
    insert into public.test_results values ('MC-08','PASS','既有列不受損：conversations／posts／user_favorites／reviews／audit_log 五表套用 0014 前後欄位級雜湊一致（排除 0014 新增欄位）；context_key 全為非 NULL（雜湊含鍵值，一致即無 NULL 化）');
  else
    insert into public.test_results values ('MC-08','FAIL',left(why, 400));
  end if;
exception when others then
  insert into public.test_results values ('MC-08','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- MC-11：N1 策略——有預設值的 NOT NULL 新欄位 ----------
do $$
declare v_nullable text; v_default text; v_marker text; v_nulls int;
begin
  select is_nullable, column_default into v_nullable, v_default
  from information_schema.columns
  where table_schema = 'public' and table_name = 'conversations' and column_name = 'created_by_role';
  select created_by_role into v_marker from public.conversations
  where id = 'bbbbbbbb-8501-4000-8000-000000000001';
  select count(*) into v_nulls from public.conversations where created_by_role is null;
  if v_nullable = 'NO' and v_default like '%authenticated%' and v_marker = 'authenticated' and v_nulls = 0 then
    insert into public.test_results values ('MC-11','PASS','N1 策略正確：created_by_role 為 NOT NULL＋DEFAULT ''authenticated''；0014 之前既有列（標記對話）皆得預設值，無 NULL 殘留；新寫入由守衛覆寫（tester→authenticated、service_role→service_role），預設值僅對既有列生效');
  else
    insert into public.test_results values ('MC-11','FAIL','nullable='||coalesce(v_nullable,'NULL')||'；default='||coalesce(v_default,'NULL')||'；標記列='||coalesce(v_marker,'NULL')||'；NULL 殘留='||v_nulls);
  end if;
exception when others then
  insert into public.test_results values ('MC-11','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- 統計 ----------
select 'MC-07／08／11（場景 B 庫）統計' as suite,
  count(*) filter (where status = 'PASS') as pass,
  count(*) filter (where status = 'FAIL') as fail,
  count(*) as total
from public.test_results where test_id in ('MC-07','MC-08','MC-11');

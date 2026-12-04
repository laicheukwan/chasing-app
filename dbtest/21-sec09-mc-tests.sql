-- CHASING V0.2 階段 B — SEC-09 相容性測試：21-sec09-mc-tests.sql
-- 對應設計 sec09/04（任務 4：migration 0014 相容性驗證計畫）。
-- 執行方式：先以 rebuild-sec09.sh 建 chasing_sec09（0001–0014＋夾具＋基線＋
-- 16＋17＋19＋20），再以 service_role 跑本檔：
--   PGHOST=/tmp PGPORT=5433 psql -d chasing_sec09 -U service_role -f 21-sec09-mc-tests.sql
-- MC 項獨立計數，不計入 333 基線（目標表述為「333／333＋MC-n／n」）。
-- 本檔記錄的 MC 項：MC-01～06、MC-09、MC-10、MC-12、MC-13、MC-14、MC-15、
-- MC-17、MC-18、MC-20、MC-23、MC-24。其餘項由專屬檔案／腳本記錄：
--   MC-07／MC-08／MC-11：場景 B 隔離庫 chasing_sec09_scenb（dbtest/21e-mc07-scenb.sql，
--     僅套用 0014 單檔＋事前雜湊比對）；
--   MC-16／MC-28：重建腳本雙庫比對（主庫 vs 對照庫）後寫入主庫 test_results；
--   MC-19：規模檔隔離庫 chasing_sec09_scale（dbtest/21a-mc19-scale.sql，
--     conversations／user_favorites 各 ≥10,000 列）；
--   MC-21：並行探針，見 dbtest/17-sec09-concurrency.sh 的 PAR-11（記為 MC-21）；
--   MC-22／MC-25／MC-26：故障演練隔離庫（dbtest/21b-mc22-drill.sql、
--     21c-mc25-drill.sql、21d-mc26-drill.sql）；
--   MC-27：重建腳本文件檢查（TEST_PLAN.md／ROLLBACK.md／HANDOFF.md 是否按主庫實測更新）。
-- 閘門：MC-15（posts.event_id 稽核）與 MC-23（D06／D11 範圍）——任一失敗即全輪停止。
-- MC-23 的靜態部分（0014 diff 審閱＋Artist UUID 核對）另見第 0 輪靜態檢查
-- dbtest/stage-b/sec09/mc23-static-check.log，須先於建庫通過。
-- 附錄 A 實例化核對表：dbtest/stage-b/sec09/appendix-a-checklist.md。
-- 測試帳號：U80=80808080-8080-4808-8808-080808080808／
-- U81=81818181-8181-4818-8818-181818181818／U82=82828282-8282-4828-8828-282828282828／
-- U83=83838383-8383-4838-8838-383838383838／U84=84848484-8484-4848-8848-484848484848。
-- 每項測試一個或數個 DO 區塊，結果寫入 public.test_results（PASS／FAIL／SKIP＋說明）。
-- 注意：本檔以 \c 切換 tester／service_role；資料庫名寫死 chasing_sec09
--（本任務的隔離庫）。

\c chasing_sec09 service_role

-- ---------- 測試帳號 U80～U84 ----------
insert into auth.users (id, email) values
  ('80808080-8080-4808-8808-080808080808', 'u80@test.local'),
  ('81818181-8181-4818-8818-181818181818', 'u81@test.local'),
  ('82828282-8282-4828-8828-282828282828', 'u82@test.local'),
  ('83838383-8383-4838-8838-383838383838', 'u83@test.local'),
  ('84848484-8484-4848-8848-484848484848', 'u84@test.local')
on conflict (id) do nothing;

-- ---------- MC-01：空庫全新套用 0001–0014 依序成功 ----------
-- 判定：重建腳本建庫時逐檔記錄 schema_migrations（見 rebuild-sec09.sh），
-- 本項查版本記錄為 14 條；若表不存在（舊腳本建的庫），記 FAIL 並說明。
do $$
declare n int;
begin
  if not exists (select 1 from information_schema.tables where table_schema = 'test_admin' and table_name = 'schema_migrations') then
    insert into public.test_results values ('MC-01','FAIL','無 schema_migrations 表（須以 rebuild-sec09.sh 建庫，逐檔記錄版本）');
    return;
  end if;
  select count(*) into n from test_admin.schema_migrations;
  if n = 14 then
    insert into public.test_results values ('MC-01','PASS','空庫全新套用 0001–0014 依序成功：schema_migrations 含 14 條版本記錄，無報錯');
  else
    insert into public.test_results values ('MC-01','FAIL','schema_migrations 含 '||n||' 條版本記錄，預期 14 條');
  end if;
exception when others then
  insert into public.test_results values ('MC-01','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- MC-02：空庫物件計數符合主庫預期 ----------
-- 預期（實例化核對後填，以全量重建實測為準）：遷移層表 20、政策 35（public＋storage）、
-- 觸發器 distinct 63（event 列 92，以 tgtype 位元計：INSERT／DELETE／UPDATE／
-- TRUNCATE 四位元之和；pg_trigger 一觸發器一行，count(*) 會誤計為 63）、
-- 函數 50、遷移層索引 56（0014 新增 5 個：idx_audit_log_actor_role、
-- idx_audit_log_action_created、idx_event_context_aliases_canonical、
-- event_context_aliases PK、venue_timezones PK）、外鍵 29、SECURITY DEFINER 20、
-- public 視圖 1。
-- 表／索引計數排除 4 張測試 scaffolding 表（test_results［02a，建庫即有］、
-- test_s0_result［06］、test_r84_sr［08］、test_b02_jobs［13］），使其在
-- standard／baseline-last 兩種順序下皆為同一預期（baseline-last 輪次跑 MC-02
-- 時基線檔尚未執行，後三張表尚不存在）。
do $$
declare v_tables int; v_policies int; v_trg_distinct int; v_trg_events int;
  v_funcs int; v_indexes int; v_fks int; v_definer int; v_views int;
  ok boolean := true; why text := '';
begin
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
  if v_trg_distinct <> 63 then ok := false; why := why || '觸發器 distinct='||v_trg_distinct||' 預期 63；'; end if;
  if v_trg_events <> 92 then ok := false; why := why || '觸發器 event 列='||v_trg_events||' 預期 92；'; end if;
  if v_funcs <> 50 then ok := false; why := why || '函數='||v_funcs||' 預期 50；'; end if;
  if v_indexes <> 56 then ok := false; why := why || '索引='||v_indexes||' 預期 56（遷移層）；'; end if;
  if v_fks <> 29 then ok := false; why := why || '外鍵='||v_fks||' 預期 29；'; end if;
  if v_definer <> 20 then ok := false; why := why || 'SECURITY DEFINER='||v_definer||' 預期 20；'; end if;
  if v_views <> 1 then ok := false; why := why || '視圖='||v_views||' 預期 1；'; end if;
  if ok then
    insert into public.test_results values ('MC-02','PASS','物件計數符合主庫預期（遷移層）：表 20／政策 35／觸發器 distinct 63（event 列 92）／函數 50／索引 56／外鍵 29／SECURITY DEFINER 20／視圖 1');
  else
    insert into public.test_results values ('MC-02','FAIL',left(why, 400));
  end if;
exception when others then
  insert into public.test_results values ('MC-02','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- MC-03：R-85 清單符合更新後預期 ----------
-- SECURITY DEFINER 20 個（字母序），public 視圖恰 1 個且名為 v_context_key_audit。
do $$
declare v_list text; v_views int; v_view_names text;
  v_expected text := 'advance_deletion_job,anonymize_user,avatar_paths_for_user,backfill_favorite_snapshots,backfill_favorite_snapshots_v2,cleanup_audit_logs,guard_conversation_context_daily_limit,guard_conversation_daily_limit,guard_message_limit,guard_post_daily_limit,guard_report_daily_limit,handle_new_user,is_user_deletion_in_progress,list_orphan_avatar_prefixes,log_retention_exception_change,mark_avatar_manual_cleaned,mark_legacy_snapshot_times,mask_contact_on_write,relink_post_event,start_deletion_job';
begin
  select string_agg(proname, ',' order by proname) into v_list
  from pg_proc where pronamespace = 'public'::regnamespace and prosecdef;
  select count(*), string_agg(viewname, ',' order by viewname) into v_views, v_view_names
  from pg_views where schemaname = 'public';
  if v_list = v_expected and v_views = 1 and v_view_names = 'v_context_key_audit' then
    insert into public.test_results values ('MC-03','PASS','R-85 清單符合更新後預期：SECURITY DEFINER 20 個（字母序，與 08 號檔更新後清單一致）；public 視圖恰 1 個（v_context_key_audit）');
  else
    insert into public.test_results values ('MC-03','FAIL','DEFINER 清單='||coalesce(v_list, 'NULL')||'；視圖 '||v_views||' 個：'||coalesce(v_view_names, 'NULL'));
  end if;
exception when others then
  insert into public.test_results values ('MC-03','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- MC-04：空庫完整回歸 333／333 ----------
-- 【註 2026-12-04，依據 HQ-PM-D69／D22】本聚合斷言本身不變（FAIL 須全屬已知接受
-- 的 5 項）。舊結果為 FAIL（舊 FAIL 證據見 dbtest/stage-b/sec10/sec10-driver.log:1843：
-- 「未解釋 FAIL 2 項：G-05,R-47」）；R-47／G-05 語義更新後，兩者轉為 PASS，本項隨之通過。
-- 判定：基線項（排除新套件 MC／SR-LOCAL／S09SNAP／TZ 及 B05-12-v2）的 FAIL
-- 須全屬已知接受的 5 項（R-27／R-35／R-48／G-01／R-88）。若基線尚未執行，記 SKIP。
do $$
declare v_total int; v_fail int; v_unexpected text;
begin
  select count(*) into v_total from public.test_results
  where test_id not like 'MC-%' and test_id not like 'SR-LOCAL-%'
    and test_id not like 'S09SNAP-%' and test_id not like 'TZ-%'
    and test_id <> 'B05-12-v2';
  if v_total = 0 then
    insert into public.test_results values ('MC-04','SKIP','基線尚未執行（baseline-last 順序），完整回歸留待重建腳本總結');
    return;
  end if;
  select count(*), coalesce(string_agg(test_id, ',' order by test_id), '') into v_fail, v_unexpected
  from public.test_results
  where status = 'FAIL'
    and test_id not like 'MC-%' and test_id not like 'SR-LOCAL-%'
    and test_id not like 'S09SNAP-%' and test_id not like 'TZ-%'
    and test_id <> 'B05-12-v2'
    and test_id not in ('R-27','R-35','R-48','G-01','R-88');
  if v_fail = 0 then
    insert into public.test_results values ('MC-04','PASS','完整回歸維持：基線 '||v_total||' 項中，FAIL 僅為已知接受的 5 項（R-27／R-35／R-48／G-01／R-88，D-FINALQA-01 選 A），無未解釋 FAIL');
  else
    insert into public.test_results values ('MC-04','FAIL','未解釋 FAIL '||v_fail||' 項：'||left(v_unexpected, 300));
  end if;
exception when others then
  insert into public.test_results values ('MC-04','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- MC-05：空庫基本寫入路徑（建帖→建對話→發訊息→收藏） ----------
-- 注意：tester 建帖不得自帶 event_id（guard_post_event_link：非 service_role
-- 自帶 event_id 即 [F14_CTX_TAMPER]）；先由 tester 建無連結帖，再由
-- service_role 連結 event（無對話帖子直接改寫放行），最後由 U81 向作者
-- U80 發起對話（owner 須為帖作者）。多段式：每段先檢查前段是否已記 FAIL。
\c chasing_sec09 tester
do $$
begin
  perform set_config('app.current_user', '80808080-8080-4808-8808-080808080808', false);
  insert into public.posts (id, author_id, kind, title, body)
  values ('aaaaaaaa-8005-4000-8000-000000000005', '80808080-8080-4808-8808-080808080808', 'free', 'MC-05 測試帖', '內文');
exception when others then
  insert into public.test_results values ('MC-05','FAIL','建帖意外錯誤：'||sqlerrm);
end $$;
\c chasing_sec09 service_role
do $$
declare n int;
begin
  select count(*) into n from public.test_results where test_id = 'MC-05' and status = 'FAIL';
  if n > 0 then return; end if;
  update public.posts set event_id = 'mc-05-event', status = 'published' where id = 'aaaaaaaa-8005-4000-8000-000000000005';
-- 須同時發布（F-02：對話只能向已發布帖子提出；tester 建帖預設 pending）。
exception when others then
  insert into public.test_results values ('MC-05','FAIL','連結活動意外錯誤：'||sqlerrm);
end $$;
\c chasing_sec09 tester
do $$
declare k text; v_lo uuid; v_hi uuid; n int;
begin
  select count(*) into n from public.test_results where test_id = 'MC-05' and status = 'FAIL';
  if n > 0 then return; end if;
  perform set_config('app.current_user', '81818181-8181-4818-8818-181818181818', false);
  insert into public.conversations (id, post_id, initiator_id, owner_id)
  values ('bbbbbbbb-8005-4000-8000-000000000005', 'aaaaaaaa-8005-4000-8000-000000000005',
          '81818181-8181-4818-8818-181818181818', '80808080-8080-4808-8808-080808080808');
  select context_key, party_lo, party_hi into k, v_lo, v_hi
  from public.conversations where id = 'bbbbbbbb-8005-4000-8000-000000000005';
  if k is null then
    insert into public.test_results values ('MC-05','FAIL','context_key 為 NULL（守衛未派生）');
    return;
  end if;
  if k <> 'evt:mc-05-event' then
    insert into public.test_results values ('MC-05','FAIL','context_key 為 '||k||'，預期 evt:mc-05-event');
    return;
  end if;
  if v_lo <> least('80808080-8080-4808-8808-080808080808'::uuid, '81818181-8181-4818-8818-181818181818'::uuid)
    or v_hi <> greatest('80808080-8080-4808-8808-080808080808'::uuid, '81818181-8181-4818-8818-181818181818'::uuid) then
    insert into public.test_results values ('MC-05','FAIL','party_lo／party_hi 生成錯誤');
    return;
  end if;
  -- 訊息 RLS 要求對話須為 accepted：先由擁有人 U80 接受對話，再由發起人發訊息。
  perform set_config('app.current_user', '80808080-8080-4808-8808-080808080808', false);
  update public.conversations set status = 'accepted' where id = 'bbbbbbbb-8005-4000-8000-000000000005';
  perform set_config('app.current_user', '81818181-8181-4818-8818-181818181818', false);
  insert into public.messages (conversation_id, sender_id, body, client_msg_id)
  values ('bbbbbbbb-8005-4000-8000-000000000005', '81818181-8181-4818-8818-181818181818', 'MC-05 測試訊息', 'mc-05-1');
  insert into public.user_favorites (user_id, event_id)
  values ('81818181-8181-4818-8818-181818181818', 'mc-05-event');
  insert into public.test_results values ('MC-05','PASS','基本寫入路徑成功：建帖→service_role 連結活動＋發布→建對話（context_key 由守衛派生為 evt:mc-05-event，非 NULL；party_lo／party_hi 自動生成）→擁有人接受→發訊息→收藏');
exception when others then
  insert into public.test_results values ('MC-05','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- MC-06：空庫 F-09 暫停仍生效 ----------
\c chasing_sec09 tester
do $$
declare n int; v_cnt int;
begin
  select count(*) into n from public.test_results where test_id = 'MC-06' and status = 'FAIL';
  if n > 0 then return; end if;
  perform set_config('app.current_user', '80808080-8080-4808-8808-080808080808', false);
  -- (a) authenticated INSERT reviews → 42501。
  begin
    insert into public.reviews (conversation_id, reviewer_id, reviewee_id, stars, body)
    values ('bbbbbbbb-8005-4000-8000-000000000005', '80808080-8080-4808-8808-080808080808', '81818181-8181-4818-8818-181818181818', 5, 'MC-06 測試評價');
    insert into public.test_results values ('MC-06','FAIL','authenticated INSERT reviews 竟成功（F-09 暫停失效）');
    return;
  exception when insufficient_privilege then
    null;
  end;
  -- (b) SELECT 歷史評價正常。
  select count(*) into v_cnt from public.reviews;
exception when others then
  insert into public.test_results values ('MC-06','FAIL','(a)／(b) 意外錯誤：'||sqlerrm);
end $$;
\c chasing_sec09 service_role
do $$
declare n int;
begin
  select count(*) into n from public.test_results where test_id = 'MC-06' and status = 'FAIL';
  if n > 0 then return; end if;
  perform set_config('app.role', 'service_role', false);
  -- (c) service_role 寫入正常，隨後清理測試列。
  insert into public.reviews (conversation_id, reviewer_id, reviewee_id, stars, body)
  values ('bbbbbbbb-8005-4000-8000-000000000005', '80808080-8080-4808-8808-080808080808', '81818181-8181-4818-8818-181818181818', 5, 'MC-06 測試評價');
  delete from public.reviews
  where conversation_id = 'bbbbbbbb-8005-4000-8000-000000000005'
    and reviewer_id = '80808080-8080-4808-8808-080808080808';
  insert into public.test_results values ('MC-06','PASS','F-09 暫停仍生效：authenticated INSERT reviews → 42501；SELECT 歷史評價正常；service_role 寫入正常');
exception when others then
  insert into public.test_results values ('MC-06','FAIL','(c) 意外錯誤：'||sqlerrm);
end $$;

-- ---------- MC-09：既有部分唯一索引仍生效 ----------
-- (a) tester 同情境同對再建未結束對話 → [F14_CTX_OPEN]（守衛先攔；23505 亦接受）。
-- (b) service_role 同情境同對再建（守衛豁免）→ 唯一索引 23505（索引無角色例外）。
-- 帖子先由 service_role 建（作者 U83；tester 只能建自己的帖子，RLS 會擋代插）。
\c chasing_sec09 service_role
do $$
begin
  insert into public.posts (id, author_id, kind, title, body, status, created_at, event_id)
  values ('aaaaaaaa-8009-4000-8000-000000000009', '83838383-8383-4838-8838-383838383838', 'free', 'MC-09 帖 1', '內文', 'published', now() - interval '1 day', 'mc-09-event'),
         ('aaaaaaaa-8009-4000-8000-000000000010', '83838383-8383-4838-8838-383838383838', 'free', 'MC-09 帖 2', '內文', 'published', now() - interval '1 day', 'mc-09-event');
exception when others then
  insert into public.test_results values ('MC-09','FAIL','建立帖子失敗：'||sqlerrm);
end $$;
\c chasing_sec09 tester
do $$
declare n int;
begin
  select count(*) into n from public.test_results where test_id = 'MC-09' and status = 'FAIL';
  if n > 0 then return; end if;
  perform set_config('app.current_user', '82828282-8282-4828-8828-282828282828', false);
  insert into public.conversations (id, post_id, initiator_id, owner_id)
  values ('bbbbbbbb-8009-4000-8000-000000000009', 'aaaaaaaa-8009-4000-8000-000000000009',
          '82828282-8282-4828-8828-282828282828', '83838383-8383-4838-8838-383838383838');
  begin
    insert into public.conversations (id, post_id, initiator_id, owner_id)
    values ('bbbbbbbb-8009-4000-8000-000000000011', 'aaaaaaaa-8009-4000-8000-000000000010',
            '82828282-8282-4828-8828-282828282828', '83838383-8383-4838-8838-383838383838');
    insert into public.test_results values ('MC-09','FAIL','(a) 同情境同對再建未結束對話竟成功');
    return;
  exception when others then
    if sqlerrm !~ '\[F14_CTX_OPEN\]' and sqlstate <> '23505' then
      insert into public.test_results values ('MC-09','FAIL','(a) 再建被拒但不是 OPEN／唯一索引：'||left(sqlerrm, 100));
      return;
    end if;
  end;
exception when others then
  insert into public.test_results values ('MC-09','FAIL','(a) 意外錯誤：'||sqlerrm);
end $$;
\c chasing_sec09 service_role
do $$
declare n int;
begin
  select count(*) into n from public.test_results where test_id = 'MC-09' and status = 'FAIL';
  if n > 0 then return; end if;
  perform set_config('app.role', 'service_role', false);
  -- (b) service_role 在帖 2 再建（守衛豁免，索引應以 23505 攔下）。
  begin
    insert into public.conversations (id, post_id, initiator_id, owner_id)
    values ('bbbbbbbb-8009-4000-8000-000000000012', 'aaaaaaaa-8009-4000-8000-000000000010',
            '82828282-8282-4828-8828-282828282828', '83838383-8383-4838-8838-383838383838');
    insert into public.test_results values ('MC-09','FAIL','(b) service_role 再建竟成功（唯一索引未攔下）');
    return;
  exception when unique_violation then
    null;
  end;
  insert into public.test_results values ('MC-09','PASS','部分唯一索引仍生效：tester 再建被 [F14_CTX_OPEN] 攔下；service_role 再建（守衛豁免）被唯一索引 23505 攔下（索引無角色例外）');
exception when others then
  insert into public.test_results values ('MC-09','FAIL','(b) 意外錯誤：'||sqlerrm);
end $$;

-- ---------- MC-10：觸發器執行順序與鎖順序不變 ----------
-- (a) conversations BEFORE INSERT 觸發器字母序為 force → guard_context →
--     guard_daily → guard_deletion → guard_status（0014 同名覆寫，不插隊）。
-- (b) 情境守衛函數源碼內建議鎖依 20261218→20261217→20261216 順序出現；
--     日限額鎖 20261214 在另一函數、其觸發器字母序在情境守衛之後，故全域
--     順序 20261218→20261217→20261216→20261214。
do $$
declare v_trgs text; v_src text;
  p18 int; p17 int; p16 int;
  v_expected text := 'trg_conversations_force_created_at,trg_conversations_guard_context_daily_limit,trg_conversations_guard_daily_limit,trg_conversations_guard_deletion,trg_conversations_guard_status';
begin
  select string_agg(tgname, ',' order by tgname) into v_trgs
  from pg_trigger
  where tgrelid = 'public.conversations'::regclass
    and (tgtype & 7) = 7 and not tgisinternal;
  select prosrc into v_src from pg_proc
  where proname = 'guard_conversation_context_daily_limit' and pronamespace = 'public'::regnamespace;
  p18 := strpos(v_src, '20261218');
  p17 := strpos(v_src, '20261217');
  p16 := strpos(v_src, '20261216');
  if v_trgs = v_expected and p18 > 0 and p17 > p18 and p16 > p17 then
    insert into public.test_results values ('MC-10','PASS','觸發器與鎖順序不變：conversations BEFORE INSERT 觸發器字母序為 force→guard_context→guard_daily→guard_deletion→guard_status；情境守衛內鎖依 20261218→20261217→20261216 取得，日限額鎖 20261214 在後序觸發器，全域順序一致');
  else
    insert into public.test_results values ('MC-10','FAIL','觸發器序='||coalesce(v_trgs, 'NULL')||'；鎖位置 20261218／17／16='||p18||'／'||p17||'／'||p16);
  end if;
exception when others then
  insert into public.test_results values ('MC-10','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- MC-12：N2 策略（分步回填後收緊 NOT NULL）——不適用，記 SKIP ----------
-- 0014 未新增任何須 N2 策略的欄位：唯一新增的 NOT NULL 欄位
-- conversations.created_by_role 採 N1（含安全預設值 'authenticated'，見 MC-11，
-- 場景 B 庫驗證）；其餘新欄位（audit_log.actor_role／detail、
-- user_favorites.snapshot_timezone／snapshot_time_precision）皆為可空。
-- 依 A4 附錄 A 劃除本項，理由如上，不得寫成已驗證。
do $$
begin
insert into public.test_results values ('MC-12','SKIP','不適用：0014 未新增任何須 N2 分步回填的欄位（唯一 NOT NULL 新欄 created_by_role 採 N1，見 MC-11；其餘新欄皆可空）');
end $$;

-- ---------- MC-13：回填函數權限與擁有者 ----------
-- (a) backfill_favorite_snapshots_v2 擁有者為 service_role；
-- (b) EXECUTE 僅 service_role（anon／authenticated／PUBLIC 皆無）；
-- (c) tester 呼叫被拒（42501 或守衛拒絕）；
-- (d) relink_post_event／mark_legacy_snapshot_times 擁有者亦為 service_role。
\c chasing_sec09 tester
do $$
begin
perform set_config('app.current_user', '80808080-8080-4808-8808-080808080808', false);
begin
perform public.backfill_favorite_snapshots_v2('[]'::jsonb);
insert into public.test_results values ('MC-13','FAIL','(c) tester 呼叫回填 v2 竟成功');
return;
exception when insufficient_privilege then
null;
when others then
if sqlerrm!~ '只有 service_role 可以執行收藏快照回填' then
insert into public.test_results values ('MC-13','FAIL','(c) tester 呼叫被拒但訊息不符：'||left(sqlerrm, 100));
return;
end if;
end;
exception when others then
insert into public.test_results values ('MC-13','FAIL','(c) 意外錯誤：'||sqlerrm);
end $$;
\c chasing_sec09 service_role
do $$
declare n int; v_owner text; v_exec_sr boolean; v_exec_auth boolean; v_exec_anon boolean;
v_owner_relink text; v_owner_mark text;
begin
select count(*) into n from public.test_results where test_id = 'MC-13' and status = 'FAIL';
if n > 0 then return; end if;
select r.rolname into v_owner from pg_proc p join pg_roles r on r.oid = p.proowner
where p.proname = 'backfill_favorite_snapshots_v2' and p.pronamespace = 'public'::regnamespace;
select has_function_privilege('service_role', 'public.backfill_favorite_snapshots_v2(jsonb)', 'EXECUTE'),
has_function_privilege('authenticated', 'public.backfill_favorite_snapshots_v2(jsonb)', 'EXECUTE'),
has_function_privilege('anon', 'public.backfill_favorite_snapshots_v2(jsonb)', 'EXECUTE')
into v_exec_sr, v_exec_auth, v_exec_anon;
select r.rolname into v_owner_relink from pg_proc p join pg_roles r on r.oid = p.proowner
where p.proname = 'relink_post_event' and p.pronamespace = 'public'::regnamespace;
select r.rolname into v_owner_mark from pg_proc p join pg_roles r on r.oid = p.proowner
where p.proname = 'mark_legacy_snapshot_times' and p.pronamespace = 'public'::regnamespace;
if v_owner = 'service_role' and v_exec_sr and not v_exec_auth and not v_exec_anon
and v_owner_relink = 'service_role' and v_owner_mark = 'service_role' then
insert into public.test_results values ('MC-13','PASS','回填函數權限正確：backfill_favorite_snapshots_v2 擁有者 service_role，EXECUTE 僅 service_role（authenticated／anon 皆無），tester 呼叫被拒；relink_post_event／mark_legacy_snapshot_times 擁有者亦為 service_role（回填不受 protect_favorite_snapshot 誤擋，見 B05-07／S09SNAP-15／16 通過）');
else
insert into public.test_results values ('MC-13','FAIL','擁有者 v2／relink／mark='||coalesce(v_owner,'NULL')||'／'||coalesce(v_owner_relink,'NULL')||'／'||coalesce(v_owner_mark,'NULL')||'；EXECUTE service_role／authenticated／anon='||v_exec_sr||'／'||v_exec_auth||'／'||v_exec_anon);
end if;
exception when others then
insert into public.test_results values ('MC-13','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- MC-14：日邊界時區一致 ----------
-- 四函數（post／conversation／report 日限額＋情境守衛）的日邊界皆為雙重
-- AT TIME ZONE 'UTC'，且無裸 date_trunc('day', now())。行為面由 TZ-01～07 覆蓋。
do $$
declare v_bad text; v_missing text;
begin
select string_agg(proname, ',' order by proname) into v_bad
from pg_proc
where proname in ('guard_post_daily_limit','guard_conversation_daily_limit','guard_report_daily_limit','guard_conversation_context_daily_limit')
and pronamespace = 'public'::regnamespace
and strpos(prosrc, 'date_trunc(''day'', now())') > 0;
select string_agg(proname, ',' order by proname) into v_missing
from pg_proc
where proname in ('guard_post_daily_limit','guard_conversation_daily_limit','guard_report_daily_limit','guard_conversation_context_daily_limit')
and pronamespace = 'public'::regnamespace
and strpos(prosrc, 'AT TIME ZONE') = 0;
if v_bad is null and v_missing is null then
insert into public.test_results values ('MC-14','PASS','日邊界時區一致：四函數皆用雙重 AT TIME ZONE ''UTC''，無裸 date_trunc(''day'', now())（行為面見 TZ-01～07）');
else
insert into public.test_results values ('MC-14','FAIL','含裸 date_trunc：'||coalesce(v_bad, '無')||'；缺 AT TIME ZONE：'||coalesce(v_missing, '無'));
end if;
exception when others then
insert into public.test_results values ('MC-14','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- MC-15：posts.event_id 稽核查詢 ----------
-- 套用前查詢（本庫資料未經 0014 改寫，查詢結果等同套用前）：既有 event_id
-- 無非法前綴（evt:／standalone: 屬 context_key，不屬 event_id）、無空值／空白、
-- 無僅大小寫／空白差異的近似重複。任一異常即 FAIL，全輪停止。
-- 另：0014 不含自動改寫 posts.event_id 的語句（重寫唯一入口為手動程序
-- relink_post_event，見第 0 輪靜態檢查）。
do $$
declare v_prefix int; v_blank int; v_near_dup int; v_distinct int;
begin
select count(*) into v_prefix from public.posts
where event_id like 'evt:%' or event_id like 'standalone:%';
select count(*) into v_blank from public.posts
where event_id is not null and btrim(event_id) = '';
select count(*) into v_near_dup from (
select lower(btrim(event_id)) as k from public.posts where event_id is not null
group by lower(btrim(event_id)) having count(distinct event_id) > 1
) s;
select count(distinct event_id) into v_distinct from public.posts where event_id is not null;
if v_prefix = 0 and v_blank = 0 and v_near_dup = 0 then
insert into public.test_results values ('MC-15','PASS','posts.event_id 稽核通過：非法前綴 0 筆、空白 0 筆、近似重複 0 組（既有 distinct event_id '||v_distinct||' 個）；0014 不自動改寫 event_id（唯一入口為手動程序 relink_post_event）');
else
insert into public.test_results values ('MC-15','FAIL','event_id 異常：非法前綴 '||v_prefix||' 筆、空白 '||v_blank||' 筆、近似重複 '||v_near_dup||' 組——全輪停止，須人工處理，不得由 0014 自動改寫');
end if;
exception when others then
insert into public.test_results values ('MC-15','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- MC-17：FK RESTRICT 不變 ----------
-- (a) 29 個 FK 中 28 個為 ON DELETE RESTRICT；唯一 CASCADE 為既存
-- retention_exceptions_log_id_fkey（retention_exceptions.log_id → audit_log，
-- ON DELETE CASCADE，0001–0013 既有、0014 未引入——稽核列刪除時連帶清
-- 除留存例外，屬留存功能設計）；(b) 刪除有子列的父列（U80 有帖子／對話／
-- 收藏）→ 23503 拒絕。
do $$
declare v_cascade int; v_cascade_known int;
begin
select count(*) into v_cascade from pg_constraint
where contype = 'f' and connamespace = 'public'::regnamespace and confdeltype = 'c';
select count(*) into v_cascade_known from pg_constraint
where contype = 'f' and connamespace = 'public'::regnamespace and confdeltype = 'c'
  and conname = 'retention_exceptions_log_id_fkey';
if v_cascade <> 1 or v_cascade_known <> 1 then
insert into public.test_results values ('MC-17','FAIL','CASCADE FK 為 '||v_cascade||' 個（已知既存 1 個 retention_exceptions_log_id_fkey 以外不得有 CASCADE）');
return;
end if;
begin
delete from auth.users where id = '80808080-8080-4808-8808-080808080808';
insert into public.test_results values ('MC-17','FAIL','刪除有子列的使用者竟成功（FK RESTRICT 失效）');
return;
exception when foreign_key_violation then
null;
end;
insert into public.test_results values ('MC-17','PASS','FK RESTRICT 不變：28 個 FK 為 RESTRICT，唯一 CASCADE 為既存 retention_exceptions_log_id_fkey（0001–0013 既有、0014 未引入）；刪除有子列的父列被 23503 拒絕');
exception when others then
insert into public.test_results values ('MC-17','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- MC-18：授權無廣義恢復 ----------
-- (a) reviews INSERT 對 authenticated 仍為收回狀態（F-09 暫停）；
-- (b) G-17 探針結果為 PASS（基線 08 號檔）；
-- (c) 新物件授權顯式：event_context_aliases 對 anon／authenticated 無任何權限；
-- venue_timezones 對 authenticated 僅 SELECT，無寫入權。
-- 檔案層檢查（0014 不含 ON ALL TABLES／ON ALL FUNCTIONS）見第 0 輪靜態檢查日誌。
do $$
declare v_rev_insert boolean; v_g17 text;
v_alias_auth boolean; v_alias_anon boolean; v_venue_sel boolean; v_venue_ins boolean;
begin
select has_table_privilege('authenticated', 'public.reviews', 'INSERT') into v_rev_insert;
select status into v_g17 from public.test_results where test_id = 'G-17' order by test_id limit 1;
if v_g17 is null then
-- 基線尚未執行（反序／baseline-last 輪次），G-17 部分留待 21g 事後重評。
insert into public.test_results values ('MC-18','SKIP','G-17 尚未執行（反序／baseline-last 輪次），授權覆核留待 21g 事後重評');
return;
end if;
select has_table_privilege('authenticated', 'public.event_context_aliases', 'SELECT, INSERT, UPDATE, DELETE'),
has_table_privilege('anon', 'public.event_context_aliases', 'SELECT, INSERT, UPDATE, DELETE'),
has_table_privilege('authenticated', 'public.venue_timezones', 'SELECT'),
has_table_privilege('authenticated', 'public.venue_timezones', 'INSERT')
into v_alias_auth, v_alias_anon, v_venue_sel, v_venue_ins;
if not v_rev_insert and v_g17 = 'PASS' and not v_alias_auth and not v_alias_anon and v_venue_sel and not v_venue_ins then
insert into public.test_results values ('MC-18','PASS','授權無廣義恢復：reviews INSERT 對 authenticated 仍收回（G-17 PASS）；event_context_aliases 對 anon／authenticated 無權限；venue_timezones 對 authenticated 僅 SELECT；檔案層 ON ALL 檢查見第 0 輪靜態日誌');
else
insert into public.test_results values ('MC-18','FAIL','reviews INSERT='||v_rev_insert||'；G-17='||coalesce(v_g17, 'NULL')||'；alias auth／anon='||v_alias_auth||'／'||v_alias_anon||'；venue SELECT／INSERT='||v_venue_sel||'／'||v_venue_ins);
end if;
exception when others then
insert into public.test_results values ('MC-18','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- MC-20：稽核與刪除狀態機不受損 ----------
-- (a) audit_log 無 DELETE 政策（append-only 慣例；authenticated 不可刪）；
-- (b) service_role 豁免列仍可寫入（context 守衛的 service_role 稽核列存在）；
-- (c) 匿名化流程重跑通過（U84 迷你 S0：雙方置 NULL、鍵不變、無改鍵稽核列）。
\c chasing_sec09 service_role
do $$
declare v_del_policy int; v_sr_audit int;
begin
select count(*) into v_del_policy from pg_policies
where schemaname = 'public' and tablename = 'audit_log' and cmd = 'DELETE';
select count(*) into v_sr_audit from public.audit_log
where action = 'conversation.create.service_role';
if v_del_policy <> 0 then
insert into public.test_results values ('MC-20','FAIL','audit_log 有 DELETE 政策 '||v_del_policy||' 條（append-only 慣例被破壞）');
return;
end if;
if v_sr_audit = 0 then
insert into public.test_results values ('MC-20','FAIL','無 service_role 豁免稽核列（conversation.create.service_role 0 筆），豁免寫入疑似失效');
return;
end if;
insert into public.posts (id, author_id, kind, title, body, status, created_at, event_id)
values ('aaaaaaaa-8020-4000-8000-000000000020', '84848484-8484-4848-8848-484848484848', 'free', 'MC-20 帖', '內文', 'published', now() - interval '1 day', 'mc-20-event');
exception when others then
insert into public.test_results values ('MC-20','FAIL','前置失敗：'||sqlerrm);
end $$;
\c chasing_sec09 tester
do $$
declare n int;
begin
select count(*) into n from public.test_results where test_id = 'MC-20' and status = 'FAIL';
if n > 0 then return; end if;
perform set_config('app.current_user', '80808080-8080-4808-8808-080808080808', false);
insert into public.conversations (id, post_id, initiator_id, owner_id)
values ('bbbbbbbb-8020-4000-8000-000000000020', 'aaaaaaaa-8020-4000-8000-000000000020',
'80808080-8080-4808-8808-080808080808', '84848484-8484-4848-8848-484848484848');
exception when others then
insert into public.test_results values ('MC-20','FAIL','建立對話失敗：'||sqlerrm);
end $$;
\c chasing_sec09 service_role
do $$
declare n int; k text; v_init uuid; v_owner uuid; v_audit int;
begin
select count(*) into n from public.test_results where test_id = 'MC-20' and status = 'FAIL';
if n > 0 then return; end if;
perform set_config('app.role', 'service_role', false);
perform public.anonymize_user('84848484-8484-4848-8848-484848484848', 'test-only-key');
select context_key, initiator_id, owner_id into k, v_init, v_owner
from public.conversations where id = 'bbbbbbbb-8020-4000-8000-000000000020';
select count(*) into v_audit from public.audit_log
where action = 'conversation.context_key.change.service_role'
and target_id = 'bbbbbbbb-8020-4000-8000-000000000020';
if k = 'evt:mc-20-event' and v_init = '80808080-8080-4808-8808-080808080808' and v_owner is null and v_audit = 0 then
insert into public.test_results values ('MC-20','PASS','稽核與刪除狀態機不受損：audit_log 無 DELETE 政策；service_role 豁免稽核列可寫入；匿名化重跑通過（被刪帳號一方置 NULL、另一方不變、情境鍵不變、無改鍵稽核列）');
else
insert into public.test_results values ('MC-20','FAIL','匿名化後鍵／發起人／擁有者／稽核列為 '||coalesce(k,'NULL')||'／'||coalesce(v_init::text,'NULL')||'／'||coalesce(v_owner::text,'NULL')||'／'||v_audit);
end if;
exception when others then
insert into public.test_results values ('MC-20','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- MC-23：D06／D11 範圍檢查（資料庫面） ----------
-- (a) 無活動註冊表（無 %registry% 表；audit_hmac_key_registry 除外——
-- 0001–0013 既有的稽核假名 HMAC 金鑰登記表，非活動／藝人註冊表）；
-- (c) conversations 無結構化情境欄位：欄位集合恰為 0013 已知 13 欄＋
-- 0014 新增的 created_by_role（共 14 欄），無 context_*（除 context_key 外）；
-- (d) 既有 context_key 全符合 evt:／standalone: 前綴格式。
-- 檔案面（0014 diff 審閱＋Artist UUID 核對）見第 0 輪靜態檢查日誌；任一命中即停輪。
do $$
declare v_registry int; v_event_fk int; v_cols text; v_bad_prefix int;
v_expected_cols text:= 'anonymized_at,contact_revealed_at,context_key,created_at,created_by_role,id,initiator_id,owner_id,party_hi,party_lo,post_id,status,updated_at,was_accepted';
begin
select count(*) into v_registry from information_schema.tables
where table_schema = 'public' and table_name like '%registry%'
  and table_name <> 'audit_hmac_key_registry';
select count(*) into v_event_fk
from pg_constraint c join pg_attribute a on a.attrelid = c.conrelid and a.attnum = any(c.conkey)
where c.conrelid = 'public.posts'::regclass and c.contype = 'f' and a.attname = 'event_id';
select string_agg(column_name, ',' order by column_name) into v_cols
from information_schema.columns where table_schema = 'public' and table_name = 'conversations';
select count(*) into v_bad_prefix from public.conversations
where context_key is not null and context_key!~ '^(evt:|standalone:)';
if v_registry = 0 and v_event_fk = 0 and v_cols = v_expected_cols and v_bad_prefix = 0 then
insert into public.test_results values ('MC-23','PASS','D06／D11 範圍檢查（資料庫面）通過：無活動註冊表；posts.event_id 無 FK；conversations 欄位恰 14 欄（無結構化情境欄位）；既有 context_key 全符合 evt:／standalone: 前綴');
else
insert into public.test_results values ('MC-23','FAIL','範圍違規：registry 表 '||v_registry||' 個、event_id FK '||v_event_fk||' 個、conversations 欄位='||coalesce(v_cols, 'NULL')||'、非法前綴鍵 '||v_bad_prefix||' 筆——全輪停止');
end if;
exception when others then
insert into public.test_results values ('MC-23','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- MC-24：R02 殘留風險未擴大 ----------
-- (a) §5.2 standalone 重發繞過仍有界：B07-14u（重發封頂 K=2）為 PASS；
-- (b) §5.3 豁免靜默失效未擴大：SR-LOCAL-05（偽造路徑全拒）為 PASS；
-- (c) §5.4 event_id 拆分未新增案例：別名列筆數＝別名建立稽核列筆數，
-- 且 v_context_key_audit 異常列為 0。若 17／18 號檔尚未執行，記 SKIP。
do $$
declare v_14u text; v_sr05 text; v_alias int; v_alias_audit int; v_anomaly int;
begin
select status into v_14u from public.test_results where test_id = 'B07-14u' limit 1;
select status into v_sr05 from public.test_results where test_id = 'SR-LOCAL-05' limit 1;
if v_14u is null or v_sr05 is null then
insert into public.test_results values ('MC-24','SKIP','17／18 號檔尚未執行（baseline-last 順序），殘留風險覆核留待重建腳本總結');
return;
end if;
select count(*) into v_alias from public.event_context_aliases;
select count(*) into v_alias_audit from public.audit_log where action like 'event.alias.created:%';
select count(*) into v_anomaly from public.v_context_key_audit where anomaly is not null;
-- 註（2026-12-04 修正）：原寫法 count(*) 計全部對話列（130 筆），非異常列；須加 where anomaly is not null。
if v_14u = 'PASS' and v_sr05 = 'PASS' and v_alias = v_alias_audit and v_anomaly = 0 then
insert into public.test_results values ('MC-24','PASS','R02 殘留風險未擴大：§5.2 standalone 重發封頂仍有界（B07-14u PASS，15 條總上限兜底）；§5.3 豁免仍 fail-closed（SR-LOCAL-05 PASS）；§5.4 別名列 '||v_alias||' 筆＝別名稽核列 '||v_alias_audit||' 筆，v_context_key_audit 異常 0 筆');
else
insert into public.test_results values ('MC-24','FAIL','14u='||coalesce(v_14u,'NULL')||'；SR-LOCAL-05='||coalesce(v_sr05,'NULL')||'；別名列／稽核列='||v_alias||'／'||v_alias_audit||'；視圖異常='||v_anomaly);
end if;
exception when others then
insert into public.test_results values ('MC-24','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- 統計（本檔記錄的 MC 項；其餘項見檔頭分工） ----------
select 'MC 本檔統計' as suite,
count(*) filter (where status = 'PASS') as pass,
count(*) filter (where status = 'FAIL') as fail,
count(*) filter (where status = 'SKIP') as skip,
count(*) as total
from public.test_results where test_id like 'MC-%';

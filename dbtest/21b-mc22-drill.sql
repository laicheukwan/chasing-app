-- CHASING V0.2 階段 B — SEC-09 前向修復演練：21b-mc22-drill.sql
-- 執行於演練專用隔離庫 chasing_sec09_drill22：0001–0014＋夾具（02a／02b）。
-- MC-22：模擬 0014 缺陷（誤建唯一索引），以前向修復 migration（0015 候選，
-- 本檔內聯）使問題行為消失、回歸探針通過、資料無損。
-- 全程無 down migration、無手改 schema_migrations（只 DROP 模擬缺陷索引，
-- 該索引非 0014 物件；schema_migrations 不動）。
-- 演練步驟：(1) 建模擬缺陷索引（user_favorites(event_id) 唯一——會誤拒
-- 不同使用者的同活動收藏）；(2) 驗證誤拒發生（第二使用者同活動收藏 → 23505）；
-- (3) 前向修復：DROP INDEX（0015 候選）；(4) 驗證寫入恢復＋既有資料無損＋
-- 關鍵探針（建帖→建對話、F-09）通過。
-- 注意：本檔以 service_role／tester 切換執行；資料庫名寫死 chasing_sec09_drill22。

\c chasing_sec09_drill22 service_role

-- (1) 模擬缺陷：誤建唯一索引。
create unique index if not exists mc22_simulated_bad_index on public.user_favorites (event_id);

-- (2) 驗證誤拒：第二使用者收藏同一活動 → 23505。
\c chasing_sec09_drill22 tester
do $$
begin
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  insert into public.user_favorites (user_id, event_id)
  values ('11111111-1111-1111-1111-111111111111', 'mc-22-event')
  on conflict (user_id, event_id) do nothing;
  perform set_config('app.current_user', '22222222-2222-2222-2222-222222222222', false);
  begin
    insert into public.user_favorites (user_id, event_id)
    values ('22222222-2222-2222-2222-222222222222', 'mc-22-event');
    insert into public.test_results values ('MC-22','FAIL','模擬缺陷未生效：第二使用者同活動收藏竟成功（預期 23505）');
    return;
  exception when unique_violation then
    null;
  end;
exception when others then
  insert into public.test_results values ('MC-22','FAIL','(2) 意外錯誤：'||sqlerrm);
end $$;

-- (3) 前向修復（0015 候選）：只 DROP 模擬缺陷索引。
\c chasing_sec09_drill22 service_role
drop index if exists public.mc22_simulated_bad_index;

-- (4) 驗證：寫入恢復＋資料無損＋關鍵探針。
-- 計數須由 service_role 執行：user_favorites RLS 為 auth.uid()=user_id，
-- tester（B）計數只見自己 1 筆，誤判為修復失敗。
\c chasing_sec09_drill22 tester
do $$
declare n int;
begin
  select count(*) into n from public.test_results where test_id = 'MC-22' and status = 'FAIL';
  if n > 0 then return; end if;
  perform set_config('app.current_user', '22222222-2222-2222-2222-222222222222', false);
  insert into public.user_favorites (user_id, event_id)
  values ('22222222-2222-2222-2222-222222222222', 'mc-22-event');
exception when others then
  insert into public.test_results values ('MC-22','FAIL','(4) 寫入意外錯誤：'||sqlerrm);
end $$;
\c chasing_sec09_drill22 service_role
do $$
declare n int; v_cnt int;
begin
  select count(*) into n from public.test_results where test_id = 'MC-22' and status = 'FAIL';
  if n > 0 then return; end if;
  select count(*) into v_cnt from public.user_favorites where event_id = 'mc-22-event';
  if v_cnt <> 2 then
    insert into public.test_results values ('MC-22','FAIL','修復後同活動收藏僅 '||v_cnt||' 筆，預期 2 筆');
    return;
  end if;
end $$;
\c chasing_sec09_drill22 tester
do $$
declare n int;
begin
  select count(*) into n from public.test_results where test_id = 'MC-22' and status = 'FAIL';
  if n > 0 then return; end if;
  perform set_config('app.current_user', '22222222-2222-2222-2222-222222222222', false);
  -- 關鍵探針：建帖→建對話。帖子不帶 event_id（tester 自帶 event_id 會被
  -- guard_post_event_link 以 [F14_CTX_TAMPER] 拒絕；此處只驗基本寫入路徑）。
  -- tester 建帖預設 pending（守衛強制），須由 service_role 發布後才能建對話。
  insert into public.posts (author_id, kind, title, body)
  values ('22222222-2222-2222-2222-222222222222', 'free', 'MC-22 測試帖', '內文');
exception when others then
  insert into public.test_results values ('MC-22','FAIL','(4) 探針建帖意外錯誤：'||sqlerrm);
end $$;
\c chasing_sec09_drill22 service_role
do $$
declare n int;
begin
  select count(*) into n from public.test_results where test_id = 'MC-22' and status = 'FAIL';
  if n > 0 then return; end if;
  update public.posts set status = 'published' where title = 'MC-22 測試帖';
end $$;
\c chasing_sec09_drill22 tester
do $$
declare n int;
begin
  select count(*) into n from public.test_results where test_id = 'MC-22' and status = 'FAIL';
  if n > 0 then return; end if;
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  insert into public.conversations (post_id, initiator_id, owner_id)
  select id, '11111111-1111-1111-1111-111111111111', '22222222-2222-2222-2222-222222222222'
  from public.posts where title = 'MC-22 測試帖';
exception when others then
  insert into public.test_results values ('MC-22','FAIL','(4) 探針建對話意外錯誤：'||sqlerrm);
end $$;
\c chasing_sec09_drill22 service_role
do $$
declare n int; v_versions int; v_bad_idx int;
begin
  select count(*) into n from public.test_results where test_id = 'MC-22' and status = 'FAIL';
  if n > 0 then return; end if;
  select count(*) into v_versions from test_admin.schema_migrations;
  select count(*) into v_bad_idx from pg_indexes where schemaname = 'public' and indexname = 'mc22_simulated_bad_index';
  -- F-09 探針：authenticated 對 reviews 仍無 INSERT 權。
  if v_versions = 14 and v_bad_idx = 0
    and not has_table_privilege('authenticated', 'public.reviews', 'INSERT') then
    insert into public.test_results values ('MC-22','PASS','前向修復演練通過：模擬缺陷（誤建唯一索引）經 0015 候選 DROP INDEX 後，誤拒寫入恢復（同活動收藏 2 筆）、關鍵探針（建帖→建對話）通過、F-09 暫停未受影響；全程無 down migration、無手改 schema_migrations（14 條版本記錄不變）');
  else
    insert into public.test_results values ('MC-22','FAIL','版本記錄='||v_versions||'；殘留缺陷索引='||v_bad_idx||'；reviews INSERT 權限='||has_table_privilege('authenticated', 'public.reviews', 'INSERT'));
  end if;
exception when others then
  insert into public.test_results values ('MC-22','FAIL','意外錯誤：'||sqlerrm);
end $$;

select 'MC-22（演練庫）統計' as suite,
  count(*) filter (where status = 'PASS') as pass,
  count(*) filter (where status = 'FAIL') as fail,
  count(*) as total
from public.test_results where test_id = 'MC-22';

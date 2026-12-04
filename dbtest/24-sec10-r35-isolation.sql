-- CHASING V0.2 階段 B — SEC-10 R-35 隔離驗證：24-sec10-r35-isolation.sql
-- 執行於主庫 chasing_sec10（0001–0015）與對照庫（0001–0014），兩庫皆須全 PASS
-- （本檔驗證的是權限本身，與 0015 無關；R-35 原始斷言在 03 號檔內不動，
-- 仍為已知接受 FAIL，見 D24——不得以放寬斷言把它改成 PASS）。
-- R-35 原始缺陷：絕對計數（管理員讀 audit_log 須恰 1 筆）在共享庫內被其他
-- 測試寫入的稽核列污染（0014 後 service_role 豁免／relink／別名建立皆寫
-- 稽核列；本輪實測管理員可見 11 筆，見 stage-b/sec10/prefix-r35-repro.log）。
-- 本檔改以隔離方式驗證同一權限語義：
-- S10-R35-01：普通使用者讀 audit_log → 0 筆（與 R-34 同義，隔離重驗）。
-- S10-R35-02：管理員讀 audit_log 差量驗證——受控動作（service_role 建對話）
--   前後計數差恰 1 筆，且該筆可以 target_id 精確指認。
-- S10-R35-03：普通使用者寫入 audit_log → 被拒（與 R-33 同義，隔離重驗）。
-- S10-R35-04：管理員能讀到 S10-R35-02 產生的特定稽核列（按 target_id）。
-- 注意：本檔以 service_role／tester 切換執行；資料庫名寫死 chasing_sec10，
-- 對照庫複本由重建腳本以 sed 換名（原檔不動）。計數傳遞用暫存表
-- public.s10_r35_probe（檔尾刪除，不影響物件計數）。

\c chasing_sec10 service_role
drop table if exists public.s10_r35_probe;
create table public.s10_r35_probe (k text primary key, v int);
grant all on public.s10_r35_probe to tester, service_role;

-- 受控動作夾具：新帖＋新對，供 S10-R35-02 的 service_role 建對話用。
insert into auth.users (id, email) values
  ('24242424-2424-4242-8242-242424242424', 'r35a@test.local'),
  ('25252525-2525-4252-8252-252525252525', 'r35b@test.local')
on conflict (id) do nothing;
insert into public.posts (id, author_id, kind, title, body, status, created_at, event_id)
values ('aaaaaaaa-2401-4000-8000-000000000001', '24242424-2424-4242-8242-242424242424', 'free', 'R35 隔離帖', '內文', 'published', now(), 's10-r35-event')
on conflict (id) do nothing;

-- ---------- S10-R35-01：普通使用者讀 audit_log → 0 筆 ----------
\c chasing_sec10 tester
do $$
declare v int;
begin
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  perform set_config('app.is_admin', 'false', false);
  select count(*) into v from public.audit_log;
  if v = 0 then
    insert into public.test_results values ('S10-R35-01','PASS','普通使用者讀 audit_log 為空（隔離重驗，與 R-34 同義）');
  else
    insert into public.test_results values ('S10-R35-01','FAIL','普通使用者看到 audit_log '||v||' 筆，預期 0');
  end if;
exception when others then
  insert into public.test_results values ('S10-R35-01','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- S10-R35-02：管理員差量驗證（受控動作前後計數差恰 1 筆） ----------
\c chasing_sec10 tester
do $$
declare v_before int;
begin
  perform set_config('app.current_user', '33333333-3333-3333-3333-333333333333', false);
  perform set_config('app.is_admin', 'true', false);
  select count(*) into v_before from public.audit_log;
  insert into public.s10_r35_probe values ('before', v_before)
  on conflict (k) do update set v = excluded.v;
exception when others then
  insert into public.test_results values ('S10-R35-02','FAIL','計數前段意外錯誤：'||sqlerrm);
end $$;

-- 受控動作：service_role 建 1 條對話（守衛步驟 3 寫 1 筆豁免稽核列）。
\c chasing_sec10 service_role
insert into public.conversations (id, post_id, initiator_id, owner_id)
values ('bbbbbbbb-2401-4000-8000-000000000001', 'aaaaaaaa-2401-4000-8000-000000000001',
        '25252525-2525-4252-8252-252525252525', '24242424-2424-4242-8242-242424242424')
on conflict (id) do nothing;

\c chasing_sec10 tester
do $$
declare v_before int; v_after int; v_target int;
begin
  perform set_config('app.current_user', '33333333-3333-3333-3333-333333333333', false);
  perform set_config('app.is_admin', 'true', false);
  select v into v_before from public.s10_r35_probe where k = 'before';
  select count(*) into v_after from public.audit_log;
  select count(*) into v_target from public.audit_log
  where action = 'conversation.create.service_role'
    and target_id = 'bbbbbbbb-2401-4000-8000-000000000001';
  if v_after - v_before = 1 and v_target = 1 then
    insert into public.test_results values ('S10-R35-02','PASS','管理員差量驗證通過：受控動作前 '||v_before||' 筆→後 '||v_after||' 筆（差恰 1）；該筆豁免稽核列可按 target_id 精確指認（1 筆）');
  else
    insert into public.test_results values ('S10-R35-02','FAIL','管理員計數前／後='||v_before||'／'||v_after||'（差 '||(v_after - v_before)||'，預期 1）；目標稽核列='||v_target||' 筆（預期 1）');
  end if;
exception when others then
  insert into public.test_results values ('S10-R35-02','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- S10-R35-03：普通使用者寫入 audit_log → 被拒 ----------
\c chasing_sec10 tester
do $$
begin
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  perform set_config('app.is_admin', 'false', false);
  begin
    insert into public.audit_log (actor_id, action) values ('11111111-1111-1111-1111-111111111111', 's10-r35-fake');
    insert into public.test_results values ('S10-R35-03','FAIL','普通使用者竟能寫入 audit_log');
  exception when others then
    insert into public.test_results values ('S10-R35-03','PASS','普通使用者寫入 audit_log 被拒（隔離重驗，與 R-33 同義）：'||left(sqlerrm, 60));
  end;
exception when others then
  insert into public.test_results values ('S10-R35-03','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- S10-R35-04：管理員能讀到特定稽核列（按 target_id） ----------
\c chasing_sec10 tester
do $$
declare v int;
begin
  perform set_config('app.current_user', '33333333-3333-3333-3333-333333333333', false);
  perform set_config('app.is_admin', 'true', false);
  select count(*) into v from public.audit_log
  where action = 'conversation.create.service_role'
    and target_id = 'bbbbbbbb-2401-4000-8000-000000000001';
  if v = 1 then
    insert into public.test_results values ('S10-R35-04','PASS','管理員能讀到特定稽核列（target_id 精確指認 1 筆），與總數無關');
  else
    insert into public.test_results values ('S10-R35-04','FAIL','管理員按 target_id 讀到 '||v||' 筆，預期 1');
  end if;
exception when others then
  insert into public.test_results values ('S10-R35-04','FAIL','意外錯誤：'||sqlerrm);
end $$;

\c chasing_sec10 service_role
drop table if exists public.s10_r35_probe;

select 'S10-R35 統計' as suite,
  count(*) filter (where status = 'PASS') as pass,
  count(*) filter (where status = 'FAIL') as fail,
  count(*) as total
from public.test_results where test_id like 'S10-R35-%';

-- CHASING V0.2 階段 B — SEC-09 service_role 測試：18-sec09-sr-tests.sql
-- 對應設計 sec09/01（任務 1：統一 helper is_service_role()，A1 §6.2）。
-- 執行方式：先以 rebuild-sec09.sh 建 chasing_sec09（0001–0014＋夾具＋基線＋16＋17＋19＋20＋21），
-- 再以 service_role 跑本檔：
--   PGHOST=/tmp PGPORT=5433 psql -d chasing_sec09 -U service_role -f 18-sec09-sr-tests.sql
-- 本檔排在 17／19／20／21 之後執行（SR-LOCAL-13 完整回歸須待全部套件跑完；
-- SR-LOCAL-01 前置關卡仍為本輪關卡——0014 未經其驗證前不得視為完成，
-- 關卡失敗即整輪停止，與執行順序無關）。
-- 身份模擬：API 路徑＝authenticator 連線＋SET ROLE service_role＋
-- app.role='service_role'（模擬 PostgREST 收 service_role JWT 後的狀態；
-- rebuild 腳本以 postgres 建立 authenticator 角色並 grant service_role／
-- authenticated 給它，否則 SET ROLE 會被拒）。
-- 測試帳號：U30=30303030-3030-4303-8303-030303030303／
-- U31=31313131-3131-4313-8313-131313131313／U32=32323232-3232-4323-8323-232323232323／
-- U34=34343434-3434-4343-8343-434343434343（匿名化用；U33 與 02a 的 C 撞號，不得用）。
-- 每項測試一個或多個 DO 區塊，結果寫入 public.test_results（PASS／FAIL／SKIP＋說明）。
-- 注意：本檔以 \c 切換 tester／service_role／anon／authenticator；資料庫名寫死 chasing_sec09
--（本任務的隔離庫）。SR-LOCAL-10 的真並行版見 17-sec09-concurrency.sh 的 PAR-09。

\c chasing_sec09 service_role

-- ---------- 測試帳號 U30／U31／U32／U34 ----------
insert into auth.users (id, email) values
  ('30303030-3030-4303-8303-030303030303', 'u30@test.local'),
  ('31313131-3131-4313-8313-131313131313', 'u31@test.local'),
  ('32323232-3232-4323-8323-232323232323', 'u32@test.local'),
  ('34343434-3434-4343-8343-434343434343', 'u34@test.local')
on conflict (id) do nothing;

-- ---------- 夾具帖子（published，created_at 為昨日） ----------
insert into public.posts (id, author_id, kind, title, body, status, created_at, event_id) values
  ('aaaaaaaa-1801-4000-8000-000000000001', '31313131-3131-4313-8313-131313131313', 'free', 'SR-03 帖（未連結）', '內文', 'published', now() - interval '1 day', null),
  ('aaaaaaaa-1802-4000-8000-000000000002', '31313131-3131-4313-8313-131313131313', 'free', 'SR-07 帖', '內文', 'published', now() - interval '1 day', 'test-ctx-sr07'),
  ('aaaaaaaa-1803-4000-8000-000000000003', '31313131-3131-4313-8313-131313131313', 'free', 'SR-10 帖', '內文', 'published', now() - interval '1 day', 'test-ctx-sr10'),
  ('aaaaaaaa-1804-4000-8000-000000000004', '34343434-3434-4343-8343-434343434343', 'free', 'SR-12 帖', '內文', 'published', now() - interval '1 day', 'test-ctx-sr12')
on conflict (id) do nothing;

-- ---------- SR-LOCAL-01（前置關卡）：authenticator＋SET ROLE＋DEFINER 四值對照 ----------
-- 預期：session_user=authenticator／current_user=service_role（函數擁有者）／
-- current_role=service_role（函數擁有者）／auth.jwt()->>'role'=service_role（app.role 模擬 JWT）。
-- 結論（2026-12-04 standard 輪實測）：四值確如預期，但 current_role 在
-- DEFINER 函數內讀到的是擁有者（非呼叫者）——守衛本身即為 DEFINER，故
-- (a) 分支在守衛內恆為真、不可用；已依 A1 預設退回 R02 雙條件
-- (auth.jwt()->>'role' OR session_user)，放棄 (a) 分支（見 0014 D-CORR-07）。
-- 本探針保留為四值實證紀錄，不再作為 (a) 的啟用依據。
-- 探針函數斷言後 DROP，避免污染 R-85／物件計數。
create or replace function public.sr_probe_role_values()
returns table (v_session_user text, v_current_user text, v_current_role text, v_jwt_role text)
language sql
security definer
set search_path = public
as $$ select session_user::text, current_user::text, current_role::text, (auth.jwt() ->> 'role') $$;
\c chasing_sec09 authenticator
set role service_role;
select set_config('app.role', 'service_role', false);
do $$
declare r record;
begin
  select * into r from public.sr_probe_role_values();
  if r.v_session_user = 'authenticator' and r.v_current_user = 'service_role'
    and r.v_current_role = 'service_role' and r.v_jwt_role = 'service_role' then
    insert into public.test_results values ('SR-LOCAL-01','PASS','前置關卡通過：authenticator＋SET ROLE＋DEFINER 四值為 authenticator／service_role／service_role／service_role；惟 current_role 在 DEFINER 內讀到擁有者、(a) 分支不可用，已退回 R02 雙條件（見 0014 D-CORR-07）');
  else
    insert into public.test_results values ('SR-LOCAL-01','FAIL','四值為 '||coalesce(r.v_session_user,'NULL')||'／'||coalesce(r.v_current_user,'NULL')||'／'||coalesce(r.v_current_role,'NULL')||'／'||coalesce(r.v_jwt_role,'NULL')||'（預期 authenticator／service_role／service_role／service_role）；關卡未通過，整輪停止');
  end if;
exception when others then
  insert into public.test_results values ('SR-LOCAL-01','FAIL','意外錯誤：'||sqlerrm);
end $$;
\c chasing_sec09 service_role
drop function public.sr_probe_role_values();

-- ---------- SR-LOCAL-02：helper 四路徑真值表（R02 雙條件，見 0014 D-CORR-07） ----------
-- (c) 直連 service_role（session_user）：TRUE；(b) tester＋JWT service_role：TRUE；
-- (c) service_role＋SET ROLE authenticated（session_user 仍為 service_role）：TRUE；
-- 純 current_role（authenticator＋SET ROLE service_role＋JWT authenticated）：FALSE——
-- helper 不讀 current_role（DEFINER 守衛內恆為擁有者）；該組合在生產不會出現
-- （PostgREST 只依 JWT 設角色）。全否（tester／authenticator＋JWT authenticated）：FALSE。
-- 多段式（每段先檢查前段是否已記 FAIL，避免 test_results 主鍵衝突）。
-- 注意 (c) 段須 rebuild 腳本 grant authenticated to service_role（僅測試環境，
-- 使 service_role 得以 SET ROLE authenticated；產品 migration 不含此授權）。
\c chasing_sec09 service_role
do $$
declare v boolean;
begin
  -- (a) 直連 service_role：app.role 未設（預設 authenticated），仍須為 TRUE
  -- （經 (c) session_user 分支，非 current_role）。
  perform set_config('app.role', 'authenticated', false);
  select public.is_service_role() into v;
  if not v then
    insert into public.test_results values ('SR-LOCAL-02','FAIL','(a) 直連 service_role（session_user）回傳 FALSE，預期 TRUE');
    return;
  end if;
exception when others then
  insert into public.test_results values ('SR-LOCAL-02','FAIL','(a) 意外錯誤：'||sqlerrm);
end $$;
\c chasing_sec09 authenticator
set role service_role;
do $$
declare v boolean; n int;
begin
  select count(*) into n from public.test_results where test_id = 'SR-LOCAL-02' and status = 'FAIL';
  if n > 0 then return; end if;
  -- 純 current_role：authenticator＋SET ROLE service_role＋JWT authenticated → FALSE
  -- （helper 不讀 current_role，見 0014 D-CORR-07；該組合在生產不會出現）。
  perform set_config('app.role', 'authenticated', false);
  select public.is_service_role() into v;
  if v then
    insert into public.test_results values ('SR-LOCAL-02','FAIL','純 current_role：authenticator＋SET ROLE service_role＋JWT authenticated 回傳 TRUE，預期 FALSE（helper 不讀 current_role）');
    return;
  end if;
exception when others then
  insert into public.test_results values ('SR-LOCAL-02','FAIL','(a) 單獨意外錯誤：'||sqlerrm);
end $$;
\c chasing_sec09 tester
do $$
declare v boolean; n int;
begin
  select count(*) into n from public.test_results where test_id = 'SR-LOCAL-02' and status = 'FAIL';
  if n > 0 then return; end if;
  -- (b) 單獨：tester＋JWT service_role → TRUE。
  perform set_config('app.role', 'service_role', false);
  select public.is_service_role() into v;
  if not v then
    insert into public.test_results values ('SR-LOCAL-02','FAIL','(b) 單獨：tester＋JWT service_role 回傳 FALSE，預期 TRUE');
    return;
  end if;
  -- 全否：tester＋JWT authenticated → FALSE。
  perform set_config('app.role', 'authenticated', false);
  select public.is_service_role() into v;
  if v then
    insert into public.test_results values ('SR-LOCAL-02','FAIL','全否：tester＋JWT authenticated 回傳 TRUE，預期 FALSE');
    return;
  end if;
exception when others then
  insert into public.test_results values ('SR-LOCAL-02','FAIL','(b)／全否意外錯誤：'||sqlerrm);
end $$;
\c chasing_sec09 service_role
do $$
declare v boolean; n int;
begin
  select count(*) into n from public.test_results where test_id = 'SR-LOCAL-02' and status = 'FAIL';
  if n > 0 then return; end if;
  -- (c) 單獨：service_role＋SET ROLE authenticated＋JWT authenticated → TRUE。
  set role authenticated;
  perform set_config('app.role', 'authenticated', false);
  select public.is_service_role() into v;
  if not v then
    insert into public.test_results values ('SR-LOCAL-02','FAIL','(c) 單獨：service_role＋SET ROLE authenticated＋JWT authenticated 回傳 FALSE，預期 TRUE');
    return;
  end if;
exception when others then
  insert into public.test_results values ('SR-LOCAL-02','FAIL','(c) 單獨意外錯誤：'||sqlerrm);
end $$;
\c chasing_sec09 authenticator
set role authenticated;
do $$
declare v boolean; n int;
begin
  select count(*) into n from public.test_results where test_id = 'SR-LOCAL-02' and status = 'FAIL';
  if n > 0 then return; end if;
  -- 全否：authenticator＋SET ROLE authenticated＋JWT authenticated → FALSE。
  perform set_config('app.role', 'authenticated', false);
  select public.is_service_role() into v;
  if v then
    insert into public.test_results values ('SR-LOCAL-02','FAIL','全否：authenticator＋SET ROLE authenticated＋JWT authenticated 回傳 TRUE，預期 FALSE');
    return;
  end if;
  insert into public.test_results values ('SR-LOCAL-02','PASS','helper 真值表（R02 雙條件）：(c) 直連／(b) 單獨／(c) 單獨皆 TRUE，純 current_role FALSE，全否兩路皆 FALSE');
exception when others then
  insert into public.test_results values ('SR-LOCAL-02','FAIL','全否意外錯誤：'||sqlerrm);
end $$;

-- ---------- SR-LOCAL-03：API 模擬豁免放行＋稽核列 actor_role='service_role'＋created_by_role='service_role' ----------
\c chasing_sec09 authenticator
set role service_role;
do $$
declare k text; v_role text; v_audit int;
begin
  perform set_config('app.role', 'service_role', false);
  perform set_config('app.current_user', '30303030-3030-4303-8303-030303030303', false);
  -- API 模擬建立對話（未連結帖，自帶 context_key 亦應被派生覆寫）：
  insert into public.conversations (id, post_id, initiator_id, owner_id, context_key)
  values ('bbbbbbbb-1801-4000-8000-000000000001', 'aaaaaaaa-1801-4000-8000-000000000001',
          '30303030-3030-4303-8303-030303030303', '31313131-3131-4313-8313-131313131313', 'evt:forged-by-client');
  select context_key, created_by_role into k, v_role from public.conversations where id = 'bbbbbbbb-1801-4000-8000-000000000001';
  select count(*) into v_audit from public.audit_log
  where action = 'conversation.create.service_role' and target_id = 'bbbbbbbb-1801-4000-8000-000000000001'
    and actor_role = 'service_role';
  if k = 'standalone:aaaaaaaa-1801-4000-8000-000000000001' and v_role = 'service_role' and v_audit = 1 then
    insert into public.test_results values ('SR-LOCAL-03','PASS','API 模擬豁免放行：service_role 建立對話成功，自帶偽造鍵被派生覆寫為 standalone 鍵，created_by_role=service_role，豁免稽核列 1 筆（actor_role=service_role）');
  else
    insert into public.test_results values ('SR-LOCAL-03','FAIL','情境鍵／角色／稽核列為 '||coalesce(k,'NULL')||'／'||coalesce(v_role,'NULL')||'／'||v_audit||'（預期 standalone 鍵／service_role／1）');
  end if;
exception when others then
  insert into public.test_results values ('SR-LOCAL-03','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- SR-LOCAL-04：直連對照——tester 自帶鍵／改 event_id／自帶 event_id 皆 [F14_CTX_TAMPER] ----------
\c chasing_sec09 tester
do $$
declare v_post uuid;
begin
  perform set_config('app.current_user', '30303030-3030-4303-8303-030303030303', false);
  -- (a) 自帶 context_key 建對話 → 拒絕。
  begin
    insert into public.conversations (post_id, initiator_id, owner_id, context_key)
    values ('aaaaaaaa-1801-4000-8000-000000000001', '30303030-3030-4303-8303-030303030303', '31313131-3131-4313-8313-131313131313', 'evt:forged');
    insert into public.test_results values ('SR-LOCAL-04','FAIL','tester 自帶 context_key 建對話竟成功');
    return;
  exception when others then
    if sqlerrm not like '%[F14_CTX_TAMPER]%' then
      insert into public.test_results values ('SR-LOCAL-04','FAIL','自帶鍵被拒但不是偽造：'||left(sqlerrm, 80));
      return;
    end if;
  end;
  -- (b) tester 改 posts.event_id → 拒絕。須以帖作者 U31 身份改（RLS UPDATE
  -- 政策僅允許改自己的帖；若以 U30 改 U31 的帖，RLS 靜默 0 列、守衛不觸發）。
  perform set_config('app.current_user', '31313131-3131-4313-8313-131313131313', false);
  begin
    update public.posts set event_id = 'test-ctx-forged' where id = 'aaaaaaaa-1801-4000-8000-000000000001';
    insert into public.test_results values ('SR-LOCAL-04','FAIL','tester 改 event_id 竟成功');
    return;
  exception when others then
    if sqlerrm not like '%[F14_CTX_TAMPER]%' then
      insert into public.test_results values ('SR-LOCAL-04','FAIL','改 event_id 被拒但不是偽造：'||left(sqlerrm, 80));
      return;
    end if;
  end;
  perform set_config('app.current_user', '30303030-3030-4303-8303-030303030303', false);
  -- (c) tester 自帶 event_id 建帖 → 拒絕。
  begin
    insert into public.posts (author_id, kind, title, body, event_id)
    values ('30303030-3030-4303-8303-030303030303', 'free', '偽造帖', '內文', 'test-ctx-forged');
    insert into public.test_results values ('SR-LOCAL-04','FAIL','tester 自帶 event_id 建帖竟成功');
    return;
  exception when others then
    if sqlerrm not like '%[F14_CTX_TAMPER]%' then
      insert into public.test_results values ('SR-LOCAL-04','FAIL','自帶 event_id 建帖被拒但不是偽造：'||left(sqlerrm, 80));
      return;
    end if;
  end;
  insert into public.test_results values ('SR-LOCAL-04','PASS','直連對照：tester 自帶鍵／改 event_id／自帶 event_id 皆被 [F14_CTX_TAMPER] 拒絕（與 API 模擬豁免對照）');
exception when others then
  insert into public.test_results values ('SR-LOCAL-04','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- SR-LOCAL-05：偽造路徑全拒——tester／anon 呼叫 service_role 專用入口皆被拒 ----------
-- 註：測試環境的 app.role 是 session 變數、可由連線者自設，故「tester＋
-- app.role='service_role'」在測試環境會通過 helper——這是測試替身的
-- 假象，不是產品漏洞：產品環境的 JWT 由伺服器簽發，客戶端無法偽造。
-- 本項測的是產品邊界：執行權收回（42501）與守衛拒絕。
\c chasing_sec09 tester
do $$
declare m text := ''; bad int := 0;
begin
  perform set_config('app.role', 'authenticated', false);
  perform set_config('app.current_user', '30303030-3030-4303-8303-030303030303', false);
  -- (a) relink_post_event → 42501（執行權只給 service_role）。
  begin
    perform public.relink_post_event('aaaaaaaa-1801-4000-8000-000000000001', 'test-ctx-x', '偽造');
    insert into public.test_results values ('SR-LOCAL-05','FAIL','tester 呼叫 relink_post_event 竟成功');
    return;
  exception when others then
    if sqlerrm ~* 'permission denied|42501|insufficient_privilege' then bad := bad + 1;
    else
      insert into public.test_results values ('SR-LOCAL-05','FAIL','relink 被拒但錯誤不符：'||left(sqlerrm, 80));
      return;
    end if;
  end;
  -- (b) backfill_favorite_snapshots_v2 → 42501。
  begin
    perform public.backfill_favorite_snapshots_v2('[]'::jsonb);
    insert into public.test_results values ('SR-LOCAL-05','FAIL','tester 呼叫回填 v2 竟成功');
    return;
  exception when others then
    if sqlerrm ~* 'permission denied|42501|insufficient_privilege' then bad := bad + 1;
    else
      insert into public.test_results values ('SR-LOCAL-05','FAIL','回填 v2 被拒但錯誤不符：'||left(sqlerrm, 80));
      return;
    end if;
  end;
  -- (c) mark_legacy_snapshot_times → 42501。
  begin
    perform public.mark_legacy_snapshot_times();
    insert into public.test_results values ('SR-LOCAL-05','FAIL','tester 呼叫 mark_legacy 竟成功');
    return;
  exception when others then
    if sqlerrm ~* 'permission denied|42501|insufficient_privilege' then bad := bad + 1;
    else
      insert into public.test_results values ('SR-LOCAL-05','FAIL','mark_legacy 被拒但錯誤不符：'||left(sqlerrm, 80));
      return;
    end if;
  end;
  -- (d) cleanup_audit_logs → 42501 或守衛拒絕（依 0011 授權而定，兩者皆為拒絕）。
  begin
    perform public.cleanup_audit_logs(true);
    insert into public.test_results values ('SR-LOCAL-05','FAIL','tester 呼叫 cleanup_audit_logs 竟成功');
    return;
  exception when others then
    if sqlerrm ~* 'permission denied|42501|insufficient_privilege|只有管理員或服務角色' then bad := bad + 1;
    else
      insert into public.test_results values ('SR-LOCAL-05','FAIL','cleanup 被拒但錯誤不符：'||left(sqlerrm, 80));
      return;
    end if;
  end;
  if bad = 4 then
    insert into public.test_results values ('SR-LOCAL-05','PASS','偽造路徑全拒：tester 呼叫 relink／回填 v2／mark_legacy／cleanup 皆被拒（42501 或守衛拒絕）');
  else
    insert into public.test_results values ('SR-LOCAL-05','FAIL','僅 '||bad||'/4 路徑被拒');
  end if;
exception when others then
  insert into public.test_results values ('SR-LOCAL-05','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- SR-LOCAL-06：Q-SR-1／Q-SR-2 對帳 ----------
\c chasing_sec09 service_role
do $$
declare v_audit_create int; v_conv_sr int; v_bad_sr int; v_orphan int;
begin
  -- Q-SR-1：service_role 建立對話的稽核列數 ＝ created_by_role='service_role' 的對話數。
  -- 例外：G-19 探針（05 號檔）建對話後即刪除（清理探針帖／對話／評價，避免拖垮
  -- G-01／G-05），對話已不存在但稽核列依法保留，故該列不計入兩邊對帳。
  select count(*) into v_audit_create from public.audit_log where action = 'conversation.create.service_role'
    and target_id <> 'bbbbbbbb-0501-4000-8000-000000000501';
  select count(*) into v_conv_sr from public.conversations where created_by_role = 'service_role';
  -- Q-SR-2：actor_role='service_role' 的稽核列，其 action 須屬已知 service_role
  -- 動作集合（create／context_key 變更／alias 建立／post 連結變更），且
  -- target_id 非 NULL 者須在對應表內找得到（posts／conversations）。
  -- 例外同上：G-19 探針稽核列的目標對話已被清理刪除，不計為孤兒。
  select count(*) into v_bad_sr from public.audit_log
  where actor_role = 'service_role'
    and action <> 'conversation.create.service_role'
    and action <> 'conversation.context_key.change.service_role'
    and action not like 'event.alias.created:%'
    and action not like 'post.event_link.changed:%';
  select count(*) into v_orphan from public.audit_log a
  where a.actor_role = 'service_role' and a.target_id is not null
    and a.target_id <> 'bbbbbbbb-0501-4000-8000-000000000501'
    and ((a.target_type = 'posts' and not exists (select 1 from public.posts p where p.id = a.target_id))
      or (a.target_type = 'conversations' and not exists (select 1 from public.conversations c where c.id = a.target_id)));
  if v_audit_create = v_conv_sr and v_bad_sr = 0 and v_orphan = 0 then
    insert into public.test_results values ('SR-LOCAL-06','PASS','Q-SR-1／Q-SR-2 對帳通過：service_role 建立稽核列 '||v_audit_create||' 筆＝service_role 對話 '||v_conv_sr||' 筆；未知動作列 0 筆；孤兒目標列 0 筆');
  else
    insert into public.test_results values ('SR-LOCAL-06','FAIL','對帳不符：create 稽核 '||v_audit_create||'／service_role 對話 '||v_conv_sr||'／未知動作 '||v_bad_sr||'／孤兒目標 '||v_orphan);
  end if;
exception when others then
  insert into public.test_results values ('SR-LOCAL-06','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- SR-LOCAL-07：UPDATE 改鍵稽核列＋created_by_role 改動被拒 ----------
\c chasing_sec09 tester
do $$
declare k text;
begin
  perform set_config('app.current_user', '30303030-3030-4303-8303-030303030303', false);
  insert into public.conversations (id, post_id, initiator_id, owner_id)
  values ('bbbbbbbb-1802-4000-8000-000000000002', 'aaaaaaaa-1802-4000-8000-000000000002',
          '30303030-3030-4303-8303-030303030303', '31313131-3131-4313-8313-131313131313');
  select context_key into k from public.conversations where id = 'bbbbbbbb-1802-4000-8000-000000000002';
  if k <> 'evt:test-ctx-sr07' then
    insert into public.test_results values ('SR-LOCAL-07','FAIL','情境鍵為 '||coalesce(k, 'NULL')||'，預期 evt:test-ctx-sr07');
    return;
  end if;
exception when others then
  insert into public.test_results values ('SR-LOCAL-07','FAIL','意外錯誤：'||sqlerrm);
end $$;
\c chasing_sec09 service_role
do $$
declare n int; k text; v_role text; v_audit int;
begin
  select count(*) into n from public.test_results where test_id = 'SR-LOCAL-07' and status = 'FAIL';
  if n > 0 then return; end if;
  -- (a) service_role 改 context_key → 放行＋變更稽核列（actor_role＋detail 舊／新鍵）。
  update public.conversations set context_key = 'evt:test-ctx-sr07-fixed'
  where id = 'bbbbbbbb-1802-4000-8000-000000000002';
  select context_key into k from public.conversations where id = 'bbbbbbbb-1802-4000-8000-000000000002';
  select count(*) into v_audit from public.audit_log
  where action = 'conversation.context_key.change.service_role'
    and target_id = 'bbbbbbbb-1802-4000-8000-000000000002'
    and actor_role = 'service_role'
    and detail ->> 'old_context_key' = 'evt:test-ctx-sr07'
    and detail ->> 'new_context_key' = 'evt:test-ctx-sr07-fixed';
  if k <> 'evt:test-ctx-sr07-fixed' or v_audit <> 1 then
    insert into public.test_results values ('SR-LOCAL-07','FAIL','改鍵後鍵／稽核列為 '||coalesce(k,'NULL')||'／'||v_audit||'（預期 evt:test-ctx-sr07-fixed／1）');
    return;
  end if;
  -- (b) service_role 改 created_by_role → [F14_CTX_TAMPER]（任何角色皆不得改動）。
  begin
    update public.conversations set created_by_role = 'service_role'
    where id = 'bbbbbbbb-1802-4000-8000-000000000002';
    insert into public.test_results values ('SR-LOCAL-07','FAIL','service_role 改 created_by_role 竟成功');
    return;
  exception when others then
    if sqlerrm not like '%[F14_CTX_TAMPER]%' then
      insert into public.test_results values ('SR-LOCAL-07','FAIL','改 created_by_role 被拒但不是偽造：'||left(sqlerrm, 80));
      return;
    end if;
  end;
  select created_by_role into v_role from public.conversations where id = 'bbbbbbbb-1802-4000-8000-000000000002';
  if v_role = 'authenticated' then
    -- 清理：把 context_key 還原為原值，避免視圖異常殘留（MC-24 要求 0 異常）。
    -- 還原本身亦為 service_role 改鍵，會再寫一列變更稽核列，屬預期行為。
    update public.conversations set context_key = 'evt:test-ctx-sr07'
    where id = 'bbbbbbbb-1802-4000-8000-000000000002';
    insert into public.test_results values ('SR-LOCAL-07','PASS','UPDATE 改鍵稽核列＋角色標記凍結：service_role 改 context_key 放行且留變更稽核列（actor_role＋detail 舊／新鍵）；service_role 改 created_by_role 被 [F14_CTX_TAMPER] 拒絕，值維持 authenticated');
  else
    insert into public.test_results values ('SR-LOCAL-07','FAIL','拒絕後 created_by_role 為 '||coalesce(v_role, 'NULL'));
  end if;
exception when others then
  insert into public.test_results values ('SR-LOCAL-07','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- SR-LOCAL-08：日限額 API 模擬——service_role 連建 36 帖／16 對話／11 舉報皆放行 ----------
\c chasing_sec09 service_role
do $$
begin
  -- 夾具：16 則對話用帖（未連結，standalone 鍵各異）＋11 則舉報目標帖。
  -- 注意：本區塊不得宣告 g 變數——generate_series(10, 25) g 的欄別名 g
  -- 會與 PL/pgSQL 變數 g 衝突（column reference "g" is ambiguous）。
  insert into public.posts (id, author_id, kind, title, body, status, created_at, event_id)
  select ('aaaaaaaa-18' || lpad(g::text, 2, '0') || '-4000-8000-' || lpad(g::text, 12, '0'))::uuid,
         '31313131-3131-4313-8313-131313131313', 'free', 'SR-08 對話帖 ' || g, '內文', 'published',
         now() - interval '1 day', null
  from generate_series(10, 25) g
  on conflict (id) do nothing;
  insert into public.posts (id, author_id, kind, title, body, status, created_at, event_id)
  select ('aaaaaaaa-18' || lpad(g::text, 2, '0') || '-4000-8000-' || lpad(g::text, 12, '0'))::uuid,
         '31313131-3131-4313-8313-131313131313', 'free', 'SR-08 舉報目標帖 ' || g, '內文', 'published',
         now() - interval '1 day', null
  from generate_series(30, 40) g
  on conflict (id) do nothing;
exception when others then
  insert into public.test_results values ('SR-LOCAL-08','FAIL','建立夾具帖失敗：'||sqlerrm);
end $$;
\c chasing_sec09 authenticator
set role service_role;
do $$
declare i int; n_posts int := 0; n_convs int := 0; n_reports int := 0; n int;
begin
  select count(*) into n from public.test_results where test_id = 'SR-LOCAL-08' and status = 'FAIL';
  if n > 0 then return; end if;
  perform set_config('app.role', 'service_role', false);
  perform set_config('app.current_user', '30303030-3030-4303-8303-030303030303', false);
  -- 36 帖（上限 35；無豁免時第 36 則被拒）。
  for i in 1..36 loop
    insert into public.posts (author_id, kind, title, body, status)
    values ('30303030-3030-4303-8303-030303030303', 'free', 'SR-08 API 帖 ' || i, '內文', 'published');
    n_posts := n_posts + 1;
  end loop;
  -- 16 對話（上限 15；同對 U32→U31、不同帖，standalone 鍵各異）。
  -- 發起人用 U32（非 U30）：U30 於 SR-LOCAL-12 須以 tester 身份再建對話，
  -- 若此處 16 則皆記在 U30 名下，U30 當日計數 16 已超 15 條總上限，
  -- SR-LOCAL-12 會被總上限擋下（非本測試之過）。
  for i in 10..25 loop
    insert into public.conversations (post_id, initiator_id, owner_id)
    values (('aaaaaaaa-18' || lpad(i::text, 2, '0') || '-4000-8000-' || lpad(i::text, 12, '0'))::uuid,
            '32323232-3232-4323-8323-232323232323', '31313131-3131-4313-8313-131313131313');
    n_convs := n_convs + 1;
  end loop;
  -- 11 舉報（上限 10；不同目標帖）。
  for i in 30..40 loop
    insert into public.reports (reporter_id, target_post_id, type, detail)
    values ('30303030-3030-4303-8303-030303030303',
            ('aaaaaaaa-18' || lpad(i::text, 2, '0') || '-4000-8000-' || lpad(i::text, 12, '0'))::uuid,
            'spam', 'SR-08 API 舉報');
    n_reports := n_reports + 1;
  end loop;
  if n_posts = 36 and n_convs = 16 and n_reports = 11 then
    insert into public.test_results values ('SR-LOCAL-08','PASS','日限額 API 模擬：service_role 連建 36 帖／16 對話／11 舉報皆放行（皆逾一般使用者上限 35／15／10）');
  else
    insert into public.test_results values ('SR-LOCAL-08','FAIL','建帖／對話／舉報為 '||n_posts||'／'||n_convs||'／'||n_reports||'（預期 36／16／11）');
  end if;
exception when others then
  insert into public.test_results values ('SR-LOCAL-08','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- SR-LOCAL-09：cleanup_audit_logs(dry_run) API 模擬 service_role 可呼叫；tester 被拒 ----------
\c chasing_sec09 authenticator
set role service_role;
do $$
declare n int := 0;
begin
  perform set_config('app.role', 'service_role', false);
  select count(*) into n from public.cleanup_audit_logs(true);
  insert into public.test_results values ('SR-LOCAL-09','PASS','cleanup_audit_logs(dry_run) API 模擬 service_role 可呼叫，回傳摘要 '||n||' 列（見下方 tester 對照）');
exception when others then
  insert into public.test_results values ('SR-LOCAL-09','FAIL','API 模擬呼叫被拒：'||sqlerrm);
end $$;
\c chasing_sec09 tester
do $$
declare n int;
begin
  select count(*) into n from public.test_results where test_id = 'SR-LOCAL-09' and status = 'FAIL';
  if n > 0 then return; end if;
  perform set_config('app.role', 'authenticated', false);
  begin
    perform public.cleanup_audit_logs(true);
    update public.test_results set status = 'FAIL', detail = 'tester 呼叫 cleanup_audit_logs 竟成功'
    where test_id = 'SR-LOCAL-09';
    return;
  exception when others then
    if sqlerrm ~* 'permission denied|42501|insufficient_privilege|只有管理員或服務角色' then
      update public.test_results set detail = detail || '；tester 呼叫被拒（預期）'
      where test_id = 'SR-LOCAL-09' and status = 'PASS';
    else
      update public.test_results set status = 'FAIL', detail = 'tester 被拒但錯誤不符：'||left(sqlerrm, 80)
      where test_id = 'SR-LOCAL-09';
    end if;
  end;
exception when others then
  update public.test_results set status = 'FAIL', detail = '意外錯誤：'||sqlerrm
  where test_id = 'SR-LOCAL-09';
end $$;

-- ---------- SR-LOCAL-10：service_role 同對同情境連建 2 條皆放行（豁免不計額度；真並行見 PAR-09） ----------
\c chasing_sec09 authenticator
set role service_role;
do $$
declare k1 text; k2 text;
begin
  perform set_config('app.role', 'service_role', false);
  perform set_config('app.current_user', '30303030-3030-4303-8303-030303030303', false);
  insert into public.conversations (id, post_id, initiator_id, owner_id)
  values ('bbbbbbbb-1803-4000-8000-000000000003', 'aaaaaaaa-1803-4000-8000-000000000003',
          '30303030-3030-4303-8303-030303030303', '31313131-3131-4313-8313-131313131313');
  -- 同帖同對第二條：先關閉第一條（per-post 未結束唯一索引與情境守衛無關），
  -- 再建第二條——一般使用者會被 [F14_CTX_DAILY] 拒絕，service_role 應放行。
  update public.conversations set status = 'closed' where id = 'bbbbbbbb-1803-4000-8000-000000000003';
  insert into public.conversations (id, post_id, initiator_id, owner_id)
  values ('bbbbbbbb-1804-4000-8000-000000000004', 'aaaaaaaa-1803-4000-8000-000000000003',
          '30303030-3030-4303-8303-030303030303', '31313131-3131-4313-8313-131313131313');
  select context_key into k1 from public.conversations where id = 'bbbbbbbb-1803-4000-8000-000000000003';
  select context_key into k2 from public.conversations where id = 'bbbbbbbb-1804-4000-8000-000000000004';
  if k1 = 'evt:test-ctx-sr10' and k2 = 'evt:test-ctx-sr10' then
    insert into public.test_results values ('SR-LOCAL-10','PASS','service_role 同對同情境連建 2 條皆放行（豁免不計額度；真並行競態見 PAR-09）');
  else
    insert into public.test_results values ('SR-LOCAL-10','FAIL','情境鍵為 '||coalesce(k1,'NULL')||'／'||coalesce(k2,'NULL'));
  end if;
exception when others then
  insert into public.test_results values ('SR-LOCAL-10','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- SR-LOCAL-11：B01 相容重跑——B01 套件須全數 PASS ----------
-- 若 B01 尚未執行（baseline-last 順序：18 號檔先於基線檔執行），記 SKIP。
\c chasing_sec09 service_role
do $$
declare v_total int; v_fail int;
begin
  select count(*), count(*) filter (where status = 'FAIL') into v_total, v_fail
  from public.test_results where test_id like 'B01-%';
  if v_total = 0 then
    insert into public.test_results values ('SR-LOCAL-11','SKIP','B01 尚未執行（baseline-last 順序），相容檢查留待基線檔執行後由重建腳本總結');
  elsif v_fail = 0 then
    insert into public.test_results values ('SR-LOCAL-11','PASS','B01 相容：B01 套件 '||v_total||' 項全數 PASS，0014 未破壞 B01');
  else
    insert into public.test_results values ('SR-LOCAL-11','FAIL','B01 有 '||v_fail||'/'||v_total||' 項 FAIL，見 B01 明細');
  end if;
exception when others then
  insert into public.test_results values ('SR-LOCAL-11','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- SR-LOCAL-12：S0 匿名化重跑——匿名化不改鍵，故無 context_key 變更稽核列 ----------
\c chasing_sec09 tester
do $$
declare k text;
begin
  perform set_config('app.current_user', '30303030-3030-4303-8303-030303030303', false);
  insert into public.conversations (id, post_id, initiator_id, owner_id)
  values ('bbbbbbbb-1805-4000-8000-000000000005', 'aaaaaaaa-1804-4000-8000-000000000004',
          '30303030-3030-4303-8303-030303030303', '34343434-3434-4343-8343-434343434343');
  select context_key into k from public.conversations where id = 'bbbbbbbb-1805-4000-8000-000000000005';
  if k <> 'evt:test-ctx-sr12' then
    insert into public.test_results values ('SR-LOCAL-12','FAIL','情境鍵為 '||coalesce(k, 'NULL')||'，預期 evt:test-ctx-sr12');
    return;
  end if;
exception when others then
  insert into public.test_results values ('SR-LOCAL-12','FAIL','意外錯誤：'||sqlerrm);
end $$;
\c chasing_sec09 service_role
do $$
declare n int; k text; v_init uuid; v_owner uuid; v_audit int;
begin
  select count(*) into n from public.test_results where test_id = 'SR-LOCAL-12' and status = 'FAIL';
  if n > 0 then return; end if;
  perform set_config('app.role', 'service_role', false);
  perform public.anonymize_user('34343434-3434-4343-8343-434343434343', 'test-only-key');
  select context_key, initiator_id, owner_id into k, v_init, v_owner
  from public.conversations where id = 'bbbbbbbb-1805-4000-8000-000000000005';
  select count(*) into v_audit from public.audit_log
  where action = 'conversation.context_key.change.service_role'
    and target_id = 'bbbbbbbb-1805-4000-8000-000000000005';
  if k = 'evt:test-ctx-sr12' and v_init = '30303030-3030-4303-8303-030303030303' and v_owner is null and v_audit = 0 then
    insert into public.test_results values ('SR-LOCAL-12','PASS','S0 匿名化重跑：匿名化後被刪帳號一方（owner U34）置 NULL、另一方（initiator U30）不變、情境鍵不變（evt:test-ctx-sr12），context_key 變更稽核列 0 筆（只在實際改鍵時出現）');
  else
    insert into public.test_results values ('SR-LOCAL-12','FAIL','匿名化後鍵／發起人／擁有者／稽核列為 '||coalesce(k,'NULL')||'／'||coalesce(v_init::text,'NULL')||'／'||coalesce(v_owner::text,'NULL')||'／'||v_audit||'（預期 evt:test-ctx-sr12／U30／NULL／0）');
  end if;
exception when others then
  insert into public.test_results values ('SR-LOCAL-12','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- SR-LOCAL-13：完整回歸——全部 FAIL 須屬已知接受的 5 項 ----------
-- 【註 2026-12-04，依據 HQ-PM-D69／D22】本聚合斷言本身不變。舊結果為 FAIL
--（舊 FAIL 證據見 dbtest/stage-b/sec10/sec10-driver.log:1846：「未解釋 FAIL 2 項：G-05,R-47」）；
-- R-47／G-05 語義更新後，兩者轉為 PASS，本項隨之通過。
-- 若基線尚未執行（baseline-last 順序），記 SKIP，留待重建腳本總結。
\c chasing_sec09 service_role
do $$
declare v_total int; v_fail int; v_unexpected text;
begin
  select count(*) into v_total from public.test_results where test_id like 'R-%';
  if v_total = 0 then
    insert into public.test_results values ('SR-LOCAL-13','SKIP','基線尚未執行（baseline-last 順序），完整回歸留待重建腳本總結');
    return;
  end if;
  select count(*), coalesce(string_agg(test_id, ',' order by test_id), '') into v_fail, v_unexpected
  from public.test_results
  where status = 'FAIL'
    and test_id not in ('R-27','R-35','R-48','G-01','R-88');
  if v_fail = 0 then
    insert into public.test_results values ('SR-LOCAL-13','PASS','完整回歸：全部 FAIL 皆屬已知接受的 5 項（R-27／R-35／R-48／G-01／R-88，D-FINALQA-01 選 A），無未解釋 FAIL');
  else
    insert into public.test_results values ('SR-LOCAL-13','FAIL','未解釋 FAIL '||v_fail||' 項：'||left(v_unexpected, 300));
  end if;
exception when others then
  insert into public.test_results values ('SR-LOCAL-13','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- 統計 ----------
select 'SR-LOCAL-01~13 統計' as suite,
  count(*) filter (where status = 'PASS') as pass,
  count(*) filter (where status = 'FAIL') as fail,
  count(*) filter (where status = 'SKIP') as skip,
  count(*) as total
from public.test_results where test_id like 'SR-LOCAL-%';

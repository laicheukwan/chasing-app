-- CHASING V0.2 S0-L6 90 天保留期限測試：14 斷言腳本（階段 B，B04）
-- 執行方式：先跑 b04-setup.sh 建 chasing_test_b04（0001–0008＋0011＋
-- 02a／02b＋03b＋基線），再以 service_role 跑本檔一次：
--   psql -v ON_ERROR_STOP=1 -d chasing_test_b04 -U service_role -f 14-b04-tests.sql
-- 身份：A=11111111… B=22222222… C=33333333…（管理員測試用 app.is_admin='true'）。
-- 每項測試一個 DO 區塊，結果寫入 public.test_results（PASS／FAIL＋說明），
-- 仿照 03-rls-tests.sql 的寫法。測試編號：B04-01～B04-29（B04-19～B04-26
-- 為 F-RV-01／F-RV-02 修復新增；B04-27～B04-29 為 F-RV-06 修復新增；
-- 並行兩時序 B04-PAR-01／B04-PAR-02 須雙會話，
-- 見 dbtest/stage-b/b04-concurrency.sh，結果同寫 test_results）。
-- 參考時間：固定字面值 as_of = 2026-12-02 12:00:00+00（寫在各 DO 區塊內），
-- 全部邊界以該時間起算，與真實 now() 無關，可精確驗證第 90／91 天。
-- 注意：psql 不會在 dollar-quoted DO 區塊內插值 :變數，故不用 \set。
-- 注意：未重建就重跑會因固定 UUID 重複而失敗（與 03／07 相同）。
-- 夾具日誌 ID：e0000000-0001～0012（action 分 login／account_deleted 兩組），
-- B04-19～B04-26 用 e0000000-0020～0027，B04-27～B04-29 用 e0000000-0028～0031。
-- F-RV-06 後例外列的 created_at 由觸發器鎖定（INSERT 覆寫為 now()、
-- UPDATE 拒絕改寫），故 B04-19～B04-29 的夾具不再顯式指定 created_at
-- （B04-27／B04-28／B04-29 刻意指定者除外，該等指定值用以驗證覆寫／拒絕）；
-- 邊界以 now()（同一交易內 now() 不變，與觸發器寫入值完全一致）為錨點重算。


\c chasing_test_b04 service_role

-- ---------- 前置：暫存表＋計數表＋夾具日誌／例外＋dry-run ----------
do $$
declare
  v_asof timestamptz := '2026-12-02 12:00:00+00';
begin
  -- dry-run／執行結果暫存（同一 psql 連線內多個 DO 區塊共用；\c 後失效，
  -- 故 \c 切換前的斷言先用完，\c 後的斷言不再依賴暫存表）。
  create temp table tmp_b04_dry (
    action text, to_delete bigint, exceptions_retained bigint,
    oldest_created_at timestamptz, newest_created_at timestamptz);
  create temp table tmp_b04_exec (
    action text, to_delete bigint, exceptions_retained bigint,
    oldest_created_at timestamptz, newest_created_at timestamptz);

  -- 清理前後計數對照（持久表，供 B04-03／B04-11／B04-18 比對）。
  drop table if exists public.test_b04_before;
  create table public.test_b04_before (
    posts_n bigint, conversations_n bigint, messages_n bigint,
    favorites_n bigint, follows_n bigint, notifications_n bigint,
    claim_codes_n bigint, reviews_n bigint, reports_n bigint,
    audit_before_dry bigint, runs_before_dry bigint, audit_after_exec bigint
  );
  insert into public.test_b04_before
    (posts_n, conversations_n, messages_n, favorites_n, follows_n,
     notifications_n, claim_codes_n, reviews_n, reports_n)
  select (select count(*) from public.posts),
         (select count(*) from public.conversations),
         (select count(*) from public.messages),
         (select count(*) from public.user_favorites),
         (select count(*) from public.user_follows),
         (select count(*) from public.notifications),
         (select count(*) from public.claim_codes),
         (select count(*) from public.reviews),
         (select count(*) from public.reports);

  -- 夾具日誌（service_role 直接寫入，繞過 RLS；audit_log 無 F-25
  -- created_at 守衛，可寫入舊日期；actor_id 皆為 A，僅供識別）。
  -- login 組：L1 第 90 天（保留）、L2 第 90 天＋1 秒（刪）、
  -- L3 第 91 天（刪）、L4 第 89 天（年輕，保留）、
  -- L12 第 100 天＋例外理由為空字串（缺項，刪）。
  -- account_deleted 組（皆第 120 天）：
  -- L5 例外齊全有效（保留）、L6 缺理由、L7 缺覆核日期、
  -- L8 缺解除條件、L9 覆核日期已過、L10 解除到期日已過、
  -- L11 例外齊全且覆核／解除皆未到期（保留）。
  insert into public.audit_log (id, actor_id, action, target_type, target_id, created_at) values
    ('e0000000-0001-4000-8000-000000000001', '11111111-1111-1111-1111-111111111111', 'login', null, null, v_asof - interval '90 days'),
    ('e0000000-0002-4000-8000-000000000002', '11111111-1111-1111-1111-111111111111', 'login', null, null, v_asof - interval '90 days' - interval '1 second'),
    ('e0000000-0003-4000-8000-000000000003', '11111111-1111-1111-1111-111111111111', 'login', null, null, v_asof - interval '91 days'),
    ('e0000000-0004-4000-8000-000000000004', '11111111-1111-1111-1111-111111111111', 'login', null, null, v_asof - interval '89 days'),
    ('e0000000-0005-4000-8000-000000000005', '11111111-1111-1111-1111-111111111111', 'account_deleted', 'user', '55555555-5555-5555-5555-555555555555', v_asof - interval '120 days'),
    ('e0000000-0006-4000-8000-000000000006', '11111111-1111-1111-1111-111111111111', 'account_deleted', 'user', '55555555-5555-5555-5555-555555555555', v_asof - interval '120 days'),
    ('e0000000-0007-4000-8000-000000000007', '11111111-1111-1111-1111-111111111111', 'account_deleted', 'user', '55555555-5555-5555-5555-555555555555', v_asof - interval '120 days'),
    ('e0000000-0008-4000-8000-000000000008', '11111111-1111-1111-1111-111111111111', 'account_deleted', 'user', '55555555-5555-5555-5555-555555555555', v_asof - interval '120 days'),
    ('e0000000-0009-4000-8000-000000000009', '11111111-1111-1111-1111-111111111111', 'account_deleted', 'user', '55555555-5555-5555-5555-555555555555', v_asof - interval '120 days'),
    ('e0000000-0010-4000-8000-000000000010', '11111111-1111-1111-1111-111111111111', 'account_deleted', 'user', '55555555-5555-5555-5555-555555555555', v_asof - interval '120 days'),
    ('e0000000-0011-4000-8000-000000000011', '11111111-1111-1111-1111-111111111111', 'account_deleted', 'user', '55555555-5555-5555-5555-555555555555', v_asof - interval '120 days'),
    ('e0000000-0012-4000-8000-000000000012', '11111111-1111-1111-1111-111111111111', 'login', null, null, v_asof - interval '100 days');

  -- 例外記錄（L5／L11 齊全有效；L6 缺理由、L7 缺覆核日期、L8 缺解除條件、
  -- L9 覆核已過、L10 解除已過、L12 理由為空字串。缺項寫入時觸發器會發
  -- NOTICE 提醒，屬預期行為，不代表寫入失敗。）
  insert into public.retention_exceptions (log_id, reason, review_due_at, release_condition, release_due_at, created_by) values
    ('e0000000-0005-4000-8000-000000000005', '安全事件調查：帳號盜用爭議未結', v_asof + interval '30 days', '爭議結案後 30 天', null, '33333333-3333-3333-3333-333333333333'),
    ('e0000000-0006-4000-8000-000000000006', null, v_asof + interval '30 days', '爭議結案後 30 天', null, '33333333-3333-3333-3333-333333333333'),
    ('e0000000-0007-4000-8000-000000000007', '未結爭議：退款申訴處理中', null, '申訴結案後 30 天', null, '33333333-3333-3333-3333-333333333333'),
    ('e0000000-0008-4000-8000-000000000008', '安全事件調查', v_asof + interval '30 days', null, null, '33333333-3333-3333-3333-333333333333'),
    ('e0000000-0009-4000-8000-000000000009', '未結爭議：退款申訴處理中', v_asof - interval '1 day', '申訴結案後 30 天', null, '33333333-3333-3333-3333-333333333333'),
    ('e0000000-0010-4000-8000-000000000010', '法律保留：配合調查', v_asof + interval '30 days', '調查結束後 30 天', v_asof - interval '1 day', '33333333-3333-3333-3333-333333333333'),
    ('e0000000-0011-4000-8000-000000000011', '法律保留：配合調查', v_asof + interval '30 days', '調查結束後 30 天', v_asof + interval '60 days', '33333333-3333-3333-3333-333333333333'),
    ('e0000000-0012-4000-8000-000000000012', '', v_asof + interval '30 days', '爭議結案後 30 天', null, '33333333-3333-3333-3333-333333333333');

  -- dry-run 前的稽核／執行紀錄筆數（供 B04-03 比對：dry-run 不得寫入）。
  update public.test_b04_before
     set audit_before_dry = (select count(*) from public.audit_log),
         runs_before_dry = (select count(*) from public.retention_cleanup_runs);

  -- dry-run 一次，結果供 B04-01／B04-02／B04-04 比對。
  insert into tmp_b04_dry
  select * from public.cleanup_audit_logs(true, 90, v_asof);
end $$;

-- ---------- B04-01：dry-run login 分組正確 ----------
do $$
declare
  r record;
  v_asof timestamptz := '2026-12-02 12:00:00+00';
begin
  select * into r from tmp_b04_dry where action = 'login';
  if r.to_delete = 3 and r.exceptions_retained = 0
     and r.oldest_created_at = v_asof - interval '100 days'
     and r.newest_created_at = v_asof - interval '90 days' - interval '1 second' then
    insert into public.test_results values ('B04-01','PASS','dry-run login：將刪 3 筆（L2／L3／L12）、例外保留 0 筆、日期範圍正確（最舊 100 天前、最晚 90 天＋1 秒前）');
  else
    insert into public.test_results values ('B04-01','FAIL','dry-run login 不符：將刪='||coalesce(r.to_delete::text,'NULL')||'、例外保留='||coalesce(r.exceptions_retained::text,'NULL')||'、最舊='||coalesce(r.oldest_created_at::text,'NULL')||'、最晚='||coalesce(r.newest_created_at::text,'NULL'));
  end if;
exception when others then
  insert into public.test_results values ('B04-01','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B04-02：dry-run account_deleted 分組正確 ----------
do $$
declare
  r record;
  v_asof timestamptz := '2026-12-02 12:00:00+00';
begin
  select * into r from tmp_b04_dry where action = 'account_deleted';
  if r.to_delete = 5 and r.exceptions_retained = 2
     and r.oldest_created_at = v_asof - interval '120 days'
     and r.newest_created_at = v_asof - interval '120 days' then
    insert into public.test_results values ('B04-02','PASS','dry-run account_deleted：將刪 5 筆（L6／L7／L8／L9／L10）、例外保留 2 筆（L5／L11）、日期皆為 120 天前');
  else
    insert into public.test_results values ('B04-02','FAIL','dry-run account_deleted 不符：將刪='||coalesce(r.to_delete::text,'NULL')||'、例外保留='||coalesce(r.exceptions_retained::text,'NULL'));
  end if;
exception when others then
  insert into public.test_results values ('B04-02','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B04-03：dry-run 不寫入任何資料 ----------
do $$
declare
  v_audit bigint; v_runs bigint; b record;
begin
  select * into b from public.test_b04_before;
  select count(*) into v_audit from public.audit_log;
  select count(*) into v_runs from public.retention_cleanup_runs;
  if v_audit = b.audit_before_dry and v_runs = b.runs_before_dry then
    insert into public.test_results values ('B04-03','PASS','dry-run 前後筆數不變：audit_log='||v_audit||'、retention_cleanup_runs='||v_runs||'（純讀不寫入）');
  else
    insert into public.test_results values ('B04-03','FAIL','dry-run 疑似寫入：audit_log '||b.audit_before_dry||'→'||v_audit||'、runs '||b.runs_before_dry||'→'||v_runs);
  end if;
exception when others then
  insert into public.test_results values ('B04-03','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B04-04：執行刪除筆數與 dry-run 一致 ----------
do $$
declare
  v_asof timestamptz := '2026-12-02 12:00:00+00';
  v_dry bigint; v_exec bigint;
begin
  insert into tmp_b04_exec
  select * from public.cleanup_audit_logs(false, 90, v_asof);
  select coalesce(sum(to_delete), 0) into v_dry from tmp_b04_dry;
  select coalesce(sum(to_delete), 0) into v_exec from tmp_b04_exec;
  if v_dry = 8 and v_exec = 8
     and (select to_delete from tmp_b04_exec where action = 'login') = 3
     and (select to_delete from tmp_b04_exec where action = 'account_deleted') = 5 then
    insert into public.test_results values ('B04-04','PASS','執行刪除 8 筆＝dry-run 將刪 8 筆（login 3、account_deleted 5），筆數差為零');
  else
    insert into public.test_results values ('B04-04','FAIL','筆數不一致：dry-run='||v_dry||'、執行='||v_exec);
  end if;
  -- 記錄執行後的 audit_log 筆數（供 B04-18 比對：失敗呼叫不得增減）。
  update public.test_b04_before
     set audit_after_exec = (select count(*) from public.audit_log);
exception when others then
  insert into public.test_results values ('B04-04','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B04-05：執行後再 dry-run，將刪筆數為 0、例外保留不變 ----------
do $$
declare
  v_asof timestamptz := '2026-12-02 12:00:00+00';
  v_to_delete bigint := 0; v_retained bigint := 0; v_rows int := 0;
begin
  create temp table tmp_b04_dry2 (
    action text, to_delete bigint, exceptions_retained bigint,
    oldest_created_at timestamptz, newest_created_at timestamptz);
  insert into tmp_b04_dry2
  select * from public.cleanup_audit_logs(true, 90, v_asof);
  select count(*), coalesce(sum(to_delete), 0), coalesce(sum(exceptions_retained), 0)
    into v_rows, v_to_delete, v_retained from tmp_b04_dry2;
  drop table tmp_b04_dry2;
  if v_to_delete = 0 and v_retained = 2 then
    insert into public.test_results values ('B04-05','PASS','執行後再 dry-run：將刪 0 筆（已清理乾淨）、例外保留 2 筆不變（L5／L11）');
  else
    insert into public.test_results values ('B04-05','FAIL','執行後 dry-run 不符：將刪='||v_to_delete||'、例外保留='||v_retained||'（共 '||v_rows||' 組）');
  end if;
exception when others then
  insert into public.test_results values ('B04-05','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B04-06：90 天邊界——第 90 天保留、第 91 天清理 ----------
do $$
declare n1 int; n2 int; n3 int;
begin
  select count(*) into n1 from public.audit_log where id = 'e0000000-0001-4000-8000-000000000001';
  select count(*) into n2 from public.audit_log where id = 'e0000000-0002-4000-8000-000000000002';
  select count(*) into n3 from public.audit_log where id = 'e0000000-0003-4000-8000-000000000003';
  if n1 = 1 and n2 = 0 and n3 = 0 then
    insert into public.test_results values ('B04-06','PASS','第 90 天（L1）保留、第 90 天＋1 秒（L2）與第 91 天（L3）已清理');
  else
    insert into public.test_results values ('B04-06','FAIL','邊界不符：L1='||n1||'、L2='||n2||'、L3='||n3);
  end if;
exception when others then
  insert into public.test_results values ('B04-06','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B04-07：例外三項齊全者保留 ----------
do $$
declare n5 int; n11 int;
begin
  select count(*) into n5 from public.audit_log where id = 'e0000000-0005-4000-8000-000000000005';
  select count(*) into n11 from public.audit_log where id = 'e0000000-0011-4000-8000-000000000011';
  if n5 = 1 and n11 = 1 then
    insert into public.test_results values ('B04-07','PASS','例外齊全有效者保留：L5（無解除到期日）與 L11（解除到期日在未來）皆仍在');
  else
    insert into public.test_results values ('B04-07','FAIL','例外保留失效：L5='||n5||'、L11='||n11);
  end if;
exception when others then
  insert into public.test_results values ('B04-07','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B04-08：例外缺任一項者清理（含空字串理由） ----------
do $$
declare n6 int; n7 int; n8 int; n12 int; e12 int;
begin
  select count(*) into n6 from public.audit_log where id = 'e0000000-0006-4000-8000-000000000006';
  select count(*) into n7 from public.audit_log where id = 'e0000000-0007-4000-8000-000000000007';
  select count(*) into n8 from public.audit_log where id = 'e0000000-0008-4000-8000-000000000008';
  select count(*) into n12 from public.audit_log where id = 'e0000000-0012-4000-8000-000000000012';
  select count(*) into e12 from public.retention_exceptions where log_id = 'e0000000-0012-4000-8000-000000000012';
  if n6 = 0 and n7 = 0 and n8 = 0 and n12 = 0 and e12 = 0 then
    insert into public.test_results values ('B04-08','PASS','缺項例外皆清理：缺理由（L6）、缺覆核日期（L7）、缺解除條件（L8）、理由空字串（L12）皆已刪除；L12 的例外列隨日誌級聯刪除，無孤兒例外');
  else
    insert into public.test_results values ('B04-08','FAIL','缺項例外未清理乾淨：L6='||n6||'、L7='||n7||'、L8='||n8||'、L12='||n12||'、L12 例外殘留='||e12);
  end if;
exception when others then
  insert into public.test_results values ('B04-08','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B04-09：覆核日期到期未覆核者清理 ----------
do $$
declare n9 int;
begin
  select count(*) into n9 from public.audit_log where id = 'e0000000-0009-4000-8000-000000000009';
  if n9 = 0 then
    insert into public.test_results values ('B04-09','PASS','覆核日期已過未覆核者清理：L9（review_due_at 為 as_of 前 1 天）已刪除，不得靜默續留');
  else
    insert into public.test_results values ('B04-09','FAIL','L9 仍在（覆核逾期卻被保留）');
  end if;
exception when others then
  insert into public.test_results values ('B04-09','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B04-10：解除條件到期者清理 ----------
do $$
declare n10 int;
begin
  select count(*) into n10 from public.audit_log where id = 'e0000000-0010-4000-8000-000000000010';
  if n10 = 0 then
    insert into public.test_results values ('B04-10','PASS','解除條件到期者清理：L10（release_due_at 為 as_of 前 1 天）已刪除');
  else
    insert into public.test_results values ('B04-10','FAIL','L10 仍在（解除到期卻被保留）');
  end if;
exception when others then
  insert into public.test_results values ('B04-10','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B04-11：業務表筆數清理前後不變（誤刪防護） ----------
do $$
declare b record;
  v_posts bigint; v_convs bigint; v_msgs bigint; v_favs bigint; v_follows bigint;
  v_notifs bigint; v_claims bigint; v_reviews bigint; v_reports bigint;
begin
  select * into b from public.test_b04_before;
  select count(*) into v_posts from public.posts;
  select count(*) into v_convs from public.conversations;
  select count(*) into v_msgs from public.messages;
  select count(*) into v_favs from public.user_favorites;
  select count(*) into v_follows from public.user_follows;
  select count(*) into v_notifs from public.notifications;
  select count(*) into v_claims from public.claim_codes;
  select count(*) into v_reviews from public.reviews;
  select count(*) into v_reports from public.reports;
  if v_posts = b.posts_n and v_convs = b.conversations_n and v_msgs = b.messages_n
     and v_favs = b.favorites_n and v_follows = b.follows_n
     and v_notifs = b.notifications_n and v_claims = b.claim_codes_n
     and v_reviews = b.reviews_n and v_reports = b.reports_n then
    insert into public.test_results values ('B04-11','PASS','業務表筆數清理前後不變：posts='||v_posts||'、conversations='||v_convs||'、messages='||v_msgs||'、favorites='||v_favs||'、follows='||v_follows||'、notifications='||v_notifs||'、claim_codes='||v_claims||'、reviews='||v_reviews||'、reports='||v_reports);
  else
    insert into public.test_results values ('B04-11','FAIL','業務表筆數改變：posts '||b.posts_n||'→'||v_posts||'、conversations '||b.conversations_n||'→'||v_convs||'、messages '||b.messages_n||'→'||v_msgs||'、favorites '||b.favorites_n||'→'||v_favs);
  end if;
exception when others then
  insert into public.test_results values ('B04-11','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B04-12：清理結果寫入執行紀錄＋audit_log ----------
do $$
declare
  v_asof timestamptz := '2026-12-02 12:00:00+00';
  v_runs bigint; v_run record; v_logs bigint;
begin
  select count(*) into v_runs from public.retention_cleanup_runs;
  select * into v_run from public.retention_cleanup_runs order by run_at desc limit 1;
  select count(*) into v_logs from public.audit_log
   where action = 'retention_cleanup' and target_type = 'retention_cleanup_run'
     and target_id = v_run.id;
  if v_runs = 1 and v_run.dry_run = false and v_run.deleted_total = 8
     and v_run.exceptions_retained = 2 and v_run.retention_days = 90
     and v_run.cutoff = v_asof - interval '90 days'
     and (v_run.deleted_by_action->>'login') = '3'
     and (v_run.deleted_by_action->>'account_deleted') = '5'
     and v_logs = 1 then
    insert into public.test_results values ('B04-12','PASS','執行紀錄 1 筆（dry_run=false、刪除 8 筆、例外保留 2 筆、cutoff 正確、每動作筆數 login=3／account_deleted=5）；audit_log 有 1 筆 retention_cleanup 摘要指向該執行紀錄');
  else
    insert into public.test_results values ('B04-12','FAIL','執行紀錄不符：runs='||v_runs||'、deleted_total='||coalesce(v_run.deleted_total::text,'NULL')||'、exceptions='||coalesce(v_run.exceptions_retained::text,'NULL')||'、audit 摘要='||v_logs||'、by_action='||coalesce(v_run.deleted_by_action::text,'NULL'));
  end if;
exception when others then
  insert into public.test_results values ('B04-12','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B04-17：參數防呆——保留天數超出範圍明確拒絕 ----------
do $$
declare m text;
begin
  begin
    perform public.cleanup_audit_logs(false, 0);
    insert into public.test_results values ('B04-17','FAIL','保留天數 0 竟未被拒');
    return;
  exception when others then
    m := sqlerrm;
    if m not like '%保留天數須介於%' then
      insert into public.test_results values ('B04-17','FAIL','保留天數 0 被拒但訊息不符：'||left(m, 80));
      return;
    end if;
  end;
  begin
    perform public.cleanup_audit_logs(false, 3651);
    insert into public.test_results values ('B04-17','FAIL','保留天數 3651 竟未被拒');
    return;
  exception when others then
    if sqlerrm not like '%保留天數須介於%' then
      insert into public.test_results values ('B04-17','FAIL','保留天數 3651 被拒但訊息不符：'||left(sqlerrm, 80));
      return;
    end if;
  end;
  insert into public.test_results values ('B04-17','PASS','保留天數 0 天與 3651 天皆被明確拒絕（須介於 1～3650 天），未執行刪除');
exception when others then
  insert into public.test_results values ('B04-17','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- 以下切換身份：普通使用者／匿名／管理員 ----------
\c chasing_test_b04 tester

-- ---------- B04-13：普通使用者呼叫清理被拒 ----------
do $$
declare m text;
begin
  perform set_config('app.current_user', '22222222-2222-2222-2222-222222222222', false);
  perform set_config('app.is_admin', 'false', false);
  begin
    perform public.cleanup_audit_logs(true, 90, '2026-12-02 12:00:00+00'::timestamptz);
    insert into public.test_results values ('B04-13','FAIL','普通使用者 B 竟能呼叫清理函數');
    return;
  exception when others then
    m := sqlerrm;
    if m like '%只有管理員%' then
      insert into public.test_results values ('B04-13','PASS','普通使用者 B 呼叫清理被明確拒絕：'||left(m, 60));
    else
      insert into public.test_results values ('B04-13','FAIL','普通使用者 B 被拒但訊息不符：'||left(m, 80));
    end if;
  end;
exception when others then
  insert into public.test_results values ('B04-13','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B04-15：RLS——普通使用者讀不到例外與執行紀錄；管理員讀得到 ----------
do $$
declare
  v_exc_b int; v_runs_b int; v_exc_c int; v_runs_c int;
begin
  -- B（普通使用者）：兩表皆應為 0 列。
  perform set_config('app.current_user', '22222222-2222-2222-2222-222222222222', false);
  perform set_config('app.is_admin', 'false', false);
  select count(*) into v_exc_b from public.retention_exceptions;
  select count(*) into v_runs_b from public.retention_cleanup_runs;
  -- C（管理員，app.is_admin='true'）：例外剩 2 筆（L5／L11，其餘隨日誌級聯刪除）、執行紀錄 1 筆。
  perform set_config('app.current_user', '33333333-3333-3333-3333-333333333333', false);
  perform set_config('app.is_admin', 'true', false);
  select count(*) into v_exc_c from public.retention_exceptions;
  select count(*) into v_runs_c from public.retention_cleanup_runs;
  if v_exc_b = 0 and v_runs_b = 0 and v_exc_c = 2 and v_runs_c = 1 then
    insert into public.test_results values ('B04-15','PASS','RLS 正確：B 讀例外 0 筆、執行紀錄 0 筆；管理員 C 讀例外 2 筆、執行紀錄 1 筆');
  else
    insert into public.test_results values ('B04-15','FAIL','RLS 不符：B 例外='||v_exc_b||'、B 執行紀錄='||v_runs_b||'、C 例外='||v_exc_c||'、C 執行紀錄='||v_runs_c);
  end if;
exception when others then
  insert into public.test_results values ('B04-15','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B04-16：管理員經 is_admin() 可呼叫 dry-run ----------
do $$
declare
  v_asof timestamptz := '2026-12-02 12:00:00+00';
  v_rows int;
begin
  perform set_config('app.current_user', '33333333-3333-3333-3333-333333333333', false);
  perform set_config('app.is_admin', 'true', false);
  create temp table tmp_b04_admin_dry (
    action text, to_delete bigint, exceptions_retained bigint,
    oldest_created_at timestamptz, newest_created_at timestamptz);
  insert into tmp_b04_admin_dry
  select * from public.cleanup_audit_logs(true, 90, v_asof);
  select count(*) into v_rows from tmp_b04_admin_dry
   where action = 'account_deleted' and to_delete = 0 and exceptions_retained = 2;
  drop table tmp_b04_admin_dry;
  if v_rows = 1 then
    insert into public.test_results values ('B04-16','PASS','管理員 C 經 is_admin() 呼叫 dry-run 成功（account_deleted 將刪 0 筆、例外保留 2 筆，與 service_role 的結果一致）');
  else
    insert into public.test_results values ('B04-16','FAIL','管理員 dry-run 結果不符（應有 account_deleted 將刪 0／保留 2 的一列）');
  end if;
exception when others then
  insert into public.test_results values ('B04-16','FAIL','意外錯誤：'||sqlerrm);
end $$;

\c chasing_test_b04 anon

-- ---------- B04-14：匿名使用者呼叫清理被拒、讀不到例外 ----------
do $$
declare m text; v_exc int;
begin
  begin
    perform public.cleanup_audit_logs(true, 90, '2026-12-02 12:00:00+00'::timestamptz);
    insert into public.test_results values ('B04-14','FAIL','匿名使用者竟能呼叫清理函數');
    return;
  exception when others then
    m := sqlerrm;
    if m not like '%只有管理員%' then
      insert into public.test_results values ('B04-14','FAIL','匿名呼叫被拒但訊息不符：'||left(m, 80));
      return;
    end if;
  end;
  select count(*) into v_exc from public.retention_exceptions;
  if v_exc = 0 then
    insert into public.test_results values ('B04-14','PASS','匿名呼叫清理被明確拒絕，且讀例外記錄為 0 列（RLS 擋下）');
  else
    insert into public.test_results values ('B04-14','FAIL','匿名竟讀到例外記錄 '||v_exc||' 筆');
  end if;
exception when others then
  insert into public.test_results values ('B04-14','FAIL','意外錯誤：'||sqlerrm);
end $$;

\c chasing_test_b04 service_role

-- ---------- B04-18：失敗呼叫未刪改任何列（最終核對） ----------
do $$
declare
  b record; v_audit bigint; n1 int; n5 int; n11 int;
begin
  select * into b from public.test_b04_before;
  select count(*) into v_audit from public.audit_log;
  select count(*) into n1 from public.audit_log where id = 'e0000000-0001-4000-8000-000000000001';
  select count(*) into n5 from public.audit_log where id = 'e0000000-0005-4000-8000-000000000005';
  select count(*) into n11 from public.audit_log where id = 'e0000000-0011-4000-8000-000000000011';
  if v_audit = b.audit_after_exec and n1 = 1 and n5 = 1 and n11 = 1 then
    insert into public.test_results values ('B04-18','PASS','失敗呼叫（B04-13／B04-14／B04-17）未刪改任何列：audit_log 筆數維持 '||v_audit||'，保留的日誌 L1／L5／L11 皆仍在');
  else
    insert into public.test_results values ('B04-18','FAIL','最終核對不符：audit_log '||b.audit_after_exec||'→'||v_audit||'、L1='||n1||'、L5='||n5||'、L11='||n11);
  end if;
  -- 清理本檔的對照表（暫存表隨連線結束自動消失）。
  drop table if exists public.test_b04_before;
exception when others then
  insert into public.test_results values ('B04-18','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B04-19：覆核日期上限——超過建立日＋365 天拒絕寫入；剛好 365 天可寫 ----------
-- F-RV-06 後 created_at 由觸發器鎖定為 now()（INSERT 覆寫），故邊界錨點
-- 取 now()：同一交易內 now() 不變，與觸發器寫入的 created_at 完全一致。
do $$
declare
  v_asof timestamptz := '2026-12-02 12:00:00+00';
  v_created timestamptz := now();
  n_ok int; n_bad int;
begin
  -- 夾具日誌 L20／L20b（皆 120 天前，login 組；action 用非 UUID 字串，
  -- 與 F-R1 守衛相容——見 fix-b04-results.md 跨線核查）。
  insert into public.audit_log (id, actor_id, action, target_type, target_id, created_at) values
    ('e0000000-0020-4000-8000-000000000020', '11111111-1111-1111-1111-111111111111', 'login', null, null, v_asof - interval '120 days'),
    ('e0000000-0021-4000-8000-000000000021', '11111111-1111-1111-1111-111111111111', 'login', null, null, v_asof - interval '120 days');
  -- 剛好建立日＋365 天：可寫（created_at 由觸發器寫為 now()＝v_created）。
  insert into public.retention_exceptions (log_id, reason, review_due_at, release_condition, release_due_at, created_by)
  values ('e0000000-0020-4000-8000-000000000020', '邊界測試：剛好 365 天', v_created + interval '365 days', '測試結案後 30 天', null, '33333333-3333-3333-3333-333333333333');
  -- 建立日＋366 天：拒絕。
  begin
    insert into public.retention_exceptions (log_id, reason, review_due_at, release_condition, release_due_at, created_by)
    values ('e0000000-0021-4000-8000-000000000021', '邊界測試：366 天應拒', v_created + interval '366 days', '測試結案後 30 天', null, '33333333-3333-3333-3333-333333333333');
    insert into public.test_results values ('B04-19','FAIL','覆核日期＝建立日＋366 天竟未被拒');
    return;
  exception when others then
    if sqlerrm not like '%retention_exceptions_review_within_365d%' then
      insert into public.test_results values ('B04-19','FAIL','366 天被拒但訊息不符：'||left(sqlerrm, 80));
      return;
    end if;
  end;
  -- 建立日＋365 天＋1 秒：亦拒絕。
  begin
    insert into public.retention_exceptions (log_id, reason, review_due_at, release_condition, release_due_at, created_by)
    values ('e0000000-0021-4000-8000-000000000021', '邊界測試：365 天＋1 秒應拒', v_created + interval '365 days' + interval '1 second', '測試結案後 30 天', null, '33333333-3333-3333-3333-333333333333');
    insert into public.test_results values ('B04-19','FAIL','覆核日期＝建立日＋365 天＋1 秒竟未被拒');
    return;
  exception when others then
    if sqlerrm not like '%retention_exceptions_review_within_365d%' then
      insert into public.test_results values ('B04-19','FAIL','365 天＋1 秒被拒但訊息不符：'||left(sqlerrm, 80));
      return;
    end if;
  end;
  select count(*) into n_ok from public.retention_exceptions where log_id = 'e0000000-0020-4000-8000-000000000020';
  select count(*) into n_bad from public.retention_exceptions where log_id = 'e0000000-0021-4000-8000-000000000021';
  if n_ok = 1 and n_bad = 0 then
    insert into public.test_results values ('B04-19','PASS','覆核日期上限強制：剛好建立日＋365 天可寫，＋366 天與＋365 天＋1 秒皆被 CHECK 約束拒絕，無殘留列');
  else
    insert into public.test_results values ('B04-19','FAIL','上限寫入結果不符：365 天列='||n_ok||'、366 天列='||n_bad);
  end if;
exception when others then
  insert into public.test_results values ('B04-19','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B04-20：覆核日期上限——UPDATE 超過上限亦拒絕，列保持原值 ----------
-- F-RV-06 後 created_at 由觸發器鎖定，故錨點改為從列上讀取實際建立日。
do $$
declare
  v_created timestamptz;
  v_review timestamptz;
begin
  select created_at into v_created from public.retention_exceptions where log_id = 'e0000000-0020-4000-8000-000000000020';
  begin
    update public.retention_exceptions set review_due_at = v_created + interval '366 days'
     where log_id = 'e0000000-0020-4000-8000-000000000020';
    insert into public.test_results values ('B04-20','FAIL','UPDATE 覆核日期至建立日＋366 天竟未被拒');
    return;
  exception when others then
    if sqlerrm not like '%retention_exceptions_review_within_365d%' then
      insert into public.test_results values ('B04-20','FAIL','UPDATE 被拒但訊息不符：'||left(sqlerrm, 80));
      return;
    end if;
  end;
  select review_due_at into v_review from public.retention_exceptions where log_id = 'e0000000-0020-4000-8000-000000000020';
  if v_review = v_created + interval '365 days' then
    insert into public.test_results values ('B04-20','PASS','UPDATE 覆核日期超過上限被 CHECK 拒絕，列保持原值（建立日＋365 天）');
  else
    insert into public.test_results values ('B04-20','FAIL','UPDATE 被拒但列被改動：review_due_at='||coalesce(v_review::text,'NULL'));
  end if;
exception when others then
  insert into public.test_results values ('B04-20','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B04-21 前置：建立 L21 例外（與續留 UPDATE 分屬兩個交易，
-- 使 now() 推進、updated_at 可嚴格比較；單一交易內 now() 不變） ----------
do $$
declare
  v_asof timestamptz := '2026-12-02 12:00:00+00';
begin
  insert into public.audit_log (id, actor_id, action, target_type, target_id, created_at) values
    ('e0000000-0022-4000-8000-000000000022', '11111111-1111-1111-1111-111111111111', 'login', null, null, v_asof - interval '120 days');
  insert into public.retention_exceptions (log_id, reason, review_due_at, release_condition, release_due_at, created_by)
  values ('e0000000-0022-4000-8000-000000000022', '調查中：爭議未結', v_asof + interval '30 days', '爭議結案後 30 天', null, '33333333-3333-3333-3333-333333333333');
end $$;

-- ---------- B04-21：續留——重新登記理由＋新覆核日期（上限內）成功，留痕正確 ----------
do $$
declare
  v_asof timestamptz := '2026-12-02 12:00:00+00';
  v_exc_id uuid;
  v_before timestamptz; v_after timestamptz; v_by uuid;
  n_upd int; v_reason text; v_review timestamptz;
begin
  select id, updated_at into v_exc_id, v_before
    from public.retention_exceptions where log_id = 'e0000000-0022-4000-8000-000000000022';
  -- 續留：重新登記理由＋新覆核日期（as_of＋300 天；建立日為寫入當下的
  -- now()，約等於 as_of，故距建立日約 300 天，上限內）。
  update public.retention_exceptions
     set reason = '續留：爭議仍未結，需繼續保留', review_due_at = v_asof + interval '300 days'
   where id = v_exc_id;
  select updated_at, updated_by, reason, review_due_at
    into v_after, v_by, v_reason, v_review
    from public.retention_exceptions where id = v_exc_id;
  select count(*) into n_upd from public.audit_log
   where action = 'retention_exception_updated' and target_type = 'retention_exception' and target_id = v_exc_id;
  if v_after > v_before and v_by is null
     and v_reason = '續留：爭議仍未結，需繼續保留'
     and v_review = v_asof + interval '300 days'
     and n_upd = 1 then
    insert into public.test_results values ('B04-21','PASS','續留成功：理由重新登記＋覆核日期延至 as_of＋300 天（距建立日約 300 天，上限內）；updated_at 由觸發器更新（'||v_before||'→'||v_after||'），service_role 無 JWT 故 updated_by 為 NULL；audit_log 有 1 筆 retention_exception_updated');
  else
    insert into public.test_results values ('B04-21','FAIL','續留留痕不符：updated_at '||coalesce(v_before::text,'NULL')||'→'||coalesce(v_after::text,'NULL')||'、updated_by='||coalesce(v_by::text,'NULL')||'、理由='||coalesce(v_reason,'NULL')||'、覆核日='||coalesce(v_review::text,'NULL')||'、audit updated 筆數='||n_upd);
  end if;
exception when others then
  insert into public.test_results values ('B04-21','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B04-22：續留無理由——延長覆核日期但理由為空，明確拒絕 ----------
do $$
declare
  v_asof timestamptz := '2026-12-02 12:00:00+00';
  v_review timestamptz; v_reason text;
begin
  insert into public.audit_log (id, actor_id, action, target_type, target_id, created_at) values
    ('e0000000-0023-4000-8000-000000000023', '11111111-1111-1111-1111-111111111111', 'login', null, null, v_asof - interval '120 days');
  -- 缺理由的例外可寫入（缺項僅 NOTICE），但不得延長覆核日期。
  insert into public.retention_exceptions (log_id, reason, review_due_at, release_condition, release_due_at, created_by)
  values ('e0000000-0023-4000-8000-000000000023', null, v_asof + interval '30 days', '爭議結案後 30 天', null, '33333333-3333-3333-3333-333333333333');
  begin
    update public.retention_exceptions set review_due_at = v_asof + interval '60 days'
     where log_id = 'e0000000-0023-4000-8000-000000000023';
    insert into public.test_results values ('B04-22','FAIL','理由為空卻能延長覆核日期');
    return;
  exception when others then
    if sqlerrm not like '%續留須重新登記理由%' then
      insert into public.test_results values ('B04-22','FAIL','延長被拒但訊息不符：'||left(sqlerrm, 80));
      return;
    end if;
  end;
  select review_due_at, reason into v_review, v_reason
    from public.retention_exceptions where log_id = 'e0000000-0023-4000-8000-000000000023';
  if v_review = v_asof + interval '30 days' and v_reason is null then
    insert into public.test_results values ('B04-22','PASS','理由為空的例外延長覆核日期被續留守衛明確拒絕，列保持原值（覆核日＋30 天、理由仍空）');
  else
    insert into public.test_results values ('B04-22','FAIL','延長被拒但列被改動：覆核日='||coalesce(v_review::text,'NULL')||'、理由='||coalesce(v_reason,'NULL'));
  end if;
exception when others then
  insert into public.test_results values ('B04-22','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B04-23：例外變更留痕——新增／續留／解除皆寫 audit_log，內容最小化 ----------
do $$
declare
  v_asof timestamptz := '2026-12-02 12:00:00+00';
  v_exc_id uuid;
  n_created int; n_updated int; n_released int; n_leak int;
  v_actor uuid; v_upd_by uuid; v_upd_at timestamptz;
begin
  insert into public.audit_log (id, actor_id, action, target_type, target_id, created_at) values
    ('e0000000-0024-4000-8000-000000000024', '11111111-1111-1111-1111-111111111111', 'login', null, null, v_asof - interval '120 days');
  insert into public.retention_exceptions (log_id, reason, review_due_at, release_condition, release_due_at, created_by)
  values ('e0000000-0024-4000-8000-000000000024', '留痕測試：新增', v_asof + interval '30 days', '測試結案後 30 天', null, '33333333-3333-3333-3333-333333333333')
  returning id into v_exc_id;
  -- 新增：1 筆 created，actor 為 NULL（service_role 無 JWT）；target_id 為
  -- 例外列 id，不得為原始日誌 id（內容最小化，不含原始 UUID）。
  select count(*) into n_created from public.audit_log
   where action = 'retention_exception_created' and target_type = 'retention_exception' and target_id = v_exc_id;
  select actor_id into v_actor from public.audit_log
   where action = 'retention_exception_created' and target_id = v_exc_id;
  select count(*) into n_leak from public.audit_log
   where action like 'retention_exception\_%' and target_id = 'e0000000-0024-4000-8000-000000000024';
  select updated_by, updated_at into v_upd_by, v_upd_at
    from public.retention_exceptions where id = v_exc_id;
  if n_created <> 1 or v_actor is not null or n_leak <> 0 or v_upd_by is not null or v_upd_at is null then
    insert into public.test_results values ('B04-23','FAIL','新增留痕不符：created='||n_created||'、actor='||coalesce(v_actor::text,'NULL')||'、原始日誌 id 外洩筆數='||n_leak||'、updated_by='||coalesce(v_upd_by::text,'NULL')||'、updated_at='||coalesce(v_upd_at::text,'NULL'));
    return;
  end if;
  -- 續留（UPDATE）：1 筆 updated。
  update public.retention_exceptions set reason = '留痕測試：續留改理由' where id = v_exc_id;
  select count(*) into n_updated from public.audit_log
   where action = 'retention_exception_updated' and target_type = 'retention_exception' and target_id = v_exc_id;
  if n_updated <> 1 then
    insert into public.test_results values ('B04-23','FAIL','續留留痕不符：updated 筆數='||n_updated);
    return;
  end if;
  -- 解除（DELETE，父日誌仍在）：1 筆 released；例外列消失、日誌仍在。
  delete from public.retention_exceptions where id = v_exc_id;
  select count(*) into n_released from public.audit_log
   where action = 'retention_exception_released' and target_type = 'retention_exception' and target_id = v_exc_id;
  if n_released = 1
     and (select count(*) from public.retention_exceptions where id = v_exc_id) = 0
     and (select count(*) from public.audit_log where id = 'e0000000-0024-4000-8000-000000000024') = 1 then
    insert into public.test_results values ('B04-23','PASS','例外變更皆留痕：新增／續留／解除各 1 筆 retention_exception_created／_updated／_released（target_id 皆為例外列 id，不含原始日誌 UUID；service_role 寫入故 actor 為 NULL）；updated_at／updated_by 由觸發器維護');
  else
    insert into public.test_results values ('B04-23','FAIL','解除留痕不符：released='||n_released);
  end if;
exception when others then
  insert into public.test_results values ('B04-23','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B04-24：級聯刪除不偽造解除紀錄——清理刪日誌時例外隨之消失，不寫 released ----------
do $$
declare
  v_asof timestamptz := '2026-12-02 12:00:00+00';
  v_exc_id uuid;
  v_deleted bigint;
  n_released int; n_log int; n_exc int; n_l20 int; n_l21 int;
begin
  insert into public.audit_log (id, actor_id, action, target_type, target_id, created_at) values
    ('e0000000-0025-4000-8000-000000000025', '11111111-1111-1111-1111-111111111111', 'login', null, null, v_asof - interval '120 days');
  -- 缺理由的無效例外：清理時對應日誌應刪、例外列級聯消失。
  insert into public.retention_exceptions (log_id, reason, review_due_at, release_condition, release_due_at, created_by)
  values ('e0000000-0025-4000-8000-000000000025', null, v_asof + interval '30 days', '測試結案後 30 天', null, '33333333-3333-3333-3333-333333333333')
  returning id into v_exc_id;
  select coalesce(sum(to_delete), 0) into v_deleted
    from public.cleanup_audit_logs(false, 90, v_asof);
  select count(*) into n_released from public.audit_log
   where action = 'retention_exception_released' and target_type = 'retention_exception' and target_id = v_exc_id;
  select count(*) into n_log from public.audit_log where id = 'e0000000-0025-4000-8000-000000000025';
  select count(*) into n_exc from public.retention_exceptions where id = v_exc_id;
  select count(*) into n_l20 from public.audit_log where id = 'e0000000-0020-4000-8000-000000000020';
  select count(*) into n_l21 from public.audit_log where id = 'e0000000-0022-4000-8000-000000000022';
  -- 本次清理應刪 4 筆：L20b（無例外）、L22（缺理由）、L23（已解除）、L24（缺理由）；
  -- L20（有效例外，覆核日＋365 天）、L21（有效例外，已續留）須保留。
  if v_deleted = 4 and n_released = 0 and n_log = 0 and n_exc = 0 and n_l20 = 1 and n_l21 = 1 then
    insert into public.test_results values ('B04-24','PASS','級聯刪除不偽造解除紀錄：清理刪 4 筆（L20b／L22／L23／L24），L24 例外列級聯消失且無 retention_exception_released 紀錄；有效例外 L20／L21 的日誌仍保留');
  else
    insert into public.test_results values ('B04-24','FAIL','級聯留痕不符：本次刪除='||v_deleted||'、released='||n_released||'、L24 日誌='||n_log||'、L24 例外='||n_exc||'、L20='||n_l20||'、L21='||n_l21);
  end if;
exception when others then
  insert into public.test_results values ('B04-24','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B04-25／B04-26 前置：建立 L25／L26 日誌（service_role 寫入；
-- tester 身份無 audit_log INSERT 政策，故日誌須先由 service_role 建好） ----------
do $$
declare
  v_asof timestamptz := '2026-12-02 12:00:00+00';
begin
  insert into public.audit_log (id, actor_id, action, target_type, target_id, created_at) values
    ('e0000000-0026-4000-8000-000000000026', '11111111-1111-1111-1111-111111111111', 'login', null, null, v_asof - interval '120 days'),
    ('e0000000-0027-4000-8000-000000000027', '11111111-1111-1111-1111-111111111111', 'login', null, null, v_asof - interval '120 days');
end $$;

\c chasing_test_b04 tester

-- ---------- B04-25：管理員經 Data API 路徑新增／續留／解除例外，留痕含正確行為人 ----------
-- 關鍵：audit_log 無使用者 INSERT 政策，例外變更的稽核寫入須走 SECURITY DEFINER
-- 觸發器（log_retention_exception_change）；非 definer 寫法會在此被 RLS 擋下。
do $$
declare
  v_asof timestamptz := '2026-12-02 12:00:00+00';
  v_exc_id uuid;
  n_created int; n_updated int; n_released int;
  v_actor uuid; v_by uuid;
begin
  perform set_config('app.current_user', '33333333-3333-3333-3333-333333333333', false);
  perform set_config('app.is_admin', 'true', false);
  insert into public.retention_exceptions (log_id, reason, review_due_at, release_condition, release_due_at, created_by)
  values ('e0000000-0026-4000-8000-000000000026', '管理員留痕測試：新增', v_asof + interval '30 days', '測試結案後 30 天', null, '33333333-3333-3333-3333-333333333333')
  returning id into v_exc_id;
  select updated_by into v_by from public.retention_exceptions where id = v_exc_id;
  select count(*) into n_created from public.audit_log
   where action = 'retention_exception_created' and target_type = 'retention_exception' and target_id = v_exc_id;
  select actor_id into v_actor from public.audit_log
   where action = 'retention_exception_created' and target_type = 'retention_exception' and target_id = v_exc_id;
  if v_by <> '33333333-3333-3333-3333-333333333333' or n_created <> 1
     or v_actor <> '33333333-3333-3333-3333-333333333333' then
    insert into public.test_results values ('B04-25','FAIL','管理員新增留痕不符：updated_by='||coalesce(v_by::text,'NULL')||'、created='||n_created||'、actor='||coalesce(v_actor::text,'NULL'));
    return;
  end if;
  update public.retention_exceptions set reason = '管理員留痕測試：續留' where id = v_exc_id;
  select count(*) into n_updated from public.audit_log
   where action = 'retention_exception_updated' and target_type = 'retention_exception' and target_id = v_exc_id;
  select actor_id into v_actor from public.audit_log
   where action = 'retention_exception_updated' and target_type = 'retention_exception' and target_id = v_exc_id;
  if n_updated <> 1 or v_actor <> '33333333-3333-3333-3333-333333333333' then
    insert into public.test_results values ('B04-25','FAIL','管理員續留留痕不符：updated='||n_updated||'、actor='||coalesce(v_actor::text,'NULL'));
    return;
  end if;
  delete from public.retention_exceptions where id = v_exc_id;
  select count(*) into n_released from public.audit_log
   where action = 'retention_exception_released' and target_type = 'retention_exception' and target_id = v_exc_id;
  select actor_id into v_actor from public.audit_log
   where action = 'retention_exception_released' and target_type = 'retention_exception' and target_id = v_exc_id;
  if n_released = 1 and v_actor = '33333333-3333-3333-3333-333333333333'
     and (select count(*) from public.audit_log where id = 'e0000000-0026-4000-8000-000000000026') = 1 then
    insert into public.test_results values ('B04-25','PASS','管理員 C 經 Data API 路徑新增／續留／解除例外皆留痕（created／updated／released 各 1 筆，actor 皆為 C）；updated_by 為 C；SECURITY DEFINER 觸發器寫入未被 RLS 擋下');
  else
    insert into public.test_results values ('B04-25','FAIL','管理員解除留痕不符：released='||n_released||'、actor='||coalesce(v_actor::text,'NULL'));
  end if;
exception when others then
  insert into public.test_results values ('B04-25','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B04-26：普通使用者寫例外被 RLS 拒絕，且不產生任何稽核列 ----------
do $$
declare
  v_asof timestamptz := '2026-12-02 12:00:00+00';
  v_before bigint; v_after bigint; n_exc int;
begin
  -- 先以管理員身份記下目前 created 筆數。
  perform set_config('app.current_user', '33333333-3333-3333-3333-333333333333', false);
  perform set_config('app.is_admin', 'true', false);
  select count(*) into v_before from public.audit_log where action = 'retention_exception_created';
  -- 切 B（普通使用者）：寫入應被 RLS 拒絕。
  perform set_config('app.current_user', '22222222-2222-2222-2222-222222222222', false);
  perform set_config('app.is_admin', 'false', false);
  begin
    insert into public.retention_exceptions (log_id, reason, review_due_at, release_condition, release_due_at, created_by)
    values ('e0000000-0027-4000-8000-000000000027', '普通使用者偽造例外', v_asof + interval '30 days', '測試結案後 30 天', null, '22222222-2222-2222-2222-222222222222');
    insert into public.test_results values ('B04-26','FAIL','普通使用者 B 竟能寫入例外');
    return;
  exception when others then
    if sqlerrm not like '%row-level security%' and sqlerrm not like '%policy%' then
      insert into public.test_results values ('B04-26','FAIL','B 被拒但不是 RLS 拒絕：'||left(sqlerrm, 80));
      return;
    end if;
  end;
  -- 切回管理員：確認無例外列、無新增稽核列。
  perform set_config('app.current_user', '33333333-3333-3333-3333-333333333333', false);
  perform set_config('app.is_admin', 'true', false);
  select count(*) into n_exc from public.retention_exceptions where log_id = 'e0000000-0027-4000-8000-000000000027';
  select count(*) into v_after from public.audit_log where action = 'retention_exception_created';
  if n_exc = 0 and v_after = v_before then
    insert into public.test_results values ('B04-26','PASS','普通使用者 B 寫例外被 RLS 拒絕，且未產生例外列、未產生 retention_exception_created 稽核列');
  else
    insert into public.test_results values ('B04-26','FAIL','B 被拒但仍有殘留：例外列='||n_exc||'、created 筆數 '||v_before||'→'||v_after);
  end if;
exception when others then
  insert into public.test_results values ('B04-26','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- B04-25／B04-26 以 tester 身份執行；B04-27～B04-29 須先建夾具日誌，
-- tester 無 audit_log INSERT 政策，故先切回 service_role。
\c chasing_test_b04 service_role

-- ---------- B04-27：F-RV-06——INSERT 指定未來 created_at 被覆寫為 now()；重審員 INSERT 重現被拒 ----------
do $$
declare
  v_asof timestamptz := '2026-12-02 12:00:00+00';
  v_now timestamptz := now();
  v_exc_id uuid;
  v_created timestamptz;
  n_bad int;
begin
  insert into public.audit_log (id, actor_id, action, target_type, target_id, created_at) values
    ('e0000000-0028-4000-8000-000000000028', '11111111-1111-1111-1111-111111111111', 'login', null, null, v_asof - interval '120 days'),
    ('e0000000-0029-4000-8000-000000000029', '11111111-1111-1111-1111-111111111111', 'login', null, null, v_asof - interval '120 days');
  -- (a) 重審員重現 RV2-365-B INSERT 路徑：created_at='2027-12-02'、
  -- review_due_at='2028-12-01'（恰為指定 created_at＋365 天；距今 729 天）。
  -- 觸發器將 created_at 覆寫為 now()，覆核日超出 now()＋365 天，
  -- 故須被 CHECK 拒絕，不得寫入。
  begin
    insert into public.retention_exceptions (log_id, reason, review_due_at, release_condition, release_due_at, created_by, created_at)
    values ('e0000000-0028-4000-8000-000000000028', '重現測試：未來建立日', '2028-12-01 12:00:00+00', '結案後 30 天', null, '33333333-3333-3333-3333-333333333333', '2027-12-02 12:00:00+00');
    insert into public.test_results values ('B04-27','FAIL','重審員 INSERT 重現竟未被拒（created_at=2027-12-02、review_due_at=2028-12-01，距今 729 天）');
    return;
  exception when others then
    if sqlerrm not like '%retention_exceptions_review_within_365d%' then
      insert into public.test_results values ('B04-27','FAIL','重現被拒但訊息不符：'||left(sqlerrm, 80));
      return;
    end if;
  end;
  select count(*) into n_bad from public.retention_exceptions where log_id = 'e0000000-0028-4000-8000-000000000028';
  if n_bad <> 0 then
    insert into public.test_results values ('B04-27','FAIL','重現被拒但仍有殘留列：L28 例外='||n_bad);
    return;
  end if;
  -- (b) INSERT 指定過去 created_at：寫入成功，但 created_at 被覆寫為
  -- now()（同一交易內 now() 不變，與 v_now 完全一致），而非指定值。
  insert into public.retention_exceptions (log_id, reason, review_due_at, release_condition, release_due_at, created_by, created_at)
  values ('e0000000-0029-4000-8000-000000000029', '覆寫測試：指定過去建立日', v_now + interval '30 days', '測試結案後 30 天', null, '33333333-3333-3333-3333-333333333333', '2020-01-01 00:00:00+00')
  returning id, created_at into v_exc_id, v_created;
  if v_created = v_now then
    insert into public.test_results values ('B04-27','PASS','INSERT 指定未來 created_at 的重現被 CHECK 拒絕（無殘留列）；指定過去 created_at（2020-01-01）者寫入成功但 created_at 被覆寫為 now()（'||v_created||'），非指定值');
  else
    insert into public.test_results values ('B04-27','FAIL','created_at 未被覆寫為 now()：指定 2020-01-01，實際='||coalesce(v_created::text,'NULL')||'、v_now='||v_now);
  end if;
exception when others then
  insert into public.test_results values ('B04-27','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B04-28：F-RV-06——UPDATE 改寫 created_at 被拒，列保持原值 ----------
do $$
declare
  v_asof timestamptz := '2026-12-02 12:00:00+00';
  v_exc_id uuid;
  v_created timestamptz; v_created2 timestamptz; v_review timestamptz;
begin
  insert into public.audit_log (id, actor_id, action, target_type, target_id, created_at) values
    ('e0000000-0030-4000-8000-000000000030', '11111111-1111-1111-1111-111111111111', 'login', null, null, v_asof - interval '120 days');
  insert into public.retention_exceptions (log_id, reason, review_due_at, release_condition, release_due_at, created_by)
  values ('e0000000-0030-4000-8000-000000000030', '改寫測試：正常例外', v_asof + interval '30 days', '測試結案後 30 天', null, '33333333-3333-3333-3333-333333333333')
  returning id, created_at into v_exc_id, v_created;
  -- 改寫 created_at 為未來日期：明確拒絕。
  begin
    update public.retention_exceptions set created_at = '2027-12-02 12:00:00+00' where id = v_exc_id;
    insert into public.test_results values ('B04-28','FAIL','UPDATE 改寫 created_at 為 2027-12-02 竟未被拒');
    return;
  exception when others then
    if sqlerrm not like '%created_at 不可改寫%' then
      insert into public.test_results values ('B04-28','FAIL','改寫被拒但訊息不符：'||left(sqlerrm, 80));
      return;
    end if;
  end;
  -- 改寫 created_at 為過去日期：亦拒絕（任何改寫皆拒，非僅未來日期）。
  begin
    update public.retention_exceptions set created_at = '2020-01-01 00:00:00+00' where id = v_exc_id;
    insert into public.test_results values ('B04-28','FAIL','UPDATE 改寫 created_at 為 2020-01-01 竟未被拒');
    return;
  exception when others then
    if sqlerrm not like '%created_at 不可改寫%' then
      insert into public.test_results values ('B04-28','FAIL','改寫被拒但訊息不符：'||left(sqlerrm, 80));
      return;
    end if;
  end;
  select created_at, review_due_at into v_created2, v_review
    from public.retention_exceptions where id = v_exc_id;
  if v_created2 = v_created and v_review = v_asof + interval '30 days' then
    insert into public.test_results values ('B04-28','PASS','UPDATE 改寫 created_at（未來／過去日期）皆被明確拒絕（created_at 不可改寫），列保持原值（created_at='||v_created||'、覆核日 as_of＋30 天）');
  else
    insert into public.test_results values ('B04-28','FAIL','改寫被拒但列被改動：created_at '||coalesce(v_created::text,'NULL')||'→'||coalesce(v_created2::text,'NULL')||'、覆核日='||coalesce(v_review::text,'NULL'));
  end if;
exception when others then
  insert into public.test_results values ('B04-28','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B04-29：F-RV-06——365 天上限在 created_at 鎖定後不可繞過（重審員 UPDATE 路徑重現） ----------
do $$
declare
  v_asof timestamptz := '2026-12-02 12:00:00+00';
  v_exc_id uuid;
  v_created timestamptz; v_created2 timestamptz; v_review timestamptz;
begin
  insert into public.audit_log (id, actor_id, action, target_type, target_id, created_at) values
    ('e0000000-0031-4000-8000-000000000031', '11111111-1111-1111-1111-111111111111', 'login', null, null, v_asof - interval '120 days');
  insert into public.retention_exceptions (log_id, reason, review_due_at, release_condition, release_due_at, created_by)
  values ('e0000000-0031-4000-8000-000000000031', '繞過測試：正常例外', v_asof + interval '30 days', '測試結案後 30 天', null, '33333333-3333-3333-3333-333333333333')
  returning id, created_at into v_exc_id, v_created;
  -- (a) 重審員重現 RV2-365-B UPDATE 路徑第一步：先改 created_at 為未來日期。
  begin
    update public.retention_exceptions set created_at = '2027-12-02 12:00:00+00' where id = v_exc_id;
    insert into public.test_results values ('B04-29','FAIL','UPDATE 路徑第一步：改寫 created_at 竟未被拒');
    return;
  exception when others then
    if sqlerrm not like '%created_at 不可改寫%' then
      insert into public.test_results values ('B04-29','FAIL','第一步被拒但訊息不符：'||left(sqlerrm, 80));
      return;
    end if;
  end;
  -- (b) 第二步：延覆核日至 2028-12-01（若第一步得逞，即為新錨點＋365 天）。
  -- created_at 仍為真實建立日，故須被 CHECK 拒絕。
  begin
    update public.retention_exceptions set review_due_at = '2028-12-01 12:00:00+00' where id = v_exc_id;
    insert into public.test_results values ('B04-29','FAIL','UPDATE 路徑第二步：覆核日延至 2028-12-01 竟未被拒');
    return;
  exception when others then
    if sqlerrm not like '%retention_exceptions_review_within_365d%' then
      insert into public.test_results values ('B04-29','FAIL','第二步被拒但訊息不符：'||left(sqlerrm, 80));
      return;
    end if;
  end;
  -- (c) 覆核日延至真實建立日＋366 天：亦拒絕（上限錨點為真實建立日）。
  begin
    update public.retention_exceptions set review_due_at = v_created + interval '366 days' where id = v_exc_id;
    insert into public.test_results values ('B04-29','FAIL','覆核日延至建立日＋366 天竟未被拒');
    return;
  exception when others then
    if sqlerrm not like '%retention_exceptions_review_within_365d%' then
      insert into public.test_results values ('B04-29','FAIL','366 天被拒但訊息不符：'||left(sqlerrm, 80));
      return;
    end if;
  end;
  select created_at, review_due_at into v_created2, v_review
    from public.retention_exceptions where id = v_exc_id;
  if v_created2 = v_created and v_review = v_asof + interval '30 days' then
    insert into public.test_results values ('B04-29','PASS','365 天上限不可繞過：先改 created_at 再延覆核日的兩步重現皆被拒（created_at 不可改寫／CHECK），覆核日延至建立日＋366 天亦拒；列保持原值（created_at='||v_created||'、覆核日 as_of＋30 天）');
  else
    insert into public.test_results values ('B04-29','FAIL','繞過被拒但列被改動：created_at '||coalesce(v_created::text,'NULL')||'→'||coalesce(v_created2::text,'NULL')||'、覆核日='||coalesce(v_review::text,'NULL'));
  end if;
exception when others then
  insert into public.test_results values ('B04-29','FAIL','意外錯誤：'||sqlerrm);
end $$;

\c chasing_test_b04 service_role

-- CHASING V0.2 S0 帳號刪除測試：06 斷言腳本
-- 執行方式：先跑 rebuild.sh（0001–0008＋02a／02b＋03），再以 service_role 跑本檔：
--   psql -v ON_ERROR_STOP=1 -d chasing_test -U service_role -f 06-s0-tests.sql
-- 測試帳號：D=44444444…（本檔自建自刪，不動 A／B／C 的既有夾具）
-- 每項測試一個 DO 區塊，結果寫入 public.test_results（PASS／FAIL＋說明），
-- 仿照 03-rls-tests.sql 的寫法。刪除函數的回傳值暫存 public.test_s0_result。
-- 注意：本檔以 \c 切換 tester／service_role（仿 02b-fixtures.sql 的做法）。
-- 0009（B01，S0-L3）：anonymize_user 改為三參數（p_user_id, p_hmac_key,
-- p_key_version），呼叫須傳測試金鑰 'test-only-key'（僅供測試，見檔內註解）；
-- account_deleted 稽核不再寫原始 UUID，改寫 HMAC 假名（S0-06／S0-07 已同步更新）。

\c chasing_test service_role

-- ---------- 測試帳號 D 與夾具（service_role 直接寫入，繞過 RLS 與守衛） ----------
insert into auth.users (id, email) values
  ('44444444-4444-4444-4444-444444444444', 'd@test.local')
on conflict (id) do nothing;
-- handle_new_user 觸發器自動建立 profiles＋user_preferences
update public.profiles
set nickname = 'D測試暱稱',
    avatar_path = 'avatars/44444444-4444-4444-4444-444444444444/avatar.jpg'
where user_id = '44444444-4444-4444-4444-444444444444';

-- D 的私人集合資料
insert into public.user_follows (user_id, star_id) values ('44444444-4444-4444-4444-444444444444', 'IVE');
insert into public.user_favorites (user_id, event_id) values ('44444444-4444-4444-4444-444444444444', 'ive-pubg-1202');
insert into public.user_events (user_id, title) values ('44444444-4444-4444-4444-444444444444', 'D 的個人行程');
insert into public.user_fanclubs (user_id, fanclub_id) values ('44444444-4444-4444-4444-444444444444', 'DIVE');
insert into public.notifications (user_id, type, ref_id)
values ('44444444-4444-4444-4444-444444444444', 'test-s0', 'aaaaaaaa-0001-4000-8000-000000000001');
insert into storage.objects (bucket_id, name, owner)
values ('avatars', '44444444-4444-4444-4444-444444444444/avatar.jpg', '44444444-4444-4444-4444-444444444444');

-- D 的帖子：P8 已發布（含聯絡方式，供遮罩測試）、P9 草稿（無參照，應硬刪）、
-- P10 草稿但有對話 C8 參照（應改匿名化保留，fallback）
insert into public.posts (id, author_id, kind, title, body, status) values
  ('aaaaaaaa-0008-4000-8000-000000000008', '44444444-4444-4444-4444-444444444444', 'free', 'P8 D 的已發布帖', '面交請打 0912345678，或寫信 d@example.com', 'pending'),
  ('aaaaaaaa-0009-4000-8000-000000000009', '44444444-4444-4444-4444-444444444444', 'free', 'P9 D 的草稿帖', '草稿內文', 'pending'),
  ('aaaaaaaa-0010-4000-8000-000000000010', '44444444-4444-4444-4444-444444444444', 'free', 'P10 D 的有參照草稿帖', '草稿內文', 'pending');
update public.posts set status = 'published' where id = 'aaaaaaaa-0008-4000-8000-000000000008';

-- 對話：C6 已關閉（P8 上，發起人 B、帖主 D）、C7 待處理（P7 上，發起人 D、帖主 B）、
-- C8 待處理（P10 上，發起人 B、帖主 D）
insert into public.conversations (id, post_id, initiator_id, owner_id, status) values
  ('bbbbbbbb-0011-4000-8000-000000000011', 'aaaaaaaa-0008-4000-8000-000000000008', '22222222-2222-2222-2222-222222222222', '44444444-4444-4444-4444-444444444444', 'closed'),
  ('bbbbbbbb-0012-4000-8000-000000000012', 'aaaaaaaa-0007-4000-8000-000000000007', '44444444-4444-4444-4444-444444444444', '22222222-2222-2222-2222-222222222222', 'pending'),
  ('bbbbbbbb-0013-4000-8000-000000000013', 'aaaaaaaa-0010-4000-8000-000000000010', '22222222-2222-2222-2222-222222222222', '44444444-4444-4444-4444-444444444444', 'pending');

-- 訊息：M-D1（C6，D 發，含電話）、M-B1（C6，B 發，對方訊息應不動）、M-D2（C7，D 發）
insert into public.messages (id, conversation_id, sender_id, body, client_msg_id) values
  ('cccccccc-0001-4000-8000-000000000001', 'bbbbbbbb-0011-4000-8000-000000000011', '44444444-4444-4444-4444-444444444444', 'D 在 C6 的訊息，電話 0987654321', 'm-s0-d1'),
  ('cccccccc-0002-4000-8000-000000000002', 'bbbbbbbb-0011-4000-8000-000000000011', '22222222-2222-2222-2222-222222222222', 'B 在 C6 的訊息', 'm-s0-b1'),
  ('cccccccc-0003-4000-8000-000000000003', 'bbbbbbbb-0012-4000-8000-000000000012', '44444444-4444-4444-4444-444444444444', 'D 在 C7 的申請訊息', 'm-s0-d2');

-- 評價：R-D1（D 評 B，含郵箱）、R-D2（B 評 D，對方文字應不改寫）
insert into public.reviews (id, conversation_id, reviewer_id, reviewee_id, stars, body) values
  ('dddddddd-0001-4000-8000-000000000001', 'bbbbbbbb-0011-4000-8000-000000000011', '44444444-4444-4444-4444-444444444444', '22222222-2222-2222-2222-222222222222', 5, 'D 給 B 的評價，信箱 d@example.com'),
  ('dddddddd-0002-4000-8000-000000000002', 'bbbbbbbb-0011-4000-8000-000000000011', '22222222-2222-2222-2222-222222222222', '44444444-4444-4444-4444-444444444444', 5, 'B 給 D 的評價');

-- 舉報：REP-D1（D 舉報 B，含電話）、REP-D2（B 舉報 D）
insert into public.reports (id, reporter_id, target_user_id, type, detail) values
  ('eeeeeeee-0001-4000-8000-000000000001', '44444444-4444-4444-4444-444444444444', '22222222-2222-2222-2222-222222222222', 'test', 'D 舉報 B，電話 0911222333'),
  ('eeeeeeee-0002-4000-8000-000000000002', '22222222-2222-2222-2222-222222222222', '44444444-4444-4444-4444-444444444444', 'test', 'B 舉報 D');

-- 領取碼：CC-D1 已核銷（應匿名化保留）、CC-D2 待領取（應硬刪）
insert into public.claim_codes (id, post_id, claimer_id, code_hash, status, used_by, used_at) values
  ('ffffffff-0001-4000-8000-000000000001', 'aaaaaaaa-0007-4000-8000-000000000007', '44444444-4444-4444-4444-444444444444', 'hash-d-used', 'used', '44444444-4444-4444-4444-444444444444', now()),
  ('ffffffff-0002-4000-8000-000000000002', 'aaaaaaaa-0007-4000-8000-000000000007', '44444444-4444-4444-4444-444444444444', 'hash-d-pending', 'pending', null, null);

-- 稽核紀錄：行為人 D
insert into public.audit_log (actor_id, action, target_type, target_id)
values ('44444444-4444-4444-4444-444444444444', 'test-action-d', 'posts', 'aaaaaaaa-0008-4000-8000-000000000008');

-- 刪除函數回傳值暫存表
drop table if exists public.test_s0_result;
create table public.test_s0_result (result jsonb);

select 's0-fixtures' as stage,
  (select count(*) from public.profiles where user_id = '44444444-4444-4444-4444-444444444444') as profiles_d,
  (select count(*) from public.posts where author_id = '44444444-4444-4444-4444-444444444444') as posts_d,
  (select count(*) from public.conversations where initiator_id = '44444444-4444-4444-4444-444444444444' or owner_id = '44444444-4444-4444-4444-444444444444') as convs_d;

-- ---------- S0-04：非 service_role 呼叫被拒（權限層：tester 無 EXECUTE，應 42501） ----------
\c chasing_test tester
do $$
begin
  perform set_config('app.current_user', '22222222-2222-2222-2222-222222222222', false);
  perform set_config('app.role', 'authenticated', false);
  begin
    -- 0009：anonymize_user 須傳 HMAC 金鑰；此處傳測試用金鑰
    -- 'test-only-key'（僅供測試，絕非真實金鑰）。
    perform public.anonymize_user('44444444-4444-4444-4444-444444444444', 'test-only-key');
    insert into public.test_results values ('S0-04','FAIL','tester 竟能執行刪除函數');
  exception when others then
    insert into public.test_results values ('S0-04','PASS','tester 呼叫被拒：'||left(sqlerrm, 80));
  end;
exception when others then
  insert into public.test_results values ('S0-04','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- S0-05：非 service_role 呼叫被拒（函數內 JWT 角色守衛：臨時授權後仍被拒） ----------
\c chasing_test service_role
grant execute on function public.anonymize_user(uuid, text, int) to tester;
\c chasing_test tester
do $$
begin
  perform set_config('app.current_user', '22222222-2222-2222-2222-222222222222', false);
  perform set_config('app.role', 'authenticated', false);
  begin
    -- 0009：傳測試金鑰；守衛應在金鑰檢查前以 JWT 角色擋下 tester。
    perform public.anonymize_user('44444444-4444-4444-4444-444444444444', 'test-only-key');
    insert into public.test_results values ('S0-05','FAIL','臨時授權後 tester 竟能執行刪除函數');
  exception when others then
    if sqlerrm like '%只有 service_role%' then
      insert into public.test_results values ('S0-05','PASS','JWT 角色守衛擋下 tester：'||left(sqlerrm, 60));
    else
      insert into public.test_results values ('S0-05','FAIL','被拒但不是守衛訊息：'||left(sqlerrm, 80));
    end if;
  end;
exception when others then
  insert into public.test_results values ('S0-05','FAIL','意外錯誤：'||sqlerrm);
end $$;
\c chasing_test service_role
revoke execute on function public.anonymize_user(uuid, text, int) from tester;

-- ---------- 執行刪除（service_role，JWT role 須設為 service_role） ----------
do $$
declare v jsonb;
begin
  perform set_config('app.role', 'service_role', false);
  -- 0009：刪除須傳 HMAC 金鑰；'test-only-key' 僅供測試，絕非真實金鑰。
  select public.anonymize_user('44444444-4444-4444-4444-444444444444', 'test-only-key') into v;
  insert into public.test_s0_result values (v);
  insert into public.test_results values ('S0-00','PASS','刪除函數執行成功，狀態：'||(v->>'status'));
exception when others then
  insert into public.test_results values ('S0-00','FAIL','刪除函數執行失敗：'||sqlerrm);
end $$;

-- ---------- S0-01：私人資料刪除後無殘留 ----------
do $$
declare fails text := '';
  n int;
begin
  select count(*) into n from public.profiles where user_id = '44444444-4444-4444-4444-444444444444';
  if n <> 0 then fails := fails || 'profiles 殘留 ' || n || ' 筆；'; end if;
  select count(*) into n from public.user_preferences where user_id = '44444444-4444-4444-4444-444444444444';
  if n <> 0 then fails := fails || 'preferences 殘留 ' || n || ' 筆；'; end if;
  select count(*) into n from public.user_follows where user_id = '44444444-4444-4444-4444-444444444444';
  if n <> 0 then fails := fails || 'follows 殘留 ' || n || ' 筆；'; end if;
  select count(*) into n from public.user_favorites where user_id = '44444444-4444-4444-4444-444444444444';
  if n <> 0 then fails := fails || 'favorites 殘留 ' || n || ' 筆；'; end if;
  select count(*) into n from public.user_events where user_id = '44444444-4444-4444-4444-444444444444';
  if n <> 0 then fails := fails || 'user_events 殘留 ' || n || ' 筆；'; end if;
  select count(*) into n from public.user_fanclubs where user_id = '44444444-4444-4444-4444-444444444444';
  if n <> 0 then fails := fails || 'fanclubs 殘留 ' || n || ' 筆；'; end if;
  select count(*) into n from public.notifications where user_id = '44444444-4444-4444-4444-444444444444';
  if n <> 0 then fails := fails || 'notifications 殘留 ' || n || ' 筆；'; end if;
  select count(*) into n from public.posts where id = 'aaaaaaaa-0009-4000-8000-000000000009';
  if n <> 0 then fails := fails || '草稿 P9 未刪除；'; end if;
  select count(*) into n from public.claim_codes where id = 'ffffffff-0002-4000-8000-000000000002';
  if n <> 0 then fails := fails || '待領取碼 CC-D2 未刪除；'; end if;
  if fails = '' then insert into public.test_results values ('S0-01','PASS','私人資料全數刪除：profiles／偏好／關注／收藏／個人行程／頻道／通知／草稿 P9／待領取碼皆無殘留');
  else insert into public.test_results values ('S0-01','FAIL',fails); end if;
exception when others then
  insert into public.test_results values ('S0-01','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- S0-02：匿名化保留紀錄仍在、PII 已清除、對方資料未動 ----------
do $$
declare fails text := '';
  r record;
begin
  -- P8：保留、作者 NULL、已標記、聯絡方式已遮罩
  select * into r from public.posts where id = 'aaaaaaaa-0008-4000-8000-000000000008';
  if r is null then fails := fails || 'P8 消失（應匿名化保留）；';
  else
    if r.author_id is not null then fails := fails || 'P8 作者未置 NULL；'; end if;
    if r.anonymized_at is null then fails := fails || 'P8 未標 anonymized_at；'; end if;
    if r.body like '%0912345678%' or r.body like '%d@example.com%' then fails := fails || 'P8 內文聯絡方式未遮罩；'; end if;
    if r.body not like '%[已移除的聯絡方式]%' then fails := fails || 'P8 內文無遮罩標記；'; end if;
  end if;
  -- P10：有參照草稿改匿名化保留（fallback），狀態仍為 pending
  select * into r from public.posts where id = 'aaaaaaaa-0010-4000-8000-000000000010';
  if r is null then fails := fails || 'P10 消失（有參照草稿應改匿名化保留）；';
  elsif r.author_id is not null or r.anonymized_at is null or r.status <> 'pending' then
    fails := fails || 'P10 匿名化狀態不正確；';
  end if;
  -- C6：已關閉對話保留，帖主置 NULL，發起人 B 不動
  select * into r from public.conversations where id = 'bbbbbbbb-0011-4000-8000-000000000011';
  if r is null then fails := fails || 'C6 消失；';
  elsif r.owner_id is not null or r.initiator_id <> '22222222-2222-2222-2222-222222222222'::uuid or r.status <> 'closed' or r.anonymized_at is null then
    fails := fails || 'C6 匿名化狀態不正確；';
  end if;
  -- C7：待處理對話被關閉，發起人 D 置 NULL，帖主 B 不動
  select * into r from public.conversations where id = 'bbbbbbbb-0012-4000-8000-000000000012';
  if r is null then fails := fails || 'C7 消失；';
  elsif r.initiator_id is not null or r.owner_id <> '22222222-2222-2222-2222-222222222222'::uuid or r.status <> 'closed' or r.anonymized_at is null then
    fails := fails || 'C7 關閉／匿名化狀態不正確；';
  end if;
  -- C8：待處理對話被關閉，帖主 D 置 NULL，發起人 B 不動
  select * into r from public.conversations where id = 'bbbbbbbb-0013-4000-8000-000000000013';
  if r is null then fails := fails || 'C8 消失；';
  elsif r.owner_id is not null or r.initiator_id <> '22222222-2222-2222-2222-222222222222'::uuid or r.status <> 'closed' or r.anonymized_at is null then
    fails := fails || 'C8 關閉／匿名化狀態不正確；';
  end if;
  -- M-D1：D 的訊息置 NULL＋遮罩；M-B1：B 的訊息完全不動
  select * into r from public.messages where id = 'cccccccc-0001-4000-8000-000000000001';
  if r is null then fails := fails || 'M-D1 消失；';
  elsif r.sender_id is not null or r.anonymized_at is null or r.body like '%0987654321%' or r.body not like '%[已移除的聯絡方式]%' then
    fails := fails || 'M-D1 匿名化／遮罩不正確；';
  end if;
  select * into r from public.messages where id = 'cccccccc-0002-4000-8000-000000000002';
  if r is null then fails := fails || 'M-B1 消失；';
  elsif r.sender_id <> '22222222-2222-2222-2222-222222222222'::uuid or r.body <> 'B 在 C6 的訊息' or r.anonymized_at is not null then
    fails := fails || 'M-B1 被誤改（對方訊息應不動）；';
  end if;
  select * into r from public.messages where id = 'cccccccc-0003-4000-8000-000000000003';
  if r is null then fails := fails || 'M-D2 消失；';
  elsif r.sender_id is not null or r.anonymized_at is null then
    fails := fails || 'M-D2 匿名化不正確；';
  end if;
  -- R-D1：D 評 B——評價者置 NULL＋內文遮罩，被評價者 B 不動
  select * into r from public.reviews where id = 'dddddddd-0001-4000-8000-000000000001';
  if r is null then fails := fails || 'R-D1 消失；';
  elsif r.reviewer_id is not null or r.reviewee_id <> '22222222-2222-2222-2222-222222222222'::uuid or r.anonymized_at is null or r.body like '%d@example.com%' then
    fails := fails || 'R-D1 匿名化／遮罩不正確；';
  end if;
  -- R-D2：B 評 D——被評價者置 NULL，評價者 B 與內文不動
  select * into r from public.reviews where id = 'dddddddd-0002-4000-8000-000000000002';
  if r is null then fails := fails || 'R-D2 消失；';
  elsif r.reviewee_id is not null or r.reviewer_id <> '22222222-2222-2222-2222-222222222222'::uuid or r.body <> 'B 給 D 的評價' then
    fails := fails || 'R-D2 匿名化不正確（對方文字應不改寫）；';
  end if;
  -- REP-D1：D 舉報 B——舉報人置 NULL＋內文遮罩；REP-D2：B 舉報 D——目標置 NULL
  select * into r from public.reports where id = 'eeeeeeee-0001-4000-8000-000000000001';
  if r is null then fails := fails || 'REP-D1 消失；';
  elsif r.reporter_id is not null or r.target_user_id <> '22222222-2222-2222-2222-222222222222'::uuid or r.anonymized_at is null or r.detail like '%0911222333%' then
    fails := fails || 'REP-D1 匿名化／遮罩不正確；';
  end if;
  select * into r from public.reports where id = 'eeeeeeee-0002-4000-8000-000000000002';
  if r is null then fails := fails || 'REP-D2 消失；';
  elsif r.target_user_id is not null or r.reporter_id <> '22222222-2222-2222-2222-222222222222'::uuid then
    fails := fails || 'REP-D2 匿名化不正確；';
  end if;
  -- CC-D1：已核銷領取碼保留，claimer／used_by 置 NULL
  select * into r from public.claim_codes where id = 'ffffffff-0001-4000-8000-000000000001';
  if r is null then fails := fails || 'CC-D1 消失（已核銷應匿名化保留）；';
  elsif r.claimer_id is not null or r.used_by is not null or r.anonymized_at is null or r.status <> 'used' then
    fails := fails || 'CC-D1 匿名化不正確；';
  end if;
  -- 稽核紀錄：行為人 D 置 NULL；B 的帖子 P7 作者不動
  select count(*) into r from public.audit_log where action = 'test-action-d' and actor_id is null and anonymized_at is not null;
  if r.count <> 1 then fails := fails || '稽核 test-action-d 未匿名化；'; end if;
  select * into r from public.posts where id = 'aaaaaaaa-0007-4000-8000-000000000007';
  if r.author_id <> '22222222-2222-2222-2222-222222222222'::uuid then fails := fails || 'B 的帖子 P7 被誤改；'; end if;
  if fails = '' then insert into public.test_results values ('S0-02','PASS','匿名化保留正確：P8／P10／C6／C7／C8／訊息／評價／舉報／已核銷領取碼／稽核皆保留且 PII 已清除，對方資料未動');
  else insert into public.test_results values ('S0-02','FAIL',fails); end if;
exception when others then
  insert into public.test_results values ('S0-02','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- S0-03：已刪除帳號對外顯示為「已刪除的使用者」（DB 層顯示規則） ----------
do $$
declare v_d text; v_b text;
begin
  select coalesce(pr.nickname, '已刪除的使用者') into v_d
  from public.posts po left join public.profiles pr on pr.user_id = po.author_id
  where po.id = 'aaaaaaaa-0008-4000-8000-000000000008';
  select coalesce(pr.nickname, '已刪除的使用者') into v_b
  from public.posts po left join public.profiles pr on pr.user_id = po.author_id
  where po.id = 'aaaaaaaa-0007-4000-8000-000000000007';
  if v_d = '已刪除的使用者' and v_b = 'No.1' then
    insert into public.test_results values ('S0-03','PASS','P8 作者顯示「已刪除的使用者」，B 的 P7 仍顯示暱稱 No.1');
  else
    insert into public.test_results values ('S0-03','FAIL','顯示不正確：P8 作者＝'||coalesce(v_d,'NULL')||'，P7 作者＝'||coalesce(v_b,'NULL'));
  end if;
exception when others then
  insert into public.test_results values ('S0-03','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- S0-06：孤立紀錄檢查（刪後無指向 D 的 RESTRICT 外鍵殘留） ----------
do $$
declare fails text := '';
  n int;
begin
  -- audit_log.target_id 保留 D 的 UUID 是 0008 的舊設計，已由 0009（S0-L3）
  -- 取代：刪除後 actor_id 與 target_id（user 目標）皆須移除原始連結、
  -- 改寫假名；此處改為檢查兩側皆無原始 UUID 殘留。
  select count(*) into n from public.profiles where user_id = '44444444-4444-4444-4444-444444444444';
  if n <> 0 then fails := fails || 'profiles ' || n || '；'; end if;
  select count(*) into n from public.user_preferences where user_id = '44444444-4444-4444-4444-444444444444';
  if n <> 0 then fails := fails || 'preferences ' || n || '；'; end if;
  select count(*) into n from public.user_follows where user_id = '44444444-4444-4444-4444-444444444444';
  if n <> 0 then fails := fails || 'follows ' || n || '；'; end if;
  select count(*) into n from public.user_favorites where user_id = '44444444-4444-4444-4444-444444444444';
  if n <> 0 then fails := fails || 'favorites ' || n || '；'; end if;
  select count(*) into n from public.user_events where user_id = '44444444-4444-4444-4444-444444444444';
  if n <> 0 then fails := fails || 'user_events ' || n || '；'; end if;
  select count(*) into n from public.user_fanclubs where user_id = '44444444-4444-4444-4444-444444444444';
  if n <> 0 then fails := fails || 'fanclubs ' || n || '；'; end if;
  select count(*) into n from public.notifications where user_id = '44444444-4444-4444-4444-444444444444';
  if n <> 0 then fails := fails || 'notifications ' || n || '；'; end if;
  select count(*) into n from public.posts where author_id = '44444444-4444-4444-4444-444444444444';
  if n <> 0 then fails := fails || 'posts.author ' || n || '；'; end if;
  select count(*) into n from public.conversations where initiator_id = '44444444-4444-4444-4444-444444444444' or owner_id = '44444444-4444-4444-4444-444444444444';
  if n <> 0 then fails := fails || 'conversations ' || n || '；'; end if;
  select count(*) into n from public.messages where sender_id = '44444444-4444-4444-4444-444444444444';
  if n <> 0 then fails := fails || 'messages.sender ' || n || '；'; end if;
  select count(*) into n from public.reviews where reviewer_id = '44444444-4444-4444-4444-444444444444' or reviewee_id = '44444444-4444-4444-4444-444444444444';
  if n <> 0 then fails := fails || 'reviews ' || n || '；'; end if;
  select count(*) into n from public.reports where reporter_id = '44444444-4444-4444-4444-444444444444' or target_user_id = '44444444-4444-4444-4444-444444444444' or handled_by = '44444444-4444-4444-4444-444444444444';
  if n <> 0 then fails := fails || 'reports ' || n || '；'; end if;
  select count(*) into n from public.claim_codes where claimer_id = '44444444-4444-4444-4444-444444444444' or used_by = '44444444-4444-4444-4444-444444444444';
  if n <> 0 then fails := fails || 'claim_codes ' || n || '；'; end if;
  select count(*) into n from public.audit_log where actor_id = '44444444-4444-4444-4444-444444444444';
  if n <> 0 then fails := fails || 'audit_log.actor ' || n || '；'; end if;
  -- 0009：指向使用者的目標 UUID 連結亦須移除（target_id 置 NULL、改寫假名）。
  select count(*) into n from public.audit_log where target_id = '44444444-4444-4444-4444-444444444444';
  if n <> 0 then fails := fails || 'audit_log.target ' || n || '；'; end if;
  select count(*) into n from storage.objects where owner = '44444444-4444-4444-4444-444444444444';
  if n <> 0 then fails := fails || 'storage.objects ' || n || '；'; end if;
  if fails = '' then insert into public.test_results values ('S0-06','PASS','無孤立紀錄：全部 16 張表皆無指向 D 的外鍵殘留（audit_log 的 actor／target 原始 UUID 連結已移除、改寫假名）');
  else insert into public.test_results values ('S0-06','FAIL','殘留：'||fails); end if;
exception when others then
  insert into public.test_results values ('S0-06','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- S0-07：auth.users 未被函數刪除＋回傳狀態正確＋頭像 Storage 列已刪、路徑已回傳 ----------
do $$
declare fails text := '';
  v jsonb; n int;
begin
  select count(*) into n from auth.users where id = '44444444-4444-4444-4444-444444444444';
  if n <> 1 then fails := fails || 'auth.users 不應被函數刪除，現為 ' || n || ' 筆；'; end if;
  select result into v from public.test_s0_result limit 1;
  if v is null then fails := fails || '無函數回傳值；';
  else
    if (v->>'status') <> 'ready_for_auth_deletion' then fails := fails || '狀態非 ready_for_auth_deletion；'; end if;
    if (v->>'auth_deletion_pending') <> 'true' then fails := fails || 'auth_deletion_pending 非 true；'; end if;
    if (v->'deleted'->>'posts') <> '1' then fails := fails || '回傳 deleted.posts 應為 1（P9），現為 ' || (v->'deleted'->>'posts') || '；'; end if;
    if (v->'anonymized'->>'posts') <> '2' then fails := fails || '回傳 anonymized.posts 應為 2（P8＋P10），現為 ' || (v->'anonymized'->>'posts') || '；'; end if;
    if (v->'anonymized'->>'posts_anonymized_fallback') <> '1' then fails := fails || '回傳 fallback 應為 1（P10），現為 ' || (v->'anonymized'->>'posts_anonymized_fallback') || '；'; end if;
    if (v->'anonymized'->>'conversations') <> '3' then fails := fails || '回傳 anonymized.conversations 應為 3，現為 ' || (v->'anonymized'->>'conversations') || '；'; end if;
    if (v->'anonymized'->>'messages') <> '2' then fails := fails || '回傳 anonymized.messages 應為 2，現為 ' || (v->'anonymized'->>'messages') || '；'; end if;
    if not (v->'storage_paths_to_delete') @> '["44444444-4444-4444-4444-444444444444/avatar.jpg"]'::jsonb then
      fails := fails || '回傳未列出頭像路徑；';
    end if;
  end if;
  select count(*) into n from storage.objects where bucket_id = 'avatars' and name like '44444444-4444-4444-4444-444444444444/%';
  if n <> 0 then fails := fails || '頭像 Storage 列殘留 ' || n || ' 筆；'; end if;
  -- 0009：account_deleted 稽核不再寫原始 UUID——target_id 須為 NULL，
  -- target_pseudonym 須等於 D 的 HMAC 假名（以測試金鑰算出）。
  select count(*) into n from public.audit_log where action = 'account_deleted' and target_type = 'user' and target_id is null and target_pseudonym = public.audit_pseudonym('44444444-4444-4444-4444-444444444444', 'test-only-key', 1);
  if n <> 1 then fails := fails || 'account_deleted 稽核應為 1 筆（假名化），現為 ' || n || ' 筆；'; end if;
  if fails = '' then insert into public.test_results values ('S0-07','PASS','auth.users 仍在（待 Edge Function 以 Admin API 刪除）；回傳狀態與計數正確；頭像列已刪、路徑已回傳；account_deleted 稽核已寫入（假名化、無原始 UUID）');
  else insert into public.test_results values ('S0-07','FAIL',fails); end if;
exception when others then
  insert into public.test_results values ('S0-07','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- S0-08：重複呼叫被拒（已刪除帳號再次呼叫拋錯，不可重複執行） ----------
do $$
begin
  perform set_config('app.role', 'service_role', false);
  begin
    -- 0009：重複執行仍被拒；傳測試金鑰（僅供測試）。
    perform public.anonymize_user('44444444-4444-4444-4444-444444444444', 'test-only-key');
    insert into public.test_results values ('S0-08','FAIL','重複執行竟成功');
  exception when others then
    if sqlerrm like '%找不到使用者檔案%' then
      insert into public.test_results values ('S0-08','PASS','重複執行被拒：'||left(sqlerrm, 60));
    else
      insert into public.test_results values ('S0-08','FAIL','被拒但不是預期訊息：'||left(sqlerrm, 80));
    end if;
  end;
exception when others then
  insert into public.test_results values ('S0-08','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- S0 測試結果 ----------
select test_id, status, detail from public.test_results where test_id like 'S0-%' order by test_id;

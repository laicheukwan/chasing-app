-- CHASING V0.2 RLS 測試：02b 夾具資料
-- 身份：A=11111111… B=22222222… C=33333333…（管理員測試用）
-- 執行方式：psql 以 tester 身份跑本檔，中途 \connect 切換 service_role 做管理員操作。
-- 帖子 P1..P7、對話 C1..C5 用固定 UUID，測試腳本直接引用。

\c chasing_test tester
select set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
select set_config('app.is_admin', 'false', false);

-- A 發 6 篇帖子（P1..P6；狀態預設 pending，守衛會強制 pending）
insert into public.posts (id, author_id, kind, star_id, title, body, status) values
  ('aaaaaaaa-0001-4000-8000-000000000001', '11111111-1111-1111-1111-111111111111', 'free',  'IVE', 'P1 無料帖', '內文', 'pending'),
  ('aaaaaaaa-0002-4000-8000-000000000002', '11111111-1111-1111-1111-111111111111', 'goods', 'IVE', 'P2 周邊帖', '內文', 'pending'),
  ('aaaaaaaa-0003-4000-8000-000000000003', '11111111-1111-1111-1111-111111111111', 'info',  'IVE', 'P3 情報帖', '內文', 'pending'),
  ('aaaaaaaa-0004-4000-8000-000000000004', '11111111-1111-1111-1111-111111111111', 'free',  'IVE', 'P4 無料帖', '內文', 'pending'),
  ('aaaaaaaa-0005-4000-8000-000000000005', '11111111-1111-1111-1111-111111111111', 'free',  'IVE', 'P5 無料帖', '內文', 'pending'),
  ('aaaaaaaa-0006-4000-8000-000000000006', '11111111-1111-1111-1111-111111111111', 'free',  'IVE', 'P6 待審帖', '內文', 'pending');

-- B 發 1 篇帖子（P7）
select set_config('app.current_user', '22222222-2222-2222-2222-222222222222', false);
insert into public.posts (id, author_id, kind, star_id, title, body, status) values
  ('aaaaaaaa-0007-4000-8000-000000000007', '22222222-2222-2222-2222-222222222222', 'goods', 'IVE', 'P7 B 的周邊帖', '內文', 'pending');

-- 管理員（service_role）先發布 P1..P5；P6、P7 保持 pending
-- （F-02：聯絡申請只能針對已發布帖子提出，對話須在發布後建立）
-- F-14-PAIR 情境鍵見 02c-pair-context.sql（僅 B07 庫；對照庫無 event_id 欄位）。
\c chasing_test service_role
update public.posts set status = 'published' where id in
  ('aaaaaaaa-0001-4000-8000-000000000001','aaaaaaaa-0002-4000-8000-000000000002',
   'aaaaaaaa-0003-4000-8000-000000000003','aaaaaaaa-0004-4000-8000-000000000004',
   'aaaaaaaa-0005-4000-8000-000000000005');

-- 管理員寫入領取碼（P1、領取者 A）、通知（給 A）、稽核紀錄
insert into public.claim_codes (post_id, claimer_id, code_hash, status)
values ('aaaaaaaa-0001-4000-8000-000000000001', '11111111-1111-1111-1111-111111111111', 'hash-001', 'pending');
insert into public.notifications (user_id, type, ref_id)
values ('11111111-1111-1111-1111-111111111111', 'test', 'aaaaaaaa-0001-4000-8000-000000000001');
insert into public.audit_log (actor_id, action, target_type, target_id)
values ('11111111-1111-1111-1111-111111111111', 'test-action', 'posts', 'aaaaaaaa-0001-4000-8000-000000000001');

-- B 對 A 的帖子發起對話 C1..C5（initiator=B，owner=A＝帖子作者，狀態 pending）
-- （F-02：owner 須等於帖子作者；舊夾具 initiator=A／owner=B／帖子作者=A 已不合法）
-- SEC-09（0014）：五則皆為未連結帖（standalone 鍵），同對同日上限 K=2，故分三批
-- 寫入，每批後由 service_role 將 created_at 移為昨日（protect_created_at 豁免
-- service_role；F-25 強制 tester 建對話 created_at=now()，無法在 INSERT 時自帶
-- 過去日期），使當日 standalone 計數歸零。全部五則最終皆為昨日，不佔用今日額度。
\c chasing_test tester
select set_config('app.current_user', '22222222-2222-2222-2222-222222222222', false);
insert into public.conversations (id, post_id, initiator_id, owner_id, status) values
  ('bbbbbbbb-0001-4000-8000-000000000001', 'aaaaaaaa-0001-4000-8000-000000000001', '22222222-2222-2222-2222-222222222222', '11111111-1111-1111-1111-111111111111', 'pending'),
  ('bbbbbbbb-0002-4000-8000-000000000002', 'aaaaaaaa-0002-4000-8000-000000000002', '22222222-2222-2222-2222-222222222222', '11111111-1111-1111-1111-111111111111', 'pending');
\c chasing_test service_role
update public.conversations set created_at = now() - interval '1 day' where id in
  ('bbbbbbbb-0001-4000-8000-000000000001','bbbbbbbb-0002-4000-8000-000000000002');
\c chasing_test tester
select set_config('app.current_user', '22222222-2222-2222-2222-222222222222', false);
insert into public.conversations (id, post_id, initiator_id, owner_id, status) values
  ('bbbbbbbb-0003-4000-8000-000000000003', 'aaaaaaaa-0003-4000-8000-000000000003', '22222222-2222-2222-2222-222222222222', '11111111-1111-1111-1111-111111111111', 'pending'),
  ('bbbbbbbb-0004-4000-8000-000000000004', 'aaaaaaaa-0004-4000-8000-000000000004', '22222222-2222-2222-2222-222222222222', '11111111-1111-1111-1111-111111111111', 'pending');
\c chasing_test service_role
update public.conversations set created_at = now() - interval '1 day' where id in
  ('bbbbbbbb-0003-4000-8000-000000000003','bbbbbbbb-0004-4000-8000-000000000004');
\c chasing_test tester
select set_config('app.current_user', '22222222-2222-2222-2222-222222222222', false);
insert into public.conversations (id, post_id, initiator_id, owner_id, status) values
  ('bbbbbbbb-0005-4000-8000-000000000005', 'aaaaaaaa-0005-4000-8000-000000000005', '22222222-2222-2222-2222-222222222222', '11111111-1111-1111-1111-111111111111', 'pending');
\c chasing_test service_role
update public.conversations set created_at = now() - interval '1 day' where id =
  'bbbbbbbb-0005-4000-8000-000000000005';
\c chasing_test tester

-- A（帖主）接受 C1..C4、拒絕 C5；再把 C4、C5 關閉
select set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
update public.conversations set status = 'accepted' where id in
  ('bbbbbbbb-0001-4000-8000-000000000001','bbbbbbbb-0002-4000-8000-000000000002',
   'bbbbbbbb-0003-4000-8000-000000000003','bbbbbbbb-0004-4000-8000-000000000004');
update public.conversations set status = 'declined' where id = 'bbbbbbbb-0005-4000-8000-000000000005';
update public.conversations set status = 'closed' where id in
  ('bbbbbbbb-0004-4000-8000-000000000004','bbbbbbbb-0005-4000-8000-000000000005');

-- A、B 在 C1 各發 1 條（供 M2 測試用；C1 已接受，F-03 要求 accepted 才可發送）
select set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
insert into public.messages (conversation_id, sender_id, body, client_msg_id) values
  ('bbbbbbbb-0001-4000-8000-000000000001', '11111111-1111-1111-1111-111111111111', 'A 在 C1 的訊息', 'm-c1-a1');
select set_config('app.current_user', '22222222-2222-2222-2222-222222222222', false);
insert into public.messages (conversation_id, sender_id, body, client_msg_id) values
  ('bbbbbbbb-0001-4000-8000-000000000001', '22222222-2222-2222-2222-222222222222', 'B 在 C1 的訊息', 'm-c1-b1');

-- A 在 C2 發滿 10 條（供上限測試：第 11 條應被拒）
select set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
do $$
declare i int;
begin
  for i in 1..10 loop
    insert into public.messages (conversation_id, sender_id, body, client_msg_id)
    values ('bbbbbbbb-0002-4000-8000-000000000002', '11111111-1111-1111-1111-111111111111', 'C2 第 ' || i || ' 條', 'm-c2-' || i);
  end loop;
end $$;

-- A 在 C3 發 9 條（供併發測試：兩個會話同時搶第 10 條）
do $$
declare i int;
begin
  for i in 1..9 loop
    insert into public.messages (conversation_id, sender_id, body, client_msg_id)
    values ('bbbbbbbb-0003-4000-8000-000000000003', '11111111-1111-1111-1111-111111111111', 'C3 第 ' || i || ' 條', 'm-c3-' || i);
  end loop;
end $$;

-- A 的個人集合資料（供跨帳號隔離測試）
insert into public.user_follows (user_id, star_id) values ('11111111-1111-1111-1111-111111111111', 'IVE');
insert into public.user_favorites (user_id, event_id) values ('11111111-1111-1111-1111-111111111111', 'ive-pubg-1202');
insert into public.user_events (user_id, title) values ('11111111-1111-1111-1111-111111111111', 'A 的個人行程');
insert into public.user_fanclubs (user_id, fanclub_id) values ('11111111-1111-1111-1111-111111111111', 'DIVE');

-- A 提交一筆舉報（目標 B）
insert into public.reports (reporter_id, target_user_id, type, detail)
values ('11111111-1111-1111-1111-111111111111', '22222222-2222-2222-2222-222222222222', 'test', '測試舉報');

-- 夾具摘要
select 'fixtures' as stage,
  (select count(*) from public.posts) as posts,
  (select count(*) from public.conversations) as convs,
  (select count(*) from public.messages) as msgs,
  (select count(*) from public.reports) as reports;

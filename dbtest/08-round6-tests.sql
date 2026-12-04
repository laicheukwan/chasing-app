-- CHASING V0.2 第 6 輪修復回歸測試：08 斷言腳本（V02-SEC-06，F-01～F-08）
-- 執行方式：跑完 rebuild-pg17.sh（0001–0008＋02a／02b＋03／03c／05／06／07）後，
-- 以 tester 身份執行本檔一次；檔案內以 \connect 切換 service_role／
-- authenticated／anon 做對照。未重建就重跑會因固定 UUID 重複而失敗（與 03／07 相同）。
-- 身份：A=11111111… B=22222222… C=33333333…（管理員測試用 app.is_admin='true'）。
-- 每項測試一個 DO 區塊，結果寫入 public.test_results（PASS／FAIL＋說明）。
-- 測試編號：R-71～R-85（RLS／守衛）、G-10～G-14（授權）。
-- 注意：RLS 政策違規的錯誤訊息本身含表名（Postgres 原生訊息），故政策層
-- 拒絕的案例（R-75）只斷言「被拒絕」，不檢查訊息結構；守衛拋錯的案例才檢查
-- 訊息不含表名／欄位名（D014）。

-- ---------- R-72／R-73 前置：service_role 建立三篇特殊狀態帖子 ----------
\c chasing_test service_role
-- R72 用：rejected 帖（作者 A）、已軟刪的已發布帖（作者 A）
-- R73 用：作者已刪帳號的已發布帖（author_id 為 NULL；0008 已放寬可空）
insert into public.posts (id, author_id, kind, title, status) values
  ('aaaaaaaa-0031-4000-8000-000000000031', '11111111-1111-1111-1111-111111111111', 'free', 'R72 被拒測試帖', 'rejected'),
  ('aaaaaaaa-0032-4000-8000-000000000032', '11111111-1111-1111-1111-111111111111', 'free', 'R72 已刪測試帖', 'published'),
  ('aaaaaaaa-0033-4000-8000-000000000033', null, 'free', 'R73 無主測試帖', 'published'),
  -- R83 用：已發布、作者 A，供評價流程（申請→接受→關閉→評價）使用
  ('aaaaaaaa-0034-4000-8000-000000000034', '11111111-1111-1111-1111-111111111111', 'free', 'R83 評價用帖', 'published');
update public.posts set deleted_at = now() where id = 'aaaaaaaa-0032-4000-8000-000000000032';

\c chasing_test tester

-- ---------- R-71（F-02）：owner 非帖子作者，申請被拒 ----------
do $$
declare n int; m text; bad boolean := false;
begin
  perform set_config('app.current_user', '22222222-2222-2222-2222-222222222222', false);
  begin
    -- P1 作者是 A，owner 卻寫 C：守衛應明確拒絕
    insert into public.conversations (id, post_id, initiator_id, owner_id, status)
    values ('bbbbbbbb-0035-4000-8000-000000000035', 'aaaaaaaa-0001-4000-8000-000000000001',
            '22222222-2222-2222-2222-222222222222', '33333333-3333-3333-3333-333333333333', 'pending');
    insert into public.test_results values ('R-71','FAIL','owner 非作者的申請竟成功');
    return;
  exception when others then
    m := sqlerrm;
    if sqlerrm ~* 'conversations|posts|owner_id|author_id|trigger|constraint|relation|column|SQL' then bad := true; end if;
  end;
  select count(*) into n from public.conversations where id = 'bbbbbbbb-0035-4000-8000-000000000035';
  if n = 0 and not bad then
    insert into public.test_results values ('R-71','PASS','owner 非作者的申請被明確拒絕，未寫入，錯誤訊息無結構資訊：'||left(m, 60));
  elsif bad then
    insert into public.test_results values ('R-71','FAIL','錯誤訊息含結構資訊：'||left(m, 80));
  else
    insert into public.test_results values ('R-71','FAIL','非法申請寫入了 '||n||' 列');
  end if;
exception when others then
  insert into public.test_results values ('R-71','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- R-72（F-02）：對 pending／rejected／已軟刪帖子申請被拒 ----------
do $$
declare n int; m text := ''; bad boolean := false;
begin
  -- pending 帖 P7（作者 B）：A 申請，owner 寫 B
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  begin
    insert into public.conversations (id, post_id, initiator_id, owner_id, status)
    values ('bbbbbbbb-0036-4000-8000-000000000036', 'aaaaaaaa-0007-4000-8000-000000000007',
            '11111111-1111-1111-1111-111111111111', '22222222-2222-2222-2222-222222222222', 'pending');
    insert into public.test_results values ('R-72','FAIL','對 pending 帖子的申請竟成功');
    return;
  exception when others then
    m := sqlerrm;
    if sqlerrm ~* 'conversations|posts|trigger|constraint|relation|column|SQL' then bad := true; end if;
  end;
  -- rejected 帖（作者 A）：B 申請，owner 寫 A
  perform set_config('app.current_user', '22222222-2222-2222-2222-222222222222', false);
  begin
    insert into public.conversations (id, post_id, initiator_id, owner_id, status)
    values ('bbbbbbbb-0037-4000-8000-000000000037', 'aaaaaaaa-0031-4000-8000-000000000031',
            '22222222-2222-2222-2222-222222222222', '11111111-1111-1111-1111-111111111111', 'pending');
    insert into public.test_results values ('R-72','FAIL','對 rejected 帖子的申請竟成功');
    return;
  exception when others then
    m := m || ' / ' || sqlerrm;
    if sqlerrm ~* 'conversations|posts|trigger|constraint|relation|column|SQL' then bad := true; end if;
  end;
  -- 已軟刪帖（作者 A、已發布但 deleted_at 非空）：B 申請，owner 寫 A
  begin
    insert into public.conversations (id, post_id, initiator_id, owner_id, status)
    values ('bbbbbbbb-0038-4000-8000-000000000038', 'aaaaaaaa-0032-4000-8000-000000000032',
            '22222222-2222-2222-2222-222222222222', '11111111-1111-1111-1111-111111111111', 'pending');
    insert into public.test_results values ('R-72','FAIL','對已軟刪帖子的申請竟成功');
    return;
  exception when others then
    m := m || ' / ' || sqlerrm;
    if sqlerrm ~* 'conversations|posts|trigger|constraint|relation|column|SQL' then bad := true; end if;
  end;
  select count(*) into n from public.conversations where id in
    ('bbbbbbbb-0036-4000-8000-000000000036','bbbbbbbb-0037-4000-8000-000000000037','bbbbbbbb-0038-4000-8000-000000000038');
  if n = 0 and not bad then
    insert into public.test_results values ('R-72','PASS','對 pending／rejected／已軟刪帖子的申請皆被明確拒絕，未寫入，錯誤訊息無結構資訊：'||left(m, 60));
  elsif bad then
    insert into public.test_results values ('R-72','FAIL','錯誤訊息含結構資訊：'||left(m, 80));
  else
    insert into public.test_results values ('R-72','FAIL','非法申請寫入了 '||n||' 列');
  end if;
exception when others then
  insert into public.test_results values ('R-72','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- R-73（F-02）：帖子作者已刪帳號（author_id 為 NULL）時申請被拒 ----------
do $$
declare n int; m text; bad boolean := false;
begin
  perform set_config('app.current_user', '33333333-3333-3333-3333-333333333333', false);
  begin
    -- 無主帖（author_id NULL）：C 申請，owner 寫 A——作者不是 A，應被拒
    insert into public.conversations (id, post_id, initiator_id, owner_id, status)
    values ('bbbbbbbb-0039-4000-8000-000000000039', 'aaaaaaaa-0033-4000-8000-000000000033',
            '33333333-3333-3333-3333-333333333333', '11111111-1111-1111-1111-111111111111', 'pending');
    insert into public.test_results values ('R-73','FAIL','對無主帖子的申請竟成功');
    return;
  exception when others then
    m := sqlerrm;
    if sqlerrm ~* 'conversations|posts|owner_id|author_id|trigger|constraint|relation|column|SQL' then bad := true; end if;
  end;
  select count(*) into n from public.conversations where id = 'bbbbbbbb-0039-4000-8000-000000000039';
  if n = 0 and not bad then
    insert into public.test_results values ('R-73','PASS','對作者已刪帳號帖子的申請被明確拒絕，未寫入，錯誤訊息無結構資訊：'||left(m, 60));
  elsif bad then
    insert into public.test_results values ('R-73','FAIL','錯誤訊息含結構資訊：'||left(m, 80));
  else
    insert into public.test_results values ('R-73','FAIL','非法申請寫入了 '||n||' 列');
  end if;
exception when others then
  insert into public.test_results values ('R-73','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- R-74（F-02）：正常申請通過 ----------
do $$
declare v text; t timestamptz;
begin
  -- C 對 P2（已發布、作者 A）向 A 申請；C 在 P2 上尚無對話
  perform set_config('app.current_user', '33333333-3333-3333-3333-333333333333', false);
  insert into public.conversations (id, post_id, initiator_id, owner_id)
  values ('bbbbbbbb-0030-4000-8000-000000000030', 'aaaaaaaa-0002-4000-8000-000000000002',
          '33333333-3333-3333-3333-333333333333', '11111111-1111-1111-1111-111111111111');
  select status, contact_revealed_at into v, t from public.conversations where id = 'bbbbbbbb-0030-4000-8000-000000000030';
  if v = 'pending' and t is null then
    insert into public.test_results values ('R-74','PASS','正常申請成功，狀態 pending、揭露時間為空');
  else
    insert into public.test_results values ('R-74','FAIL','正常申請後狀態為 '||coalesce(v, 'NULL')||'、揭露時間 '||coalesce(t::text, 'NULL'));
  end if;
exception when others then
  insert into public.test_results values ('R-74','FAIL','正常申請被拒：'||sqlerrm);
end $$;

-- ---------- R-75（F-03）：pending／declined／closed 對話發訊息被拒 ----------
do $$
declare n int;
begin
  -- pending：C 在 R-74 的對話發送，應被政策拒絕（只斷言被拒，不驗訊息結構）
  perform set_config('app.current_user', '33333333-3333-3333-3333-333333333333', false);
  begin
    insert into public.messages (conversation_id, sender_id, body, client_msg_id)
    values ('bbbbbbbb-0030-4000-8000-000000000030', '33333333-3333-3333-3333-333333333333', 'pending 對話搶先發送', 'm-r75-pending');
    insert into public.test_results values ('R-75','FAIL','pending 對話竟能發訊息');
    return;
  exception when others then
    null;
  end;
  -- declined：B 在 C8（declined）發送，應被拒
  perform set_config('app.current_user', '22222222-2222-2222-2222-222222222222', false);
  begin
    insert into public.messages (conversation_id, sender_id, body, client_msg_id)
    values ('bbbbbbbb-0008-4000-8000-000000000008', '22222222-2222-2222-2222-222222222222', 'declined 對話發送', 'm-r75-declined');
    insert into public.test_results values ('R-75','FAIL','declined 對話竟能發訊息');
    return;
  exception when others then
    null;
  end;
  -- closed：B 在 C5（closed）發送，應被拒
  begin
    insert into public.messages (conversation_id, sender_id, body, client_msg_id)
    values ('bbbbbbbb-0005-4000-8000-000000000005', '22222222-2222-2222-2222-222222222222', 'closed 對話發送', 'm-r75-closed');
    insert into public.test_results values ('R-75','FAIL','closed 對話竟能發訊息');
    return;
  exception when others then
    null;
  end;
  select count(*) into n from public.messages where client_msg_id in ('m-r75-pending','m-r75-declined','m-r75-closed');
  if n = 0 then
    insert into public.test_results values ('R-75','PASS','pending／declined／closed 對話發訊息皆被拒，未寫入任何訊息');
  else
    insert into public.test_results values ('R-75','FAIL','非法訊息寫入了 '||n||' 條');
  end if;
exception when others then
  insert into public.test_results values ('R-75','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- R-76（F-03）：accepted 對話雙方可發 ----------
do $$
declare n int;
begin
  -- C1 已接受（B→A）；B、A 各發 1 條
  perform set_config('app.current_user', '22222222-2222-2222-2222-222222222222', false);
  insert into public.messages (conversation_id, sender_id, body, client_msg_id)
  values ('bbbbbbbb-0001-4000-8000-000000000001', '22222222-2222-2222-2222-222222222222', 'R76 B 在 C1 發送', 'm-r76-b1');
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  insert into public.messages (conversation_id, sender_id, body, client_msg_id)
  values ('bbbbbbbb-0001-4000-8000-000000000001', '11111111-1111-1111-1111-111111111111', 'R76 A 在 C1 發送', 'm-r76-a1');
  select count(*) into n from public.messages where client_msg_id in ('m-r76-b1','m-r76-a1');
  if n = 2 then
    insert into public.test_results values ('R-76','PASS','accepted 對話雙方皆可發訊息');
  else
    insert into public.test_results values ('R-76','FAIL','accepted 對話發送後只寫入 '||n||' 條，預期 2');
  end if;
exception when others then
  insert into public.test_results values ('R-76','FAIL','accepted 對話發送被拒：'||sqlerrm);
end $$;

-- ---------- R-77（F-04）：已發布帖子改標題→轉 pending、公開列表不再展示、
-- 作者直接改 status 為 published／改 author_id 仍被拒 ----------
do $$
declare v text; s text; n int; m text := ''; bad boolean := false;
begin
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  -- A 改自己已發布帖 P3 的標題：應成功寫入、狀態轉為 pending（重新審核）
  update public.posts set title = 'R77 改過的標題' where id = 'aaaaaaaa-0003-4000-8000-000000000003';
  select title, status into v, s from public.posts where id = 'aaaaaaaa-0003-4000-8000-000000000003';
  if not (v = 'R77 改過的標題' and s = 'pending') then
    insert into public.test_results values ('R-77','FAIL','改標題後標題／狀態為 '||coalesce(v, 'NULL')||'／'||coalesce(s, 'NULL')||'，預期改後標題／pending');
    return;
  end if;
  -- 匿名看不到 P3（公開列表只給 published）
  perform set_config('app.current_user', '', false);
  select count(*) into n from public.posts where id = 'aaaaaaaa-0003-4000-8000-000000000003';
  if n <> 0 then
    insert into public.test_results values ('R-77','FAIL','改後未審核的 P3 仍對匿名可見');
    return;
  end if;
  -- 作者直接改 status 為 published：應被拒
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  begin
    update public.posts set status = 'published' where id = 'aaaaaaaa-0003-4000-8000-000000000003';
    insert into public.test_results values ('R-77','FAIL','作者自行發布竟成功');
    return;
  exception when others then
    m := sqlerrm;
    if sqlerrm ~* 'posts|status|pending|trigger|constraint|relation|column|SQL' then bad := true; end if;
  end;
  -- 作者改 author_id：應被拒
  begin
    update public.posts set author_id = '22222222-2222-2222-2222-222222222222' where id = 'aaaaaaaa-0003-4000-8000-000000000003';
    insert into public.test_results values ('R-77','FAIL','作者轉移 author_id 竟成功');
    return;
  exception when others then
    m := m || ' / ' || sqlerrm;
    if sqlerrm ~* 'author_id|posts|trigger|constraint|relation|column|SQL' then bad := true; end if;
  end;
  select status, author_id::text into s, v from public.posts where id = 'aaaaaaaa-0003-4000-8000-000000000003';
  if s = 'pending' and v = '11111111-1111-1111-1111-111111111111' and not bad then
    insert into public.test_results values ('R-77','PASS','已發布帖改標題後轉 pending、匿名不可見；自行發布與轉移作者皆被明確拒絕，錯誤訊息無結構資訊：'||left(m, 60));
  elsif bad then
    insert into public.test_results values ('R-77','FAIL','錯誤訊息含結構資訊：'||left(m, 80));
  else
    insert into public.test_results values ('R-77','FAIL','拒絕後 P3 狀態／作者為 '||s||'／'||v);
  end if;
exception when others then
  insert into public.test_results values ('R-77','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- R-78（F-04）：正常下架（只改 status 為 closed、設 deleted_at）放行 ----------
do $$
declare s text; d timestamptz;
begin
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  -- P3 在 R-77 已轉 pending；作者關閉、下架應放行（不受重新審核影響）
  update public.posts set status = 'closed' where id = 'aaaaaaaa-0003-4000-8000-000000000003';
  update public.posts set deleted_at = now() where id = 'aaaaaaaa-0003-4000-8000-000000000003';
  select status, deleted_at into s, d from public.posts where id = 'aaaaaaaa-0003-4000-8000-000000000003';
  if s = 'closed' and d is not null then
    insert into public.test_results values ('R-78','PASS','正常下架放行：狀態 closed、deleted_at 已設');
  else
    insert into public.test_results values ('R-78','FAIL','下架後狀態／deleted_at 為 '||coalesce(s, 'NULL')||'／'||coalesce(d::text, 'NULL'));
  end if;
exception when others then
  insert into public.test_results values ('R-78','FAIL','正常下架被拒：'||sqlerrm);
end $$;

-- ---------- R-79（F-05）：改自己帖子／對話／通知／profile 的 created_at 被拒 ----------
do $$
declare m text := ''; bad boolean := false;
  p_ts timestamptz; c_ts timestamptz; n_ts timestamptz; f_ts timestamptz;
begin
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  select created_at into p_ts from public.posts where id = 'aaaaaaaa-0006-4000-8000-000000000006';
  select created_at into c_ts from public.conversations where id = 'bbbbbbbb-0001-4000-8000-000000000001';
  select created_at into n_ts from public.notifications where user_id = '11111111-1111-1111-1111-111111111111' limit 1;
  select created_at into f_ts from public.profiles where user_id = '11111111-1111-1111-1111-111111111111';
  -- 帖子 created_at：應拋錯（P6 已發布，只改 created_at 不觸發 F-04 轉 pending，應直接拒絕）
  begin
    update public.posts set created_at = '2020-01-01 00:00:00+00' where id = 'aaaaaaaa-0006-4000-8000-000000000006';
    insert into public.test_results values ('R-79','FAIL','改帖子 created_at 竟成功');
    return;
  exception when others then
    m := sqlerrm;
    if sqlerrm ~* 'created_at|posts|trigger|constraint|relation|column|SQL' then bad := true; end if;
  end;
  -- 對話 created_at：應拋錯
  begin
    update public.conversations set created_at = '2020-01-01 00:00:00+00' where id = 'bbbbbbbb-0001-4000-8000-000000000001';
    insert into public.test_results values ('R-79','FAIL','改對話 created_at 竟成功');
    return;
  exception when others then
    m := m || ' / ' || sqlerrm;
    if sqlerrm ~* 'created_at|conversations|trigger|constraint|relation|column|SQL' then bad := true; end if;
  end;
  -- 通知 created_at：應拋錯
  begin
    update public.notifications set created_at = '2020-01-01 00:00:00+00' where user_id = '11111111-1111-1111-1111-111111111111';
    insert into public.test_results values ('R-79','FAIL','改通知 created_at 竟成功');
    return;
  exception when others then
    m := m || ' / ' || sqlerrm;
    if sqlerrm ~* 'created_at|notifications|trigger|constraint|relation|column|SQL' then bad := true; end if;
  end;
  -- profile created_at：應拋錯
  begin
    update public.profiles set created_at = '2020-01-01 00:00:00+00' where user_id = '11111111-1111-1111-1111-111111111111';
    insert into public.test_results values ('R-79','FAIL','改 profile created_at 竟成功');
    return;
  exception when others then
    m := m || ' / ' || sqlerrm;
    if sqlerrm ~* 'created_at|profiles|trigger|constraint|relation|column|SQL' then bad := true; end if;
  end;
  -- 四處值皆維持原值
  if (select created_at from public.posts where id = 'aaaaaaaa-0006-4000-8000-000000000006') = p_ts
    and (select created_at from public.conversations where id = 'bbbbbbbb-0001-4000-8000-000000000001') = c_ts
    and (select created_at from public.notifications where user_id = '11111111-1111-1111-1111-111111111111' limit 1) = n_ts
    and (select created_at from public.profiles where user_id = '11111111-1111-1111-1111-111111111111') = f_ts
    and not bad then
    insert into public.test_results values ('R-79','PASS','四處 created_at 改寫皆被明確拒絕，值維持不變，錯誤訊息無結構資訊：'||left(m, 60));
  elsif bad then
    insert into public.test_results values ('R-79','FAIL','錯誤訊息含結構資訊：'||left(m, 80));
  else
    insert into public.test_results values ('R-79','FAIL','某處 created_at 被改寫');
  end if;
exception when others then
  insert into public.test_results values ('R-79','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- R-80（F-05）：正常寫入不受影響 ----------
do $$
declare v text; s text;
begin
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  -- 新帖 pending，改標題仍為 pending、標題已改
  insert into public.posts (id, author_id, kind, title, body)
  values ('aaaaaaaa-0036-4000-8000-000000000036', '11111111-1111-1111-1111-111111111111', 'free', 'R80 正常帖', '內文');
  update public.posts set title = 'R80 改過的標題' where id = 'aaaaaaaa-0036-4000-8000-000000000036';
  select title, status into v, s from public.posts where id = 'aaaaaaaa-0036-4000-8000-000000000036';
  if not (v = 'R80 改過的標題' and s = 'pending') then
    insert into public.test_results values ('R-80','FAIL','正常改標題後為 '||coalesce(v, 'NULL')||'／'||coalesce(s, 'NULL'));
    return;
  end if;
  -- 標通知已讀、改 bio 皆放行
  update public.notifications set read_at = now() where user_id = '11111111-1111-1111-1111-111111111111';
  update public.profiles set bio = 'R80 對照組' where user_id = '11111111-1111-1111-1111-111111111111';
  select bio into v from public.profiles where user_id = '11111111-1111-1111-1111-111111111111';
  if v = 'R80 對照組' then
    insert into public.test_results values ('R-80','PASS','正常寫入不受影響：待審帖改標題、標通知已讀、改 bio 皆成功');
  else
    insert into public.test_results values ('R-80','FAIL','改 bio 後值為 '||coalesce(v, 'NULL'));
  end if;
  update public.profiles set bio = null where user_id = '11111111-1111-1111-1111-111111111111';
exception when others then
  insert into public.test_results values ('R-80','FAIL','正常寫入被拒：'||sqlerrm);
end $$;

-- ---------- R-81（F-06）：舉報處理狀態偽造 ----------
do $$
declare v text; n int; m text := ''; bad boolean := false; rid uuid;
begin
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  perform set_config('app.is_admin', 'false', false);
  -- (a) 帶 status='actioned' 新增：應被拒
  begin
    insert into public.reports (reporter_id, target_user_id, type, detail, status)
    values ('11111111-1111-1111-1111-111111111111', '22222222-2222-2222-2222-222222222222', 'test', 'R81 偽造已處置', 'actioned');
    insert into public.test_results values ('R-81','FAIL','帶 actioned 新增舉報竟成功');
    return;
  exception when others then
    m := sqlerrm;
    if sqlerrm ~* 'reports|status|handled_by|handled_at|trigger|constraint|relation|column|SQL' then bad := true; end if;
  end;
  -- (a) 帶 handled_by 新增：應被拒
  begin
    insert into public.reports (reporter_id, target_user_id, type, detail, handled_by)
    values ('11111111-1111-1111-1111-111111111111', '22222222-2222-2222-2222-222222222222', 'test', 'R81 栽贓處理人', '33333333-3333-3333-3333-333333333333');
    insert into public.test_results values ('R-81','FAIL','帶 handled_by 新增舉報竟成功');
    return;
  exception when others then
    m := m || ' / ' || sqlerrm;
    if sqlerrm ~* 'reports|status|handled_by|handled_at|trigger|constraint|relation|column|SQL' then bad := true; end if;
  end;
  -- (b) 正常舉報（open）：應放行
  insert into public.reports (id, reporter_id, target_user_id, type, detail)
  values ('eeeeeeee-0031-4000-8000-000000000031', '11111111-1111-1111-1111-111111111111', '22222222-2222-2222-2222-222222222222', 'test', 'R81 正常舉報')
  returning id into rid;
  select status into v from public.reports where id = rid;
  if v <> 'open' then
    insert into public.test_results values ('R-81','FAIL','正常舉報後狀態為 '||coalesce(v, 'NULL')||'，預期 open');
    return;
  end if;
  -- (c) 非管理員 UPDATE 自己的舉報：應 0 列（無使用者 update 政策）
  update public.reports set status = 'dismissed' where id = rid;
  get diagnostics n = row_count;
  if n <> 0 then
    insert into public.test_results values ('R-81','FAIL','非管理員改了舉報 '||n||' 列');
    return;
  end if;
  -- (d) 管理員改 status／handled_by：應放行
  perform set_config('app.current_user', '33333333-3333-3333-3333-333333333333', false);
  perform set_config('app.is_admin', 'true', false);
  update public.reports set status = 'reviewing', handled_by = '33333333-3333-3333-3333-333333333333', handled_at = now() where id = rid;
  select status into v from public.reports where id = rid;
  if v <> 'reviewing' then
    insert into public.test_results values ('R-81','FAIL','管理員更新後狀態為 '||coalesce(v, 'NULL'));
    return;
  end if;
  -- (d) 管理員改 detail：應被拒
  begin
    update public.reports set detail = '管理員竄改內文' where id = rid;
    insert into public.test_results values ('R-81','FAIL','管理員改 detail 竟成功');
    return;
  exception when others then
    m := m || ' / ' || sqlerrm;
    if sqlerrm ~* 'reports|detail|reporter_id|trigger|constraint|relation|column|SQL' then bad := true; end if;
  end;
  -- (d) 管理員改 reporter_id：應被拒
  begin
    update public.reports set reporter_id = '22222222-2222-2222-2222-222222222222' where id = rid;
    insert into public.test_results values ('R-81','FAIL','管理員改 reporter_id 竟成功');
    return;
  exception when others then
    m := m || ' / ' || sqlerrm;
    if sqlerrm ~* 'reports|detail|reporter_id|trigger|constraint|relation|column|SQL' then bad := true; end if;
  end;
  select detail into v from public.reports where id = rid;
  if v = 'R81 正常舉報' and not bad then
    insert into public.test_results values ('R-81','PASS','舉報偽造皆被拒、正常舉報放行、管理員改狀態放行、改內文／舉報人被拒；S0 匿名化流程另由 06 的 S0-02 覆蓋（service_role 經新守衛改寫 reports 通過），錯誤訊息無結構資訊：'||left(m, 60));
  elsif bad then
    insert into public.test_results values ('R-81','FAIL','錯誤訊息含結構資訊：'||left(m, 80));
  else
    insert into public.test_results values ('R-81','FAIL','拒絕後舉報內文被改為 '||coalesce(v, 'NULL'));
  end if;
exception when others then
  insert into public.test_results values ('R-81','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- R-82（F-08b）：posts／reviews 寫入含聯絡方式→存入值已被遮罩、原文不可得 ----------
do $$
declare b text; vn text; mw text; mt text; n int;
begin
  -- 帖子：body／venue／meet_where 含手機／郵箱，meet_time 保持 NULL（驗證 NULL 不被轉為空字串）
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  insert into public.posts (id, author_id, kind, title, body, venue, meet_where, meet_time)
  values ('aaaaaaaa-0035-4000-8000-000000000035', '11111111-1111-1111-1111-111111111111', 'free', 'R82 遮罩測試帖',
          '聯絡 13812345678 或 a@example.com', '見面點 0912345678', '電話 0911222333', null);
  select body, venue, meet_where, meet_time into b, vn, mw, mt
  from public.posts where id = 'aaaaaaaa-0035-4000-8000-000000000035';
  if b like '%13812345678%' or b like '%a@example.com%'
    or vn like '%0912345678%' or mw like '%0911222333%' then
    insert into public.test_results values ('R-82','FAIL','帖子聯絡方式未遮罩：'||coalesce(b, 'NULL'));
    return;
  end if;
  if b not like '%[已移除的聯絡方式]%' or vn not like '%[已移除的聯絡方式]%'
    or mw not like '%[已移除的聯絡方式]%' or mt is not null then
    insert into public.test_results values ('R-82','FAIL','帖子遮罩標記缺失或 NULL 被改寫：meet_time='||coalesce(mt, 'NULL'));
    return;
  end if;
  -- 評價：B 評 A（新對話 0040：B 對 0034 帖向 A 申請→A 接受→B 關閉，B 尚未評價），內文含手機
  --（2026-12-02 階段 B 合併更新：舊版在 C5（declined→closed、從未接受）上評價，
  -- F-09 收緊後該評價被拒；改為測試內新建接受→關閉的對話再評價）
  perform set_config('app.current_user', '22222222-2222-2222-2222-222222222222', false);
  insert into public.conversations (id, post_id, initiator_id, owner_id)
  values ('bbbbbbbb-0040-4000-8000-000000000040', 'aaaaaaaa-0034-4000-8000-000000000034',
          '22222222-2222-2222-2222-222222222222', '11111111-1111-1111-1111-111111111111');
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  update public.conversations set status = 'accepted' where id = 'bbbbbbbb-0040-4000-8000-000000000040';
  perform set_config('app.current_user', '22222222-2222-2222-2222-222222222222', false);
  update public.conversations set status = 'closed' where id = 'bbbbbbbb-0040-4000-8000-000000000040';
  -- 評價段改為暫停期否定測試（F-09，0013）：tester 的 reviews INSERT 已被收回，
  -- 寫入須在權限層被拒（42501，訊息含 permission denied），且無列寫入。
  -- 評價遮罩的覆蓋移交新增的 R-82-SR（service_role 段，見本檔後段）。
  begin
    insert into public.reviews (conversation_id, reviewer_id, reviewee_id, stars, body)
    values ('bbbbbbbb-0040-4000-8000-000000000040', '22222222-2222-2222-2222-222222222222', '11111111-1111-1111-1111-111111111111', 5, '我的電話 0987654321');
    insert into public.test_results values ('R-82','FAIL','暫停期間評價竟寫入成功');
    return;
  exception when others then
    if sqlerrm not like '%permission denied%' and sqlerrm not like '%insufficient_privilege%' then
      insert into public.test_results values ('R-82','FAIL','評價被拒但不是權限錯誤：'||left(sqlerrm, 80));
      return;
    end if;
  end;
  select count(*) into n from public.reviews
  where conversation_id = 'bbbbbbbb-0040-4000-8000-000000000040'
    and reviewer_id = '22222222-2222-2222-2222-222222222222';
  if n = 0 then
    insert into public.test_results values ('R-82','PASS','帖子 body／venue／meet_where 的手機／郵箱寫入時已被遮罩，原文不可得；meet_time NULL 保持 NULL；評價寫入被權限層拒絕（42501），未寫入（評價遮罩覆蓋由 R-82-SR 承接）');
  else
    insert into public.test_results values ('R-82','FAIL','拒絕後評價寫入了 '||n||' 列');
  end if;
exception when others then
  insert into public.test_results values ('R-82','FAIL','寫入含聯絡方式的帖子／評價被拒：'||sqlerrm);
end $$;

-- ---------- R-83（F-08b）：正常帖子／評價寫入不受影響 ----------
do $$
declare b text; n int;
begin
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  -- 正常帖子：無聯絡方式的內文原樣存入；改標題後內文不變
  insert into public.posts (id, author_id, kind, title, body)
  values ('aaaaaaaa-0037-4000-8000-000000000037', '11111111-1111-1111-1111-111111111111', 'free', 'R83 正常帖', '面交地點見站內信');
  update public.posts set title = 'R83 改過的標題' where id = 'aaaaaaaa-0037-4000-8000-000000000037';
  select body into b from public.posts where id = 'aaaaaaaa-0037-4000-8000-000000000037';
  if b <> '面交地點見站內信' then
    insert into public.test_results values ('R-83','FAIL','正常帖子內文被改寫為 '||coalesce(b, 'NULL'));
    return;
  end if;
  -- 正常評價：C 在新對話（P11）上評 A，內文無聯絡方式，原樣存入
  perform set_config('app.current_user', '33333333-3333-3333-3333-333333333333', false);
  insert into public.conversations (id, post_id, initiator_id, owner_id)
  values ('bbbbbbbb-0033-4000-8000-000000000033', 'aaaaaaaa-0034-4000-8000-000000000034',
          '33333333-3333-3333-3333-333333333333', '11111111-1111-1111-1111-111111111111');
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  update public.conversations set status = 'accepted' where id = 'bbbbbbbb-0033-4000-8000-000000000033';
  perform set_config('app.current_user', '33333333-3333-3333-3333-333333333333', false);
  update public.conversations set status = 'closed' where id = 'bbbbbbbb-0033-4000-8000-000000000033';
  -- 評價段改為暫停期否定測試（F-09，0013）：tester 的 reviews INSERT 已被收回，
  -- 寫入須在權限層被拒（42501，訊息含 permission denied），且無列寫入。
  -- 正常評價原樣存入的覆蓋移交新增的 R-83-SR（service_role 段，見本檔後段）。
  begin
    insert into public.reviews (conversation_id, reviewer_id, reviewee_id, stars, body)
    values ('bbbbbbbb-0033-4000-8000-000000000033', '33333333-3333-3333-3333-333333333333', '11111111-1111-1111-1111-111111111111', 5, '準時，溝通順暢');
    insert into public.test_results values ('R-83','FAIL','暫停期間評價竟寫入成功');
    return;
  exception when others then
    if sqlerrm not like '%permission denied%' and sqlerrm not like '%insufficient_privilege%' then
      insert into public.test_results values ('R-83','FAIL','評價被拒但不是權限錯誤：'||left(sqlerrm, 80));
      return;
    end if;
  end;
  select count(*) into n from public.reviews
  where conversation_id = 'bbbbbbbb-0033-4000-8000-000000000033'
    and reviewer_id = '33333333-3333-3333-3333-333333333333';
  if n = 0 then
    insert into public.test_results values ('R-83','PASS','正常帖子寫入不受影響，內文原樣存入；評價寫入被權限層拒絕（42501），未寫入（原樣存入覆蓋由 R-83-SR 承接）');
  else
    insert into public.test_results values ('R-83','FAIL','拒絕後評價寫入了 '||n||' 列');
  end if;
exception when others then
  insert into public.test_results values ('R-83','FAIL','正常寫入被拒：'||sqlerrm);
end $$;

-- ---------- R-82-SR／R-83-SR（F-08b／F-09 對照）：service_role 寫入評價仍走遮罩 ----------
-- R-82／R-83 的 tester 評價段已改為暫停期否定測試；遮罩與原樣存入的覆蓋
-- 由本段承接。重用 R-82／R-83 已建立的接受→關閉對話 0040／0033，
-- 寫入後查核、隨後清理刪除（不留殘留列）。
\c chasing_test service_role
do $$
declare rb text; n int;
begin
  -- R-82-SR：含聯絡方式的評價內文→存入值已被遮罩、原文不可得
  insert into public.reviews (conversation_id, reviewer_id, reviewee_id, stars, body)
  values ('bbbbbbbb-0040-4000-8000-000000000040', '22222222-2222-2222-2222-222222222222', '11111111-1111-1111-1111-111111111111', 5, '我的電話 0987654321');
  select body into rb from public.reviews
  where conversation_id = 'bbbbbbbb-0040-4000-8000-000000000040' and reviewer_id = '22222222-2222-2222-2222-222222222222';
  if rb like '%0987654321%' then
    insert into public.test_results values ('R-82-SR','FAIL','service_role 評價聯絡方式未遮罩：'||coalesce(rb, 'NULL'));
  elsif rb like '%[已移除的聯絡方式]%' then
    insert into public.test_results values ('R-82-SR','PASS','service_role 評價手機寫入時已被遮罩，原文不可得');
  else
    insert into public.test_results values ('R-82-SR','FAIL','service_role 評價遮罩標記缺失：'||coalesce(rb, 'NULL'));
  end if;
  delete from public.reviews
  where conversation_id = 'bbbbbbbb-0040-4000-8000-000000000040' and reviewer_id = '22222222-2222-2222-2222-222222222222';
  -- R-83-SR：正常評價內文原樣存入
  insert into public.reviews (conversation_id, reviewer_id, reviewee_id, stars, body)
  values ('bbbbbbbb-0033-4000-8000-000000000033', '33333333-3333-3333-3333-333333333333', '11111111-1111-1111-1111-111111111111', 5, '準時，溝通順暢');
  select body into rb from public.reviews
  where conversation_id = 'bbbbbbbb-0033-4000-8000-000000000033' and reviewer_id = '33333333-3333-3333-3333-333333333333';
  if rb = '準時，溝通順暢' then
    insert into public.test_results values ('R-83-SR','PASS','service_role 正常評價內文原樣存入');
  else
    insert into public.test_results values ('R-83-SR','FAIL','service_role 正常評價內文被改寫為 '||coalesce(rb, 'NULL'));
  end if;
  delete from public.reviews
  where conversation_id = 'bbbbbbbb-0033-4000-8000-000000000033' and reviewer_id = '33333333-3333-3333-3333-333333333333';
  select count(*) into n from public.reviews
  where conversation_id in ('bbbbbbbb-0040-4000-8000-000000000040', 'bbbbbbbb-0033-4000-8000-000000000033');
  if n <> 0 then
    insert into public.test_results values ('R-83-SR','FAIL','R-82-SR／R-83-SR 清理後仍殘留 '||n||' 列評價');
  end if;
exception when others then
  insert into public.test_results values ('R-82-SR','FAIL','service_role 評價對照出錯：'||sqlerrm);
end $$;
\c chasing_test tester

-- ---------- R-84（F-01）：service_role 仍可寫入 contact_revealed_at；
-- 正常 accept／decline／close 不受影響 ----------
-- service_role 段：寫入揭露時間並驗證，結果暫存 test_r84_sr 供 tester 段彙總
--（accept 已由 07 的 R-66 覆蓋，此處覆蓋 decline／close）
\c chasing_test service_role
drop table if exists public.test_r84_sr;
create table public.test_r84_sr (ok boolean, detail text);
grant select on public.test_r84_sr to tester;
do $$
declare t timestamptz;
begin
  update public.conversations set contact_revealed_at = now() where id = 'bbbbbbbb-0022-4000-8000-000000000022';
  select contact_revealed_at into t from public.conversations where id = 'bbbbbbbb-0022-4000-8000-000000000022';
  if t is null then
    insert into public.test_r84_sr values (false, 'service_role 寫入 contact_revealed_at 後仍為 NULL');
  else
    insert into public.test_r84_sr values (true, 'service_role 寫入 contact_revealed_at 成功');
  end if;
  -- 還原為 NULL，保持夾具乾淨
  update public.conversations set contact_revealed_at = null where id = 'bbbbbbbb-0022-4000-8000-000000000022';
exception when others then
  insert into public.test_r84_sr values (false, 'service_role 寫入被拒：'||sqlerrm);
end $$;

\c chasing_test tester
do $$
declare v text; t timestamptz; sr_ok boolean; sr_detail text;
begin
  select ok, detail into sr_ok, sr_detail from public.test_r84_sr;
  if not sr_ok then
    insert into public.test_results values ('R-84','FAIL',sr_detail);
    return;
  end if;
  -- decline 不受影響：C 在 P4 上新申請，A 拒絕
  perform set_config('app.current_user', '33333333-3333-3333-3333-333333333333', false);
  insert into public.conversations (id, post_id, initiator_id, owner_id)
  values ('bbbbbbbb-0031-4000-8000-000000000031', 'aaaaaaaa-0004-4000-8000-000000000004',
          '33333333-3333-3333-3333-333333333333', '11111111-1111-1111-1111-111111111111');
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  update public.conversations set status = 'declined' where id = 'bbbbbbbb-0031-4000-8000-000000000031';
  select status, contact_revealed_at into v, t from public.conversations where id = 'bbbbbbbb-0031-4000-8000-000000000031';
  if not (v = 'declined' and t is null) then
    insert into public.test_results values ('R-84','FAIL','decline 後狀態／揭露時間為 '||coalesce(v, 'NULL')||'／'||coalesce(t::text, 'NULL'));
    return;
  end if;
  -- close 不受影響：C 在 P5 上新申請，自己關閉
  perform set_config('app.current_user', '33333333-3333-3333-3333-333333333333', false);
  insert into public.conversations (id, post_id, initiator_id, owner_id)
  values ('bbbbbbbb-0032-4000-8000-000000000032', 'aaaaaaaa-0005-4000-8000-000000000005',
          '33333333-3333-3333-3333-333333333333', '11111111-1111-1111-1111-111111111111');
  update public.conversations set status = 'closed' where id = 'bbbbbbbb-0032-4000-8000-000000000032';
  select status, contact_revealed_at into v, t from public.conversations where id = 'bbbbbbbb-0032-4000-8000-000000000032';
  if v = 'closed' and t is null then
    insert into public.test_results values ('R-84','PASS',sr_detail||'；正常 decline／close 不受影響（declined／closed，揭露時間皆為 NULL）；accept 由 07 的 R-66 覆蓋');
  else
    insert into public.test_results values ('R-84','FAIL','close 後狀態／揭露時間為 '||coalesce(v, 'NULL')||'／'||coalesce(t::text, 'NULL'));
  end if;
exception when others then
  insert into public.test_results values ('R-84','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- R-85（F-08）：RPC／視圖入口核查——沒有暴露原始資料的視圖或 RPC ----------
\c chasing_test service_role
do $$
declare v_views int; v_named int; v_defs text; v_bad text := '';
begin
  -- public schema 應恰有 1 個視圖：0014 的唯讀稽核視圖 v_context_key_audit
  --（0001–0013 未建視圖；0014 新增此一視圖，見 sec09/02 §4(f)）。
  select count(*) into v_views from pg_views where schemaname = 'public';
  select count(*) into v_named from pg_views where schemaname = 'public' and viewname = 'v_context_key_audit';
  if v_views <> 1 or v_named <> 1 then v_bad := v_bad || 'public 視圖應恰為 v_context_key_audit 1 個，實為 ' || v_views || ' 個；'; end if;
  -- SECURITY DEFINER 函數應恰好是核准的 20 個（0014 新增
  -- backfill_favorite_snapshots_v2／mark_legacy_snapshot_times／
  -- relink_post_event；2026-12-04 SEC-09 以 0001–0014 全量重建實測為準）
  select string_agg(p.proname, ',' order by p.proname) into v_defs
  from pg_proc p join pg_namespace n on n.oid = p.pronamespace
  where n.nspname = 'public' and p.prosecdef;
  if v_defs <> 'advance_deletion_job,anonymize_user,avatar_paths_for_user,backfill_favorite_snapshots,backfill_favorite_snapshots_v2,cleanup_audit_logs,guard_conversation_context_daily_limit,guard_conversation_daily_limit,guard_message_limit,guard_post_daily_limit,guard_report_daily_limit,handle_new_user,is_user_deletion_in_progress,list_orphan_avatar_prefixes,log_retention_exception_change,mark_avatar_manual_cleaned,mark_legacy_snapshot_times,mask_contact_on_write,relink_post_event,start_deletion_job' then
    v_bad := v_bad || 'SECURITY DEFINER 函數清單不符：' || coalesce(v_defs, 'NULL') || '；';
  end if;
  -- 守衛觸發器函數不得為 SECURITY DEFINER（避免越權寫入）
  -- 注意：三個每日上限守衛（guard_post_daily_limit／guard_conversation_daily_limit／
  -- guard_report_daily_limit）與 guard_message_limit、log_retention_exception_change、
  -- cleanup_audit_logs、backfill_favorite_snapshots 依設計即為 SECURITY DEFINER，
  -- 故不在此檢查清單內（見上方核准清單）。情境守衛
  -- guard_conversation_context_daily_limit（0013）同樣依設計為 SECURITY DEFINER
  --（須以定義者身分讀全部對話做計數），亦不在此清單；其配對函數
  -- guard_post_event_link（0013，純函數、依 current_user 判斷）必須在清單內。
  -- 0014 新增：guard_event_context_aliases（別名表守衛，純函數）必須在清單內；
  -- is_service_role() 必須在清單內——其 (a) 分支讀呼叫者的 current_role，
  -- 若為 DEFINER 會讀到函數擁有者而非呼叫者，分支 (a) 即失效。
  if exists (select 1 from pg_proc p join pg_namespace n on n.oid = p.pronamespace
             where n.nspname = 'public' and p.prosecdef
               and p.proname in ('guard_post_status','guard_conversation_status','guard_post_event_link','guard_report_fields',
                                 'protect_profile_server_fields','protect_notification_fields','protect_message_fields',
                                 'guard_avatar_path','protect_favorite_snapshot','force_favorite_snapshot_defaults',
                                 'maintain_retention_exception_updated','guard_retention_exception_renewal',
                                 'warn_incomplete_retention_exception','has_valid_retention_exception',
                                 'check_audit_hmac_key','guard_audit_log_no_contact','guard_deletion_in_progress',
                                 'guard_event_context_aliases','is_service_role')) then
    v_bad := v_bad || '守衛函數不應為 SECURITY DEFINER；';
  end if;
  if v_bad = '' then
    insert into public.test_results values ('R-85','PASS','public 視圖恰為 1 個（v_context_key_audit）；SECURITY DEFINER 函數恰為核准的 20 個（advance_deletion_job／anonymize_user／avatar_paths_for_user／backfill_favorite_snapshots／backfill_favorite_snapshots_v2／cleanup_audit_logs／guard_conversation_context_daily_limit／guard_conversation_daily_limit／guard_message_limit／guard_post_daily_limit／guard_report_daily_limit／handle_new_user／is_user_deletion_in_progress／list_orphan_avatar_prefixes／log_retention_exception_change／mark_avatar_manual_cleaned／mark_legacy_snapshot_times／mask_contact_on_write／relink_post_event／start_deletion_job），守衛函數皆非 SECURITY DEFINER');
  else
    insert into public.test_results values ('R-85','FAIL',v_bad);
  end if;
exception when others then
  insert into public.test_results values ('R-85','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- G-10（F-07）：authenticated 建 bucket 被拒；讀 buckets 仍正常 ----------
\connect chasing_test authenticated
do $$
declare v int;
begin
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  -- 讀 buckets（SELECT 授權保留）：應看到 avatars
  select count(*) into v from storage.buckets;
  if v < 1 then
    insert into public.test_results values ('G-10','FAIL','authenticated 讀不到 storage.buckets（應至少 1 個）');
    return;
  end if;
  -- 建 bucket：應在權限層被拒（42501），不是 RLS 問題（stub 的 buckets 未開 RLS）
  begin
    insert into storage.buckets (id, name, public) values ('evil-bucket', 'evil-bucket', true);
    insert into public.test_results values ('G-10','FAIL','authenticated 竟能自建 bucket');
    return;
  exception when others then
    if sqlerrm not like '%permission denied%' and sqlerrm not like '%insufficient_privilege%' then
      insert into public.test_results values ('G-10','FAIL','建 bucket 被拒但不是權限錯誤：'||left(sqlerrm, 80));
      return;
    end if;
  end;
  select count(*) into v from storage.buckets where id = 'evil-bucket';
  if v = 0 then
    insert into public.test_results values ('G-10','PASS','authenticated 建 bucket 被權限拒絕（42501），未寫入；讀 buckets 正常');
  else
    insert into public.test_results values ('G-10','FAIL','evil-bucket 竟被寫入');
  end if;
exception when others then
  insert into public.test_results values ('G-10','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- G-11（F-07）：頭像上傳／更新／刪除本人檔案仍正常 ----------
do $$
declare n int;
begin
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  insert into storage.objects (bucket_id, name, owner)
  values ('avatars', '11111111-1111-1111-1111-111111111111/f07-avatar.jpg', '11111111-1111-1111-1111-111111111111');
  update storage.objects set metadata = '{"v":1}'::jsonb
  where bucket_id = 'avatars' and name = '11111111-1111-1111-1111-111111111111/f07-avatar.jpg';
  get diagnostics n = row_count;
  if n <> 1 then
    insert into public.test_results values ('G-11','FAIL','更新自己頭像影響 '||n||' 列，預期 1');
    return;
  end if;
  delete from storage.objects
  where bucket_id = 'avatars' and name = '11111111-1111-1111-1111-111111111111/f07-avatar.jpg';
  get diagnostics n = row_count;
  if n = 1 then
    insert into public.test_results values ('G-11','PASS','authenticated 上傳／更新／刪除本人頭像檔案皆正常');
  else
    insert into public.test_results values ('G-11','FAIL','刪除自己頭像影響 '||n||' 列，預期 1');
  end if;
exception when others then
  insert into public.test_results values ('G-11','FAIL','本人頭像操作被拒：'||sqlerrm);
end $$;

-- ---------- G-12（F-08a）：authenticated 直接查 messages 不可得；守衛函數直接呼叫不洩漏 ----------
do $$
declare m text;
begin
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  -- 直接 SELECT messages：應在權限層被拒（0007 已收回 SELECT）
  begin
    perform (select count(*) from public.messages);
    insert into public.test_results values ('G-12','FAIL','authenticated 竟能直接查 messages');
    return;
  exception when others then
    if sqlerrm not like '%permission denied%' then
      insert into public.test_results values ('G-12','FAIL','查 messages 被拒但不是權限錯誤：'||left(sqlerrm, 80));
      return;
    end if;
  end;
  -- 守衛觸發器函數直接呼叫：PL/pgSQL 拒絕編譯（trigger functions can only be
  -- called as triggers），不回傳任何資料；若行為改變（回傳 NULL），同樣不洩漏
  begin
    perform public.guard_message_limit();
    m := 'guard_message_limit 直接呼叫未報錯（回傳 NULL，不洩漏）';
  exception when others then
    if sqlerrm like '%trigger functions can only be called as triggers%' then
      m := 'guard_message_limit 直接呼叫被拒（trigger-only）';
    else
      insert into public.test_results values ('G-12','FAIL','guard_message_limit 直接呼叫出現非預期錯誤：'||left(sqlerrm, 80));
      return;
    end if;
  end;
  begin
    perform public.mask_contact_on_write();
    m := m || '；mask_contact_on_write 直接呼叫未報錯（回傳 NULL，不洩漏）';
  exception when others then
    if sqlerrm like '%trigger functions can only be called as triggers%' then
      m := m || '；mask_contact_on_write 直接呼叫被拒（trigger-only）';
    else
      insert into public.test_results values ('G-12','FAIL','mask_contact_on_write 直接呼叫出現非預期錯誤：'||left(sqlerrm, 80));
      return;
    end if;
  end;
  -- redact_pii 只授權 service_role：authenticated 直接呼叫應 42501
  begin
    perform public.redact_pii('13812345678');
    insert into public.test_results values ('G-12','FAIL','authenticated 竟能直接呼叫 redact_pii');
    return;
  exception when others then
    if sqlerrm not like '%permission denied%' then
      insert into public.test_results values ('G-12','FAIL','redact_pii 被拒但不是權限錯誤：'||left(sqlerrm, 80));
      return;
    end if;
  end;
  insert into public.test_results values ('G-12','PASS','authenticated 直接查 messages 被權限拒絕；'||m||'；redact_pii 直接呼叫被權限拒絕');
exception when others then
  insert into public.test_results values ('G-12','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- G-13（F-08a）：accepted 對話發訊息仍正常、10 條上限仍生效 ----------
do $$
begin
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  -- A 在 C1（accepted）發送：應成功（證明收回 SELECT 後寫入路徑未斷，
  -- guard_message_limit 的 SECURITY DEFINER 計數正常運作）
  insert into public.messages (conversation_id, sender_id, body, client_msg_id)
  values ('bbbbbbbb-0001-4000-8000-000000000001', '11111111-1111-1111-1111-111111111111', 'G13 A 在 C1 發送', 'm-g13-a1');
  -- A 在 C2 發第 11 條：應被守衛拒絕（非 42501），證明上限仍生效
  begin
    insert into public.messages (conversation_id, sender_id, body, client_msg_id)
    values ('bbbbbbbb-0002-4000-8000-000000000002', '11111111-1111-1111-1111-111111111111', 'G13 第 11 條', 'm-c2-g13');
    insert into public.test_results values ('G-13','FAIL','第 11 條竟寫入成功');
    return;
  exception when others then
    if sqlerrm not like '%每人每會話最多 10 條訊息%' then
      insert into public.test_results values ('G-13','FAIL','第 11 條被拒但原因不是守衛：'||left(sqlerrm, 80));
      return;
    end if;
  end;
  insert into public.test_results values ('G-13','PASS','收回 SELECT 後 accepted 對話發訊息仍正常，第 11 條仍被守衛拒絕');
exception when others then
  insert into public.test_results values ('G-13','FAIL','accepted 對話發送被拒：'||sqlerrm);
end $$;

-- ---------- G-14（F-07）：匿名讀取頭像仍正常 ----------
\connect chasing_test anon
do $$
declare v int;
begin
  select count(*) into v from storage.objects where bucket_id = 'avatars' and name like '11111111%';
  if v >= 1 then
    insert into public.test_results values ('G-14','PASS','匿名讀到 A 的公開頭像 '||v||' 個（storage SELECT 授權保留）');
  else
    insert into public.test_results values ('G-14','FAIL','匿名看不到 A 的頭像');
  end if;
exception when others then
  insert into public.test_results values ('G-14','FAIL','匿名讀頭像出錯：'||sqlerrm);
end $$;

-- ---------- 08 測試結果 ----------
select test_id, status, detail from public.test_results where test_id >= 'R-71' or test_id like 'G-1%' order by test_id;

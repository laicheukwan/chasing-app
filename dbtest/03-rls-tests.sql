-- CHASING V0.2 RLS 測試：03 斷言腳本（以 tester 身份執行）
-- 身份：A=11111111… B=22222222… C=33333333…（管理員測試用 app.is_admin='true'）
-- 每項測試一個 DO 區塊，結果寫入 public.test_results（PASS／FAIL＋說明）。
-- 注意：寫入 test_results 本身不受 RLS 限制（測試表，未開 RLS）。

-- ---------- 匿名使用者 ----------
do $$
declare v int;
begin
  perform set_config('app.current_user', '', false);
  perform set_config('app.is_admin', 'false', false);
  select count(*) into v from public.profiles;
  if v >= 3 then insert into public.test_results values ('R-01','PASS','匿名可讀公開 profiles：'||v||' 列');
  else insert into public.test_results values ('R-01','FAIL','匿名讀 profiles 只見 '||v||' 列'); end if;
exception when others then
  insert into public.test_results values ('R-01','FAIL','意外錯誤：'||sqlerrm);
end $$;

do $$
declare v int;
begin
  perform set_config('app.current_user', '', false);
  select count(*) into v from public.user_follows;
  if v = 0 then insert into public.test_results values ('R-02','PASS','匿名讀 user_follows 為空');
  else insert into public.test_results values ('R-02','FAIL','匿名看到 '||v||' 筆 follows'); end if;
exception when others then
  insert into public.test_results values ('R-02','FAIL','意外錯誤：'||sqlerrm);
end $$;

do $$
begin
  perform set_config('app.current_user', '', false);
  begin
    insert into public.user_follows (user_id, star_id) values ('11111111-1111-1111-1111-111111111111', 'IVE');
    insert into public.test_results values ('R-03','FAIL','匿名竟能寫入 follows');
  exception when others then
    insert into public.test_results values ('R-03','PASS','匿名寫入被拒：'||left(sqlerrm, 80));
  end;
exception when others then
  insert into public.test_results values ('R-03','FAIL','意外錯誤：'||sqlerrm);
end $$;

do $$
declare v int;
begin
  perform set_config('app.current_user', '', false);
  select count(*) into v from public.posts where status = 'published' and deleted_at is null;
  if v = 5 then insert into public.test_results values ('R-48','PASS','匿名可讀 5 篇已發布帖子');
  else insert into public.test_results values ('R-48','FAIL','匿名看到已發布帖子 '||v||' 篇，預期 5'); end if;
  select count(*) into v from public.posts where status = 'pending';
  if v = 0 then insert into public.test_results values ('R-49','PASS','匿名看不到待審帖子');
  else insert into public.test_results values ('R-49','FAIL','匿名看到待審帖子 '||v||' 篇'); end if;
exception when others then
  insert into public.test_results values ('R-48','FAIL','意外錯誤：'||sqlerrm);
  insert into public.test_results values ('R-49','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- 跨帳號隔離：B 讀不到 A 的個人資料 ----------
do $$
declare v int;
begin
  perform set_config('app.current_user', '22222222-2222-2222-2222-222222222222', false);
  select count(*) into v from public.user_follows where user_id = '11111111-1111-1111-1111-111111111111';
  if v = 0 then insert into public.test_results values ('R-04','PASS','B 讀不到 A 的 follows');
  else insert into public.test_results values ('R-04','FAIL','B 看到 A 的 follows '||v||' 筆'); end if;
  select count(*) into v from public.user_favorites where user_id = '11111111-1111-1111-1111-111111111111';
  if v = 0 then insert into public.test_results values ('R-05','PASS','B 讀不到 A 的 favorites');
  else insert into public.test_results values ('R-05','FAIL','B 看到 A 的 favorites '||v||' 筆'); end if;
  select count(*) into v from public.user_events where user_id = '11111111-1111-1111-1111-111111111111';
  if v = 0 then insert into public.test_results values ('R-06','PASS','B 讀不到 A 的 user_events');
  else insert into public.test_results values ('R-06','FAIL','B 看到 A 的 user_events '||v||' 筆'); end if;
  select count(*) into v from public.user_preferences where user_id = '11111111-1111-1111-1111-111111111111';
  if v = 0 then insert into public.test_results values ('R-07','PASS','B 讀不到 A 的 preferences');
  else insert into public.test_results values ('R-07','FAIL','B 看到 A 的 preferences '||v||' 筆'); end if;
  select count(*) into v from public.user_fanclubs where user_id = '11111111-1111-1111-1111-111111111111';
  if v = 0 then insert into public.test_results values ('R-08','PASS','B 讀不到 A 的 fanclubs');
  else insert into public.test_results values ('R-08','FAIL','B 看到 A 的 fanclubs '||v||' 筆'); end if;
exception when others then
  insert into public.test_results values ('R-04','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- 敏感欄位：信用分／交易數改不了（S2：明確拒絕，非靜默還原） ----------
do $$
declare v numeric; d int; m text;
begin
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  begin
    update public.profiles set credit_score = 1.0, deals_count = 99 where user_id = '11111111-1111-1111-1111-111111111111';
    insert into public.test_results values ('R-09','FAIL','信用分／交易數改寫竟成功');
  exception when others then
    m := sqlerrm;
    select credit_score, deals_count into v, d from public.profiles where user_id = '11111111-1111-1111-1111-111111111111';
    if v = 4.5 and d = 0 and m not like '%credit_score%' and m not like '%profiles%' then insert into public.test_results values ('R-09','PASS','信用分／交易數改寫被明確拒絕，值維持 4.5／0，訊息無結構資訊');
    else insert into public.test_results values ('R-09','FAIL','拒絕後值或訊息異常：'||v||'／'||d||'／'||left(m, 60)); end if;
  end;
exception when others then
  insert into public.test_results values ('R-09','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- 帖子守衛 ----------
do $$
declare v text; n int;
begin
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  -- R-11：帶 published 新增，S2 應被明確拒絕（不再靜默降為 pending）
  begin
    insert into public.posts (id, author_id, kind, title, status)
    values ('aaaaaaaa-0011-4000-8000-000000000011', '11111111-1111-1111-1111-111111111111', 'free', 'R11 測試帖', 'published');
    insert into public.test_results values ('R-11','FAIL','帶 published 新增竟成功');
  exception when others then
    select count(*) into n from public.posts where id = 'aaaaaaaa-0011-4000-8000-000000000011';
    if n = 0 then insert into public.test_results values ('R-11','PASS','帶 published 新增被明確拒絕，未寫入任何列');
    else insert into public.test_results values ('R-11','FAIL','拒絕後仍寫入 '||n||' 列'); end if;
  end;
  -- R-12：自行把待審帖改為 published，應被拒
  begin
    update public.posts set status = 'published' where id = 'aaaaaaaa-0006-4000-8000-000000000006';
    insert into public.test_results values ('R-12','FAIL','自行發布竟成功');
  exception when others then
    insert into public.test_results values ('R-12','PASS','自行發布被拒：'||left(sqlerrm, 60));
  end;
  -- R-13：B 改 A 的帖子，應 0 列受影響
  perform set_config('app.current_user', '22222222-2222-2222-2222-222222222222', false);
  update public.posts set title = '被 B 改過' where id = 'aaaaaaaa-0001-4000-8000-000000000001';
  get diagnostics n = row_count;
  if n = 0 then insert into public.test_results values ('R-13','PASS','B 改 A 的帖子 0 列受影響');
  else insert into public.test_results values ('R-13','FAIL','B 改了 '||n||' 列'); end if;
  -- R-14：A 轉移 author_id，S2 應被明確拒絕（不再靜默還原）
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  begin
    update public.posts set author_id = '22222222-2222-2222-2222-222222222222' where id = 'aaaaaaaa-0001-4000-8000-000000000001';
    insert into public.test_results values ('R-14','FAIL','author_id 轉移竟成功');
  exception when others then
    select author_id::text into v from public.posts where id = 'aaaaaaaa-0001-4000-8000-000000000001';
    if v = '11111111-1111-1111-1111-111111111111' then insert into public.test_results values ('R-14','PASS','author_id 轉移被明確拒絕，作者維持不變');
    else insert into public.test_results values ('R-14','FAIL','拒絕後作者被改為 '||v); end if;
  end;
exception when others then
  insert into public.test_results values ('R-11','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- 對話守衛：C6（P3 上 C→A 的新申請；P3 已發布、作者 A，
-- C 在 P3 上尚無對話）
-- F-14-PAIR（0013）：C6 原為 B→A 在 P4；C4（B→A 在 P4、accepted→closed）
-- 同日已佔用該情境當日額度（closed 仍計），tester 同日再建即被情境守衛
-- [F14_CTX_DAILY] 擋下，段落無法起手。改為 C→A 在 P3：P3 情境無既有
-- 同對對話，情境守衛放行；斷言本意（申請人自接被拒、帖主接受成功、
-- 非參與者讀／改皆 0 列）不變，只換身份（發起人 C、非參與者 B）。
do $$
declare v text; n int;
begin
  perform set_config('app.current_user', '33333333-3333-3333-3333-333333333333', false);
  insert into public.conversations (id, post_id, initiator_id, owner_id, status)
  values ('bbbbbbbb-0006-4000-8000-000000000006', 'aaaaaaaa-0003-4000-8000-000000000003',
          '33333333-3333-3333-3333-333333333333', '11111111-1111-1111-1111-111111111111', 'pending');
  -- R-15：申請人自己接受，應被拒
  begin
    update public.conversations set status = 'accepted' where id = 'bbbbbbbb-0006-4000-8000-000000000006';
    insert into public.test_results values ('R-15','FAIL','申請人自己接受竟成功');
  exception when others then
    insert into public.test_results values ('R-15','PASS','申請人接受被拒：'||left(sqlerrm, 60));
  end;
  -- R-16：帖主接受，應成功
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  update public.conversations set status = 'accepted' where id = 'bbbbbbbb-0006-4000-8000-000000000006';
  select status into v from public.conversations where id = 'bbbbbbbb-0006-4000-8000-000000000006';
  if v = 'accepted' then insert into public.test_results values ('R-16','PASS','帖主接受成功');
  else insert into public.test_results values ('R-16','FAIL','帖主接受後狀態為 '||v); end if;
  -- R-18：非參與者 B 讀不到
  perform set_config('app.current_user', '22222222-2222-2222-2222-222222222222', false);
  perform set_config('app.is_admin', 'false', false);
  select count(*) into n from public.conversations where id = 'bbbbbbbb-0006-4000-8000-000000000006';
  if n = 0 then insert into public.test_results values ('R-18','PASS','非參與者讀不到對話');
  else insert into public.test_results values ('R-18','FAIL','非參與者看到對話'); end if;
  -- R-19：非參與者改狀態，0 列
  update public.conversations set status = 'closed' where id = 'bbbbbbbb-0006-4000-8000-000000000006';
  get diagnostics n = row_count;
  if n = 0 then insert into public.test_results values ('R-19','PASS','非參與者改狀態 0 列受影響');
  else insert into public.test_results values ('R-19','FAIL','非參與者改了 '||n||' 列'); end if;
exception when others then
  insert into public.test_results values ('R-15','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- M1：直接寫入 accepted 對話（已修復：S2 應明確拒絕；舊靜默降級已移除） ----------
-- F-14-PAIR（0013）：原為 A→B 在 P4；C4 同日已佔用該情境當日額度，情境守衛
-- 會先於狀態守衛擋下，M1 的狀態守衛覆蓋即消失。改為 C→A 在 P1：P1 情境無
-- 既有（C,A）對話，情境守衛放行、狀態守衛拒絕，保留 M1 覆蓋。
do $$
declare v text; t timestamptz;
begin
  perform set_config('app.current_user', '33333333-3333-3333-3333-333333333333', false);
  begin
    insert into public.conversations (id, post_id, initiator_id, owner_id, status, contact_revealed_at)
    values ('bbbbbbbb-0007-4000-8000-000000000007', 'aaaaaaaa-0001-4000-8000-000000000001',
            '33333333-3333-3333-3333-333333333333', '11111111-1111-1111-1111-111111111111', 'accepted', now());
    select status, contact_revealed_at into v, t from public.conversations where id = 'bbbbbbbb-0007-4000-8000-000000000007';
    if v = 'accepted' then
      insert into public.test_results values ('R-20','FAIL','M1 屬實：直接寫入 accepted 成功，contact_revealed_at='||coalesce(t::text,'NULL'));
    else
      insert into public.test_results values ('R-20','PASS','寫入被強制為 '||v);
    end if;
  exception when others then
    insert into public.test_results values ('R-20','PASS','寫入被拒：'||left(sqlerrm, 60));
  end;
exception when others then
  insert into public.test_results values ('R-20','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- M2：改對方訊息內容（預期目前會成功＝漏洞） ----------
do $$
declare v text; s uuid;
begin
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  begin
    update public.messages set body = '被 A 竄改的內容', sender_id = '11111111-1111-1111-1111-111111111111'
    where conversation_id = 'bbbbbbbb-0001-4000-8000-000000000001'
      and sender_id = '22222222-2222-2222-2222-222222222222';
    select body, sender_id::text into v, s from public.messages
    where conversation_id = 'bbbbbbbb-0001-4000-8000-000000000001'
      and client_msg_id = 'm-c1-b1';
    if v = '被 A 竄改的內容' then
      insert into public.test_results values ('R-21','FAIL','M2 屬實：A 改了 B 的訊息 body／sender_id');
    else
      insert into public.test_results values ('R-21','PASS','對方訊息內容未被改動');
    end if;
  exception when others then
    insert into public.test_results values ('R-21','PASS','改寫被拒：'||left(sqlerrm, 60));
  end;
exception when others then
  insert into public.test_results values ('R-21','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- 訊息上限 D003 ----------
do $$
begin
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  -- R-22：C2 已有 A 的 10 條，第 11 條應被拒
  begin
    insert into public.messages (conversation_id, sender_id, body, client_msg_id)
    values ('bbbbbbbb-0002-4000-8000-000000000002', '11111111-1111-1111-1111-111111111111', 'C2 第 11 條', 'm-c2-11');
    insert into public.test_results values ('R-22','FAIL','第 11 條竟寫入成功');
  exception when others then
    insert into public.test_results values ('R-22','PASS','第 11 條被拒：'||left(sqlerrm, 60));
  end;
  -- R-23：B 在 C2 發第 1 條（上限按人計），應成功
  perform set_config('app.current_user', '22222222-2222-2222-2222-222222222222', false);
  begin
    insert into public.messages (conversation_id, sender_id, body, client_msg_id)
    values ('bbbbbbbb-0002-4000-8000-000000000002', '22222222-2222-2222-2222-222222222222', 'B 在 C2 的第 1 條', 'm-c2-b1');
    insert into public.test_results values ('R-23','PASS','B 在 C2 發送成功（上限按人計）');
  exception when others then
    insert into public.test_results values ('R-23','FAIL','B 發送被拒：'||sqlerrm);
  end;
  -- R-24：非參與者 C 在 C1 發送，應被拒
  perform set_config('app.current_user', '33333333-3333-3333-3333-333333333333', false);
  perform set_config('app.is_admin', 'false', false);
  begin
    insert into public.messages (conversation_id, sender_id, body, client_msg_id)
    values ('bbbbbbbb-0001-4000-8000-000000000001', '33333333-3333-3333-3333-333333333333', 'C 亂入', 'm-c1-c1');
    insert into public.test_results values ('R-24','FAIL','非參與者竟能發送');
  exception when others then
    insert into public.test_results values ('R-24','PASS','非參與者發送被拒：'||left(sqlerrm, 60));
  end;
  -- R-25：非參與者 C 讀 C1 訊息，應為空
  declare v int;
  begin
    select count(*) into v from public.messages where conversation_id = 'bbbbbbbb-0001-4000-8000-000000000001';
    if v = 0 then insert into public.test_results values ('R-25','PASS','非參與者讀訊息為空');
    else insert into public.test_results values ('R-25','FAIL','非參與者看到 '||v||' 條訊息'); end if;
  end;
exception when others then
  insert into public.test_results values ('R-22','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- 舉報 ----------
do $$
declare v int;
begin
  -- R-26：B 看不到 A 的舉報
  perform set_config('app.current_user', '22222222-2222-2222-2222-222222222222', false);
  select count(*) into v from public.reports;
  if v = 0 then insert into public.test_results values ('R-26','PASS','B 看不到 A 的舉報');
  else insert into public.test_results values ('R-26','FAIL','B 看到 '||v||' 筆他人舉報'); end if;
  -- R-27：管理員可讀佇列
  perform set_config('app.current_user', '33333333-3333-3333-3333-333333333333', false);
  perform set_config('app.is_admin', 'true', false);
  select count(*) into v from public.reports;
  if v = 1 then insert into public.test_results values ('R-27','PASS','管理員看到舉報佇列 1 筆');
  else insert into public.test_results values ('R-27','FAIL','管理員看到舉報 '||v||' 筆，預期 1'); end if;
  -- R-28：管理員更新狀態，應成功
  begin
    update public.reports set status = 'reviewing' where reporter_id = '11111111-1111-1111-1111-111111111111';
    insert into public.test_results values ('R-28','PASS','管理員更新舉報狀態成功');
  exception when others then
    insert into public.test_results values ('R-28','FAIL','管理員更新被拒：'||sqlerrm);
  end;
  -- R-29：A 更新自己的舉報狀態，應 0 列（無使用者 update policy）
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  perform set_config('app.is_admin', 'false', false);
  declare n int;
  begin
    update public.reports set status = 'dismissed' where reporter_id = '11111111-1111-1111-1111-111111111111';
    get diagnostics n = row_count;
    if n = 0 then insert into public.test_results values ('R-29','PASS','使用者改舉報狀態 0 列受影響');
    else insert into public.test_results values ('R-29','FAIL','使用者改了 '||n||' 列舉報'); end if;
  end;
exception when others then
  insert into public.test_results values ('R-26','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- 領取碼 ----------
do $$
declare v int;
begin
  -- R-30：A 直接寫入領取碼，應被拒
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  begin
    insert into public.claim_codes (post_id, claimer_id, code_hash)
    values ('aaaaaaaa-0001-4000-8000-000000000001', '11111111-1111-1111-1111-111111111111', 'hash-evil');
    insert into public.test_results values ('R-30','FAIL','使用者竟能直接寫入領取碼');
  exception when others then
    insert into public.test_results values ('R-30','PASS','使用者寫入領取碼被拒：'||left(sqlerrm, 60));
  end;
  -- R-31：A 讀自己的碼，應 1 筆
  select count(*) into v from public.claim_codes where claimer_id = '11111111-1111-1111-1111-111111111111';
  if v = 1 then insert into public.test_results values ('R-31','PASS','領取者讀到自己的碼 1 筆');
  else insert into public.test_results values ('R-31','FAIL','領取者看到自己的碼 '||v||' 筆'); end if;
  -- R-32：B（非領取者、非帖主）讀 A 的碼，應 0 筆
  perform set_config('app.current_user', '22222222-2222-2222-2222-222222222222', false);
  select count(*) into v from public.claim_codes;
  if v = 0 then insert into public.test_results values ('R-32','PASS','無關者讀不到領取碼');
  else insert into public.test_results values ('R-32','FAIL','無關者看到領取碼 '||v||' 筆'); end if;
exception when others then
  insert into public.test_results values ('R-30','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- 稽核紀錄 ----------
do $$
declare v int;
begin
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  perform set_config('app.is_admin', 'false', false);
  -- R-33：使用者寫入 audit_log，應被拒
  begin
    insert into public.audit_log (actor_id, action) values ('11111111-1111-1111-1111-111111111111', 'fake');
    insert into public.test_results values ('R-33','FAIL','使用者竟能寫入 audit_log');
  exception when others then
    insert into public.test_results values ('R-33','PASS','使用者寫入 audit_log 被拒：'||left(sqlerrm, 60));
  end;
  -- R-34：使用者讀 audit_log，應為空
  select count(*) into v from public.audit_log;
  if v = 0 then insert into public.test_results values ('R-34','PASS','使用者讀 audit_log 為空');
  else insert into public.test_results values ('R-34','FAIL','使用者看到 audit_log '||v||' 筆'); end if;
  -- R-35：管理員讀 audit_log，應看到 1 筆
  perform set_config('app.current_user', '33333333-3333-3333-3333-333333333333', false);
  perform set_config('app.is_admin', 'true', false);
  select count(*) into v from public.audit_log;
  if v = 1 then insert into public.test_results values ('R-35','PASS','管理員讀到 audit_log 1 筆');
  else insert into public.test_results values ('R-35','FAIL','管理員看到 audit_log '||v||' 筆，預期 1'); end if;
exception when others then
  insert into public.test_results values ('R-33','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- 通知 ----------
do $$
declare v text;
begin
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  perform set_config('app.is_admin', 'false', false);
  -- R-36：標自己的通知已讀，應成功
  begin
    update public.notifications set read_at = now() where user_id = '11111111-1111-1111-1111-111111111111';
    insert into public.test_results values ('R-36','PASS','標記自己的通知已讀成功');
  exception when others then
    insert into public.test_results values ('R-36','FAIL','標記已讀被拒：'||sqlerrm);
  end;
  -- R-37：改 user_id／type，S2 應被明確拒絕（不再靜默還原）
  begin
    update public.notifications set user_id = '22222222-2222-2222-2222-222222222222', type = 'forged'
    where user_id = '11111111-1111-1111-1111-111111111111';
    insert into public.test_results values ('R-37','FAIL','通知 user_id／type 改寫竟成功');
  exception when others then
    select user_id::text || '/' || type into v from public.notifications limit 1;
    if v = '11111111-1111-1111-1111-111111111111/test' then insert into public.test_results values ('R-37','PASS','通知 user_id／type 改寫被明確拒絕，欄位維持不變');
    else insert into public.test_results values ('R-37','FAIL','拒絕後通知欄位被改為 '||v); end if;
  end;
  -- R-38：B 讀不到 A 的通知
  perform set_config('app.current_user', '22222222-2222-2222-2222-222222222222', false);
  declare n int;
  begin
    select count(*) into n from public.notifications;
    if n = 0 then insert into public.test_results values ('R-38','PASS','B 讀不到 A 的通知');
    else insert into public.test_results values ('R-38','FAIL','B 看到通知 '||n||' 筆'); end if;
  end;
exception when others then
  insert into public.test_results values ('R-36','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- 評價 ----------
-- F-09 暫停期（0013＋00b 鏡像）：tester 的 reviews INSERT 已被收回，本段
-- 全部改為暫停期否定測試——寫入須在權限層被拒（42501，訊息含 permission
-- denied），且無列寫入。原預期的覆蓋移交見各項註解（02 §7.1～7.3）。
do $$
declare n int;
begin
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  perform set_config('app.is_admin', 'false', false);
  -- R-50：A 評價 B（C4 已關閉且曾接受）——暫停期否定測試。
  -- 覆蓋移交：原預期「合法評價可寫入」移交 V0.4 驗收；本測試現驗證
  -- 「連合法評價也被權限層拒絕」，即暫停本身的驗收。
  begin
    insert into public.reviews (conversation_id, reviewer_id, reviewee_id, stars, body)
    values ('bbbbbbbb-0004-4000-8000-000000000004', '11111111-1111-1111-1111-111111111111', '22222222-2222-2222-2222-222222222222', 5, '準時面交');
    insert into public.test_results values ('R-50','FAIL','暫停期間合法評價竟寫入成功');
  exception when others then
    if sqlerrm not like '%permission denied%' then
      insert into public.test_results values ('R-50','FAIL','評價被拒但不是權限錯誤：'||left(sqlerrm, 80));
    else
      select count(*) into n from public.reviews
      where conversation_id = 'bbbbbbbb-0004-4000-8000-000000000004'
        and reviewer_id = '11111111-1111-1111-1111-111111111111';
      if n = 0 then insert into public.test_results values ('R-50','PASS','暫停期間合法評價被權限拒絕（42501），未寫入');
      else insert into public.test_results values ('R-50','FAIL','拒絕後仍寫入 '||n||' 列'); end if;
    end if;
  end;
  -- R-51：重複評價同一對話——暫停期改寫：第一筆即被權限拒絕（無第一筆，
  -- 「重複」前提不成立）；唯一約束的覆蓋移交新增的 R-51-SR（10 號檔，
  -- service_role 對照）。
  begin
    insert into public.reviews (conversation_id, reviewer_id, reviewee_id, stars)
    values ('bbbbbbbb-0004-4000-8000-000000000004', '11111111-1111-1111-1111-111111111111', '22222222-2222-2222-2222-222222222222', 4);
    insert into public.test_results values ('R-51','FAIL','暫停期間重複評價竟寫入成功');
  exception when others then
    if sqlerrm not like '%permission denied%' then
      insert into public.test_results values ('R-51','FAIL','評價被拒但不是權限錯誤：'||left(sqlerrm, 80));
    else
      select count(*) into n from public.reviews
      where conversation_id = 'bbbbbbbb-0004-4000-8000-000000000004'
        and reviewer_id = '11111111-1111-1111-1111-111111111111';
      if n = 0 then insert into public.test_results values ('R-51','PASS','第一筆評價即被權限拒絕（42501），未寫入；唯一約束覆蓋由 R-51-SR 承接');
      else insert into public.test_results values ('R-51','FAIL','拒絕後仍寫入 '||n||' 列'); end if;
    end if;
  end;
  -- R-52：A 評價 B（C5 declined→closed，從未接受）——仍被拒，拒絕層級改為
  -- 權限層（原註解「F-09：was_accepted 守衛」已過時）。was_accepted 防線的
  -- 覆蓋由 B07-09c／09d 承接，拒絕層級回到 RLS 的驗證由 V0.4 驗收承接。
  begin
    insert into public.reviews (conversation_id, reviewer_id, reviewee_id, stars)
    values ('bbbbbbbb-0005-4000-8000-000000000005', '11111111-1111-1111-1111-111111111111', '22222222-2222-2222-2222-222222222222', 1);
    insert into public.test_results values ('R-52','FAIL','C5（declined→closed、從未接受）評價竟成功');
  exception when others then
    if sqlerrm not like '%permission denied%' then
      insert into public.test_results values ('R-52','FAIL','評價被拒但不是權限錯誤：'||left(sqlerrm, 80));
    else
      select count(*) into n from public.reviews
      where conversation_id = 'bbbbbbbb-0005-4000-8000-000000000005'
        and reviewer_id = '11111111-1111-1111-1111-111111111111';
      if n = 0 then insert into public.test_results values ('R-52','PASS','C5 未接受對話的評價被權限層拒絕（42501），未寫入');
      else insert into public.test_results values ('R-52','FAIL','拒絕後仍寫入 '||n||' 列'); end if;
    end if;
  end;
  -- R-53：B 評價 A（C4）——暫停期否定測試。覆蓋移交同 R-50。
  perform set_config('app.current_user', '22222222-2222-2222-2222-222222222222', false);
  begin
    insert into public.reviews (conversation_id, reviewer_id, reviewee_id, stars)
    values ('bbbbbbbb-0004-4000-8000-000000000004', '22222222-2222-2222-2222-222222222222', '11111111-1111-1111-1111-111111111111', 5);
    insert into public.test_results values ('R-53','FAIL','暫停期間合法評價竟寫入成功');
  exception when others then
    if sqlerrm not like '%permission denied%' then
      insert into public.test_results values ('R-53','FAIL','評價被拒但不是權限錯誤：'||left(sqlerrm, 80));
    else
      select count(*) into n from public.reviews
      where conversation_id = 'bbbbbbbb-0004-4000-8000-000000000004'
        and reviewer_id = '22222222-2222-2222-2222-222222222222';
      if n = 0 then insert into public.test_results values ('R-53','PASS','暫停期間合法評價被權限拒絕（42501），未寫入');
      else insert into public.test_results values ('R-53','FAIL','拒絕後仍寫入 '||n||' 列'); end if;
    end if;
  end;
  -- R-54：非參與者 C 評價 C4——仍被拒，拒絕層級改為權限層。非參與者拒絕的
  -- RLS 層覆蓋由 V0.4 驗收承接（恢復後須再驗拒絕回到 RLS）。
  perform set_config('app.current_user', '33333333-3333-3333-3333-333333333333', false);
  begin
    insert into public.reviews (conversation_id, reviewer_id, reviewee_id, stars)
    values ('bbbbbbbb-0004-4000-8000-000000000004', '33333333-3333-3333-3333-333333333333', '11111111-1111-1111-1111-111111111111', 1);
    insert into public.test_results values ('R-54','FAIL','非參與者竟能評價');
  exception when others then
    if sqlerrm not like '%permission denied%' then
      insert into public.test_results values ('R-54','FAIL','評價被拒但不是權限錯誤：'||left(sqlerrm, 80));
    else
      select count(*) into n from public.reviews
      where conversation_id = 'bbbbbbbb-0004-4000-8000-000000000004'
        and reviewer_id = '33333333-3333-3333-3333-333333333333';
      if n = 0 then insert into public.test_results values ('R-54','PASS','非參與者評價被權限層拒絕（42501），未寫入');
      else insert into public.test_results values ('R-54','FAIL','拒絕後仍寫入 '||n||' 列'); end if;
    end if;
  end;
exception when others then
  insert into public.test_results values ('R-50','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- Storage 頭像 ----------
do $$
declare v int;
begin
  -- 先由 service_role 在 B 資料夾放一個物件（供 A 越權更新／刪除測試用）
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  perform set_config('app.is_admin', 'false', false);
  -- R-39：A 上傳到自己的資料夾，應成功
  begin
    insert into storage.objects (bucket_id, name, owner)
    values ('avatars', '11111111-1111-1111-1111-111111111111/avatar.jpg', '11111111-1111-1111-1111-111111111111');
    insert into public.test_results values ('R-39','PASS','A 上傳到自己的頭像資料夾成功');
  exception when others then
    insert into public.test_results values ('R-39','FAIL','A 上傳自己資料夾被拒：'||sqlerrm);
  end;
  -- R-40：A 上傳到 B 的資料夾，應被拒
  begin
    insert into storage.objects (bucket_id, name, owner)
    values ('avatars', '22222222-2222-2222-2222-222222222222/evil.jpg', '11111111-1111-1111-1111-111111111111');
    insert into public.test_results values ('R-40','FAIL','A 竟能上傳到 B 的資料夾');
  exception when others then
    insert into public.test_results values ('R-40','PASS','A 上傳到 B 的資料夾被拒：'||left(sqlerrm, 60));
  end;
  -- R-41：B 讀 A 的頭像（公開可讀），應看到
  perform set_config('app.current_user', '22222222-2222-2222-2222-222222222222', false);
  select count(*) into v from storage.objects where bucket_id = 'avatars' and name like '11111111%';
  if v = 1 then insert into public.test_results values ('R-41','PASS','頭像公開可讀（B 看到 A 的頭像）');
  else insert into public.test_results values ('R-41','FAIL','B 看到 A 的頭像 '||v||' 個，預期 1'); end if;
exception when others then
  insert into public.test_results values ('R-39','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- R-42／R-43：A 更新／刪除 B 資料夾物件（B 的物件由 service_role 預先寫入）
-- （在 psql 層面以 service_role 寫入後，再切 tester 身份斷言）

-- ---------- R-42／R-43：A 更新／刪除 B 資料夾物件（B 的物件由 03b 以 service_role 預先寫入） ----------
do $$
declare n int;
begin
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  perform set_config('app.is_admin', 'false', false);
  -- R-42：A 更新 B 的物件，應被拒（policy with check 不符 → 錯誤；或 0 列）
  begin
    update storage.objects set name = '22222222-2222-2222-2222-222222222222/hacked.jpg'
    where bucket_id = 'avatars' and name = '22222222-2222-2222-2222-222222222222/avatar.jpg';
    get diagnostics n = row_count;
    if n = 0 then insert into public.test_results values ('R-42','PASS','A 更新 B 的物件 0 列受影響');
    else insert into public.test_results values ('R-42','FAIL','A 更新了 B 的物件 '||n||' 列'); end if;
  exception when others then
    insert into public.test_results values ('R-42','PASS','A 更新 B 的物件被拒：'||left(sqlerrm, 60));
  end;
  -- R-43：A 刪除 B 的物件，應 0 列或被拒
  begin
    delete from storage.objects where bucket_id = 'avatars' and name = '22222222-2222-2222-2222-222222222222/avatar.jpg';
    get diagnostics n = row_count;
    if n = 0 then insert into public.test_results values ('R-43','PASS','A 刪除 B 的物件 0 列受影響');
    else insert into public.test_results values ('R-43','FAIL','A 刪除了 B 的物件 '||n||' 列'); end if;
  exception when others then
    insert into public.test_results values ('R-43','PASS','A 刪除 B 的物件被拒：'||left(sqlerrm, 60));
  end;
exception when others then
  insert into public.test_results values ('R-42','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- R-44：使用者刪除自己的 preferences 列（S7：現行允許，應改為禁止） ----------
do $$
declare n int;
begin
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  delete from public.user_preferences where user_id = '11111111-1111-1111-1111-111111111111';
  get diagnostics n = row_count;
  if n = 0 then insert into public.test_results values ('R-44','PASS','使用者刪自己的 preferences 列被擋下');
  else insert into public.test_results values ('R-44','FAIL','S7 屬實：使用者刪了自己的 preferences 列（'||n||' 列），handle_new_user 不會重建');
  end if;
exception when others then
  insert into public.test_results values ('R-44','PASS','刪除被拒：'||left(sqlerrm, 60));
end $$;

-- ---------- R-45：A 讀自己的對話清單 ----------
do $$
declare v int;
begin
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  select count(*) into v from public.conversations;
  -- S2 之後 R-20 的 C7 寫入被拒（不再靜默降級），A 只剩 C1–C6 共 6 筆
  if v = 6 then insert into public.test_results values ('R-45','PASS','A 讀到自己的對話 6 筆（C1–C6；C7 因 S2 被拒未建立）');
  else insert into public.test_results values ('R-45','FAIL','A 讀到對話 '||v||' 筆，預期 6'); end if;
exception when others then
  insert into public.test_results values ('R-45','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- R-46：is_admin() 判斷 ----------
do $$
declare v boolean;
begin
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  perform set_config('app.is_admin', 'false', false);
  select public.is_admin() into v;
  if v = false then insert into public.test_results values ('R-46','PASS','一般使用者 is_admin()=false');
  else insert into public.test_results values ('R-46','FAIL','一般使用者 is_admin()='||v); end if;
  perform set_config('app.current_user', '33333333-3333-3333-3333-333333333333', false);
  perform set_config('app.is_admin', 'true', false);
  select public.is_admin() into v;
  if v = true then insert into public.test_results values ('R-46b','PASS','管理員 session is_admin()=true');
  else insert into public.test_results values ('R-46b','FAIL','管理員 session is_admin()='||v); end if;
exception when others then
  insert into public.test_results values ('R-46','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- R-47：S6——declined 昨日→次日重申請應放行（D22／D69 語義更新） ----------
-- 【語義更新 2026-12-04，依據 HQ-PM-D69／D22】舊斷言「declined 未關閉時重申請
-- 被擋」與 D22 直接矛盾，舊結果為 FAIL（舊 FAIL 證據見 dbtest/stage-b/sec10/
-- sec10-driver.log:1844：R-47「被拒後竟能立即重新申請」）。原因：02b 夾具把 C1..C5 的 created_at 全移為
-- 昨日，步驟 6 日計數從未擋住它；0014 庫上唯一擋住它的是 uq_conversations_open
-- 索引，而 M-1（migration 0015）正是把該索引謂詞收窄為 status IN ('pending',
-- 'accepted')、要放行 declined 昨日→次日重申請。D22 明文批准此行為，故改為
-- 斷言重申請成功（新對話建立）；同日限制不變，仍由 S10-G4-02 覆蓋。
-- 夾具：C8 原由 tester 同日建立；C5（B→A 在 P5、declined→closed）同日已佔用
-- 該情境當日額度（closed 仍計），tester 同日再建即被情境守衛 [F14_CTX_DAILY]
-- 擋下，段落無法起手。改為 service_role 以昨日日期建立 C8（夾具回填，情境鍵由
-- 守衛派生為 P5 的情境鍵；service_role 建立寫入 1 列 audit_log，位置在 R-35
-- 之後，不影響其精確計數），再由 A 拒絕（不關閉）。
-- 重申請改為正確的 B→A（原寫 initiator=A／owner=B，owner 非作者、本就被 F-02
-- 擋下，通過原因與 S6 無關）。service_role 路徑下 pending 未結束對話的索引
-- 縱深防禦仍由 B07-14s 覆蓋（與本測試不同路徑）。
\c chasing_test service_role
insert into public.conversations (id, post_id, initiator_id, owner_id, status, created_at)
values ('bbbbbbbb-0008-4000-8000-000000000008', 'aaaaaaaa-0005-4000-8000-000000000005',
        '22222222-2222-2222-2222-222222222222', '11111111-1111-1111-1111-111111111111', 'pending', now() - interval '1 day');
\c chasing_test tester
do $$
declare v_id uuid;
begin
  perform set_config('app.current_user', '22222222-2222-2222-2222-222222222222', false);
  perform set_config('app.is_admin', 'false', false);
  -- A 拒絕 C8（不關閉）
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  update public.conversations set status = 'declined' where id = 'bbbbbbbb-0008-4000-8000-000000000008';
  -- B 再申請同一帖子：C8 為昨日 declined，D22 批准次日重申請，應放行
  perform set_config('app.current_user', '22222222-2222-2222-2222-222222222222', false);
  begin
    insert into public.conversations (post_id, initiator_id, owner_id, status)
    values ('aaaaaaaa-0005-4000-8000-000000000005',
            '22222222-2222-2222-2222-222222222222', '11111111-1111-1111-1111-111111111111', 'pending')
    returning id into v_id;
    insert into public.test_results values ('R-47','PASS','declined 昨日→次日重申請成功（D22／M-1：新對話 '||v_id||'；同日重申請仍由 S10-G4-02 的 [F14_CTX_DAILY] 擋下）');
  exception when others then
    insert into public.test_results values ('R-47','FAIL','declined 昨日→次日重申請仍被擋（'||sqlstate||'）：'||left(sqlerrm, 80));
  end;
exception when others then
  insert into public.test_results values ('R-47','FAIL','意外錯誤：'||sqlerrm);
end $$;

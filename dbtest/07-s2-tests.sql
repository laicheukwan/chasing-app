-- CHASING V0.2 S2 回歸測試：07 斷言腳本（以 tester 身份執行）
-- 對應決策 D014：守衛靜默還原改為明確拒絕。
-- 身份：A=11111111… B=22222222…（與 02a／02b／03 相同）。
-- 每項測試一個 DO 區塊，結果寫入 public.test_results（PASS／FAIL＋說明）。
-- 驗收重點有二：(1) 非法寫入被「明確拒絕」（拋錯），不是靜默不變；
-- (2) 錯誤訊息為通用繁體中文，不含 SQL、資料庫結構、欄位名、表名或敏感資訊。
-- 執行方式：跑完 rebuild.sh（02b 夾具）後，以 tester 執行本檔一次；
-- 未重建就重跑會因固定 UUID 重複而失敗（與 03 相同）。
-- 注意：本檔不覆蓋舊版 03 的 R-09／R-11／R-14／R-37（該四項斷言舊的靜默行為，
-- S2 之後須由協調員更新，見 round3/testplan-S2.md）；service_role 不受限的
-- 對照由既有 R-55（03c-admin-check.sql）覆蓋。

-- ---------- R-56：非法改 credit_score／deals_count 被明確拒絕 ----------
do $$
declare v numeric; d int; m text; bad boolean := false;
begin
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  perform set_config('app.is_admin', 'false', false);
  -- 改 credit_score：應拋錯
  begin
    update public.profiles set credit_score = 1.0 where user_id = '11111111-1111-1111-1111-111111111111';
    insert into public.test_results values ('R-56','FAIL','改 credit_score 竟成功（未被拒絕）');
    return;
  exception when others then
    m := sqlerrm;
    if m ~* 'credit_score|deals_count|profiles|trigger|constraint|relation|column|SQL' then bad := true; end if;
  end;
  -- 改 deals_count：應拋錯
  begin
    update public.profiles set deals_count = 99 where user_id = '11111111-1111-1111-1111-111111111111';
    insert into public.test_results values ('R-56','FAIL','改 deals_count 竟成功（未被拒絕）');
    return;
  exception when others then
    m := m || ' / ' || sqlerrm;
    if sqlerrm ~* 'credit_score|deals_count|profiles|trigger|constraint|relation|column|SQL' then bad := true; end if;
  end;
  -- 值必須維持原值（不是靜默不變，而是寫入根本沒發生）
  select credit_score, deals_count into v, d from public.profiles where user_id = '11111111-1111-1111-1111-111111111111';
  if v = 4.5 and d = 0 and not bad then
    insert into public.test_results values ('R-56','PASS','非法改信用分／交易數被明確拒絕，值維持 4.5／0，錯誤訊息無結構資訊：'||left(m, 60));
  elsif bad then
    insert into public.test_results values ('R-56','FAIL','錯誤訊息含結構資訊：'||left(m, 80));
  else
    insert into public.test_results values ('R-56','FAIL','值被改為 '||v||'／'||d);
  end if;
exception when others then
  insert into public.test_results values ('R-56','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- R-57：合法改個人檔案（bio）仍放行 ----------
do $$
declare v text;
begin
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  update public.profiles set bio = 'S2 對照組' where user_id = '11111111-1111-1111-1111-111111111111';
  select bio into v from public.profiles where user_id = '11111111-1111-1111-1111-111111111111';
  if v = 'S2 對照組' then
    insert into public.test_results values ('R-57','PASS','合法改 bio 成功');
  else
    insert into public.test_results values ('R-57','FAIL','改 bio 後值為 '||coalesce(v, 'NULL'));
  end if;
  -- 還原夾具狀態
  update public.profiles set bio = null where user_id = '11111111-1111-1111-1111-111111111111';
exception when others then
  insert into public.test_results values ('R-57','FAIL','合法改 bio 被拒：'||sqlerrm);
end $$;

-- ---------- R-58：帶 published／rejected 新增帖子被明確拒絕 ----------
do $$
declare n int; m text := ''; bad boolean := false;
begin
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  begin
    insert into public.posts (id, author_id, kind, title, status)
    values ('aaaaaaaa-0020-4000-8000-000000000020', '11111111-1111-1111-1111-111111111111', 'free', 'R58 published 測試帖', 'published');
    insert into public.test_results values ('R-58','FAIL','帶 published 新增竟成功');
    return;
  exception when others then
    m := sqlerrm;
    if sqlerrm ~* 'posts|status|pending|trigger|constraint|relation|column|SQL' then bad := true; end if;
  end;
  begin
    insert into public.posts (id, author_id, kind, title, status)
    values ('aaaaaaaa-0021-4000-8000-000000000021', '11111111-1111-1111-1111-111111111111', 'free', 'R58 rejected 測試帖', 'rejected');
    insert into public.test_results values ('R-58','FAIL','帶 rejected 新增竟成功');
    return;
  exception when others then
    m := m || ' / ' || sqlerrm;
    if sqlerrm ~* 'posts|status|pending|trigger|constraint|relation|column|SQL' then bad := true; end if;
  end;
  select count(*) into n from public.posts where id in
    ('aaaaaaaa-0020-4000-8000-000000000020', 'aaaaaaaa-0021-4000-8000-000000000021');
  if n = 0 and not bad then
    insert into public.test_results values ('R-58','PASS','帶 published／rejected 新增皆被明確拒絕，未寫入任何列，錯誤訊息無結構資訊：'||left(m, 60));
  elsif bad then
    insert into public.test_results values ('R-58','FAIL','錯誤訊息含結構資訊：'||left(m, 80));
  else
    insert into public.test_results values ('R-58','FAIL','非法新增寫入了 '||n||' 列');
  end if;
exception when others then
  insert into public.test_results values ('R-58','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- R-59：帶 pending 新增、預設狀態新增仍放行 ----------
do $$
declare v text;
begin
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  insert into public.posts (id, author_id, kind, title, status)
  values ('aaaaaaaa-0022-4000-8000-000000000022', '11111111-1111-1111-1111-111111111111', 'free', 'R59 pending 測試帖', 'pending');
  insert into public.posts (id, author_id, kind, title)
  values ('aaaaaaaa-0023-4000-8000-000000000023', '11111111-1111-1111-1111-111111111111', 'free', 'R59 預設狀態測試帖');
  select string_agg(status, ',' order by id) into v from public.posts where id in
    ('aaaaaaaa-0022-4000-8000-000000000022', 'aaaaaaaa-0023-4000-8000-000000000023');
  if v = 'pending,pending' then
    insert into public.test_results values ('R-59','PASS','帶 pending 新增與預設狀態新增皆成功，狀態皆為 pending');
  else
    insert into public.test_results values ('R-59','FAIL','新增後狀態為 '||coalesce(v, 'NULL'));
  end if;
exception when others then
  insert into public.test_results values ('R-59','FAIL','合法新增被拒：'||sqlerrm);
end $$;

-- ---------- R-60：轉移 author_id 被明確拒絕 ----------
do $$
declare v text; m text; bad boolean := false;
begin
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  begin
    update public.posts set author_id = '22222222-2222-2222-2222-222222222222'
    where id = 'aaaaaaaa-0006-4000-8000-000000000006';
    insert into public.test_results values ('R-60','FAIL','轉移 author_id 竟成功');
    return;
  exception when others then
    m := sqlerrm;
    if sqlerrm ~* 'author_id|posts|trigger|constraint|relation|column|SQL' then bad := true; end if;
  end;
  select author_id::text into v from public.posts where id = 'aaaaaaaa-0006-4000-8000-000000000006';
  if v = '11111111-1111-1111-1111-111111111111' and not bad then
    insert into public.test_results values ('R-60','PASS','轉移 author_id 被明確拒絕，作者維持不變，錯誤訊息無結構資訊：'||left(m, 60));
  elsif bad then
    insert into public.test_results values ('R-60','FAIL','錯誤訊息含結構資訊：'||left(m, 80));
  else
    insert into public.test_results values ('R-60','FAIL','author_id 被改為 '||v);
  end if;
exception when others then
  insert into public.test_results values ('R-60','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- R-61：作者改自己的帖子標題仍放行 ----------
do $$
declare v text;
begin
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  update public.posts set title = 'R61 對照組標題' where id = 'aaaaaaaa-0006-4000-8000-000000000006';
  select title into v from public.posts where id = 'aaaaaaaa-0006-4000-8000-000000000006';
  if v = 'R61 對照組標題' then
    insert into public.test_results values ('R-61','PASS','作者改自己的帖子標題成功');
  else
    insert into public.test_results values ('R-61','FAIL','改標題後值為 '||coalesce(v, 'NULL'));
  end if;
  -- 還原夾具狀態
  update public.posts set title = 'P6 待審帖' where id = 'aaaaaaaa-0006-4000-8000-000000000006';
exception when others then
  insert into public.test_results values ('R-61','FAIL','作者改自己的標題被拒：'||sqlerrm);
end $$;

-- ---------- R-62：直接寫入 accepted 對話被明確拒絕 ----------
do $$
declare n int; m text; bad boolean := false;
begin
  perform set_config('app.current_user', '44444444-4444-4444-4444-444444444444', false);
  begin
    -- P1 已發布、作者 A：唯一拒絕理由是狀態（守衛先於其他檢查拋錯）
    -- F-14-PAIR（0013）：原為 B→A 在 P4；C4 同日已佔用該情境當日額度，情境
    -- 守衛（字母序先於狀態守衛）會先擋下，狀態守衛覆蓋即消失。改為 D→A
    -- 在 P1：D 與 A 尚無對話（D 僅在 06 有與 B 的對話，06 結束時已清理），
    -- P1 情境無既有（D,A）對話，情境守衛放行、狀態守衛拒絕。
    -- P6 不可用（pending，未發布；F-02 會先於狀態守衛擋下，覆蓋即消失）。
    insert into public.conversations (id, post_id, initiator_id, owner_id, status)
    values ('bbbbbbbb-0020-4000-8000-000000000020', 'aaaaaaaa-0001-4000-8000-000000000001',
            '44444444-4444-4444-4444-444444444444', '11111111-1111-1111-1111-111111111111', 'accepted');
    insert into public.test_results values ('R-62','FAIL','直接寫入 accepted 對話竟成功');
    return;
  exception when others then
    m := sqlerrm;
    if sqlerrm ~* 'conversations|status|pending|trigger|constraint|relation|column|SQL' then bad := true; end if;
  end;
  select count(*) into n from public.conversations where id = 'bbbbbbbb-0020-4000-8000-000000000020';
  if n = 0 and not bad then
    insert into public.test_results values ('R-62','PASS','直接寫入 accepted 對話被明確拒絕，未寫入，錯誤訊息無結構資訊：'||left(m, 60));
  elsif bad then
    insert into public.test_results values ('R-62','FAIL','錯誤訊息含結構資訊：'||left(m, 80));
  else
    insert into public.test_results values ('R-62','FAIL','非法對話寫入了 '||n||' 列');
  end if;
exception when others then
  insert into public.test_results values ('R-62','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- R-63：自行寫入聯絡方式揭露時間被明確拒絕 ----------
do $$
declare n int; m text; bad boolean := false;
begin
  perform set_config('app.current_user', '44444444-4444-4444-4444-444444444444', false);
  begin
    -- P2 已發布、作者 A：唯一拒絕理由是揭露時間（守衛先於其他檢查拋錯）
    -- F-14-PAIR（0013）：原為 B→A 在 P4；同 R-62，改為 D→A 在 P2
    --（情境守衛放行、狀態守衛拒絕，保留揭露時間守衛覆蓋；P6 為 pending 不可用）。
    insert into public.conversations (id, post_id, initiator_id, owner_id, status, contact_revealed_at)
    values ('bbbbbbbb-0021-4000-8000-000000000021', 'aaaaaaaa-0002-4000-8000-000000000002',
            '44444444-4444-4444-4444-444444444444', '11111111-1111-1111-1111-111111111111', 'pending', now());
    insert into public.test_results values ('R-63','FAIL','自行寫入聯絡方式揭露時間竟成功');
    return;
  exception when others then
    m := sqlerrm;
    if sqlerrm ~* 'conversations|contact_revealed_at|trigger|constraint|relation|column|SQL' then bad := true; end if;
  end;
  select count(*) into n from public.conversations where id = 'bbbbbbbb-0021-4000-8000-000000000021';
  if n = 0 and not bad then
    insert into public.test_results values ('R-63','PASS','自行寫入聯絡方式揭露時間被明確拒絕，未寫入，錯誤訊息無結構資訊：'||left(m, 60));
  elsif bad then
    insert into public.test_results values ('R-63','FAIL','錯誤訊息含結構資訊：'||left(m, 80));
  else
    insert into public.test_results values ('R-63','FAIL','非法對話寫入了 '||n||' 列');
  end if;
exception when others then
  insert into public.test_results values ('R-63','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- R-64：正常申請（pending、無揭露時間）仍放行 ----------
-- 申請人 C、帖主 A、帖子 P1（已發布、作者 A；C 在 P1 上尚無對話）
do $$
declare v text; t timestamptz;
begin
  perform set_config('app.current_user', '33333333-3333-3333-3333-333333333333', false);
  insert into public.conversations (id, post_id, initiator_id, owner_id)
  values ('bbbbbbbb-0022-4000-8000-000000000022', 'aaaaaaaa-0001-4000-8000-000000000001',
          '33333333-3333-3333-3333-333333333333', '11111111-1111-1111-1111-111111111111');
  select status, contact_revealed_at into v, t from public.conversations where id = 'bbbbbbbb-0022-4000-8000-000000000022';
  if v = 'pending' and t is null then
    insert into public.test_results values ('R-64','PASS','正常申請成功，狀態 pending、揭露時間為空');
  else
    insert into public.test_results values ('R-64','FAIL','正常申請後狀態為 '||coalesce(v, 'NULL')||'、揭露時間 '||coalesce(t::text, 'NULL'));
  end if;
exception when others then
  insert into public.test_results values ('R-64','FAIL','正常申請被拒：'||sqlerrm);
end $$;

-- ---------- R-65：改動對話關鍵欄位被明確拒絕（含 F-01 完整版：
-- 任一參與方 UPDATE 偽造 contact_revealed_at 皆被明確拒絕、值未寫入） ----------
do $$
declare v text; m text := ''; bad boolean := false; t timestamptz;
begin
  -- 測試對象是 R-64 建立的對話（發起人 C、帖主 A），須以參與者身份操作，
  -- 否則 RLS 會先擋下（0 列、無錯誤），測不到守衛。
  perform set_config('app.current_user', '33333333-3333-3333-3333-333333333333', false);
  -- 改 post_id：應拋錯
  begin
    update public.conversations set post_id = 'aaaaaaaa-0002-4000-8000-000000000002'
    where id = 'bbbbbbbb-0022-4000-8000-000000000022';
    insert into public.test_results values ('R-65','FAIL','改對話 post_id 竟成功');
    return;
  exception when others then
    m := sqlerrm;
    if sqlerrm ~* 'post_id|initiator_id|owner_id|conversations|trigger|constraint|relation|column|SQL' then bad := true; end if;
  end;
  -- 改 initiator_id：應拋錯
  begin
    update public.conversations set initiator_id = '11111111-1111-1111-1111-111111111111'
    where id = 'bbbbbbbb-0022-4000-8000-000000000022';
    insert into public.test_results values ('R-65','FAIL','改對話 initiator_id 竟成功');
    return;
  exception when others then
    m := m || ' / ' || sqlerrm;
    if sqlerrm ~* 'post_id|initiator_id|owner_id|conversations|trigger|constraint|relation|column|SQL' then bad := true; end if;
  end;
  -- F-01：發起人 C 偽造 contact_revealed_at：應拋錯
  begin
    update public.conversations set contact_revealed_at = now()
    where id = 'bbbbbbbb-0022-4000-8000-000000000022';
    insert into public.test_results values ('R-65','FAIL','發起人偽造 contact_revealed_at 竟成功');
    return;
  exception when others then
    m := m || ' / ' || sqlerrm;
    if sqlerrm ~* 'contact_revealed_at|conversations|trigger|constraint|relation|column|SQL' then bad := true; end if;
  end;
  -- F-01：帖主 A 偽造 contact_revealed_at：應拋錯
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  begin
    update public.conversations set contact_revealed_at = now()
    where id = 'bbbbbbbb-0022-4000-8000-000000000022';
    insert into public.test_results values ('R-65','FAIL','帖主偽造 contact_revealed_at 竟成功');
    return;
  exception when others then
    m := m || ' / ' || sqlerrm;
    if sqlerrm ~* 'contact_revealed_at|conversations|trigger|constraint|relation|column|SQL' then bad := true; end if;
  end;
  -- 值必須維持不變，且 contact_revealed_at 仍為 NULL（未寫入）
  select post_id::text || '/' || initiator_id::text || '/' || owner_id::text into v
  from public.conversations where id = 'bbbbbbbb-0022-4000-8000-000000000022';
  select contact_revealed_at into t
  from public.conversations where id = 'bbbbbbbb-0022-4000-8000-000000000022';
  if t is not null then
    insert into public.test_results values ('R-65','FAIL','偽造雖被拒，contact_revealed_at 卻被寫入：'||t::text);
  elsif v = 'aaaaaaaa-0001-4000-8000-000000000001/33333333-3333-3333-3333-333333333333/11111111-1111-1111-1111-111111111111' and not bad then
    insert into public.test_results values ('R-65','PASS','改動對話關鍵欄位被明確拒絕，三欄維持不變；雙方偽造 contact_revealed_at 皆被拒、值仍為 NULL，錯誤訊息無結構資訊：'||left(m, 60));
  elsif bad then
    insert into public.test_results values ('R-65','FAIL','錯誤訊息含結構資訊：'||left(m, 80));
  else
    insert into public.test_results values ('R-65','FAIL','對話關鍵欄位被改為 '||v);
  end if;
exception when others then
  insert into public.test_results values ('R-65','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- R-66：帖子作者接受待審申請仍放行 ----------
do $$
declare v text;
begin
  -- R-64 建立的對話 owner 是 A，由 A 接受
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  update public.conversations set status = 'accepted' where id = 'bbbbbbbb-0022-4000-8000-000000000022';
  select status into v from public.conversations where id = 'bbbbbbbb-0022-4000-8000-000000000022';
  if v = 'accepted' then
    insert into public.test_results values ('R-66','PASS','帖子作者接受申請成功');
  else
    insert into public.test_results values ('R-66','FAIL','接受後狀態為 '||coalesce(v, 'NULL'));
  end if;
exception when others then
  insert into public.test_results values ('R-66','FAIL','帖子作者接受被拒：'||sqlerrm);
end $$;

-- ---------- R-67：非法改通知欄位被明確拒絕 ----------
do $$
declare v text; m text; bad boolean := false;
begin
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  perform set_config('app.is_admin', 'false', false);
  begin
    update public.notifications
    set user_id = '22222222-2222-2222-2222-222222222222', type = 'forged',
        ref_id = 'aaaaaaaa-0002-4000-8000-000000000002'
    where user_id = '11111111-1111-1111-1111-111111111111';
    insert into public.test_results values ('R-67','FAIL','改通知 user_id／type／ref_id 竟成功');
    return;
  exception when others then
    m := sqlerrm;
    if sqlerrm ~* 'user_id|ref_id|notifications|trigger|constraint|relation|column|SQL' then bad := true; end if;
  end;
  select user_id::text || '/' || type || '/' || ref_id::text into v from public.notifications limit 1;
  if v = '11111111-1111-1111-1111-111111111111/test/aaaaaaaa-0001-4000-8000-000000000001' and not bad then
    insert into public.test_results values ('R-67','PASS','非法改通知欄位被明確拒絕，三欄維持不變，錯誤訊息無結構資訊：'||left(m, 60));
  elsif bad then
    insert into public.test_results values ('R-67','FAIL','錯誤訊息含結構資訊：'||left(m, 80));
  else
    insert into public.test_results values ('R-67','FAIL','通知欄位被改為 '||v);
  end if;
exception when others then
  insert into public.test_results values ('R-67','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- R-68：標自己的通知已讀仍放行 ----------
do $$
begin
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  perform set_config('app.is_admin', 'false', false);
  update public.notifications set read_at = now() where user_id = '11111111-1111-1111-1111-111111111111';
  insert into public.test_results values ('R-68','PASS','標記自己的通知已讀成功');
exception when others then
  insert into public.test_results values ('R-68','FAIL','標記已讀被拒：'||sqlerrm);
end $$;

-- ---------- R-69：竄改他人訊息內容被明確拒絕 ----------
do $$
declare v text; s uuid; m text; bad boolean := false;
begin
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  -- A 改 B 在 C1 的訊息（m-c1-b1）：應拋錯
  begin
    update public.messages set body = '被 A 竄改的內容', sender_id = '11111111-1111-1111-1111-111111111111'
    where conversation_id = 'bbbbbbbb-0001-4000-8000-000000000001'
      and sender_id = '22222222-2222-2222-2222-222222222222';
    insert into public.test_results values ('R-69','FAIL','竄改他人訊息竟成功');
    return;
  exception when others then
    m := sqlerrm;
    if sqlerrm ~* 'body|sender_id|conversation_id|client_msg_id|messages|trigger|constraint|relation|column|SQL' then bad := true; end if;
  end;
  select body, sender_id into v, s from public.messages
  where conversation_id = 'bbbbbbbb-0001-4000-8000-000000000001'
    and client_msg_id = 'm-c1-b1';
  if v = 'B 在 C1 的訊息' and s = '22222222-2222-2222-2222-222222222222' and not bad then
    insert into public.test_results values ('R-69','PASS','竄改他人訊息被明確拒絕，內容與發送人維持不變，錯誤訊息無結構資訊：'||left(m, 60));
  elsif bad then
    insert into public.test_results values ('R-69','FAIL','錯誤訊息含結構資訊：'||left(m, 80));
  else
    insert into public.test_results values ('R-69','FAIL','訊息被改為 '||coalesce(v, 'NULL')||'／'||coalesce(s::text, 'NULL'));
  end if;
exception when others then
  insert into public.test_results values ('R-69','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- R-70：標訊息已讀仍放行 ----------
do $$
begin
  perform set_config('app.current_user', '22222222-2222-2222-2222-222222222222', false);
  update public.messages set read_at = now()
  where conversation_id = 'bbbbbbbb-0001-4000-8000-000000000001'
    and client_msg_id = 'm-c1-b1';
  insert into public.test_results values ('R-70','PASS','標記訊息已讀成功');
exception when others then
  insert into public.test_results values ('R-70','FAIL','標記訊息已讀被拒：'||sqlerrm);
end $$;

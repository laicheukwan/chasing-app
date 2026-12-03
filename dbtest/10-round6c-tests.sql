-- CHASING V0.2 第 6 輪第三輪修復回歸測試：10 斷言腳本（V02-SEC-06，F-25）
-- 執行方式：跑完 rebuild-pg17.sh（0001–0008＋02a／02b＋03／03c／05／06／07／08／09）後，
-- 以 tester 身份執行本檔一次；檔案內以 \connect 切換 service_role 做對照。
-- 未重建就重跑會因固定 UUID 重複而失敗（與 03／07／08／09 相同）。
-- 身份：A=11111111… B=22222222… C=33333333…。
-- 每項測試一個 DO 區塊，結果寫入 public.test_results（PASS／FAIL＋說明）。
-- 測試編號：R-91～R-102（F-25：九張表 INSERT 自帶 created_at 強制覆寫為 now()）。
-- 判定標準：存入值須落在 now() 前後容許誤差內（10 分鐘前～1 分鐘後），且不得等於
-- 偽造值；service_role 對照組須原值存入（豁免）。

-- ---------- R-91（F-25）：user_follows INSERT 自帶過去日期 → 被覆寫為 now() ----------
\c chasing_test tester
do $$
declare v_ts timestamptz; t0 timestamptz := now();
begin
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  insert into public.user_follows (user_id, star_id, created_at)
  values ('11111111-1111-1111-1111-111111111111', 'R91-STAR', '2020-01-01 00:00:00+00');
  select created_at into v_ts from public.user_follows
  where user_id = '11111111-1111-1111-1111-111111111111' and star_id = 'R91-STAR';
  if v_ts = '2020-01-01 00:00:00+00' then
    insert into public.test_results values ('R-91','FAIL','user_follows 自帶 2020-01-01 存入未被覆寫');
  elsif v_ts > t0 - interval '10 minutes' and v_ts < t0 + interval '1 minute' then
    insert into public.test_results values ('R-91','PASS','user_follows INSERT 自帶 2020-01-01 已被覆寫為 now()（存入 '||v_ts::text||'）');
  else
    insert into public.test_results values ('R-91','FAIL','user_follows 存入值不在 now() 容許範圍內：'||coalesce(v_ts::text, 'NULL'));
  end if;
exception when others then
  insert into public.test_results values ('R-91','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- R-92（F-25）：user_favorites INSERT 自帶過去日期 → 被覆寫為 now() ----------
do $$
declare v_ts timestamptz; t0 timestamptz := now();
begin
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  insert into public.user_favorites (user_id, event_id, created_at)
  values ('11111111-1111-1111-1111-111111111111', 'r91-event', '2020-01-01 00:00:00+00');
  select created_at into v_ts from public.user_favorites
  where user_id = '11111111-1111-1111-1111-111111111111' and event_id = 'r91-event';
  if v_ts = '2020-01-01 00:00:00+00' then
    insert into public.test_results values ('R-92','FAIL','user_favorites 自帶 2020-01-01 存入未被覆寫');
  elsif v_ts > t0 - interval '10 minutes' and v_ts < t0 + interval '1 minute' then
    insert into public.test_results values ('R-92','PASS','user_favorites INSERT 自帶 2020-01-01 已被覆寫為 now()（存入 '||v_ts::text||'）');
  else
    insert into public.test_results values ('R-92','FAIL','user_favorites 存入值不在 now() 容許範圍內：'||coalesce(v_ts::text, 'NULL'));
  end if;
exception when others then
  insert into public.test_results values ('R-92','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- R-93（F-25）：user_events INSERT 自帶過去日期 → 被覆寫為 now() ----------
do $$
declare v_ts timestamptz; t0 timestamptz := now(); ev_id uuid;
begin
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  insert into public.user_events (user_id, title, created_at)
  values ('11111111-1111-1111-1111-111111111111', 'R93 個人行程', '2020-01-01 00:00:00+00')
  returning id into ev_id;
  select created_at into v_ts from public.user_events where id = ev_id;
  if v_ts = '2020-01-01 00:00:00+00' then
    insert into public.test_results values ('R-93','FAIL','user_events 自帶 2020-01-01 存入未被覆寫');
  elsif v_ts > t0 - interval '10 minutes' and v_ts < t0 + interval '1 minute' then
    insert into public.test_results values ('R-93','PASS','user_events INSERT 自帶 2020-01-01 已被覆寫為 now()（存入 '||v_ts::text||'）');
  else
    insert into public.test_results values ('R-93','FAIL','user_events 存入值不在 now() 容許範圍內：'||coalesce(v_ts::text, 'NULL'));
  end if;
exception when others then
  insert into public.test_results values ('R-93','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- R-94（F-25）：user_fanclubs INSERT 自帶過去日期 → 被覆寫為 now() ----------
do $$
declare v_ts timestamptz; t0 timestamptz := now();
begin
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  insert into public.user_fanclubs (user_id, fanclub_id, created_at)
  values ('11111111-1111-1111-1111-111111111111', 'R91-CLUB', '2020-01-01 00:00:00+00');
  select created_at into v_ts from public.user_fanclubs
  where user_id = '11111111-1111-1111-1111-111111111111' and fanclub_id = 'R91-CLUB';
  if v_ts = '2020-01-01 00:00:00+00' then
    insert into public.test_results values ('R-94','FAIL','user_fanclubs 自帶 2020-01-01 存入未被覆寫');
  elsif v_ts > t0 - interval '10 minutes' and v_ts < t0 + interval '1 minute' then
    insert into public.test_results values ('R-94','PASS','user_fanclubs INSERT 自帶 2020-01-01 已被覆寫為 now()（存入 '||v_ts::text||'）');
  else
    insert into public.test_results values ('R-94','FAIL','user_fanclubs 存入值不在 now() 容許範圍內：'||coalesce(v_ts::text, 'NULL'));
  end if;
exception when others then
  insert into public.test_results values ('R-94','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- R-95（F-25）：posts INSERT 自帶過去日期 → 被覆寫為 now() ----------
do $$
declare v_ts timestamptz; t0 timestamptz := now();
begin
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  insert into public.posts (id, author_id, kind, title, body, created_at)
  values ('aaaaaaaa-0091-4000-8000-000000000091', '11111111-1111-1111-1111-111111111111', 'free', 'R95 過去日期帖', '內文', '2020-01-01 00:00:00+00');
  select created_at into v_ts from public.posts where id = 'aaaaaaaa-0091-4000-8000-000000000091';
  if v_ts = '2020-01-01 00:00:00+00' then
    insert into public.test_results values ('R-95','FAIL','posts 自帶 2020-01-01 存入未被覆寫');
  elsif v_ts > t0 - interval '10 minutes' and v_ts < t0 + interval '1 minute' then
    insert into public.test_results values ('R-95','PASS','posts INSERT 自帶 2020-01-01 已被覆寫為 now()（存入 '||v_ts::text||'）');
  else
    insert into public.test_results values ('R-95','FAIL','posts 存入值不在 now() 容許範圍內：'||coalesce(v_ts::text, 'NULL'));
  end if;
exception when others then
  insert into public.test_results values ('R-95','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- R-96（F-25）：conversations INSERT 自帶過去日期 → 被覆寫為 now() ----------
-- D 對 P1 帖（已發布、作者 A）向 A 申請；D 與 A 尚無對話（D 僅在 06 有與 B
-- 的對話，06 結束時已清理），P1 情境無既有（D,A）對話，情境守衛放行。
-- F-14-PAIR（0013）：原用 0034（C→A）；0033（C→A 在 0034、已關閉）同日
-- 已佔用該情境當日額度，情境守衛會先於覆寫觸發器擋下，F-25 覆蓋即消失。
-- P6 不可用（pending，未發布；F-02 會先擋下）。
-- 注意：B 在 P1–P5 皆已有未關閉對話（C1／C2／C3／C6／C8），不可再用 B 申請。
do $$
declare v_ts timestamptz; t0 timestamptz := now();
begin
  perform set_config('app.current_user', '44444444-4444-4444-4444-444444444444', false);
  insert into public.conversations (id, post_id, initiator_id, owner_id, created_at)
  values ('bbbbbbbb-0091-4000-8000-000000000091', 'aaaaaaaa-0001-4000-8000-000000000001',
          '44444444-4444-4444-4444-444444444444', '11111111-1111-1111-1111-111111111111', '2020-01-01 00:00:00+00');
  select created_at into v_ts from public.conversations where id = 'bbbbbbbb-0091-4000-8000-000000000091';
  if v_ts = '2020-01-01 00:00:00+00' then
    insert into public.test_results values ('R-96','FAIL','conversations 自帶 2020-01-01 存入未被覆寫');
  elsif v_ts > t0 - interval '10 minutes' and v_ts < t0 + interval '1 minute' then
    insert into public.test_results values ('R-96','PASS','conversations INSERT 自帶 2020-01-01 已被覆寫為 now()（存入 '||v_ts::text||'）');
  else
    insert into public.test_results values ('R-96','FAIL','conversations 存入值不在 now() 容許範圍內：'||coalesce(v_ts::text, 'NULL'));
  end if;
exception when others then
  insert into public.test_results values ('R-96','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- R-97（F-25）：messages INSERT 自帶過去日期 → 被覆寫為 now() ----------
-- A 在 C1（accepted）發送；A 在 C1 迄今 3 條（夾具 1、R-76 1、G-13 1），未達 10 條上限。
do $$
declare v_ts timestamptz; t0 timestamptz := now();
begin
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  insert into public.messages (conversation_id, sender_id, body, client_msg_id, created_at)
  values ('bbbbbbbb-0001-4000-8000-000000000001', '11111111-1111-1111-1111-111111111111', 'R97 過去日期訊息', 'm-r97-a1', '2020-01-01 00:00:00+00');
  select created_at into v_ts from public.messages where client_msg_id = 'm-r97-a1';
  if v_ts = '2020-01-01 00:00:00+00' then
    insert into public.test_results values ('R-97','FAIL','messages 自帶 2020-01-01 存入未被覆寫');
  elsif v_ts > t0 - interval '10 minutes' and v_ts < t0 + interval '1 minute' then
    insert into public.test_results values ('R-97','PASS','messages INSERT 自帶 2020-01-01 已被覆寫為 now()（存入 '||v_ts::text||'）');
  else
    insert into public.test_results values ('R-97','FAIL','messages 存入值不在 now() 容許範圍內：'||coalesce(v_ts::text, 'NULL'));
  end if;
exception when others then
  insert into public.test_results values ('R-97','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- R-98（F-25）：reports INSERT 自帶過去日期 → 被覆寫為 now() ----------
do $$
declare v_ts timestamptz; t0 timestamptz := now();
begin
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  insert into public.reports (reporter_id, target_user_id, type, detail, created_at)
  values ('11111111-1111-1111-1111-111111111111', '22222222-2222-2222-2222-222222222222', 'test', 'R98 過去日期舉報', '2020-01-01 00:00:00+00');
  select created_at into v_ts from public.reports where detail = 'R98 過去日期舉報';
  if v_ts = '2020-01-01 00:00:00+00' then
    insert into public.test_results values ('R-98','FAIL','reports 自帶 2020-01-01 存入未被覆寫');
  elsif v_ts > t0 - interval '10 minutes' and v_ts < t0 + interval '1 minute' then
    insert into public.test_results values ('R-98','PASS','reports INSERT 自帶 2020-01-01 已被覆寫為 now()（存入 '||v_ts::text||'）');
  else
    insert into public.test_results values ('R-98','FAIL','reports 存入值不在 now() 容許範圍內：'||coalesce(v_ts::text, 'NULL'));
  end if;
exception when others then
  insert into public.test_results values ('R-98','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- R-99（F-25）：reviews INSERT 自帶過去日期 → 被覆寫為 now() ----------
-- 暫停期否定測試（F-09，0013）：tester 的 reviews INSERT 已被收回，寫入須在
-- 權限層被拒（42501，訊息含 permission denied），且無列寫入。F-25 reviews
-- 覆寫覆蓋於暫停期無法以 tester 驗證（無角色可寫入），移交 V0.4 重新開放驗收。
-- 對話 0096 仍須建立（D→A 在 P2，接受→關閉；D 與 A 尚無對話，P2 情境無既有
-- （D,A）對話，情境守衛放行）：16 的 B07-09b 反向探針參照此對話。
-- F-14-PAIR（0013）：原用 0034（B→A）；0040（B→A 在 0034、已關閉）同日
-- 已佔用該情境當日額度，情境守衛會先擋下；P6 不可用（pending，未發布）。
do $$
declare v_ts timestamptz; t0 timestamptz := now(); n int;
begin
  perform set_config('app.current_user', '44444444-4444-4444-4444-444444444444', false);
  insert into public.conversations (id, post_id, initiator_id, owner_id)
  values ('bbbbbbbb-0096-4000-8000-000000000096', 'aaaaaaaa-0002-4000-8000-000000000002',
          '44444444-4444-4444-4444-444444444444', '11111111-1111-1111-1111-111111111111');
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  update public.conversations set status = 'accepted' where id = 'bbbbbbbb-0096-4000-8000-000000000096';
  update public.conversations set status = 'closed' where id = 'bbbbbbbb-0096-4000-8000-000000000096';
  begin
    insert into public.reviews (conversation_id, reviewer_id, reviewee_id, stars, body, created_at)
    values ('bbbbbbbb-0096-4000-8000-000000000096', '11111111-1111-1111-1111-111111111111', '44444444-4444-4444-4444-444444444444', 5, 'R99 過去日期評價', '2020-01-01 00:00:00+00');
    insert into public.test_results values ('R-99','FAIL','暫停期間評價竟寫入成功');
    return;
  exception when others then
    if sqlerrm not like '%permission denied%' and sqlerrm not like '%insufficient_privilege%' then
      insert into public.test_results values ('R-99','FAIL','評價被拒但不是權限錯誤：'||left(sqlerrm, 80));
      return;
    end if;
  end;
  select count(*) into n from public.reviews
  where conversation_id = 'bbbbbbbb-0096-4000-8000-000000000096'
    and reviewer_id = '11111111-1111-1111-1111-111111111111';
  if n = 0 then
    insert into public.test_results values ('R-99','PASS','暫停期間評價被權限層拒絕（42501），未寫入（F-25 reviews 覆寫覆蓋移交 V0.4 重新開放驗收）');
  else
    insert into public.test_results values ('R-99','FAIL','拒絕後評價寫入了 '||n||' 列');
  end if;
exception when others then
  insert into public.test_results values ('R-99','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- R-100（F-25）：posts INSERT 自帶未來日期 → 同樣被覆寫為 now() ----------
-- 未來日期是 F-25 最危險的分支：經管理員發布後即永久置頂。
do $$
declare v_ts timestamptz; t0 timestamptz := now();
begin
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  insert into public.posts (id, author_id, kind, title, body, created_at)
  values ('aaaaaaaa-0092-4000-8000-000000000092', '11111111-1111-1111-1111-111111111111', 'free', 'R100 未來日期帖', '內文', '2030-06-01 00:00:00+00');
  select created_at into v_ts from public.posts where id = 'aaaaaaaa-0092-4000-8000-000000000092';
  if v_ts = '2030-06-01 00:00:00+00' then
    insert into public.test_results values ('R-100','FAIL','posts 自帶 2030-06-01 存入未被覆寫（未來日期可置頂）');
  elsif v_ts > t0 - interval '10 minutes' and v_ts < t0 + interval '1 minute' then
    insert into public.test_results values ('R-100','PASS','posts INSERT 自帶未來日期 2030-06-01 已被覆寫為 now()（存入 '||v_ts::text||'）');
  else
    insert into public.test_results values ('R-100','FAIL','posts 存入值不在 now() 容許範圍內：'||coalesce(v_ts::text, 'NULL'));
  end if;
exception when others then
  insert into public.test_results values ('R-100','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- R-101（F-25 對照）：service_role 帶值 INSERT 九張表皆不受限 ----------
\c chasing_test service_role
do $$
declare bad text := '';
  v1 timestamptz; v2 timestamptz; v3 timestamptz; v4 timestamptz; v5 timestamptz;
  v6 timestamptz; v7 timestamptz; v8 timestamptz; v9 timestamptz;
  target timestamptz := '2020-01-01 00:00:00+00';
begin
  -- 九張表皆以 service_role 自帶 2020-01-01 寫入（豁免：夾具／管理匯入保留控制權）。
  -- 對話用 P5（已發布、作者 A；C 在 P5 的舊對話 0032 已關閉，且 C6 已佔用 P3
  --（accepted 未關閉），舊 per-post 未結束唯一索引會擋下同帖同對的第二條未結束
  -- 對話，故不用 P3）；評價用 A 評 C（0032 已關閉，A 為 owner、C 為 initiator，
  -- 0032 尚無任何評價）；訊息用 C1 的 A（未滿 10 條）。
  insert into public.user_follows (user_id, star_id, created_at)
  values ('11111111-1111-1111-1111-111111111111', 'R101-STAR', target);
  insert into public.user_favorites (user_id, event_id, created_at)
  values ('11111111-1111-1111-1111-111111111111', 'r101-event', target);
  insert into public.user_events (user_id, title, created_at)
  values ('11111111-1111-1111-1111-111111111111', 'R101 個人行程', target);
  insert into public.user_fanclubs (user_id, fanclub_id, created_at)
  values ('11111111-1111-1111-1111-111111111111', 'R101-CLUB', target);
  insert into public.posts (id, author_id, kind, title, body, status, created_at)
  values ('aaaaaaaa-0093-4000-8000-000000000093', '11111111-1111-1111-1111-111111111111', 'free', 'R101 service_role 帖', '內文', 'published', target);
  insert into public.conversations (id, post_id, initiator_id, owner_id, created_at)
  values ('bbbbbbbb-0093-4000-8000-000000000093', 'aaaaaaaa-0005-4000-8000-000000000005',
          '33333333-3333-3333-3333-333333333333', '11111111-1111-1111-1111-111111111111', target);
  insert into public.messages (conversation_id, sender_id, body, client_msg_id, created_at)
  values ('bbbbbbbb-0001-4000-8000-000000000001', '11111111-1111-1111-1111-111111111111', 'R101 service_role 訊息', 'm-r101-sr', target);
  insert into public.reports (reporter_id, target_user_id, type, detail, created_at)
  values ('11111111-1111-1111-1111-111111111111', '22222222-2222-2222-2222-222222222222', 'test', 'R101 service_role 舉報', target);
  insert into public.reviews (conversation_id, reviewer_id, reviewee_id, stars, body, created_at)
  values ('bbbbbbbb-0032-4000-8000-000000000032', '11111111-1111-1111-1111-111111111111', '33333333-3333-3333-3333-333333333333', 5, 'R101 service_role 評價', target);
  -- 九處皆須原值存入
  select created_at into v1 from public.user_follows where user_id = '11111111-1111-1111-1111-111111111111' and star_id = 'R101-STAR';
  select created_at into v2 from public.user_favorites where user_id = '11111111-1111-1111-1111-111111111111' and event_id = 'r101-event';
  select created_at into v3 from public.user_events where user_id = '11111111-1111-1111-1111-111111111111' and title = 'R101 個人行程';
  select created_at into v4 from public.user_fanclubs where user_id = '11111111-1111-1111-1111-111111111111' and fanclub_id = 'R101-CLUB';
  select created_at into v5 from public.posts where id = 'aaaaaaaa-0093-4000-8000-000000000093';
  select created_at into v6 from public.conversations where id = 'bbbbbbbb-0093-4000-8000-000000000093';
  select created_at into v7 from public.messages where client_msg_id = 'm-r101-sr';
  select created_at into v8 from public.reports where detail = 'R101 service_role 舉報';
  select created_at into v9 from public.reviews where conversation_id = 'bbbbbbbb-0032-4000-8000-000000000032' and reviewer_id = '11111111-1111-1111-1111-111111111111';
  if v1 <> target then bad := bad || 'follows='||coalesce(v1::text, 'NULL')||'；'; end if;
  if v2 <> target then bad := bad || 'favorites='||coalesce(v2::text, 'NULL')||'；'; end if;
  if v3 <> target then bad := bad || 'user_events='||coalesce(v3::text, 'NULL')||'；'; end if;
  if v4 <> target then bad := bad || 'fanclubs='||coalesce(v4::text, 'NULL')||'；'; end if;
  if v5 <> target then bad := bad || 'posts='||coalesce(v5::text, 'NULL')||'；'; end if;
  if v6 <> target then bad := bad || 'conversations='||coalesce(v6::text, 'NULL')||'；'; end if;
  if v7 <> target then bad := bad || 'messages='||coalesce(v7::text, 'NULL')||'；'; end if;
  if v8 <> target then bad := bad || 'reports='||coalesce(v8::text, 'NULL')||'；'; end if;
  if v9 <> target then bad := bad || 'reviews='||coalesce(v9::text, 'NULL')||'；'; end if;
  if bad = '' then
    insert into public.test_results values ('R-101','PASS','service_role 帶值 INSERT 九張表皆原值存入（2020-01-01），豁免生效');
  else
    insert into public.test_results values ('R-101','FAIL','service_role 對照組有表被覆寫：'||bad);
  end if;
exception when others then
  insert into public.test_results values ('R-101','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- R-51-SR（F-09 對照）：service_role 重複評價同一對話 → 唯一約束 23505 ----------
-- 03 的 R-51 已改為暫停期否定測試（第一筆即被權限拒絕）；唯一約束的覆蓋由
-- 本段承接。重用 R-101 的 0032／A 評 C 列：再寫一列相同的
-- （conversation_id，reviewer_id）→ 唯一約束違反；隨後查核列數仍為 1
--（R-101 的原列保留，供 16 的 B07-09b 反向探針參照）。
do $$
declare n int;
begin
  begin
    insert into public.reviews (conversation_id, reviewer_id, reviewee_id, stars, body)
    values ('bbbbbbbb-0032-4000-8000-000000000032', '11111111-1111-1111-1111-111111111111', '33333333-3333-3333-3333-333333333333', 4, 'R51-SR 重複評價');
    insert into public.test_results values ('R-51-SR','FAIL','service_role 重複評價同一對話竟成功');
    return;
  exception when others then
    if sqlerrm not like '%duplicate key%' and sqlerrm not like '%unique%' then
      insert into public.test_results values ('R-51-SR','FAIL','重複評價被拒但不是唯一約束錯誤：'||left(sqlerrm, 80));
      return;
    end if;
  end;
  select count(*) into n from public.reviews
  where conversation_id = 'bbbbbbbb-0032-4000-8000-000000000032'
    and reviewer_id = '11111111-1111-1111-1111-111111111111';
  if n = 1 then
    insert into public.test_results values ('R-51-SR','PASS','service_role 重複評價被唯一約束拒絕（23505），列數仍為 1');
  else
    insert into public.test_results values ('R-51-SR','FAIL','拒絕後列數為 '||n||'，預期 1');
  end if;
exception when others then
  insert into public.test_results values ('R-51-SR','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- R-102（F-25）：正常不帶 created_at 的 INSERT 八張表皆不受影響 ----------
-- 對話用 C 對 R-101 的已發布帖 0093（作者 A；C 在 0093 上尚無對話）。
-- F-14-PAIR（0013）：原用 P5；0032（C→A 在 P5、已關閉）同日已佔用該情境
-- 當日額度，情境守衛會先擋下；改為 0093（情境無既有（C,A）對話）。
-- 評價改為暫停期否定測試（F-09，0013）：寫入須在權限層被拒（42501），且無列
-- 寫入；獨立 BEGIN／EXCEPTION 子區塊，42501 不得中止整個 DO 區塊。
-- 評價用 C 評 A（0094 為本測試內新建對話：C 申請→A 接受→C 關閉，C 尚未在 0094 評價；
-- R-101 用的是同一對話的 A 評 C，reviewer 不同、不衝突）。
--（2026-12-02 階段 B 合併更新：舊版在 0032（R-84 建立、從未接受）上評價，
-- F-09 收緊後該評價被拒；改為接受→關閉本測試的 0094 對話再評價）
\c chasing_test tester
do $$
declare bad text := '';
  v1 timestamptz; v2 timestamptz; v3 timestamptz; v4 timestamptz; v5 timestamptz;
  v6 timestamptz; v7 timestamptz; v8 timestamptz;
  t0 timestamptz := now();
  ev_id uuid; n int;
begin
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  insert into public.user_follows (user_id, star_id) values ('11111111-1111-1111-1111-111111111111', 'R102-STAR');
  insert into public.user_favorites (user_id, event_id) values ('11111111-1111-1111-1111-111111111111', 'r102-event');
  insert into public.user_events (user_id, title) values ('11111111-1111-1111-1111-111111111111', 'R102 個人行程') returning id into ev_id;
  insert into public.user_fanclubs (user_id, fanclub_id) values ('11111111-1111-1111-1111-111111111111', 'R102-CLUB');
  insert into public.posts (id, author_id, kind, title, body)
  values ('aaaaaaaa-0094-4000-8000-000000000094', '11111111-1111-1111-1111-111111111111', 'free', 'R102 正常帖', '內文');
  perform set_config('app.current_user', '33333333-3333-3333-3333-333333333333', false);
  insert into public.conversations (id, post_id, initiator_id, owner_id)
  values ('bbbbbbbb-0094-4000-8000-000000000094', 'aaaaaaaa-0093-4000-8000-000000000093',
          '33333333-3333-3333-3333-333333333333', '11111111-1111-1111-1111-111111111111');
  -- 接受→關閉 0094（F-09：評價須 was_accepted；R-84 的 0032 從未接受，不可用）
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  update public.conversations set status = 'accepted' where id = 'bbbbbbbb-0094-4000-8000-000000000094';
  perform set_config('app.current_user', '33333333-3333-3333-3333-333333333333', false);
  update public.conversations set status = 'closed' where id = 'bbbbbbbb-0094-4000-8000-000000000094';
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  insert into public.messages (conversation_id, sender_id, body, client_msg_id)
  values ('bbbbbbbb-0001-4000-8000-000000000001', '11111111-1111-1111-1111-111111111111', 'R102 正常訊息', 'm-r102-a1');
  insert into public.reports (reporter_id, target_user_id, type, detail)
  values ('11111111-1111-1111-1111-111111111111', '22222222-2222-2222-2222-222222222222', 'test', 'R102 正常舉報');
  perform set_config('app.current_user', '33333333-3333-3333-3333-333333333333', false);
  -- 評價段改為暫停期否定測試（F-09，0013）：寫入須在權限層被拒（42501），
  -- 且無列寫入；獨立子區塊，42501 不得中止整個 DO 區塊。
  begin
    insert into public.reviews (conversation_id, reviewer_id, reviewee_id, stars, body)
    values ('bbbbbbbb-0094-4000-8000-000000000094', '33333333-3333-3333-3333-333333333333', '11111111-1111-1111-1111-111111111111', 5, 'R102 正常評價');
    bad := bad || 'reviews 暫停期間竟寫入成功；';
  exception when others then
    if sqlerrm not like '%permission denied%' and sqlerrm not like '%insufficient_privilege%' then
      bad := bad || 'reviews 被拒但不是權限錯誤：'||left(sqlerrm, 60)||'；';
    end if;
  end;
  select count(*) into n from public.reviews
  where conversation_id = 'bbbbbbbb-0094-4000-8000-000000000094'
    and reviewer_id = '33333333-3333-3333-3333-333333333333';
  if n <> 0 then bad := bad || 'reviews 拒絕後仍寫入 '||n||' 列；'; end if;
  -- 八處皆須為 now() 前後容許誤差內（預設值路徑，與覆寫結果一致）
  -- 注意：驗證查詢前須把 app.current_user 切回 A——行皆屬 A 所有（follows／
  -- favorites／user_events／fanclubs／posts／messages／reports），以 C 身份
  -- 查會被 RLS 藏起而誤判 NULL（與 09 的 G-16 補充驗證同一教訓）。
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  select created_at into v1 from public.user_follows where user_id = '11111111-1111-1111-1111-111111111111' and star_id = 'R102-STAR';
  select created_at into v2 from public.user_favorites where user_id = '11111111-1111-1111-1111-111111111111' and event_id = 'r102-event';
  select created_at into v3 from public.user_events where id = ev_id;
  select created_at into v4 from public.user_fanclubs where user_id = '11111111-1111-1111-1111-111111111111' and fanclub_id = 'R102-CLUB';
  select created_at into v5 from public.posts where id = 'aaaaaaaa-0094-4000-8000-000000000094';
  select created_at into v6 from public.conversations where id = 'bbbbbbbb-0094-4000-8000-000000000094';
  select created_at into v7 from public.messages where client_msg_id = 'm-r102-a1';
  select created_at into v8 from public.reports where detail = 'R102 正常舉報';
  if v1 is null or not (v1 > t0 - interval '10 minutes' and v1 < t0 + interval '1 minute') then bad := bad || 'follows='||coalesce(v1::text, 'NULL')||'；'; end if;
  if v2 is null or not (v2 > t0 - interval '10 minutes' and v2 < t0 + interval '1 minute') then bad := bad || 'favorites='||coalesce(v2::text, 'NULL')||'；'; end if;
  if v3 is null or not (v3 > t0 - interval '10 minutes' and v3 < t0 + interval '1 minute') then bad := bad || 'user_events='||coalesce(v3::text, 'NULL')||'；'; end if;
  if v4 is null or not (v4 > t0 - interval '10 minutes' and v4 < t0 + interval '1 minute') then bad := bad || 'fanclubs='||coalesce(v4::text, 'NULL')||'；'; end if;
  if v5 is null or not (v5 > t0 - interval '10 minutes' and v5 < t0 + interval '1 minute') then bad := bad || 'posts='||coalesce(v5::text, 'NULL')||'；'; end if;
  if v6 is null or not (v6 > t0 - interval '10 minutes' and v6 < t0 + interval '1 minute') then bad := bad || 'conversations='||coalesce(v6::text, 'NULL')||'；'; end if;
  if v7 is null or not (v7 > t0 - interval '10 minutes' and v7 < t0 + interval '1 minute') then bad := bad || 'messages='||coalesce(v7::text, 'NULL')||'；'; end if;
  if v8 is null or not (v8 > t0 - interval '10 minutes' and v8 < t0 + interval '1 minute') then bad := bad || 'reports='||coalesce(v8::text, 'NULL')||'；'; end if;
  if bad = '' then
    insert into public.test_results values ('R-102','PASS','正常不帶 created_at 的 INSERT 八張表皆寫入成功，created_at 皆為 now() 前後容許誤差內；reviews 寫入被權限層拒絕（42501），未寫入');
  else
    insert into public.test_results values ('R-102','FAIL','正常寫入有表異常：'||bad);
  end if;
exception when others then
  insert into public.test_results values ('R-102','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- 10 測試結果 ----------
select test_id, status, detail from public.test_results where test_id in
  ('R-51-SR','R-91','R-92','R-93','R-94','R-95','R-96','R-97','R-98','R-99','R-100','R-101','R-102') order by test_id;

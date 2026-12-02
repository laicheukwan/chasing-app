-- CHASING V0.2 第 6 輪第二輪修復回歸測試：09 斷言腳本（V02-SEC-06，F-21～F-24、N-01、N-02）
-- 執行方式：跑完 rebuild-pg17.sh（0001–0008＋02a／02b＋03／03c／05／06／07／08）後，
-- 以 tester 身份執行本檔一次；檔案內以 \connect 切換 service_role／
-- authenticated／anon 做對照。未重建就重跑會因固定 UUID 重複而失敗（與 03／07／08 相同）。
-- 身份：A=11111111… B=22222222… C=33333333…。
-- 每項測試一個 DO 區塊，結果寫入 public.test_results（PASS／FAIL＋說明）。
-- 測試編號：R-86～R-90（F-21／F-22／F-23／N-01）、G-15（N-02）、G-16（F-24，已知限制）。
-- 注意：守衛拋錯的案例檢查錯誤訊息不含表名／欄位名（D014）；政策層／權限層
-- 拒絕的案例（G-15／G-16）只斷言被拒為 42501 權限錯誤。

-- ---------- R-86 前置：service_role 建立三篇已發布測試帖（作者 A） ----------
\c chasing_test service_role
-- R86-A：改內容＋下架 → pending；再取消下架 → 仍 pending
-- R86-B：純下架 → 仍 published；恢復顯示（無內容改動）→ pending（縱深防禦）
-- R86-C：單步改內容 → pending（原 R-77 行為）
insert into public.posts (id, author_id, kind, title, body, status) values
  ('aaaaaaaa-0095-4000-8000-000000000095', '11111111-1111-1111-1111-111111111111', 'free', 'R86-A 帖', '原始已審核內文', 'published'),
  ('aaaaaaaa-0096-4000-8000-000000000096', '11111111-1111-1111-1111-111111111111', 'free', 'R86-B 帖', '原始已審核內文', 'published'),
  ('aaaaaaaa-0097-4000-8000-000000000097', '11111111-1111-1111-1111-111111111111', 'free', 'R86-C 帖', '原始已審核內文', 'published');

\c chasing_test tester

-- ---------- R-86（F-21）：兩步繞過已封死；純下架不轉 pending；恢復顯示須重審 ----------
do $$
declare s text; b text; d timestamptz; n int;
begin
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  -- (1) 帖 A：改內容＋設 deleted_at（舊繞過第一步）→ 必須轉 pending
  update public.posts set body = '全新未審核內容', deleted_at = now()
  where id = 'aaaaaaaa-0095-4000-8000-000000000095';
  select status, body, deleted_at into s, b, d from public.posts where id = 'aaaaaaaa-0095-4000-8000-000000000095';
  if not (s = 'pending' and b = '全新未審核內容' and d is not null) then
    insert into public.test_results values ('R-86','FAIL','改內容＋下架後狀態／內文／deleted_at 為 '||coalesce(s, 'NULL')||'／'||coalesce(b, 'NULL')||'／'||coalesce(d::text, 'NULL')||'，預期 pending／新內文／已設');
    return;
  end if;
  -- (2) 帖 A：再取消 deleted_at（舊繞過第二步）→ 仍為 pending，不回 published
  update public.posts set deleted_at = null where id = 'aaaaaaaa-0095-4000-8000-000000000095';
  select status, deleted_at into s, d from public.posts where id = 'aaaaaaaa-0095-4000-8000-000000000095';
  if not (s = 'pending' and d is null) then
    insert into public.test_results values ('R-86','FAIL','取消下架後狀態／deleted_at 為 '||coalesce(s, 'NULL')||'／'||coalesce(d::text, 'NULL')||'，預期 pending／NULL');
    return;
  end if;
  -- (3) 匿名看不到帖 A（pending 不公開）
  perform set_config('app.current_user', '', false);
  select count(*) into n from public.posts where id = 'aaaaaaaa-0095-4000-8000-000000000095';
  if n <> 0 then
    insert into public.test_results values ('R-86','FAIL','轉 pending 的帖 A 仍對匿名可見');
    return;
  end if;
  -- (4) 帖 B：純下架（只設 deleted_at、內容不動）→ 仍為 published（R-78 行為不變）
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  update public.posts set deleted_at = now() where id = 'aaaaaaaa-0096-4000-8000-000000000096';
  select status, deleted_at into s, d from public.posts where id = 'aaaaaaaa-0096-4000-8000-000000000096';
  if not (s = 'published' and d is not null) then
    insert into public.test_results values ('R-86','FAIL','純下架後狀態／deleted_at 為 '||coalesce(s, 'NULL')||'／'||coalesce(d::text, 'NULL')||'，預期 published／已設');
    return;
  end if;
  -- (5) 帖 B：恢復顯示（取消 deleted_at、內容不動）→ 轉 pending（縱深防禦）
  update public.posts set deleted_at = null where id = 'aaaaaaaa-0096-4000-8000-000000000096';
  select status, deleted_at into s, d from public.posts where id = 'aaaaaaaa-0096-4000-8000-000000000096';
  if not (s = 'pending' and d is null) then
    insert into public.test_results values ('R-86','FAIL','恢復顯示後狀態／deleted_at 為 '||coalesce(s, 'NULL')||'／'||coalesce(d::text, 'NULL')||'，預期 pending／NULL');
    return;
  end if;
  -- (6) 帖 C：單步改內容 → 轉 pending（原 R-77 行為不變）
  update public.posts set title = 'R86-C 改過的標題' where id = 'aaaaaaaa-0097-4000-8000-000000000097';
  select title, status into b, s from public.posts where id = 'aaaaaaaa-0097-4000-8000-000000000097';
  if b = 'R86-C 改過的標題' and s = 'pending' then
    insert into public.test_results values ('R-86','PASS','F-21 繞過已封死：改內容＋下架即轉 pending、取消下架仍 pending、匿名不可見；純下架仍為 published；恢復顯示轉 pending；單步改內容轉 pending');
  else
    insert into public.test_results values ('R-86','FAIL','單步改內容後標題／狀態為 '||coalesce(b, 'NULL')||'／'||coalesce(s, 'NULL')||'，預期改後標題／pending');
  end if;
exception when others then
  insert into public.test_results values ('R-86','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- R-87（F-22）：帖子 title 含聯絡方式寫入時遮罩（INSERT 與 UPDATE 路徑） ----------
do $$
declare t text; b text;
begin
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  -- INSERT：title 含手機、body 含郵箱 → 兩者皆遮罩
  insert into public.posts (id, author_id, kind, title, body)
  values ('aaaaaaaa-0098-4000-8000-000000000098', '11111111-1111-1111-1111-111111111111', 'free', '聯絡 13812345678', '郵箱 a@example.com');
  select title, body into t, b from public.posts where id = 'aaaaaaaa-0098-4000-8000-000000000098';
  if t like '%13812345678%' or b like '%a@example.com%' then
    insert into public.test_results values ('R-87','FAIL','INSERT 的 title／body 聯絡方式未遮罩：'||coalesce(t, 'NULL')||'／'||coalesce(b, 'NULL'));
    return;
  end if;
  if t not like '%[已移除的聯絡方式]%' or b not like '%[已移除的聯絡方式]%' then
    insert into public.test_results values ('R-87','FAIL','INSERT 的遮罩標記缺失：'||coalesce(t, 'NULL')||'／'||coalesce(b, 'NULL'));
    return;
  end if;
  -- UPDATE：title 改為含台灣手機 → 遮罩
  update public.posts set title = '新電話 0912345678' where id = 'aaaaaaaa-0098-4000-8000-000000000098';
  select title into t from public.posts where id = 'aaaaaaaa-0098-4000-8000-000000000098';
  if t like '%0912345678%' then
    insert into public.test_results values ('R-87','FAIL','UPDATE 的 title 聯絡方式未遮罩：'||coalesce(t, 'NULL'));
    return;
  end if;
  if t not like '%[已移除的聯絡方式]%' then
    insert into public.test_results values ('R-87','FAIL','UPDATE 的 title 遮罩標記缺失：'||coalesce(t, 'NULL'));
    return;
  end if;
  -- 對照組：正常 title／body 原樣存入
  insert into public.posts (id, author_id, kind, title, body)
  values ('aaaaaaaa-0099-4000-8000-000000000099', '11111111-1111-1111-1111-111111111111', 'free', '面交請站內信', '乾淨內文');
  select title, body into t, b from public.posts where id = 'aaaaaaaa-0099-4000-8000-000000000099';
  if t = '面交請站內信' and b = '乾淨內文' then
    insert into public.test_results values ('R-87','PASS','帖子 title 含手機／郵箱寫入時已被遮罩（INSERT 與 UPDATE 路徑），正常標題／內文原樣存入');
  else
    insert into public.test_results values ('R-87','FAIL','正常標題／內文被改寫為 '||coalesce(t, 'NULL')||'／'||coalesce(b, 'NULL'));
  end if;
exception when others then
  insert into public.test_results values ('R-87','FAIL','寫入含聯絡方式標題的帖子被拒：'||sqlerrm);
end $$;

-- ---------- R-88（F-23）：profiles bio／nickname 含聯絡方式寫入時遮罩 ----------
do $$
declare v_bio text; v_nick text;
begin
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  -- UPDATE：bio 含手機＋郵箱 → 遮罩
  update public.profiles set bio = '電話 13812345678，郵箱 a@example.com' where user_id = '11111111-1111-1111-1111-111111111111';
  select bio into v_bio from public.profiles where user_id = '11111111-1111-1111-1111-111111111111';
  if v_bio like '%13812345678%' or v_bio like '%a@example.com%' then
    insert into public.test_results values ('R-88','FAIL','bio 聯絡方式未遮罩：'||coalesce(v_bio, 'NULL'));
    return;
  end if;
  if v_bio not like '%[已移除的聯絡方式]%' then
    insert into public.test_results values ('R-88','FAIL','bio 遮罩標記缺失：'||coalesce(v_bio, 'NULL'));
    return;
  end if;
  -- UPDATE：nickname 含手機 → 遮罩
  update public.profiles set nickname = '聯絡 0912345678' where user_id = '11111111-1111-1111-1111-111111111111';
  select nickname into v_nick from public.profiles where user_id = '11111111-1111-1111-1111-111111111111';
  if v_nick like '%0912345678%' then
    insert into public.test_results values ('R-88','FAIL','nickname 聯絡方式未遮罩：'||coalesce(v_nick, 'NULL'));
    return;
  end if;
  if v_nick not like '%[已移除的聯絡方式]%' then
    insert into public.test_results values ('R-88','FAIL','nickname 遮罩標記缺失：'||coalesce(v_nick, 'NULL'));
    return;
  end if;
  -- 對照組：正常 bio／nickname 原樣存入，再還原夾具（bio 回 NULL、nickname 回 No.1）
  update public.profiles set bio = '喜歡 IVE', nickname = 'Kamen' where user_id = '11111111-1111-1111-1111-111111111111';
  select bio, nickname into v_bio, v_nick from public.profiles where user_id = '11111111-1111-1111-1111-111111111111';
  if v_bio <> '喜歡 IVE' or v_nick <> 'Kamen' then
    insert into public.test_results values ('R-88','FAIL','正常 bio／nickname 被改寫為 '||coalesce(v_bio, 'NULL')||'／'||coalesce(v_nick, 'NULL'));
    return;
  end if;
  update public.profiles set bio = null, nickname = 'No.1' where user_id = '11111111-1111-1111-1111-111111111111';
  -- 匿名讀取：只能看到已遮罩的值（UPDATE 路徑驗證完畢後，bio 已還原為 NULL，
  -- 故此處另建一筆含手機的 bio 驗證匿名可見值已被遮罩，驗完再還原）
  update public.profiles set bio = '電話 13812345678' where user_id = '11111111-1111-1111-1111-111111111111';
  perform set_config('app.current_user', '', false);
  select bio into v_bio from public.profiles where user_id = '11111111-1111-1111-1111-111111111111';
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  update public.profiles set bio = null where user_id = '11111111-1111-1111-1111-111111111111';
  if v_bio like '%13812345678%' then
    insert into public.test_results values ('R-88','FAIL','匿名仍讀到 bio 原文手機號：'||coalesce(v_bio, 'NULL'));
  elsif v_bio like '%[已移除的聯絡方式]%' then
    insert into public.test_results values ('R-88','PASS','profiles bio／nickname 含手機／郵箱寫入時已被遮罩，匿名只能讀到遮罩後的值；正常 bio／nickname 原樣存入');
  else
    insert into public.test_results values ('R-88','FAIL','匿名讀到的 bio 無遮罩標記：'||coalesce(v_bio, 'NULL'));
  end if;
exception when others then
  insert into public.test_results values ('R-88','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- R-88 INSERT 路徑（service_role）：直接 INSERT profiles 亦遮罩 ----------
-- profiles 沒有使用者 INSERT 政策，寫入只經 handle_new_user（暱稱固定 No.1）；
-- 此段驗證觸發器本身在 INSERT 路徑生效（縱深防禦），事後清理測試帳號 E。
\c chasing_test service_role
do $$
declare v_bio text; v_nick text;
begin
  insert into auth.users (id, email) values ('55555555-5555-5555-5555-555555555555', 'e@test.local');
  -- handle_new_user 已自動建立 profiles E（暱稱 No.1）；刪掉後以含聯絡方式重建
  delete from public.profiles where user_id = '55555555-5555-5555-5555-555555555555';
  insert into public.profiles (user_id, nickname, bio)
  values ('55555555-5555-5555-5555-555555555555', '電話 13987654321', '郵箱 e@example.com');
  select nickname, bio into v_nick, v_bio from public.profiles where user_id = '55555555-5555-5555-5555-555555555555';
  -- 清理測試帳號 E（profiles／preferences／auth.users）
  delete from public.profiles where user_id = '55555555-5555-5555-5555-555555555555';
  delete from public.user_preferences where user_id = '55555555-5555-5555-5555-555555555555';
  delete from auth.users where id = '55555555-5555-5555-5555-555555555555';
  if v_nick like '%13987654321%' or v_bio like '%e@example.com%' then
    -- 第二段以 upsert 寫入：第一段（UPDATE 路徑）已寫入 R-88 時只可附加、
    -- 不可覆蓋其 PASS／FAIL（test_id 為主鍵，直接 INSERT 會衝突）。
    insert into public.test_results values ('R-88','FAIL','INSERT 路徑的 nickname／bio 聯絡方式未遮罩：'||coalesce(v_nick, 'NULL')||'／'||coalesce(v_bio, 'NULL'))
    on conflict (test_id) do update set status = 'FAIL', detail = public.test_results.detail || '；INSERT 路徑的 nickname／bio 聯絡方式未遮罩：'||coalesce(v_nick, 'NULL')||'／'||coalesce(v_bio, 'NULL');
  elsif v_nick like '%[已移除的聯絡方式]%' and v_bio like '%[已移除的聯絡方式]%' then
    insert into public.test_results values ('R-88','PASS','INSERT 路徑亦遮罩')
    on conflict (test_id) do update set detail = public.test_results.detail || '；INSERT 路徑亦遮罩'
      where public.test_results.status = 'PASS';
  else
    insert into public.test_results values ('R-88','FAIL','INSERT 路徑的遮罩標記缺失：'||coalesce(v_nick, 'NULL')||'／'||coalesce(v_bio, 'NULL'))
    on conflict (test_id) do update set status = 'FAIL', detail = public.test_results.detail || '；INSERT 路徑的遮罩標記缺失：'||coalesce(v_nick, 'NULL')||'／'||coalesce(v_bio, 'NULL');
  end if;
exception when others then
  -- 清理失敗殘留時仍嘗試刪除，避免污染後續測試
  delete from public.profiles where user_id = '55555555-5555-5555-5555-555555555555';
  delete from public.user_preferences where user_id = '55555555-5555-5555-5555-555555555555';
  delete from auth.users where id = '55555555-5555-5555-5555-555555555555';
  insert into public.test_results values ('R-88','FAIL','INSERT 路徑意外錯誤：'||sqlerrm)
  on conflict (test_id) do update set status = 'FAIL', detail = public.test_results.detail || '；INSERT 路徑意外錯誤：'||sqlerrm;
end $$;

\c chasing_test tester

-- ---------- R-89（N-01）：改本人集合表／偏好表的 created_at 被拒；正常寫入不受影響 ----------
do $$
declare m text := ''; bad boolean := false;
  f_ts timestamptz; v_ts timestamptz; e_ts timestamptz; c_ts timestamptz; p_ts timestamptz;
  ev_id uuid;
begin
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  select created_at into f_ts from public.user_follows where user_id = '11111111-1111-1111-1111-111111111111' and star_id = 'IVE';
  select created_at into v_ts from public.user_favorites where user_id = '11111111-1111-1111-1111-111111111111' and event_id = 'ive-pubg-1202';
  select id, created_at into ev_id, e_ts from public.user_events where user_id = '11111111-1111-1111-1111-111111111111' limit 1;
  select created_at into c_ts from public.user_fanclubs where user_id = '11111111-1111-1111-1111-111111111111' and fanclub_id = 'DIVE';
  select created_at into p_ts from public.user_preferences where user_id = '11111111-1111-1111-1111-111111111111';
  -- user_follows created_at：應拋錯
  begin
    update public.user_follows set created_at = '2020-01-01 00:00:00+00' where user_id = '11111111-1111-1111-1111-111111111111' and star_id = 'IVE';
    insert into public.test_results values ('R-89','FAIL','改 follows created_at 竟成功');
    return;
  exception when others then
    m := sqlerrm;
    if sqlerrm ~* 'created_at|user_follows|trigger|constraint|relation|column|SQL' then bad := true; end if;
  end;
  -- user_favorites created_at：應拋錯
  begin
    update public.user_favorites set created_at = '2020-01-01 00:00:00+00' where user_id = '11111111-1111-1111-1111-111111111111' and event_id = 'ive-pubg-1202';
    insert into public.test_results values ('R-89','FAIL','改 favorites created_at 竟成功');
    return;
  exception when others then
    m := m || ' / ' || sqlerrm;
    if sqlerrm ~* 'created_at|user_favorites|trigger|constraint|relation|column|SQL' then bad := true; end if;
  end;
  -- user_events created_at：應拋錯
  begin
    update public.user_events set created_at = '2020-01-01 00:00:00+00' where id = ev_id;
    insert into public.test_results values ('R-89','FAIL','改 user_events created_at 竟成功');
    return;
  exception when others then
    m := m || ' / ' || sqlerrm;
    if sqlerrm ~* 'created_at|user_events|trigger|constraint|relation|column|SQL' then bad := true; end if;
  end;
  -- user_fanclubs created_at：應拋錯
  begin
    update public.user_fanclubs set created_at = '2020-01-01 00:00:00+00' where user_id = '11111111-1111-1111-1111-111111111111' and fanclub_id = 'DIVE';
    insert into public.test_results values ('R-89','FAIL','改 fanclubs created_at 竟成功');
    return;
  exception when others then
    m := m || ' / ' || sqlerrm;
    if sqlerrm ~* 'created_at|user_fanclubs|trigger|constraint|relation|column|SQL' then bad := true; end if;
  end;
  -- user_preferences created_at：應拋錯
  begin
    update public.user_preferences set created_at = '2020-01-01 00:00:00+00' where user_id = '11111111-1111-1111-1111-111111111111';
    insert into public.test_results values ('R-89','FAIL','改 preferences created_at 竟成功');
    return;
  exception when others then
    m := m || ' / ' || sqlerrm;
    if sqlerrm ~* 'created_at|user_preferences|trigger|constraint|relation|column|SQL' then bad := true; end if;
  end;
  -- 五處值皆維持原值
  if (select created_at from public.user_follows where user_id = '11111111-1111-1111-1111-111111111111' and star_id = 'IVE') <> f_ts
    or (select created_at from public.user_favorites where user_id = '11111111-1111-1111-1111-111111111111' and event_id = 'ive-pubg-1202') <> v_ts
    or (select created_at from public.user_events where id = ev_id) <> e_ts
    or (select created_at from public.user_fanclubs where user_id = '11111111-1111-1111-1111-111111111111' and fanclub_id = 'DIVE') <> c_ts
    or (select created_at from public.user_preferences where user_id = '11111111-1111-1111-1111-111111111111') <> p_ts then
    insert into public.test_results values ('R-89','FAIL','某處 created_at 被改寫');
    return;
  end if;
  if bad then
    insert into public.test_results values ('R-89','FAIL','錯誤訊息含結構資訊：'||left(m, 80));
    return;
  end if;
  -- 正常寫入不受影響：新增關注／收藏、改個人行程標題、改偏好主題（改回 light）
  insert into public.user_follows (user_id, star_id) values ('11111111-1111-1111-1111-111111111111', 'R89-NEWSTAR');
  insert into public.user_favorites (user_id, event_id) values ('11111111-1111-1111-1111-111111111111', 'r89-event');
  update public.user_events set title = 'R89 改過的個人行程' where id = ev_id;
  update public.user_preferences set theme_mode = 'dark' where user_id = '11111111-1111-1111-1111-111111111111';
  update public.user_preferences set theme_mode = 'light' where user_id = '11111111-1111-1111-1111-111111111111';
  if (select count(*) from public.user_follows where user_id = '11111111-1111-1111-1111-111111111111' and star_id = 'R89-NEWSTAR') = 1
    and (select count(*) from public.user_favorites where user_id = '11111111-1111-1111-1111-111111111111' and event_id = 'r89-event') = 1
    and (select title from public.user_events where id = ev_id) = 'R89 改過的個人行程'
    and (select theme_mode from public.user_preferences where user_id = '11111111-1111-1111-1111-111111111111') = 'light' then
    insert into public.test_results values ('R-89','PASS','五處 created_at 改寫皆被明確拒絕，值維持不變，錯誤訊息無結構資訊：'||left(m, 60)||'；正常寫入不受影響（新增關注／收藏、改行程標題、改偏好主題皆成功）');
  else
    insert into public.test_results values ('R-89','FAIL','正常寫入未全部生效');
  end if;
exception when others then
  insert into public.test_results values ('R-89','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- R-89 對照（service_role）：改 created_at 不受限 ----------
-- 以 upsert 寫入：使用者路徑已寫入 R-89 時只可附加、不可覆蓋其 PASS／FAIL。
\c chasing_test service_role
do $$
declare v_ts timestamptz; v2 timestamptz;
begin
  select created_at into v_ts from public.user_follows where user_id = '11111111-1111-1111-1111-111111111111' and star_id = 'IVE';
  update public.user_follows set created_at = '2020-01-01 00:00:00+00' where user_id = '11111111-1111-1111-1111-111111111111' and star_id = 'IVE';
  select created_at into v2 from public.user_follows where user_id = '11111111-1111-1111-1111-111111111111' and star_id = 'IVE';
  update public.user_follows set created_at = v_ts where user_id = '11111111-1111-1111-1111-111111111111' and star_id = 'IVE';
  if v2 = '2020-01-01 00:00:00+00' then
    insert into public.test_results values ('R-89','PASS','service_role 改 created_at 不受限（已還原）')
    on conflict (test_id) do update set detail = public.test_results.detail || '；service_role 改 created_at 不受限（已還原）'
      where public.test_results.status = 'PASS';
  else
    insert into public.test_results values ('R-89','FAIL','service_role 改 created_at 未生效')
    on conflict (test_id) do update set status = 'FAIL', detail = public.test_results.detail || '；service_role 對照失敗：改 created_at 未生效';
  end if;
exception when others then
  insert into public.test_results values ('R-89','FAIL','service_role 對照意外錯誤：'||sqlerrm)
  on conflict (test_id) do update set status = 'FAIL', detail = public.test_results.detail || '；service_role 對照意外錯誤：'||sqlerrm;
end $$;

-- ---------- R-90（F-21 回歸補充：service_role 下架／恢復已發布帖不受限） ----------
-- 管理流程（service_role）下架或恢復已發布帖時，守衛不應干預；
-- 作者路徑的行為由 R-86 覆蓋。
\c chasing_test service_role
do $$
declare s text; d timestamptz;
begin
  update public.posts set deleted_at = now() where id = 'aaaaaaaa-0097-4000-8000-000000000097';
  select status, deleted_at into s, d from public.posts where id = 'aaaaaaaa-0097-4000-8000-000000000097';
  if s <> 'pending' or d is null then
    insert into public.test_results values ('R-90','FAIL','service_role 下架後狀態／deleted_at 為 '||coalesce(s, 'NULL')||'／'||coalesce(d::text, 'NULL'));
    return;
  end if;
  update public.posts set status = 'published', deleted_at = null where id = 'aaaaaaaa-0097-4000-8000-000000000097';
  select status, deleted_at into s, d from public.posts where id = 'aaaaaaaa-0097-4000-8000-000000000097';
  if s = 'published' and d is null then
    insert into public.test_results values ('R-90','PASS','service_role 下架／恢復已發布帖不受守衛干預（狀態可恢復為 published）');
  else
    insert into public.test_results values ('R-90','FAIL','service_role 恢復後狀態／deleted_at 為 '||coalesce(s, 'NULL')||'／'||coalesce(d::text, 'NULL'));
  end if;
exception when others then
  insert into public.test_results values ('R-90','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- G-15（N-02）：anon 查 messages 報 42501；authenticated 直接查仍 42501 ----------
\connect chasing_test anon
do $$
begin
  -- anon 直接 SELECT messages：應在權限層被拒（0007 已收回 SELECT，N-02）
  begin
    perform (select count(*) from public.messages);
    insert into public.test_results values ('G-15','FAIL','anon 竟能直接查 messages');
    return;
  exception when others then
    if sqlerrm not like '%permission denied%' then
      insert into public.test_results values ('G-15','FAIL','anon 查 messages 被拒但不是權限錯誤：'||left(sqlerrm, 80));
      return;
    end if;
  end;
  insert into public.test_results values ('G-15','PASS','anon 查 messages 被權限拒絕（42501）');
exception when others then
  insert into public.test_results values ('G-15','FAIL','意外錯誤：'||sqlerrm);
end $$;

\connect chasing_test authenticated
do $$
begin
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  -- authenticated 直接 SELECT messages：仍應在權限層被拒（F-08a 行為不變）
  begin
    perform (select count(*) from public.messages);
    insert into public.test_results values ('G-15','FAIL','authenticated 竟能直接查 messages')
    on conflict (test_id) do update set status = 'FAIL', detail = public.test_results.detail || '；authenticated 竟能直接查 messages';
    return;
  exception when others then
    if sqlerrm not like '%permission denied%' then
      insert into public.test_results values ('G-15','FAIL','authenticated 查 messages 被拒但不是權限錯誤：'||left(sqlerrm, 80))
      on conflict (test_id) do update set status = 'FAIL', detail = public.test_results.detail || '；authenticated 查 messages 被拒但不是權限錯誤：'||left(sqlerrm, 80);
      return;
    end if;
  end;
  -- 第二段以 upsert 寫入：anon 段已寫入 G-15 時只可附加、不可覆蓋其 PASS／FAIL。
  insert into public.test_results values ('G-15','PASS','authenticated 直接查仍 42501；accepted 對話發訊息仍正常由 G-13 重跑覆蓋')
  on conflict (test_id) do update set detail = public.test_results.detail || '；authenticated 直接查仍 42501；accepted 對話發訊息仍正常由 G-13 重跑覆蓋'
    where public.test_results.status = 'PASS';
exception when others then
  insert into public.test_results values ('G-15','FAIL','意外錯誤：'||sqlerrm)
  on conflict (test_id) do update set status = 'FAIL', detail = public.test_results.detail || '；authenticated 段意外錯誤：'||sqlerrm;
end $$;

-- ---------- G-16（F-24，已知限制）：authenticated 標已讀被 42501 拒絕 ----------
-- PostgreSQL 對啟用 RLS 的表執行 UPDATE 須具備 SELECT 權限；0007 已收回
-- authenticated 對 messages 的 SELECT，故直接 API 的標已讀已封閉。
-- 此為 V0.2 已知限制（不建議為此恢復 SELECT），V0.3 由 Edge Function 負責標已讀。
-- 對照：不帶 RETURNING 的 INSERT 仍可寫入（G-13 證實）；有 SELECT 權限的
-- tester 角色標已讀仍成功（07 的 R-70 證實），證明限制只來自權限層、非 RLS／守衛。
do $$
declare t timestamptz; n int;
begin
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  -- A 標 B 在 C1 的訊息（m-g13-a1 為 08 的 G-13 以 A 身份發送、read_at 為 NULL）已讀
  begin
    update public.messages set read_at = now() where client_msg_id = 'm-g13-a1';
    insert into public.test_results values ('G-16','FAIL','authenticated 標已讀竟成功（預期 42501 已知限制）');
    return;
  exception when others then
    if sqlerrm not like '%permission denied%' then
      insert into public.test_results values ('G-16','FAIL','標已讀被拒但不是權限錯誤：'||left(sqlerrm, 80));
      return;
    end if;
  end;
  insert into public.test_results values ('G-16','PASS','authenticated 標已讀被權限拒絕（42501），屬 V0.2 已知限制（直接 API 標已讀已封閉，V0.3 由 Edge Function 負責；不帶 RETURNING 的 INSERT 仍可寫入，見 G-13）');
exception when others then
  insert into public.test_results values ('G-16','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- G-16 補充驗證（tester）：目標訊息的 read_at 仍為 NULL，未被改寫
\connect chasing_test tester
do $$
declare t timestamptz; n int; st text;
begin
  -- 注意：tester 連線須設 app.current_user（A 為 C1 參與者），否則 RLS
  -- 會把 messages 全部藏起、count 恆為 0（本段首次執行即因此誤判 FAIL）。
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  select count(*) into n from public.messages where client_msg_id = 'm-g13-a1';
  select status into st from public.test_results where test_id = 'G-16';
  if st is null then
    insert into public.test_results values ('G-16','FAIL','G-16 主段未寫入結果（authenticated 段未執行？）');
    return;
  end if;
  if n <> 1 then
    update public.test_results set status = 'FAIL', detail = detail || '；補充驗證：目標訊息 m-g13-a1 不存在（G-13 未寫入？），無法驗證 read_at 未變' where test_id = 'G-16';
    return;
  end if;
  select read_at into t from public.messages where client_msg_id = 'm-g13-a1';
  if t is null then
    -- 只在主段 PASS 時附加驗證說明；主段已 FAIL 時不動其結論。
    update public.test_results set detail = detail || '；驗證：目標訊息 read_at 仍為 NULL，未被改寫' where test_id = 'G-16' and status = 'PASS';
  else
    update public.test_results set status = 'FAIL', detail = detail || '；補充驗證：目標訊息 read_at 竟被改寫為 ' || t::text where test_id = 'G-16';
  end if;
exception when others then
  update public.test_results set status = 'FAIL', detail = coalesce(detail, '') || '；補充驗證意外錯誤：'||sqlerrm where test_id = 'G-16';
end $$;

-- ---------- 09 測試結果 ----------
select test_id, status, detail from public.test_results where test_id >= 'R-86' or test_id in ('G-15','G-16') order by test_id;

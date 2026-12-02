-- CHASING V0.2 階段 B — B07 測試（F-09／F-10／F-14／F-18）
-- 執行方式：先以 rebuild-b07.sh 建 chasing_test_b07（0001–0012＋夾具＋基線），
-- 再以 service_role 跑本檔：
--   PGHOST=/tmp PGPORT=5433 psql -d chasing_test_b07 -U service_role -f 16-b07-tests.sql
-- 並行測試另見 16-b07-concurrency.sh（B07-PAR-01）。
-- 測試帳號：U1=10101010…（F-14 上限）、U2=20202020…（對話帖主／舉報目標）、
-- U3=13131313…（F-09 新對話）、U4=c2c2c2c2…（F-14 跨日重置）。
--（自建自用，不動 A／B／C／D／E／F／H／I 的既有夾具。U2 刻意避開 13 號檔的
-- I=12121212…，該使用者在 B02 測試留有進行中的刪除任務，會觸發刪除守衛；
-- U4 原用 14141414…，與 13 號檔的 K 撞號——K 留有進行中刪除任務，B07-14b
-- 因刪除守衛 FAIL（審查 D1），B07 修復改用全庫 grep 確認無重用的 c2c2c2c2…。
-- 並行測試的 U5 原用 15151515…，與 13 號檔的 L 撞號，同理改用 d3d3d3d3…。）
-- 每項測試一個 DO 區塊，結果寫入 public.test_results（PASS／FAIL＋說明）。
-- 注意：本檔以 \c 切換 tester／service_role；資料庫名寫死 chasing_test_b07
--（本任務的隔離庫）。F-14 上限數字為實作值（posts 35／reports 10／
-- conversations 15；B07 修復 D2 以對照庫親手量測：基線最大值 posts 22／
-- reports 4／conversations 10，公式「最大值 × 1.5、取整至 5 的倍數」——
-- 22×1.5=33→35、4×1.5=6→10、10×1.5=15；最終數字仍待產品確認）。

\c chasing_test_b07 service_role

-- ---------- 測試帳號 U1／U2／U3／U4（service_role 直接寫入；handle_new_user 自動建 profiles） ----------
insert into auth.users (id, email) values
  ('10101010-1010-1010-1010-101010101010', 'u1@test.local'),
  ('20202020-2020-2020-2020-202020202020', 'u2@test.local'),
  ('13131313-1313-1313-1313-131313131313', 'u3@test.local'),
  ('c2c2c2c2-c2c2-c2c2-c2c2-c2c2c2c2c2c2', 'u4@test.local')
on conflict (id) do nothing;

-- U2 的帖子（供 F-09／F-14 對話測試用；service_role 寫入且 created_at 為昨日，
-- 不佔用 U2 今日的帖子額度；狀態直接為已發布，省去另行發布的步驟）
insert into public.posts (id, author_id, kind, title, body, status, created_at) values
  ('aaaaaaaa-1010-4000-8000-000000000010', '20202020-2020-2020-2020-202020202020', 'free', 'U2 帖 1', '內文', 'published', now() - interval '1 day'),
  ('aaaaaaaa-1010-4000-8000-000000000011', '20202020-2020-2020-2020-202020202020', 'free', 'U2 帖 2', '內文', 'published', now() - interval '1 day'),
  ('aaaaaaaa-1010-4000-8000-000000000012', '20202020-2020-2020-2020-202020202020', 'free', 'U2 帖 3', '內文', 'published', now() - interval '1 day'),
  ('aaaaaaaa-1010-4000-8000-000000000013', '20202020-2020-2020-2020-202020202020', 'free', 'U2 帖 4', '內文', 'published', now() - interval '1 day'),
  ('aaaaaaaa-1010-4000-8000-000000000014', '20202020-2020-2020-2020-202020202020', 'free', 'U2 帖 5', '內文', 'published', now() - interval '1 day'),
  ('aaaaaaaa-1010-4000-8000-000000000015', '20202020-2020-2020-2020-202020202020', 'free', 'U2 帖 6', '內文', 'published', now() - interval '1 day'),
  ('aaaaaaaa-1010-4000-8000-000000000016', '20202020-2020-2020-2020-202020202020', 'free', 'U2 帖 7', '內文', 'published', now() - interval '1 day'),
  ('aaaaaaaa-1010-4000-8000-000000000017', '20202020-2020-2020-2020-202020202020', 'free', 'U2 帖 8', '內文', 'published', now() - interval '1 day'),
  ('aaaaaaaa-1010-4000-8000-000000000018', '20202020-2020-2020-2020-202020202020', 'free', 'U2 帖 9', '內文', 'published', now() - interval '1 day'),
  ('aaaaaaaa-1010-4000-8000-000000000019', '20202020-2020-2020-2020-202020202020', 'free', 'U2 帖 10', '內文', 'published', now() - interval '1 day'),
  ('aaaaaaaa-1010-4000-8000-000000000020', '20202020-2020-2020-2020-202020202020', 'free', 'U2 帖 11', '內文', 'published', now() - interval '1 day'),
  ('aaaaaaaa-1010-4000-8000-000000000021', '20202020-2020-2020-2020-202020202020', 'free', 'U2 帖 12', '內文', 'published', now() - interval '1 day'),
  ('aaaaaaaa-1010-4000-8000-000000000022', '20202020-2020-2020-2020-202020202020', 'free', 'U2 帖 13', '內文', 'published', now() - interval '1 day'),
  ('aaaaaaaa-1010-4000-8000-000000000023', '20202020-2020-2020-2020-202020202020', 'free', 'U2 帖 14', '內文', 'published', now() - interval '1 day'),
  ('aaaaaaaa-1010-4000-8000-000000000024', '20202020-2020-2020-2020-202020202020', 'free', 'U2 帖 15', '內文', 'published', now() - interval '1 day'),
  ('aaaaaaaa-1010-4000-8000-000000000025', '20202020-2020-2020-2020-202020202020', 'free', 'U2 帖 16', '內文', 'published', now() - interval '1 day')
on conflict (id) do nothing;

-- ============================================================
-- F-09：評價只能針對曾被接受過的對話
-- ============================================================

-- ---------- B07-09a：declined→closed（夾具 C5）再評價 → 拒絕 ----------
-- C5：B 向 A 申請、A 拒絕、任一方關閉，was_accepted=false；B 評 A 應被政策拒絕。
\c chasing_test_b07 tester
do $$
declare n int;
begin
  perform set_config('app.current_user', '22222222-2222-2222-2222-222222222222', false);
  begin
    insert into public.reviews (conversation_id, reviewer_id, reviewee_id, stars, body)
    values ('bbbbbbbb-0005-4000-8000-000000000005', '22222222-2222-2222-2222-222222222222', '11111111-1111-1111-1111-111111111111', 1, '假評價');
    insert into public.test_results values ('B07-09a','FAIL','declined 後關閉的對話竟能評價');
    return;
  exception when others then
    select count(*) into n from public.reviews
    where conversation_id = 'bbbbbbbb-0005-4000-8000-000000000005'
      and reviewer_id = '22222222-2222-2222-2222-222222222222';
    if n = 0 then insert into public.test_results values ('B07-09a','PASS','declined→closed 對話評價被拒，未寫入：'||left(sqlerrm, 60));
    else insert into public.test_results values ('B07-09a','FAIL','拒絕後仍寫入 '||n||' 列'); end if;
  end;
exception when others then
  insert into public.test_results values ('B07-09a','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B07-09b：accepted→closed（R-99 的 0096 對話）再評價 → 允許 ----------
-- 0096：B 向 A 申請、A 接受後關閉，was_accepted=true；A 已評 B，B 評 A 尚未有人寫
--（唯一約束是 (conversation_id, reviewer_id)，B 的評價不衝突）。
do $$
declare n int;
begin
  perform set_config('app.current_user', '22222222-2222-2222-2222-222222222222', false);
  insert into public.reviews (conversation_id, reviewer_id, reviewee_id, stars, body)
  values ('bbbbbbbb-0096-4000-8000-000000000096', '22222222-2222-2222-2222-222222222222', '11111111-1111-1111-1111-111111111111', 5, '交易順利');
  select count(*) into n from public.reviews
  where conversation_id = 'bbbbbbbb-0096-4000-8000-000000000096'
    and reviewer_id = '22222222-2222-2222-2222-222222222222';
  if n = 1 then insert into public.test_results values ('B07-09b','PASS','accepted→closed 對話評價成功，已寫入');
  else insert into public.test_results values ('B07-09b','FAIL','評價寫入後列數為 '||n); end if;
exception when others then
  insert into public.test_results values ('B07-09b','FAIL','合法評價被拒：'||sqlerrm);
end $$;

-- ---------- B07-09c：INSERT 對話自帶 was_accepted=true → 拒絕 ----------
do $$
declare n int;
begin
  perform set_config('app.current_user', '13131313-1313-1313-1313-131313131313', false);
  begin
    insert into public.conversations (id, post_id, initiator_id, owner_id, status, was_accepted)
    values ('bbbbbbbb-1010-4000-8000-000000000010', 'aaaaaaaa-1010-4000-8000-000000000010',
            '13131313-1313-1313-1313-131313131313', '20202020-2020-2020-2020-202020202020', 'pending', true);
    insert into public.test_results values ('B07-09c','FAIL','自帶 was_accepted=true 的對話竟寫入成功');
    return;
  exception when others then
    select count(*) into n from public.conversations where id = 'bbbbbbbb-1010-4000-8000-000000000010';
    if n = 0 then insert into public.test_results values ('B07-09c','PASS','自帶 was_accepted=true 被明確拒絕，未寫入：'||left(sqlerrm, 60));
    else insert into public.test_results values ('B07-09c','FAIL','拒絕後仍寫入 '||n||' 列'); end if;
  end;
exception when others then
  insert into public.test_results values ('B07-09c','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B07-09d：UPDATE 直接改 was_accepted → 拒絕，值不變 ----------
-- 先由 U3 對 U2 帖 1 正常申請（pending，was_accepted=false），再試圖直接改為 true。
do $$
declare v boolean;
begin
  perform set_config('app.current_user', '13131313-1313-1313-1313-131313131313', false);
  insert into public.conversations (id, post_id, initiator_id, owner_id)
  values ('bbbbbbbb-1010-4000-8000-000000000011', 'aaaaaaaa-1010-4000-8000-000000000010',
          '13131313-1313-1313-1313-131313131313', '20202020-2020-2020-2020-202020202020');
  begin
    update public.conversations set was_accepted = true where id = 'bbbbbbbb-1010-4000-8000-000000000011';
    insert into public.test_results values ('B07-09d','FAIL','直接改 was_accepted 竟成功');
    return;
  exception when others then
    select was_accepted into v from public.conversations where id = 'bbbbbbbb-1010-4000-8000-000000000011';
    if v = false then insert into public.test_results values ('B07-09d','PASS','直接改 was_accepted 被明確拒絕，值仍為 false：'||left(sqlerrm, 60));
    else insert into public.test_results values ('B07-09d','FAIL','拒絕後值變為 '||coalesce(v::text, 'NULL')); end if;
  end;
exception when others then
  insert into public.test_results values ('B07-09d','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B07-09e：合法 pending→accepted 時觸發器置 was_accepted=true，關閉後可評價 ----------
-- 用 09d 建好的 0011 對話：U2（帖主）接受 → was_accepted 應為 true；U3 關閉 → U3 評 U2 成功。
do $$
declare v boolean; n int;
begin
  perform set_config('app.current_user', '20202020-2020-2020-2020-202020202020', false);
  update public.conversations set status = 'accepted' where id = 'bbbbbbbb-1010-4000-8000-000000000011';
  select was_accepted into v from public.conversations where id = 'bbbbbbbb-1010-4000-8000-000000000011';
  if v is not true then
    insert into public.test_results values ('B07-09e','FAIL','合法接受後 was_accepted 仍為 '||coalesce(v::text, 'NULL'));
    return;
  end if;
  perform set_config('app.current_user', '13131313-1313-1313-1313-131313131313', false);
  update public.conversations set status = 'closed' where id = 'bbbbbbbb-1010-4000-8000-000000000011';
  insert into public.reviews (conversation_id, reviewer_id, reviewee_id, stars, body)
  values ('bbbbbbbb-1010-4000-8000-000000000011', '13131313-1313-1313-1313-131313131313', '20202020-2020-2020-2020-202020202020', 5, '順利完成');
  select count(*) into n from public.reviews
  where conversation_id = 'bbbbbbbb-1010-4000-8000-000000000011'
    and reviewer_id = '13131313-1313-1313-1313-131313131313';
  if n = 1 then insert into public.test_results values ('B07-09e','PASS','合法接受置 was_accepted=true，關閉後評價成功');
  else insert into public.test_results values ('B07-09e','FAIL','評價寫入後列數為 '||n); end if;
exception when others then
  insert into public.test_results values ('B07-09e','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B07-09f：service_role 寫入 was_accepted 不受限（管理流程豁免） ----------
\c chasing_test_b07 service_role
do $$
declare v boolean;
begin
  insert into public.conversations (id, post_id, initiator_id, owner_id, status, was_accepted)
  values ('bbbbbbbb-1010-4000-8000-000000000012', 'aaaaaaaa-1010-4000-8000-000000000011',
          '13131313-1313-1313-1313-131313131313', '20202020-2020-2020-2020-202020202020', 'closed', true);
  select was_accepted into v from public.conversations where id = 'bbbbbbbb-1010-4000-8000-000000000012';
  if v = true then insert into public.test_results values ('B07-09f','PASS','service_role 寫入 was_accepted=true 成功（豁免）');
  else insert into public.test_results values ('B07-09f','FAIL','service_role 寫入後值為 '||coalesce(v::text, 'NULL')); end if;
exception when others then
  insert into public.test_results values ('B07-09f','FAIL','service_role 寫入被拒：'||sqlerrm);
end $$;

-- ---------- B07-09g：declined→closed（新對話）再評價 → 拒絕 ----------
-- U3 對 U2 帖 2 申請，U2 拒絕，U3 關閉，was_accepted 應為 false；U3 評 U2 被拒。
\c chasing_test_b07 tester
do $$
declare v boolean; n int;
begin
  perform set_config('app.current_user', '13131313-1313-1313-1313-131313131313', false);
  insert into public.conversations (id, post_id, initiator_id, owner_id)
  values ('bbbbbbbb-1010-4000-8000-000000000013', 'aaaaaaaa-1010-4000-8000-000000000011',
          '13131313-1313-1313-1313-131313131313', '20202020-2020-2020-2020-202020202020');
  perform set_config('app.current_user', '20202020-2020-2020-2020-202020202020', false);
  update public.conversations set status = 'declined' where id = 'bbbbbbbb-1010-4000-8000-000000000013';
  perform set_config('app.current_user', '13131313-1313-1313-1313-131313131313', false);
  update public.conversations set status = 'closed' where id = 'bbbbbbbb-1010-4000-8000-000000000013';
  select was_accepted into v from public.conversations where id = 'bbbbbbbb-1010-4000-8000-000000000013';
  if v is not false then
    insert into public.test_results values ('B07-09g','FAIL','declined→closed 後 was_accepted 為 '||coalesce(v::text, 'NULL'));
    return;
  end if;
  begin
    insert into public.reviews (conversation_id, reviewer_id, reviewee_id, stars, body)
    values ('bbbbbbbb-1010-4000-8000-000000000013', '13131313-1313-1313-1313-131313131313', '20202020-2020-2020-2020-202020202020', 1, '假評價');
    insert into public.test_results values ('B07-09g','FAIL','declined 後關閉的新對話竟能評價');
    return;
  exception when others then
    select count(*) into n from public.reviews
    where conversation_id = 'bbbbbbbb-1010-4000-8000-000000000013'
      and reviewer_id = '13131313-1313-1313-1313-131313131313';
    if n = 0 then insert into public.test_results values ('B07-09g','PASS','declined→closed 新對話評價被拒，was_accepted=false，未寫入');
    else insert into public.test_results values ('B07-09g','FAIL','拒絕後仍寫入 '||n||' 列'); end if;
  end;
exception when others then
  insert into public.test_results values ('B07-09g','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ============================================================
-- F-10：avatar_path 只能是自己的 avatars 資料夾
-- ============================================================

-- ---------- B07-10a：設他人頭像路徑 → 拒絕，值不變 ----------
do $$
declare v text;
begin
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  begin
    update public.profiles set avatar_path = 'avatars/22222222-2222-2222-2222-222222222222/avatar.jpg'
    where user_id = '11111111-1111-1111-1111-111111111111';
    insert into public.test_results values ('B07-10a','FAIL','設他人頭像路徑竟成功');
    return;
  exception when others then
    select avatar_path into v from public.profiles where user_id = '11111111-1111-1111-1111-111111111111';
    if v is null then insert into public.test_results values ('B07-10a','PASS','他人頭像路徑被明確拒絕，值仍為 NULL：'||left(sqlerrm, 60));
    else insert into public.test_results values ('B07-10a','FAIL','拒絕後值變為 '||v); end if;
  end;
exception when others then
  insert into public.test_results values ('B07-10a','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B07-10b：設外部 URL → 拒絕，值不變 ----------
do $$
declare v text;
begin
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  begin
    update public.profiles set avatar_path = 'https://evil.example.com/pixel.jpg'
    where user_id = '11111111-1111-1111-1111-111111111111';
    insert into public.test_results values ('B07-10b','FAIL','設外部 URL 頭像竟成功');
    return;
  exception when others then
    select avatar_path into v from public.profiles where user_id = '11111111-1111-1111-1111-111111111111';
    if v is null then insert into public.test_results values ('B07-10b','PASS','外部 URL 頭像被明確拒絕，值仍為 NULL：'||left(sqlerrm, 60));
    else insert into public.test_results values ('B07-10b','FAIL','拒絕後值變為 '||v); end if;
  end;
exception when others then
  insert into public.test_results values ('B07-10b','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B07-10c：設自己路徑 → 允許；設 NULL → 允許（還原） ----------
do $$
declare v text;
begin
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  update public.profiles set avatar_path = 'avatars/11111111-1111-1111-1111-111111111111/avatar.jpg'
  where user_id = '11111111-1111-1111-1111-111111111111';
  select avatar_path into v from public.profiles where user_id = '11111111-1111-1111-1111-111111111111';
  if v <> 'avatars/11111111-1111-1111-1111-111111111111/avatar.jpg' then
    insert into public.test_results values ('B07-10c','FAIL','自己路徑寫入後值為 '||coalesce(v, 'NULL'));
    return;
  end if;
  update public.profiles set avatar_path = null
  where user_id = '11111111-1111-1111-1111-111111111111';
  select avatar_path into v from public.profiles where user_id = '11111111-1111-1111-1111-111111111111';
  if v is null then insert into public.test_results values ('B07-10c','PASS','自己路徑寫入成功，設 NULL 亦放行（已還原）');
  else insert into public.test_results values ('B07-10c','FAIL','設 NULL 後值為 '||v); end if;
exception when others then
  insert into public.test_results values ('B07-10c','FAIL','合法寫入被拒：'||sqlerrm);
end $$;

-- ---------- B07-10d：空字串／缺檔名（無 /檔名） → 拒絕 ----------
do $$
declare v text; bad boolean := false;
begin
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  begin
    update public.profiles set avatar_path = '' where user_id = '11111111-1111-1111-1111-111111111111';
    bad := true;
  exception when others then
    if sqlerrm !~* 'avatars|資料夾' then bad := true; end if;
  end;
  begin
    update public.profiles set avatar_path = 'avatars/11111111-1111-1111-1111-111111111111'
    where user_id = '11111111-1111-1111-1111-111111111111';
    bad := true;
  exception when others then
    if sqlerrm !~* 'avatars|資料夾' then bad := true; end if;
  end;
  select avatar_path into v from public.profiles where user_id = '11111111-1111-1111-1111-111111111111';
  if not bad and v is null then insert into public.test_results values ('B07-10d','PASS','空字串與缺檔名路徑皆被拒，值仍為 NULL');
  else insert into public.test_results values ('B07-10d','FAIL','bad='||bad::text||'，值='||coalesce(v, 'NULL')); end if;
exception when others then
  insert into public.test_results values ('B07-10d','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B07-10e：service_role 設任意路徑不受限（管理流程豁免；用後還原） ----------
\c chasing_test_b07 service_role
do $$
declare v text;
begin
  update public.profiles set avatar_path = 'avatars/22222222-2222-2222-2222-222222222222/avatar.jpg'
  where user_id = '11111111-1111-1111-1111-111111111111';
  select avatar_path into v from public.profiles where user_id = '11111111-1111-1111-1111-111111111111';
  update public.profiles set avatar_path = null where user_id = '11111111-1111-1111-1111-111111111111';
  if v = 'avatars/22222222-2222-2222-2222-222222222222/avatar.jpg' then
    insert into public.test_results values ('B07-10e','PASS','service_role 設他人路徑成功（豁免，已還原為 NULL）');
  else insert into public.test_results values ('B07-10e','FAIL','service_role 寫入後值為 '||coalesce(v, 'NULL')); end if;
exception when others then
  insert into public.test_results values ('B07-10e','FAIL','service_role 寫入被拒：'||sqlerrm);
end $$;

-- ---------- B07-10f：B 設 A 的路徑 → 拒絕（反向覆核） ----------
\c chasing_test_b07 tester
do $$
declare v text;
begin
  perform set_config('app.current_user', '22222222-2222-2222-2222-222222222222', false);
  begin
    update public.profiles set avatar_path = 'avatars/11111111-1111-1111-1111-111111111111/avatar.jpg'
    where user_id = '22222222-2222-2222-2222-222222222222';
    insert into public.test_results values ('B07-10f','FAIL','B 設 A 的頭像路徑竟成功');
    return;
  exception when others then
    select avatar_path into v from public.profiles where user_id = '22222222-2222-2222-2222-222222222222';
    if v is null then insert into public.test_results values ('B07-10f','PASS','B 設 A 的頭像路徑被明確拒絕，值仍為 NULL');
    else insert into public.test_results values ('B07-10f','FAIL','拒絕後值變為 '||v); end if;
  end;
exception when others then
  insert into public.test_results values ('B07-10f','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B07-10g：D5-a 空檔名 `avatars/<uid>/`（斜線後無檔名）→ 拒絕 ----------
-- B07-10d 已測空字串與缺斜線的路徑；本項補 D5-a 的缺口：LIKE `%` 可匹配空字串，
-- 舊守衛會放行指向不存在物件的空檔名路徑，新守衛模式 `/_%` 要求至少一字元。
do $$
declare v text;
begin
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  begin
    update public.profiles set avatar_path = 'avatars/11111111-1111-1111-1111-111111111111/'
    where user_id = '11111111-1111-1111-1111-111111111111';
    insert into public.test_results values ('B07-10g','FAIL','空檔名頭像路徑竟寫入成功');
    return;
  exception when others then
    select avatar_path into v from public.profiles where user_id = '11111111-1111-1111-1111-111111111111';
    if v is null then insert into public.test_results values ('B07-10g','PASS','空檔名頭像路徑被明確拒絕，值仍為 NULL：'||left(sqlerrm, 60));
    else insert into public.test_results values ('B07-10g','FAIL','拒絕後值變為 '||v); end if;
  end;
exception when others then
  insert into public.test_results values ('B07-10g','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B07-10h：D5-b 路徑遍歷字串（`..` 路徑段）→ 拒絕 ----------
-- 兩種寫法皆測：`avatars/<自己>/../../<他人>/x.jpg`（`/../`）與
-- `avatars/<自己>/..`（結尾 `/..`）。Storage key 雖為字面字串、不會真的遍歷，
-- 仍須拒絕，避免日後有按路徑解析的程式誤判。
do $$
declare v text; bad boolean := false;
begin
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  begin
    update public.profiles set avatar_path = 'avatars/11111111-1111-1111-1111-111111111111/../../22222222-2222-2222-2222-222222222222/x.jpg'
    where user_id = '11111111-1111-1111-1111-111111111111';
    bad := true;
  exception when others then
    if sqlerrm !~* 'avatars|資料夾' then bad := true; end if;
  end;
  begin
    update public.profiles set avatar_path = 'avatars/11111111-1111-1111-1111-111111111111/..'
    where user_id = '11111111-1111-1111-1111-111111111111';
    bad := true;
  exception when others then
    if sqlerrm !~* 'avatars|資料夾' then bad := true; end if;
  end;
  select avatar_path into v from public.profiles where user_id = '11111111-1111-1111-1111-111111111111';
  if not bad and v is null then insert into public.test_results values ('B07-10h','PASS','兩種 `..` 遍歷路徑皆被拒，值仍為 NULL');
  else insert into public.test_results values ('B07-10h','FAIL','bad='||bad::text||'，值='||coalesce(v, 'NULL')); end if;
exception when others then
  insert into public.test_results values ('B07-10h','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B07-10i：D5-c 路徑長度上限 1024 字元——超長拒絕、恰 1024 放行 ----------
-- 前綴 `avatars/11111111-…/` 為 45 字元；超長例補 1000 字元（共 1045）應被拒；
-- 邊界例補 979 字元（共恰 1024）應放行，寫入後還原為 NULL。
do $$
declare v text; bad boolean := false;
begin
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  begin
    update public.profiles set avatar_path = 'avatars/11111111-1111-1111-1111-111111111111/' || repeat('x', 1000)
    where user_id = '11111111-1111-1111-1111-111111111111';
    bad := true;
  exception when others then
    if sqlerrm !~* '過長|1024' then bad := true; end if;
  end;
  update public.profiles set avatar_path = 'avatars/11111111-1111-1111-1111-111111111111/' || repeat('y', 979)
  where user_id = '11111111-1111-1111-1111-111111111111';
  select avatar_path into v from public.profiles where user_id = '11111111-1111-1111-1111-111111111111';
  if char_length(v) <> 1024 then bad := true; end if;
  update public.profiles set avatar_path = null where user_id = '11111111-1111-1111-1111-111111111111';
  if not bad then insert into public.test_results values ('B07-10i','PASS','1045 字元路徑被拒、恰 1024 字元放行（已還原為 NULL）');
  else insert into public.test_results values ('B07-10i','FAIL','bad='||bad::text||'，邊界寫入後長度='||coalesce(char_length(v)::text, 'NULL')); end if;
exception when others then
  insert into public.test_results values ('B07-10i','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B07-10j：D5-d auth.uid() 為 NULL 時（postgres 經 SQL Editor）→ 拒絕 ----------
-- 以 postgres 角色直接 UPDATE（無 JWT、app.current_user 未設，auth.uid() 為 NULL）：
-- 即使路徑前綴屬該使用者本人，亦須被拒；service_role 豁免見 B07-10e（仍放行）。
\c chasing_test_b07 postgres
do $$
declare v text;
begin
  begin
    update public.profiles set avatar_path = 'avatars/11111111-1111-1111-1111-111111111111/avatar.jpg'
    where user_id = '11111111-1111-1111-1111-111111111111';
    insert into public.test_results values ('B07-10j','FAIL','auth.uid() 為 NULL 時設頭像路徑竟成功');
    return;
  exception when others then
    select avatar_path into v from public.profiles where user_id = '11111111-1111-1111-1111-111111111111';
    if v is null then insert into public.test_results values ('B07-10j','PASS','auth.uid() 為 NULL 時被明確拒絕，值仍為 NULL：'||left(sqlerrm, 60));
    else insert into public.test_results values ('B07-10j','FAIL','拒絕後值變為 '||v); end if;
  end;
exception when others then
  insert into public.test_results values ('B07-10j','FAIL','意外錯誤：'||sqlerrm);
end $$;
\c chasing_test_b07 tester

-- ============================================================
-- F-14：每日建立上限（posts 35／reports 10／conversations 15）
-- 上限數字（B07 修復 D2）：對照庫親手量測基線最大值 posts 22／reports 4／
-- conversations 10，公式「最大值 × 1.5、取整至 5 的倍數」得 35／10／15；
-- 最終數字待產品確認。每對每日 1 條未實作（見成果文件）。
-- ============================================================

-- ---------- B07-14a：posts 每人每日 35 條——第 35 條放行，第 36 條被拒 ----------
do $$
declare n int; i int;
begin
  perform set_config('app.current_user', '10101010-1010-1010-1010-101010101010', false);
  for i in 1..35 loop
    insert into public.posts (author_id, kind, title, body)
    values ('10101010-1010-1010-1010-101010101010', 'free', 'U1 帖 ' || i, '內文');
  end loop;
  select count(*) into n from public.posts
  where author_id = '10101010-1010-1010-1010-101010101010'
    and created_at >= date_trunc('day', now());
  if n <> 35 then
    insert into public.test_results values ('B07-14a','FAIL','35 條寫入後今日計數為 '||n);
    return;
  end if;
  begin
    insert into public.posts (author_id, kind, title, body)
    values ('10101010-1010-1010-1010-101010101010', 'free', 'U1 第 36 帖', '內文');
    insert into public.test_results values ('B07-14a','FAIL','第 36 則帖子竟寫入成功');
    return;
  exception when others then
    if sqlerrm not like '%每人每日最多建立 35 則帖子%' then
      insert into public.test_results values ('B07-14a','FAIL','第 36 條被拒但不是上限訊息：'||left(sqlerrm, 80));
      return;
    end if;
    select count(*) into n from public.posts
    where author_id = '10101010-1010-1010-1010-101010101010'
      and created_at >= date_trunc('day', now());
    if n = 35 then insert into public.test_results values ('B07-14a','PASS','第 35 條放行、第 36 條被上限拒絕，今日計數維持 35');
    else insert into public.test_results values ('B07-14a','FAIL','拒絕後今日計數為 '||n); end if;
  end;
exception when others then
  insert into public.test_results values ('B07-14a','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B07-14b：跨日重置——昨日 20 條不計入今日，今日仍可建 35 條 ----------
-- U4 昨日由 service_role 建 20 條（service_role 可自帶 created_at，不受覆寫觸發器影響），
-- 再由 U4 本人今日建 35 條應全數放行，第 36 條被拒。
\c chasing_test_b07 service_role
do $$
declare i int;
begin
  for i in 1..20 loop
    insert into public.posts (author_id, kind, title, body, created_at)
    values ('c2c2c2c2-c2c2-c2c2-c2c2-c2c2c2c2c2c2', 'free', 'U4 昨日帖 ' || i, '內文', now() - interval '1 day');
  end loop;
end $$;
\c chasing_test_b07 tester
do $$
declare n int; i int;
begin
  perform set_config('app.current_user', 'c2c2c2c2-c2c2-c2c2-c2c2-c2c2c2c2c2c2', false);
  for i in 1..35 loop
    insert into public.posts (author_id, kind, title, body)
    values ('c2c2c2c2-c2c2-c2c2-c2c2-c2c2c2c2c2c2', 'free', 'U4 今日帖 ' || i, '內文');
  end loop;
  select count(*) into n from public.posts
  where author_id = 'c2c2c2c2-c2c2-c2c2-c2c2-c2c2c2c2c2c2'
    and created_at >= date_trunc('day', now());
  if n <> 35 then
    insert into public.test_results values ('B07-14b','FAIL','今日 35 條寫入後今日計數為 '||n);
    return;
  end if;
  begin
    insert into public.posts (author_id, kind, title, body)
    values ('c2c2c2c2-c2c2-c2c2-c2c2-c2c2c2c2c2c2', 'free', 'U4 今日第 36 帖', '內文');
    insert into public.test_results values ('B07-14b','FAIL','今日第 36 則帖子竟寫入成功');
    return;
  exception when others then
    if sqlerrm not like '%每人每日最多建立 35 則帖子%' then
      insert into public.test_results values ('B07-14b','FAIL','今日第 36 條被拒但不是上限訊息：'||left(sqlerrm, 80));
      return;
    end if;
    insert into public.test_results values ('B07-14b','PASS','昨日 20 條不計入今日：今日 35 條放行、第 36 條被拒');
  end;
exception when others then
  insert into public.test_results values ('B07-14b','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B07-14c：reports 每人每日 10 則——第 10 則放行，第 11 則被拒 ----------
do $$
declare n int; i int;
begin
  perform set_config('app.current_user', '10101010-1010-1010-1010-101010101010', false);
  for i in 1..10 loop
    insert into public.reports (reporter_id, target_user_id, type, detail)
    values ('10101010-1010-1010-1010-101010101010', '20202020-2020-2020-2020-202020202020', 'test', 'U1 舉報 ' || i);
  end loop;
  select count(*) into n from public.reports
  where reporter_id = '10101010-1010-1010-1010-101010101010'
    and created_at >= date_trunc('day', now());
  if n <> 10 then
    insert into public.test_results values ('B07-14c','FAIL','10 則寫入後今日計數為 '||n);
    return;
  end if;
  begin
    insert into public.reports (reporter_id, target_user_id, type, detail)
    values ('10101010-1010-1010-1010-101010101010', '20202020-2020-2020-2020-202020202020', 'test', 'U1 第 11 則舉報');
    insert into public.test_results values ('B07-14c','FAIL','第 11 則舉報竟寫入成功');
    return;
  exception when others then
    if sqlerrm not like '%每人每日最多建立 10 則舉報%' then
      insert into public.test_results values ('B07-14c','FAIL','第 11 則被拒但不是上限訊息：'||left(sqlerrm, 80));
      return;
    end if;
    select count(*) into n from public.reports
    where reporter_id = '10101010-1010-1010-1010-101010101010'
      and created_at >= date_trunc('day', now());
    if n = 10 then insert into public.test_results values ('B07-14c','PASS','第 10 則放行、第 11 則被上限拒絕，今日計數維持 10');
    else insert into public.test_results values ('B07-14c','FAIL','拒絕後今日計數為 '||n); end if;
  end;
exception when others then
  insert into public.test_results values ('B07-14c','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B07-14d：conversations 每人每日 15 條——第 15 條放行，第 16 條被拒 ----------
-- U1 向 U2 的 16 篇不同帖子各申請一次（唯一索引要求不同帖子）；第 16 次應被上限拒絕。
do $$
declare n int;
begin
  perform set_config('app.current_user', '10101010-1010-1010-1010-101010101010', false);
  insert into public.conversations (post_id, initiator_id, owner_id) values
    ('aaaaaaaa-1010-4000-8000-000000000010', '10101010-1010-1010-1010-101010101010', '20202020-2020-2020-2020-202020202020'),
    ('aaaaaaaa-1010-4000-8000-000000000011', '10101010-1010-1010-1010-101010101010', '20202020-2020-2020-2020-202020202020'),
    ('aaaaaaaa-1010-4000-8000-000000000012', '10101010-1010-1010-1010-101010101010', '20202020-2020-2020-2020-202020202020'),
    ('aaaaaaaa-1010-4000-8000-000000000013', '10101010-1010-1010-1010-101010101010', '20202020-2020-2020-2020-202020202020'),
    ('aaaaaaaa-1010-4000-8000-000000000014', '10101010-1010-1010-1010-101010101010', '20202020-2020-2020-2020-202020202020'),
    ('aaaaaaaa-1010-4000-8000-000000000015', '10101010-1010-1010-1010-101010101010', '20202020-2020-2020-2020-202020202020'),
    ('aaaaaaaa-1010-4000-8000-000000000016', '10101010-1010-1010-1010-101010101010', '20202020-2020-2020-2020-202020202020'),
    ('aaaaaaaa-1010-4000-8000-000000000017', '10101010-1010-1010-1010-101010101010', '20202020-2020-2020-2020-202020202020'),
    ('aaaaaaaa-1010-4000-8000-000000000018', '10101010-1010-1010-1010-101010101010', '20202020-2020-2020-2020-202020202020'),
    ('aaaaaaaa-1010-4000-8000-000000000019', '10101010-1010-1010-1010-101010101010', '20202020-2020-2020-2020-202020202020'),
    ('aaaaaaaa-1010-4000-8000-000000000021', '10101010-1010-1010-1010-101010101010', '20202020-2020-2020-2020-202020202020'),
    ('aaaaaaaa-1010-4000-8000-000000000022', '10101010-1010-1010-1010-101010101010', '20202020-2020-2020-2020-202020202020'),
    ('aaaaaaaa-1010-4000-8000-000000000023', '10101010-1010-1010-1010-101010101010', '20202020-2020-2020-2020-202020202020'),
    ('aaaaaaaa-1010-4000-8000-000000000024', '10101010-1010-1010-1010-101010101010', '20202020-2020-2020-2020-202020202020'),
    ('aaaaaaaa-1010-4000-8000-000000000020', '10101010-1010-1010-1010-101010101010', '20202020-2020-2020-2020-202020202020');
  select count(*) into n from public.conversations
  where initiator_id = '10101010-1010-1010-1010-101010101010'
    and created_at >= date_trunc('day', now());
  if n <> 15 then
    insert into public.test_results values ('B07-14d','FAIL','15 條寫入後今日計數為 '||n);
    return;
  end if;
  begin
    insert into public.conversations (post_id, initiator_id, owner_id)
    values ('aaaaaaaa-1010-4000-8000-000000000025', '10101010-1010-1010-1010-101010101010', '20202020-2020-2020-2020-202020202020');
    insert into public.test_results values ('B07-14d','FAIL','第 16 條對話竟寫入成功');
    return;
  exception when others then
    if sqlerrm not like '%每人每日最多建立 15 條對話%' then
      insert into public.test_results values ('B07-14d','FAIL','第 16 條被拒但不是上限訊息：'||left(sqlerrm, 80));
      return;
    end if;
    select count(*) into n from public.conversations
    where initiator_id = '10101010-1010-1010-1010-101010101010'
      and created_at >= date_trunc('day', now());
    if n = 15 then insert into public.test_results values ('B07-14d','PASS','第 15 條放行、第 16 條被上限拒絕，今日計數維持 15');
    else insert into public.test_results values ('B07-14d','FAIL','拒絕後今日計數為 '||n); end if;
  end;
exception when others then
  insert into public.test_results values ('B07-14d','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B07-14e：service_role 不受每日上限影響（三表各一） ----------
\c chasing_test_b07 service_role
do $$
declare n int;
begin
  insert into public.posts (author_id, kind, title, body)
  values ('10101010-1010-1010-1010-101010101010', 'free', 'U1 第 36 帖（管理）', '內文');
  insert into public.reports (reporter_id, target_user_id, type, detail)
  values ('10101010-1010-1010-1010-101010101010', '20202020-2020-2020-2020-202020202020', 'test', 'U1 第 11 則舉報（管理）');
  insert into public.conversations (post_id, initiator_id, owner_id)
  values ('aaaaaaaa-1010-4000-8000-000000000025', '10101010-1010-1010-1010-101010101010', '20202020-2020-2020-2020-202020202020');
  select count(*) into n from public.posts
  where author_id = '10101010-1010-1010-1010-101010101010'
    and created_at >= date_trunc('day', now());
  if n <> 36 then
    insert into public.test_results values ('B07-14e','FAIL','service_role 寫帖後今日計數為 '||n||'，預期 36');
    return;
  end if;
  insert into public.test_results values ('B07-14e','PASS','service_role 超限寫入三表皆成功（posts 今日 36 則）');
exception when others then
  insert into public.test_results values ('B07-14e','FAIL','service_role 超限寫入被拒：'||sqlerrm);
end $$;

-- ============================================================
-- F-18：is_admin search_path 鎖定＋管理員政策可重現
-- ============================================================

-- ---------- B07-18a：is_admin() 已鎖定 search_path = public ----------
\c chasing_test_b07 service_role
do $$
declare v text;
begin
  select array_to_string(proconfig, ',') into v
  from pg_proc p join pg_namespace n on n.oid = p.pronamespace
  where n.nspname = 'public' and p.proname = 'is_admin';
  if v is not null and v like '%search_path=public%' then
    insert into public.test_results values ('B07-18a','PASS','is_admin() proconfig 含 search_path=public：'||v);
  else insert into public.test_results values ('B07-18a','FAIL','is_admin() proconfig 為 '||coalesce(v, 'NULL')); end if;
exception when others then
  insert into public.test_results values ('B07-18a','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B07-18b：管理員可 UPDATE reports 狀態（is_admin 鎖定後仍可重現） ----------
-- 取 A 的夾具舉報（reporter=A，狀態 open）；管理員 C（app.is_admin=true）改為 reviewing。
\c chasing_test_b07 tester
do $$
declare v text; rid uuid;
begin
  perform set_config('app.current_user', '33333333-3333-3333-3333-333333333333', false);
  perform set_config('app.is_admin', 'true', false);
  -- 先切管理員身份再查：一般身份查不到他人的舉報列（RLS），須以管理員可讀佇列查 rid。
  select id into rid from public.reports where reporter_id = '11111111-1111-1111-1111-111111111111' limit 1;
  update public.reports set status = 'reviewing', handled_by = '33333333-3333-3333-3333-333333333333', handled_at = now()
  where id = rid;
  select status into v from public.reports where id = rid;
  -- 還原為 open（service_role 豁免守衛），避免影響後續測試對夾具的假設
  perform set_config('app.is_admin', 'false', false);
  if v = 'reviewing' then insert into public.test_results values ('B07-18b','PASS','管理員改舉報狀態為 reviewing 成功（is_admin 鎖定後可重現）');
  else insert into public.test_results values ('B07-18b','FAIL','管理員改狀態後為 '||coalesce(v, 'NULL')); end if;
exception when others then
  insert into public.test_results values ('B07-18b','FAIL','管理員改狀態被拒：'||sqlerrm);
end $$;
\c chasing_test_b07 service_role
update public.reports set status = 'open', handled_by = null, handled_at = null
where reporter_id = '11111111-1111-1111-1111-111111111111';

-- ---------- B07-18c：非管理員 UPDATE reports 狀態 → 0 列 ----------
\c chasing_test_b07 tester
do $$
declare n int; v text; rid uuid;
begin
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  perform set_config('app.is_admin', 'false', false);
  -- 先切 A 身份再查：A 只能讀自己的舉報列。
  select id into rid from public.reports where reporter_id = '11111111-1111-1111-1111-111111111111' limit 1;
  update public.reports set status = 'actioned' where id = rid;
  get diagnostics n = row_count;
  select status into v from public.reports where id = rid;
  if n = 0 and v = 'open' then insert into public.test_results values ('B07-18c','PASS','非管理員改舉報狀態 0 列受影響，狀態仍為 open');
  else insert into public.test_results values ('B07-18c','FAIL','非管理員改了 '||n||' 列，狀態為 '||coalesce(v, 'NULL')); end if;
exception when others then
  insert into public.test_results values ('B07-18c','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B07-18d：管理員可 SELECT audit_log，非管理員 0 列 ----------
do $$
declare n_admin int; n_user int;
begin
  perform set_config('app.current_user', '33333333-3333-3333-3333-333333333333', false);
  perform set_config('app.is_admin', 'true', false);
  select count(*) into n_admin from public.audit_log;
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  perform set_config('app.is_admin', 'false', false);
  select count(*) into n_user from public.audit_log;
  if n_admin >= 1 and n_user = 0 then
    insert into public.test_results values ('B07-18d','PASS','管理員讀 audit_log '||n_admin||' 列，非管理員 0 列');
  else insert into public.test_results values ('B07-18d','FAIL','管理員 '||n_admin||' 列／非管理員 '||n_user||' 列'); end if;
exception when others then
  insert into public.test_results values ('B07-18d','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B07-18e：is_admin() 本身在兩種 session 下回傳正確值 ----------
do $$
declare v_admin boolean; v_user boolean;
begin
  perform set_config('app.current_user', '33333333-3333-3333-3333-333333333333', false);
  perform set_config('app.is_admin', 'true', false);
  select public.is_admin() into v_admin;
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  perform set_config('app.is_admin', 'false', false);
  select public.is_admin() into v_user;
  if v_admin = true and v_user = false then
    insert into public.test_results values ('B07-18e','PASS','is_admin()：管理員 session=true、一般 session=false');
  else insert into public.test_results values ('B07-18e','FAIL','is_admin()：管理員='||coalesce(v_admin::text, 'NULL')||'、一般='||coalesce(v_user::text, 'NULL')); end if;
exception when others then
  insert into public.test_results values ('B07-18e','FAIL','意外錯誤：'||sqlerrm);
end $$;

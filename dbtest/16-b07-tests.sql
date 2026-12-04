-- CHASING V0.2 階段 B — B07 測試（F-09／F-10／F-14／F-18）
-- 執行方式：先以 rebuild-b07.sh 建 chasing_test_b07（0001–0012＋夾具＋基線），
-- 再以 service_role 跑本檔：
--   PGHOST=/tmp PGPORT=5433 psql -d chasing_test_b07 -U service_role -f 16-b07-tests.sql
-- 並行測試另見 16-b07-concurrency.sh（B07-PAR-01～05）。
-- 測試帳號：U1=10101010…（F-14 上限）、U2=20202020…（對話帖主／舉報目標）、
-- U3=13131313…（F-09 新對話）、U4=c2c2c2c2…（F-14 跨日重置）、
-- U6=60606060…／U7=70707070…（F-14-PAIR 情境化，見 B07-14f 前的夾具段）、
-- U8=80808080…／U9=90909090…（B07-14t 總上限與情境限額交互）。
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
-- SEC-09：17 號檔（B07-14u～14ad＋PAR-06～08）不用 U6／U7——U6 在 14 系列
-- 已用 14／15 條對話額度，撞 15 條總上限；17 號檔一律用新對 U20／U21／U22。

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
-- F-14-PAIR（0013）：每帖寫入不同的 event_id（test-ctx-u2-01～16），使
-- B07-14d 的 15 條對話分屬 15 個不同情境、皆合法；若共用同一情境鍵，
-- 第 2 條起即被情境守衛拒絕，14d 的總上限測試無法起手。
insert into public.posts (id, author_id, kind, title, body, status, created_at, event_id) values
  ('aaaaaaaa-1010-4000-8000-000000000010', '20202020-2020-2020-2020-202020202020', 'free', 'U2 帖 1', '內文', 'published', now() - interval '1 day', 'test-ctx-u2-01'),
  ('aaaaaaaa-1010-4000-8000-000000000011', '20202020-2020-2020-2020-202020202020', 'free', 'U2 帖 2', '內文', 'published', now() - interval '1 day', 'test-ctx-u2-02'),
  ('aaaaaaaa-1010-4000-8000-000000000012', '20202020-2020-2020-2020-202020202020', 'free', 'U2 帖 3', '內文', 'published', now() - interval '1 day', 'test-ctx-u2-03'),
  ('aaaaaaaa-1010-4000-8000-000000000013', '20202020-2020-2020-2020-202020202020', 'free', 'U2 帖 4', '內文', 'published', now() - interval '1 day', 'test-ctx-u2-04'),
  ('aaaaaaaa-1010-4000-8000-000000000014', '20202020-2020-2020-2020-202020202020', 'free', 'U2 帖 5', '內文', 'published', now() - interval '1 day', 'test-ctx-u2-05'),
  ('aaaaaaaa-1010-4000-8000-000000000015', '20202020-2020-2020-2020-202020202020', 'free', 'U2 帖 6', '內文', 'published', now() - interval '1 day', 'test-ctx-u2-06'),
  ('aaaaaaaa-1010-4000-8000-000000000016', '20202020-2020-2020-2020-202020202020', 'free', 'U2 帖 7', '內文', 'published', now() - interval '1 day', 'test-ctx-u2-07'),
  ('aaaaaaaa-1010-4000-8000-000000000017', '20202020-2020-2020-2020-202020202020', 'free', 'U2 帖 8', '內文', 'published', now() - interval '1 day', 'test-ctx-u2-08'),
  ('aaaaaaaa-1010-4000-8000-000000000018', '20202020-2020-2020-2020-202020202020', 'free', 'U2 帖 9', '內文', 'published', now() - interval '1 day', 'test-ctx-u2-09'),
  ('aaaaaaaa-1010-4000-8000-000000000019', '20202020-2020-2020-2020-202020202020', 'free', 'U2 帖 10', '內文', 'published', now() - interval '1 day', 'test-ctx-u2-10'),
  ('aaaaaaaa-1010-4000-8000-000000000020', '20202020-2020-2020-2020-202020202020', 'free', 'U2 帖 11', '內文', 'published', now() - interval '1 day', 'test-ctx-u2-11'),
  ('aaaaaaaa-1010-4000-8000-000000000021', '20202020-2020-2020-2020-202020202020', 'free', 'U2 帖 12', '內文', 'published', now() - interval '1 day', 'test-ctx-u2-12'),
  ('aaaaaaaa-1010-4000-8000-000000000022', '20202020-2020-2020-2020-202020202020', 'free', 'U2 帖 13', '內文', 'published', now() - interval '1 day', 'test-ctx-u2-13'),
  ('aaaaaaaa-1010-4000-8000-000000000023', '20202020-2020-2020-2020-202020202020', 'free', 'U2 帖 14', '內文', 'published', now() - interval '1 day', 'test-ctx-u2-14'),
  ('aaaaaaaa-1010-4000-8000-000000000024', '20202020-2020-2020-2020-202020202020', 'free', 'U2 帖 15', '內文', 'published', now() - interval '1 day', 'test-ctx-u2-15'),
  ('aaaaaaaa-1010-4000-8000-000000000025', '20202020-2020-2020-2020-202020202020', 'free', 'U2 帖 16', '內文', 'published', now() - interval '1 day', 'test-ctx-u2-16')
on conflict (id) do nothing;

-- ============================================================
-- F-09：評價只能針對曾被接受過的對話
-- ============================================================

-- ---------- B07-09a：declined→closed（夾具 C5）再評價 → 拒絕 ----------
-- C5：B 向 A 申請、A 拒絕、任一方關閉，was_accepted=false；B 評 A 應被政策拒絕。
-- F-09 暫停期（0013）：拒絕層級改為權限層——訊息須含 permission denied
--（was_accepted 防線的覆蓋由 B07-09c／09d 承接，拒絕層級回到 RLS 的驗證由
-- V0.4 驗收承接）。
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
    if sqlerrm not like '%permission denied%' and sqlerrm not like '%insufficient_privilege%' then
      insert into public.test_results values ('B07-09a','FAIL','評價被拒但不是權限錯誤：'||left(sqlerrm, 80));
      return;
    end if;
    select count(*) into n from public.reviews
    where conversation_id = 'bbbbbbbb-0005-4000-8000-000000000005'
      and reviewer_id = '22222222-2222-2222-2222-222222222222';
    if n = 0 then insert into public.test_results values ('B07-09a','PASS','declined→closed 對話評價被權限層拒絕（42501），未寫入');
    else insert into public.test_results values ('B07-09a','FAIL','拒絕後仍寫入 '||n||' 列'); end if;
  end;
exception when others then
  insert into public.test_results values ('B07-09a','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B07-09b：accepted→closed（R-99 的 0096 對話）再評價 → 暫停期否定測試 ----------
-- F-09 暫停期（0013）：tester 的 reviews INSERT 已被收回，合法評價亦被權限層
-- 拒絕（42501，訊息須含 permission denied），且無列寫入。原預期「評價成功」
-- 移交 V0.4 驗收。0096：D 向 A 申請、A 接受後關閉，was_accepted=true；
-- D 評 A 尚未有人寫（唯一約束是 (conversation_id, reviewer_id)）。
-- 注意：訊息斷言須嚴格——反向探針（16 先於 10 跑、0096 尚不存在）下，寫入
-- 若以其他錯誤（例如外鍵）被拒，不得誤判為 PASS。
do $$
declare n int;
begin
  perform set_config('app.current_user', '44444444-4444-4444-4444-444444444444', false);
  begin
    insert into public.reviews (conversation_id, reviewer_id, reviewee_id, stars, body)
    values ('bbbbbbbb-0096-4000-8000-000000000096', '44444444-4444-4444-4444-444444444444', '11111111-1111-1111-1111-111111111111', 5, '交易順利');
    insert into public.test_results values ('B07-09b','FAIL','暫停期間合法評價竟寫入成功');
    return;
  exception when others then
    if sqlerrm not like '%permission denied%' and sqlerrm not like '%insufficient_privilege%' then
      insert into public.test_results values ('B07-09b','FAIL','評價被拒但不是權限錯誤：'||left(sqlerrm, 80));
      return;
    end if;
  end;
  select count(*) into n from public.reviews
  where conversation_id = 'bbbbbbbb-0096-4000-8000-000000000096'
    and reviewer_id = '44444444-4444-4444-4444-444444444444';
  if n = 0 then insert into public.test_results values ('B07-09b','PASS','暫停期間合法評價被權限層拒絕（42501），未寫入');
  else insert into public.test_results values ('B07-09b','FAIL','拒絕後仍寫入 '||n||' 列'); end if;
exception when others then
  insert into public.test_results values ('B07-09b','FAIL','意外錯誤：'||sqlerrm);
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
-- 用 09d 建好的 0011 對話：U2（帖主）接受 → was_accepted 應為 true；U3 關閉。
-- F-09 暫停期（0013）：評價段改為否定測試——tester 的 reviews INSERT 已被收回，
-- 寫入須在權限層被拒（42501），且無列寫入；「關閉後評價成功」的覆蓋移交 V0.4。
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
  begin
    insert into public.reviews (conversation_id, reviewer_id, reviewee_id, stars, body)
    values ('bbbbbbbb-1010-4000-8000-000000000011', '13131313-1313-1313-1313-131313131313', '20202020-2020-2020-2020-202020202020', 5, '順利完成');
    insert into public.test_results values ('B07-09e','FAIL','暫停期間評價竟寫入成功');
    return;
  exception when others then
    if sqlerrm not like '%permission denied%' and sqlerrm not like '%insufficient_privilege%' then
      insert into public.test_results values ('B07-09e','FAIL','評價被拒但不是權限錯誤：'||left(sqlerrm, 80));
      return;
    end if;
  end;
  select count(*) into n from public.reviews
  where conversation_id = 'bbbbbbbb-1010-4000-8000-000000000011'
    and reviewer_id = '13131313-1313-1313-1313-131313131313';
  if n = 0 then insert into public.test_results values ('B07-09e','PASS','合法接受置 was_accepted=true，關閉後評價被權限層拒絕（42501），未寫入');
  else insert into public.test_results values ('B07-09e','FAIL','拒絕後仍寫入 '||n||' 列'); end if;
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
-- U3 對 U2 帖 3 申請，U2 拒絕，U3 關閉，was_accepted 應為 false；U3 評 U2 被拒。
-- F-14-PAIR（0013）：對話須用帖 3——帖 2 已有 09f 的 service_role 對話
--（U3→U2、closed、當日建立，closed 仍計當日額度），同日再建即被情境守衛擋下。
-- F-09 暫停期（0013）：拒絕層級改為權限層——訊息須含 permission denied
--（was_accepted 防線的覆蓋由 B07-09c／09d 承接）。
\c chasing_test_b07 tester
do $$
declare v boolean; n int;
begin
  perform set_config('app.current_user', '13131313-1313-1313-1313-131313131313', false);
  insert into public.conversations (id, post_id, initiator_id, owner_id)
  values ('bbbbbbbb-1010-4000-8000-000000000013', 'aaaaaaaa-1010-4000-8000-000000000012',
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
    if sqlerrm not like '%permission denied%' and sqlerrm not like '%insufficient_privilege%' then
      insert into public.test_results values ('B07-09g','FAIL','評價被拒但不是權限錯誤：'||left(sqlerrm, 80));
      return;
    end if;
    select count(*) into n from public.reviews
    where conversation_id = 'bbbbbbbb-1010-4000-8000-000000000013'
      and reviewer_id = '13131313-1313-1313-1313-131313131313';
    if n = 0 then insert into public.test_results values ('B07-09g','PASS','declined→closed 新對話評價被權限層拒絕（42501），was_accepted=false，未寫入');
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
-- 最終數字待產品確認。
-- F-14-PAIR（0013，情境化計數）：同對同情境同 UTC 日 1 條、雙向共用、
-- pending／accepted／declined／closed 全計、成功建立後關閉不退額度、
-- 未成功不消耗、次日可重申請但受未結束對話約束、同一情境有未結束對話時
-- 跨日亦不得重建；未連結帖子以 'standalone:' || post_id 為獨立情境鍵
--（D-3）。B07-14f～14t 覆蓋情境化規則；B07-PAR-02～05（並行檔）覆蓋競態。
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
-- F-14-PAIR 情境化夾具：U6／U7／U8／U9＋情境帖（service_role）
-- U6=60606060…（主要申請人）、U7=70707070…（帖主）、U8=80808080…／
-- U9=90909090…（B07-14t 總上限與情境限額交互用對）。全庫 grep 確認無重用。
-- 帖子皆由 service_role 直接寫入已發布、created_at 為昨日（不佔用帖主今日
-- 帖子額度）；每帖 event_id 即其情境鍵（未連結者 NULL，走 D-3 fallback）。
-- 14a6 例外由 U6 撰寫（14h 反向申請須向 U6 的帖子提出，F-02 要求
-- owner_id 為帖子作者）；14b6～14c5 由 U9 撰寫（14t 的 U8→U9 用對）。
-- U6 今日成功建立數預算：14f 1＋14g 2＋14h 1＋14i 1＋14k 1＋14l 2＋
-- 14o 1（翻轉後舊對話移為昨日，僅新申請計入今日）＋14p 1＋14q 1＋14r 2＝13，
-- 未超 15 條總上限；14t 用 U8／U9 另起。
-- ============================================================
\c chasing_test_b07 service_role
insert into auth.users (id, email) values
  ('60606060-6060-6060-6060-606060606060', 'u6@test.local'),
  ('70707070-7070-7070-7070-707070707070', 'u7@test.local'),
  ('80808080-8080-8080-8080-808080808080', 'u8@test.local'),
  ('90909090-9090-9090-9090-909090909090', 'u9@test.local')
on conflict (id) do nothing;
insert into public.posts (id, author_id, kind, title, body, status, created_at, event_id) values
  ('aaaaaaaa-14a1-4000-8000-0000000000a1', '70707070-7070-7070-7070-707070707070', 'free', '14f 帖 1', '內文', 'published', now() - interval '1 day', 'test-ctx-14f'),
  ('aaaaaaaa-14a2-4000-8000-0000000000a2', '70707070-7070-7070-7070-707070707070', 'free', '14f 帖 2', '內文', 'published', now() - interval '1 day', 'test-ctx-14f'),
  ('aaaaaaaa-14a3-4000-8000-0000000000a3', '70707070-7070-7070-7070-707070707070', 'free', '14g 帖 A', '內文', 'published', now() - interval '1 day', 'test-ctx-14g-a'),
  ('aaaaaaaa-14a4-4000-8000-0000000000a4', '70707070-7070-7070-7070-707070707070', 'free', '14g 帖 B', '內文', 'published', now() - interval '1 day', 'test-ctx-14g-b'),
  ('aaaaaaaa-14a5-4000-8000-0000000000a5', '70707070-7070-7070-7070-707070707070', 'free', '14h 帖 1', '內文', 'published', now() - interval '1 day', 'test-ctx-14h'),
  ('aaaaaaaa-14a6-4000-8000-0000000000a6', '60606060-6060-6060-6060-606060606060', 'free', '14h 帖 2（U6）', '內文', 'published', now() - interval '1 day', 'test-ctx-14h'),
  ('aaaaaaaa-14a7-4000-8000-0000000000a7', '70707070-7070-7070-7070-707070707070', 'free', '14i 帖', '內文', 'published', now() - interval '1 day', 'test-ctx-14i'),
  ('aaaaaaaa-14a8-4000-8000-0000000000a8', '70707070-7070-7070-7070-707070707070', 'free', '14j 帖', '內文', 'published', now() - interval '1 day', 'test-ctx-14j'),
  ('aaaaaaaa-14a9-4000-8000-0000000000a9', '70707070-7070-7070-7070-707070707070', 'free', '14k 帖', '內文', 'published', now() - interval '1 day', 'test-ctx-14k'),
  ('aaaaaaaa-14aa-4000-8000-0000000000aa', '70707070-7070-7070-7070-707070707070', 'free', '14l 未連結帖 1', '內文', 'published', now() - interval '1 day', null),
  ('aaaaaaaa-14ab-4000-8000-0000000000ab', '70707070-7070-7070-7070-707070707070', 'free', '14l 未連結帖 2', '內文', 'published', now() - interval '1 day', null),
  ('aaaaaaaa-14ac-4000-8000-0000000000ac', '70707070-7070-7070-7070-707070707070', 'free', '14m 帖', '內文', 'published', now() - interval '1 day', 'test-ctx-14m'),
  ('aaaaaaaa-14ad-4000-8000-0000000000ad', '70707070-7070-7070-7070-707070707070', 'free', '14n 帖', '內文', 'published', now() - interval '1 day', 'test-ctx-14n'),
  ('aaaaaaaa-14ae-4000-8000-0000000000ae', '70707070-7070-7070-7070-707070707070', 'free', '14o 帖', '內文', 'published', now() - interval '1 day', 'test-ctx-14o'),
  ('aaaaaaaa-14af-4000-8000-0000000000af', '70707070-7070-7070-7070-707070707070', 'free', '14p 帖', '內文', 'published', now() - interval '1 day', 'test-ctx-14p'),
  ('aaaaaaaa-14b0-4000-8000-0000000000b0', '70707070-7070-7070-7070-707070707070', 'free', '14q 帖 1', '內文', 'published', now() - interval '1 day', 'test-ctx-14q'),
  ('aaaaaaaa-14b1-4000-8000-0000000000b1', '70707070-7070-7070-7070-707070707070', 'free', '14q 帖 2', '內文', 'published', now() - interval '1 day', 'test-ctx-14q'),
  ('aaaaaaaa-14b2-4000-8000-0000000000b2', '70707070-7070-7070-7070-707070707070', 'free', '14r 帖 1', '內文', 'published', now() - interval '1 day', 'test-ctx-14r'),
  ('aaaaaaaa-14b3-4000-8000-0000000000b3', '70707070-7070-7070-7070-707070707070', 'free', '14r 帖 2', '內文', 'published', now() - interval '1 day', 'test-ctx-14r'),
  ('aaaaaaaa-14b4-4000-8000-0000000000b4', '70707070-7070-7070-7070-707070707070', 'free', '14s 帖 1', '內文', 'published', now() - interval '1 day', 'test-ctx-14s'),
  ('aaaaaaaa-14b5-4000-8000-0000000000b5', '70707070-7070-7070-7070-707070707070', 'free', '14s 帖 2', '內文', 'published', now() - interval '1 day', 'test-ctx-14s'),
  ('aaaaaaaa-14b6-4000-8000-0000000000b6', '90909090-9090-9090-9090-909090909090', 'free', '14t 帖 01', '內文', 'published', now() - interval '1 day', 'test-ctx-14t-01'),
  ('aaaaaaaa-14b7-4000-8000-0000000000b7', '90909090-9090-9090-9090-909090909090', 'free', '14t 帖 02', '內文', 'published', now() - interval '1 day', 'test-ctx-14t-02'),
  ('aaaaaaaa-14b8-4000-8000-0000000000b8', '90909090-9090-9090-9090-909090909090', 'free', '14t 帖 03', '內文', 'published', now() - interval '1 day', 'test-ctx-14t-03'),
  ('aaaaaaaa-14b9-4000-8000-0000000000b9', '90909090-9090-9090-9090-909090909090', 'free', '14t 帖 04', '內文', 'published', now() - interval '1 day', 'test-ctx-14t-04'),
  ('aaaaaaaa-14ba-4000-8000-0000000000ba', '90909090-9090-9090-9090-909090909090', 'free', '14t 帖 05', '內文', 'published', now() - interval '1 day', 'test-ctx-14t-05'),
  ('aaaaaaaa-14bb-4000-8000-0000000000bb', '90909090-9090-9090-9090-909090909090', 'free', '14t 帖 06', '內文', 'published', now() - interval '1 day', 'test-ctx-14t-06'),
  ('aaaaaaaa-14bc-4000-8000-0000000000bc', '90909090-9090-9090-9090-909090909090', 'free', '14t 帖 07', '內文', 'published', now() - interval '1 day', 'test-ctx-14t-07'),
  ('aaaaaaaa-14bd-4000-8000-0000000000bd', '90909090-9090-9090-9090-909090909090', 'free', '14t 帖 08', '內文', 'published', now() - interval '1 day', 'test-ctx-14t-08'),
  ('aaaaaaaa-14be-4000-8000-0000000000be', '90909090-9090-9090-9090-909090909090', 'free', '14t 帖 09', '內文', 'published', now() - interval '1 day', 'test-ctx-14t-09'),
  ('aaaaaaaa-14bf-4000-8000-0000000000bf', '90909090-9090-9090-9090-909090909090', 'free', '14t 帖 10', '內文', 'published', now() - interval '1 day', 'test-ctx-14t-10'),
  ('aaaaaaaa-14c0-4000-8000-0000000000c0', '90909090-9090-9090-9090-909090909090', 'free', '14t 帖 11', '內文', 'published', now() - interval '1 day', 'test-ctx-14t-11'),
  ('aaaaaaaa-14c1-4000-8000-0000000000c1', '90909090-9090-9090-9090-909090909090', 'free', '14t 帖 12', '內文', 'published', now() - interval '1 day', 'test-ctx-14t-12'),
  ('aaaaaaaa-14c2-4000-8000-0000000000c2', '90909090-9090-9090-9090-909090909090', 'free', '14t 帖 13', '內文', 'published', now() - interval '1 day', 'test-ctx-14t-13'),
  ('aaaaaaaa-14c3-4000-8000-0000000000c3', '90909090-9090-9090-9090-909090909090', 'free', '14t 帖 14', '內文', 'published', now() - interval '1 day', 'test-ctx-14t-14'),
  ('aaaaaaaa-14c4-4000-8000-0000000000c4', '90909090-9090-9090-9090-909090909090', 'free', '14t 帖 15', '內文', 'published', now() - interval '1 day', 'test-ctx-14t-15'),
  ('aaaaaaaa-14c5-4000-8000-0000000000c5', '90909090-9090-9090-9090-909090909090', 'free', '14t 帖 16', '內文', 'published', now() - interval '1 day', 'test-ctx-14t-16')
on conflict (id) do nothing;

-- ---------- B07-14f：同對同情境第 2 條 → [F14_CTX_DAILY]（關閉後亦不退額度） ----------
-- U6→U7 在情境 test-ctx-14f 的帖 1 申請→接受→關閉；同日同對同情境在帖 2
-- 再申請，應被情境日計數拒絕（closed 仍計）。
\c chasing_test_b07 tester
do $$
declare n int; k text;
begin
  perform set_config('app.current_user', '60606060-6060-6060-6060-606060606060', false);
  insert into public.conversations (id, post_id, initiator_id, owner_id)
  values ('bbbbbbbb-14d1-4000-8000-0000000000d1', 'aaaaaaaa-14a1-4000-8000-0000000000a1',
          '60606060-6060-6060-6060-606060606060', '70707070-7070-7070-7070-707070707070');
  perform set_config('app.current_user', '70707070-7070-7070-7070-707070707070', false);
  update public.conversations set status = 'accepted' where id = 'bbbbbbbb-14d1-4000-8000-0000000000d1';
  perform set_config('app.current_user', '60606060-6060-6060-6060-606060606060', false);
  update public.conversations set status = 'closed' where id = 'bbbbbbbb-14d1-4000-8000-0000000000d1';
  select context_key into k from public.conversations where id = 'bbbbbbbb-14d1-4000-8000-0000000000d1';
  if k <> 'evt:test-ctx-14f' then
    insert into public.test_results values ('B07-14f','FAIL','情境鍵派生為 '||coalesce(k, 'NULL')||'，預期 evt:test-ctx-14f');
    return;
  end if;
  begin
    insert into public.conversations (post_id, initiator_id, owner_id)
    values ('aaaaaaaa-14a2-4000-8000-0000000000a2', '60606060-6060-6060-6060-606060606060', '70707070-7070-7070-7070-707070707070');
    insert into public.test_results values ('B07-14f','FAIL','同對同情境第 2 條竟寫入成功');
    return;
  exception when others then
    if sqlerrm not like '%[F14_CTX_DAILY]%' then
      insert into public.test_results values ('B07-14f','FAIL','第 2 條被拒但不是情境日上限：'||left(sqlerrm, 80));
      return;
    end if;
  end;
  select count(*) into n from public.conversations
  where initiator_id = '60606060-6060-6060-6060-606060606060'
    and context_key = 'evt:test-ctx-14f' and created_at >= date_trunc('day', now());
  if n = 1 then insert into public.test_results values ('B07-14f','PASS','同對同情境第 2 條被 [F14_CTX_DAILY] 拒絕，關閉不退額度，當日該情境仍為 1 條');
  else insert into public.test_results values ('B07-14f','FAIL','拒絕後該情境當日計數為 '||n||'，預期 1'); end if;
exception when others then
  insert into public.test_results values ('B07-14f','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B07-14g：不同情境兩條皆放行 ----------
-- U6→U7 在兩個不同情境（test-ctx-14g-a／b）各申請一次，皆應放行（pending 保留）。
do $$
declare n int;
begin
  perform set_config('app.current_user', '60606060-6060-6060-6060-606060606060', false);
  insert into public.conversations (id, post_id, initiator_id, owner_id)
  values ('bbbbbbbb-14d2-4000-8000-0000000000d2', 'aaaaaaaa-14a3-4000-8000-0000000000a3',
          '60606060-6060-6060-6060-606060606060', '70707070-7070-7070-7070-707070707070');
  insert into public.conversations (id, post_id, initiator_id, owner_id)
  values ('bbbbbbbb-14d3-4000-8000-0000000000d3', 'aaaaaaaa-14a4-4000-8000-0000000000a4',
          '60606060-6060-6060-6060-606060606060', '70707070-7070-7070-7070-707070707070');
  select count(*) into n from public.conversations
  where initiator_id = '60606060-6060-6060-6060-606060606060'
    and created_at >= date_trunc('day', now())
    and context_key in ('evt:test-ctx-14g-a', 'evt:test-ctx-14g-b');
  if n = 2 then insert into public.test_results values ('B07-14g','PASS','不同情境兩條皆放行（情境鍵各自獨立計數）');
  else insert into public.test_results values ('B07-14g','FAIL','不同情境寫入後計數為 '||n||'，預期 2'); end if;
exception when others then
  insert into public.test_results values ('B07-14g','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B07-14h：反向申請——未結束時 [F14_CTX_OPEN]，關閉後同日 [F14_CTX_DAILY] ----------
-- U6→U7 在情境 test-ctx-14h 申請（pending）；反向 U7→U6 在同情境帖 2
--（U6 的帖子，F-02 要求 owner 為帖子作者）申請，應先被未結束對話擋下；
-- 關閉第 1 條後反向再申請，改被情境日計數擋下（雙向共用當日額度）。
do $$
begin
  perform set_config('app.current_user', '60606060-6060-6060-6060-606060606060', false);
  insert into public.conversations (id, post_id, initiator_id, owner_id)
  values ('bbbbbbbb-14d4-4000-8000-0000000000d4', 'aaaaaaaa-14a5-4000-8000-0000000000a5',
          '60606060-6060-6060-6060-606060606060', '70707070-7070-7070-7070-707070707070');
  perform set_config('app.current_user', '70707070-7070-7070-7070-707070707070', false);
  begin
    insert into public.conversations (post_id, initiator_id, owner_id)
    values ('aaaaaaaa-14a6-4000-8000-0000000000a6', '70707070-7070-7070-7070-707070707070', '60606060-6060-6060-6060-606060606060');
    insert into public.test_results values ('B07-14h','FAIL','反向申請竟寫入成功');
    return;
  exception when others then
    if sqlerrm not like '%[F14_CTX_OPEN]%' then
      insert into public.test_results values ('B07-14h','FAIL','反向被拒但不是未結束對話：'||left(sqlerrm, 80));
      return;
    end if;
  end;
  perform set_config('app.current_user', '60606060-6060-6060-6060-606060606060', false);
  update public.conversations set status = 'closed' where id = 'bbbbbbbb-14d4-4000-8000-0000000000d4';
  perform set_config('app.current_user', '70707070-7070-7070-7070-707070707070', false);
  begin
    insert into public.conversations (post_id, initiator_id, owner_id)
    values ('aaaaaaaa-14a6-4000-8000-0000000000a6', '70707070-7070-7070-7070-707070707070', '60606060-6060-6060-6060-606060606060');
    insert into public.test_results values ('B07-14h','FAIL','關閉後反向申請竟寫入成功');
    return;
  exception when others then
    if sqlerrm not like '%[F14_CTX_DAILY]%' then
      insert into public.test_results values ('B07-14h','FAIL','關閉後反向被拒但不是情境日上限：'||left(sqlerrm, 80));
      return;
    end if;
  end;
  insert into public.test_results values ('B07-14h','PASS','反向申請：未結束對話時 [F14_CTX_OPEN]，關閉後同日 [F14_CTX_DAILY]（雙向共用）');
exception when others then
  insert into public.test_results values ('B07-14h','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B07-14i：跨日重置——昨日已關閉對話不計入今日，今日重申請放行 ----------
-- service_role 以昨日日期建立並關閉一條（夾具回填）；tester 今日在同情境
-- 重申請應放行。
\c chasing_test_b07 service_role
insert into public.conversations (id, post_id, initiator_id, owner_id, status, created_at)
values ('bbbbbbbb-14d5-4000-8000-0000000000d5', 'aaaaaaaa-14a7-4000-8000-0000000000a7',
        '60606060-6060-6060-6060-606060606060', '70707070-7070-7070-7070-707070707070', 'closed', now() - interval '1 day');
\c chasing_test_b07 tester
do $$
declare n int; k text;
begin
  perform set_config('app.current_user', '60606060-6060-6060-6060-606060606060', false);
  insert into public.conversations (id, post_id, initiator_id, owner_id)
  values ('bbbbbbbb-14d6-4000-8000-0000000000d6', 'aaaaaaaa-14a7-4000-8000-0000000000a7',
          '60606060-6060-6060-6060-606060606060', '70707070-7070-7070-7070-707070707070');
  select context_key into k from public.conversations where id = 'bbbbbbbb-14d6-4000-8000-0000000000d6';
  select count(*) into n from public.conversations
  where initiator_id = '60606060-6060-6060-6060-606060606060'
    and context_key = 'evt:test-ctx-14i' and created_at >= date_trunc('day', now());
  if k = 'evt:test-ctx-14i' and n = 1 then insert into public.test_results values ('B07-14i','PASS','昨日已關閉對話不計入今日：今日重申請放行，當日該情境為 1 條');
  else insert into public.test_results values ('B07-14i','FAIL','今日重申請後情境鍵／當日計數為 '||coalesce(k, 'NULL')||'／'||n||'，預期 evt:test-ctx-14i／1'); end if;
exception when others then
  insert into public.test_results values ('B07-14i','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B07-14j：昨日未結束對話跨日仍擋住重申請 [F14_CTX_OPEN] ----------
-- service_role 以昨日日期建立一條 pending（未關閉）；tester 今日在同情境
-- 重申請，應被未結束對話擋下（未結束約束無日期限制）。
\c chasing_test_b07 service_role
insert into public.conversations (id, post_id, initiator_id, owner_id, status, created_at)
values ('bbbbbbbb-14d7-4000-8000-0000000000d7', 'aaaaaaaa-14a8-4000-8000-0000000000a8',
        '60606060-6060-6060-6060-606060606060', '70707070-7070-7070-7070-707070707070', 'pending', now() - interval '1 day');
\c chasing_test_b07 tester
do $$
begin
  perform set_config('app.current_user', '60606060-6060-6060-6060-606060606060', false);
  begin
    insert into public.conversations (post_id, initiator_id, owner_id)
    values ('aaaaaaaa-14a8-4000-8000-0000000000a8', '60606060-6060-6060-6060-606060606060', '70707070-7070-7070-7070-707070707070');
    insert into public.test_results values ('B07-14j','FAIL','昨日未結束對話尚在，今日重申請竟寫入成功');
    return;
  exception when others then
    if sqlerrm not like '%[F14_CTX_OPEN]%' then
      insert into public.test_results values ('B07-14j','FAIL','重申請被拒但不是未結束對話：'||left(sqlerrm, 80));
      return;
    end if;
  end;
  insert into public.test_results values ('B07-14j','PASS','昨日未結束對話（pending）跨日仍擋住重申請 [F14_CTX_OPEN]');
exception when others then
  insert into public.test_results values ('B07-14j','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B07-14k：昨日被拒且關閉後，今日重申請放行 ----------
-- service_role 以昨日日期建立一條 pending；tester 今日由帖主拒絕、申請人關閉
-- 後重申請，應放行（昨日列不計當日額度、已關閉無未結束對話）。
\c chasing_test_b07 service_role
insert into public.conversations (id, post_id, initiator_id, owner_id, status, created_at)
values ('bbbbbbbb-14d8-4000-8000-0000000000d8', 'aaaaaaaa-14a9-4000-8000-0000000000a9',
        '60606060-6060-6060-6060-606060606060', '70707070-7070-7070-7070-707070707070', 'pending', now() - interval '1 day');
\c chasing_test_b07 tester
do $$
declare n int;
begin
  perform set_config('app.current_user', '70707070-7070-7070-7070-707070707070', false);
  update public.conversations set status = 'declined' where id = 'bbbbbbbb-14d8-4000-8000-0000000000d8';
  perform set_config('app.current_user', '60606060-6060-6060-6060-606060606060', false);
  update public.conversations set status = 'closed' where id = 'bbbbbbbb-14d8-4000-8000-0000000000d8';
  insert into public.conversations (id, post_id, initiator_id, owner_id)
  values ('bbbbbbbb-14d9-4000-8000-0000000000d9', 'aaaaaaaa-14a9-4000-8000-0000000000a9',
          '60606060-6060-6060-6060-606060606060', '70707070-7070-7070-7070-707070707070');
  select count(*) into n from public.conversations
  where initiator_id = '60606060-6060-6060-6060-606060606060'
    and context_key = 'evt:test-ctx-14k' and created_at >= date_trunc('day', now());
  if n = 1 then insert into public.test_results values ('B07-14k','PASS','昨日被拒且關閉後，今日重申請放行，當日該情境為 1 條');
  else insert into public.test_results values ('B07-14k','FAIL','今日重申請後當日計數為 '||n||'，預期 1'); end if;
exception when others then
  insert into public.test_results values ('B07-14k','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B07-14l：未連結帖子以獨立鍵放行（D-3 fallback） ----------
-- 兩篇未連結帖子（event_id NULL）各申請一次皆放行（情境鍵分別為
-- 'standalone:' || post_id）；同一帖第 2 條被 [F14_CTX_DAILY] 拒絕。
do $$
declare k1 text; k2 text;
begin
  perform set_config('app.current_user', '60606060-6060-6060-6060-606060606060', false);
  insert into public.conversations (id, post_id, initiator_id, owner_id)
  values ('bbbbbbbb-14da-4000-8000-0000000000da', 'aaaaaaaa-14aa-4000-8000-0000000000aa',
          '60606060-6060-6060-6060-606060606060', '70707070-7070-7070-7070-707070707070');
  select context_key into k1 from public.conversations where id = 'bbbbbbbb-14da-4000-8000-0000000000da';
  if k1 <> 'standalone:aaaaaaaa-14aa-4000-8000-0000000000aa' then
    insert into public.test_results values ('B07-14l','FAIL','未連結帖 1 情境鍵為 '||coalesce(k1, 'NULL')||'，預期 standalone:aaaaaaaa-14aa-4000-8000-0000000000aa');
    return;
  end if;
  update public.conversations set status = 'closed' where id = 'bbbbbbbb-14da-4000-8000-0000000000da';
  insert into public.conversations (id, post_id, initiator_id, owner_id)
  values ('bbbbbbbb-14db-4000-8000-0000000000db', 'aaaaaaaa-14ab-4000-8000-0000000000ab',
          '60606060-6060-6060-6060-606060606060', '70707070-7070-7070-7070-707070707070');
  select context_key into k2 from public.conversations where id = 'bbbbbbbb-14db-4000-8000-0000000000db';
  if k2 <> 'standalone:aaaaaaaa-14ab-4000-8000-0000000000ab' then
    insert into public.test_results values ('B07-14l','FAIL','未連結帖 2 情境鍵為 '||coalesce(k2, 'NULL')||'，預期 standalone:aaaaaaaa-14ab-4000-8000-0000000000ab');
    return;
  end if;
  begin
    insert into public.conversations (post_id, initiator_id, owner_id)
    values ('aaaaaaaa-14aa-4000-8000-0000000000aa', '60606060-6060-6060-6060-606060606060', '70707070-7070-7070-7070-707070707070');
    insert into public.test_results values ('B07-14l','FAIL','同一未連結帖子第 2 條竟寫入成功');
    return;
  exception when others then
    if sqlerrm not like '%[F14_CTX_DAILY]%' then
      insert into public.test_results values ('B07-14l','FAIL','同一帖重申請被拒但不是情境日上限：'||left(sqlerrm, 80));
      return;
    end if;
  end;
  insert into public.test_results values ('B07-14l','PASS','未連結帖子以獨立鍵放行（兩帖皆可建），同一帖第 2 條被 [F14_CTX_DAILY] 拒絕');
exception when others then
  insert into public.test_results values ('B07-14l','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B07-14m：自帶 context_key 寫入 → [F14_CTX_TAMPER] ----------
do $$
declare n int;
begin
  perform set_config('app.current_user', '60606060-6060-6060-6060-606060606060', false);
  begin
    insert into public.conversations (post_id, initiator_id, owner_id, context_key)
    values ('aaaaaaaa-14ac-4000-8000-0000000000ac', '60606060-6060-6060-6060-606060606060', '70707070-7070-7070-7070-707070707070', 'evt:forged');
    insert into public.test_results values ('B07-14m','FAIL','自帶情境鍵竟寫入成功');
    return;
  exception when others then
    if sqlerrm not like '%[F14_CTX_TAMPER]%' then
      insert into public.test_results values ('B07-14m','FAIL','自帶情境鍵被拒但不是偽造：'||left(sqlerrm, 80));
      return;
    end if;
  end;
  select count(*) into n from public.conversations
  where post_id = 'aaaaaaaa-14ac-4000-8000-0000000000ac'
    and initiator_id = '60606060-6060-6060-6060-606060606060';
  if n = 0 then insert into public.test_results values ('B07-14m','PASS','自帶情境鍵被 [F14_CTX_TAMPER] 拒絕，未寫入');
  else insert into public.test_results values ('B07-14m','FAIL','拒絕後仍寫入 '||n||' 列'); end if;
exception when others then
  insert into public.test_results values ('B07-14m','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B07-14n：新增自帶／修改 event_id → [F14_CTX_TAMPER] ----------
do $$
declare e text;
begin
  perform set_config('app.current_user', '70707070-7070-7070-7070-707070707070', false);
  begin
    insert into public.posts (author_id, kind, title, body, event_id)
    values ('70707070-7070-7070-7070-707070707070', 'free', '14n 偽造情境帖', '內文', 'test-ctx-forged');
    insert into public.test_results values ('B07-14n','FAIL','自帶 event_id 新增帖子竟成功');
    return;
  exception when others then
    if sqlerrm not like '%[F14_CTX_TAMPER]%' then
      insert into public.test_results values ('B07-14n','FAIL','自帶 event_id 被拒但不是偽造：'||left(sqlerrm, 80));
      return;
    end if;
  end;
  begin
    update public.posts set event_id = 'test-ctx-forged' where id = 'aaaaaaaa-14ad-4000-8000-0000000000ad';
    insert into public.test_results values ('B07-14n','FAIL','改 event_id 竟成功');
    return;
  exception when others then
    if sqlerrm not like '%[F14_CTX_TAMPER]%' then
      insert into public.test_results values ('B07-14n','FAIL','改 event_id 被拒但不是偽造：'||left(sqlerrm, 80));
      return;
    end if;
  end;
  select event_id into e from public.posts where id = 'aaaaaaaa-14ad-4000-8000-0000000000ad';
  if e = 'test-ctx-14n' then insert into public.test_results values ('B07-14n','PASS','新增自帶／修改 event_id 皆被 [F14_CTX_TAMPER] 拒絕，值不變');
  else insert into public.test_results values ('B07-14n','FAIL','改 event_id 後值為 '||coalesce(e, 'NULL')); end if;
exception when others then
  insert into public.test_results values ('B07-14n','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B07-14o：版本化重新關聯——直接改 event_id → [F14_CTX_RELINK]；唯一入口 relink_post_event() ----------
-- 三段式（tester／service_role／tester＋service_role／tester；後段先檢查前段是否已記 FAIL，避免
-- test_results 主鍵衝突）。SEC-09 翻轉（修復的定義本身；待 PM 批准，見 D-PEND-02）：
-- 第 1 段 tester 建對話（情境鍵 evt:test-ctx-14o），直接改鍵被 [F14_CTX_TAMPER] 拒絕（不變）；
-- 第 2 段 service_role 直接 UPDATE posts.event_id → [F14_CTX_RELINK] 拒絕、值不變、無稽核列，
--   再走 relink_post_event(A→B) 成功：別名列＋兩列稽核列（alias／post link）皆有，舊對話鍵不變；
-- 第 3 段 tester 關閉舊對話後同日新申請 → [F14_CTX_DAILY] 拒絕（別名歸併：舊鍵屬新 canonical
--   的等價鍵集合，當日已計 1 條）；再由 service_role 把舊對話 created_at 移為昨日，
--   重申請放行、鍵為 canonical evt:test-ctx-14o-changed。
\c chasing_test_b07 tester
do $$
declare k text;
begin
  perform set_config('app.current_user', '60606060-6060-6060-6060-606060606060', false);
  insert into public.conversations (id, post_id, initiator_id, owner_id)
  values ('bbbbbbbb-14dc-4000-8000-0000000000dc', 'aaaaaaaa-14ae-4000-8000-0000000000ae',
          '60606060-6060-6060-6060-606060606060', '70707070-7070-7070-7070-707070707070');
  select context_key into k from public.conversations where id = 'bbbbbbbb-14dc-4000-8000-0000000000dc';
  if k <> 'evt:test-ctx-14o' then
    insert into public.test_results values ('B07-14o','FAIL','情境鍵派生為 '||coalesce(k, 'NULL')||'，預期 evt:test-ctx-14o');
    return;
  end if;
  begin
    update public.conversations set context_key = 'evt:forged' where id = 'bbbbbbbb-14dc-4000-8000-0000000000dc';
    insert into public.test_results values ('B07-14o','FAIL','直接改情境鍵竟成功');
    return;
  exception when others then
    if sqlerrm not like '%[F14_CTX_TAMPER]%' then
      insert into public.test_results values ('B07-14o','FAIL','改情境鍵被拒但不是偽造：'||left(sqlerrm, 80));
      return;
    end if;
  end;
  select context_key into k from public.conversations where id = 'bbbbbbbb-14dc-4000-8000-0000000000dc';
  if k <> 'evt:test-ctx-14o' then
    insert into public.test_results values ('B07-14o','FAIL','拒絕後情境鍵變為 '||coalesce(k, 'NULL'));
    return;
  end if;
exception when others then
  insert into public.test_results values ('B07-14o','FAIL','意外錯誤：'||sqlerrm);
end $$;
\c chasing_test_b07 service_role
do $$
declare k text; n int; v_ret text; v_ev text; v_alias int; v_audit_alias int; v_audit_link int;
begin
  select count(*) into n from public.test_results where test_id = 'B07-14o' and status = 'FAIL';
  if n > 0 then return; end if;
  -- (a) 直接改寫 event_id → [F14_CTX_RELINK]，值不變、無稽核列。
  begin
    update public.posts set event_id = 'test-ctx-14o-changed' where id = 'aaaaaaaa-14ae-4000-8000-0000000000ae';
    insert into public.test_results values ('B07-14o','FAIL','service_role 直接改 event_id 竟成功（應走版本化程序）');
    return;
  exception when others then
    if sqlerrm not like '%[F14_CTX_RELINK]%' then
      insert into public.test_results values ('B07-14o','FAIL','直接改 event_id 被拒但不是版本化禁令：'||left(sqlerrm, 80));
      return;
    end if;
  end;
  select event_id into v_ev from public.posts where id = 'aaaaaaaa-14ae-4000-8000-0000000000ae';
  if v_ev <> 'test-ctx-14o' then
    insert into public.test_results values ('B07-14o','FAIL','拒絕後 event_id 變為 '||coalesce(v_ev, 'NULL'));
    return;
  end if;
  select count(*) into v_audit_link from public.audit_log
  where target_type = 'posts' and target_id = 'aaaaaaaa-14ae-4000-8000-0000000000ae'
    and action like 'post.event_link.changed%';
  if v_audit_link <> 0 then
    insert into public.test_results values ('B07-14o','FAIL','被拒的直接改寫竟留下稽核列 '||v_audit_link||' 筆');
    return;
  end if;
  -- (b) 唯一入口 relink_post_event(A→B) 成功，回傳新身份。
  select public.relink_post_event('aaaaaaaa-14ae-4000-8000-0000000000ae', 'test-ctx-14o-changed', 'B07-14o 測試：活動改名') into v_ret;
  if v_ret <> 'test-ctx-14o-changed' then
    insert into public.test_results values ('B07-14o','FAIL','relink 回傳 '||coalesce(v_ret, 'NULL')||'，預期 test-ctx-14o-changed');
    return;
  end if;
  select event_id into v_ev from public.posts where id = 'aaaaaaaa-14ae-4000-8000-0000000000ae';
  if v_ev <> 'test-ctx-14o-changed' then
    insert into public.test_results values ('B07-14o','FAIL','relink 後 event_id 為 '||coalesce(v_ev, 'NULL'));
    return;
  end if;
  select count(*) into v_alias from public.event_context_aliases
  where alias_event_id = 'test-ctx-14o' and canonical_event_id = 'test-ctx-14o-changed';
  if v_alias <> 1 then
    insert into public.test_results values ('B07-14o','FAIL','別名列缺失（test-ctx-14o → test-ctx-14o-changed）：'||v_alias||' 筆');
    return;
  end if;
  select count(*) into v_audit_alias from public.audit_log
  where action like 'event.alias.created: test-ctx-14o -> test-ctx-14o-changed%';
  select count(*) into v_audit_link from public.audit_log
  where target_type = 'posts' and target_id = 'aaaaaaaa-14ae-4000-8000-0000000000ae'
    and action like 'post.event_link.changed: test-ctx-14o -> test-ctx-14o-changed%';
  if v_audit_alias < 1 or v_audit_link <> 1 then
    insert into public.test_results values ('B07-14o','FAIL','稽核列不符：alias='||v_audit_alias||'／link='||v_audit_link||'（預期 ≥1／1）');
    return;
  end if;
  -- (c) 舊對話鍵不變（不溯及）。
  select context_key into k from public.conversations where id = 'bbbbbbbb-14dc-4000-8000-0000000000dc';
  if k <> 'evt:test-ctx-14o' then
    insert into public.test_results values ('B07-14o','FAIL','版本化重連後舊對話情境鍵變為 '||coalesce(k, 'NULL')||'（應不溯及）');
    return;
  end if;
exception when others then
  insert into public.test_results values ('B07-14o','FAIL','意外錯誤：'||sqlerrm);
end $$;
\c chasing_test_b07 tester
do $$
declare n int;
begin
  select count(*) into n from public.test_results where test_id = 'B07-14o' and status = 'FAIL';
  if n > 0 then return; end if;
  perform set_config('app.current_user', '60606060-6060-6060-6060-606060606060', false);
  -- 先關閉第 1 條：舊 per-post 未結束唯一索引（uq_conversations_open，
  -- 0003：同帖同對僅一條未結束）會擋下同帖同對的第二條未結束對話，
  -- 與情境鍵無關；關閉後新申請只受情境守衛約束。
  update public.conversations set status = 'closed' where id = 'bbbbbbbb-14dc-4000-8000-0000000000dc';
  -- 同日重申請 → [F14_CTX_DAILY]（別名歸併：舊鍵 evt:test-ctx-14o 屬新
  -- canonical 的等價鍵集合，當日已計 1 條；關閉不退額度）。
  begin
    insert into public.conversations (id, post_id, initiator_id, owner_id)
    values ('bbbbbbbb-14dd-4000-8000-0000000000dd', 'aaaaaaaa-14ae-4000-8000-0000000000ae',
            '60606060-6060-6060-6060-606060606060', '70707070-7070-7070-7070-707070707070');
    insert into public.test_results values ('B07-14o','FAIL','關閉舊對話後同日新申請竟寫入成功（應為情境日上限）');
    return;
  exception when others then
    if sqlerrm not like '%[F14_CTX_DAILY]%' then
      insert into public.test_results values ('B07-14o','FAIL','同日重申請被拒但不是情境日上限：'||left(sqlerrm, 80));
      return;
    end if;
  end;
exception when others then
  insert into public.test_results values ('B07-14o','FAIL','意外錯誤：'||sqlerrm);
end $$;
\c chasing_test_b07 service_role
do $$
declare n int;
begin
  select count(*) into n from public.test_results where test_id = 'B07-14o' and status = 'FAIL';
  if n > 0 then return; end if;
  -- 舊對話 created_at 移為昨日（service_role 豁免 protect_created_at），
  -- 使當日計數歸零；次日重申請應放行。
  update public.conversations set created_at = now() - interval '1 day'
  where id = 'bbbbbbbb-14dc-4000-8000-0000000000dc';
exception when others then
  insert into public.test_results values ('B07-14o','FAIL','移動舊對話 created_at 失敗：'||sqlerrm);
end $$;
\c chasing_test_b07 tester
do $$
declare n int; k text;
begin
  select count(*) into n from public.test_results where test_id = 'B07-14o' and status = 'FAIL';
  if n > 0 then return; end if;
  perform set_config('app.current_user', '60606060-6060-6060-6060-606060606060', false);
  insert into public.conversations (id, post_id, initiator_id, owner_id)
  values ('bbbbbbbb-14dd-4000-8000-0000000000dd', 'aaaaaaaa-14ae-4000-8000-0000000000ae',
          '60606060-6060-6060-6060-606060606060', '70707070-7070-7070-7070-707070707070');
  select context_key into k from public.conversations where id = 'bbbbbbbb-14dd-4000-8000-0000000000dd';
  if k = 'evt:test-ctx-14o-changed' then insert into public.test_results values ('B07-14o','PASS','直接改情境鍵被 [F14_CTX_TAMPER] 拒絕；service_role 直接改 event_id 被 [F14_CTX_RELINK] 拒絕（值不變、無稽核列）；relink_post_event 成功（別名列＋兩列稽核列皆有，舊對話鍵不變）；關閉舊對話後同日新申請被 [F14_CTX_DAILY] 拒絕（別名歸併）；舊對話移為昨日後重申請放行、鍵為 canonical evt:test-ctx-14o-changed');
  else insert into public.test_results values ('B07-14o','FAIL','新申請情境鍵為 '||coalesce(k, 'NULL')||'，預期 evt:test-ctx-14o-changed'); end if;
exception when others then
  insert into public.test_results values ('B07-14o','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B07-14p：關閉不退額度——同日同情境重申請 → [F14_CTX_DAILY] ----------
do $$
begin
  perform set_config('app.current_user', '60606060-6060-6060-6060-606060606060', false);
  insert into public.conversations (id, post_id, initiator_id, owner_id)
  values ('bbbbbbbb-14de-4000-8000-0000000000de', 'aaaaaaaa-14af-4000-8000-0000000000af',
          '60606060-6060-6060-6060-606060606060', '70707070-7070-7070-7070-707070707070');
  update public.conversations set status = 'closed' where id = 'bbbbbbbb-14de-4000-8000-0000000000de';
  begin
    insert into public.conversations (post_id, initiator_id, owner_id)
    values ('aaaaaaaa-14af-4000-8000-0000000000af', '60606060-6060-6060-6060-606060606060', '70707070-7070-7070-7070-707070707070');
    insert into public.test_results values ('B07-14p','FAIL','關閉後同情境重申請竟寫入成功');
    return;
  exception when others then
    if sqlerrm not like '%[F14_CTX_DAILY]%' then
      insert into public.test_results values ('B07-14p','FAIL','重申請被拒但不是情境日上限：'||left(sqlerrm, 80));
      return;
    end if;
  end;
  insert into public.test_results values ('B07-14p','PASS','關閉不退額度：同日同情境重申請被 [F14_CTX_DAILY] 拒絕');
exception when others then
  insert into public.test_results values ('B07-14p','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B07-14q：下架不釋放額度；已下架帖的 F-02 仍由狀態守衛把關 ----------
-- U6→U7 在情境 test-ctx-14q 的帖 1 申請→關閉；作者下架帖 1（status=closed＋
-- deleted_at，仿 R-78）。同情境另一帖重申請 → [F14_CTX_DAILY]（下架不退額度）；
-- 同對在已下架帖重申請亦為 [F14_CTX_DAILY]（觸發器字母序：情境守衛先於狀態
-- 守衛，F-02 於同日同情境不可達）；不同對（U9→U7）在已下架帖申請，情境守衛
-- 放行（新對新情境）、狀態守衛以 F-02 拒絕（只能向已發布帖子的作者提出聯絡申請）。
do $$
begin
  perform set_config('app.current_user', '60606060-6060-6060-6060-606060606060', false);
  insert into public.conversations (id, post_id, initiator_id, owner_id)
  values ('bbbbbbbb-14df-4000-8000-0000000000df', 'aaaaaaaa-14b0-4000-8000-0000000000b0',
          '60606060-6060-6060-6060-606060606060', '70707070-7070-7070-7070-707070707070');
  update public.conversations set status = 'closed' where id = 'bbbbbbbb-14df-4000-8000-0000000000df';
  perform set_config('app.current_user', '70707070-7070-7070-7070-707070707070', false);
  update public.posts set status = 'closed' where id = 'aaaaaaaa-14b0-4000-8000-0000000000b0';
  update public.posts set deleted_at = now() where id = 'aaaaaaaa-14b0-4000-8000-0000000000b0';
  perform set_config('app.current_user', '60606060-6060-6060-6060-606060606060', false);
  begin
    insert into public.conversations (post_id, initiator_id, owner_id)
    values ('aaaaaaaa-14b1-4000-8000-0000000000b1', '60606060-6060-6060-6060-606060606060', '70707070-7070-7070-7070-707070707070');
    insert into public.test_results values ('B07-14q','FAIL','下架後同情境另一帖重申請竟寫入成功');
    return;
  exception when others then
    if sqlerrm not like '%[F14_CTX_DAILY]%' then
      insert into public.test_results values ('B07-14q','FAIL','另一帖重申請被拒但不是情境日上限：'||left(sqlerrm, 80));
      return;
    end if;
  end;
  begin
    insert into public.conversations (post_id, initiator_id, owner_id)
    values ('aaaaaaaa-14b0-4000-8000-0000000000b0', '60606060-6060-6060-6060-606060606060', '70707070-7070-7070-7070-707070707070');
    insert into public.test_results values ('B07-14q','FAIL','已下架帖重申請竟寫入成功');
    return;
  exception when others then
    if sqlerrm not like '%[F14_CTX_DAILY]%' then
      insert into public.test_results values ('B07-14q','FAIL','已下架帖重申請被拒但不是情境日上限：'||left(sqlerrm, 80));
      return;
    end if;
  end;
  perform set_config('app.current_user', '90909090-9090-9090-9090-909090909090', false);
  begin
    insert into public.conversations (post_id, initiator_id, owner_id)
    values ('aaaaaaaa-14b0-4000-8000-0000000000b0', '90909090-9090-9090-9090-909090909090', '70707070-7070-7070-7070-707070707070');
    insert into public.test_results values ('B07-14q','FAIL','不同對在已下架帖申請竟寫入成功');
    return;
  exception when others then
    if sqlerrm not like '%已發布%' then
      insert into public.test_results values ('B07-14q','FAIL','不同對在已下架帖被拒但不是 F-02：'||left(sqlerrm, 80));
      return;
    end if;
  end;
  insert into public.test_results values ('B07-14q','PASS','下架不退額度：同情境另一帖／已下架帖重申請皆 [F14_CTX_DAILY]；不同對在已下架帖由 F-02 拒絕');
exception when others then
  insert into public.test_results values ('B07-14q','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B07-14r：service_role 受控例外——同情境同日 2 條放行，第 3 條被唯一索引擋下 ----------
-- service_role 在情境 test-ctx-14r 連建 2 條（第 1 條先關閉；守衛對
-- service_role 豁免檢查、僅派生情境鍵＋寫稽核列），第 3 條在第 2 條仍 pending
-- 時建立，應被部分唯一索引以 23505 擋下（索引亦約束 service_role）。
-- 另查核：兩條情境鍵皆已派生、豁免稽核列 2 筆；U6 今日共 14 條（未超總上限）。
\c chasing_test_b07 service_role
do $$
declare n int; n_audit int; k1 text; k2 text;
begin
  insert into public.conversations (id, post_id, initiator_id, owner_id)
  values ('bbbbbbbb-14e0-4000-8000-0000000000e0', 'aaaaaaaa-14b2-4000-8000-0000000000b2',
          '60606060-6060-6060-6060-606060606060', '70707070-7070-7070-7070-707070707070');
  update public.conversations set status = 'closed' where id = 'bbbbbbbb-14e0-4000-8000-0000000000e0';
  insert into public.conversations (id, post_id, initiator_id, owner_id)
  values ('bbbbbbbb-14e1-4000-8000-0000000000e1', 'aaaaaaaa-14b3-4000-8000-0000000000b3',
          '60606060-6060-6060-6060-606060606060', '70707070-7070-7070-7070-707070707070');
  select context_key into k1 from public.conversations where id = 'bbbbbbbb-14e0-4000-8000-0000000000e0';
  select context_key into k2 from public.conversations where id = 'bbbbbbbb-14e1-4000-8000-0000000000e1';
  if k1 is null or k2 is null or k1 <> 'evt:test-ctx-14r' or k2 <> 'evt:test-ctx-14r' then
    insert into public.test_results values ('B07-14r','FAIL','service_role 兩條情境鍵為 '||coalesce(k1, 'NULL')||'／'||coalesce(k2, 'NULL')||'，預期皆 evt:test-ctx-14r');
    return;
  end if;
  select count(*) into n_audit from public.audit_log
  where action = 'conversation.create.service_role' and target_type = 'conversations'
    and target_id in ('bbbbbbbb-14e0-4000-8000-0000000000e0', 'bbbbbbbb-14e1-4000-8000-0000000000e1');
  if n_audit <> 2 then
    insert into public.test_results values ('B07-14r','FAIL','service_role 豁免稽核列為 '||n_audit||' 筆，預期 2');
    return;
  end if;
  begin
    insert into public.conversations (post_id, initiator_id, owner_id)
    values ('aaaaaaaa-14b2-4000-8000-0000000000b2', '60606060-6060-6060-6060-606060606060', '70707070-7070-7070-7070-707070707070');
    insert into public.test_results values ('B07-14r','FAIL','service_role 第 3 條同情境對話竟寫入成功');
    return;
  exception when others then
    if sqlstate <> '23505' then
      insert into public.test_results values ('B07-14r','FAIL','第 3 條被拒但不是唯一約束（'||sqlstate||'）：'||left(sqlerrm, 80));
      return;
    end if;
  end;
  select count(*) into n from public.conversations
  where initiator_id = '60606060-6060-6060-6060-606060606060'
    and created_at >= date_trunc('day', now());
  if n = 13 then
    insert into public.test_results values ('B07-14r','PASS','service_role 同情境同日 2 條皆放行（豁免＋稽核列 2 筆、情境鍵已派生），第 3 條被唯一索引 23505 擋下；U6 今日共 13 條（未超 15 條總上限；14o 翻轉後舊對話移為昨日，故 14o 僅計 1 條）');
  else
    insert into public.test_results values ('B07-14r','FAIL','U6 今日對話計數為 '||n||'，預期 13');
  end if;
exception when others then
  insert into public.test_results values ('B07-14r','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B07-14s：唯一索引縱深防禦——昨日未結束對話跨日仍被索引擋住 ----------
-- service_role 以昨日日期建立一條 pending（未關閉）；service_role 今日在同情境
-- 帖 2 再建：情境守衛對 service_role 豁免檢查，唯一索引仍以 23505 擋下
--（索引無日期限制；日計數跨日重置、未結束約束不重置）。
-- 註：tester 路徑無法隔離索引——pending／accepted 會先觸發守衛的 [F14_CTX_OPEN]，
-- declined 又不在部分唯一索引範圍內；故以 service_role（守衛豁免）隔離索引。
\c chasing_test_b07 service_role
insert into public.conversations (id, post_id, initiator_id, owner_id, status, created_at)
values ('bbbbbbbb-14e2-4000-8000-0000000000e2', 'aaaaaaaa-14b4-4000-8000-0000000000b4',
        '60606060-6060-6060-6060-606060606060', '70707070-7070-7070-7070-707070707070', 'pending', now() - interval '1 day');
do $$
declare n int;
begin
  begin
    insert into public.conversations (post_id, initiator_id, owner_id)
    values ('aaaaaaaa-14b5-4000-8000-0000000000b5', '60606060-6060-6060-6060-606060606060', '70707070-7070-7070-7070-707070707070');
    insert into public.test_results values ('B07-14s','FAIL','service_role 跨日同情境第 2 條竟寫入成功');
    return;
  exception when others then
    if sqlstate <> '23505' then
      insert into public.test_results values ('B07-14s','FAIL','跨日第 2 條被拒但不是唯一約束（'||sqlstate||'）：'||left(sqlerrm, 80));
      return;
    end if;
  end;
  select count(*) into n from public.conversations
  where initiator_id = '60606060-6060-6060-6060-606060606060'
    and context_key = 'evt:test-ctx-14s';
  if n = 1 then
    insert into public.test_results values ('B07-14s','PASS','昨日未結束對話跨日仍被唯一索引 23505 擋住（守衛豁免下索引為縱深防禦）');
  else
    insert into public.test_results values ('B07-14s','FAIL','該情境對話計數為 '||n||'，預期 1');
  end if;
exception when others then
  insert into public.test_results values ('B07-14s','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B07-14t：每日 15 條總上限與情境限額交互 ----------
-- U8→U9 在 16 個不同情境帖各申請一次：前 15 條放行（情境皆新、總數未滿），
-- 第 16 條情境亦新，應被總上限拒絕（訊息為總上限、非情境日上限）。
\c chasing_test_b07 tester
do $$
declare n int; i int;
  posts uuid[] := array[
    'aaaaaaaa-14b6-4000-8000-0000000000b6', 'aaaaaaaa-14b7-4000-8000-0000000000b7',
    'aaaaaaaa-14b8-4000-8000-0000000000b8', 'aaaaaaaa-14b9-4000-8000-0000000000b9',
    'aaaaaaaa-14ba-4000-8000-0000000000ba', 'aaaaaaaa-14bb-4000-8000-0000000000bb',
    'aaaaaaaa-14bc-4000-8000-0000000000bc', 'aaaaaaaa-14bd-4000-8000-0000000000bd',
    'aaaaaaaa-14be-4000-8000-0000000000be', 'aaaaaaaa-14bf-4000-8000-0000000000bf',
    'aaaaaaaa-14c0-4000-8000-0000000000c0', 'aaaaaaaa-14c1-4000-8000-0000000000c1',
    'aaaaaaaa-14c2-4000-8000-0000000000c2', 'aaaaaaaa-14c3-4000-8000-0000000000c3',
    'aaaaaaaa-14c4-4000-8000-0000000000c4', 'aaaaaaaa-14c5-4000-8000-0000000000c5'];
begin
  perform set_config('app.current_user', '80808080-8080-8080-8080-808080808080', false);
  for i in 1..15 loop
    insert into public.conversations (post_id, initiator_id, owner_id)
    values (posts[i], '80808080-8080-8080-8080-808080808080', '90909090-9090-9090-9090-909090909090');
  end loop;
  select count(*) into n from public.conversations
  where initiator_id = '80808080-8080-8080-8080-808080808080'
    and created_at >= date_trunc('day', now());
  if n <> 15 then
    insert into public.test_results values ('B07-14t','FAIL','15 條寫入後今日計數為 '||n);
    return;
  end if;
  begin
    insert into public.conversations (post_id, initiator_id, owner_id)
    values (posts[16], '80808080-8080-8080-8080-808080808080', '90909090-9090-9090-9090-909090909090');
    insert into public.test_results values ('B07-14t','FAIL','第 16 條對話（新情境）竟寫入成功');
    return;
  exception when others then
    if sqlerrm like '%[F14_CTX_DAILY]%' then
      insert into public.test_results values ('B07-14t','FAIL','第 16 條誤報情境日上限（情境為新，應為總上限）');
      return;
    end if;
    if sqlerrm not like '%每人每日最多建立 15 條對話%' then
      insert into public.test_results values ('B07-14t','FAIL','第 16 條被拒但不是總上限訊息：'||left(sqlerrm, 80));
      return;
    end if;
  end;
  insert into public.test_results values ('B07-14t','PASS','15 個不同情境皆放行，第 16 條新情境被總上限（15 條）拒絕，非情境日上限');
exception when others then
  insert into public.test_results values ('B07-14t','FAIL','意外錯誤：'||sqlerrm);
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

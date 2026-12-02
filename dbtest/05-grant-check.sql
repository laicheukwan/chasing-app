-- CHASING V0.2 授權驗證：05 0007 GRANT 檢查（以 anon／authenticated 角色執行）
-- 目的：證明 0007 補上授權後，PostgREST 的兩個 API 角色能走到 RLS 層，
-- 且授權沒有削弱 RLS。須在 rebuild 流程中 03／03c 跑完後執行。
-- 注意：\connect 會切換角色；每個探針是獨立 DO 區塊，結果寫入 test_results。

-- ---------- 匿名（anon） ----------
\connect chasing_test anon

-- G-01：匿名可讀已發布帖子（P1–P5＋03c 發布的 P6＝6 篇）
do $$
declare v int;
begin
  select count(*) into v from public.posts where status = 'published' and deleted_at is null;
  if v = 6 then insert into public.test_results values ('G-01','PASS','匿名讀到已發布帖子 6 篇（0007 SELECT 授權生效）');
  else insert into public.test_results values ('G-01','FAIL','匿名讀到已發布帖子 '||v||' 篇，預期 6'); end if;
exception when others then
  insert into public.test_results values ('G-01','FAIL','匿名讀帖子出錯：'||sqlerrm);
end $$;

-- G-02：匿名讀 user_follows 為空（有 SELECT 授權、RLS 擋下——不是 42501）
do $$
declare v int;
begin
  select count(*) into v from public.user_follows;
  if v = 0 then insert into public.test_results values ('G-02','PASS','匿名讀 user_follows 為空（授權通、RLS 擋）');
  else insert into public.test_results values ('G-02','FAIL','匿名看到 follows '||v||' 筆'); end if;
exception when others then
  insert into public.test_results values ('G-02','FAIL','匿名讀 follows 出錯（授權未生效？）：'||sqlerrm);
end $$;

-- G-03：匿名寫入被拒（0007 只給 anon SELECT，寫入在權限層被拒）
do $$
begin
  insert into public.user_follows (user_id, star_id)
  values ('11111111-1111-1111-1111-111111111111', 'IVE');
  insert into public.test_results values ('G-03','FAIL','匿名竟能寫入 user_follows');
exception when others then
  insert into public.test_results values ('G-03','PASS','匿名寫入被拒：'||left(sqlerrm, 80));
end $$;

-- G-07：匿名讀公開頭像（storage 授權生效）
do $$
declare v int;
begin
  select count(*) into v from storage.objects where bucket_id = 'avatars' and name like '11111111%';
  if v = 1 then insert into public.test_results values ('G-07','PASS','匿名讀到 A 的公開頭像 1 個（storage SELECT 授權生效）');
  else insert into public.test_results values ('G-07','FAIL','匿名看到 A 的頭像 '||v||' 個，預期 1'); end if;
exception when others then
  insert into public.test_results values ('G-07','FAIL','匿名讀頭像出錯：'||sqlerrm);
end $$;

-- ---------- 登入者（authenticated，身份 A） ----------
\connect chasing_test authenticated

-- G-04：A 讀自己的 follows（應 ≥1）
do $$
declare v int;
begin
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  select count(*) into v from public.user_follows where user_id = '11111111-1111-1111-1111-111111111111';
  if v >= 1 then insert into public.test_results values ('G-04','PASS','登入者 A 讀到自己的 follows '||v||' 筆');
  else insert into public.test_results values ('G-04','FAIL','登入者 A 讀到自己的 follows 0 筆'); end if;
exception when others then
  insert into public.test_results values ('G-04','FAIL','登入者讀 follows 出錯：'||sqlerrm);
end $$;

-- G-05：A 讀自己的對話清單（S2 之後 C7 未建立，C1–C6＋C8＝7 筆）
do $$
declare v int;
begin
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  select count(*) into v from public.conversations;
  if v = 7 then insert into public.test_results values ('G-05','PASS','登入者 A 讀到自己的對話 7 筆');
  else insert into public.test_results values ('G-05','FAIL','登入者 A 讀到對話 '||v||' 筆，預期 7'); end if;
exception when others then
  insert into public.test_results values ('G-05','FAIL','登入者讀對話出錯：'||sqlerrm);
end $$;

-- G-06：A 在 C2 發第 11 條——應被守衛拒絕（非 42501），證明 INSERT 授權已通、擋下的是守衛
do $$
begin
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  insert into public.messages (conversation_id, sender_id, body, client_msg_id)
  values ('bbbbbbbb-0002-4000-8000-000000000002', '11111111-1111-1111-1111-111111111111', 'G-06 探針', 'm-c2-g06');
  insert into public.test_results values ('G-06','FAIL','第 11 條竟寫入成功');
exception when others then
  if sqlerrm like '%每人每會話最多 10 條訊息%' then
    insert into public.test_results values ('G-06','PASS','第 11 條被守衛拒絕（INSERT 授權已通，擋下的是守衛非權限）');
  else
    insert into public.test_results values ('G-06','FAIL','第 11 條被拒但原因不是守衛：'||left(sqlerrm, 80));
  end if;
end $$;

-- G-08：A 上傳到自己的頭像資料夾（authenticated 的 storage INSERT 授權生效）
do $$
begin
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  insert into storage.objects (bucket_id, name, owner)
  values ('avatars', '11111111-1111-1111-1111-111111111111/grant-check.jpg', '11111111-1111-1111-1111-111111111111');
  insert into public.test_results values ('G-08','PASS','登入者 A 上傳到自己的頭像資料夾成功');
exception when others then
  insert into public.test_results values ('G-08','FAIL','登入者 A 上傳被拒：'||sqlerrm);
end $$;

-- G-09：B 讀不到 A 的 follows（0007 授權未削弱 RLS）
do $$
declare v int;
begin
  perform set_config('app.current_user', '22222222-2222-2222-2222-222222222222', false);
  select count(*) into v from public.user_follows;
  if v = 0 then insert into public.test_results values ('G-09','PASS','登入者 B 讀不到 A 的 follows（授權未削弱 RLS）');
  else insert into public.test_results values ('G-09','FAIL','登入者 B 看到 follows '||v||' 筆'); end if;
exception when others then
  insert into public.test_results values ('G-09','FAIL','登入者 B 讀 follows 出錯：'||sqlerrm);
end $$;

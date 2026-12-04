-- CHASING V0.2 授權驗證：05 0007 GRANT 檢查（以 anon／authenticated 角色執行）
-- 目的：證明 0007 補上授權後，PostgREST 的兩個 API 角色能走到 RLS 層，
-- 且授權沒有削弱 RLS。須在 rebuild 流程中 03／03c 跑完後執行。
-- 注意：\connect 會切換角色；每個探針是獨立 DO 區塊，結果寫入 test_results。
-- F-09 暫停期（0013＋00b 鏡像）：本檔另含授權層探針 F09-PAUSE-02／G-17～G-20
--（02 §6）。檔首 setup 以 service_role 寫入 C4 的 2 列探針評價（即 R-50／
-- R-53 原應寫入的列；03 的 R-50／R-53 已改為否定測試、不再寫入），供 G-17／
-- G-18／G-20 使用；檔尾清理刪除此 2 列，後續檔案看不到殘留。

-- ---------- F-09 setup（service_role）：C4 的 2 列探針評價 ----------
-- A 評 B 5 星「準時面交」、B 評 A 5 星（與 R-50／R-53 原內容一致）。
insert into public.reviews (conversation_id, reviewer_id, reviewee_id, stars, body)
values ('bbbbbbbb-0004-4000-8000-000000000004', '11111111-1111-1111-1111-111111111111', '22222222-2222-2222-2222-222222222222', 5, '準時面交'),
       ('bbbbbbbb-0004-4000-8000-000000000004', '22222222-2222-2222-2222-222222222222', '11111111-1111-1111-1111-111111111111', 5, null);

-- ---------- G-19：service_role INSERT reviews 成功（管理／匯入路徑仍通） ----------
-- 自包含探針，不依賴既有夾具對話：新建探針帖＋探針對話（接受→關閉，
-- was_accepted=true；service_role 豁免狀態守衛與 F-14 守衛），寫入評價後
-- 查核原樣存入，最後清理（刪評價→刪對話→刪帖子），三表筆數恢復探針前狀態。
-- 另查核情境守衛的 service_role 豁免稽核列（audit_log，見 0013）。
do $$
declare n_rev int; n_conv int; n_post int; b text; t timestamptz; n_audit int;
  c_rev int; c_conv int; c_post int; fail_msg text := '';
begin
  select count(*) into c_rev from public.reviews;
  select count(*) into c_conv from public.conversations;
  select count(*) into c_post from public.posts;
  insert into public.posts (id, author_id, kind, title, body, status)
  values ('aaaaaaaa-0501-4000-8000-000000000501', '11111111-1111-1111-1111-111111111111', 'free', 'G19 探針帖', '內文', 'published');
  insert into public.conversations (id, post_id, initiator_id, owner_id, status, was_accepted)
  values ('bbbbbbbb-0501-4000-8000-000000000501', 'aaaaaaaa-0501-4000-8000-000000000501',
          '22222222-2222-2222-2222-222222222222', '11111111-1111-1111-1111-111111111111', 'closed', true);
  select count(*) into n_audit from public.audit_log
  where action = 'conversation.create.service_role' and target_type = 'conversations'
    and target_id = 'bbbbbbbb-0501-4000-8000-000000000501';
  if n_audit <> 1 then
    fail_msg := 'service_role 建對話後稽核列為 '||n_audit||' 筆，預期 1（對照庫無 0013，屬預期差異）';
  end if;
  if fail_msg = '' then
    insert into public.reviews (conversation_id, reviewer_id, reviewee_id, stars, body, created_at)
    values ('bbbbbbbb-0501-4000-8000-000000000501', '22222222-2222-2222-2222-222222222222', '11111111-1111-1111-1111-111111111111', 5, 'G19 正常評價', '2020-01-01 00:00:00+00');
    select body, created_at into b, t from public.reviews
    where conversation_id = 'bbbbbbbb-0501-4000-8000-000000000501'
      and reviewer_id = '22222222-2222-2222-2222-222222222222';
    if b <> 'G19 正常評價' or t <> '2020-01-01 00:00:00+00'::timestamptz then
      fail_msg := 'service_role 評價寫入後內文／日期為 '||coalesce(b, 'NULL')||'／'||coalesce(t::text, 'NULL');
    end if;
  end if;
  -- 清理一律執行（即使上方已記失敗）：探針帖／對話／評價不得殘留，
  -- 否則 G-01（已發布帖數）與 G-05（A 的對話數）會被連帶拖垮。
  delete from public.reviews
  where conversation_id = 'bbbbbbbb-0501-4000-8000-000000000501';
  delete from public.conversations where id = 'bbbbbbbb-0501-4000-8000-000000000501';
  delete from public.posts where id = 'aaaaaaaa-0501-4000-8000-000000000501';
  select count(*) into n_rev from public.reviews;
  select count(*) into n_conv from public.conversations;
  select count(*) into n_post from public.posts;
  if fail_msg <> '' then
    insert into public.test_results values ('G-19','FAIL',fail_msg);
  elsif n_rev = c_rev and n_conv = c_conv and n_post = c_post then
    insert into public.test_results values ('G-19','PASS','service_role 寫評價成功（內文原樣、自帶日期原值存入；情境守衛豁免稽核列 1 筆），清理後三表筆數不變');
  else
    insert into public.test_results values ('G-19','FAIL','清理後筆數 reviews／conversations／posts 為 '||n_rev||'／'||n_conv||'／'||n_post||'，探針前為 '||c_rev||'／'||c_conv||'／'||c_post);
  end if;
exception when others then
  -- 探針中途出錯亦先清理（best-effort），再記 FAIL，避免殘留拖垮後續測試。
  delete from public.reviews
  where conversation_id = 'bbbbbbbb-0501-4000-8000-000000000501';
  delete from public.conversations where id = 'bbbbbbbb-0501-4000-8000-000000000501';
  delete from public.posts where id = 'aaaaaaaa-0501-4000-8000-000000000501';
  insert into public.test_results values ('G-19','FAIL','service_role 探針出錯：'||sqlerrm);
end $$;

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

-- G-18：anon INSERT reviews → 42501（暫停前後皆拒絕的對照）
-- 拒絕層級須為權限層：主斷言為 has_table_privilege = false；寫入嘗試重用
-- （C4，A 評 B），訊息須含 permission denied；列數仍為 1（setup 列）。
do $$
declare n int; p boolean;
begin
  select has_table_privilege('anon', 'public.reviews', 'INSERT') into p;
  if p then
    insert into public.test_results values ('G-18','FAIL','anon 對 reviews 仍有 INSERT 權限');
    return;
  end if;
  begin
    insert into public.reviews (conversation_id, reviewer_id, reviewee_id, stars, body)
    values ('bbbbbbbb-0004-4000-8000-000000000004', '11111111-1111-1111-1111-111111111111', '22222222-2222-2222-2222-222222222222', 5, 'G18 探針');
    insert into public.test_results values ('G-18','FAIL','anon 寫入 reviews 竟成功');
    return;
  exception when others then
    if sqlerrm not like '%permission denied%' and sqlerrm not like '%insufficient_privilege%' then
      insert into public.test_results values ('G-18','FAIL','anon 寫入被拒但不是權限錯誤：'||left(sqlerrm, 80));
      return;
    end if;
  end;
  select count(*) into n from public.reviews
  where conversation_id = 'bbbbbbbb-0004-4000-8000-000000000004'
    and reviewer_id = '11111111-1111-1111-1111-111111111111';
  if n = 1 then insert into public.test_results values ('G-18','PASS','anon 無 reviews INSERT 權限，寫入被權限拒絕（42501），列數不變');
  else insert into public.test_results values ('G-18','FAIL','拒絕後列數為 '||n||'，預期 1'); end if;
exception when others then
  insert into public.test_results values ('G-18','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- G-20（anon 附段）：公開讀不變——anon SELECT reviews 仍正常。
-- 本段先寫入，authenticated 主段以 upsert 附加（仿 G-15 雙段寫法）：先寫者
-- 若為 FAIL，後段不得覆蓋為 PASS。
do $$
declare v int; s int;
begin
  select count(*) into v from public.reviews;
  select stars into s from public.reviews
  where conversation_id = 'bbbbbbbb-0004-4000-8000-000000000004'
    and reviewer_id = '11111111-1111-1111-1111-111111111111';
  if v >= 2 and s = 5 then insert into public.test_results values ('G-20','PASS','anon 讀 reviews 至少 2 列，A 評 B 為 5 星');
  else insert into public.test_results values ('G-20','FAIL','anon 讀 reviews 為 '||v||' 列／A 評 B 星數 '||coalesce(s::text, 'NULL')||'，預期 ≥2 列／5 星'); end if;
exception when others then
  insert into public.test_results values ('G-20','FAIL','anon 讀 reviews 出錯：'||sqlerrm);
end $$;

-- ---------- tester（F09-PAUSE-02：00b 鏡像生效證明，置於 G-17 之前） ----------
\connect chasing_test tester
do $$
declare n int; p boolean;
begin
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  select has_table_privilege('tester', 'public.reviews', 'INSERT') into p;
  if p then
    insert into public.test_results values ('F09-PAUSE-02','FAIL','tester 對 reviews 仍有 INSERT 權限（00b 鏡像缺失或被 blanket grant 蓋掉），不得繼續跑後續否定測試');
    return;
  end if;
  begin
    insert into public.reviews (conversation_id, reviewer_id, reviewee_id, stars, body)
    values ('bbbbbbbb-0004-4000-8000-000000000004', '11111111-1111-1111-1111-111111111111', '22222222-2222-2222-2222-222222222222', 5, 'F09-PAUSE-02 探針');
    insert into public.test_results values ('F09-PAUSE-02','FAIL','tester 寫入 reviews 竟成功（00b 鏡像失效）');
    return;
  exception when others then
    if sqlerrm not like '%permission denied%' and sqlerrm not like '%insufficient_privilege%' then
      insert into public.test_results values ('F09-PAUSE-02','FAIL','tester 寫入被拒但不是權限錯誤：'||left(sqlerrm, 80));
      return;
    end if;
  end;
  select count(*) into n from public.reviews
  where conversation_id = 'bbbbbbbb-0004-4000-8000-000000000004'
    and reviewer_id = '11111111-1111-1111-1111-111111111111';
  if n = 1 then insert into public.test_results values ('F09-PAUSE-02','PASS','tester 無 reviews INSERT 權限（00b 鏡像生效），寫入被權限拒絕（42501），列數不變');
  else insert into public.test_results values ('F09-PAUSE-02','FAIL','拒絕後列數為 '||n||'，預期 1'); end if;
exception when others then
  insert into public.test_results values ('F09-PAUSE-02','FAIL','意外錯誤：'||sqlerrm);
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

-- G-05：A 讀自己的對話清單（S2 之後 C7 未建立，C1–C6＋C8＋R-47 重申請新對話＝8 筆）
-- 【語義更新 2026-12-04，依據 HQ-PM-D69／D22】舊斷言預期 7 筆，舊結果為 FAIL
--（舊 FAIL 證據見 dbtest/stage-b/sec10/sec10-driver.log:1841：「登入者 A 讀到對話 8 筆，預期 7」）。
-- 多出 1 筆正是 R-47 依 D22 跨日重申請成功的新對話（B→A 在 P5、pending），故預期改為 8 筆。
do $$
declare v int;
begin
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  select count(*) into v from public.conversations;
  if v = 8 then insert into public.test_results values ('G-05','PASS','登入者 A 讀到自己的對話 8 筆（C1–C6＋C8＋R-47 跨日重申請新對話，D22）');
  else insert into public.test_results values ('G-05','FAIL','登入者 A 讀到對話 '||v||' 筆，預期 8'); end if;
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

-- G-17：authenticated INSERT reviews → 42501（暫停本身的唯一生產驗證）
-- 拒絕層級須為權限層：主斷言為 has_table_privilege = false；合法評價（C4，
-- A 評 B，同 R-50 款）須報 permission denied。故意重用 setup 已寫入的
-- （C4，A）對：未收權限時此寫入會報唯一約束違反（23505）而非成功，兩種
-- 錯誤訊息可區分；訊息斷言須嚴格檢查 permission denied，不得只斷言「被拒」。
-- 對照庫（無 0013）預期 FAIL（報 23505），屬預期差異。
do $$
declare n int; p boolean;
begin
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  select has_table_privilege('authenticated', 'public.reviews', 'INSERT') into p;
  if p then
    insert into public.test_results values ('G-17','FAIL','authenticated 對 reviews 仍有 INSERT 權限（0013 未套用或被恢復）');
    return;
  end if;
  begin
    insert into public.reviews (conversation_id, reviewer_id, reviewee_id, stars, body)
    values ('bbbbbbbb-0004-4000-8000-000000000004', '11111111-1111-1111-1111-111111111111', '22222222-2222-2222-2222-222222222222', 5, '準時面交');
    insert into public.test_results values ('G-17','FAIL','authenticated 合法評價竟寫入成功（0013 未套用）');
    return;
  exception when others then
    if sqlerrm not like '%permission denied%' and sqlerrm not like '%insufficient_privilege%' then
      insert into public.test_results values ('G-17','FAIL','合法評價被拒但不是權限錯誤：'||left(sqlerrm, 80));
      return;
    end if;
  end;
  select count(*) into n from public.reviews
  where conversation_id = 'bbbbbbbb-0004-4000-8000-000000000004'
    and reviewer_id = '11111111-1111-1111-1111-111111111111';
  if n = 1 then insert into public.test_results values ('G-17','PASS','authenticated 無 reviews INSERT 權限，合法評價被權限拒絕（42501），列數不變');
  else insert into public.test_results values ('G-17','FAIL','拒絕後列數為 '||n||'，預期 1'); end if;
exception when others then
  insert into public.test_results values ('G-17','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- G-20（authenticated 主段）：公開讀不變——authenticated SELECT reviews 仍正常。
-- 以 upsert 附加 anon 附段的結果（仿 G-15）：anon 段已寫入 FAIL 時不得覆蓋為 PASS。
do $$
declare v int; s int; p boolean;
begin
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  select has_table_privilege('authenticated', 'public.reviews', 'SELECT') into p;
  if not p then
    insert into public.test_results values ('G-20','FAIL','authenticated 對 reviews 無 SELECT 權限（REVOKE 誤傷）')
    on conflict (test_id) do update set status = 'FAIL', detail = public.test_results.detail || '；authenticated 無 SELECT 權限（REVOKE 誤傷）';
    return;
  end if;
  select count(*) into v from public.reviews;
  select stars into s from public.reviews
  where conversation_id = 'bbbbbbbb-0004-4000-8000-000000000004'
    and reviewer_id = '11111111-1111-1111-1111-111111111111';
  if v >= 2 and s = 5 then
    insert into public.test_results values ('G-20','PASS','authenticated 讀 reviews 至少 2 列，A 評 B 為 5 星')
    on conflict (test_id) do update set detail = public.test_results.detail || '；authenticated 讀 reviews 至少 2 列，A 評 B 為 5 星'
      where public.test_results.status = 'PASS';
  else
    insert into public.test_results values ('G-20','FAIL','authenticated 讀 reviews 為 '||v||' 列／A 評 B 星數 '||coalesce(s::text, 'NULL')||'，預期 ≥2 列／5 星')
    on conflict (test_id) do update set status = 'FAIL', detail = public.test_results.detail || '；authenticated 讀 reviews 為 '||v||' 列／A 評 B 星數 '||coalesce(s::text, 'NULL');
  end if;
exception when others then
  insert into public.test_results values ('G-20','FAIL','authenticated 讀 reviews 出錯：'||sqlerrm)
  on conflict (test_id) do update set status = 'FAIL', detail = public.test_results.detail || '；authenticated 段意外錯誤：'||sqlerrm;
end $$;

-- ---------- F-09 清理（service_role）：刪除檔首 setup 的 2 列探針評價 ----------
-- 後續檔案（06／08／10／16）不應看到殘留列；清理本身不記測試結果。
\connect chasing_test service_role
delete from public.reviews
where conversation_id = 'bbbbbbbb-0004-4000-8000-000000000004'
  and reviewer_id in ('11111111-1111-1111-1111-111111111111', '22222222-2222-2222-2222-222222222222');

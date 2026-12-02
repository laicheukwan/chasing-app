-- CHASING V0.2 階段 B（B02＋B03）測試：13 斷言腳本
-- 對象：migration 0010（account_deletion_jobs 狀態機、刪除守衛、
-- 頭像路徑驗證、管理員手動清理）＋ A02 六步流程的 DB 層可驗部分。
-- 執行方式：先建 chasing_test_b02（0001–0010＋02a／02b＋03b），
-- 再以 service_role 跑本檔：
--   PGHOST=/tmp PGPORT=5433 psql -v ON_ERROR_STOP=1 -d chasing_test_b02 -U service_role -f 13-b02-tests.sql
-- 測試帳號：E=55555555… F=66666666… G=77777777… H=88888888…
--   I=12121212… J=13131313… K=14141414… L=15151515…
--   （本檔自建自用，不動 A／B／C 既有夾具）。
-- B-FINAL-01 夾具隔離（2026-12-03）：前置明確 upsert E–L 的 profiles 列
--   （見下方），不依賴其他套件建立或刪除的資料；孤兒前綴改用
--   b3b3b3b3-…（全庫 grep 確認無任何套件用作測試帳號，見下方）。
-- 每項測試一個 DO 區塊，結果寫入 public.test_results（PASS／FAIL＋說明）。
-- 注意：Edge Function 的 TypeScript 與真實 Auth／Storage 行為不在
-- 本檔覆蓋範圍，一律標 REMOTE TEST REQUIRED（見 b02-results.md）。
-- B02-08（雙會話並行競態）須以兩個 psql 會話同時執行，見
-- dbtest/stage-b/b02-race.sh（F-R4 修復：競態腳本與日誌改放
-- 正式目錄 dbtest/stage-b/，不再只放 /tmp），結果由該腳本
-- 回填 test_results（B02-08 列）。
-- B02-17～B02-21（F-R1／F-R2／F-R5／N-R1／N-R2 修復驗證）：見檔尾。

\c chasing_test_b02 service_role

-- ---------- 測試帳號與夾具（service_role 直接寫入） ----------
insert into auth.users (id, email) values
  ('55555555-5555-5555-5555-555555555555', 'e@test.local'),
  ('66666666-6666-6666-6666-666666666666', 'f@test.local'),
  ('77777777-7777-7777-7777-777777777777', 'g@test.local'),
  ('88888888-8888-8888-8888-888888888888', 'h@test.local'),
  ('12121212-1212-1212-1212-121212121212', 'i@test.local'),
  ('13131313-1313-1313-1313-131313131313', 'j@test.local'),
  ('14141414-1414-1414-1414-141414141414', 'k@test.local'),
  ('15151515-1515-1515-1515-151515151515', 'l@test.local')
on conflict (id) do nothing;

-- B-FINAL-01 夾具隔離：12 號套件（B01-13e）會對 F 呼叫 anonymize_user，
-- 硬刪 F 的 profiles 列；本檔前置若只 INSERT auth.users（on conflict
-- do nothing），handle_new_user 不會為已存在的 F 重建 profiles，
-- B02-06 的 UPDATE profiles 便命中 0 列、不觸發刪除守衛而誤判 FAIL。
-- 故此處明確 upsert E–L 的 profiles 列（與 12 號檔同模式），
-- 使本套件不依賴其他套件建立或刪除的資料；已存在的列保持原值。
insert into public.profiles (user_id, nickname) values
  ('55555555-5555-5555-5555-555555555555', 'E測試'),
  ('66666666-6666-6666-6666-666666666666', 'F測試'),
  ('77777777-7777-7777-7777-777777777777', 'G測試'),
  ('88888888-8888-8888-8888-888888888888', 'H測試'),
  ('12121212-1212-1212-1212-121212121212', 'I測試'),
  ('13131313-1313-1313-1313-131313131313', 'J測試'),
  ('14141414-1414-1414-1414-141414141414', 'K測試'),
  ('15151515-1515-1515-1515-151515151515', 'L測試')
on conflict (user_id) do nothing;

-- 頭像 Storage 列（供路徑驗證與快照測試）
insert into storage.objects (bucket_id, name, owner) values
  ('avatars', '55555555-5555-5555-5555-555555555555/avatar.jpg', '55555555-5555-5555-5555-555555555555'),
  ('avatars', '55555555-5555-5555-5555-555555555555/avatar2.png', '55555555-5555-5555-5555-555555555555'),
  ('avatars', '66666666-6666-6666-6666-666666666666/avatar.jpg', '66666666-6666-6666-6666-666666666666'),
  ('avatars', '77777777-7777-7777-7777-777777777777/avatar.jpg', '77777777-7777-7777-7777-777777777777'),
  ('avatars', '88888888-8888-8888-8888-888888888888/avatar.jpg', '88888888-8888-8888-8888-888888888888'),
  ('avatars', '13131313-1313-1313-1313-131313131313/avatar.jpg', '13131313-1313-1313-1313-131313131313'),
  -- 孤兒檔案：無對應 auth.users 列（供 B02-11 孤兒前綴測試）。
  -- B-FINAL-01：舊前綴 99999999-… 是 11 號套件的使用者 K，
  -- 11 跑完後該前綴不再是孤兒，致 B02-11 FAIL；改用 b3b3b3b3-…
  --（全庫 grep 確認無任何套件用作測試帳號或物件前綴）。
  ('avatars', 'b3b3b3b3-b3b3-b3b3-b3b3-b3b3b3b3b3b3/avatar.jpg', 'b3b3b3b3-b3b3-b3b3-b3b3-b3b3b3b3b3b3')
on conflict do nothing;

-- 測試用任務 id 暫存表（跨 DO 區塊傳遞 job_id）
drop table if exists public.test_b02_jobs;
create table public.test_b02_jobs (job_key text primary key, job_id uuid, note text);
grant all on public.test_b02_jobs to tester, service_role;

-- H 的對話（供 B02-12 訊息守衛測試：發起人 H、帖主 B、已接受）
insert into public.conversations (id, post_id, initiator_id, owner_id, status) values
  ('bbbbbbbb-0014-4000-8000-000000000014', 'aaaaaaaa-0007-4000-8000-000000000007', '88888888-8888-8888-8888-888888888888', '22222222-2222-2222-2222-222222222222', 'accepted')
on conflict (id) do nothing;

-- ---------- B02-01：再驗證過期／缺失／未來時間皆被拒 ----------
do $$
begin
  perform set_config('app.role', 'service_role', false);
  -- 過期 11 分鐘（閾值 10 分鐘）
  begin
    perform public.start_deletion_job('55555555-5555-5555-5555-555555555555', 'key-e-1', now() - interval '11 minutes');
    insert into public.test_results values ('B02-01','FAIL','過期 11 分鐘的再驗證竟通過');
    return;
  exception when others then
    if sqlerrm not like '%REAUTH_REQUIRED%' then
      insert into public.test_results values ('B02-01','FAIL','過期再驗證被拒但不是 REAUTH_REQUIRED：'||left(sqlerrm, 80));
      return;
    end if;
  end;
  -- 缺失
  begin
    perform public.start_deletion_job('55555555-5555-5555-5555-555555555555', 'key-e-1', null);
    insert into public.test_results values ('B02-01','FAIL','缺失再驗證竟通過');
    return;
  exception when others then
    if sqlerrm not like '%REAUTH_REQUIRED%' then
      insert into public.test_results values ('B02-01','FAIL','缺失再驗證被拒但不是 REAUTH_REQUIRED：'||left(sqlerrm, 80));
      return;
    end if;
  end;
  -- 未來 5 分鐘（超過 1 分鐘時鐘偏差容許）
  begin
    perform public.start_deletion_job('55555555-5555-5555-5555-555555555555', 'key-e-1', now() + interval '5 minutes');
    insert into public.test_results values ('B02-01','FAIL','未來 5 分鐘的再驗證竟通過');
    return;
  exception when others then
    if sqlerrm not like '%REAUTH_REQUIRED%' then
      insert into public.test_results values ('B02-01','FAIL','未來再驗證被拒但不是 REAUTH_REQUIRED：'||left(sqlerrm, 80));
      return;
    end if;
  end;
  insert into public.test_results values ('B02-01','PASS','再驗證過期／缺失／未來時間皆以 REAUTH_REQUIRED 拒絕（閾值 10 分鐘）');
exception when others then
  insert into public.test_results values ('B02-01','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B02-02：建立刪除任務（started，attempts=1） ----------
do $$
declare v jsonb;
begin
  perform set_config('app.role', 'service_role', false);
  select public.start_deletion_job('55555555-5555-5555-5555-555555555555', 'key-e-1', now()) into v;
  insert into public.test_b02_jobs values ('e', (v->>'job_id')::uuid, 'E happy-path');
  if (v->>'status') = 'started' and (v->>'attempts') = '1'
    and (v->>'resumed') = 'false' and (v->>'already_completed') = 'false' then
    insert into public.test_results values ('B02-02','PASS','建立任務成功：status=started，attempts=1，job_id='||left(v->>'job_id', 8));
  else
    insert into public.test_results values ('B02-02','FAIL','建立任務回傳不正確：'||v::text);
  end if;
exception when others then
  insert into public.test_results values ('B02-02','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B02-03：非法轉換與狀態衝突被拒 ----------
do $$
declare v jsonb; j uuid;
begin
  perform set_config('app.role', 'service_role', false);
  select job_id into j from public.test_b02_jobs where job_key = 'e';
  -- started → anonymized（跳步）應拒
  select public.advance_deletion_job(j, '55555555-5555-5555-5555-555555555555', 'started', 'anonymized', 'anonymize', 'done') into v;
  if (v->>'ok') <> 'false' or (v->>'error_code') <> 'INVALID_TRANSITION' then
    insert into public.test_results values ('B02-03','FAIL','跳步轉換未被拒：'||v::text);
    return;
  end if;
  -- 預期狀態不符（任務在 started，卻以 sessions_revoked 為預期）
  select public.advance_deletion_job(j, '55555555-5555-5555-5555-555555555555', 'sessions_revoked', 'anonymized', 'anonymize', 'done') into v;
  if (v->>'ok') <> 'false' or (v->>'error_code') <> 'STATUS_CONFLICT' then
    insert into public.test_results values ('B02-03','FAIL','狀態衝突未被拒：'||v::text);
    return;
  end if;
  -- 階段與整體狀態不一致（轉 sessions_revoked 卻報 anonymize 階段）
  select public.advance_deletion_job(j, '55555555-5555-5555-5555-555555555555', 'started', 'sessions_revoked', 'anonymize', 'done') into v;
  if (v->>'ok') <> 'false' or (v->>'error_code') <> 'INVALID_STAGE' then
    insert into public.test_results values ('B02-03','FAIL','階段不一致未被拒：'||v::text);
    return;
  end if;
  -- 任務狀態須仍為 started（三次拒絕皆未改寫）
  declare st text;
  begin
    select status into st from public.account_deletion_jobs where id = j;
    if st <> 'started' then
      insert into public.test_results values ('B02-03','FAIL','拒絕後任務狀態竟變為 '||coalesce(st, 'NULL'));
      return;
    end if;
  end;
  insert into public.test_results values ('B02-03','PASS','非法轉換／狀態衝突／階段不一致皆被拒，任務仍停在 started');
exception when others then
  insert into public.test_results values ('B02-03','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B02-04：完整狀態機推進至 completed ----------
do $$
declare v jsonb; j uuid; r record;
begin
  perform set_config('app.role', 'service_role', false);
  select job_id into j from public.test_b02_jobs where job_key = 'e';
  select public.advance_deletion_job(j, '55555555-5555-5555-5555-555555555555', 'started', 'sessions_revoked', 'sessions', 'done') into v;
  if (v->>'ok') <> 'true' then insert into public.test_results values ('B02-04','FAIL','轉 sessions_revoked 失敗：'||v::text); return; end if;
  select public.advance_deletion_job(j, '55555555-5555-5555-5555-555555555555', 'sessions_revoked', 'anonymized', 'anonymize', 'done') into v;
  if (v->>'ok') <> 'true' then insert into public.test_results values ('B02-04','FAIL','轉 anonymized 失敗：'||v::text); return; end if;
  select public.advance_deletion_job(j, '55555555-5555-5555-5555-555555555555', 'anonymized', 'auth_deleted', 'auth', 'done',
    null, null, null, public.avatar_paths_for_user('55555555-5555-5555-5555-555555555555')) into v;
  if (v->>'ok') <> 'true' then insert into public.test_results values ('B02-04','FAIL','轉 auth_deleted 失敗：'||v::text); return; end if;
  select public.advance_deletion_job(j, '55555555-5555-5555-5555-555555555555', 'auth_deleted', 'avatar_cleaned', 'avatar', 'done', null, null, 1) into v;
  if (v->>'ok') <> 'true' then insert into public.test_results values ('B02-04','FAIL','轉 avatar_cleaned 失敗：'||v::text); return; end if;
  select public.advance_deletion_job(j, '55555555-5555-5555-5555-555555555555', 'avatar_cleaned', 'completed', 'avatar', 'done') into v;
  if (v->>'ok') <> 'true' then insert into public.test_results values ('B02-04','FAIL','轉 completed 失敗：'||v::text); return; end if;
  select * into r from public.account_deletion_jobs where id = j;
  if r.status = 'completed' and r.stage_sessions = 'done' and r.stage_anonymize = 'done'
    and r.stage_auth = 'done' and r.stage_avatar = 'done'
    and r.sessions_revoked_at is not null and r.anonymized_at is not null
    and r.auth_deleted_at is not null and r.avatar_cleaned_at is not null
    and r.completed_at is not null and r.avatar_attempts = 1
    and r.avatar_paths = array['55555555-5555-5555-5555-555555555555/avatar.jpg',
      '55555555-5555-5555-5555-555555555555/avatar2.png'] then
    insert into public.test_results values ('B02-04','PASS','狀態機完整推進：started→sessions_revoked→anonymized→auth_deleted→avatar_cleaned→completed，四階段皆 done、時間戳齊全、頭像快照 2 條');
  else
    insert into public.test_results values ('B02-04','FAIL','完成後狀態不正確：status='||r.status||'，stages='||r.stage_sessions||'/'||r.stage_anonymize||'/'||r.stage_auth||'/'||r.stage_avatar||'，avatar_paths='||coalesce(array_to_string(r.avatar_paths, ','), 'NULL'));
  end if;
exception when others then
  insert into public.test_results values ('B02-04','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B02-05：冪等重放（同一鍵、任務已完成） ----------
do $$
declare v jsonb; n int;
begin
  perform set_config('app.role', 'service_role', false);
  select public.start_deletion_job('55555555-5555-5555-5555-555555555555', 'key-e-1', now()) into v;
  select count(*) into n from public.account_deletion_jobs where user_id = '55555555-5555-5555-5555-555555555555';
  if (v->>'already_completed') = 'true' and (v->>'status') = 'completed' and n = 1 then
    insert into public.test_results values ('B02-05','PASS','同一冪等鍵重放回 completed、不建新任務（E 的任務仍為 1 筆）');
  else
    insert into public.test_results values ('B02-05','FAIL','冪等重放不正確：'||v::text||'，任務筆數='||n);
  end if;
exception when others then
  insert into public.test_results values ('B02-05','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B02-06：刪除期間寫入被拒（F 的任務進行中） ----------
\c chasing_test_b02 service_role
do $$
declare v jsonb;
begin
  perform set_config('app.role', 'service_role', false);
  select public.start_deletion_job('66666666-6666-6666-6666-666666666666', 'key-f-1', now()) into v;
  insert into public.test_b02_jobs values ('f', (v->>'job_id')::uuid, 'F retry-path') on conflict (job_key) do nothing;
end $$;

\c chasing_test_b02 tester
do $$
declare m text;
begin
  perform set_config('app.current_user', '66666666-6666-6666-6666-666666666666', false);
  perform set_config('app.role', 'authenticated', false);
  perform set_config('app.is_admin', 'false', false);
  -- 收藏新增應被拒
  begin
    insert into public.user_favorites (user_id, event_id) values ('66666666-6666-6666-6666-666666666666', 'b02-guard-test');
    insert into public.test_results values ('B02-06','FAIL','刪除進行中收藏新增竟成功');
    return;
  exception when others then
    if sqlerrm not like '%帳號刪除進行中%' then
      insert into public.test_results values ('B02-06','FAIL','收藏被拒但不是刪除守衛訊息：'||left(sqlerrm, 80));
      return;
    end if;
  end;
  -- 關注新增應被拒
  begin
    insert into public.user_follows (user_id, star_id) values ('66666666-6666-6666-6666-666666666666', 'IVE');
    insert into public.test_results values ('B02-06','FAIL','刪除進行中關注新增竟成功');
    return;
  exception when others then
    if sqlerrm not like '%帳號刪除進行中%' then
      insert into public.test_results values ('B02-06','FAIL','關注被拒但不是刪除守衛訊息：'||left(sqlerrm, 80));
      return;
    end if;
  end;
  -- 改 profiles 暱稱應被拒
  begin
    update public.profiles set nickname = 'F改名' where user_id = '66666666-6666-6666-6666-666666666666';
    insert into public.test_results values ('B02-06','FAIL','刪除進行中改 profiles 竟成功');
    return;
  exception when others then
    if sqlerrm not like '%帳號刪除進行中%' then
      insert into public.test_results values ('B02-06','FAIL','改 profiles 被拒但不是刪除守衛訊息：'||left(sqlerrm, 80));
      return;
    end if;
  end;
  -- 發帖應被拒
  begin
    insert into public.posts (author_id, kind, title, body, status) values ('66666666-6666-6666-6666-666666666666', 'free', 'F 的帖', '內文', 'pending');
    insert into public.test_results values ('B02-06','FAIL','刪除進行中發帖竟成功');
    return;
  exception when others then
    if sqlerrm not like '%帳號刪除進行中%' then
      insert into public.test_results values ('B02-06','FAIL','發帖被拒但不是刪除守衛訊息：'||left(sqlerrm, 80));
      return;
    end if;
  end;
  -- 發起對話應被拒（發起人 F 在刪除中）
  begin
    insert into public.conversations (post_id, initiator_id, owner_id, status) values ('aaaaaaaa-0007-4000-8000-000000000007', '66666666-6666-6666-6666-666666666666', '22222222-2222-2222-2222-222222222222', 'pending');
    insert into public.test_results values ('B02-06','FAIL','刪除進行中發起對話竟成功');
    return;
  exception when others then
    if sqlerrm not like '%帳號刪除進行中%' then
      insert into public.test_results values ('B02-06','FAIL','發起對話被拒但不是刪除守衛訊息：'||left(sqlerrm, 80));
      return;
    end if;
  end;
  -- 他人（A）寫入不受影響
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  begin
    insert into public.user_favorites (user_id, event_id) values ('11111111-1111-1111-1111-111111111111', 'b02-other-ok');
    delete from public.user_favorites where user_id = '11111111-1111-1111-1111-111111111111' and event_id = 'b02-other-ok';
  exception when others then
    insert into public.test_results values ('B02-06','FAIL','他人 A 寫入竟被波及：'||left(sqlerrm, 80));
    return;
  end;
  -- 錯誤訊息不得含結構資訊
  perform set_config('app.current_user', '66666666-6666-6666-6666-666666666666', false);
  begin
    insert into public.user_favorites (user_id, event_id) values ('66666666-6666-6666-6666-666666666666', 'b02-guard-test');
  exception when others then
    m := sqlerrm;
    if m ~* 'account_deletion_jobs|guard|trigger|constraint|relation|column|user_favorites' then
      insert into public.test_results values ('B02-06','FAIL','守衛錯誤訊息含結構資訊：'||left(m, 80));
      return;
    end if;
  end;
  insert into public.test_results values ('B02-06','PASS','刪除進行中：F 的收藏／關注／改 profiles／發帖／發起對話皆被明確拒絕，他人 A 寫入不受影響，錯誤訊息無結構資訊');
exception when others then
  insert into public.test_results values ('B02-06','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- service_role 豁免對照（夾具／anonymize 須能寫入）
\c chasing_test_b02 service_role
do $$
begin
  perform set_config('app.role', 'service_role', false);
  insert into public.user_favorites (user_id, event_id) values ('66666666-6666-6666-6666-666666666666', 'b02-exempt');
  delete from public.user_favorites where user_id = '66666666-6666-6666-6666-666666666666' and event_id = 'b02-exempt';
  insert into public.test_results values ('B02-06b','PASS','service_role 豁免：刪除進行中仍可寫入（anonymize／管理流程不受守衛擋）');
exception when others then
  insert into public.test_results values ('B02-06b','FAIL','service_role 寫入竟被拒：'||sqlerrm);
end $$;

-- ---------- B02-07：不同冪等鍵的並行刪除請求被拒 ----------
do $$
begin
  perform set_config('app.role', 'service_role', false);
  begin
    perform public.start_deletion_job('66666666-6666-6666-6666-666666666666', 'key-f-2', now());
    insert into public.test_results values ('B02-07','FAIL','F 已有進行中任務，不同鍵竟又建任務');
  exception when others then
    if sqlerrm like '%DELETION_IN_PROGRESS%' then
      insert into public.test_results values ('B02-07','PASS','不同冪等鍵的並行刪除請求以 DELETION_IN_PROGRESS 拒絕');
    else
      insert into public.test_results values ('B02-07','FAIL','被拒但不是 DELETION_IN_PROGRESS：'||left(sqlerrm, 80));
    end if;
  end;
exception when others then
  insert into public.test_results values ('B02-07','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B02-09：失敗後同一鍵重試恢復＋頭像轉人工＋手動清理 ----------
do $$
declare v jsonb; j uuid; r record; n int; v_psn text;
begin
  perform set_config('app.role', 'service_role', false);
  select job_id into j from public.test_b02_jobs where job_key = 'f';
  -- F 的假名（B01 算法，測試金鑰；手動清理稽核以此假名呈現）
  v_psn := public.audit_pseudonym('66666666-6666-6666-6666-666666666666', 'test-only-key', 1);
  -- 任務失敗（第 2 步 session 撤銷失敗模擬）
  select public.advance_deletion_job(j, '66666666-6666-6666-6666-666666666666', 'started', 'failed', 'sessions', 'failed', 'SESSION_REVOKE_FAILED', 'signOut failed') into v;
  if (v->>'ok') <> 'true' then insert into public.test_results values ('B02-09','FAIL','轉 failed 失敗：'||v::text); return; end if;
  -- 失敗為終態：守衛應放開，F 可再寫入
  select count(*) into n from public.account_deletion_jobs where user_id = '66666666-6666-6666-6666-666666666666' and status not in ('completed', 'failed');
  if n <> 0 then insert into public.test_results values ('B02-09','FAIL','failed 任務仍被視為進行中'); return; end if;
  -- 同一鍵重試：恢復到 started（各階段皆未完成），attempts=2
  select public.start_deletion_job('66666666-6666-6666-6666-666666666666', 'key-f-1', now()) into v;
  if (v->>'resumed') <> 'true' or (v->>'status') <> 'started' or (v->>'attempts') <> '2' then
    insert into public.test_results values ('B02-09','FAIL','失敗後同一鍵重試未恢復：'||v::text); return;
  end if;
  -- 繼續推進到 auth_deleted（頭像快照在轉換時寫入）
  select public.advance_deletion_job(j, '66666666-6666-6666-6666-666666666666', 'started', 'sessions_revoked', 'sessions', 'done') into v;
  if (v->>'ok') <> 'true' then insert into public.test_results values ('B02-09','FAIL','重試後轉 sessions_revoked 失敗：'||v::text); return; end if;
  select public.advance_deletion_job(j, '66666666-6666-6666-6666-666666666666', 'sessions_revoked', 'anonymized', 'anonymize', 'done') into v;
  if (v->>'ok') <> 'true' then insert into public.test_results values ('B02-09','FAIL','重試後轉 anonymized 失敗：'||v::text); return; end if;
  select public.advance_deletion_job(j, '66666666-6666-6666-6666-666666666666', 'anonymized', 'auth_deleted', 'auth', 'done',
    null, null, null, public.avatar_paths_for_user('66666666-6666-6666-6666-666666666666')) into v;
  if (v->>'ok') <> 'true' then insert into public.test_results values ('B02-09','FAIL','重試後轉 auth_deleted 失敗：'||v::text); return; end if;
  -- 頭像刪檔失敗（重試一次仍失敗，avatar_attempts=2 已達上限）
  select public.advance_deletion_job(j, '66666666-6666-6666-6666-666666666666', 'auth_deleted', 'avatar_pending_manual', 'avatar', 'manual_required', 'AVATAR_DELETE_FAILED', 'remove failed', 2) into v;
  if (v->>'ok') <> 'true' then insert into public.test_results values ('B02-09','FAIL','轉 avatar_pending_manual 失敗：'||v::text); return; end if;
  select * into r from public.account_deletion_jobs where id = j;
  if r.status <> 'avatar_pending_manual' or r.stage_avatar <> 'manual_required' or r.error_code <> 'AVATAR_DELETE_FAILED' or r.avatar_attempts <> 2 then
    insert into public.test_results values ('B02-09','FAIL','avatar_pending_manual 狀態不正確：status='||r.status||'，stage='||r.stage_avatar||'，error='||coalesce(r.error_code, 'NULL'));
    return;
  end if;
  -- 手動清理：他人路徑應拒
  select public.mark_avatar_manual_cleaned(j, '66666666-6666-6666-6666-666666666666', array['55555555-5555-5555-5555-555555555555/avatar.jpg'], v_psn) into v;
  if (v->>'ok') <> 'false' or (v->>'error_code') <> 'INVALID_AVATAR_PATH' then
    insert into public.test_results values ('B02-09','FAIL','手動清理以他人路徑未被拒：'||v::text); return;
  end if;
  -- 手動清理：快照外路徑應拒
  select public.mark_avatar_manual_cleaned(j, '66666666-6666-6666-6666-666666666666', array['66666666-6666-6666-6666-666666666666/not-in-snapshot.jpg'], v_psn) into v;
  if (v->>'ok') <> 'false' or (v->>'error_code') <> 'INVALID_AVATAR_PATH' then
    insert into public.test_results values ('B02-09','FAIL','手動清理以快照外路徑未被拒：'||v::text); return;
  end if;
  -- 手動清理：假名格式錯誤應拒（S0-L3：稽核目標不得寫原始 UUID）
  select public.mark_avatar_manual_cleaned(j, '66666666-6666-6666-6666-666666666666', array['66666666-6666-6666-6666-666666666666/avatar.jpg'], 'not-a-pseudonym') into v;
  if (v->>'ok') <> 'false' or (v->>'error_code') <> 'INVALID_PSEUDONYM' then
    insert into public.test_results values ('B02-09','FAIL','手動清理以錯誤假名未被拒：'||v::text); return;
  end if;
  -- 手動清理：正確路徑＋正確假名 → completed，階段翻 done，錯誤碼保留供追溯
  select public.mark_avatar_manual_cleaned(j, '66666666-6666-6666-6666-666666666666', array['66666666-6666-6666-6666-666666666666/avatar.jpg'], v_psn) into v;
  if (v->>'ok') <> 'true' then insert into public.test_results values ('B02-09','FAIL','手動清理正確路徑失敗：'||v::text); return; end if;
  select * into r from public.account_deletion_jobs where id = j;
  select count(*) into n from public.audit_log where action = 'avatar_manual_cleanup' and target_pseudonym = v_psn and target_id is null;
  if r.status = 'completed' and r.stage_avatar = 'done' and r.completed_at is not null
    and r.error_code = 'AVATAR_DELETE_FAILED' and n = 1 then
    insert into public.test_results values ('B02-09','PASS','失敗→同一鍵重試恢復（attempts=2）→頭像失敗轉 avatar_pending_manual→手動清理完成：他人／快照外路徑被拒，錯誤假名被拒，正確路徑＋假名完成且補 avatar_manual_cleanup 稽核 1 筆（目標為假名、無原始 UUID），錯誤碼保留');
  else
    insert into public.test_results values ('B02-09','FAIL','手動清理後狀態不正確：status='||r.status||'，stage='||r.stage_avatar||'，error='||coalesce(r.error_code, 'NULL')||'，稽核筆數='||n);
  end if;
exception when others then
  insert into public.test_results values ('B02-09','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B02-10：重試次數有界（I，max_attempts 預設 3） ----------
do $$
declare v jsonb; j uuid; j2 uuid;
begin
  perform set_config('app.role', 'service_role', false);
  select public.start_deletion_job('12121212-1212-1212-1212-121212121212', 'key-i-1', now()) into v;
  j := (v->>'job_id')::uuid;
  insert into public.test_b02_jobs values ('i1', j, 'I max-attempts') on conflict (job_key) do nothing;
  -- 失敗→重試→失敗→重試→失敗（attempts 1→2→3）
  perform public.advance_deletion_job(j, '12121212-1212-1212-1212-121212121212', 'started', 'failed', 'sessions', 'failed', 'SESSION_REVOKE_FAILED', 'x');
  select public.start_deletion_job('12121212-1212-1212-1212-121212121212', 'key-i-1', now()) into v;
  if (v->>'attempts') <> '2' then insert into public.test_results values ('B02-10','FAIL','第一次重試 attempts 應為 2，現為 '||(v->>'attempts')); return; end if;
  perform public.advance_deletion_job(j, '12121212-1212-1212-1212-121212121212', 'started', 'failed', 'sessions', 'failed', 'SESSION_REVOKE_FAILED', 'x');
  select public.start_deletion_job('12121212-1212-1212-1212-121212121212', 'key-i-1', now()) into v;
  if (v->>'attempts') <> '3' then insert into public.test_results values ('B02-10','FAIL','第二次重試 attempts 應為 3，現為 '||(v->>'attempts')); return; end if;
  perform public.advance_deletion_job(j, '12121212-1212-1212-1212-121212121212', 'started', 'failed', 'sessions', 'failed', 'SESSION_REVOKE_FAILED', 'x');
  -- 第三次重試：已達上限，應拒
  begin
    perform public.start_deletion_job('12121212-1212-1212-1212-121212121212', 'key-i-1', now());
    insert into public.test_results values ('B02-10','FAIL','達上限後重試竟成功');
    return;
  exception when others then
    if sqlerrm not like '%MAX_ATTEMPTS_EXCEEDED%' then
      insert into public.test_results values ('B02-10','FAIL','達上限被拒但不是 MAX_ATTEMPTS_EXCEEDED：'||left(sqlerrm, 80));
      return;
    end if;
  end;
  -- 新冪等鍵可開新任務（失敗為終態，不擋新任務）
  select public.start_deletion_job('12121212-1212-1212-1212-121212121212', 'key-i-2', now()) into v;
  j2 := (v->>'job_id')::uuid;
  insert into public.test_b02_jobs values ('i2', j2, 'I second job') on conflict (job_key) do nothing;
  if (v->>'status') <> 'started' then
    insert into public.test_results values ('B02-10','FAIL','新鍵開任務不正確：'||v::text); return;
  end if;
  -- 頭像重試上限：avatar_attempts=3（上限 2）應拒
  perform public.advance_deletion_job(j2, '12121212-1212-1212-1212-121212121212', 'started', 'sessions_revoked', 'sessions', 'done');
  select public.advance_deletion_job(j2, '12121212-1212-1212-1212-121212121212', 'sessions_revoked', 'anonymized', 'anonymize', 'done', null, null, 3) into v;
  if (v->>'ok') <> 'false' or (v->>'error_code') <> 'AVATAR_MAX_ATTEMPTS_EXCEEDED' then
    insert into public.test_results values ('B02-10','FAIL','頭像重試超限未被拒：'||v::text); return;
  end if;
  insert into public.test_results values ('B02-10','PASS','重試有界：同一鍵第 3 次重試以 MAX_ATTEMPTS_EXCEEDED 拒絕（上限 3）；新鍵可開新任務；頭像 avatar_attempts=3 超限以 AVATAR_MAX_ATTEMPTS_EXCEEDED 拒絕');
exception when others then
  insert into public.test_results values ('B02-10','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B02-11：頭像路徑驗證＋伺服器端派生＋孤兒前綴 ----------
do $$
declare
  e1 text := '55555555-5555-5555-5555-555555555555';
  f1 text := '66666666-6666-6666-6666-666666666666';
  paths text[];
  orphans text[];
  n int;
begin
  perform set_config('app.role', 'service_role', false);
  -- 有效：自己的路徑
  if not public.validate_avatar_path(e1::uuid, e1 || '/avatar.jpg') then
    insert into public.test_results values ('B02-11','FAIL','自己的頭像路徑竟被判無效'); return;
  end if;
  -- 無效：他人前綴、絕對路徑、遍歷、巢狀、空檔名、空值
  if public.validate_avatar_path(e1::uuid, f1 || '/avatar.jpg')
    or public.validate_avatar_path(e1::uuid, '/etc/passwd')
    or public.validate_avatar_path(e1::uuid, e1 || '/../etc/passwd')
    or public.validate_avatar_path(e1::uuid, e1 || '/sub/avatar.jpg')
    or public.validate_avatar_path(e1::uuid, e1 || '/')
    or public.validate_avatar_path(e1::uuid, null)
    or public.validate_avatar_path(e1::uuid, e1 || '/avatar.jpg ') then
    insert into public.test_results values ('B02-11','FAIL','偽造／任意頭像路徑未被拒'); return;
  end if;
  -- 伺服器端派生：只回自己的路徑（E 有 2 條）
  paths := public.avatar_paths_for_user(e1::uuid);
  if paths <> array[e1 || '/avatar.jpg', e1 || '/avatar2.png'] then
    insert into public.test_results values ('B02-11','FAIL','avatar_paths_for_user 回傳不正確：'||coalesce(array_to_string(paths, ','), 'NULL')); return;
  end if;
  -- 孤兒前綴可被發現
  select array_agg(x order by x) into orphans from public.list_orphan_avatar_prefixes() as x;
  if orphans is null or not ('b3b3b3b3-b3b3-b3b3-b3b3-b3b3b3b3b3b3' = any (orphans)) then
    insert into public.test_results values ('B02-11','FAIL','孤兒前綴未被列出：'||coalesce(array_to_string(orphans, ','), 'NULL')); return;
  end if;
  -- 清理孤兒列後再次查詢應不再列出
  delete from storage.objects where bucket_id = 'avatars' and name like 'b3b3b3b3-b3b3-b3b3-b3b3-b3b3b3b3b3b3/%';
  select array_agg(x order by x) into orphans from public.list_orphan_avatar_prefixes() as x;
  if orphans is not null and ('b3b3b3b3-b3b3-b3b3-b3b3-b3b3b3b3b3b3' = any (orphans)) then
    insert into public.test_results values ('B02-11','FAIL','孤兒清理後仍被列出'); return;
  end if;
  -- 非 service_role 查詢頭像路徑應被拒（函數內守衛）
  perform set_config('app.role', 'authenticated', false);
  begin
    perform public.avatar_paths_for_user(e1::uuid);
    insert into public.test_results values ('B02-11','FAIL','非 service_role 竟能查頭像路徑');
    return;
  exception when others then
    if sqlerrm not like '%只有 service_role%' then
      insert into public.test_results values ('B02-11','FAIL','查路徑被拒但不是守衛訊息：'||left(sqlerrm, 80));
      return;
    end if;
  end;
  insert into public.test_results values ('B02-11','PASS','頭像路徑驗證：自己路徑通過，他人前綴／絕對／遍歷／巢狀／空檔名皆拒；伺服器端派生只回自己 2 條；孤兒前綴可發現、可清理；非 service_role 查路徑被拒');
exception when others then
  insert into public.test_results values ('B02-11','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B02-12：F-12 情境（H：刪除中寫入被拒＋殘留參照＋冪等 anonymize） ----------
\c chasing_test_b02 service_role
do $$
declare v jsonb; j uuid; h_paths text[]; n int;
begin
  perform set_config('app.role', 'service_role', false);
  -- 刪除前快照頭像路徑（anonymize 前先取，anonymize 會刪列）
  h_paths := public.avatar_paths_for_user('88888888-8888-8888-8888-888888888888');
  insert into public.test_b02_jobs values ('h-paths', null, array_to_string(h_paths, ',')) on conflict (job_key) do nothing;
  select public.start_deletion_job('88888888-8888-8888-8888-888888888888', 'key-h-1', now()) into v;
  j := (v->>'job_id')::uuid;
  insert into public.test_b02_jobs values ('h', j, 'H F-12') on conflict (job_key) do nothing;
  perform public.advance_deletion_job(j, '88888888-8888-8888-8888-888888888888', 'started', 'sessions_revoked', 'sessions', 'done');
  -- 模擬「撤銷前已發出的寫入」：以 service_role 寫入一則 H 的帖子
  --（守衛豁免 service_role，等同撤銷生效前已在途的請求）。
  insert into public.posts (id, author_id, kind, title, body, status) values
    ('aaaaaaaa-0014-4000-8000-000000000014', '88888888-8888-8888-8888-888888888888', 'free', 'H 撤銷前發出的帖', '內文', 'pending');
  -- 無金鑰呼叫 anonymize 應被金鑰守衛拒絕（fail-closed，B01）：
  -- 刪除不得在無假名化金鑰的情況下執行。
  begin
    perform public.anonymize_user('88888888-8888-8888-8888-888888888888');
    insert into public.test_results values ('B02-12','FAIL','無金鑰 anonymize 竟成功');
    return;
  exception when others then
    if sqlerrm not like '%未提供 audit HMAC 金鑰%' then
      insert into public.test_results values ('B02-12','FAIL','無金鑰被拒但不是金鑰守衛訊息：'||left(sqlerrm, 80));
      return;
    end if;
  end;
  -- anonymize：殘留帖子應被匿名化保留（無參照草稿本應硬刪，但此處
  -- 為模擬殘留參照，驗證重點為 anonymize 成功且 H 的 profiles 已刪）
  select public.anonymize_user('88888888-8888-8888-8888-888888888888', 'test-only-key', 1) into v;
  if (v->>'status') <> 'ready_for_auth_deletion' then
    insert into public.test_results values ('B02-12','FAIL','anonymize 未回 ready_for_auth_deletion：'||v::text);
    return;
  end if;
  -- account_deleted 稽核以假名呈現（B01）：目標為假名、target_id 為 NULL
  select count(*) into n from public.audit_log where action = 'account_deleted'
    and target_pseudonym = public.audit_pseudonym('88888888-8888-8888-8888-888888888888', 'test-only-key', 1)
    and target_id is null;
  if n <> 1 then
    insert into public.test_results values ('B02-12','FAIL','account_deleted 稽核未以假名呈現，筆數='||n);
    return;
  end if;
  -- 殘留參照檢查：指向 H 的列應為 0（profiles 已刪、私人表已刪、
  -- 帖子已匿名化置 NULL；audit_log 目標側已改寫為假名，見上方檢查）
  if exists (select 1 from public.posts where author_id = '88888888-8888-8888-8888-888888888888')
    or exists (select 1 from public.profiles where user_id = '88888888-8888-8888-8888-888888888888') then
    insert into public.test_results values ('B02-12','FAIL','anonymize 後仍有指向 H 的殘留參照');
    return;
  end if;
  -- 第二次 anonymize 應拋「找不到使用者檔案」（Edge Function 視為
  -- 冪等成功、繼續刪 Auth 的信號；絕不重跑 anonymize 寫入）
  begin
    perform public.anonymize_user('88888888-8888-8888-8888-888888888888', 'test-only-key', 1);
    insert into public.test_results values ('B02-12','FAIL','重複 anonymize 竟成功');
    return;
  exception when others then
    if sqlerrm not like '%找不到使用者檔案%' then
      insert into public.test_results values ('B02-12','FAIL','重複 anonymize 被拒但不是預期訊息：'||left(sqlerrm, 80));
      return;
    end if;
  end;
  -- 任務推進到完成（頭像快照以刪除前取到的為準）
  perform public.advance_deletion_job(j, '88888888-8888-8888-8888-888888888888', 'sessions_revoked', 'anonymized', 'anonymize', 'done');
  perform public.advance_deletion_job(j, '88888888-8888-8888-8888-888888888888', 'anonymized', 'auth_deleted', 'auth', 'done',
    null, null, null, h_paths);
  perform public.advance_deletion_job(j, '88888888-8888-8888-8888-888888888888', 'auth_deleted', 'avatar_cleaned', 'avatar', 'done', null, null, 1);
  select public.advance_deletion_job(j, '88888888-8888-8888-8888-888888888888', 'avatar_cleaned', 'completed', 'avatar', 'done') into v;
  if (v->>'ok') <> 'true' then
    insert into public.test_results values ('B02-12','FAIL','H 任務推進至 completed 失敗：'||v::text);
    return;
  end if;
  insert into public.test_results values ('B02-12','PASS','F-12 本地模擬：無金鑰 anonymize 以金鑰守衛拒絕（fail-closed）；撤銷前寫入的帖子經 anonymize 處理、無殘留參照；account_deleted 稽核以假名呈現（無原始 UUID）；重複 anonymize 以「找不到使用者檔案」拒絕（冪等信號）；任務經 auth_deleted→avatar_cleaned→completed');
exception when others then
  insert into public.test_results values ('B02-12','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- 刪除進行中，H 的寫入被拒（任務仍在 sessions_revoked 時驗證；
-- 注意：上方 DO 區塊已把任務推到 completed，故此處另以 I 的
-- 進行中任務（i2，sessions_revoked）驗證殘留 JWT 寫入被拒）
\c chasing_test_b02 tester
do $$
begin
  perform set_config('app.current_user', '12121212-1212-1212-1212-121212121212', false);
  perform set_config('app.role', 'authenticated', false);
  -- I 的 i2 任務在 sessions_revoked（第 2 步已撤銷 session 後的狀態）：
  -- 以「殘留 JWT」身份寫入應被 DB 守衛拒絕
  begin
    insert into public.user_favorites (user_id, event_id) values ('12121212-1212-1212-1212-121212121212', 'b02-residual-jwt');
    insert into public.test_results values ('B02-12b','FAIL','殘留 JWT 寫入竟成功');
    return;
  exception when others then
    if sqlerrm not like '%帳號刪除進行中%' then
      insert into public.test_results values ('B02-12b','FAIL','殘留寫入被拒但不是刪除守衛訊息：'||left(sqlerrm, 80));
      return;
    end if;
  end;
  -- 訊息寫入亦被拒（H 的對話 C-H，發送人 H；此處以 I 的任務驗證
  -- 同一守衛覆蓋 messages 表：改以 I 為發送人、C1 為對話）
  begin
    insert into public.messages (conversation_id, sender_id, body, client_msg_id)
    values ('bbbbbbbb-0001-4000-8000-000000000001', '12121212-1212-1212-1212-121212121212', '殘留訊息', 'm-b02-residual');
    insert into public.test_results values ('B02-12b','FAIL','殘留 JWT 發訊息竟成功');
    return;
  exception when others then
    if sqlerrm not like '%帳號刪除進行中%' then
      insert into public.test_results values ('B02-12b','FAIL','發訊息被拒但不是刪除守衛訊息：'||left(sqlerrm, 80));
      return;
    end if;
  end;
  insert into public.test_results values ('B02-12b','PASS','殘留 JWT 寫入被 DB 守衛擋下：i2 任務在 sessions_revoked 時，收藏與訊息寫入皆被拒（session 撤銷後的第二道防線）');
exception when others then
  insert into public.test_results values ('B02-12b','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B02-13：任務列無外鍵，不擋 Auth 刪除；刪 Auth 後任務列留存 ----------
\c chasing_test_b02 service_role
do $$
declare n int;
begin
  perform set_config('app.role', 'service_role', false);
  -- H 的 Auth 帳號刪除（anonymize 後 profiles 已刪，無 RESTRICT 擋下）
  delete from auth.users where id = '88888888-8888-8888-8888-888888888888';
  select count(*) into n from public.account_deletion_jobs where user_id = '88888888-8888-8888-8888-888888888888' and status = 'completed';
  if n = 1 then
    insert into public.test_results values ('B02-13','PASS','Auth 刪除不受任務列阻擋（無外鍵）；刪 Auth 後 H 的 completed 任務列仍留存供稽核');
  else
    insert into public.test_results values ('B02-13','FAIL','刪 Auth 後 H 的任務列筆數應為 1，現為 '||n);
  end if;
exception when others then
  insert into public.test_results values ('B02-13','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B02-14：RLS 與 RPC 權限（普通使用者讀不到他人刪除狀態） ----------
\c chasing_test_b02 tester
do $$
declare n int;
begin
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  perform set_config('app.role', 'authenticated', false);
  -- A 讀刪除任務表：RLS 無政策，應回 0 列
  select count(*) into n from public.account_deletion_jobs;
  if n <> 0 then
    insert into public.test_results values ('B02-14','FAIL','A 竟讀到 '||n||' 筆刪除任務');
    return;
  end if;
  -- A 查他人（F）是否刪除中：輔助函數應回 false（不洩漏他人狀態）
  if public.is_user_deletion_in_progress('66666666-6666-6666-6666-666666666666') then
    insert into public.test_results values ('B02-14','FAIL','A 查 F 的刪除狀態竟回 true（洩漏）');
    return;
  end if;
  -- A 查自己：無任務，應回 false
  if public.is_user_deletion_in_progress('11111111-1111-1111-1111-111111111111') then
    insert into public.test_results values ('B02-14','FAIL','A 查自己無任務竟回 true');
    return;
  end if;
  -- tester 直接呼叫 start_deletion_job：EXECUTE 已收回，應 42501
  begin
    perform public.start_deletion_job('11111111-1111-1111-1111-111111111111', 'key-a-1', now());
    insert into public.test_results values ('B02-14','FAIL','tester 竟能呼叫 start_deletion_job');
    return;
  exception when others then
    if sqlstate <> '42501' then
      insert into public.test_results values ('B02-14','FAIL','呼叫被拒但不是 42501（'||sqlstate||'）：'||left(sqlerrm, 60));
      return;
    end if;
  end;
  insert into public.test_results values ('B02-14','PASS','普通使用者讀刪除任務表為 0 列；查他人刪除狀態回 false（不洩漏）；tester 呼叫 start_deletion_job 以 42501 拒絕');
exception when others then
  insert into public.test_results values ('B02-14','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B02-15：advance 的任務不存在／使用者不符 ----------
\c chasing_test_b02 service_role
do $$
declare v jsonb; j uuid;
begin
  perform set_config('app.role', 'service_role', false);
  select job_id into j from public.test_b02_jobs where job_key = 'e';
  -- 不存在的任務
  select public.advance_deletion_job('00000000-0000-0000-0000-000000000000', '55555555-5555-5555-5555-555555555555', 'started', 'sessions_revoked', 'sessions', 'done') into v;
  if (v->>'ok') <> 'false' or (v->>'error_code') <> 'JOB_NOT_FOUND' then
    insert into public.test_results values ('B02-15','FAIL','不存在的任務未回 JOB_NOT_FOUND：'||v::text); return;
  end if;
  -- 使用者不符（E 的任務以 F 的 user_id 推進）
  select public.advance_deletion_job(j, '66666666-6666-6666-6666-666666666666', 'completed', 'failed', 'sessions', 'failed') into v;
  if (v->>'ok') <> 'false' or (v->>'error_code') <> 'USER_MISMATCH' then
    insert into public.test_results values ('B02-15','FAIL','使用者不符未回 USER_MISMATCH：'||v::text); return;
  end if;
  insert into public.test_results values ('B02-15','PASS','advance 任務不存在回 JOB_NOT_FOUND，使用者不符回 USER_MISMATCH');
exception when others then
  insert into public.test_results values ('B02-15','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B02-16：failed 終態任務不得再以 advance 推進 ----------
do $$
declare v jsonb; j uuid;
begin
  perform set_config('app.role', 'service_role', false);
  select job_id into j from public.test_b02_jobs where job_key = 'i1';
  select public.advance_deletion_job(j, '12121212-1212-1212-1212-121212121212', 'started', 'sessions_revoked', 'sessions', 'done') into v;
  if (v->>'ok') <> 'false' or (v->>'error_code') <> 'STATUS_CONFLICT' then
    insert into public.test_results values ('B02-16','FAIL','failed 任務推進未回 STATUS_CONFLICT：'||v::text); return;
  end if;
  insert into public.test_results values ('B02-16','PASS','failed 終態任務不得再以 advance 推進（STATUS_CONFLICT）；只能以同一鍵 start 恢復或以新鍵開新任務');
exception when others then
  insert into public.test_results values ('B02-16','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B02-17：F-R1 修復的 DB 層前提——重試恢復時頭像快照仍在任務列、可被重讀 ----------
-- 情境（對應 Edge Function 的 F-12 重試路徑）：J 有頭像，首次呼叫
-- 推進至 auth_deleted 後在第 5 步失敗（任務記 failed）；同一鍵重試
-- 時 start_deletion_job 依階段恢復為 auth_deleted，任務列的
-- avatar_paths 快照必須仍在（Edge Function 重試入口即讀此列，
-- 見 index.ts F-R1 修復；快照若在恢復時被清掉或讀不到，
-- 第 5 步會靜默跳過刪檔）。另以 K（無頭像）對照：空快照恢復後
-- 仍為空陣列，屬已記錄的「無頭像」狀態（見成果文件 F-R1 說明）。
-- 注意：本測試只驗 DB 層前提（快照留存＋可讀）；Edge Function
-- 本體是否確實以快照呼叫 storage.remove、快照讀不到時是否轉
-- avatar_pending_manual，須遠端實測，標 REMOTE TEST REQUIRED。
do $$
declare v jsonb; j uuid; k uuid; r record; v_paths text[];
begin
  perform set_config('app.role', 'service_role', false);
  -- J：有頭像，推進至 auth_deleted，快照在轉 anonymized 時寫入
  --（與 Edge Function 第 3 步的 advance 呼叫一致）。
  select public.start_deletion_job('13131313-1313-1313-1313-131313131313', 'key-j-1', now()) into v;
  j := (v->>'job_id')::uuid;
  insert into public.test_b02_jobs values ('j', j, 'J F-R1 snapshot') on conflict (job_key) do nothing;
  perform public.advance_deletion_job(j, '13131313-1313-1313-1313-131313131313', 'started', 'sessions_revoked', 'sessions', 'done');
  select public.advance_deletion_job(j, '13131313-1313-1313-1313-131313131313', 'sessions_revoked', 'anonymized', 'anonymize', 'done',
    null, null, null, array['13131313-1313-1313-1313-131313131313/avatar.jpg']) into v;
  if (v->>'ok') <> 'true' then insert into public.test_results values ('B02-17','FAIL','J 轉 anonymized 失敗：'||v::text); return; end if;
  perform public.advance_deletion_job(j, '13131313-1313-1313-1313-131313131313', 'anonymized', 'auth_deleted', 'auth', 'done');
  -- 第 5 步刪檔失敗（模擬首次呼叫在 auth_deleted 後崩潰／失敗）
  select public.advance_deletion_job(j, '13131313-1313-1313-1313-131313131313', 'auth_deleted', 'failed', 'avatar', 'failed', 'AVATAR_DELETE_FAILED', 'remove failed') into v;
  if (v->>'ok') <> 'true' then insert into public.test_results values ('B02-17','FAIL','J 轉 failed 失敗：'||v::text); return; end if;
  -- 同一鍵重試：依 stage_auth=done 恢復為 auth_deleted，attempts=2
  select public.start_deletion_job('13131313-1313-1313-1313-131313131313', 'key-j-1', now()) into v;
  if (v->>'resumed') <> 'true' or (v->>'status') <> 'auth_deleted' or (v->>'attempts') <> '2' then
    insert into public.test_results values ('B02-17','FAIL','J 同一鍵重試未恢復為 auth_deleted：'||v::text); return;
  end if;
  -- 快照必須仍在任務列（恢復的 UPDATE 不得清掉 avatar_paths）
  select * into r from public.account_deletion_jobs where id = j;
  if r.avatar_paths <> array['13131313-1313-1313-1313-131313131313/avatar.jpg'] then
    insert into public.test_results values ('B02-17','FAIL','重試恢復後快照遺失：'||coalesce(array_to_string(r.avatar_paths, ','), 'NULL')); return;
  end if;
  -- 快照須能以 service_role 讀取（即 Edge Function 重試入口的查詢）：
  -- select avatar_paths from account_deletion_jobs where id = <job_id>
  select avatar_paths into v_paths from public.account_deletion_jobs where id = j;
  if v_paths <> array['13131313-1313-1313-1313-131313131313/avatar.jpg'] then
    insert into public.test_results values ('B02-17','FAIL','service_role 讀任務列快照不正確：'||coalesce(array_to_string(v_paths, ','), 'NULL')); return;
  end if;
  -- 以快照路徑推進至完成（模擬重試的第 5 步刪檔成功）
  perform public.advance_deletion_job(j, '13131313-1313-1313-1313-131313131313', 'auth_deleted', 'avatar_cleaned', 'avatar', 'done', null, null, 1);
  select public.advance_deletion_job(j, '13131313-1313-1313-1313-131313131313', 'avatar_cleaned', 'completed', 'avatar', 'done') into v;
  if (v->>'ok') <> 'true' then insert into public.test_results values ('B02-17','FAIL','J 重試後推進至 completed 失敗：'||v::text); return; end if;
  -- K 對照：無頭像，快照為空；失敗→重試恢復為 auth_deleted，仍為空
  select public.start_deletion_job('14141414-1414-1414-1414-141414141414', 'key-k-1', now()) into v;
  k := (v->>'job_id')::uuid;
  insert into public.test_b02_jobs values ('k', k, 'K F-R1 empty snapshot') on conflict (job_key) do nothing;
  perform public.advance_deletion_job(k, '14141414-1414-1414-1414-141414141414', 'started', 'sessions_revoked', 'sessions', 'done');
  perform public.advance_deletion_job(k, '14141414-1414-1414-1414-141414141414', 'sessions_revoked', 'anonymized', 'anonymize', 'done');
  perform public.advance_deletion_job(k, '14141414-1414-1414-1414-141414141414', 'anonymized', 'auth_deleted', 'auth', 'done');
  perform public.advance_deletion_job(k, '14141414-1414-1414-1414-141414141414', 'auth_deleted', 'failed', 'avatar', 'failed', 'AVATAR_DELETE_FAILED', 'remove failed');
  select public.start_deletion_job('14141414-1414-1414-1414-141414141414', 'key-k-1', now()) into v;
  select * into r from public.account_deletion_jobs where id = k;
  if (v->>'status') <> 'auth_deleted' or r.avatar_paths <> '{}' then
    insert into public.test_results values ('B02-17','FAIL','K 空快照重試恢復不正確：status='||(v->>'status')||'，avatar_paths='||coalesce(array_to_string(r.avatar_paths, ','), 'NULL')); return;
  end if;
  insert into public.test_results values ('B02-17','PASS','F-R1 DB 層前提：J 失敗→同一鍵重試恢復為 auth_deleted（attempts=2），頭像快照 1 條仍在任務列且可被 service_role 讀取，重試後可推進至 completed；K 無頭像對照：空快照恢復後仍為空陣列');
exception when others then
  insert into public.test_results values ('B02-17','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B02-18：F-R2 修復的 DB 層契約——advance 回傳的錯誤碼必須可區分 ----------
-- Edge Function 的 advanceErrorResponse 只把 STATUS_CONFLICT 映射為
-- 409 DELETION_IN_PROGRESS，其餘程式錯誤一律回 500；此映射的前提是
-- advance_deletion_job 對三種失敗回三種不同錯誤碼。本測試在同一任務
-- 上一次觸發三種失敗，斷言三碼互不相同且各為預期值。
do $$
declare v1 jsonb; v2 jsonb; v3 jsonb; j uuid; st text;
begin
  perform set_config('app.role', 'service_role', false);
  select public.start_deletion_job('15151515-1515-1515-1515-151515151515', 'key-l-1', now()) into v1;
  j := (v1->>'job_id')::uuid;
  insert into public.test_b02_jobs values ('l', j, 'L F-R2 codes') on conflict (job_key) do nothing;
  -- (a) 預期狀態不符：任務在 started，卻以 sessions_revoked 為預期
  select public.advance_deletion_job(j, '15151515-1515-1515-1515-151515151515', 'sessions_revoked', 'anonymized', 'anonymize', 'done') into v1;
  -- (b) 跳步轉換：started → anonymized（階段正確，但轉換表不允許）
  select public.advance_deletion_job(j, '15151515-1515-1515-1515-151515151515', 'started', 'anonymized', 'anonymize', 'done') into v2;
  -- (c) 階段不一致：轉 sessions_revoked 卻報 anonymize 階段
  select public.advance_deletion_job(j, '15151515-1515-1515-1515-151515151515', 'started', 'sessions_revoked', 'anonymize', 'done') into v3;
  if (v1->>'ok') <> 'false' or (v1->>'error_code') <> 'STATUS_CONFLICT' then
    insert into public.test_results values ('B02-18','FAIL','(a) 預期狀態不符未回 STATUS_CONFLICT：'||v1::text); return;
  end if;
  if (v2->>'ok') <> 'false' or (v2->>'error_code') <> 'INVALID_TRANSITION' then
    insert into public.test_results values ('B02-18','FAIL','(b) 跳步轉換未回 INVALID_TRANSITION：'||v2::text); return;
  end if;
  if (v3->>'ok') <> 'false' or (v3->>'error_code') <> 'INVALID_STAGE' then
    insert into public.test_results values ('B02-18','FAIL','(c) 階段不一致未回 INVALID_STAGE：'||v3::text); return;
  end if;
  if (v1->>'error_code') = (v2->>'error_code') or (v2->>'error_code') = (v3->>'error_code') or (v1->>'error_code') = (v3->>'error_code') then
    insert into public.test_results values ('B02-18','FAIL','三種失敗的錯誤碼不互異，TS 層無法區分映射');
    return;
  end if;
  select status into st from public.account_deletion_jobs where id = j;
  if st <> 'started' then
    insert into public.test_results values ('B02-18','FAIL','三次拒絕後任務狀態竟變為 '||coalesce(st, 'NULL')); return;
  end if;
  insert into public.test_results values ('B02-18','PASS','advance 三種失敗回三種互異錯誤碼（STATUS_CONFLICT／INVALID_TRANSITION／INVALID_STAGE），任務仍停在 started；TS 層可依此區分 409 與 500');
exception when others then
  insert into public.test_results values ('B02-18','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B02-19：F-R5——validate_avatar_path 拒絕檔名為單一 . 或 .. ----------
do $$
declare
  e1 text := '55555555-5555-5555-5555-555555555555';
begin
  perform set_config('app.role', 'service_role', false);
  -- 檔名為單一 . 或 .. 皆須拒絕（舊版 '.' 會通過）
  if public.validate_avatar_path(e1::uuid, e1 || '/.')
    or public.validate_avatar_path(e1::uuid, e1 || '/..')
    or public.validate_avatar_path(e1::uuid, e1 || '/...') then
    insert into public.test_results values ('B02-19','FAIL','檔名 .／..／... 未被拒絕');
    return;
  end if;
  -- 正常檔名仍須通過；含點但非單一 . 的檔名（a.、.hidden）不得誤拒
  if not public.validate_avatar_path(e1::uuid, e1 || '/avatar.jpg')
    or not public.validate_avatar_path(e1::uuid, e1 || '/a.')
    or not public.validate_avatar_path(e1::uuid, e1 || '/.hidden') then
    insert into public.test_results values ('B02-19','FAIL','正常檔名被誤拒（avatar.jpg／a.／.hidden 應通過）');
    return;
  end if;
  insert into public.test_results values ('B02-19','PASS','validate_avatar_path 拒絕檔名 .／..／...，正常檔名 avatar.jpg／a.／.hidden 仍通過（修復範圍精確、無過度拒絕）');
exception when others then
  insert into public.test_results values ('B02-19','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B02-20：N-R1——validate_avatar_path 拒絕反斜線、允許 % ----------
-- 重審 N-R1：舊版 SQL 的 LIKE 模式 '%\%' 語義為「以 % 結尾」，含反斜線
-- 的檔名會通過（與註解及 TS 版 validateAvatarPath 分歧：TS 拒反斜線、
-- 允 %）。修復後 SQL 版改以 position(chr(92)) 檢查。chr(92) 即真實
-- 反斜線，排除字面跳脫歧義；% 在 Storage 物件名中無害，兩版皆允許
--（舊版結尾為 % 的路徑會被 SQL 誤拒、TS 卻通過，advance 即回 500）。
do $$
declare
  e1 text := '55555555-5555-5555-5555-555555555555';
  m1 text := '16161616-1616-1616-1616-161616161616';
  v jsonb; mj uuid;
begin
  perform set_config('app.role', 'service_role', false);
  -- 反斜線檔名須拒（舊版會通過）
  if public.validate_avatar_path(e1::uuid, e1 || '/a' || chr(92) || 'b.jpg') then
    insert into public.test_results values ('B02-20','FAIL','含反斜線的檔名未被拒絕');
    return;
  end if;
  -- % 檔名須通過（與 TS 版一致；舊版結尾 % 會被誤拒）
  if not public.validate_avatar_path(e1::uuid, e1 || '/a%b.jpg')
    or not public.validate_avatar_path(e1::uuid, e1 || '/a%.jpg')
    or not public.validate_avatar_path(e1::uuid, e1 || '/100%.jpg') then
    insert into public.test_results values ('B02-20','FAIL','含 % 的檔名被誤拒（TS 版允許 %）');
    return;
  end if;
  -- advance 層：反斜線快照須回 INVALID_AVATAR_PATH、任務狀態不變；
  -- % 快照須寫入成功（兩版一致，Edge 第 3 步不再誤報 500）。
  insert into auth.users (id, email) values (m1::uuid, 'm@test.local') on conflict (id) do nothing;
  select public.start_deletion_job(m1::uuid, 'key-m-nr1', now()) into v;
  mj := (v->>'job_id')::uuid;
  insert into public.test_b02_jobs values ('m', mj, 'M N-R1') on conflict (job_key) do nothing;
  perform public.advance_deletion_job(mj, m1::uuid, 'started', 'sessions_revoked', 'sessions', 'done');
  select public.advance_deletion_job(mj, m1::uuid, 'sessions_revoked', 'anonymized', 'anonymize', 'done',
    null, null, null, array[m1 || '/a' || chr(92) || 'b.jpg']) into v;
  if (v->>'ok') <> 'false' or (v->>'error_code') <> 'INVALID_AVATAR_PATH' then
    insert into public.test_results values ('B02-20','FAIL','反斜線快照經 advance 未回 INVALID_AVATAR_PATH：'||v::text); return;
  end if;
  select public.advance_deletion_job(mj, m1::uuid, 'sessions_revoked', 'anonymized', 'anonymize', 'done',
    null, null, null, array[m1 || '/100%.jpg']) into v;
  if (v->>'ok') <> 'true' then
    insert into public.test_results values ('B02-20','FAIL','% 快照經 advance 寫入失敗：'||v::text); return;
  end if;
  insert into public.test_results values ('B02-20','PASS','validate_avatar_path 拒絕反斜線檔名（chr(92) 實測）、允許含 % 檔名（中段／結尾皆通過），與 TS 版一致；advance 層反斜線快照回 INVALID_AVATAR_PATH、% 快照寫入成功');
exception when others then
  insert into public.test_results values ('B02-20','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B02-21：N-R2——avatar_pending_manual 失敗後重試恢復為 avatar_pending_manual ----------
-- 重審 N-R2：舊版 advance 轉 failed 時以 p_stage_status='failed' 蓋掉
-- stage_avatar 的 manual_required，start_deletion_job 的恢復 CASE
-- 永遠看不到 manual_required、無法恢復為 avatar_pending_manual，
-- 該分支經 RPC 無法到達（重審探針 rrx-pending-manual-resume 的情境）。
-- 修復：advance 轉 failed 時保留轉換前的 manual_required（與轉
-- completed 保留 manual_required 同一理由——人工清理信號不丟失）。
-- 本測試證明該分支經 RPC 可到達：pending_manual → failed → 同一鍵
-- 重試恢復為 avatar_pending_manual（attempts=2、快照仍在），再經
-- Edge 第 6 步路徑推進至 completed 且階段保持 manual_required。
-- 注意：本測試只驗 DB 層可到達性；現行 Edge 沒有任何路徑會把
-- avatar_pending_manual 推進至 failed（第 5–6 步之間崩潰的殘留任務
-- 仍走管理員 mark_avatar_manual_cleaned 路徑），見成果文件。
do $$
declare
  n1 text := '17171717-1717-1717-1717-171717171717';
  v jsonb; nj uuid; r record;
begin
  perform set_config('app.role', 'service_role', false);
  insert into auth.users (id, email) values (n1::uuid, 'n@test.local') on conflict (id) do nothing;
  select public.start_deletion_job(n1::uuid, 'key-n-nr2', now()) into v;
  nj := (v->>'job_id')::uuid;
  insert into public.test_b02_jobs values ('n', nj, 'N N-R2') on conflict (job_key) do nothing;
  perform public.advance_deletion_job(nj, n1::uuid, 'started', 'sessions_revoked', 'sessions', 'done');
  select public.advance_deletion_job(nj, n1::uuid, 'sessions_revoked', 'anonymized', 'anonymize', 'done',
    null, null, null, array[n1 || '/avatar.jpg']) into v;
  if (v->>'ok') <> 'true' then insert into public.test_results values ('B02-21','FAIL','N 轉 anonymized 失敗：'||v::text); return; end if;
  perform public.advance_deletion_job(nj, n1::uuid, 'anonymized', 'auth_deleted', 'auth', 'done');
  -- 頭像刪檔失敗，轉人工待清理
  select public.advance_deletion_job(nj, n1::uuid, 'auth_deleted', 'avatar_pending_manual', 'avatar', 'manual_required', 'AVATAR_DELETE_FAILED', 'remove failed', 2) into v;
  if (v->>'ok') <> 'true' then insert into public.test_results values ('B02-21','FAIL','N 轉 avatar_pending_manual 失敗：'||v::text); return; end if;
  select * into r from public.account_deletion_jobs where id = nj;
  if r.stage_avatar <> 'manual_required' then insert into public.test_results values ('B02-21','FAIL','轉人工後 stage_avatar 不是 manual_required：'||coalesce(r.stage_avatar, 'NULL')); return; end if;
  -- 再失敗一次（例如第 6 步稽核確認失敗）：avatar_pending_manual → failed
  select public.advance_deletion_job(nj, n1::uuid, 'avatar_pending_manual', 'failed', 'avatar', 'failed', 'AVATAR_DELETE_FAILED', 'audit check failed') into v;
  if (v->>'ok') <> 'true' then insert into public.test_results values ('B02-21','FAIL','N avatar_pending_manual 轉 failed 失敗：'||v::text); return; end if;
  -- N-R2 關鍵斷言：轉 failed 後 manual_required 必須保留（舊版會被蓋為 failed）
  select * into r from public.account_deletion_jobs where id = nj;
  if r.status <> 'failed' or r.stage_avatar <> 'manual_required' then
    insert into public.test_results values ('B02-21','FAIL','轉 failed 後人工清理信號遺失：status='||r.status||'，stage_avatar='||coalesce(r.stage_avatar, 'NULL')); return;
  end if;
  -- 同一鍵重試：恢復點必須是 avatar_pending_manual（舊版恢復為 auth_deleted），快照仍在
  select public.start_deletion_job(n1::uuid, 'key-n-nr2', now()) into v;
  if (v->>'resumed') <> 'true' or (v->>'status') <> 'avatar_pending_manual' or (v->>'attempts') <> '2' then
    insert into public.test_results values ('B02-21','FAIL','重試未恢復為 avatar_pending_manual：'||v::text); return;
  end if;
  select * into r from public.account_deletion_jobs where id = nj;
  if r.avatar_paths <> array[n1 || '/avatar.jpg'] then
    insert into public.test_results values ('B02-21','FAIL','重試恢復後快照遺失：'||coalesce(array_to_string(r.avatar_paths, ','), 'NULL')); return;
  end if;
  -- 恢復後可經 Edge 第 6 步路徑完成（avatar_pending_manual → completed，階段保持 manual_required）
  select public.advance_deletion_job(nj, n1::uuid, 'avatar_pending_manual', 'completed', 'avatar', 'manual_required') into v;
  if (v->>'ok') <> 'true' then insert into public.test_results values ('B02-21','FAIL','N 恢復後推進至 completed 失敗：'||v::text); return; end if;
  select * into r from public.account_deletion_jobs where id = nj;
  if r.status <> 'completed' or r.stage_avatar <> 'manual_required' then
    insert into public.test_results values ('B02-21','FAIL','完成後狀態不正確：status='||r.status||'，stage_avatar='||coalesce(r.stage_avatar, 'NULL')); return;
  end if;
  insert into public.test_results values ('B02-21','PASS','avatar_pending_manual → failed 後 manual_required 保留，同一鍵重試恢復為 avatar_pending_manual（attempts=2、快照 1 條仍在），可推進至 completed 且階段保持 manual_required；start CASE 的 avatar 分支經 RPC 可到達');
exception when others then
  insert into public.test_results values ('B02-21','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B02 測試結果 ----------
select test_id, status, detail from public.test_results where test_id like 'B02-%' order by test_id;

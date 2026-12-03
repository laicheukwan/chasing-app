-- CHASING V0.2 階段 B — B01 Audit Log 假名化測試（S0-L3）
-- 執行方式：先以 rebuild-b01.sh 建 chasing_test_b01（0001–0009＋夾具＋基線），
-- 再以 service_role 跑本檔：
--   PGHOST=/tmp PGPORT=5433 psql -d chasing_test_b01 -U service_role -f 12-b01-tests.sql
-- 測試金鑰一律用 'test-only-key'（僅供測試，絕非真實金鑰）；另一把測試金鑰
-- 用 'another-test-key'。測試帳號：E=55555555…、F=66666666…、H=77777777…
--（自建自刪，不動 A／B／C／D 的既有夾具；D 已在 06 被刪除）。
-- 每項測試一個 DO 區塊，結果寫入 public.test_results（PASS／FAIL＋說明）。
-- 注意：本檔以 \c 切換 tester／anon／authenticated／service_role；
-- 資料庫名寫死 chasing_test_b01（本任務的隔離庫）。

\c chasing_test_b01 service_role

-- ---------- 測試帳號 E／F／H（service_role 直接寫入；handle_new_user 觸發器自動建 profiles） ----------
insert into auth.users (id, email) values
  ('55555555-5555-5555-5555-555555555555', 'e@test.local'),
  ('66666666-6666-6666-6666-666666666666', 'f@test.local'),
  ('77777777-7777-7777-7777-777777777777', 'h@test.local')
on conflict (id) do nothing;
insert into public.profiles (user_id, nickname) values
  ('55555555-5555-5555-5555-555555555555', 'E測試'),
  ('66666666-6666-6666-6666-666666666666', 'F測試'),
  ('77777777-7777-7777-7777-777777777777', 'H測試')
on conflict (user_id) do nothing;

-- ---------- B01-01：同一 user_id＋同一金鑰 → 假名穩定一致；格式正確；確為 HMAC-SHA256 ----------
do $$
declare
  v_p1 text; v_p2 text; v_independent text;
begin
  v_p1 := public.audit_pseudonym('55555555-5555-5555-5555-555555555555', 'test-only-key', 1);
  v_p2 := public.audit_pseudonym('55555555-5555-5555-5555-555555555555', 'test-only-key', 1);
  -- 獨立驗算：不經 audit_pseudonym，直接以 pgcrypto hmac 重算一次，
  -- 確認函數確實是 HMAC-SHA256（user_uuid, 金鑰），不是其他雜湊。
  -- 注意：pgcrypto 裝在 extensions schema，測試區塊的預設 search_path
  -- 不含 extensions，故此處須寫 extensions.hmac 全名（函數本身以
  -- set search_path = public, extensions 解析，不受影響）。
  v_independent := 'psn:v1:' || encode(extensions.hmac(convert_to('55555555-5555-5555-5555-555555555555', 'UTF8'), convert_to('test-only-key', 'UTF8'), 'sha256'), 'hex');
  if v_p1 <> v_p2 then
    insert into public.test_results values ('B01-01','FAIL','同一輸入兩次假名不一致：'||v_p1||' vs '||v_p2);
  elsif v_p1 <> v_independent then
    insert into public.test_results values ('B01-01','FAIL','假名與獨立 HMAC-SHA256 驗算不符：'||v_p1||' vs '||v_independent);
  elsif v_p1 !~ '^psn:v1:[0-9a-f]{64}$' then
    insert into public.test_results values ('B01-01','FAIL','假名格式不符 psn:v1:<64 位 hex>：'||v_p1);
  elsif length(v_p1) <> 71 then
    insert into public.test_results values ('B01-01','FAIL','假名長度應為 71，現為 '||length(v_p1));
  else
    insert into public.test_results values ('B01-01','PASS','假名穩定一致（兩次相同）、格式 psn:v1:<64 位 hex>、與獨立 HMAC-SHA256 驗算相符：'||left(v_p1, 12)||'…');
  end if;
exception when others then
  insert into public.test_results values ('B01-01','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B01-02：不同金鑰 → 假名不同 ----------
do $$
declare v_a text; v_b text;
begin
  v_a := public.audit_pseudonym('55555555-5555-5555-5555-555555555555', 'test-only-key', 1);
  v_b := public.audit_pseudonym('55555555-5555-5555-5555-555555555555', 'another-test-key', 1);
  if v_a = v_b then
    insert into public.test_results values ('B01-02','FAIL','不同金鑰竟得同一假名');
  else
    insert into public.test_results values ('B01-02','PASS','不同金鑰假名不同（金鑰確實參與計算）');
  end if;
exception when others then
  insert into public.test_results values ('B01-02','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B01-03：不同金鑰版本 → 假名前綴與雜湊皆不同 ----------
do $$
declare v1 text; v2 text;
begin
  v1 := public.audit_pseudonym('55555555-5555-5555-5555-555555555555', 'test-only-key', 1);
  v2 := public.audit_pseudonym('55555555-5555-5555-5555-555555555555', 'test-only-key', 2);
  if v1 = v2 then
    insert into public.test_results values ('B01-03','FAIL','不同版本竟得同一假名');
  elsif v2 !~ '^psn:v2:[0-9a-f]{64}$' then
    insert into public.test_results values ('B01-03','FAIL','v2 假名前綴不符：'||v2);
  else
    insert into public.test_results values ('B01-03','PASS','版本不同假名不同，v2 前綴正確（輪換後新舊假名可憑前綴區分）');
  end if;
exception when others then
  insert into public.test_results values ('B01-03','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B01-04：假名無法逆推回原始 UUID（驗證方式寫明如下） ----------
-- 驗證方式：(a) 假名字串不含原始 UUID 的任何子字串；(b) 假名的 hex 部分
-- 不等於無金鑰雜湊 md5(UUID)、sha256(UUID)（攻擊者無金鑰時最直接的
-- 重算嘗試）；(c) 假名不符合 UUID 格式，不會被誤認為真實使用者 UUID。
-- 注意：此為「無金鑰者無法反推」的驗證；持有金鑰者可重算對照，
-- 故假名化資料仍可能屬個人資料，不得宣稱完全匿名化。
do $$
declare v_p text; v_hex text;
begin
  v_p := public.audit_pseudonym('55555555-5555-5555-5555-555555555555', 'test-only-key', 1);
  v_hex := split_part(v_p, ':', 3);
  if v_p like '%55555555-5555-5555-5555-555555555555%' then
    insert into public.test_results values ('B01-04','FAIL','假名含原始 UUID 子字串');
  elsif v_hex = md5('55555555-5555-5555-5555-555555555555') then
    insert into public.test_results values ('B01-04','FAIL','假名 hex 等於 md5(UUID)——用了無金鑰雜湊');
  elsif v_hex = encode(sha256(convert_to('55555555-5555-5555-5555-555555555555', 'UTF8')), 'hex') then
    insert into public.test_results values ('B01-04','FAIL','假名 hex 等於 sha256(UUID)——用了無金鑰雜湊');
  elsif v_p ~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then
    insert into public.test_results values ('B01-04','FAIL','假名呈 UUID 格式，易與真實 UUID 混淆');
  else
    insert into public.test_results values ('B01-04','PASS','假名不含原始 UUID、非 md5／sha256 無金鑰雜湊、非 UUID 格式（無金鑰者無法反推）');
  end if;
exception when others then
  insert into public.test_results values ('B01-04','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B01-05：刪除後原始 UUID 連結已移除、假名保留（E） ----------
-- 夾具：r1＝E 為行為人、目標為帖子 P1（非 user 目標，target_id 須保留）；
-- r2＝B 為行為人、目標為 E（user 目標）；r3＝E 為行為人且目標為 E（雙側）。
insert into public.audit_log (actor_id, action, target_type, target_id) values
  ('55555555-5555-5555-5555-555555555555', 'b01-e-action', 'posts', 'aaaaaaaa-0001-4000-8000-000000000001'),
  ('22222222-2222-2222-2222-222222222222', 'b01-target-e', 'user', '55555555-5555-5555-5555-555555555555'),
  ('55555555-5555-5555-5555-555555555555', 'b01-e-self', 'user', '55555555-5555-5555-5555-555555555555');

do $$
declare
  fails text := '';
  v_expected text;
  r record;
begin
  perform set_config('app.role', 'service_role', false);
  v_expected := public.audit_pseudonym('55555555-5555-5555-5555-555555555555', 'test-only-key', 1);
  perform public.anonymize_user('55555555-5555-5555-5555-555555555555', 'test-only-key', 1);

  -- 全表掃描：不得再有任何指向 E 的原始 UUID 連結
  select count(*) into r from public.audit_log where actor_id = '55555555-5555-5555-5555-555555555555';
  if r.count <> 0 then fails := fails || 'actor_id 殘留 ' || r.count || ' 筆；'; end if;
  select count(*) into r from public.audit_log where target_id = '55555555-5555-5555-5555-555555555555';
  if r.count <> 0 then fails := fails || 'target_id 殘留 ' || r.count || ' 筆；'; end if;

  -- r1：行為人側假名化；非 user 目標的 target_id（帖子）必須保留
  select * into r from public.audit_log where action = 'b01-e-action';
  if r is null then fails := fails || 'r1 消失；';
  elsif r.actor_id is not null or r.actor_pseudonym <> v_expected or r.actor_pseudonym_key_version <> 1
     or r.target_id <> 'aaaaaaaa-0001-4000-8000-000000000001'::uuid or r.target_pseudonym is not null
     or r.anonymized_at is null then
    fails := fails || 'r1 假名化不正確（行為人側應假名、帖子目標應保留）；';
  end if;
  -- r2：目標側假名化；行為人 B 不動
  select * into r from public.audit_log where action = 'b01-target-e';
  if r is null then fails := fails || 'r2 消失；';
  elsif r.actor_id <> '22222222-2222-2222-2222-222222222222'::uuid or r.actor_pseudonym is not null
     or r.target_id is not null or r.target_pseudonym <> v_expected or r.target_pseudonym_key_version <> 1
     or r.anonymized_at is null then
    fails := fails || 'r2 假名化不正確（目標側應假名、行為人 B 應不動）；';
  end if;
  -- r3：雙側同一假名
  select * into r from public.audit_log where action = 'b01-e-self';
  if r is null then fails := fails || 'r3 消失；';
  elsif r.actor_id is not null or r.target_id is not null
     or r.actor_pseudonym <> v_expected or r.target_pseudonym <> v_expected then
    fails := fails || 'r3 雙側假名不正確；';
  end if;
  -- account_deleted：目標為假名、無原始 UUID；刪除流程本身仍可追溯
  -- 探針須唯一限定本次呼叫寫入的列：anonymize_user 步驟 (9) 寫入的本筆
  -- actor_id 為 NULL（行為人即被刪帳號 E，假名化後為空）；14 號套件
  -- 先執行時留存的 B04 夾具列雖經目標側假名化、target_pseudonym 亦為
  -- E 的假名，但其行為人為合法第三方 A，actor_id 非 NULL，故加
  -- actor_id is null 可排除夾具列，只取本次刪除留痕的列。
  select * into r from public.audit_log where action = 'account_deleted' and target_pseudonym = v_expected and actor_id is null;
  if r is null then fails := fails || '找不到 E 的 account_deleted 假名紀錄；';
  elsif r.target_id is not null or r.actor_id is not null or r.target_type <> 'user' then
    fails := fails || 'account_deleted 紀錄仍含原始 UUID 連結；';
  end if;

  if fails = '' then insert into public.test_results values ('B01-05','PASS','刪除後 E 的原始 UUID 連結全數移除（actor／target 皆 0 筆）；假名保留且雙側一致；非 user 目標（帖子）未動；account_deleted 以假名留痕');
  else insert into public.test_results values ('B01-05','FAIL',fails); end if;
exception when others then
  insert into public.test_results values ('B01-05','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B01-06：一般用戶（authenticated／anon）讀 audit_log 被拒（為空） ----------
\c chasing_test_b01 tester
do $$
declare v int;
begin
  perform set_config('app.current_user', '22222222-2222-2222-2222-222222222222', false);
  perform set_config('app.is_admin', 'false', false);
  perform set_config('app.role', 'authenticated', false);
  select count(*) into v from public.audit_log;
  if v = 0 then insert into public.test_results values ('B01-06','PASS','authenticated 一般用戶讀 audit_log 為空（含假名化紀錄在內，全部不可見）');
  else insert into public.test_results values ('B01-06','FAIL','一般用戶看到 audit_log '||v||' 筆'); end if;
exception when others then
  insert into public.test_results values ('B01-06','FAIL','意外錯誤：'||sqlerrm);
end $$;

\c chasing_test_b01 anon
do $$
declare v int;
begin
  select count(*) into v from public.audit_log;
  if v = 0 then insert into public.test_results values ('B01-06b','PASS','anon 讀 audit_log 為空');
  else insert into public.test_results values ('B01-06b','FAIL','anon 看到 audit_log '||v||' 筆'); end if;
exception when others then
  insert into public.test_results values ('B01-06b','FAIL','意外錯誤：'||sqlerrm);
end $$;

\c chasing_test_b01 authenticated
do $$
declare v int;
begin
  perform set_config('app.current_user', '22222222-2222-2222-2222-222222222222', false);
  perform set_config('app.is_admin', 'false', false);
  perform set_config('app.role', 'authenticated', false);
  select count(*) into v from public.audit_log;
  if v = 0 then insert into public.test_results values ('B01-06c','PASS','authenticated 角色（Data API 身份）讀 audit_log 為空');
  else insert into public.test_results values ('B01-06c','FAIL','authenticated 角色看到 audit_log '||v||' 筆'); end if;
exception when others then
  insert into public.test_results values ('B01-06c','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B01-07：管理員／service_role 可讀（含假名欄位） ----------
\c chasing_test_b01 tester
do $$
declare v int; v_psn int;
begin
  perform set_config('app.current_user', '33333333-3333-3333-3333-333333333333', false);
  perform set_config('app.is_admin', 'true', false);
  perform set_config('app.role', 'authenticated', false);
  select count(*) into v from public.audit_log;
  select count(*) into v_psn from public.audit_log where actor_pseudonym is not null or target_pseudonym is not null;
  if v >= 1 and v_psn >= 1 then insert into public.test_results values ('B01-07','PASS','管理員讀到 audit_log '||v||' 筆，其中假名化紀錄 '||v_psn||' 筆（含假名欄位可見）');
  else insert into public.test_results values ('B01-07','FAIL','管理員看到 '||v||' 筆、假名化 '||v_psn||' 筆，預期皆 >= 1'); end if;
exception when others then
  insert into public.test_results values ('B01-07','FAIL','意外錯誤：'||sqlerrm);
end $$;

\c chasing_test_b01 service_role
do $$
declare v int;
begin
  select count(*) into v from public.audit_log;
  if v >= 1 then insert into public.test_results values ('B01-07b','PASS','service_role 讀到 audit_log '||v||' 筆（bypassrls，全數可見）');
  else insert into public.test_results values ('B01-07b','FAIL','service_role 看到 0 筆'); end if;
exception when others then
  insert into public.test_results values ('B01-07b','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B01-08：寫入含聯絡方式的 audit_log 被拒；正常寫入放行 ----------
do $$
declare v int;
begin
  -- 含手機的 action 應被觸發器明確拒絕
  begin
    insert into public.audit_log (actor_id, action, target_type) values (null, '聯絡我 0912345678', 'user');
    insert into public.test_results values ('B01-08','FAIL','含手機的 action 竟寫入 audit_log');
  exception when others then
    if sqlerrm like '%不得寫入聯絡方式%' then
      insert into public.test_results values ('B01-08','PASS','含手機的 action 被拒：'||left(sqlerrm, 60));
    else
      insert into public.test_results values ('B01-08','FAIL','被拒但不是聯絡方式守衛訊息：'||left(sqlerrm, 80));
    end if;
  end;
  -- 含郵箱的 target_type 應被拒絕
  begin
    insert into public.audit_log (actor_id, action, target_type) values (null, 'b01-clean', 'a@b.com');
    insert into public.test_results values ('B01-08b','FAIL','含郵箱的 target_type 竟寫入 audit_log');
  exception when others then
    if sqlerrm like '%不得寫入聯絡方式%' then
      insert into public.test_results values ('B01-08b','PASS','含郵箱的 target_type 被拒：'||left(sqlerrm, 60));
    else
      insert into public.test_results values ('B01-08b','FAIL','被拒但不是聯絡方式守衛訊息：'||left(sqlerrm, 80));
    end if;
  end;
  -- 正常寫入應放行，寫後清理（service_role 可刪；audit_log 無使用者 DELETE 政策，
  -- 此處清理僅為測試整潔，生產環境的稽核紀錄不應隨意刪除）
  begin
    insert into public.audit_log (actor_id, action, target_type) values (null, 'b01-clean-action', 'posts');
    select count(*) into v from public.audit_log where action = 'b01-clean-action';
    delete from public.audit_log where action = 'b01-clean-action';
    if v = 1 then insert into public.test_results values ('B01-08c','PASS','正常 audit_log 寫入放行（1 筆），已清理');
    else insert into public.test_results values ('B01-08c','FAIL','正常寫入筆數異常：'||v); end if;
  exception when others then
    insert into public.test_results values ('B01-08c','FAIL','正常寫入竟被拒：'||sqlerrm);
  end;
exception when others then
  insert into public.test_results values ('B01-08','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B01-09：金鑰與權限守衛 ----------
-- (a) tester 呼叫 audit_pseudonym 應被拒（EXECUTE 已收回）
\c chasing_test_b01 tester
do $$
begin
  begin
    perform public.audit_pseudonym('55555555-5555-5555-5555-555555555555', 'test-only-key', 1);
    insert into public.test_results values ('B01-09','FAIL','tester 竟能呼叫 audit_pseudonym');
  exception when others then
    if sqlerrm like '%permission denied%' then
      insert into public.test_results values ('B01-09','PASS','tester 呼叫 audit_pseudonym 被拒（42501）');
    else
      insert into public.test_results values ('B01-09','FAIL','被拒但不是權限訊息：'||left(sqlerrm, 80));
    end if;
  end;
exception when others then
  insert into public.test_results values ('B01-09','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- (b) tester 呼叫 backfill_audit_pseudonyms 應被拒
do $$
begin
  begin
    perform public.backfill_audit_pseudonyms('test-only-key', 1);
    insert into public.test_results values ('B01-09b','FAIL','tester 竟能呼叫 backfill_audit_pseudonyms');
  exception when others then
    if sqlerrm like '%permission denied%' then
      insert into public.test_results values ('B01-09b','PASS','tester 呼叫 backfill_audit_pseudonyms 被拒（42501）');
    else
      insert into public.test_results values ('B01-09b','FAIL','被拒但不是權限訊息：'||left(sqlerrm, 80));
    end if;
  end;
exception when others then
  insert into public.test_results values ('B01-09b','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- (c) service_role 不帶金鑰呼叫 anonymize_user(F) 應被拒，且 F 未被刪一半
\c chasing_test_b01 service_role
do $$
declare n int;
begin
  perform set_config('app.role', 'service_role', false);
  begin
    perform public.anonymize_user('66666666-6666-6666-6666-666666666666');
    insert into public.test_results values ('B01-09c','FAIL','不帶金鑰竟能執行刪除函數');
  exception when others then
    if sqlerrm like '%未提供 audit HMAC 金鑰%' then
      select count(*) into n from public.profiles where user_id = '66666666-6666-6666-6666-666666666666';
      if n = 1 then insert into public.test_results values ('B01-09c','PASS','不帶金鑰被拒（金鑰守衛），且 F 的 profiles 仍在（未刪一半）');
      else insert into public.test_results values ('B01-09c','FAIL','被拒但 F 的 profiles 已消失（n='||n||'），刪除未完整回滾'); end if;
    else
      insert into public.test_results values ('B01-09c','FAIL','被拒但不是金鑰守衛訊息：'||left(sqlerrm, 80));
    end if;
  end;
exception when others then
  insert into public.test_results values ('B01-09c','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- (d) audit_pseudonym 金鑰為空／版本 < 1 應拋錯
do $$
begin
  begin
    perform public.audit_pseudonym('55555555-5555-5555-5555-555555555555', null, 1);
    insert into public.test_results values ('B01-09d','FAIL','金鑰為空竟算出假名');
  exception when others then
    if sqlerrm like '%未提供 HMAC 金鑰%' then
      insert into public.test_results values ('B01-09d','PASS','金鑰為空被拒（無預設金鑰、無 fallback）');
    else
      insert into public.test_results values ('B01-09d','FAIL','被拒但不是金鑰守衛訊息：'||left(sqlerrm, 80));
    end if;
  end;
  begin
    perform public.audit_pseudonym('55555555-5555-5555-5555-555555555555', 'test-only-key', 0);
    insert into public.test_results values ('B01-09e','FAIL','版本 0 竟算出假名');
  exception when others then
    if sqlerrm like '%金鑰版本%' then
      insert into public.test_results values ('B01-09e','PASS','版本 0 被拒');
    else
      insert into public.test_results values ('B01-09e','FAIL','被拒但不是版本守衛訊息：'||left(sqlerrm, 80));
    end if;
  end;
exception when others then
  insert into public.test_results values ('B01-09d','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B01-10：回填 helper（H）＋冪等＋非 user 目標不動 ----------
insert into public.audit_log (actor_id, action, target_type, target_id) values
  ('77777777-7777-7777-7777-777777777777', 'b01-h-action', 'posts', 'aaaaaaaa-0002-4000-8000-000000000002'),
  ('22222222-2222-2222-2222-222222222222', 'b01-target-h', 'user', '77777777-7777-7777-7777-777777777777');

do $$
declare
  fails text := '';
  v_result jsonb;
  v_expected_h text;
  v_expected_a text;
  r record;
begin
  perform set_config('app.role', 'service_role', false);
  v_expected_h := public.audit_pseudonym('77777777-7777-7777-7777-777777777777', 'test-only-key', 1);
  v_expected_a := public.audit_pseudonym('11111111-1111-1111-1111-111111111111', 'test-only-key', 1);

  v_result := public.backfill_audit_pseudonyms('test-only-key', 1);
  if (v_result->>'actor_rows')::int < 1 or (v_result->>'target_rows')::int < 1 then
    fails := fails || '回填筆數異常：'||v_result::text||'；';
  end if;

  -- H 的行為人側
  select * into r from public.audit_log where action = 'b01-h-action';
  if r is null then fails := fails || 'H 的 r1 消失；';
  elsif r.actor_id is not null or r.actor_pseudonym <> v_expected_h or r.actor_pseudonym_key_version <> 1
     or r.target_id <> 'aaaaaaaa-0002-4000-8000-000000000002'::uuid or r.target_pseudonym is not null then
    fails := fails || 'H 的行為人側回填不正確（帖子目標應保留）；';
  end if;
  -- H 的目標側
  select * into r from public.audit_log where action = 'b01-target-h';
  if r is null then fails := fails || 'H 的 r2 消失；';
  elsif r.target_id is not null or r.target_pseudonym <> v_expected_h or r.target_pseudonym_key_version <> 1
     or r.actor_id <> '22222222-2222-2222-2222-222222222222'::uuid then
    fails := fails || 'H 的目標側回填不正確；';
  end if;
  -- 02b 夾具舊列（A 的 test-action）亦應被回填
  select * into r from public.audit_log where action = 'test-action';
  if r is null then fails := fails || '夾具 test-action 列消失；';
  elsif r.actor_id is not null or r.actor_pseudonym <> v_expected_a then
    fails := fails || '夾具舊列未被回填；';
  end if;

  -- 冪等：重跑應為 0／0
  v_result := public.backfill_audit_pseudonyms('test-only-key', 1);
  if (v_result->>'actor_rows')::int <> 0 or (v_result->>'target_rows')::int <> 0 then
    fails := fails || '重跑回填不冪等：'||v_result::text||'；';
  end if;

  if fails = '' then insert into public.test_results values ('B01-10','PASS','回填完成：H 雙側＋夾具舊列皆假名化，非 user 目標保留；重跑 0／0（冪等）');
  else insert into public.test_results values ('B01-10','FAIL',fails); end if;
exception when others then
  insert into public.test_results values ('B01-10','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B01-11：F-R1 修復——自由文字欄位含原始 UUID 即拒絕（審查探針 R6 原案例重現） ----------
-- 審查發現：舊觸發器只比對 redact_pii，首段含字母的 UUID（如 abcdefab-…）完全通過；
-- 數字開頭的 UUID 被拒僅因 redact_pii 誤判前 8 位為電話。修復後須以 UUID 守衛明確拒絕。
do $$
begin
  -- (a) 字母開頭 UUID 寫入 action（審查探針原案例一）
  begin
    insert into public.audit_log (action, target_type) values ('user abcdefab-1234-4000-8000-000000000001 deleted', 'posts');
    insert into public.test_results values ('B01-11','FAIL','字母開頭 UUID 竟寫入 action');
  exception when others then
    if sqlerrm like '%不得寫入原始 UUID%' then
      insert into public.test_results values ('B01-11','PASS','字母開頭 UUID 寫入 action 被拒（UUID 守衛）：'||left(sqlerrm, 50));
    else
      insert into public.test_results values ('B01-11','FAIL','被拒但不是 UUID 守衛訊息：'||left(sqlerrm, 80));
    end if;
  end;
  -- (b) 另一組字母開頭 UUID（審查探針原案例二）
  begin
    insert into public.audit_log (action, target_type) values ('id a1b2c3d4-1234-4000-8000-000000000001', 'posts');
    insert into public.test_results values ('B01-11b','FAIL','UUID 竟寫入 action（第二組）');
  exception when others then
    if sqlerrm like '%不得寫入原始 UUID%' then
      insert into public.test_results values ('B01-11b','PASS','第二組 UUID 寫入 action 被拒（UUID 守衛）');
    else
      insert into public.test_results values ('B01-11b','FAIL','被拒但不是 UUID 守衛訊息：'||left(sqlerrm, 80));
    end if;
  end;
  -- (c) 數字開頭 UUID：舊版僅因 redact_pii 誤判電話而被拒；現須以 UUID 守衛明確拒絕
  begin
    insert into public.audit_log (action, target_type) values ('ref 55555555-5555-5555-5555-555555555555', 'posts');
    insert into public.test_results values ('B01-11c','FAIL','數字開頭 UUID 竟寫入 action');
  exception when others then
    if sqlerrm like '%不得寫入原始 UUID%' then
      insert into public.test_results values ('B01-11c','PASS','數字開頭 UUID 寫入 action 被拒（UUID 守衛，非電話誤判）');
    else
      insert into public.test_results values ('B01-11c','FAIL','被拒但不是 UUID 守衛訊息：'||left(sqlerrm, 80));
    end if;
  end;
  -- (d) UUID 寫入 target_type
  begin
    insert into public.audit_log (action, target_type) values ('b01-11d', 'user abcdefab-1234-4000-8000-000000000001');
    insert into public.test_results values ('B01-11d','FAIL','UUID 竟寫入 target_type');
  exception when others then
    if sqlerrm like '%不得寫入原始 UUID%' then
      insert into public.test_results values ('B01-11d','PASS','UUID 寫入 target_type 被拒（UUID 守衛）');
    else
      insert into public.test_results values ('B01-11d','FAIL','被拒但不是 UUID 守衛訊息：'||left(sqlerrm, 80));
    end if;
  end;
  -- (e) UPDATE 注入 UUID（對照 R6d：UPDATE 注入手機已擋，UUID 亦須擋）
  begin
    insert into public.audit_log (action, target_type) values ('b01-11e-clean', 'posts');
    begin
      update public.audit_log set action = 'now abcdefab-1234-4000-8000-000000000001' where action = 'b01-11e-clean';
      insert into public.test_results values ('B01-11e','FAIL','UPDATE 竟能注入 UUID');
    exception when others then
      if sqlerrm like '%不得寫入原始 UUID%' then
        insert into public.test_results values ('B01-11e','PASS','UPDATE 注入 UUID 被拒（UUID 守衛）');
      else
        insert into public.test_results values ('B01-11e','FAIL','被拒但不是 UUID 守衛訊息：'||left(sqlerrm, 80));
      end if;
    end;
    delete from public.audit_log where action = 'b01-11e-clean';
  exception when others then
    insert into public.test_results values ('B01-11e','FAIL','意外錯誤：'||sqlerrm);
  end;
  -- (f) 假名格式字串可寫入（不得誤判）：psn:v1:<64 位 hex> 不是 UUID 格式
  begin
    insert into public.audit_log (action, target_type) values ('b01-11f psn:v1:' || repeat('a',64), 'posts');
    delete from public.audit_log where action like 'b01-11f%';
    insert into public.test_results values ('B01-11f','PASS','含假名字串的 action 正常寫入（UUID 守衛不誤判假名）');
  exception when others then
    insert into public.test_results values ('B01-11f','FAIL','含假名字串的 action 竟被拒：'||sqlerrm);
  end;
exception when others then
  insert into public.test_results values ('B01-11','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B01-12：F-R2 修復——假名內嵌版本與版本欄位不一致即拒絕（審查探針 R5d 原案例重現） ----------
do $$
begin
  -- (a) actor 側：字串 v2、欄位 1（審查探針原案例）
  begin
    insert into public.audit_log (actor_pseudonym, actor_pseudonym_key_version, action, target_type)
    values ('psn:v2:' || repeat('a',64), 1, 'b01-12a', 'posts');
    insert into public.test_results values ('B01-12','FAIL','假名內嵌 v2／欄位 1 的不一致組合竟寫入');
  exception when others then
    if sqlerrm like '%version_match%' then
      insert into public.test_results values ('B01-12','PASS','假名內嵌版本與欄位不一致被拒（版本一致約束）：'||left(sqlerrm, 70));
    else
      insert into public.test_results values ('B01-12','FAIL','被拒但不是版本一致約束訊息：'||left(sqlerrm, 80));
    end if;
  end;
  -- (b) target 側同樣不一致
  begin
    insert into public.audit_log (target_pseudonym, target_pseudonym_key_version, action, target_type)
    values ('psn:v2:' || repeat('b',64), 1, 'b01-12b', 'user');
    insert into public.test_results values ('B01-12b','FAIL','target 側版本不一致竟寫入');
  exception when others then
    if sqlerrm like '%version_match%' then
      insert into public.test_results values ('B01-12b','PASS','target 側版本不一致被拒（版本一致約束）');
    else
      insert into public.test_results values ('B01-12b','FAIL','被拒但不是版本一致約束訊息：'||left(sqlerrm, 80));
    end if;
  end;
  -- (c) 一致組合可寫入（v2 字串＋欄位 2），寫後清理
  begin
    insert into public.audit_log (actor_pseudonym, actor_pseudonym_key_version, action, target_type)
    values ('psn:v2:' || repeat('c',64), 2, 'b01-12c', 'posts');
    delete from public.audit_log where action = 'b01-12c';
    insert into public.test_results values ('B01-12c','PASS','版本一致的假名（v2／2）正常寫入，已清理');
  exception when others then
    insert into public.test_results values ('B01-12c','FAIL','版本一致的假名竟被拒：'||sqlerrm);
  end;
exception when others then
  insert into public.test_results values ('B01-12','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B01-13：F-R3 修復——回填／刪除金鑰版本一致性（審查探針 R9 原案例重現） ----------
-- 背景狀態（此前測試已建立）：登記表 v1 已綁定 'test-only-key'（06 刪 D、
-- B01-05 刪 E、B01-10 回填皆用此金鑰 v1）；既有假名列皆為 v1。
-- 測試金鑰 'another-test-key' 與 'rev-key-A'／'rev-key-B' 皆為本測試專用，
-- 絕非真實金鑰。
do $$
declare
  v_result jsonb;
  v_expected_f text;
  n int;
begin
  perform set_config('app.role', 'service_role', false);

  -- (a) 回填用不同金鑰、同版本 v1 → 指紋校驗拒絕（R9 核心：同版本不同金鑰）
  begin
    v_result := public.backfill_audit_pseudonyms('another-test-key', 1);
    insert into public.test_results values ('B01-13','FAIL','回填用不同金鑰（同版本 v1）竟執行成功：'||v_result::text);
  exception when others then
    if sqlerrm like '%HMAC 金鑰與版本不符%' then
      insert into public.test_results values ('B01-13','PASS','回填用不同金鑰（同版本 v1）被拒（指紋校驗）：'||left(sqlerrm, 60));
    else
      insert into public.test_results values ('B01-13','FAIL','被拒但不是指紋校驗訊息：'||left(sqlerrm, 80));
    end if;
  end;

  -- (b) 回填用同一金鑰、非當前版本 v2 → 版本校驗拒絕（既有假名皆為 v1）
  begin
    v_result := public.backfill_audit_pseudonyms('test-only-key', 2);
    insert into public.test_results values ('B01-13b','FAIL','回填用非當前版本 v2 竟執行成功：'||v_result::text);
  exception when others then
    if sqlerrm like '%回填金鑰版本須與 audit_log 既有假名版本一致%' then
      insert into public.test_results values ('B01-13b','PASS','回填用非當前版本 v2 被拒（版本校驗：當前為 v1）');
    else
      insert into public.test_results values ('B01-13b','FAIL','被拒但不是版本校驗訊息：'||left(sqlerrm, 80));
    end if;
  end;

  -- (c) 回填用同一金鑰、當前版本 v1 → 正常執行（冪等重跑 0／0，見 B01-10）
  begin
    v_result := public.backfill_audit_pseudonyms('test-only-key', 1);
    if (v_result->>'actor_rows')::int = 0 and (v_result->>'target_rows')::int = 0 then
      insert into public.test_results values ('B01-13c','PASS','回填用同一金鑰＋當前版本 v1 正常執行（0／0 冪等，未被誤拒）');
    else
      insert into public.test_results values ('B01-13c','FAIL','回填筆數異常（預期 0／0）：'||v_result::text);
    end if;
  exception when others then
    insert into public.test_results values ('B01-13c','FAIL','回填用同一金鑰＋當前版本竟被拒：'||sqlerrm);
  end;

  -- (d) 刪除用不同金鑰、同版本 v1 → 指紋校驗拒絕，且 F 未被刪一半
  begin
    perform public.anonymize_user('66666666-6666-6666-6666-666666666666', 'another-test-key', 1);
    insert into public.test_results values ('B01-13d','FAIL','刪除用不同金鑰（同版本 v1）竟執行成功');
  exception when others then
    if sqlerrm like '%HMAC 金鑰與版本不符%' then
      select count(*) into n from public.profiles where user_id = '66666666-6666-6666-6666-666666666666';
      if n = 1 then insert into public.test_results values ('B01-13d','PASS','刪除用不同金鑰（同版本 v1）被拒（指紋校驗），且 F 的 profiles 仍在（未刪一半）');
      else insert into public.test_results values ('B01-13d','FAIL','被拒但 F 的 profiles 已消失（n='||n||'），刪除未完整回滾'); end if;
    else
      insert into public.test_results values ('B01-13d','FAIL','被拒但不是指紋校驗訊息：'||left(sqlerrm, 80));
    end if;
  end;

  -- (e) R9 全流程重現（新版本 v2）：F 先以金鑰 A（rev-key-A）v2 刪除 → 再寫一筆
  -- 指向 F 的原始 UUID 列 → 以金鑰 B（rev-key-B）v2 回填須被拒；改以金鑰 A 回填
  -- 須成功，且 F 的全部紀錄收斂為同一假名（鏈未分裂）。
  begin
    insert into public.audit_log (actor_id, action, target_type, target_id) values
      ('66666666-6666-6666-6666-666666666666', 'b01-13-f1', 'posts', 'aaaaaaaa-0003-4000-8000-000000000003'),
      ('22222222-2222-2222-2222-222222222222', 'b01-13-f2', 'user', '66666666-6666-6666-6666-666666666666');
    perform public.anonymize_user('66666666-6666-6666-6666-666666666666', 'rev-key-A', 2);
    v_expected_f := public.audit_pseudonym('66666666-6666-6666-6666-666666666666', 'rev-key-A', 2);
    -- 刪除後再寫一筆指向 F 的原始 UUID 列（模擬 0009 前遺留列在刪除後才被發現）
    insert into public.audit_log (actor_id, action, target_type, target_id)
    values ('66666666-6666-6666-6666-666666666666', 'b01-13-f3', 'posts', 'aaaaaaaa-0004-4000-8000-000000000004');
    -- 以金鑰 B 回填 → 須被拒；拒絕後原始列仍為原始狀態（fail-closed，不留半筆）
    begin
      v_result := public.backfill_audit_pseudonyms('rev-key-B', 2);
      insert into public.test_results values ('B01-13e','FAIL','R9 重現：金鑰 B 回填竟執行成功：'||v_result::text);
    exception when others then
      if sqlerrm not like '%HMAC 金鑰與版本不符%' then
        insert into public.test_results values ('B01-13e','FAIL','R9 重現：金鑰 B 回填被拒但不是指紋校驗訊息：'||left(sqlerrm, 80));
      else
        select count(*) into n from public.audit_log where action = 'b01-13-f3' and actor_id = '66666666-6666-6666-6666-666666666666';
        if n <> 1 then
          insert into public.test_results values ('B01-13e','FAIL','R9 重現：金鑰 B 回填被拒，但遺留原始列狀態異常（n='||n||'）');
        else
          -- 改以金鑰 A 回填 → 須成功，且 F 的全部紀錄收斂為同一假名
          v_result := public.backfill_audit_pseudonyms('rev-key-A', 2);
          select count(*) into n from public.audit_log
          where action in ('b01-13-f1', 'b01-13-f3') and actor_pseudonym = v_expected_f;
          if n <> 2 then
            insert into public.test_results values ('B01-13e','FAIL','R9 重現：金鑰 A 回填後行為人側假名不一致（n='||n||'，預期 2）');
          else
            select count(*) into n from public.audit_log
            where action in ('b01-13-f2', 'account_deleted') and target_pseudonym = v_expected_f;
            if n <> 2 then
              insert into public.test_results values ('B01-13e','FAIL','R9 重現：金鑰 A 回填後目標側假名不一致（n='||n||'，預期 2：f2＋account_deleted）');
            else
              insert into public.test_results values ('B01-13e','PASS','R9 重現通過：金鑰 B 回填被拒（指紋校驗），改以金鑰 A 回填成功，F 的 4 筆紀錄收斂為同一假名（鏈未分裂）');
            end if;
          end if;
        end if;
      end if;
    end;
  exception when others then
    insert into public.test_results values ('B01-13e','FAIL','意外錯誤：'||sqlerrm);
  end;
exception when others then
  insert into public.test_results values ('B01-13','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B01-14：F-R4 修復——+886 國際格式與空格分隔手機寫入 audit_log 即拒絕（審查探針 R6 原案例重現） ----------
-- 修復範圍限於 0009 的 trg_audit_log_no_contact，不改 0008 的 redact_pii。
do $$
begin
  -- (a) +886 手機寫入 action（審查探針原案例一）
  begin
    insert into public.audit_log (action, target_type) values ('call +886912345678', 'posts');
    insert into public.test_results values ('B01-14','FAIL','+886 手機竟寫入 action');
  exception when others then
    if sqlerrm like '%不得寫入聯絡方式%' then
      insert into public.test_results values ('B01-14','PASS','+886 手機寫入 action 被拒（聯絡方式守衛）');
    else
      insert into public.test_results values ('B01-14','FAIL','被拒但不是聯絡方式守衛訊息：'||left(sqlerrm, 80));
    end if;
  end;
  -- (b) 空格分隔手機寫入 action（審查探針原案例二）
  begin
    insert into public.audit_log (action, target_type) values ('電話 0912 345 678', 'posts');
    insert into public.test_results values ('B01-14b','FAIL','空格分隔手機竟寫入 action');
  exception when others then
    if sqlerrm like '%不得寫入聯絡方式%' then
      insert into public.test_results values ('B01-14b','PASS','空格分隔手機寫入 action 被拒（聯絡方式守衛）');
    else
      insert into public.test_results values ('B01-14b','FAIL','被拒但不是聯絡方式守衛訊息：'||left(sqlerrm, 80));
    end if;
  end;
  -- (c) +86 大陸國際格式手機（同類延伸：國際格式一併覆蓋）
  begin
    insert into public.audit_log (action, target_type) values ('call +8613812345678', 'posts');
    insert into public.test_results values ('B01-14c','FAIL','+86 手機竟寫入 action');
  exception when others then
    if sqlerrm like '%不得寫入聯絡方式%' then
      insert into public.test_results values ('B01-14c','PASS','+86 手機寫入 action 被拒（聯絡方式守衛）');
    else
      insert into public.test_results values ('B01-14c','FAIL','被拒但不是聯絡方式守衛訊息：'||left(sqlerrm, 80));
    end if;
  end;
  -- (d) 連字號分隔手機
  begin
    insert into public.audit_log (action, target_type) values ('電話 0912-345-678', 'posts');
    insert into public.test_results values ('B01-14d','FAIL','連字號分隔手機竟寫入 action');
  exception when others then
    if sqlerrm like '%不得寫入聯絡方式%' then
      insert into public.test_results values ('B01-14d','PASS','連字號分隔手機寫入 action 被拒（聯絡方式守衛）');
    else
      insert into public.test_results values ('B01-14d','FAIL','被拒但不是聯絡方式守衛訊息：'||left(sqlerrm, 80));
    end if;
  end;
  -- (e) +886 手機寫入 target_type
  begin
    insert into public.audit_log (action, target_type) values ('b01-14e', 'call +886912345678');
    insert into public.test_results values ('B01-14e','FAIL','+886 手機竟寫入 target_type');
  exception when others then
    if sqlerrm like '%不得寫入聯絡方式%' then
      insert into public.test_results values ('B01-14e','PASS','+886 手機寫入 target_type 被拒（聯絡方式守衛）');
    else
      insert into public.test_results values ('B01-14e','FAIL','被拒但不是聯絡方式守衛訊息：'||left(sqlerrm, 80));
    end if;
  end;
  -- (f) 正常寫入仍放行（對照：含日期數字的 action 不應誤判）
  begin
    insert into public.audit_log (action, target_type) values ('b01-14f event 20261202', 'posts');
    delete from public.audit_log where action = 'b01-14f event 20261202';
    insert into public.test_results values ('B01-14f','PASS','含日期數字的正常 action 寫入放行（守衛不誤判）');
  exception when others then
    insert into public.test_results values ('B01-14f','FAIL','正常寫入竟被拒：'||sqlerrm);
  end;
exception when others then
  insert into public.test_results values ('B01-14','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B01 測試結果 ----------
select test_id, status, detail from public.test_results where test_id like 'B01-%' order by test_id;

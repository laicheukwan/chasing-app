-- CHASING V0.2 階段 B — SEC-09 時區測試：20-sec09-tz-tests.sql
-- 對應設計 sec09/05（任務 5：四函數日邊界改為雙重 AT TIME ZONE 'UTC'；
-- 「每日」維持 UTC，不得改 KST 日）。
-- 執行方式：先以 rebuild-sec09.sh 建 chasing_sec09（0001–0014＋夾具＋基線＋16＋17＋19），
-- 再以 service_role 跑本檔：
--   PGHOST=/tmp PGPORT=5433 psql -d chasing_sec09 -U service_role -f 20-sec09-tz-tests.sql
-- 本檔一律用絕對時刻字面（以 now() 的 UTC 日動態算出當日 00:00／16:00／
-- 昨日 20:00／昨日 23:59:59 等錨點）斷言，絕不用 date_trunc('day', now()) 作斷言。
-- 本檔不引用任何 0014 專屬物件，可在對照庫 chasing_sec09_ctrl（0001–0013）
-- 上原樣執行：修復前 TZ-03 應 FAIL（KST 會話下舊寫法把昨日 20:00 UTC
-- 的帖子計入 KST 當日），修復後 TZ-03 應 PASS；其餘項兩庫皆應 PASS。
-- TZ-05（並行雙時區）須真並行，見 dbtest/17-sec09-concurrency.sh 的 PAR-10，
-- 其結果以 test_id 'TZ-05' 寫入 test_results，本檔不重複記錄。
-- 測試帳號：U50=50505050-5050-4505-8505-050505050505／
-- U51=51515151-5151-4515-8515-151515151515／U52=52525252-5252-4525-8525-252525252525／
-- U60=60606060-6060-4606-8606-060606060606／U61=61616161-6161-4616-8616-161616161616／
-- U62=62626262-6262-4626-8626-262626262626／U70=70707070-7070-4707-8707-070707070707／
-- U71=71717171-7171-4717-8717-171717171717。
-- 每項測試一個或數個 DO 區塊，結果寫入 public.test_results（PASS／FAIL／SKIP＋說明）。
-- 注意：本檔以 \c 切換 tester／service_role；資料庫名寫死 chasing_sec09
--（本任務的隔離庫；對照庫執行時以 sed 複本換名，原檔不動）。

\c chasing_sec09 service_role

-- ---------- 測試帳號 U50～U52／U60～U62／U70～U71 ----------
insert into auth.users (id, email) values
  ('50505050-5050-4505-8505-050505050505', 'u50@test.local'),
  ('51515151-5151-4515-8515-151515151515', 'u51@test.local'),
  ('52525252-5252-4525-8525-252525252525', 'u52@test.local'),
  ('60606060-6060-4606-8606-060606060606', 'u60@test.local'),
  ('61616161-6161-4616-8616-161616161616', 'u61@test.local'),
  ('62626262-6262-4626-8626-262626262626', 'u62@test.local'),
  ('70707070-7070-4707-8707-070707070707', 'u70@test.local'),
  ('71717171-7171-4717-8717-171717171717', 'u71@test.local')
on conflict (id) do nothing;

-- ============================================================
-- TZ-01：UTC 日邊界對（帖子 35／日）
-- A：35 則種子為今日 23:59:59 UTC → 第 36 則被拒。
-- B：種子移為昨日 23:59:59 UTC → 新帖放行（午夜前 1 秒不計入次日）。
-- C：種子移為今日 00:00:00 UTC → 新帖被拒（午夜整點計入當日）。
-- ============================================================
\c chasing_sec09 service_role
do $$
declare v_today_235959 timestamptz;
begin
  v_today_235959 := (date_trunc('day', now() AT TIME ZONE 'UTC') AT TIME ZONE 'UTC') + interval '23 hours 59 minutes 59 seconds';
  insert into public.posts (id, author_id, kind, title, body, status, created_at)
  select ('aaaaaaaa-20' || lpad(i::text, 2, '0') || '-4000-8000-0000000000' || lpad(i::text, 2, '0'))::uuid,
         '50505050-5050-4505-8505-050505050505', 'free', 'TZ-01 帖 ' || i, '內文', 'published', v_today_235959
  from generate_series(1, 35) i;
exception when others then
  insert into public.test_results values ('TZ-01','FAIL','建立種子帖失敗：'||sqlerrm);
end $$;
\c chasing_sec09 tester
do $$
declare n int;
begin
  select count(*) into n from public.test_results where test_id = 'TZ-01' and status = 'FAIL';
  if n > 0 then return; end if;
  perform set_config('app.current_user', '50505050-5050-4505-8505-050505050505', false);
  -- A：今日已有 35 則（23:59:59 UTC），第 36 則應被拒。
  begin
    insert into public.posts (author_id, kind, title, body)
    values ('50505050-5050-4505-8505-050505050505', 'free', 'TZ-01 第 36 帖', '內文');
    insert into public.test_results values ('TZ-01','FAIL','A 段：第 36 則帖子竟寫入成功（35 則種子為今日 23:59:59 UTC）');
    return;
  exception when others then
    if sqlerrm !~ '每人每日最多建立 35 則帖子' then
      insert into public.test_results values ('TZ-01','FAIL','A 段：第 36 帖被拒但訊息不符：'||left(sqlerrm, 100));
      return;
    end if;
  end;
exception when others then
  insert into public.test_results values ('TZ-01','FAIL','A 段意外錯誤：'||sqlerrm);
end $$;
\c chasing_sec09 service_role
do $$
declare n int; v_yday_235959 timestamptz;
begin
  select count(*) into n from public.test_results where test_id = 'TZ-01' and status = 'FAIL';
  if n > 0 then return; end if;
  v_yday_235959 := (date_trunc('day', now() AT TIME ZONE 'UTC') AT TIME ZONE 'UTC') - interval '1 second';
  update public.posts set created_at = v_yday_235959
  where author_id = '50505050-5050-4505-8505-050505050505' and id::text like 'aaaaaaaa-20%';
exception when others then
  insert into public.test_results values ('TZ-01','FAIL','B 段前置：移動種子失敗：'||sqlerrm);
end $$;
\c chasing_sec09 tester
do $$
declare n int;
begin
  select count(*) into n from public.test_results where test_id = 'TZ-01' and status = 'FAIL';
  if n > 0 then return; end if;
  perform set_config('app.current_user', '50505050-5050-4505-8505-050505050505', false);
  -- B：35 則皆為昨日 23:59:59 UTC，今日計數為 0，新帖應放行。
  begin
    insert into public.posts (author_id, kind, title, body)
    values ('50505050-5050-4505-8505-050505050505', 'free', 'TZ-01 測試帖 B', '內文');
  exception when others then
    insert into public.test_results values ('TZ-01','FAIL','B 段：種子皆為昨日 23:59:59 UTC，新帖竟被拒：'||left(sqlerrm, 100));
    return;
  end;
exception when others then
  insert into public.test_results values ('TZ-01','FAIL','B 段意外錯誤：'||sqlerrm);
end $$;
\c chasing_sec09 service_role
do $$
declare n int; v_today_000000 timestamptz;
begin
  select count(*) into n from public.test_results where test_id = 'TZ-01' and status = 'FAIL';
  if n > 0 then return; end if;
  v_today_000000 := date_trunc('day', now() AT TIME ZONE 'UTC') AT TIME ZONE 'UTC';
  -- 清掉 B 段成功建立的測試帖（否則 C 段計數含它，雖不影響結論但不乾淨）。
  delete from public.posts
  where author_id = '50505050-5050-4505-8505-050505050505' and title = 'TZ-01 測試帖 B';
  update public.posts set created_at = v_today_000000
  where author_id = '50505050-5050-4505-8505-050505050505' and id::text like 'aaaaaaaa-20%';
exception when others then
  insert into public.test_results values ('TZ-01','FAIL','C 段前置：移動種子／清理失敗：'||sqlerrm);
end $$;
\c chasing_sec09 tester
do $$
declare n int;
begin
  select count(*) into n from public.test_results where test_id = 'TZ-01' and status = 'FAIL';
  if n > 0 then return; end if;
  perform set_config('app.current_user', '50505050-5050-4505-8505-050505050505', false);
  -- C：35 則皆為今日 00:00:00 UTC，新帖應被拒。
  begin
    insert into public.posts (author_id, kind, title, body)
    values ('50505050-5050-4505-8505-050505050505', 'free', 'TZ-01 第 36 帖 C', '內文');
    insert into public.test_results values ('TZ-01','FAIL','C 段：第 36 則帖子竟寫入成功（35 則種子為今日 00:00:00 UTC）');
    return;
  exception when others then
    if sqlerrm !~ '每人每日最多建立 35 則帖子' then
      insert into public.test_results values ('TZ-01','FAIL','C 段：第 36 帖被拒但訊息不符：'||left(sqlerrm, 100));
      return;
    end if;
  end;
  insert into public.test_results values ('TZ-01','PASS','UTC 日邊界正確：35 則今日 23:59:59 UTC 計入當日（第 36 則拒）；移為昨日 23:59:59 UTC 後放行（午夜前 1 秒不計入次日）；移為今日 00:00:00 UTC 後再拒（午夜整點計入當日）');
exception when others then
  insert into public.test_results values ('TZ-01','FAIL','C 段意外錯誤：'||sqlerrm);
end $$;

-- ============================================================
-- TZ-02：KST 窗口——16:00 UTC＝KST 次日 01:00，計入 UTC 當日
-- 35 則種子為今日 16:00 UTC；若邊界誤用 KST 日，這 35 則屬 KST 次日，
-- 今日新建應放行；正確的 UTC 邊界下應被拒。
-- ============================================================
\c chasing_sec09 service_role
do $$
declare v_today_1600 timestamptz;
begin
  v_today_1600 := (date_trunc('day', now() AT TIME ZONE 'UTC') AT TIME ZONE 'UTC') + interval '16 hours';
  insert into public.posts (id, author_id, kind, title, body, status, created_at)
  select ('aaaaaaaa-21' || lpad(i::text, 2, '0') || '-4000-8000-0000000000' || lpad(i::text, 2, '0'))::uuid,
         '51515151-5151-4515-8515-151515151515', 'free', 'TZ-02 帖 ' || i, '內文', 'published', v_today_1600
  from generate_series(1, 35) i;
exception when others then
  insert into public.test_results values ('TZ-02','FAIL','建立種子帖失敗：'||sqlerrm);
end $$;
\c chasing_sec09 tester
do $$
declare n int;
begin
  select count(*) into n from public.test_results where test_id = 'TZ-02' and status = 'FAIL';
  if n > 0 then return; end if;
  perform set_config('app.current_user', '51515151-5151-4515-8515-151515151515', false);
  begin
    insert into public.posts (author_id, kind, title, body)
    values ('51515151-5151-4515-8515-151515151515', 'free', 'TZ-02 第 36 帖', '內文');
    insert into public.test_results values ('TZ-02','FAIL','第 36 則帖子竟寫入成功（35 則種子為今日 16:00 UTC＝KST 次日 01:00；邊界若誤用 KST 日即會放行）');
    return;
  exception when others then
    if sqlerrm !~ '每人每日最多建立 35 則帖子' then
      insert into public.test_results values ('TZ-02','FAIL','第 36 帖被拒但訊息不符：'||left(sqlerrm, 100));
      return;
    end if;
  end;
  insert into public.test_results values ('TZ-02','PASS','KST 窗口正確：今日 16:00 UTC（KST 次日 01:00）的 35 則計入 UTC 當日，第 36 則被拒（邊界為 UTC 日，非 KST 日）');
exception when others then
  insert into public.test_results values ('TZ-02','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ============================================================
-- TZ-03：Session 時區切換——唯一能證偽時區依賴的測試
-- 35 則種子為昨日 20:00 UTC（＝KST 今日 05:00）。
-- 修復後（UTC 邊界）：種子不計入 UTC 當日，KST 會話下新建放行。
-- 修復前（date_trunc('day', now()) 隨會話時區）：KST 會話的邊界為
-- KST 今日 00:00＝昨日 15:00 UTC，種子（昨日 20:00 UTC）在界內，
-- 新建被拒 → 對照庫（0001–0013）上本項應 FAIL。
-- 時段依賴（2026-12-04 註）：本項僅 00:00–15:00 UTC 能區分——此時 KST
-- 今日＝UTC 今日；15:00–24:00 UTC 時 KST 已是次日，舊守衛亦不計入種子，
-- 對照庫亦 PASS，無法區分（dual-compare 接受主 PASS＋對照 PASS 並註明）。
-- ============================================================
\c chasing_sec09 service_role
do $$
declare v_yday_2000 timestamptz;
begin
  v_yday_2000 := (date_trunc('day', now() AT TIME ZONE 'UTC') AT TIME ZONE 'UTC') - interval '4 hours';
  insert into public.posts (id, author_id, kind, title, body, status, created_at)
  select ('aaaaaaaa-22' || lpad(i::text, 2, '0') || '-4000-8000-0000000000' || lpad(i::text, 2, '0'))::uuid,
         '52525252-5252-4525-8525-252525252525', 'free', 'TZ-03 帖 ' || i, '內文', 'published', v_yday_2000
  from generate_series(1, 35) i;
exception when others then
  insert into public.test_results values ('TZ-03','FAIL','建立種子帖失敗：'||sqlerrm);
end $$;
\c chasing_sec09 tester
do $$
declare n int; v_tz text;
begin
  select count(*) into n from public.test_results where test_id = 'TZ-03' and status = 'FAIL';
  if n > 0 then return; end if;
  perform set_config('app.current_user', '52525252-5252-4525-8525-252525252525', false);
  -- 會話時區切為首爾；SET LOCAL 僅限本交易，INSERT 與守衛在同一交易內。
  set local time zone 'Asia/Seoul';
  v_tz := current_setting('TimeZone');
  if v_tz <> 'Asia/Seoul' then
    insert into public.test_results values ('TZ-03','FAIL','會話時區未切為 Asia/Seoul（實為 '||v_tz||'），測試無意義');
    return;
  end if;
  begin
    insert into public.posts (author_id, kind, title, body)
    values ('52525252-5252-4525-8525-252525252525', 'free', 'TZ-03 測試帖', '內文');
  exception when others then
    if sqlerrm ~ '每人每日最多建立 35 則帖子' then
      insert into public.test_results values ('TZ-03','FAIL','KST 會話下新建被拒：昨日 20:00 UTC 的 35 則被計入 KST 當日（修復前行為；對照庫上此 FAIL 為預期）');
    else
      insert into public.test_results values ('TZ-03','FAIL','新建被拒但訊息不符：'||left(sqlerrm, 100));
    end if;
    return;
  end;
  insert into public.test_results values ('TZ-03','PASS','Session 時區切換無影響：KST 會話下，昨日 20:00 UTC 的 35 則不計入 UTC 當日，新建放行（時區依賴已修復）');
exception when others then
  insert into public.test_results values ('TZ-03','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ============================================================
-- TZ-04：PAIR 情境日邊界（對話每對每情境每日 1 條）
-- A：舊對話移為昨日 23:59:59 UTC → 同日新申請放行。
-- B：舊對話移為今日 00:00:00 UTC → 同日新申請被 [F14_CTX_DAILY] 拒絕。
-- 兩半用不同配對／不同事件，互不干擾。
-- ============================================================
\c chasing_sec09 service_role
do $$
begin
  insert into public.posts (id, author_id, kind, title, body, status, created_at, event_id) values
    ('aaaaaaaa-2401-4000-8000-000000000001', '61616161-6161-4616-8616-161616161616', 'free', 'TZ-04 帖 A', '內文', 'published', now() - interval '1 day', 'test-ctx-tz04a'),
    ('aaaaaaaa-2402-4000-8000-000000000002', '62626262-6262-4626-8626-262626262626', 'free', 'TZ-04 帖 B', '內文', 'published', now() - interval '1 day', 'test-ctx-tz04b');
exception when others then
  insert into public.test_results values ('TZ-04','FAIL','建立帖子失敗：'||sqlerrm);
end $$;
-- A 段：U60→U61 建對話、關閉、移為昨日 23:59:59 UTC，次日新申請應放行。
\c chasing_sec09 tester
do $$
declare n int; k text;
begin
  select count(*) into n from public.test_results where test_id = 'TZ-04' and status = 'FAIL';
  if n > 0 then return; end if;
  perform set_config('app.current_user', '60606060-6060-4606-8606-060606060606', false);
  insert into public.conversations (id, post_id, initiator_id, owner_id)
  values ('bbbbbbbb-2401-4000-8000-000000000001', 'aaaaaaaa-2401-4000-8000-000000000001',
          '60606060-6060-4606-8606-060606060606', '61616161-6161-4616-8616-161616161616');
  select context_key into k from public.conversations where id = 'bbbbbbbb-2401-4000-8000-000000000001';
  if k <> 'evt:test-ctx-tz04a' then
    insert into public.test_results values ('TZ-04','FAIL','A 段：情境鍵為 '||coalesce(k, 'NULL')||'，預期 evt:test-ctx-tz04a');
    return;
  end if;
  update public.conversations set status = 'closed' where id = 'bbbbbbbb-2401-4000-8000-000000000001';
exception when others then
  insert into public.test_results values ('TZ-04','FAIL','A 段建立／關閉對話失敗：'||sqlerrm);
end $$;
\c chasing_sec09 service_role
do $$
declare n int; v_yday_235959 timestamptz;
begin
  select count(*) into n from public.test_results where test_id = 'TZ-04' and status = 'FAIL';
  if n > 0 then return; end if;
  v_yday_235959 := (date_trunc('day', now() AT TIME ZONE 'UTC') AT TIME ZONE 'UTC') - interval '1 second';
  update public.conversations set created_at = v_yday_235959 where id = 'bbbbbbbb-2401-4000-8000-000000000001';
exception when others then
  insert into public.test_results values ('TZ-04','FAIL','A 段前置：移動對話失敗：'||sqlerrm);
end $$;
\c chasing_sec09 tester
do $$
declare n int;
begin
  select count(*) into n from public.test_results where test_id = 'TZ-04' and status = 'FAIL';
  if n > 0 then return; end if;
  perform set_config('app.current_user', '60606060-6060-4606-8606-060606060606', false);
  begin
    insert into public.conversations (id, post_id, initiator_id, owner_id)
    values ('bbbbbbbb-2402-4000-8000-000000000002', 'aaaaaaaa-2401-4000-8000-000000000001',
            '60606060-6060-4606-8606-060606060606', '61616161-6161-4616-8616-161616161616');
  exception when others then
    insert into public.test_results values ('TZ-04','FAIL','A 段：舊對話為昨日 23:59:59 UTC，新申請竟被拒：'||left(sqlerrm, 100));
    return;
  end;
exception when others then
  insert into public.test_results values ('TZ-04','FAIL','A 段意外錯誤：'||sqlerrm);
end $$;
-- B 段：U60→U62 建對話、關閉、移為今日 00:00:00 UTC，同日新申請應被拒。
\c chasing_sec09 tester
do $$
declare n int; k text;
begin
  select count(*) into n from public.test_results where test_id = 'TZ-04' and status = 'FAIL';
  if n > 0 then return; end if;
  perform set_config('app.current_user', '60606060-6060-4606-8606-060606060606', false);
  insert into public.conversations (id, post_id, initiator_id, owner_id)
  values ('bbbbbbbb-2403-4000-8000-000000000003', 'aaaaaaaa-2402-4000-8000-000000000002',
          '60606060-6060-4606-8606-060606060606', '62626262-6262-4626-8626-262626262626');
  select context_key into k from public.conversations where id = 'bbbbbbbb-2403-4000-8000-000000000003';
  if k <> 'evt:test-ctx-tz04b' then
    insert into public.test_results values ('TZ-04','FAIL','B 段：情境鍵為 '||coalesce(k, 'NULL')||'，預期 evt:test-ctx-tz04b');
    return;
  end if;
  update public.conversations set status = 'closed' where id = 'bbbbbbbb-2403-4000-8000-000000000003';
exception when others then
  insert into public.test_results values ('TZ-04','FAIL','B 段建立／關閉對話失敗：'||sqlerrm);
end $$;
\c chasing_sec09 service_role
do $$
declare n int; v_today_000000 timestamptz;
begin
  select count(*) into n from public.test_results where test_id = 'TZ-04' and status = 'FAIL';
  if n > 0 then return; end if;
  v_today_000000 := date_trunc('day', now() AT TIME ZONE 'UTC') AT TIME ZONE 'UTC';
  update public.conversations set created_at = v_today_000000 where id = 'bbbbbbbb-2403-4000-8000-000000000003';
exception when others then
  insert into public.test_results values ('TZ-04','FAIL','B 段前置：移動對話失敗：'||sqlerrm);
end $$;
\c chasing_sec09 tester
do $$
declare n int;
begin
  select count(*) into n from public.test_results where test_id = 'TZ-04' and status = 'FAIL';
  if n > 0 then return; end if;
  perform set_config('app.current_user', '60606060-6060-4606-8606-060606060606', false);
  begin
    insert into public.conversations (id, post_id, initiator_id, owner_id)
    values ('bbbbbbbb-2404-4000-8000-000000000004', 'aaaaaaaa-2402-4000-8000-000000000002',
            '60606060-6060-4606-8606-060606060606', '62626262-6262-4626-8626-262626262626');
    insert into public.test_results values ('TZ-04','FAIL','B 段：舊對話為今日 00:00:00 UTC，新申請竟放行（應被 [F14_CTX_DAILY] 拒絕）');
    return;
  exception when others then
    if sqlerrm !~ '\[F14_CTX_DAILY\]' then
      insert into public.test_results values ('TZ-04','FAIL','B 段：新申請被拒但不是情境日限額：'||left(sqlerrm, 100));
      return;
    end if;
  end;
  insert into public.test_results values ('TZ-04','PASS','PAIR 情境日邊界正確：舊對話昨日 23:59:59 UTC 時新申請放行；舊對話今日 00:00:00 UTC 時新申請被 [F14_CTX_DAILY] 拒絕');
exception when others then
  insert into public.test_results values ('TZ-04','FAIL','B 段意外錯誤：'||sqlerrm);
end $$;

-- ============================================================
-- TZ-06：舉報／對話邊界抽查（10／日、15／日）
-- 舉報半：10 則種子昨日 23:59:59 UTC → 新舉報放行；移為今日 00:00:00 UTC → 被拒。
-- 對話半：15 則種子（15 個不同事件，隔離情境日限額）昨日 23:59:59 UTC →
--   新對話放行；移為今日 00:00:00 UTC → 被「每人每日最多建立 15 條對話」拒絕。
-- ============================================================
\c chasing_sec09 service_role
do $$
declare v_yday_235959 timestamptz;
begin
  v_yday_235959 := (date_trunc('day', now() AT TIME ZONE 'UTC') AT TIME ZONE 'UTC') - interval '1 second';
  insert into public.reports (reporter_id, target_user_id, type, detail, created_at)
  select '70707070-7070-4707-8707-070707070707', '71717171-7171-4717-8717-171717171717', 'test', 'TZ-06 舉報 ' || i, v_yday_235959
  from generate_series(1, 10) i;
  insert into public.posts (id, author_id, kind, title, body, status, created_at, event_id)
  select ('aaaaaaaa-23' || lpad(i::text, 2, '0') || '-4000-8000-0000000000' || lpad(i::text, 2, '0'))::uuid,
         '71717171-7171-4717-8717-171717171717', 'free', 'TZ-06 帖 ' || i, '內文', 'published', now() - interval '1 day', 'test-ctx-tz06-' || lpad(i::text, 2, '0')
  from generate_series(1, 17) i;
exception when others then
  insert into public.test_results values ('TZ-06','FAIL','建立種子失敗：'||sqlerrm);
end $$;
-- 舉報半 A：種子皆為昨日，新舉報放行。
\c chasing_sec09 tester
do $$
declare n int;
begin
  select count(*) into n from public.test_results where test_id = 'TZ-06' and status = 'FAIL';
  if n > 0 then return; end if;
  perform set_config('app.current_user', '70707070-7070-4707-8707-070707070707', false);
  begin
    insert into public.reports (reporter_id, target_user_id, type, detail)
    values ('70707070-7070-4707-8707-070707070707', '71717171-7171-4717-8717-171717171717', 'test', 'TZ-06 測試舉報 A');
  exception when others then
    insert into public.test_results values ('TZ-06','FAIL','舉報半 A：種子皆為昨日 23:59:59 UTC，新舉報竟被拒：'||left(sqlerrm, 100));
    return;
  end;
exception when others then
  insert into public.test_results values ('TZ-06','FAIL','舉報半 A 意外錯誤：'||sqlerrm);
end $$;
\c chasing_sec09 service_role
do $$
declare n int; v_today_000000 timestamptz;
begin
  select count(*) into n from public.test_results where test_id = 'TZ-06' and status = 'FAIL';
  if n > 0 then return; end if;
  v_today_000000 := date_trunc('day', now() AT TIME ZONE 'UTC') AT TIME ZONE 'UTC';
  delete from public.reports
  where reporter_id = '70707070-7070-4707-8707-070707070707' and detail = 'TZ-06 測試舉報 A';
  update public.reports set created_at = v_today_000000
  where reporter_id = '70707070-7070-4707-8707-070707070707' and detail like 'TZ-06 舉報 %';
exception when others then
  insert into public.test_results values ('TZ-06','FAIL','舉報半 B 前置失敗：'||sqlerrm);
end $$;
-- 舉報半 B：種子皆為今日 00:00:00 UTC，新舉報被拒。
\c chasing_sec09 tester
do $$
declare n int;
begin
  select count(*) into n from public.test_results where test_id = 'TZ-06' and status = 'FAIL';
  if n > 0 then return; end if;
  perform set_config('app.current_user', '70707070-7070-4707-8707-070707070707', false);
  begin
    insert into public.reports (reporter_id, target_user_id, type, detail)
    values ('70707070-7070-4707-8707-070707070707', '71717171-7171-4717-8717-171717171717', 'test', 'TZ-06 測試舉報 B');
    insert into public.test_results values ('TZ-06','FAIL','舉報半 B：第 11 則舉報竟寫入成功（10 則種子為今日 00:00:00 UTC）');
    return;
  exception when others then
    if sqlerrm !~ '每人每日最多建立 10 則舉報' then
      insert into public.test_results values ('TZ-06','FAIL','舉報半 B：新舉報被拒但訊息不符：'||left(sqlerrm, 100));
      return;
    end if;
  end;
exception when others then
  insert into public.test_results values ('TZ-06','FAIL','舉報半 B 意外錯誤：'||sqlerrm);
end $$;
-- 對話半：15 則種子對話（15 個不同事件）昨日 23:59:59 UTC。
\c chasing_sec09 service_role
do $$
declare n int; v_yday_235959 timestamptz;
begin
  select count(*) into n from public.test_results where test_id = 'TZ-06' and status = 'FAIL';
  if n > 0 then return; end if;
  perform set_config('app.role', 'service_role', false);
  v_yday_235959 := (date_trunc('day', now() AT TIME ZONE 'UTC') AT TIME ZONE 'UTC') - interval '1 second';
  insert into public.conversations (id, post_id, initiator_id, owner_id, created_at)
  select ('bbbbbbbb-23' || lpad(i::text, 2, '0') || '-4000-8000-0000000000' || lpad(i::text, 2, '0'))::uuid,
         ('aaaaaaaa-23' || lpad(i::text, 2, '0') || '-4000-8000-0000000000' || lpad(i::text, 2, '0'))::uuid,
         '70707070-7070-4707-8707-070707070707', '71717171-7171-4717-8717-171717171717', v_yday_235959
  from generate_series(1, 15) i;
exception when others then
  insert into public.test_results values ('TZ-06','FAIL','對話半前置：建立種子對話失敗：'||sqlerrm);
end $$;
-- 對話半 A：種子皆為昨日，新對話放行。
\c chasing_sec09 tester
do $$
declare n int;
begin
  select count(*) into n from public.test_results where test_id = 'TZ-06' and status = 'FAIL';
  if n > 0 then return; end if;
  perform set_config('app.current_user', '70707070-7070-4707-8707-070707070707', false);
  begin
    insert into public.conversations (post_id, initiator_id, owner_id)
    values ('aaaaaaaa-2316-4000-8000-000000000016',
            '70707070-7070-4707-8707-070707070707', '71717171-7171-4717-8717-171717171717');
  exception when others then
    insert into public.test_results values ('TZ-06','FAIL','對話半 A：種子皆為昨日 23:59:59 UTC，新對話竟被拒：'||left(sqlerrm, 100));
    return;
  end;
exception when others then
  insert into public.test_results values ('TZ-06','FAIL','對話半 A 意外錯誤：'||sqlerrm);
end $$;
\c chasing_sec09 service_role
do $$
declare n int; v_today_000000 timestamptz;
begin
  select count(*) into n from public.test_results where test_id = 'TZ-06' and status = 'FAIL';
  if n > 0 then return; end if;
  v_today_000000 := date_trunc('day', now() AT TIME ZONE 'UTC') AT TIME ZONE 'UTC';
  delete from public.conversations
  where initiator_id = '70707070-7070-4707-8707-070707070707'
    and post_id = 'aaaaaaaa-2316-4000-8000-000000000016';
  update public.conversations set created_at = v_today_000000
  where initiator_id = '70707070-7070-4707-8707-070707070707' and id::text like 'bbbbbbbb-23%';
exception when others then
  insert into public.test_results values ('TZ-06','FAIL','對話半 B 前置失敗：'||sqlerrm);
end $$;
-- 對話半 B：種子皆為今日 00:00:00 UTC，新對話被 15／日拒絕。
\c chasing_sec09 tester
do $$
declare n int;
begin
  select count(*) into n from public.test_results where test_id = 'TZ-06' and status = 'FAIL';
  if n > 0 then return; end if;
  perform set_config('app.current_user', '70707070-7070-4707-8707-070707070707', false);
  begin
    insert into public.conversations (post_id, initiator_id, owner_id)
    values ('aaaaaaaa-2317-4000-8000-000000000017',
            '70707070-7070-4707-8707-070707070707', '71717171-7171-4717-8717-171717171717');
    insert into public.test_results values ('TZ-06','FAIL','對話半 B：第 16 條對話竟寫入成功（15 則種子為今日 00:00:00 UTC）');
    return;
  exception when others then
    if sqlerrm !~ '每人每日最多建立 15 條對話' then
      insert into public.test_results values ('TZ-06','FAIL','對話半 B：新對話被拒但訊息不符：'||left(sqlerrm, 100));
      return;
    end if;
  end;
  insert into public.test_results values ('TZ-06','PASS','舉報／對話邊界抽查正確：10 則舉報與 15 條對話皆為昨日 23:59:59 UTC 時新建放行；移為今日 00:00:00 UTC 後新建分別被 10／日與 15／日拒絕');
exception when others then
  insert into public.test_results values ('TZ-06','FAIL','對話半 B 意外錯誤：'||sqlerrm);
end $$;

-- ---------- TZ-07：回歸不變——B07-14a～14e、14f～14t、PAR-01～05 全數重跑且無新 FAIL ----------
-- 若基線尚未執行（baseline-last 順序：20 號檔先於 16 號檔與並行腳本執行），記 SKIP。
\c chasing_sec09 service_role
do $$
declare v_total int; v_fail int; v_unexpected text;
begin
  select count(*) into v_total from public.test_results
  where test_id ~ '^B07-14[a-t]$' or test_id ~ '^PAR-0[1-5]$';
  if v_total = 0 then
    insert into public.test_results values ('TZ-07','SKIP','基線尚未執行（baseline-last 順序），B07-14a～14t／PAR-01～05 留待重建腳本總結');
    return;
  end if;
  select count(*), coalesce(string_agg(test_id, ',' order by test_id), '') into v_fail, v_unexpected
  from public.test_results
  where (test_id ~ '^B07-14[a-t]$' or test_id ~ '^PAR-0[1-5]$') and status = 'FAIL';
  if v_fail = 0 then
    insert into public.test_results values ('TZ-07','PASS','回歸不變：B07-14a～14t 與 PAR-01～05 共 '||v_total||' 項全數 PASS（時區修復未破壞既有情境／並行行為）');
  else
    insert into public.test_results values ('TZ-07','FAIL','B07-14a～14t／PAR-01～05 有 '||v_fail||' 項 FAIL：'||left(v_unexpected, 300));
  end if;
exception when others then
  insert into public.test_results values ('TZ-07','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- 統計（TZ-05 由並行腳本 PAR-10 記錄，不在本檔） ----------
select 'TZ-01~07 統計（不含 TZ-05）' as suite,
  count(*) filter (where status = 'PASS') as pass,
  count(*) filter (where status = 'FAIL') as fail,
  count(*) filter (where status = 'SKIP') as skip,
  count(*) as total
from public.test_results where test_id like 'TZ-0%';

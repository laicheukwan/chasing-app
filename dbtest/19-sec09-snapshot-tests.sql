-- CHASING V0.2 階段 B — SEC-09 快照時間測試：19-sec09-snapshot-tests.sql
-- 對應設計 sec09/03（任務 3：場館時區表、解析器 parse_snapshot_time、
-- 回填 v2、守衛覆蓋新欄、CHECK 約束）。
-- 執行方式：先以 rebuild-sec09.sh 建 chasing_sec09（0001–0014＋夾具＋基線＋16＋17），
-- 再以 service_role 跑本檔：
--   PGHOST=/tmp PGPORT=5433 psql -d chasing_sec09 -U service_role -f 19-sec09-snapshot-tests.sql
-- 測試帳號：U40=40404040-4040-4404-8404-040404040404／
-- U41=41414141-4141-4414-8414-141414141414。
-- 每項測試一個 DO 區塊，結果寫入 public.test_results（PASS／FAIL／NOT RUN＋說明）。
-- S09SNAP-18（修正機制）與 S09SNAP-20（兩路徑一致）記 NOT RUN：
-- 18 須協調員批准 §7.3 修正機制（未批准）；20 待 A03 Edge Function。
-- 注意：本檔以 \c 切換 tester／service_role；資料庫名寫死 chasing_sec09
--（本任務的隔離庫）。

\c chasing_sec09 service_role

-- ---------- 測試帳號 U40／U41 ----------
insert into auth.users (id, email) values
  ('40404040-4040-4404-8404-040404040404', 'u40@test.local'),
  ('41414141-4141-4414-8414-141414141414', 'u41@test.local')
on conflict (id) do nothing;

-- ---------- S09SNAP-01：首爾純 HH:MM → exact（09:30→UTC 00:30） ----------
do $$
declare r record;
begin
  select * into r from public.parse_snapshot_time('2026-12-20', '09:30', '首爾', null, false);
  if r.starts_at = '2026-12-20 00:30:00+00'::timestamptz and r.timezone = 'Asia/Seoul' and r.time_precision = 'exact' then
    insert into public.test_results values ('S09SNAP-01','PASS','首爾純 HH:MM 解析正確：09:30 KST＝UTC 00:30，exact／Asia/Seoul');
  else
    insert into public.test_results values ('S09SNAP-01','FAIL','解析結果為 '||coalesce(r.starts_at::text,'NULL')||'／'||coalesce(r.timezone,'NULL')||'／'||coalesce(r.time_precision,'NULL'));
  end if;
exception when others then
  insert into public.test_results values ('S09SNAP-01','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- S09SNAP-02：台北 19:00 → UTC 11:00 exact（K2 修正證據） ----------
do $$
declare r record;
begin
  select * into r from public.parse_snapshot_time('2026-12-20', '19:00', '台北', null, false);
  if r.starts_at = '2026-12-20 11:00:00+00'::timestamptz and r.timezone = 'Asia/Taipei' and r.time_precision = 'exact' then
    insert into public.test_results values ('S09SNAP-02','PASS','台北純 HH:MM 解析正確：19:00 CST＝UTC 11:00，exact／Asia/Taipei（K2 修正：舊 Asia/Seoul 預設會誤算為 UTC 10:00）');
  else
    insert into public.test_results values ('S09SNAP-02','FAIL','解析結果為 '||coalesce(r.starts_at::text,'NULL')||'／'||coalesce(r.timezone,'NULL')||'／'||coalesce(r.time_precision,'NULL'));
  end if;
exception when others then
  insert into public.test_results values ('S09SNAP-02','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- S09SNAP-03：未知城市 → tz_unknown（不預設 Asia/Seoul） ----------
do $$
declare r record;
begin
  select * into r from public.parse_snapshot_time('2026-12-20', '10:00', '不存在的城市', null, false);
  if r.starts_at is null and r.timezone is null and r.time_precision = 'tz_unknown' then
    insert into public.test_results values ('S09SNAP-03','PASS','未知城市查無時區 → tz_unknown（starts_at／timezone 皆 NULL，不預設 Asia/Seoul）');
  else
    insert into public.test_results values ('S09SNAP-03','FAIL','解析結果為 '||coalesce(r.starts_at::text,'NULL')||'／'||coalesce(r.timezone,'NULL')||'／'||coalesce(r.time_precision,'NULL'));
  end if;
exception when others then
  insert into public.test_results values ('S09SNAP-03','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- S09SNAP-04：'15:10 KST' → exact ----------
do $$
declare r record;
begin
  select * into r from public.parse_snapshot_time('2026-12-20', '15:10 KST', '首爾', null, false);
  if r.starts_at = '2026-12-20 06:10:00+00'::timestamptz and r.timezone = 'Asia/Seoul' and r.time_precision = 'exact' then
    insert into public.test_results values ('S09SNAP-04','PASS','HH:MM KST 後綴解析正確：15:10 KST＝UTC 06:10，exact／Asia/Seoul');
  else
    insert into public.test_results values ('S09SNAP-04','FAIL','解析結果為 '||coalesce(r.starts_at::text,'NULL')||'／'||coalesce(r.timezone,'NULL')||'／'||coalesce(r.time_precision,'NULL'));
  end if;
exception when others then
  insert into public.test_results values ('S09SNAP-04','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- S09SNAP-05：全形括號 KST／JST／HKT 單一時刻 → 對應時區 exact ----------
do $$
declare r1 record; r2 record; r3 record;
begin
  select * into r1 from public.parse_snapshot_time('2026-12-20', '15:10（KST）', '首爾', null, false);
  select * into r2 from public.parse_snapshot_time('2026-12-20', '15:10（JST）', '東京', null, false);
  select * into r3 from public.parse_snapshot_time('2026-12-20', '15:10（HKT）', '香港', null, false);
  if r1.starts_at = '2026-12-20 06:10:00+00'::timestamptz and r1.timezone = 'Asia/Seoul' and r1.time_precision = 'exact'
    and r2.starts_at = '2026-12-20 06:10:00+00'::timestamptz and r2.timezone = 'Asia/Tokyo' and r2.time_precision = 'exact'
    and r3.starts_at = '2026-12-20 07:10:00+00'::timestamptz and r3.timezone = 'Asia/Hong_Kong' and r3.time_precision = 'exact' then
    insert into public.test_results values ('S09SNAP-05','PASS','全形括號時區解析正確：KST／JST→UTC 06:10、HKT→UTC 07:10，皆 exact');
  else
    insert into public.test_results values ('S09SNAP-05','FAIL','解析結果 KST／JST／HKT 為 '||coalesce(r1.starts_at::text,'NULL')||'／'||coalesce(r2.starts_at::text,'NULL')||'／'||coalesce(r3.starts_at::text,'NULL'));
  end if;
exception when others then
  insert into public.test_results values ('S09SNAP-05','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- S09SNAP-06：含（CST）→ unparseable（多義，不消歧） ----------
do $$
declare r record;
begin
  select * into r from public.parse_snapshot_time('2026-12-20', '15:10（CST）', '上海', null, false);
  if r.starts_at is null and r.timezone is null and r.time_precision = 'unparseable' then
    insert into public.test_results values ('S09SNAP-06','PASS','含（CST）→ unparseable（CST 多義：中國／中美／古巴皆同縮寫，不消歧）');
  else
    insert into public.test_results values ('S09SNAP-06','FAIL','解析結果為 '||coalesce(r.starts_at::text,'NULL')||'／'||coalesce(r.timezone,'NULL')||'／'||coalesce(r.time_precision,'NULL'));
  end if;
exception when others then
  insert into public.test_results values ('S09SNAP-06','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- S09SNAP-07：多時刻 → unparseable ----------
do $$
declare r record;
begin
  select * into r from public.parse_snapshot_time('2026-12-06', '红毯 15:00 · 颁奖礼 17:00（当地时间）', '高雄', null, false);
  if r.starts_at is null and r.timezone is null and r.time_precision = 'unparseable' then
    insert into public.test_results values ('S09SNAP-07','PASS','多時刻自由文字 → unparseable（不猜測取哪一個時刻）');
  else
    insert into public.test_results values ('S09SNAP-07','FAIL','解析結果為 '||coalesce(r.starts_at::text,'NULL')||'／'||coalesce(r.timezone,'NULL')||'／'||coalesce(r.time_precision,'NULL'));
  end if;
exception when others then
  insert into public.test_results values ('S09SNAP-07','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- S09SNAP-08：區間 → unparseable ----------
do $$
declare r record;
begin
  select * into r from public.parse_snapshot_time('2026-12-20', '18:30-20:00', '首爾', null, false);
  if r.starts_at is null and r.timezone is null and r.time_precision = 'unparseable' then
    insert into public.test_results values ('S09SNAP-08','PASS','區間時間 → unparseable（不存起點，待 PM 決策 D-PEND-07）');
  else
    insert into public.test_results values ('S09SNAP-08','FAIL','解析結果為 '||coalesce(r.starts_at::text,'NULL')||'／'||coalesce(r.timezone,'NULL')||'／'||coalesce(r.time_precision,'NULL'));
  end if;
exception when others then
  insert into public.test_results values ('S09SNAP-08','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- S09SNAP-09：全日程 → date_only（starts_at 為 NULL） ----------
do $$
declare r record;
begin
  select * into r from public.parse_snapshot_time('2026-12-20', null, '首爾', null, true);
  if r.starts_at is null and r.timezone is null and r.time_precision = 'date_only' then
    insert into public.test_results values ('S09SNAP-09','PASS','全日程 → date_only（starts_at 為 NULL，不以午夜錨點冒充時刻；日期保留在 date_text）');
  else
    insert into public.test_results values ('S09SNAP-09','FAIL','解析結果為 '||coalesce(r.starts_at::text,'NULL')||'／'||coalesce(r.timezone,'NULL')||'／'||coalesce(r.time_precision,'NULL'));
  end if;
exception when others then
  insert into public.test_results values ('S09SNAP-09','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- S09SNAP-10：未公布 → time_unknown ----------
do $$
declare r record;
begin
  select * into r from public.parse_snapshot_time('2026-12-20', '未公布', '首爾', null, false);
  if r.starts_at is null and r.timezone is null and r.time_precision = 'time_unknown' then
    insert into public.test_results values ('S09SNAP-10','PASS','時間未公布 → time_unknown（不猜測）');
  else
    insert into public.test_results values ('S09SNAP-10','FAIL','解析結果為 '||coalesce(r.starts_at::text,'NULL')||'／'||coalesce(r.timezone,'NULL')||'／'||coalesce(r.time_precision,'NULL'));
  end if;
exception when others then
  insert into public.test_results values ('S09SNAP-10','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- S09SNAP-11：KST 凌晨 00:30 → UTC 前一日 15:30 ----------
do $$
declare r record;
begin
  select * into r from public.parse_snapshot_time('2026-12-20', '00:30', '首爾', null, false);
  if r.starts_at = '2026-12-19 15:30:00+00'::timestamptz and r.timezone = 'Asia/Seoul' and r.time_precision = 'exact' then
    insert into public.test_results values ('S09SNAP-11','PASS','KST 凌晨換算正確：12-20 00:30 KST＝UTC 12-19 15:30（跨日）');
  else
    insert into public.test_results values ('S09SNAP-11','FAIL','解析結果為 '||coalesce(r.starts_at::text,'NULL')||'／'||coalesce(r.timezone,'NULL')||'／'||coalesce(r.time_precision,'NULL'));
  end if;
exception when others then
  insert into public.test_results values ('S09SNAP-11','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- S09SNAP-12：24:00 → 次日 00:00 exact（UTC 15:00） ----------
do $$
declare r record;
begin
  select * into r from public.parse_snapshot_time('2026-12-20', '24:00', '首爾', null, false);
  if r.starts_at = '2026-12-20 15:00:00+00'::timestamptz and r.timezone = 'Asia/Seoul' and r.time_precision = 'exact' then
    insert into public.test_results values ('S09SNAP-12','PASS','24:00 接受為次日 00:00 exact：12-20 24:00 KST＝UTC 12-20 15:00（沿用 B05-18，待 PM 決策 D-PEND-06）');
  else
    insert into public.test_results values ('S09SNAP-12','FAIL','解析結果為 '||coalesce(r.starts_at::text,'NULL')||'／'||coalesce(r.timezone,'NULL')||'／'||coalesce(r.time_precision,'NULL'));
  end if;
exception when others then
  insert into public.test_results values ('S09SNAP-12','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- S09SNAP-13：非法日期 → unparseable，且解析器不拋錯 ----------
do $$
declare r record;
begin
  select * into r from public.parse_snapshot_time('2026-13-45', '10:00', '首爾', null, false);
  if r.starts_at is null and r.timezone is null and r.time_precision = 'unparseable' then
    insert into public.test_results values ('S09SNAP-13','PASS','非法日期 → unparseable，且解析器全程不拋錯（本測試能完成即為證據）');
  else
    insert into public.test_results values ('S09SNAP-13','FAIL','解析結果為 '||coalesce(r.starts_at::text,'NULL')||'／'||coalesce(r.timezone,'NULL')||'／'||coalesce(r.time_precision,'NULL'));
  end if;
exception when others then
  insert into public.test_results values ('S09SNAP-13','FAIL','解析器拋錯（應為全函數）：'||sqlerrm);
end $$;

-- ---------- S09SNAP-14：日期寫在 time 內 → unparseable ----------
do $$
declare r record;
begin
  select * into r from public.parse_snapshot_time('2026-12-20', '2026-12-21 10:00', '首爾', null, false);
  if r.starts_at is null and r.timezone is null and r.time_precision = 'unparseable' then
    insert into public.test_results values ('S09SNAP-14','PASS','日期寫在 time 內 → unparseable');
  else
    insert into public.test_results values ('S09SNAP-14','FAIL','解析結果為 '||coalesce(r.starts_at::text,'NULL')||'／'||coalesce(r.timezone,'NULL')||'／'||coalesce(r.time_precision,'NULL'));
  end if;
exception when others then
  insert into public.test_results values ('S09SNAP-14','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- S09SNAP-15：回填 v2 冪等——重跑 filled=0，removed 列重計 ----------
\c chasing_sec09 tester
do $$
begin
  perform set_config('app.current_user', '40404040-4040-4404-8404-040404040404', false);
  insert into public.user_favorites (user_id, event_id) values
    ('40404040-4040-4404-8404-040404040404', 'snap-15-exact'),
    ('40404040-4040-4404-8404-040404040404', 'snap-15-unknown'),
    ('40404040-4040-4404-8404-040404040404', 'snap-15-gone');
exception when others then
  insert into public.test_results values ('S09SNAP-15','FAIL','建立待回填列失敗：'||sqlerrm);
end $$;
\c chasing_sec09 service_role
do $$
declare v_got jsonb; v_got2 jsonb; v_exp_removed int;
  v_events jsonb := '[{"id":"snap-15-exact","title":"S09 回填 exact","star":"IVE","date":"2026-12-20","time":"09:30","location":"測試場館","city":"首爾","tags":["x"],"ticket_url":null},{"id":"snap-15-unknown","title":"S09 回填 unknown","star":"IVE","date":"2026-12-20","time":"未公布","location":"測試場館","city":"首爾","tags":["x"],"ticket_url":null}]'::jsonb;
begin
  perform set_config('app.role', 'service_role', false);
  -- 動態預期 removed：當下 title 為 NULL 且 event_id 不在本次陣列內的列
  -- （含本檔 snap-15-gone 及先前套件遺留的 removed／errors 列；與 B05-07 相同做法）。
  select count(*) into v_exp_removed from public.user_favorites
  where snapshot_title is null and event_id not in ('snap-15-exact','snap-15-unknown');
  select public.backfill_favorite_snapshots_v2(v_events) into v_got;
  select public.backfill_favorite_snapshots_v2(v_events) into v_got2;
  if (v_got ->> 'filled')::int = 2 and (v_got ->> 'removed')::int = v_exp_removed and (v_got ->> 'errors')::int = 0
    and (v_got2 ->> 'filled')::int = 0 and (v_got2 ->> 'removed')::int = v_exp_removed and (v_got2 ->> 'errors')::int = 0 then
    insert into public.test_results values ('S09SNAP-15','PASS','回填 v2 冪等：首跑 filled=2／removed='||v_exp_removed||'／errors=0；重跑 filled=0（已填列不再處理），removed 列重計 '||v_exp_removed||' 筆（標題仍 NULL，下次可再填）');
  else
    insert into public.test_results values ('S09SNAP-15','FAIL','首跑／重跑回傳 '||v_got::text||'／'||v_got2::text||'（預期 filled 2／0、removed '||v_exp_removed||'、errors 0）');
  end if;
exception when others then
  insert into public.test_results values ('S09SNAP-15','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- S09SNAP-16：混合計數——filled_exact／filled_null_time／removed／errors ----------
\c chasing_sec09 tester
do $$
begin
  perform set_config('app.current_user', '40404040-4040-4404-8404-040404040404', false);
  insert into public.user_favorites (user_id, event_id) values
    ('40404040-4040-4404-8404-040404040404', 'snap-16-exact1'),
    ('40404040-4040-4404-8404-040404040404', 'snap-16-exact2'),
    ('40404040-4040-4404-8404-040404040404', 'snap-16-unknown'),
    ('40404040-4040-4404-8404-040404040404', 'snap-16-unpars'),
    ('40404040-4040-4404-8404-040404040404', 'snap-16-tzunk'),
    ('40404040-4040-4404-8404-040404040404', 'snap-16-gone'),
    ('40404040-4040-4404-8404-040404040404', 'snap-16-notitle');
exception when others then
  insert into public.test_results values ('S09SNAP-16','FAIL','建立待回填列失敗：'||sqlerrm);
end $$;
\c chasing_sec09 service_role
do $$
declare v_got jsonb; v_exp_removed int;
  v_events jsonb := '[{"id":"snap-16-exact1","title":"E1","star":"IVE","date":"2026-12-20","time":"09:30","location":"L","city":"首爾","tags":["x"]},{"id":"snap-16-exact2","title":"E2","star":"IVE","date":"2026-12-20","time":"19:00","location":"L","city":"台北","tags":["x"]},{"id":"snap-16-unknown","title":"U","star":"IVE","date":"2026-12-20","time":"未公布","location":"L","city":"首爾","tags":["x"]},{"id":"snap-16-unpars","title":"P","star":"IVE","date":"2026-12-20","time":"红毯 15:00 · 颁奖礼 17:00","location":"L","city":"首爾","tags":["x"]},{"id":"snap-16-tzunk","title":"Z","star":"IVE","date":"2026-12-20","time":"10:00","location":"L","city":"不存在的城市","tags":["x"]},{"id":"snap-16-notitle","star":"IVE","date":"2026-12-20","time":"10:00","location":"L","city":"首爾","tags":["x"]}]'::jsonb;
  r record; ok boolean := true; why text := '';
begin
  perform set_config('app.role', 'service_role', false);
  -- 動態預期 removed：當下 title 為 NULL 且 event_id 不在本次陣列內的列
  -- （含 S09SNAP-15 的 snap-15-gone 及先前套件遺留列；與 B05-07 相同做法）。
  select count(*) into v_exp_removed from public.user_favorites
  where snapshot_title is null
    and event_id not in ('snap-16-exact1','snap-16-exact2','snap-16-unknown','snap-16-unpars','snap-16-tzunk','snap-16-notitle');
  select public.backfill_favorite_snapshots_v2(v_events) into v_got;
  if (v_got ->> 'filled')::int <> 5 then ok := false; why := why || 'filled='||(v_got ->> 'filled')||' 預期 5；'; end if;
  if (v_got ->> 'filled_exact')::int <> 2 then ok := false; why := why || 'filled_exact='||(v_got ->> 'filled_exact')||' 預期 2；'; end if;
  if (v_got ->> 'filled_null_time')::int <> 3 then ok := false; why := why || 'filled_null_time='||(v_got ->> 'filled_null_time')||' 預期 3；'; end if;
  if (v_got ->> 'removed')::int <> v_exp_removed then ok := false; why := why || 'removed='||(v_got ->> 'removed')||' 預期 '||v_exp_removed||'；'; end if;
  if (v_got ->> 'errors')::int <> 1 then ok := false; why := why || 'errors='||(v_got ->> 'errors')||' 預期 1；'; end if;
  select * into r from public.user_favorites where user_id = '40404040-4040-4404-8404-040404040404' and event_id = 'snap-16-exact2';
  if not (r.snapshot_timezone = 'Asia/Taipei' and r.snapshot_time_precision = 'exact' and r.snapshot_starts_at = '2026-12-20 11:00:00+00'::timestamptz) then
    ok := false; why := why || 'exact2 不符：'||to_jsonb(r)::text||'；';
  end if;
  select * into r from public.user_favorites where user_id = '40404040-4040-4404-8404-040404040404' and event_id = 'snap-16-tzunk';
  if not (r.snapshot_timezone is null and r.snapshot_time_precision = 'tz_unknown' and r.snapshot_starts_at is null) then
    ok := false; why := why || 'tzunk 不符：'||to_jsonb(r)::text||'；';
  end if;
  if ok then
    insert into public.test_results values ('S09SNAP-16','PASS','混合計數正確：filled=5／filled_exact=2／filled_null_time=3／removed='||v_exp_removed||'／errors=1；台北列 exact／Asia/Taipei／UTC 11:00，未知城市列 tz_unknown');
  else
    insert into public.test_results values ('S09SNAP-16','FAIL',left(why, 400));
  end if;
exception when others then
  insert into public.test_results values ('S09SNAP-16','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- S09SNAP-17：守衛覆蓋新欄——使用者改兩欄被拒；service_role 首次填補可、覆寫被拒 ----------
\c chasing_sec09 tester
do $$
declare m text := '';
begin
  perform set_config('app.current_user', '40404040-4040-4404-8404-040404040404', false);
  -- (a) 使用者改 snapshot_timezone → 拒絕。
  begin
    update public.user_favorites set snapshot_timezone = 'Asia/Tokyo'
    where user_id = '40404040-4040-4404-8404-040404040404' and event_id = 'snap-15-exact';
    insert into public.test_results values ('S09SNAP-17','FAIL','使用者改 snapshot_timezone 竟成功');
    return;
  exception when others then
    m := sqlerrm;
    if m ~* 'snapshot|user_favorites|trigger|constraint|relation|column' then
      insert into public.test_results values ('S09SNAP-17','FAIL','錯誤訊息含結構資訊：'||left(m, 80));
      return;
    end if;
  end;
  -- (b) 使用者改 snapshot_time_precision → 拒絕。舊值為 exact（S09SNAP-15
  -- 回填），故覆寫值須用不同值 time_unknown，否則無變化、守衛不觸發。
  begin
    update public.user_favorites set snapshot_time_precision = 'time_unknown'
    where user_id = '40404040-4040-4404-8404-040404040404' and event_id = 'snap-15-exact';
    insert into public.test_results values ('S09SNAP-17','FAIL','使用者改 snapshot_time_precision 竟成功');
    return;
  exception when others then
    m := sqlerrm;
    if m ~* 'snapshot|user_favorites|trigger|constraint|relation|column' then
      insert into public.test_results values ('S09SNAP-17','FAIL','錯誤訊息含結構資訊：'||left(m, 80));
      return;
    end if;
  end;
exception when others then
  insert into public.test_results values ('S09SNAP-17','FAIL','意外錯誤：'||sqlerrm);
end $$;
\c chasing_sec09 service_role
do $$
declare n int; r record;
begin
  select count(*) into n from public.test_results where test_id = 'S09SNAP-17' and status = 'FAIL';
  if n > 0 then return; end if;
  perform set_config('app.role', 'service_role', false);
  -- (c) service_role 在未填列首次填補 timezone／precision／starts_at（須先寫
  -- timezone／precision 再寫 starts_at，否則中間狀態觸發 CHECK 約束）。
  insert into public.user_favorites (user_id, event_id)
  values ('40404040-4040-4404-8404-040404040404', 'snap-17-fill')
  on conflict (user_id, event_id) do nothing;
  update public.user_favorites set snapshot_timezone = 'Asia/Seoul'
  where user_id = '40404040-4040-4404-8404-040404040404' and event_id = 'snap-17-fill';
  update public.user_favorites set snapshot_time_precision = 'exact'
  where user_id = '40404040-4040-4404-8404-040404040404' and event_id = 'snap-17-fill';
  update public.user_favorites set snapshot_starts_at = '2026-12-20 00:30:00+00'::timestamptz
  where user_id = '40404040-4040-4404-8404-040404040404' and event_id = 'snap-17-fill';
  -- (d) service_role 覆寫已有 timezone → 拒絕。
  begin
    update public.user_favorites set snapshot_timezone = 'Asia/Tokyo'
    where user_id = '40404040-4040-4404-8404-040404040404' and event_id = 'snap-17-fill';
    insert into public.test_results values ('S09SNAP-17','FAIL','service_role 覆寫已有 timezone 竟成功');
    return;
  exception when others then
    null;
  end;
  select * into r from public.user_favorites
  where user_id = '40404040-4040-4404-8404-040404040404' and event_id = 'snap-17-fill';
  if r.snapshot_timezone = 'Asia/Seoul' and r.snapshot_time_precision = 'exact'
    and r.snapshot_starts_at = '2026-12-20 00:30:00+00'::timestamptz then
    insert into public.test_results values ('S09SNAP-17','PASS','守衛覆蓋新欄：使用者改 timezone／precision 皆被拒（錯誤訊息無結構資訊）；service_role 首次填補三欄成功（timezone／precision 先於 starts_at），覆寫已有 timezone 被拒');
  else
    insert into public.test_results values ('S09SNAP-17','FAIL','填補後欄位不符：'||to_jsonb(r)::text);
  end if;
exception when others then
  insert into public.test_results values ('S09SNAP-17','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- S09SNAP-18：修正機制（correct_legacy_snapshot_times）——NOT RUN ----------
-- 原因：窄幅修正機制須協調員批准（D-PEND-13），本輪未獲批准、0014 未建此函數。
-- 僅記錄 NOT RUN，不執行、不自行定案。
do $$
begin
  insert into public.test_results values ('S09SNAP-18','NOT RUN','修正機制未執行：correct_legacy_snapshot_times 須協調員批准（D-PEND-13），本輪未獲批准、0014 未建此函數');
end $$;

-- ---------- S09SNAP-19：CHECK 約束——非法 precision／無時區換算被拒；client_supplied 例外放行 ----------
\c chasing_sec09 service_role
do $$
declare m text := '';
begin
  perform set_config('app.role', 'service_role', false);
  -- (a) 非法 precision → CHECK 拒絕。
  begin
    insert into public.user_favorites (user_id, event_id, snapshot_time_precision)
    values ('40404040-4040-4404-8404-040404040404', 'snap-19a', 'bogus');
    insert into public.test_results values ('S09SNAP-19','FAIL','非法 precision 竟寫入成功');
    return;
  exception when check_violation then
    null;
  end;
  -- (b) starts_at 非 NULL、timezone NULL、precision NULL → CHECK 拒絕（無時區不換算）。
  begin
    insert into public.user_favorites (user_id, event_id, snapshot_starts_at)
    values ('40404040-4040-4404-8404-040404040404', 'snap-19b', '2026-12-20 00:30:00+00'::timestamptz);
    insert into public.test_results values ('S09SNAP-19','FAIL','無時區 starts_at 竟寫入成功');
    return;
  exception when check_violation then
    null;
  end;
  -- (c) client_supplied 允許 timezone NULL → 放行；隨後清理測試列。
  insert into public.user_favorites (user_id, event_id, snapshot_starts_at, snapshot_time_precision)
  values ('40404040-4040-4404-8404-040404040404', 'snap-19c', '2026-12-20 00:30:00+00'::timestamptz, 'client_supplied');
  delete from public.user_favorites
  where user_id = '40404040-4040-4404-8404-040404040404' and event_id = 'snap-19c';
  insert into public.test_results values ('S09SNAP-19','PASS','CHECK 約束：非法 precision 與無時區 starts_at 皆被拒；client_supplied 允許 timezone NULL（D-PEND-10）');
exception when others then
  insert into public.test_results values ('S09SNAP-19','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- S09SNAP-20：兩路徑一致（客戶端 INSERT 與回填 v2 一致）——NOT RUN ----------
-- 原因：伺服器推導屬 A03 Edge Function（sync-favorite-snapshots），本輪不建；
-- 客戶端 INSERT 路徑目前不解析時間（D-CORR-04），兩路徑一致性待 A03 完成後再驗。
do $$
begin
  insert into public.test_results values ('S09SNAP-20','NOT RUN','兩路徑一致未執行：待 A03 Edge Function sync-favorite-snapshots 完成後再驗（本輪不建 A03）');
end $$;

-- ---------- 統計 ----------
select 'S09SNAP-01~20 統計' as suite,
  count(*) filter (where status = 'PASS') as pass,
  count(*) filter (where status = 'FAIL') as fail,
  count(*) filter (where status = 'NOT RUN') as not_run,
  count(*) as total
from public.test_results where test_id like 'S09SNAP-%';

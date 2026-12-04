-- CHASING V0.2 階段 B — B05 收藏快照測試：15-b05-tests.sql
-- 對應決策 F-17（DECISIONS.md）、設計 STAGE-B-PREP.md §2、migration 0012。
-- 身份：A=11111111… B=22222222…（與 02a／02b／03 相同）。
-- 每項測試一個 DO 區塊，結果寫入 public.test_results（PASS／FAIL＋說明）。
-- 執行方式：0012 已套用、02b 夾具已建立後，以 tester 執行本檔一次；
-- 本檔以 \c - <角色> 切換 tester／service_role／anon（不寫死資料庫名，
-- 隔離庫與標準 chasing_test 皆可跑）；未重建就重跑會因固定 event_id
-- 重複而失敗（與 03／07 相同）。
-- 夾具活動 JSON（見 B05-07）：以 events.json 實際結構為準，含 desc／
-- guide／route／vote_url 等「不應存入快照」的欄位，專供 B05-09 隔離檢查。
-- 測試編號 B05-01～B05-19＋B05-12-v2。B05-15～B05-19 為第三波修復新增
-- （F-RV-01／F-RV-02，見 dbtest/stage-b/fix-b05-results.md）：
-- B05-15＝RV-03 重現、 B05-16＝RV-02 重現、 B05-17＝RV-03-wedge 重現＋
-- 部分快照補完、 B05-18＝RV-07b 重現、 B05-19＝RV-01 重現。

-- ---------- B05-01：收藏寫入快照欄位正確（有明確時間的活動） ----------
do $$
declare r record; v_has_prec boolean; v_prec text;
begin
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  perform set_config('app.is_admin', 'false', false);
  -- 0014 欄位 snapshot_time_precision 是否存在（對照庫 0013 無此欄）。
  select exists (select 1 from information_schema.columns
                 where table_schema = 'public' and table_name = 'user_favorites'
                 and column_name = 'snapshot_time_precision') into v_has_prec;
  -- A 收藏 AAA 2026（A03 客戶端於收藏時寫入快照，時間由 date＋time 換算，
  -- Asia/Seoul 當地 2026-12-05 17:00，存入 timestamptz）。
  insert into public.user_favorites
    (user_id, event_id, snapshot_title, snapshot_star, snapshot_starts_at,
     snapshot_date_text, snapshot_location, snapshot_city, snapshot_address,
     snapshot_source_url, snapshot_tags)
  values ('11111111-1111-1111-1111-111111111111', 'ive-aaa-1205',
    'AAA 2026 高雄', 'IVE', '2026-12-05 17:00:00+09:00',
    '2026-12-05 17:00', '高雄国家体育场', '高雄', '高雄市左營區世運大道',
    'https://example.invalid/aaa', array['颁奖礼','主持']);
  select * into r from public.user_favorites
  where user_id = '11111111-1111-1111-1111-111111111111' and event_id = 'ive-aaa-1205';
  -- precision 斷言僅在欄位存在時驗證；對照庫無此欄，視為不適用（不斷言），
  -- 避免 r.snapshot_time_precision 取不到欄位致整塊回滾、列不存在，連鎖拖垮 B05-03 等。
  if v_has_prec then
    select snapshot_time_precision into v_prec from public.user_favorites
    where user_id = '11111111-1111-1111-1111-111111111111' and event_id = 'ive-aaa-1205';
  else
    v_prec := 'client_supplied';
  end if;
  if r.snapshot_title = 'AAA 2026 高雄' and r.snapshot_star = 'IVE'
    and r.snapshot_starts_at = '2026-12-05 08:00:00+00'::timestamptz
    and r.snapshot_date_text = '2026-12-05 17:00'
    and r.snapshot_location = '高雄国家体育场' and r.snapshot_city = '高雄'
    and r.snapshot_address = '高雄市左營區世運大道'
    and r.snapshot_source_url = 'https://example.invalid/aaa'
    and r.snapshot_tags = array['颁奖礼','主持']
    and r.snapshot_status = 'active' and r.snapshot_taken_at is not null
    and v_prec = 'client_supplied' then
    insert into public.test_results values ('B05-01','PASS','收藏快照欄位正確寫入：標題／藝人／時間（KST 17:00＝UTC 08:00）／場館／城市／地址／來源／標籤／狀態 active／快照時間非空／precision=client_supplied（客戶端自帶時間，伺服器不解析、僅標記來源）');
  else
    insert into public.test_results values ('B05-01','FAIL','快照欄位不符預期：'||to_jsonb(r)::text);
  end if;
exception when others then
  insert into public.test_results values ('B05-01','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B05-02：time「未公布」時 snapshot_starts_at 為 NULL，原文保留 ----------
do $$
declare v_st timestamptz; v_txt text; v_prec text; v_has_prec boolean;
begin
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  -- 0014 欄位是否存在（對照庫 0013 無此欄，INSERT 須省略該欄）。
  select exists (select 1 from information_schema.columns
                 where table_schema = 'public' and table_name = 'user_favorites'
                 and column_name = 'snapshot_time_precision') into v_has_prec;
  -- 客戶端自帶 precision='time_unknown'（INSERT 路徑不解析時間，伺服器
  -- 不推導；starts_at 為 NULL 故 force 不強制為 client_supplied，原值寫入）。
  if v_has_prec then
    insert into public.user_favorites
      (user_id, event_id, snapshot_title, snapshot_star, snapshot_starts_at,
       snapshot_date_text, snapshot_location, snapshot_city, snapshot_time_precision)
    values ('11111111-1111-1111-1111-111111111111', 'b05-unannounced',
      'B05 未公布時間活動', 'IVE', null,
      '2026-12-23 未公布', '測試場館', '首爾', 'time_unknown');
    select snapshot_starts_at, snapshot_date_text, snapshot_time_precision into v_st, v_txt, v_prec
    from public.user_favorites
    where user_id = '11111111-1111-1111-1111-111111111111' and event_id = 'b05-unannounced';
  else
    insert into public.user_favorites
      (user_id, event_id, snapshot_title, snapshot_star, snapshot_starts_at,
       snapshot_date_text, snapshot_location, snapshot_city)
    values ('11111111-1111-1111-1111-111111111111', 'b05-unannounced',
      'B05 未公布時間活動', 'IVE', null,
      '2026-12-23 未公布', '測試場館', '首爾');
    select snapshot_starts_at, snapshot_date_text into v_st, v_txt
    from public.user_favorites
    where user_id = '11111111-1111-1111-1111-111111111111' and event_id = 'b05-unannounced';
    v_prec := 'time_unknown';
  end if;
  if v_st is null and v_txt = '2026-12-23 未公布' and v_prec = 'time_unknown' then
    insert into public.test_results values ('B05-02','PASS','time「未公布」時 snapshot_starts_at 為 NULL（未編造時間），snapshot_date_text 保留原文「2026-12-23 未公布」，客戶端自帶 precision=time_unknown 原值寫入');
  else
    insert into public.test_results values ('B05-02','FAIL','starts_at='||coalesce(v_st::text,'NULL')||'／date_text='||coalesce(v_txt,'NULL'));
  end if;
exception when others then
  insert into public.test_results values ('B05-02','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B05-03：使用者 UPDATE 快照內容欄位被明確拒絕 ----------
do $$
declare v text; m text := ''; bad boolean := false;
begin
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  begin
    update public.user_favorites set snapshot_title = '偽造的標題'
    where user_id = '11111111-1111-1111-1111-111111111111' and event_id = 'ive-aaa-1205';
    insert into public.test_results values ('B05-03','FAIL','改 snapshot_title 竟成功（未被拒絕）');
    return;
  exception when others then
    m := sqlerrm;
    if sqlerrm ~* 'snapshot|user_favorites|trigger|constraint|relation|column|SQL' then bad := true; end if;
  end;
  select snapshot_title into v from public.user_favorites
  where user_id = '11111111-1111-1111-1111-111111111111' and event_id = 'ive-aaa-1205';
  if v = 'AAA 2026 高雄' and not bad then
    insert into public.test_results values ('B05-03','PASS','使用者改快照標題被明確拒絕，值維持原值，錯誤訊息無結構資訊：'||left(m, 60));
  elsif bad then
    insert into public.test_results values ('B05-03','FAIL','錯誤訊息含結構資訊：'||left(m, 80));
  else
    insert into public.test_results values ('B05-03','FAIL','快照標題被改為 '||coalesce(v, 'NULL'));
  end if;
exception when others then
  insert into public.test_results values ('B05-03','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B05-04：使用者 UPDATE snapshot_status 被明確拒絕 ----------
do $$
declare v text; m text := '';
begin
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  begin
    update public.user_favorites set snapshot_status = 'cancelled'
    where user_id = '11111111-1111-1111-1111-111111111111' and event_id = 'ive-aaa-1205';
    insert into public.test_results values ('B05-04','FAIL','使用者改 snapshot_status 竟成功（未被拒絕）');
    return;
  exception when others then
    m := sqlerrm;
  end;
  select snapshot_status into v from public.user_favorites
  where user_id = '11111111-1111-1111-1111-111111111111' and event_id = 'ive-aaa-1205';
  if v = 'active' then
    insert into public.test_results values ('B05-04','PASS','使用者改 snapshot_status 被明確拒絕（只有同步流程／service_role 可更新），狀態維持 active：'||left(m, 60));
  else
    insert into public.test_results values ('B05-04','FAIL','snapshot_status 被改為 '||coalesce(v, 'NULL'));
  end if;
exception when others then
  insert into public.test_results values ('B05-04','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B05-05：service_role 可更新 snapshot_status ----------
\c - service_role
do $$
declare v text;
begin
  perform set_config('app.role', 'service_role', false);
  update public.user_favorites set snapshot_status = 'cancelled'
  where user_id = '11111111-1111-1111-1111-111111111111' and event_id = 'ive-aaa-1205';
  select snapshot_status into v from public.user_favorites
  where user_id = '11111111-1111-1111-1111-111111111111' and event_id = 'ive-aaa-1205';
  if v = 'cancelled' then
    insert into public.test_results values ('B05-05','PASS','service_role 可更新 snapshot_status 為 cancelled（同步流程路徑）');
  else
    insert into public.test_results values ('B05-05','FAIL','service_role 更新後狀態為 '||coalesce(v, 'NULL'));
  end if;
  -- 還原為 active，供後續測試使用。
  update public.user_favorites set snapshot_status = 'active'
  where user_id = '11111111-1111-1111-1111-111111111111' and event_id = 'ive-aaa-1205';
exception when others then
  insert into public.test_results values ('B05-05','FAIL','service_role 更新 snapshot_status 被拒：'||sqlerrm);
end $$;

-- ---------- B05-06：他人／匿名無法讀取他人快照，擁有者可讀 ----------
\c - tester
do $$
declare v_b int; v_anon int; v_a text;
begin
  -- B 讀 A 的收藏（含快照）：應為 0 列。
  perform set_config('app.current_user', '22222222-2222-2222-2222-222222222222', false);
  select count(*) into v_b from public.user_favorites where user_id = '11111111-1111-1111-1111-111111111111';
  -- 匿名（不設 current_user）：應為 0 列。
  perform set_config('app.current_user', '', false);
  select count(*) into v_anon from public.user_favorites where user_id = '11111111-1111-1111-1111-111111111111';
  -- 擁有者 A 可讀自己的快照。
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  select snapshot_title into v_a from public.user_favorites
  where user_id = '11111111-1111-1111-1111-111111111111' and event_id = 'ive-aaa-1205';
  if v_b = 0 and v_anon = 0 and v_a = 'AAA 2026 高雄' then
    insert into public.test_results values ('B05-06','PASS','他人讀他人快照 0 列、匿名 0 列（快照僅擁有者可讀，無新增他人可讀政策）；擁有者可讀自己的快照');
  else
    insert into public.test_results values ('B05-06','FAIL','B 看到 '||v_b||' 列／匿名看到 '||v_anon||' 列／擁有者讀到 '||coalesce(v_a, 'NULL'));
  end if;
exception when others then
  insert into public.test_results values ('B05-06','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B05-07：回填規則（找得到活動者填入，找不到者 status 為 removed） ----------
-- 回填前先建立「尚未建立快照」的列（模擬 0012 前已存在的收藏）：
--   (A, b05-backfill-found)：夾具 JSON 內有此活動 → 應填入。
--   (B, b05-backfill-gone)：夾具 JSON 內無此活動 → 應為 removed。
--   (B, b05-freetext)：夾具 JSON 內有此活動但 time 為自由文字 → 填入且 starts_at 為 NULL。
-- 02b 夾具 (A, ive-pubg-1202) 亦為尚未建立快照的列，夾具 JSON 內有此活動
-- （time「未公布」）→ 應填入且 starts_at 為 NULL。
-- 預期筆數以回填前實際待回填列動態計算（隔離庫兩階段建庫會多出 0012 前
-- 插入的列；標準流程則只有 02b＋本檔建立的列），不得寫死數字。
do $$
declare v_exp_filled int; v_exp_removed int; v_got jsonb;
begin
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  insert into public.user_favorites (user_id, event_id)
  values ('11111111-1111-1111-1111-111111111111', 'b05-backfill-found');
  perform set_config('app.current_user', '22222222-2222-2222-2222-222222222222', false);
  insert into public.user_favorites (user_id, event_id)
  values ('22222222-2222-2222-2222-222222222222', 'b05-backfill-gone'),
         ('22222222-2222-2222-2222-222222222222', 'b05-freetext');
exception when others then
  insert into public.test_results values ('B05-07','FAIL','建立待回填列失敗：'||sqlerrm);
end $$;

\c - service_role
do $$
declare
  v_exp_filled int;
  v_exp_removed int;
  v_exp_exact int;
  v_exp_null_time int;
  v_got jsonb;
  v_events jsonb := '[{"id":"ive-pubg-1202","title":"PUBG THE SQUAD × IVE —〈Renegade〉听歌会 + 快闪店","star":"IVE","date":"2026-12-02","time":"未公布","location":"PUBG Seongsu","city":"首尔","address":"首尔特别市城东区圣水洞 PUBG Seongsu","tags":["快闪店","听歌会","已官宣"],"ticket_url":"https://www.seoulvibes.net/ive-the-squad-pubg-renegade/","vote_url":"https://www.mubeat.tv/","desc":"DESC_MARKER_描述全文不應存入快照：IVE 现身首尔圣水洞 PUBG Seongsu 快闪店，与粉丝一起听新歌。","guide":{"checklist":["GUIDE_MARKER_导览全文不應存入快照"]},"route":["ROUTE_MARKER_路線全文不應存入快照"]},{"id":"ive-aaa-1205","title":"AAA 2026 高雄","star":"IVE","date":"2026-12-05","time":"17:00","location":"高雄国家体育场","city":"高雄","address":"高雄市左營區世運大道","tags":["颁奖礼","主持"],"ticket_url":"https://example.invalid/aaa"},{"id":"b05-backfill-found","title":"B05 回填測試活動","star":"IVE","date":"2026-12-20","time":"09:30","location":"測試場館","city":"首爾","address":"測試地址","tags":["測試","回填"],"ticket_url":"https://example.invalid/b05"},{"id":"b05-freetext","title":"B05 自由文字時間活動","star":"IVE","date":"2026-12-06","time":"红毯 15:00 · 颁奖礼 17:00（当地时间）","location":"高雄国家体育场","city":"高雄","address":null,"tags":["颁奖礼"],"ticket_url":null}]'::jsonb;
  r record;
  ok boolean := true;
  why text := '';
begin
  perform set_config('app.role', 'service_role', false);
  -- 動態預期筆數：待回填列中，event_id 在夾具 JSON 內者應填入，其餘應為 removed。
  select count(*) filter (where event_id in ('ive-pubg-1202','ive-aaa-1205','b05-backfill-found','b05-freetext')),
         count(*) filter (where event_id not in ('ive-pubg-1202','ive-aaa-1205','b05-backfill-found','b05-freetext'))
    into v_exp_filled, v_exp_removed
  from public.user_favorites where snapshot_title is null;
  -- 動態預期：exact 只計首爾純時間列（found）；null_time 計未公布＋自由文字列。
  select count(*) filter (where event_id = 'b05-backfill-found'),
         count(*) filter (where event_id in ('ive-pubg-1202','b05-freetext'))
    into v_exp_exact, v_exp_null_time
  from public.user_favorites where snapshot_title is null;
  select public.backfill_favorite_snapshots_v2(v_events) into v_got;

  if (v_got ->> 'filled')::int <> v_exp_filled then ok := false; why := why || 'filled='||(v_got ->> 'filled')||' 預期 '||v_exp_filled||'；'; end if;
  if (v_got ->> 'removed')::int <> v_exp_removed then ok := false; why := why || 'removed='||(v_got ->> 'removed')||' 預期 '||v_exp_removed||'；'; end if;
  if (v_got ->> 'errors')::int <> 0 then ok := false; why := why || 'errors='||(v_got ->> 'errors')||'；'; end if;
  if (v_got ->> 'filled_exact')::int <> v_exp_exact then ok := false; why := why || 'filled_exact='||(v_got ->> 'filled_exact')||' 預期 '||v_exp_exact||'；'; end if;
  if (v_got ->> 'filled_null_time')::int <> v_exp_null_time then ok := false; why := why || 'filled_null_time='||(v_got ->> 'filled_null_time')||' 預期 '||v_exp_null_time||'；'; end if;

  -- (A, b05-backfill-found)：純時間 09:30 以 Asia/Seoul 換算（KST 09:30＝UTC 00:30）。
  select * into r from public.user_favorites
  where user_id = '11111111-1111-1111-1111-111111111111' and event_id = 'b05-backfill-found';
  if not (r.snapshot_title = 'B05 回填測試活動' and r.snapshot_star = 'IVE'
    and r.snapshot_starts_at = '2026-12-20 00:30:00+00'::timestamptz
    and r.snapshot_timezone = 'Asia/Seoul' and r.snapshot_time_precision = 'exact'
    and r.snapshot_date_text = '2026-12-20 09:30'
    and r.snapshot_location = '測試場館' and r.snapshot_city = '首爾'
    and r.snapshot_address = '測試地址'
    and r.snapshot_source_url = 'https://example.invalid/b05'
    and r.snapshot_tags = array['測試','回填']
    and r.snapshot_status = 'active'
    and r.snapshot_taken_at = r.created_at) then
    ok := false; why := why || 'b05-backfill-found 欄位不符：'||to_jsonb(r)::text||'；';
  end if;

  -- (B, b05-backfill-gone)：找不到活動 → removed，其餘快照欄位留 NULL。
  select * into r from public.user_favorites
  where user_id = '22222222-2222-2222-2222-222222222222' and event_id = 'b05-backfill-gone';
  if not (r.snapshot_status = 'removed' and r.snapshot_title is null
    and r.snapshot_star is null and r.snapshot_starts_at is null
    and r.snapshot_timezone is null and r.snapshot_time_precision is null
    and r.snapshot_date_text is null and r.snapshot_location is null
    and r.snapshot_taken_at = r.created_at) then
    ok := false; why := why || 'b05-backfill-gone 不符：'||to_jsonb(r)::text||'；';
  end if;

  -- (B, b05-freetext)：自由文字時間 → 填入但 starts_at 為 NULL，原文保留。
  select * into r from public.user_favorites
  where user_id = '22222222-2222-2222-2222-222222222222' and event_id = 'b05-freetext';
  if not (r.snapshot_title = 'B05 自由文字時間活動' and r.snapshot_starts_at is null
    and r.snapshot_timezone is null and r.snapshot_time_precision = 'unparseable'
    and r.snapshot_date_text = '2026-12-06 红毯 15:00 · 颁奖礼 17:00（当地时间）'
    and r.snapshot_status = 'active') then
    ok := false; why := why || 'b05-freetext 不符：'||to_jsonb(r)::text||'；';
  end if;

  -- 02b 夾具 (A, ive-pubg-1202)：time「未公布」→ 填入且 starts_at 為 NULL。
  select * into r from public.user_favorites
  where user_id = '11111111-1111-1111-1111-111111111111' and event_id = 'ive-pubg-1202';
  if not (r.snapshot_title = 'PUBG THE SQUAD × IVE —〈Renegade〉听歌会 + 快闪店'
    and r.snapshot_starts_at is null
    and r.snapshot_timezone is null and r.snapshot_time_precision = 'time_unknown'
    and r.snapshot_date_text = '2026-12-02 未公布'
    and r.snapshot_location = 'PUBG Seongsu' and r.snapshot_city = '首尔'
    and r.snapshot_tags = array['快闪店','听歌会','已官宣']
    and r.snapshot_status = 'active'
    and r.snapshot_taken_at = r.created_at) then
    ok := false; why := why || 'ive-pubg-1202 不符：'||to_jsonb(r)::text||'；';
  end if;

  if ok then
    insert into public.test_results values ('B05-07','PASS','回填規則正確：filled='||v_exp_filled||'／removed='||v_exp_removed||'／errors=0／filled_exact='||v_exp_exact||'／filled_null_time='||v_exp_null_time||'；找得到者填入（含 KST 換算、未公布 time_unknown／自由文字 unparseable 時間為 NULL），找不到者 removed 且其餘快照欄位留 NULL，快照時間取收藏建立時間');
  else
    insert into public.test_results values ('B05-07','FAIL',left(why, 400));
  end if;
exception when others then
  insert into public.test_results values ('B05-07','FAIL','回填呼叫失敗：'||sqlerrm);
end $$;

-- ---------- B05-08：回填不覆蓋已有快照（最早者勝出） ----------
\c - service_role
do $$
declare
  v_got jsonb;
  v_title text;
  v_exp_removed int;
  v_events jsonb := '[{"id":"ive-pubg-1202","title":"被竄改的標題","star":"IVE","date":"2026-12-02","time":"未公布","location":"PUBG Seongsu","city":"首尔","address":"首尔特别市城东区圣水洞 PUBG Seongsu","tags":["快闪店","听歌会","已官宣"],"ticket_url":"https://www.seoulvibes.net/ive-the-squad-pubg-renegade/","vote_url":"https://www.mubeat.tv/","desc":"DESC_MARKER_描述全文不應存入快照：IVE 现身首尔圣水洞 PUBG Seongsu 快闪店，与粉丝一起听新歌。","guide":{"checklist":["GUIDE_MARKER_导览全文不應存入快照"]},"route":["ROUTE_MARKER_路線全文不應存入快照"]},{"id":"ive-aaa-1205","title":"AAA 2026 高雄","star":"IVE","date":"2026-12-05","time":"17:00","location":"高雄国家体育场","city":"高雄","address":"高雄市左營區世運大道","tags":["颁奖礼","主持"],"ticket_url":"https://example.invalid/aaa"},{"id":"b05-backfill-found","title":"B05 回填測試活動","star":"IVE","date":"2026-12-20","time":"09:30","location":"測試場館","city":"首爾","address":"測試地址","tags":["測試","回填"],"ticket_url":"https://example.invalid/b05"},{"id":"b05-freetext","title":"B05 自由文字時間活動","star":"IVE","date":"2026-12-06","time":"红毯 15:00 · 颁奖礼 17:00（当地时间）","location":"高雄国家体育场","city":"高雄","address":null,"tags":["颁奖礼"],"ticket_url":null}]'::jsonb;
begin
  perform set_config('app.role', 'service_role', false);
  -- 預期：已填入者不再處理（filled=0）；仍無活動對應的 removed 列會再次
  -- 被計為 removed（狀態不變；若該活動日後重新上架，重跑回填可再填入）。
  select count(*) into v_exp_removed from public.user_favorites
  where snapshot_title is null
    and event_id not in ('ive-pubg-1202','ive-aaa-1205','b05-backfill-found','b05-freetext');
  select public.backfill_favorite_snapshots_v2(v_events) into v_got;
  select snapshot_title into v_title from public.user_favorites
  where user_id = '11111111-1111-1111-1111-111111111111' and event_id = 'ive-pubg-1202';
  if (v_got ->> 'filled')::int = 0
    and (v_got ->> 'removed')::int = v_exp_removed
    and (v_got ->> 'errors')::int = 0
    and (v_got ->> 'filled_exact')::int = 0
    and (v_got ->> 'filled_null_time')::int = 0
    and v_title = 'PUBG THE SQUAD × IVE —〈Renegade〉听歌会 + 快闪店' then
    insert into public.test_results values ('B05-08','PASS','重跑回填不覆蓋已有快照（filled=0／filled_exact=0／filled_null_time=0，標題維持首次快照，未被竄改標題覆蓋）；removed 列重計 '||v_exp_removed||' 筆、狀態不變');
  else
    insert into public.test_results values ('B05-08','FAIL','回填回傳 '||v_got::text||'／標題='||coalesce(v_title, 'NULL')||'／預期 removed='||v_exp_removed);
  end if;
exception when others then
  insert into public.test_results values ('B05-08','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B05-09：快照資料隔離（不含 desc／guide／route 全文及他人個資） ----------
\c - tester
do $$
declare
  v_bad_cols int;
  v_row_json text;
  v_src text;
  ok boolean := true;
  why text := '';
begin
  -- (a) 結構：user_favorites 沒有任何 desc／guide／route／聯絡方式欄位。
  select count(*) into v_bad_cols
  from information_schema.columns
  where table_schema = 'public' and table_name = 'user_favorites'
    and column_name ilike any (array['%desc%','%guide%','%route%','%contact%','%phone%','%email%','%address_book%']);
  if v_bad_cols <> 0 then ok := false; why := why || '存在不應有的欄位 '||v_bad_cols||' 個；'; end if;

  -- (b) 內容：回填後的快照列不含夾具 desc／guide／route 的標記字串。
  select to_jsonb(f)::text, f.snapshot_source_url into v_row_json, v_src
  from public.user_favorites f
  where user_id = '11111111-1111-1111-1111-111111111111' and event_id = 'ive-pubg-1202';
  if v_row_json like '%DESC_MARKER%' then ok := false; why := why || '快照含 desc 全文標記；'; end if;
  if v_row_json like '%GUIDE_MARKER%' then ok := false; why := why || '快照含 guide 全文標記；'; end if;
  if v_row_json like '%ROUTE_MARKER%' then ok := false; why := why || '快照含 route 全文標記；'; end if;
  -- (c) 來源只存 ticket_url，不存 vote_url 等其他連結。
  if v_src <> 'https://www.seoulvibes.net/ive-the-squad-pubg-renegade/' then
    ok := false; why := why || 'snapshot_source_url='||coalesce(v_src, 'NULL')||'；';
  end if;
  if v_row_json like '%mubeat%' then ok := false; why := why || '快照含 vote_url；'; end if;

  if ok then
    insert into public.test_results values ('B05-09','PASS','快照資料隔離正確：無 desc／guide／route／聯絡方式欄位；回填列不含 desc／guide／route 標記字串；來源只存 ticket_url');
  else
    insert into public.test_results values ('B05-09','FAIL',left(why, 300));
  end if;
exception when others then
  insert into public.test_results values ('B05-09','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B05-10：INSERT 時非 service_role 的快照時間／狀態被強制正規化 ----------
do $$
declare r record;
begin
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  -- 使用者自帶過去的 snapshot_taken_at 與 removed 狀態，應被強制覆寫。
  insert into public.user_favorites
    (user_id, event_id, snapshot_title, snapshot_taken_at, snapshot_status)
  values ('11111111-1111-1111-1111-111111111111', 'b05-normalize',
    'B05 正規化測試', '2020-01-01 00:00:00+00', 'removed');
  select * into r from public.user_favorites
  where user_id = '11111111-1111-1111-1111-111111111111' and event_id = 'b05-normalize';
  if r.snapshot_status = 'active'
    and r.snapshot_taken_at >= now() - interval '5 minutes'
    and r.snapshot_taken_at <= now()
    and r.snapshot_title = 'B05 正規化測試'
    and r.snapshot_time_precision is null then
    insert into public.test_results values ('B05-10','PASS','INSERT 正規化正確：自帶 2020 快照時間被覆寫為 now()、自帶 removed 被強制為 active，快照內容照寫入值；無 starts_at 故 precision 不標 client_supplied（維持 NULL）');
  else
    insert into public.test_results values ('B05-10','FAIL','status='||r.snapshot_status||'／taken_at='||r.snapshot_taken_at::text);
  end if;
exception when others then
  insert into public.test_results values ('B05-10','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B05-11：service_role 亦不可改寫已有快照（僅 status 可改） ----------
do $$
declare v text;
begin
  -- 先由 A 新增一列尚未建立快照的收藏（快照欄位全為 NULL）。
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  insert into public.user_favorites (user_id, event_id)
  values ('11111111-1111-1111-1111-111111111111', 'b05-empty');
exception when others then
  insert into public.test_results values ('B05-11','FAIL','建立未快照列失敗：'||sqlerrm);
end $$;

\c - service_role
do $$
declare v text; m text := '';
begin
  perform set_config('app.role', 'service_role', false);
  -- (a) 已有快照的列：service_role 改 snapshot_title 應被拒。
  begin
    update public.user_favorites set snapshot_title = '服務端竄改'
    where user_id = '11111111-1111-1111-1111-111111111111' and event_id = 'ive-aaa-1205';
    insert into public.test_results values ('B05-11','FAIL','service_role 改已有快照標題竟成功');
    return;
  exception when others then
    m := sqlerrm;
  end;
  select snapshot_title into v from public.user_favorites
  where user_id = '11111111-1111-1111-1111-111111111111' and event_id = 'ive-aaa-1205';
  if v <> 'AAA 2026 高雄' then
    insert into public.test_results values ('B05-11','FAIL','已有快照標題被改為 '||coalesce(v, 'NULL'));
    return;
  end if;
  -- (b) 尚未建立快照的列：service_role 可寫入快照（回填／同步寫入路徑）。
  update public.user_favorites
  set snapshot_title = 'B05 服務端寫入快照', snapshot_star = 'IVE',
      snapshot_date_text = '2026-12-25 19:00', snapshot_status = 'active'
  where user_id = '11111111-1111-1111-1111-111111111111' and event_id = 'b05-empty';
  select snapshot_title into v from public.user_favorites
  where user_id = '11111111-1111-1111-1111-111111111111' and event_id = 'b05-empty';
  if v = 'B05 服務端寫入快照' then
    insert into public.test_results values ('B05-11','PASS','service_role 改已有快照被明確拒絕（值不變），未建立快照者可由 service_role 寫入（回填路徑）：'||left(m, 40));
  else
    insert into public.test_results values ('B05-11','FAIL','未建立快照列寫入後標題為 '||coalesce(v, 'NULL'));
  end if;
exception when others then
  insert into public.test_results values ('B05-11','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B05-12：回填函數權限（三層，沿用 06 的 S0-04／S0-05 做法） ----------
-- 注意：0012 已 REVOKE EXECUTE FROM public（含 tester），故 tester／anon
-- 在權限層即被拒（42501）；函數內 JWT 守衛須以臨時授權測（見下方 (b)）。
\c - tester
do $$
declare m text := '';
begin
  -- (a) tester 以 authenticated JWT 呼叫：權限層應拒絕（42501）。
  perform set_config('app.role', 'authenticated', false);
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  begin
    perform public.backfill_favorite_snapshots('[]'::jsonb);
    insert into public.test_results values ('B05-12','FAIL','authenticated 呼叫回填竟成功');
    return;
  exception when others then
    m := sqlerrm;
  end;
  if m ~* 'permission denied|42501|insufficient_privilege' then
    insert into public.test_results values ('B05-12','PASS','authenticated 呼叫回填在權限層被拒（42501）；JWT 守衛層見下方');
  else
    insert into public.test_results values ('B05-12','FAIL','authenticated 呼叫被拒但錯誤不符：'||left(m, 80));
  end if;
exception when others then
  insert into public.test_results values ('B05-12','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- (b) 臨時授權 tester 執行權，再以 authenticated JWT 呼叫：函數內 JWT 守衛應拒絕。
\c - service_role
grant execute on function public.backfill_favorite_snapshots(jsonb) to tester;
\c - tester
do $$
declare m text := '';
begin
  perform set_config('app.role', 'authenticated', false);
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  begin
    perform public.backfill_favorite_snapshots('[]'::jsonb);
    update public.test_results set status = 'FAIL', detail = '臨時授權後 authenticated 呼叫回填竟成功'
    where test_id = 'B05-12';
    return;
  exception when others then
    m := sqlerrm;
  end;
  if m like '%只有 service_role 可以執行收藏快照回填%' then
    update public.test_results set detail = detail || '；臨時授權後 JWT 守衛拒絕（訊息正確）'
    where test_id = 'B05-12' and status = 'PASS';
  else
    update public.test_results set status = 'FAIL', detail = 'JWT 守衛訊息不符：'||left(m, 80)
    where test_id = 'B05-12';
  end if;
exception when others then
  update public.test_results set status = 'FAIL', detail = '意外錯誤：'||sqlerrm
  where test_id = 'B05-12';
end $$;
\c - service_role
revoke execute on function public.backfill_favorite_snapshots(jsonb) from tester;

\c - anon
do $$
declare m text := '';
begin
  -- (c) anon 呼叫：執行權已收回，應在權限層被拒（42501）。
  begin
    perform public.backfill_favorite_snapshots('[]'::jsonb);
    update public.test_results set status = 'FAIL', detail = 'anon 呼叫回填竟成功（執行權未收回？）'
    where test_id = 'B05-12';
    return;
  exception when others then
    m := sqlerrm;
  end;
  if m ~* 'permission denied|42501|insufficient_privilege' then
    update public.test_results set detail = detail || '；anon 呼叫在權限層被拒（42501）'
    where test_id = 'B05-12' and status = 'PASS';
  else
    update public.test_results set status = 'FAIL', detail = 'anon 呼叫被拒但錯誤不符：'||left(m, 80)
    where test_id = 'B05-12';
  end if;
exception when others then
  update public.test_results set status = 'FAIL', detail = '意外錯誤：'||sqlerrm
  where test_id = 'B05-12';
end $$;

-- ---------- B05-12-v2：回填 v2 函數權限（三層，與 B05-12 相同做法） ----------
-- 舊函數測試 B05-12 保留；本項只測 v2（執行權只給 service_role＋函數內
-- is_service_role() 守衛，錯誤訊息與 v1 相同）。
\c - tester
do $$
declare m text := '';
begin
  -- (a) tester 以 authenticated JWT 呼叫 v2：權限層應拒絕（42501）。
  perform set_config('app.role', 'authenticated', false);
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  begin
    perform public.backfill_favorite_snapshots_v2('[]'::jsonb);
    insert into public.test_results values ('B05-12-v2','FAIL','authenticated 呼叫回填 v2 竟成功');
    return;
  exception when others then
    m := sqlerrm;
  end;
  if m ~* 'permission denied|42501|insufficient_privilege' then
    insert into public.test_results values ('B05-12-v2','PASS','authenticated 呼叫回填 v2 在權限層被拒（42501）；JWT 守衛層見下方');
  else
    insert into public.test_results values ('B05-12-v2','FAIL','authenticated 呼叫 v2 被拒但錯誤不符：'||left(m, 80));
  end if;
exception when others then
  insert into public.test_results values ('B05-12-v2','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- (b) 臨時授權 tester 執行權，再以 authenticated JWT 呼叫 v2：函數內守衛應拒絕。
-- GRANT 須條件化：對照庫（0013）無 v2 函數，頂層 GRANT 會使整檔 abort（ON_ERROR_STOP=1）。
\c - service_role
do $$ begin
  if exists (select 1 from pg_proc where proname = 'backfill_favorite_snapshots_v2') then
    execute 'grant execute on function public.backfill_favorite_snapshots_v2(jsonb) to tester';
  end if;
end $$;
\c - tester
do $$
declare m text := '';
begin
  perform set_config('app.role', 'authenticated', false);
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  begin
    perform public.backfill_favorite_snapshots_v2('[]'::jsonb);
    update public.test_results set status = 'FAIL', detail = '臨時授權後 authenticated 呼叫回填 v2 竟成功'
    where test_id = 'B05-12-v2';
    return;
  exception when others then
    m := sqlerrm;
  end;
  if m like '%只有 service_role 可以執行收藏快照回填%' then
    update public.test_results set detail = detail || '；臨時授權後守衛拒絕（訊息正確）'
    where test_id = 'B05-12-v2' and status = 'PASS';
  else
    update public.test_results set status = 'FAIL', detail = 'v2 守衛訊息不符：'||left(m, 80)
    where test_id = 'B05-12-v2';
  end if;
exception when others then
  update public.test_results set status = 'FAIL', detail = '意外錯誤：'||sqlerrm
  where test_id = 'B05-12-v2';
end $$;
\c - service_role
do $$ begin
  if exists (select 1 from pg_proc where proname = 'backfill_favorite_snapshots_v2') then
    execute 'revoke execute on function public.backfill_favorite_snapshots_v2(jsonb) from tester';
  end if;
end $$;

\c - anon
do $$
declare m text := '';
begin
  -- (c) anon 呼叫 v2：執行權已收回，應在權限層被拒（42501）。
  begin
    perform public.backfill_favorite_snapshots_v2('[]'::jsonb);
    update public.test_results set status = 'FAIL', detail = 'anon 呼叫回填 v2 竟成功（執行權未收回？）'
    where test_id = 'B05-12-v2';
    return;
  exception when others then
    m := sqlerrm;
  end;
  if m ~* 'permission denied|42501|insufficient_privilege' then
    update public.test_results set detail = detail || '；anon 呼叫在權限層被拒（42501）'
    where test_id = 'B05-12-v2' and status = 'PASS';
  else
    update public.test_results set status = 'FAIL', detail = 'anon 呼叫 v2 被拒但錯誤不符：'||left(m, 80)
    where test_id = 'B05-12-v2';
  end if;
exception when others then
  update public.test_results set status = 'FAIL', detail = '意外錯誤：'||sqlerrm
  where test_id = 'B05-12-v2';
end $$;

-- ---------- B05-13：snapshot_status 檢查約束（非法值被拒） ----------
\c - service_role
do $$
declare v text;
begin
  perform set_config('app.role', 'service_role', false);
  begin
    update public.user_favorites set snapshot_status = 'deleted'
    where user_id = '11111111-1111-1111-1111-111111111111' and event_id = 'ive-aaa-1205';
    insert into public.test_results values ('B05-13','FAIL','非法狀態 deleted 竟寫入成功');
    return;
  exception when check_violation then
    -- 預期：CHECK 約束拒絕（PostgreSQL 產生的訊息含約束名，屬標準行為；
    -- 狀態只由 service_role 寫入，不直接面向終端使用者）。
    null;
  end;
  select snapshot_status into v from public.user_favorites
  where user_id = '11111111-1111-1111-1111-111111111111' and event_id = 'ive-aaa-1205';
  if v = 'active' then
    insert into public.test_results values ('B05-13','PASS','非法 snapshot_status（deleted）被 CHECK 約束拒絕，狀態維持 active');
  else
    insert into public.test_results values ('B05-13','FAIL','狀態被改為 '||coalesce(v, 'NULL'));
  end if;
exception when others then
  insert into public.test_results values ('B05-13','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B05-14：合法操作不受影響（新增／刪除自己的收藏） ----------
\c - tester
do $$
declare n int;
begin
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  -- A 可新增收藏（不帶快照欄位亦可，狀態預設 active、快照時間非空）。
  insert into public.user_favorites (user_id, event_id)
  values ('11111111-1111-1111-1111-111111111111', 'b05-legit');
  select count(*) into n from public.user_favorites
  where user_id = '11111111-1111-1111-1111-111111111111' and event_id = 'b05-legit'
    and snapshot_status = 'active' and snapshot_taken_at is not null;
  if n <> 1 then
    insert into public.test_results values ('B05-14','FAIL','合法新增收藏失敗或預設值不符');
    return;
  end if;
  -- B 不可刪除 A 的收藏（RLS：0 列受影響）。注意：驗證計數須切回 A 身份再讀，
  -- 以 B 身份讀 A 的列恆為 0（RLS 不可見），不能當作「已被刪除」的證據。
  perform set_config('app.current_user', '22222222-2222-2222-2222-222222222222', false);
  delete from public.user_favorites
  where user_id = '11111111-1111-1111-1111-111111111111' and event_id = 'b05-legit';
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  select count(*) into n from public.user_favorites
  where user_id = '11111111-1111-1111-1111-111111111111' and event_id = 'b05-legit';
  if n <> 1 then
    insert into public.test_results values ('B05-14','FAIL','B 刪除了 A 的收藏');
    return;
  end if;
  -- A 可刪除自己的收藏。
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  delete from public.user_favorites
  where user_id = '11111111-1111-1111-1111-111111111111' and event_id = 'b05-legit';
  select count(*) into n from public.user_favorites
  where user_id = '11111111-1111-1111-1111-111111111111' and event_id = 'b05-legit';
  if n = 0 then
    insert into public.test_results values ('B05-14','PASS','合法操作不受影響：可新增收藏（無快照亦可，預設 active）、他人不可刪、擁有者可刪除自己的收藏');
  else
    insert into public.test_results values ('B05-14','FAIL','擁有者刪除自己的收藏失敗');
  end if;
exception when others then
  insert into public.test_results values ('B05-14','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B05-15：F-RV-01 修復——service_role 分多句逐欄寫入未快照列須全部成功（RV-03 重現） ----------
\c - service_role
do $$
declare
  -- 12 欄：timezone／precision 須排在 starts_at 之前寫入，否則中間狀態
  -- 會觸發 CHECK 約束（starts_at 非 NULL 而 timezone／precision 仍為 NULL）。
  cols text[] := array['snapshot_title','snapshot_star','snapshot_timezone','snapshot_time_precision','snapshot_starts_at','snapshot_date_text','snapshot_location','snapshot_city','snapshot_address','snapshot_source_url','snapshot_tags','snapshot_taken_at'];
  vals text[] := array['''RV回填標題''','''IVE''','''Asia/Seoul''','''exact''','''2026-12-25 10:00:00+00''::timestamptz','''2026-12-25 19:00''','''RV場館''','''首爾''','''RV地址''','''https://example.invalid/rv''','array[''RV'']','''2026-12-01 00:00:00+00''::timestamptz'];
  i int; ok int := 0; m text; r record;
begin
  perform set_config('app.role', 'service_role', false);
  insert into public.user_favorites (user_id, event_id)
  values ('11111111-1111-1111-1111-111111111111', 'rv-nosnap')
  on conflict (user_id, event_id) do nothing;
  for i in 1..array_length(cols, 1) loop
    begin
      execute format('update public.user_favorites set %I = %s where user_id = %L and event_id = %L',
        cols[i], vals[i], '11111111-1111-1111-1111-111111111111', 'rv-nosnap');
      ok := ok + 1;
    exception when others then
      m := sqlerrm;
      insert into public.test_results values ('B05-15','FAIL','分句寫入 '||cols[i]||' 被拒：'||left(m, 80));
      return;
    end;
  end loop;
  select * into r from public.user_favorites
  where user_id = '11111111-1111-1111-1111-111111111111' and event_id = 'rv-nosnap';
  if ok = 12 and r.snapshot_title = 'RV回填標題' and r.snapshot_star = 'IVE'
    and r.snapshot_timezone = 'Asia/Seoul' and r.snapshot_time_precision = 'exact'
    and r.snapshot_starts_at = '2026-12-25 10:00:00+00'::timestamptz
    and r.snapshot_date_text = '2026-12-25 19:00'
    and r.snapshot_location = 'RV場館' and r.snapshot_city = '首爾'
    and r.snapshot_address = 'RV地址'
    and r.snapshot_source_url = 'https://example.invalid/rv'
    and r.snapshot_tags = array['RV']
    and r.snapshot_taken_at = '2026-12-01 00:00:00+00'::timestamptz
    and r.snapshot_status = 'active' then
    insert into public.test_results values ('B05-15','PASS','service_role 分 12 句逐欄寫入未快照列全部成功（RV-03 重現通過）：12 個欄位值皆正確（含 timezone=Asia/Seoul／precision=exact，寫在 starts_at 之前），狀態 active');
  else
    insert into public.test_results values ('B05-15','FAIL','成功寫入 '||ok||'/12；列內容：'||to_jsonb(r)::text);
  end if;
exception when others then
  insert into public.test_results values ('B05-15','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B05-16：F-RV-01 修復——service_role 改已有快照的內容欄位仍被拒（RV-02 重現，9 欄） ----------
\c - service_role
do $$
declare
  cols text[] := array['snapshot_title','snapshot_star','snapshot_timezone','snapshot_time_precision','snapshot_starts_at','snapshot_date_text','snapshot_location','snapshot_city','snapshot_address','snapshot_source_url','snapshot_tags'];
  vals text[] := array['''RV服務端''','''RV''','''Asia/Tokyo''','''exact''','''2030-01-01 00:00:00+00''::timestamptz','''RV''','''RV''','''RV''','''RV''','''https://example.invalid/rv''','array[''RV'']'];
  i int; blocked int := 0; r record; orig record;
begin
  perform set_config('app.role', 'service_role', false);
  -- 先決條件：ive-aaa-1205 列的 snapshot_timezone 舊值為 NULL（B05-01
  -- 客戶端寫入時未帶 timezone），service_role 首次填寫會放行、無法驗證
  -- 阻擋；故先以首次填補寫入 timezone=Asia/Seoul，使其成為「已有值」，
  -- 再驗證覆寫被拒。precision 舊值為 client_supplied（B05-01 force
  -- 所設），本身即為已有值，無須預填。
  update public.user_favorites set snapshot_timezone = 'Asia/Seoul'
  where user_id = '11111111-1111-1111-1111-111111111111' and event_id = 'ive-aaa-1205';
  select * into orig from public.user_favorites
  where user_id = '11111111-1111-1111-1111-111111111111' and event_id = 'ive-aaa-1205';
  for i in 1..array_length(cols, 1) loop
    begin
      execute format('update public.user_favorites set %I = %s where user_id = %L and event_id = %L',
        cols[i], vals[i], '11111111-1111-1111-1111-111111111111', 'ive-aaa-1205');
      insert into public.test_results values ('B05-16','FAIL','service_role 改已有快照的 '||cols[i]||' 竟成功');
      return;
    exception when others then
      blocked := blocked + 1;
    end;
  end loop;
  -- snapshot_status 應可改（同步流程路徑），改後還原。
  begin
    update public.user_favorites set snapshot_status = 'changed'
    where user_id = '11111111-1111-1111-1111-111111111111' and event_id = 'ive-aaa-1205';
    update public.user_favorites set snapshot_status = 'active'
    where user_id = '11111111-1111-1111-1111-111111111111' and event_id = 'ive-aaa-1205';
  exception when others then
    insert into public.test_results values ('B05-16','FAIL','service_role 改 snapshot_status 被拒：'||sqlerrm);
    return;
  end;
  -- snapshot_taken_at：service_role 可寫（設計決定，見 fix-b05-results.md §2.2——
  -- NOT NULL 欄位舊值永不為 NULL，「只填 NULL 欄」無從適用；回填與分句填補皆須寫入它；
  -- 使用者寫入仍由 (a) 分支拒絕，見 B05-19）。寫入後還原為原值。
  begin
    update public.user_favorites set snapshot_taken_at = '2030-01-01 00:00:00+00'::timestamptz
    where user_id = '11111111-1111-1111-1111-111111111111' and event_id = 'ive-aaa-1205';
    update public.user_favorites set snapshot_taken_at = orig.snapshot_taken_at
    where user_id = '11111111-1111-1111-1111-111111111111' and event_id = 'ive-aaa-1205';
  exception when others then
    insert into public.test_results values ('B05-16','FAIL','service_role 寫 snapshot_taken_at 被拒（回填／分句填補須寫入它）：'||sqlerrm);
    return;
  end;
  select * into r from public.user_favorites
  where user_id = '11111111-1111-1111-1111-111111111111' and event_id = 'ive-aaa-1205';
  if blocked = 11
    and r.snapshot_title = orig.snapshot_title and r.snapshot_star = orig.snapshot_star
    and r.snapshot_timezone = orig.snapshot_timezone
    and r.snapshot_time_precision = orig.snapshot_time_precision
    and r.snapshot_starts_at = orig.snapshot_starts_at
    and r.snapshot_date_text = orig.snapshot_date_text
    and r.snapshot_location = orig.snapshot_location and r.snapshot_city = orig.snapshot_city
    and r.snapshot_address = orig.snapshot_address
    and r.snapshot_source_url = orig.snapshot_source_url
    and r.snapshot_tags = orig.snapshot_tags
    and r.snapshot_taken_at = orig.snapshot_taken_at
    and r.snapshot_status = 'active' then
    insert into public.test_results values ('B05-16','PASS','service_role 改已有快照的 11 個內容欄位全部被拒（RV-02 重現，首次為準仍成立，含 timezone／precision）；snapshot_status 可改（changed→active 還原）；snapshot_taken_at 由 service_role 可寫（設計決定，見 fix-b05-results.md §2.2，已還原原值）');
  else
    insert into public.test_results values ('B05-16','FAIL','被拒 '||blocked||'/11；列內容：'||to_jsonb(r)::text);
  end if;
exception when others then
  insert into public.test_results values ('B05-16','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B05-17：F-RV-01 修復——部分快照列可補完（RV-03-wedge 重現＋模擬舊卡住列） ----------
\c - service_role
do $$
declare v_got jsonb; v_exp_removed int; r record; v_star text; v_title text; m text := '';
begin
  perform set_config('app.role', 'service_role', false);
  -- (a) RV-03-wedge 重現：B05-15 已分句寫完的 rv-nosnap 列再跑回填——
  -- 回填應不動它（filled=0），標題與場館維持分句寫入的值（不再是卡住列）。
  -- removed 為動態預期：當下 title 為 NULL 且 event_id 不在陣列內的列
  -- （B05-07 的兩列 removed 列）會被重計，與 B05-08 相同。
  select count(*) into v_exp_removed from public.user_favorites
  where snapshot_title is null and event_id not in ('rv-nosnap');
  select public.backfill_favorite_snapshots_v2('[{"id":"rv-nosnap","title":"應補的標題","star":"IVE","date":"2026-12-25","time":"19:00","location":"補場館","city":"首爾","tags":["x"]}]'::jsonb) into v_got;
  select * into r from public.user_favorites
  where user_id = '11111111-1111-1111-1111-111111111111' and event_id = 'rv-nosnap';
  if (v_got ->> 'filled')::int <> 0 or (v_got ->> 'removed')::int <> v_exp_removed or (v_got ->> 'errors')::int <> 0
    or r.snapshot_title <> 'RV回填標題' or r.snapshot_location <> 'RV場館' then
    insert into public.test_results values ('B05-17','FAIL','wedge 重現不符：回填回傳 '||v_got::text||'（預期 removed='||v_exp_removed||'）／標題='||coalesce(r.snapshot_title,'NULL')||'／場館='||coalesce(r.snapshot_location,'NULL'));
    return;
  end if;
  -- (b) 模擬舊版守衛卡住的列：只寫 title，其餘內容欄位全 NULL。
  insert into public.user_favorites (user_id, event_id)
  values ('11111111-1111-1111-1111-111111111111', 'b05-partial')
  on conflict (user_id, event_id) do nothing;
  update public.user_favorites set snapshot_title = 'B05 部分快照標題'
  where user_id = '11111111-1111-1111-1111-111111111111' and event_id = 'b05-partial';
  select * into r from public.user_favorites
  where user_id = '11111111-1111-1111-1111-111111111111' and event_id = 'b05-partial';
  if r.snapshot_title <> 'B05 部分快照標題' or r.snapshot_star is not null or r.snapshot_location is not null then
    insert into public.test_results values ('B05-17','FAIL','模擬卡住列建立失敗：'||to_jsonb(r)::text);
    return;
  end if;
  -- (c) 混合寫入整句被拒（可填欄位＋已填欄位同句）：star 須維持 NULL，證明整句原子拒絕。
  begin
    update public.user_favorites set snapshot_star = 'IVE', snapshot_title = '竄改標題'
    where user_id = '11111111-1111-1111-1111-111111111111' and event_id = 'b05-partial';
    insert into public.test_results values ('B05-17','FAIL','混合寫入（填補＋覆蓋同句）竟成功');
    return;
  exception when others then
    m := sqlerrm;
  end;
  select snapshot_star, snapshot_title into v_star, v_title from public.user_favorites
  where user_id = '11111111-1111-1111-1111-111111111111' and event_id = 'b05-partial';
  if v_star is not null or v_title <> 'B05 部分快照標題' then
    insert into public.test_results values ('B05-17','FAIL','混合寫入被拒後 star／title 仍被改動：star='||coalesce(v_star,'NULL')||'／title='||coalesce(v_title,'NULL'));
    return;
  end if;
  -- (d) 分句補完其餘 10 個內容欄位＋taken_at，全部須成功（舊版守衛下全被拒）。
  -- timezone／precision 須排在 starts_at 之前寫入，否則中間狀態觸發 CHECK 約束。
  update public.user_favorites set snapshot_star = 'IVE'
  where user_id = '11111111-1111-1111-1111-111111111111' and event_id = 'b05-partial';
  update public.user_favorites set snapshot_timezone = 'Asia/Seoul'
  where user_id = '11111111-1111-1111-1111-111111111111' and event_id = 'b05-partial';
  update public.user_favorites set snapshot_time_precision = 'exact'
  where user_id = '11111111-1111-1111-1111-111111111111' and event_id = 'b05-partial';
  update public.user_favorites set snapshot_starts_at = '2026-12-25 10:00:00+00'::timestamptz
  where user_id = '11111111-1111-1111-1111-111111111111' and event_id = 'b05-partial';
  update public.user_favorites set snapshot_date_text = '2026-12-25 19:00'
  where user_id = '11111111-1111-1111-1111-111111111111' and event_id = 'b05-partial';
  update public.user_favorites set snapshot_location = 'B05 場館'
  where user_id = '11111111-1111-1111-1111-111111111111' and event_id = 'b05-partial';
  update public.user_favorites set snapshot_city = '首爾'
  where user_id = '11111111-1111-1111-1111-111111111111' and event_id = 'b05-partial';
  update public.user_favorites set snapshot_address = 'B05 地址'
  where user_id = '11111111-1111-1111-1111-111111111111' and event_id = 'b05-partial';
  update public.user_favorites set snapshot_source_url = 'https://example.invalid/b05-partial'
  where user_id = '11111111-1111-1111-1111-111111111111' and event_id = 'b05-partial';
  update public.user_favorites set snapshot_tags = array['測試']
  where user_id = '11111111-1111-1111-1111-111111111111' and event_id = 'b05-partial';
  update public.user_favorites set snapshot_taken_at = '2026-12-01 00:00:00+00'::timestamptz
  where user_id = '11111111-1111-1111-1111-111111111111' and event_id = 'b05-partial';
  select * into r from public.user_favorites
  where user_id = '11111111-1111-1111-1111-111111111111' and event_id = 'b05-partial';
  if not (r.snapshot_title = 'B05 部分快照標題' and r.snapshot_star = 'IVE'
    and r.snapshot_timezone = 'Asia/Seoul' and r.snapshot_time_precision = 'exact'
    and r.snapshot_starts_at = '2026-12-25 10:00:00+00'::timestamptz
    and r.snapshot_date_text = '2026-12-25 19:00'
    and r.snapshot_location = 'B05 場館' and r.snapshot_city = '首爾'
    and r.snapshot_address = 'B05 地址'
    and r.snapshot_source_url = 'https://example.invalid/b05-partial'
    and r.snapshot_tags = array['測試']
    and r.snapshot_taken_at = '2026-12-01 00:00:00+00'::timestamptz) then
    insert into public.test_results values ('B05-17','FAIL','分句補完後欄位不符：'||to_jsonb(r)::text);
    return;
  end if;
  -- (e) 補完後再覆蓋標題應被拒，值不變。
  begin
    update public.user_favorites set snapshot_title = '竄改標題'
    where user_id = '11111111-1111-1111-1111-111111111111' and event_id = 'b05-partial';
    insert into public.test_results values ('B05-17','FAIL','補完後覆蓋標題竟成功');
    return;
  exception when others then
    null;
  end;
  select snapshot_title into v_title from public.user_favorites
  where user_id = '11111111-1111-1111-1111-111111111111' and event_id = 'b05-partial';
  if v_title = 'B05 部分快照標題' then
    insert into public.test_results values ('B05-17','PASS','部分快照列可補完：wedge 列回填不動它（filled=0，標題／場館維持分句寫入值）；模擬卡住列（僅 title）可由 service_role 分句補完其餘 10 欄＋taken_at（含 timezone／precision，寫在 starts_at 之前）；混合寫入整句被拒且原值不變；補完後覆蓋仍被拒');
  else
    insert into public.test_results values ('B05-17','FAIL','補完後標題被改為 '||coalesce(v_title, 'NULL'));
  end if;
exception when others then
  insert into public.test_results values ('B05-17','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B05-18：F-RV-02 修復——回填 filled 只計 title 成功寫入者（RV-07b 重現） ----------
\c - tester
do $$
begin
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  insert into public.user_favorites (user_id, event_id) values
    ('11111111-1111-1111-1111-111111111111', 'rv-mal-tags'),
    ('11111111-1111-1111-1111-111111111111', 'rv-mal-date'),
    ('11111111-1111-1111-1111-111111111111', 'rv-no-title'),
    ('11111111-1111-1111-1111-111111111111', 'rv-time24'),
    ('11111111-1111-1111-1111-111111111111', 'rv-empty-title'),
    ('11111111-1111-1111-1111-111111111111', 'rv-ok');
exception when others then
  insert into public.test_results values ('B05-18','FAIL','建立待回填列失敗：'||sqlerrm);
end $$;

\c - service_role
do $$
declare
  v_got jsonb; v_got2 jsonb; v_exp_removed int; r record;
  v_events jsonb := '[{"id":"rv-mal-tags","title":"T1","star":"IVE","date":"2026-12-20","time":"10:00","location":"L","city":"C","tags":"not-an-array"},{"id":"rv-mal-date","title":"T2","star":"IVE","date":"2026-13-45","time":"10:00","location":"L","city":"C","tags":["x"]},{"id":"rv-no-title","star":"IVE","date":"2026-12-20","time":"10:00","location":"L","city":"C","tags":["x"]},{"id":"rv-time24","title":"T4","star":"IVE","date":"2026-12-20","time":"24:00","location":"L","city":"首爾","tags":["x"]},{"id":"rv-empty-title","title":"","star":"IVE","date":"2026-12-20","time":"10:00","location":"L","city":"C","tags":["x"]},{"id":"rv-ok","title":"RV正常活動","star":"IVE","date":"2026-12-20","time":"10:00","location":"L","city":"首爾","tags":["x"]}]'::jsonb;
  ok boolean := true;
  why text := '';
begin
  perform set_config('app.role', 'service_role', false);
  -- 動態預期 removed：當下 title 為 NULL 且 event_id 不在本次陣列內的列
  -- （B05-07 的兩列 removed 列）會被重計，與 B05-07／B05-08 相同。
  select count(*) into v_exp_removed from public.user_favorites
  where snapshot_title is null
    and event_id not in ('rv-mal-tags','rv-mal-date','rv-no-title','rv-time24','rv-empty-title','rv-ok');
  select public.backfill_favorite_snapshots_v2(v_events) into v_got;
  -- D-CORR-03：新解析器為全函數（非法日期回傳 unparseable，不拋錯），故
  -- rv-mal-date 改為 filled（unparseable），計數為 filled=3／errors=3
  -- （原 2／4）；rv-time24 與 rv-ok 的 city 已改為「首爾」，使兩者為 exact。
  if (v_got ->> 'filled')::int <> 3 then ok := false; why := why || 'filled='||(v_got ->> 'filled')||' 預期 3（rv-mal-date＋rv-time24＋rv-ok）；'; end if;
  if (v_got ->> 'removed')::int <> v_exp_removed then ok := false; why := why || 'removed='||(v_got ->> 'removed')||' 預期 '||v_exp_removed||'；'; end if;
  if (v_got ->> 'errors')::int <> 3 then ok := false; why := why || 'errors='||(v_got ->> 'errors')||' 預期 3；'; end if;
  if not ((v_got -> 'error_event_ids') @> '"rv-mal-tags"'::jsonb
    and (v_got -> 'error_event_ids') @> '"rv-no-title"'::jsonb
    and (v_got -> 'error_event_ids') @> '"rv-empty-title"'::jsonb) then
    ok := false; why := why || 'error_event_ids 缺失：'||(v_got ->> 'error_event_ids')||'；';
  end if;
  if (v_got -> 'error_event_ids') @> '"rv-mal-date"'::jsonb then
    ok := false; why := why || 'error_event_ids 不應含 rv-mal-date（已改為 unparseable filled）：'||(v_got ->> 'error_event_ids')||'；';
  end if;
  -- 非法日期列：已填入（title 有效），starts_at 為 NULL、precision 為 unparseable。
  select * into r from public.user_favorites
  where user_id = '11111111-1111-1111-1111-111111111111' and event_id = 'rv-mal-date';
  if not (r.snapshot_title = 'T2' and r.snapshot_starts_at is null
    and r.snapshot_timezone is null and r.snapshot_time_precision = 'unparseable') then
    ok := false; why := why || 'rv-mal-date 不符：'||to_jsonb(r)::text||'；';
  end if;
  -- 無 title 列：未寫入（star／location 仍 NULL）、title 仍 NULL、狀態未改。
  select * into r from public.user_favorites
  where user_id = '11111111-1111-1111-1111-111111111111' and event_id = 'rv-no-title';
  if not (r.snapshot_title is null and r.snapshot_star is null and r.snapshot_location is null and r.snapshot_status = 'active') then
    ok := false; why := why || 'rv-no-title 被寫入：'||to_jsonb(r)::text||'；';
  end if;
  -- 空字串 title 列：title 仍 NULL（不是 ''），未寫入。
  select * into r from public.user_favorites
  where user_id = '11111111-1111-1111-1111-111111111111' and event_id = 'rv-empty-title';
  if not (r.snapshot_title is null and r.snapshot_star is null) then
    ok := false; why := why || 'rv-empty-title 被寫入：'||to_jsonb(r)::text||'；';
  end if;
  -- 正常列填入（首爾純時間 → exact）。
  select * into r from public.user_favorites
  where user_id = '11111111-1111-1111-1111-111111111111' and event_id = 'rv-ok';
  if not (r.snapshot_title = 'RV正常活動'
    and r.snapshot_timezone = 'Asia/Seoul' and r.snapshot_time_precision = 'exact'
    and r.snapshot_starts_at = '2026-12-20 01:00:00+00'::timestamptz) then
    ok := false; why := why || 'rv-ok 未填入或時區不符：'||to_jsonb(r)::text||'；';
  end if;
  -- time 24:00：存為次日 00:00 KST（2026-12-20 15:00 UTC），exact。
  select * into r from public.user_favorites
  where user_id = '11111111-1111-1111-1111-111111111111' and event_id = 'rv-time24';
  if not (r.snapshot_title = 'T4' and r.snapshot_starts_at = '2026-12-20 15:00:00+00'::timestamptz
    and r.snapshot_timezone = 'Asia/Seoul' and r.snapshot_time_precision = 'exact') then
    ok := false; why := why || 'rv-time24 不符：'||to_jsonb(r)::text||'；';
  end if;
  -- 重跑：filled 歸零（無 title 列不再被重計為 filled），errors 仍為 3。
  select public.backfill_favorite_snapshots_v2(v_events) into v_got2;
  if (v_got2 ->> 'filled')::int <> 0 or (v_got2 ->> 'errors')::int <> 3 then
    ok := false; why := why || '重跑回傳 '||v_got2::text||'（預期 filled=0／errors=3）；';
  end if;
  if ok then
    insert into public.test_results values ('B05-18','PASS','回填 filled 只計 title 成功寫入者（RV-07b 重現）：filled=3（rv-mal-date unparseable＋rv-time24＋rv-ok）／removed='||v_exp_removed||'／errors=3（異常 tags／無 title／空 title 皆計入 error_event_ids）；無 title／空 title 列未寫入（title 仍 NULL、star／location 仍 NULL、狀態未改）；重跑 filled=0、errors=3');
  else
    insert into public.test_results values ('B05-18','FAIL',left(why, 400));
  end if;
exception when others then
  insert into public.test_results values ('B05-18','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- B05-19：使用者逐欄寫入 11 個快照欄位仍全數被拒（RV-01 重現） ----------
\c - tester
do $$
declare
  cols text[] := array['snapshot_title','snapshot_star','snapshot_starts_at','snapshot_date_text','snapshot_location','snapshot_city','snapshot_address','snapshot_source_url','snapshot_tags','snapshot_taken_at','snapshot_status','snapshot_timezone','snapshot_time_precision'];
  vals text[] := array['''RV偽造''','''RV''','''2030-01-01 00:00:00+00''::timestamptz','''RV''','''RV''','''RV''','''RV''','''https://example.invalid/rv''','array[''RV'']','''2030-01-01 00:00:00+00''::timestamptz','''cancelled''','''Asia/Tokyo''','''exact'''];
  i int; blocked int := 0; leaked text := ''; m text; v_title text; v_status text;
begin
  perform set_config('app.current_user', '11111111-1111-1111-1111-111111111111', false);
  perform set_config('app.role', 'authenticated', false);
  for i in 1..array_length(cols, 1) loop
    begin
      execute format('update public.user_favorites set %I = %s where user_id = %L and event_id = %L',
        cols[i], vals[i], '11111111-1111-1111-1111-111111111111', 'ive-aaa-1205');
      insert into public.test_results values ('B05-19','FAIL','使用者改 '||cols[i]||' 竟成功');
      return;
    exception when others then
      m := sqlerrm;
      blocked := blocked + 1;
      if m ~* 'snapshot|user_favorites|trigger|constraint|relation|column' then leaked := leaked || cols[i] || ' '; end if;
    end;
  end loop;
  select snapshot_title, snapshot_status into v_title, v_status from public.user_favorites
  where user_id = '11111111-1111-1111-1111-111111111111' and event_id = 'ive-aaa-1205';
  if blocked = 13 and leaked = '' and v_title = 'AAA 2026 高雄' and v_status = 'active' then
    insert into public.test_results values ('B05-19','PASS','使用者逐欄改 13 個快照欄位全部被拒（RV-01 重現，含 timezone／precision），錯誤訊息無結構資訊，值不變');
  else
    insert into public.test_results values ('B05-19','FAIL','被拒 '||blocked||'/13；訊息洩漏欄位：'||leaked||'；標題='||coalesce(v_title,'NULL')||'／狀態='||coalesce(v_status,'NULL'));
  end if;
exception when others then
  insert into public.test_results values ('B05-19','FAIL','意外錯誤：'||sqlerrm);
end $$;

-- ---------- 統計 ----------
select 'B05 統計' as suite,
  count(*) filter (where status = 'PASS') as pass,
  count(*) filter (where status = 'FAIL') as fail,
  count(*) as total
from public.test_results where test_id like 'B05-%';

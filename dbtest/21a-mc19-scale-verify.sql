-- CHASING V0.2 階段 B — SEC-09 規模檔驗證：21a-mc19-scale-verify.sql
-- 執行於規模檔隔離庫 chasing_sec09_scale：0001–0014 已套用＋21a-setup 規模檔。
-- 記錄 MC-19：回填冪等性及大資料量行為。
-- (a) conversations／user_favorites 各 ≥10,000 列；
-- (b) 回填 v2 首跑：filled=10,000、errors=1（scale-fav-bad 無標題）、
--     filled_exact=10,000；耗時以 clock_timestamp() 量測並記入結果；
-- (c) 重跑：filled=0（removed 列重計——標題仍 NULL，下次可再填；與 B05-08
--     一致。A4 §2.4 第 3 項「removed 皆為 0」與 0012 v1 實作不符，見附錄 A 修正）；
-- (d) 抽查一列：scale-fav-00001 為 exact／Asia/Seoul／UTC 00:30。
-- 注意：本檔以 service_role 執行；資料庫名寫死 chasing_sec09_scale。

\c chasing_sec09_scale service_role

do $$
declare v_posts int; v_convs int; v_favs int;
  v_got jsonb; v_got2 jsonb; v_t0 timestamptz; v_t1 timestamptz; v_ms numeric;
  v_sample record;
begin
  select count(*) into v_posts from public.posts where author_id = '87878787-8787-4878-8878-787878787878';
  select count(*) into v_convs from public.conversations where initiator_id = '86868686-8686-4868-8868-686868686868';
  select count(*) into v_favs from public.user_favorites where user_id = '86868686-8686-4868-8868-686868686868' and snapshot_title is null;
  if v_posts < 10000 or v_convs < 10000 or v_favs < 10001 then
    insert into public.test_results values ('MC-19','FAIL','規模不足：帖子 '||v_posts||'／對話 '||v_convs||'／未回填收藏 '||v_favs||'（預期 ≥10000／≥10000／≥10001）');
    return;
  end if;
  perform set_config('app.role', 'service_role', false);
  v_t0 := clock_timestamp();
  select public.backfill_favorite_snapshots_v2((
    select jsonb_agg(jsonb_build_object(
      'id', 'scale-fav-' || lpad(i::text, 5, '0'),
      'title', '規模活動 ' || i, 'star', 'IVE', 'date', '2026-12-20', 'time', '09:30',
      'location', 'L', 'city', '首爾', 'tags', '["x"]'::jsonb))
    from generate_series(1, 10000) i
  ) || '[{"id":"scale-fav-bad","star":"IVE","date":"2026-12-20","time":"09:30","location":"L","city":"首爾","tags":["x"]}]'::jsonb)
  into v_got;
  v_t1 := clock_timestamp();
  v_ms := round(extract(epoch from (v_t1 - v_t0)) * 1000);
  select * into v_sample from public.user_favorites
  where user_id = '86868686-8686-4868-8868-686868686868' and event_id = 'scale-fav-00001';
  -- 重跑：filled 須為 0；removed 重計（標題仍 NULL 的列）。
  select public.backfill_favorite_snapshots_v2((
    select jsonb_agg(jsonb_build_object(
      'id', 'scale-fav-' || lpad(i::text, 5, '0'),
      'title', '規模活動 ' || i, 'star', 'IVE', 'date', '2026-12-20', 'time', '09:30',
      'location', 'L', 'city', '首爾', 'tags', '["x"]'::jsonb))
    from generate_series(1, 10000) i
  ) || '[{"id":"scale-fav-bad","star":"IVE","date":"2026-12-20","time":"09:30","location":"L","city":"首爾","tags":["x"]}]'::jsonb)
  into v_got2;
  if (v_got ->> 'filled')::int = 10000
    and (v_got ->> 'filled_exact')::int = 10000
    and (v_got ->> 'errors')::int = 1
    and (v_got2 ->> 'filled')::int = 0
    and (v_got2 ->> 'errors')::int = 1
    and v_sample.snapshot_timezone = 'Asia/Seoul'
    and v_sample.snapshot_time_precision = 'exact'
    and v_sample.snapshot_starts_at = '2026-12-20 00:30:00+00'::timestamptz then
    insert into public.test_results values ('MC-19','PASS','回填冪等及大資料量行為正確：10,000 列規模首跑 filled=10,000／filled_exact=10,000／errors=1（單列異常不中斷整批），耗時 '||v_ms||' ms；重跑 filled=0（removed 列重計，與 B05-08 一致）；抽查列 exact／Asia/Seoul／UTC 00:30');
  else
    insert into public.test_results values ('MC-19','FAIL','首跑／重跑回傳 '||v_got::text||'／'||v_got2::text||'；抽查列='||to_jsonb(v_sample)::text);
  end if;
exception when others then
  insert into public.test_results values ('MC-19','FAIL','意外錯誤：'||sqlerrm);
end $$;

select 'MC-19（規模檔庫）統計' as suite,
  count(*) filter (where status = 'PASS') as pass,
  count(*) filter (where status = 'FAIL') as fail,
  count(*) as total
from public.test_results where test_id = 'MC-19';

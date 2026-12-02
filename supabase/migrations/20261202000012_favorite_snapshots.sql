-- ============================================================
-- CHASING V0.2 / V02-SEC-06 階段 B — B05
-- 0012：收藏活動快照（F-17，已批准，見 DECISIONS.md F-17 節）
-- 來源：STAGE-B-PREP.md §2（設計）、D008（收藏保存必要快照）
-- 現況缺口：0002 的 user_favorites 只存 (user_id, event_id)，無快照欄位；
-- 活動從 events.json 移除後，收藏歷史即失去標題／時間／場館等必要資訊。
--
-- 本檔內容：
--   1. user_favorites 新增 snapshot_* 快照欄位（見下方欄位表）。
--   2. 快照不可變守衛（D014 風格，明確拒絕，不靜默還原）：
--      使用者不得改寫任何 snapshot_* 欄位；service_role 只可改
--      snapshot_status，快照內容欄位按「欄位粒度、首次為準」：只有
--      舊值為 NULL 的欄位可填補，已有值的欄位不得覆蓋（單句寫入
--      全部欄位與分多句逐欄寫入皆適用；見下方 (b) 與 F-RV-01 修復註）。
--   3. INSERT 正規化：非 service_role 寫入時，snapshot_taken_at 強制為
--      now()、snapshot_status 強制為 'active'（新收藏的快照一律有效起算，
--      狀態只由同步流程更新）；快照內容欄位照客戶端所傳寫入（內容取自
--      公開的 events.json，且只影響寫入者自己的列）。
--   4. 回填函數 backfill_favorite_snapshots(p_events jsonb)：0012 套用後，
--      由同步流程（A03）以當時 events.json 的 events 陣列呼叫一次，
--      為 0012 前已存在的收藏列補快照；找得到活動者填入，找不到者
--      snapshot_status 記為 'removed'、其餘快照欄位留 NULL。
--      migration 本身讀不到 events.json，故回填不在本檔內自動執行——
--      套用後未回填前，既有列的 snapshot_title 為 NULL，前端須把
--      snapshot_title 為 NULL 的列視為「快照尚未建立」，不得當作已移除。
--   5. 索引：snapshot_status（供狀態查詢／清理用）。
--
-- RLS：不新增政策。快照欄位隨收藏列受既有政策
-- 「favorites 只能讀寫自己的列」（auth.uid() = user_id）保護，
-- 預設僅擁有者可讀；不得新增允許他人讀取快照的政策。
-- 授權：新欄位沿用 0007 對 user_favorites 的表級授權；
-- 回填函數只授權 service_role（見下方 REVOKE／GRANT，沿用 0008）。
--
-- 回填規則（本檔第 4 點函數內實作）：
--   - 只處理 snapshot_title IS NULL 的列（尚未建立快照者）；已有快照
--     的列不動——快照不可變，不以後寫入覆蓋歷史快照。回傳
--     {filled, removed, errors, error_event_ids}；單列解析失敗只計入
--     errors，不中斷整批回填。
--   - 找得到活動且 title 有效：填入快照欄位；snapshot_taken_at 取該列 created_at
--     （收藏當下）；snapshot_status 為 'active'。
--     title 缺失／空白（空字串或全空白）者視為單列解析失敗：不寫入、
--     不計 filled、不改 status，計入 errors（該列保持 snapshot_title
--     為 NULL，下次重跑可再試；重跑 filled 可歸零。見 F-RV-02 修復）。
--   - 找不到活動：snapshot_status = 'removed'，其餘快照欄位留 NULL；
--     snapshot_taken_at 同取 created_at（標示快照建立的嘗試時間）。
--   - snapshot_starts_at 換算：date 為 YYYY-MM-DD 且 time 為純 HH:MM
--     （或 HH:MM:SS）時，以 Asia/Seoul 活動當地時間存入 timestamptz；
--     time 為「未公布」或自由文字（如「紅毯 15:00 · 頒獎禮 17:00」）
--     時一律存 NULL，不得編造時間；snapshot_date_text 永遠保留原文。
--     （註：韓／日活動皆為 UTC+9，Asia/Seoul 換算數值一致；UTC+9 以外
--     場館的純時間換算可能差時區，顯示時以 snapshot_date_text 原文為準，
--     日後同步流程可按場館時區精修。）
--
-- 不存的欄位：desc 全文、guide／route 全文（禁止無限制複製第三方完整
-- 內容）；不存任何其他使用者的個人資料；不存聯絡方式。
--
-- 狀態更新觸發點（定案，見 STAGE-B-PREP.md §2.3／§2.6）：
-- 每小時抓取流程比對 events.json 時更新 snapshot_status（活動消失→
-- removed；官方公告取消→cancelled；時間／場館變更→changed），以
-- service_role 執行，不得由使用者經 Data API 自行改寫。本 migration
-- 只提供欄位與守衛；抓取流程的狀態更新寫入屬 A03 同步流程實作
-- （REMOTE TEST REQUIRED：須真實抓取流程＋遠端驗證）。
-- 多設備同步衝突規則：快照隨收藏列同步，衝突沿用後寫入者勝出，但
-- 快照欄位以首次收藏時的快照為準、不以後寫入覆蓋歷史快照
-- （snapshot_taken_at 最早者勝出）——資料庫層由本檔守衛保證
-- （已有值的快照欄位拒絕改寫，按欄位粒度）；A03 同步流程寫入時亦須遵守，不得以後到
-- 的快照覆蓋已存在的快照（見成果文件待合併文字）。
--
-- 回滾：另立新 migration，以 ALTER TABLE user_favorites DROP COLUMN
-- 各快照欄位＋DROP FUNCTION backfill_favorite_snapshots(jsonb) 還原，
-- 不可直接修改已套用的本檔。回滾不恢復被 DROP 的快照資料（回滾前須
-- 先備份，見 ROLLBACK.md）；回滾後 T-V02-06 回到未通過狀態。
-- ============================================================

-- ------------------------------------------------------------
-- 1. 快照欄位
-- 欄位清單照 STAGE-B-PREP.md §2.2；回填後僅 snapshot_taken_at 與
-- snapshot_status 為 NOT NULL，其餘可空（避免回填失敗）。
-- 既有列套用時：snapshot_taken_at 得預設 now()、snapshot_status 得
-- 預設 'active'，其餘快照欄位為 NULL，待回填函數處理。
-- ------------------------------------------------------------
alter table public.user_favorites
  add column if not exists snapshot_title text,
  add column if not exists snapshot_star text,
  add column if not exists snapshot_starts_at timestamptz,
  add column if not exists snapshot_date_text text,
  add column if not exists snapshot_location text,
  add column if not exists snapshot_city text,
  add column if not exists snapshot_address text,
  add column if not exists snapshot_source_url text,
  add column if not exists snapshot_tags text[],
  add column if not exists snapshot_taken_at timestamptz not null default now(),
  add column if not exists snapshot_status text not null default 'active';

-- 狀態只能是四種之一；非法值在寫入層即被拒（見測試 B05-13）。
alter table public.user_favorites
  add constraint chk_user_favorites_snapshot_status
  check (snapshot_status in ('active', 'cancelled', 'changed', 'removed'));

-- 狀態查詢索引（供抓取流程的狀態更新與清理查詢用）。
create index if not exists idx_user_favorites_snapshot_status
  on public.user_favorites (snapshot_status);

-- ------------------------------------------------------------
-- 2. 快照不可變守衛（D014 風格：明確拒絕，不靜默還原）
-- 規則：
--   (a) 非 service_role：改動任一 snapshot_* 欄位即明確拒絕
--       （只有同步流程／service_role 可更新 snapshot_status，
--       使用者經 Data API 自行改寫一律擋下）。
--   (b) service_role：snapshot_status 隨時可改（同步流程路徑）；
--       其餘 9 個快照內容欄位（title／star／starts_at／date_text／
--       location／city／address／source_url／tags）採「按欄位粒度、
--       首次為準」：只有舊值為 NULL 的欄位可填補新值，已有非 NULL
--       值的欄位不得覆蓋。單句寫入全部欄位（回填函數的做法）與分
--       多句逐欄寫入皆適用；整句 UPDATE 含任一違規欄位即整句拒絕，
--       原值不變。
--       F-RV-01 修復（2026-12-02 第三波）：舊版 (b) 以「本句 UPDATE
--       的 OLD 列 snapshot_title 是否為 NULL」判斷是否為回填路徑，
--       分多句寫入時首句寫入 title 後其餘 9 句全被拒，資料列永久卡
--       在不完整快照（回填只處理 title 為 NULL 的列、守衛又擋後續
--       UPDATE）。改為按欄位粒度判斷後，增量填補與重試皆可進行，
--       「首次快照為準」仍按欄位成立。
--       例外：snapshot_taken_at 不受上述「只填 NULL 欄」限制，
--       service_role 可寫。理由：(1) 它是 NOT NULL 欄位（default
--       now()），舊值永不為 NULL，「只填 NULL 欄」對它無從適用，
--       若凍結它，回填函數（須把它改寫為 created_at）與分句填補
--       皆會被擋；(2) 它是後端 bookkeeping 時間戳，非使用者可見的
--       歷史內容（標題／時間／場館），9 個內容欄位的不變性不受影響；
--       (3) 無狀態的列級守衛無法同時滿足「已建立快照列的 taken_at
--       不可改」與「未建立快照列分句填補 taken_at 可寫」——兩列在寫入
--       當下的狀態無從區分（舊值皆為 INSERT 時的 now()）。使用者寫入
--       taken_at 仍由 (a) 分支全數拒絕。
-- 錯誤訊息用通用繁體中文，不暴露表名／欄位名／結構資訊。
-- 注意：合法的收藏新增／刪除不受影響（本守衛只看 UPDATE 的快照欄位）。
-- ------------------------------------------------------------
create or replace function public.protect_favorite_snapshot()
returns trigger
language plpgsql
as $$
begin
  if current_user <> 'service_role' then
    -- (a) 使用者不得改寫任何快照欄位（含 snapshot_status）。
    if new.snapshot_title is distinct from old.snapshot_title
      or new.snapshot_star is distinct from old.snapshot_star
      or new.snapshot_starts_at is distinct from old.snapshot_starts_at
      or new.snapshot_date_text is distinct from old.snapshot_date_text
      or new.snapshot_location is distinct from old.snapshot_location
      or new.snapshot_city is distinct from old.snapshot_city
      or new.snapshot_address is distinct from old.snapshot_address
      or new.snapshot_source_url is distinct from old.snapshot_source_url
      or new.snapshot_tags is distinct from old.snapshot_tags
      or new.snapshot_taken_at is distinct from old.snapshot_taken_at
      or new.snapshot_status is distinct from old.snapshot_status then
      raise exception '不允許修改此欄位';
    end if;
  else
    -- (b) service_role：snapshot_status 隨時可改；其餘 9 個快照內容欄位
    -- 採「按欄位粒度、首次為準」——只有舊值為 NULL 的欄位可填補新值，
    -- 已有非 NULL 值的欄位不得覆蓋（見上方 F-RV-01 修復註）。
    -- snapshot_taken_at 例外：service_role 可寫（理由見上方註解），
    -- 故不在以下檢查之列；使用者寫入 taken_at 仍由 (a) 分支拒絕。
    if (new.snapshot_title is distinct from old.snapshot_title and old.snapshot_title is not null)
      or (new.snapshot_star is distinct from old.snapshot_star and old.snapshot_star is not null)
      or (new.snapshot_starts_at is distinct from old.snapshot_starts_at and old.snapshot_starts_at is not null)
      or (new.snapshot_date_text is distinct from old.snapshot_date_text and old.snapshot_date_text is not null)
      or (new.snapshot_location is distinct from old.snapshot_location and old.snapshot_location is not null)
      or (new.snapshot_city is distinct from old.snapshot_city and old.snapshot_city is not null)
      or (new.snapshot_address is distinct from old.snapshot_address and old.snapshot_address is not null)
      or (new.snapshot_source_url is distinct from old.snapshot_source_url and old.snapshot_source_url is not null)
      or (new.snapshot_tags is distinct from old.snapshot_tags and old.snapshot_tags is not null) then
      raise exception '不允許修改此欄位';
    end if;
  end if;
  return new;
end;
$$;

create trigger trg_user_favorites_protect_snapshot
  before update on public.user_favorites
  for each row execute function public.protect_favorite_snapshot();

-- ------------------------------------------------------------
-- 3. INSERT 正規化（沿用 0001 F-25 force_created_at_now 的做法）
-- 非 service_role 新增收藏時：snapshot_taken_at 一律以伺服器時間寫入
-- now()（不採信客戶端自帶時間）、snapshot_status 一律為 'active'
-- （新收藏的快照一律有效起算，狀態只由同步流程更新）。
-- 快照內容欄位（title／star／時間／場館／來源／標籤）照客戶端所傳
-- 寫入：內容取自公開的 events.json，且只影響寫入者自己的列，
-- 偽造只影響寫入者自己的顯示，不影響他人。
-- service_role 豁免：回填／管理匯入保留控制權。
-- ------------------------------------------------------------
create or replace function public.force_favorite_snapshot_defaults()
returns trigger
language plpgsql
as $$
begin
  if current_user <> 'service_role' then
    new.snapshot_taken_at := now();
    new.snapshot_status := 'active';
  end if;
  return new;
end;
$$;

create trigger trg_user_favorites_force_snapshot_defaults
  before insert on public.user_favorites
  for each row execute function public.force_favorite_snapshot_defaults();

-- ------------------------------------------------------------
-- 4. 回填函數：為 0012 前已存在的收藏列補快照
-- 呼叫方：同步流程（A03）於 0012 套用後，以當時 events.json 的
-- events 陣列呼叫一次（見本檔檔頭第 4 點）。
-- 權限設計（兩層，沿用 0008 anonymize_user）：
--   (a) 執行權：REVOKE FROM public／anon／authenticated，只 GRANT 給
--       service_role——一般使用者在權限層即被拒（42501）。
--   (b) 函數內守衛：以呼叫者的 JWT role 判斷是否為 service_role
--       （auth.jwt() 仍反映呼叫者的 JWT；SECURITY DEFINER 函數內的
--       current_user 是函數擁有者，不能用 current_user 分辨呼叫者）。
--   函數擁有者必須是 service_role（見下方 OWNER TO）：守衛觸發器以
--   current_user 判斷是否為 service_role；若函數由 postgres 擁有，
--   函數內 current_user = 'postgres'，守衛會擋下回填寫入。
--   本地測試環境 migrations 本就以 service_role 執行，此句為無操作；
--   遠端 Supabase 以 postgres 套用時此句才生效。
-- 冪等：只處理 snapshot_title IS NULL 的列；重複呼叫不覆蓋已有快照，
-- 回傳 filled／removed 皆為 0。
-- ------------------------------------------------------------
create or replace function public.backfill_favorite_snapshots(p_events jsonb)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_filled int := 0;
  v_removed int := 0;
  v_errors int := 0;
  v_error_ids text[] := '{}';
  v_row record;
  v_ev jsonb;
  v_starts_at timestamptz;
begin
  -- (b) 只有 service_role 可以執行收藏快照回填。
  if coalesce((auth.jwt() ->> 'role'), '') <> 'service_role' then
    raise exception '只有 service_role 可以執行收藏快照回填';
  end if;
  -- p_events 須為 events.json 的 events 陣列。
  if p_events is null or jsonb_typeof(p_events) <> 'array' then
    raise exception '回填參數須為活動陣列';
  end if;

  -- 只處理尚未建立快照的列（snapshot_title IS NULL）；已有快照者不動。
  -- 單列解析失敗（如 tags 格式異常）只跳過該列、計入 errors，不讓整批
  -- 回填回滾；該列保持 snapshot_title 為 NULL，下次重跑可再試。
  for v_row in
    select user_id, event_id, created_at
    from public.user_favorites
    where snapshot_title is null
  loop
    begin
    select e into v_ev
    from jsonb_array_elements(p_events) as e
    where e ->> 'id' = v_row.event_id
    limit 1;

    if v_ev is null then
      -- 找不到活動：狀態記為 removed，其餘快照欄位留 NULL；
      -- snapshot_taken_at 取收藏建立時間（收藏當下）。
      update public.user_favorites
      set snapshot_status = 'removed',
          snapshot_taken_at = v_row.created_at
      where user_id = v_row.user_id and event_id = v_row.event_id;
      v_removed := v_removed + 1;
    else
      -- F-RV-02 修復：title 缺失／空白（空字串或全空白）視為單列解析
      -- 失敗——不寫入、不計 filled、不改 status，計入 errors（該列保持
      -- snapshot_title 為 NULL，下次重跑可再試；重跑 filled 可歸零）。
      if nullif(trim(coalesce(v_ev ->> 'title', '')), '') is null then
        v_errors := v_errors + 1;
        v_error_ids := array_append(v_error_ids, v_row.event_id);
      else
      -- 找得到活動且 title 有效：填入快照欄位。時間換算只認純 HH:MM（或 HH:MM:SS），
      -- 以 Asia/Seoul 活動當地時間存入 timestamptz；「未公布」或自由
      -- 文字一律存 NULL，不得編造時間；原文永遠保留在 date_text。
      v_starts_at := null;
      if (v_ev ->> 'date') ~ '^\d{4}-\d{2}-\d{2}$'
        and (v_ev ->> 'time') ~ '^\d{1,2}:\d{2}(:\d{2})?$' then
        v_starts_at := ((v_ev ->> 'date') || ' ' || (v_ev ->> 'time'))::timestamp
                       at time zone 'Asia/Seoul';
      end if;
      update public.user_favorites
      set snapshot_title = v_ev ->> 'title',
          snapshot_star = v_ev ->> 'star',
          snapshot_starts_at = v_starts_at,
          snapshot_date_text = nullif(trim(concat_ws(' ', v_ev ->> 'date', v_ev ->> 'time')), ''),
          snapshot_location = v_ev ->> 'location',
          snapshot_city = v_ev ->> 'city',
          snapshot_address = v_ev ->> 'address',
          snapshot_source_url = v_ev ->> 'ticket_url',
          snapshot_tags = (select array_agg(x) from jsonb_array_elements_text(v_ev -> 'tags') as x),
          snapshot_taken_at = v_row.created_at,
          snapshot_status = 'active'
      where user_id = v_row.user_id and event_id = v_row.event_id;
      v_filled := v_filled + 1;
      end if;
    end if;
    exception when others then
      v_errors := v_errors + 1;
      v_error_ids := array_append(v_error_ids, v_row.event_id);
    end;
  end loop;

  return jsonb_build_object('filled', v_filled, 'removed', v_removed,
                             'errors', v_errors, 'error_event_ids', to_jsonb(v_error_ids));
end;
$$;

-- 函數擁有者必須是 service_role（理由見上方權限設計說明）。
alter function public.backfill_favorite_snapshots(jsonb) owner to service_role;

-- 執行權：只准 service_role（0007 的預設授權會自動放行 anon／
-- authenticated，此處立即收回）。
revoke execute on function public.backfill_favorite_snapshots(jsonb) from public, anon, authenticated;
grant execute on function public.backfill_favorite_snapshots(jsonb) to service_role;

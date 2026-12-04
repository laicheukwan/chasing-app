-- ============================================================
-- CHASING V0.2 / V02-SEC-09
-- 0014：service_role 統一判斷＋standalone 上限＋活動重新關聯版本化
--   ＋收藏快照時間解析＋UTC 日邊界顯式錨定
-- 檔名時間戳：20261202000014（單一檔案整合任務 1／2／3／5 的 DB 修復）
-- 基線：分支 v0.2-accounts-sync，HEAD 0a3b82c9，工程基線 0b92fa7a。
-- 凍結：migration 0001–0013 一律不動；本檔只以 CREATE OR REPLACE
--   覆寫函數本體、新增物件、加欄位，不編輯舊檔。
--
-- 範圍（五份設計文件，皆已讀）：
--   任務 1（sec09/01）：統一 helper is_service_role()，取代散落的
--     session_user／current_user 豁免判斷；audit_log 加 actor_role／
--     detail；conversations 加 created_by_role；cleanup_audit_logs
--     API 路徑修復；0001／0003／0011／0013 關於 session_user 的
--     錯誤註解前提（「恆為真實呼叫者」）只在直連成立，API 路徑以
--     is_service_role() 為準（本檔檔頭載明，不改舊檔）。
--   任務 2（sec09/02）：standalone 每對每日上限 K＝2（待 PM 批准，
--     見 D-PEND-01）；活動重新關聯版本化（直接改寫禁令
--     [F14_CTX_RELINK]、唯一入口 relink_post_event()、過渡別名表
--     event_context_aliases、守衛計數以 canonical 等價鍵集合歸併）；
--     永久 Event UUID 雙層身份過渡落地（context_key 繼續由 slug 派生，
--     不由 UUID 派生）；唯讀視圖 v_context_key_audit。
--   任務 3（sec09/03）：三欄保留（原文＋來源時區＋UTC）＋
--     snapshot_time_precision 枚舉、CHECK「無時區不換算」、場館時區表
--     venue_timezones、解析器 parse_snapshot_time、回填 v2（舊函數凍結
--     標記棄用，不刪除、不停用——停用須協調員批准，見 D-PEND-05）；
--     既有快照不得以猜測值覆寫，legacy 值僅標示 assumed_kst；
--     A03 Edge Function sync-favorite-snapshots 為另立任務，本輪不建。
--   任務 5（sec09/05）：四函數日邊界改為雙重 AT TIME ZONE 'UTC'；
--     「每日」維持 UTC，不得改 KST 日。
--   任務 4（sec09/04）：兩道閘門 MC-23（D06／D11 範圍靜態檢查，
--     第 0 輪）與 MC-15（posts.event_id 稽核查詢），任一失敗即全輪停止；
--     附錄 A 實例化核對表見 dbtest/stage-b/sec09/appendix-a-checklist.md。
--
-- D11 暫緩項（HQ-PM-D11 未批准，本檔不做）：
--   不決定 evt 前綴三選一；不改 context_key 前綴／派生規則
--   （'evt:'／'standalone:' 維持 0013 原樣）；不引入結構化情境欄位；
--   不建活動註冊表（known_events、存在性檢查、FK、來源同步）；
--   不把 evt-<slug> 寫入 posts.event_id；不加 Event UUID 欄位。
--
-- 待決策項（列為待決策，不得自行定案；實作以設計建議值為準，見各 D-PEND）：
--   D-PEND-01（A2 P-01）：standalone 上限 K 值，設計建議 K＝2。
--   D-PEND-02（A2 P-02）：B07-14o 預期翻轉（改寫後同日新申請改拒）。
--   D-PEND-03（A2 P-03）：過渡別名表 0014 內建（退路：禁止改寫＋全部延後）。
--   D-PEND-04（A2 P-05）：新錯誤前綴 [F14_CTX_STANDALONE_DAILY]／
--     [F14_CTX_RELINK]（DB 側；用戶文案由 UI V2 契約另定，D-5）。
--   D-PEND-05（A3 D-02）：舊回填函數 backfill_favorite_snapshots
--     是否停用（本檔不 REVOKE，僅標記棄用）。
--   D-PEND-06（A3 D-04）：24:00 接受為次日 00:00（沿用 B05-18 已斷言行為）。
--   D-PEND-07（A3 D-05）：區間時間是否可存起點（本檔：NULL＋unparseable）。
--   D-PEND-08（A3 D-06）：（CST）未來是否可憑城市消歧（本檔：NULL＋
--     unparseable，不得僅憑縮寫換算）。
--   D-PEND-09（A3 D-01）：DECISIONS.md F-17 與 STAGE-B-PREP.md §2.6
--     的「純 HH:MM 以 Asia/Seoul 轉換」決策文字須更新（本檔不可自行改
--     決策文件，實作以本設計為準）。
--   D-PEND-10（A3 D-03）：CHECK 約束中 client_supplied 的 timezone
--     例外（本檔允許 client_supplied 時 timezone 為 NULL）。
--   D-PEND-11（A1 §5.5）：第二階段硬化（Pattern C 10 處 current_user
--     改為 helper）須協調員另行確認，本檔不做。
--   D-PEND-12（A1 §8.2）：conversations.created_by_role 新欄位（結構變更）。
--   D-PEND-13（A3 §7.3）：窄幅修正機制（correct_legacy_snapshot_times）
--     須協調員批准，本檔不建；退回「僅標示、不修正數值」方案
--     （mark_legacy_snapshot_times 只標示，不改數值）。
--   D-PEND-14（A5 §5 D-1）：「每日」維持 UTC 日或改 KST 日（本檔維持 UTC）。
--   D-PEND-15（A3 D-07）：assumed_kst 列的顯示附註文案由 PM 定。
--   D-PEND-16（A1 §8.2）：C6-5 跨系統對帳（InstaBox）須 PM 聯合確認。
--   D-PEND-17（A2 P-04）：data/event-identity.json 過渡簽發另立任務。
--   D-PEND-18（A2 P-06）：14x「無對話帖子可直接改寫」保留（初次連結路徑）。
--
-- 設計修正（實作時發現設計草稿與既有實作衝突，已修正並記錄）：
--   D-CORR-01（A2 §3.5 改動 1 修正）：草稿要求 post_id／initiator_id／
--     owner_id 改動「含 service_role 一律拒絕」，但 0008 L300–305 與
--     0009 L529 的 anonymize_user 須把被刪帳號一方置 NULL（全庫 grep
--     證實）。本檔只拒絕「改為非 NULL 新值」的改寫；置 NULL（匿名化）
--     允許。post_id 無匿名化用途，一律拒絕。S0 回歸為證。
--   D-CORR-02（A2 §3.4.2 身份檢查）：草稿用 session_user 判斷
--     relink_post_event() 呼叫者；依 A1 §5.1「統一判斷、單一來源」原則，
--     本檔改用 public.is_service_role()（覆蓋直連＋API＋DEFINER）。
--   D-CORR-03（A3 §8.1 B05-18）：草稿稱其餘 errors 案例「皆為 NULL／
--     未寫入」，但新解析器為全函數（非法日期回傳 unparseable，不拋錯），
--     故 rv-mal-date 改為 filled（unparseable），B05-18 計數改為
--     filled=3／errors=3（原 2／4）。此為 P-01 全函數規則的直接後果。
--   D-CORR-04（A3 §8.1 B05-02）：INSERT 路徑不解析時間，故「未公布」
--     列的 precision 不由伺服器推導；B05-02 改為客戶端自帶
--     precision='time_unknown' 後斷言原值寫入（伺服器推導屬 A03）。
--   D-CORR-05（A3 §7.2 標示更新）：legacy 標示須經守衛（postgres 直連
--     會被 helper 拒絕——JWT 非 service_role、session_user 非 service_role），
--     故以 SECURITY DEFINER 函數
--     mark_legacy_snapshot_times()（owner service_role）執行一次，
--     不以裸 UPDATE 寫入。該函數只標示、不改數值，冪等。
--   D-CORR-06（A2 §3.4.2 別名衝突）：草稿 ON CONFLICT DO NOTHING；
--     本檔保留，但成環檢查前置（解析新值若回指舊值即拒絕），
--     見 relink_post_event() 內註解。
--   D-REV-SEC09-01（2026-12-04 獨立審查 P2，設計缺口）：舊值本身已是
--     別名時再次 relink，(舊→新) 列因 PK 衝突被 DO NOTHING 丟棄，且未寫
--     A2 §3.4.1 要求的 (舊 canonical → 新 canonical) 列，跨帖限額拆分
--     重現。修復：寫入前先解析舊值 canonical，另寫 (舊 canonical →
--     新 canonical) 列；原 (舊→新) 列保留不動。另經探針實證（見
--     relink_post_event() 內註解）：被 relink 的帖子本身無對話時，
--     (舊→新) 列根本不會嘗試寫入（v_has_conv 門檻），故 canonical 列
--     不以本帖有無對話為條件——別名表是全域等價關係，不是單帖歷史。
--   D-CORR-07（A1 §5.2 helper 修正，2026-12-04 standard 輪實測）：
--     初版三分支的 (a) current_role 在 SECURITY DEFINER 守衛內恆為真
--     （current_role＝current_user，DEFINER 內切換為擁有者 service_role；
--     初版註解稱「不受 DEFINER 影響」為誤讀），致全部日限額／情境守衛
--     豁免（B07-14a 等 28 項基線 FAIL、created_by_role 全標 service_role）。
--     改為 R02 雙條件（JWT role 或 session_user）；(a) 在生產路徑與
--     (b)＋(c) 完全重疊、無損失。SR-LOCAL-02 純 (a) 案例改預期 FALSE；
--     SR-LOCAL-01 四值探針仍為實證紀錄（helper 不再讀 current_role）。
--
-- D-3 取捨（登記，不改變）：未連結帖子 fallback 放行不動（D-3 已批准），
--   只以 K＝2 封頂重發倍增；同一對仍可就同一內容建 2 條 standalone
--   對話／日（20 條訊息），根治須內容層偵測（V0.3）或修訂 D-3。
--
-- 套用順序：本檔須在 0001–0013 之後套用；單一交易，不得分段；
--   helper is_service_role() 置於所有守衛替換之前。
-- 回滾：以前向修復 migration 處理，不得 DROP 後重跑舊檔（見 sec09/04 §5）。
-- ============================================================

-- ============================================================
-- 任務 1（A1 §5.2）：統一 helper is_service_role()
-- 角色判斷（R02 雙條件，見 D-CORR-07；不讀 current_role）：
--   (b) coalesce((auth.jwt() ->> 'role'), '') = 'service_role'——
--       主證據，與 0008／0009／0010／0012 既有寫法一致。覆蓋 API 路徑
--       （PostgREST 以 service_role JWT 時必 SET ROLE service_role，
--       JWT role 亦為 service_role）；直連時無 JWT → ''，不生效。
--       不用 auth.role()：生產 auth schema 有此函數，但本地 stub 沒有。
--   (c) session_user = 'service_role'——直連相容分支。覆蓋直連 SQL
--       （含遷移本身以 psql -U service_role 呼叫 mark_legacy；含本地
--       測試 harness 全程 psql -U service_role）。經 API 時恆為
--       'authenticator'，不生效、無害。
-- 為何不用 (a) current_role：全部守衛皆為 SECURITY DEFINER（owner
--   service_role）；PostgreSQL 的 current_role（＝current_user）在 DEFINER
--   函數內切換為擁有者，故守衛內 (a) 恆為真、會豁免全部限額檢查（實測：
--   0014 初版三分支致 B07-14a 等 28 項基線 FAIL，見 dbtest/stage-b/sec09/
--   內 standard 輪紀錄）。且 (a) 在全部生產路徑上與 (b)＋(c) 完全重疊：
--   PostgREST 以 service_role JWT 時 (b) 已為真；直接連線時 (c) 已為真。
--   退回 R02 雙條件（A1 預設 fallback）。SR-LOCAL-01 的四值探針仍成立
--   （API 模擬下 current_role 確為 service_role），但 helper 不再讀它；
--   SR-LOCAL-02 的純 (a) 案例（authenticator＋SET ROLE＋JWT authenticated）
--   改為預期 FALSE（該組合在生產不會出現——PostgREST 只依 JWT 設角色）。
-- 偽造分析：兩分支皆不可由 API 使用者偽造——(b) JWT 由 GoTrue 簽發、
--   PostgREST 驗證後才寫入 request.jwt.claims GUC；(c) 須 DB 層
--   service_role 登入權限。直接 SQL 使用者本就擁有全部資料權限，
--   不構成新增攻擊面。
-- 函數形態：普通 SQL 函數（STABLE），不須 SECURITY DEFINER——兩個判斷
--   來源皆不受 DEFINER 影響（JWT 為 session 設定、session_user 為認證
--   身份）；普通函數亦使 R-85（SECURITY DEFINER 計數）不因本 helper 而變。
--   search_path 鎖定 public。
-- ============================================================
create or replace function public.is_service_role()
returns boolean
language sql
stable
set search_path = public
as $$
  select coalesce((auth.jwt() ->> 'role'), '') = 'service_role'
      or session_user = 'service_role';
$$;

-- 授權：0007 的 alter default privileges 已覆蓋未來新建函數的 EXECUTE
-- 授權；此處顯式授權一次，防預設授權日後被改。
grant execute on function public.is_service_role() to anon, authenticated, service_role;

-- ============================================================
-- 任務 1（A1 §5.4.1）：audit_log 加 actor_role＋detail 欄位
-- 角色標記：寫入當下的呼叫角色。守衛自寫列填 'service_role'；呼叫方補寫列
-- 由呼叫方填寫（Edge Function 填 'service_role'，管理員填 'admin'）。
-- 結構化附註：原因、來源、舊值／新值等。守衛自寫列只填固定鍵（via／role），
-- 不含使用者輸入。注意：0009 的 trg_audit_log_no_contact 只掃描
-- action／target_type 自由文字欄位，不掃描 detail（已核對 0009 L369–414），
-- 故守衛寫入固定鍵不受影響；呼叫方寫入的 reason 須遵守同一
-- 「不得含聯絡方式／UUID」規則（見 A1 §7 R-SR-06）。
-- ============================================================
alter table public.audit_log
  add column if not exists actor_role text;

alter table public.audit_log
  add constraint chk_audit_log_actor_role
  check (actor_role is null or actor_role in ('service_role', 'authenticated', 'anon', 'postgres', 'admin'));

alter table public.audit_log
  add column if not exists detail jsonb;

create index if not exists idx_audit_log_actor_role
  on public.audit_log (actor_role, created_at);
create index if not exists idx_audit_log_action_created
  on public.audit_log (action, created_at);

-- ============================================================
-- 任務 1（A1 §5.4.3）：conversations 加 created_by_role 標記
-- 角色標記欄位：建立當下的呼叫角色。預設 'authenticated'（一般使用者路徑）；
-- 守衛在 INSERT 分支豁免時改寫為 'service_role'（與 context_key 派生同一位置）。
-- 凍結：UPDATE 分支任何角色皆不得改動（連 service_role 亦不得改；forensic 標記）。
-- 回填：生產庫遠端尚未套用 0001–0013、尚無對話列，預設值即正確，無須回填；
-- 若 0014 日後套用在已有對話列的庫上，須先以 audit_log 對照回填
-- service_role 建立的列，再收緊（部署前置檢查）。
-- N1 策略（sec09/04 §2.3）：NOT NULL＋常量預設值，一次成功。
-- ============================================================
alter table public.conversations
  add column if not exists created_by_role text not null default 'authenticated';

alter table public.conversations
  add constraint chk_conversations_created_by_role
  check (created_by_role in ('authenticated', 'anon', 'service_role'));

-- ============================================================
-- 任務 1（A1 §5.3 項目 5）：0001 guard_avatar_path() 判斷替換
-- 原判斷 session_user = 'service_role'（0001 L109）改為 helper。
-- 其餘邏輯一字不動。0001 檔頭 L98–L100「session_user 恆為真實呼叫者」
-- 的註解前提只在直連成立，API 路徑以 is_service_role() 為準（見本檔檔頭）。
-- ============================================================
create or replace function public.guard_avatar_path()
returns trigger
language plpgsql
as $$
begin
  -- service_role 豁免（管理流程／匿名化）。判斷改用統一 helper：
  -- 原 session_user 判斷經 PostgREST 時恆為 'authenticator' 而靜默失效
  -- （A1 §3.1）；helper 同時覆蓋直連＋API＋DEFINER 三種情境。
  if public.is_service_role() then
    return new;
  end if;
  if new.avatar_path is null then
    return new;
  end if;
  if auth.uid() is null then
    raise exception '未登入時不允許設定頭像路徑';
  end if;
  if char_length(new.avatar_path) > 1024 then
    raise exception '頭像路徑過長（上限 1024 字元）';
  end if;
  if new.avatar_path not like 'avatars/' || auth.uid()::text || '/_%'
    or new.avatar_path like '%/../%'
    or new.avatar_path like '%/..'
    or new.avatar_path like '../%' then
    raise exception '頭像路徑必須位於自己的 avatars 資料夾';
  end if;
  return new;
end;
$$;

-- ============================================================
-- 任務 1＋任務 5（A1 §5.3 項目 3／A5 §2.1）：guard_post_daily_limit()
-- 兩處改動：(a) session_user 豁免改為 helper；(b) 日邊界改為雙重
-- AT TIME ZONE 'UTC' 顯式錨定（A5 方案 A；「每日」維持 UTC，不得改 KST 日）。
-- 上限數字 35、建議鎖 20261214、其餘邏輯一字不動。
-- 為何必須是雙重 AT TIME ZONE：now() AT TIME ZONE 'UTC' 得 timestamp
-- （UTC 牆鐘）；date_trunc('day', …) 得 UTC 午夜的 timestamp；若直接拿它
-- 與 timestamptz 比較，PostgreSQL 會按 session 時區解讀該 timestamp，
-- 依賴又回來了。外層再 AT TIME ZONE 'UTC' 才把它還原為「UTC 午夜這一瞬間」
-- 的 timestamptz，比較自此與 session 時區無關。單次 AT TIME ZONE 是錯誤寫法。
-- ============================================================
create or replace function public.guard_post_daily_limit()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_count integer;
  -- UTC 日邊界（SEC-09 A5 方案 A，顯式錨定，不依賴 session 時區）。
  v_utc_day_start timestamptz := (date_trunc('day', now() AT TIME ZONE 'UTC') AT TIME ZONE 'UTC');
begin
  if public.is_service_role() then
    return new;
  end if;
  perform pg_advisory_xact_lock(20261214, hashtext(new.author_id::text));
  select count(*) into v_count
  from public.posts
  where author_id = new.author_id
    and created_at >= v_utc_day_start;
  if v_count >= 35 then
    raise exception '每人每日最多建立 35 則帖子';
  end if;
  return new;
end;
$$;

-- ============================================================
-- 任務 1＋任務 5（A1 §5.3 項目 3／A5 §2.1）：guard_conversation_daily_limit()
-- 同上：豁免改 helper、日邊界改雙重 AT TIME ZONE 'UTC'；上限 15 不動。
-- ============================================================
create or replace function public.guard_conversation_daily_limit()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_count integer;
  -- UTC 日邊界（SEC-09 A5 方案 A，顯式錨定，不依賴 session 時區）。
  v_utc_day_start timestamptz := (date_trunc('day', now() AT TIME ZONE 'UTC') AT TIME ZONE 'UTC');
begin
  if public.is_service_role() then
    return new;
  end if;
  perform pg_advisory_xact_lock(20261214, hashtext(new.initiator_id::text));
  select count(*) into v_count
  from public.conversations
  where initiator_id = new.initiator_id
    and created_at >= v_utc_day_start;
  if v_count >= 15 then
    raise exception '每人每日最多建立 15 條對話';
  end if;
  return new;
end;
$$;

-- ============================================================
-- 任務 1＋任務 5（A1 §5.3 項目 4／A5 §2.1）：guard_report_daily_limit()
-- 同上：豁免改 helper、日邊界改雙重 AT TIME ZONE 'UTC'；上限 10 不動。
-- ============================================================
create or replace function public.guard_report_daily_limit()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_count integer;
  -- UTC 日邊界（SEC-09 A5 方案 A，顯式錨定，不依賴 session 時區）。
  v_utc_day_start timestamptz := (date_trunc('day', now() AT TIME ZONE 'UTC') AT TIME ZONE 'UTC');
begin
  if public.is_service_role() then
    return new;
  end if;
  perform pg_advisory_xact_lock(20261214, hashtext(new.reporter_id::text));
  select count(*) into v_count
  from public.reports
  where reporter_id = new.reporter_id
    and created_at >= v_utc_day_start;
  if v_count >= 10 then
    raise exception '每人每日最多建立 10 則舉報';
  end if;
  return new;
end;
$$;

-- ============================================================
-- 任務 1（A1 §5.3 項目 6）：0011 cleanup_audit_logs() 授權修復
-- 原判斷 session_user not in ('postgres', 'service_role') 經 API 時恆為
-- 'authenticator'，service_role 經 RPC 呼叫會被拒絕（A1 §3.1 最嚴重一處：
-- 預期呼叫者 Edge Function 被擋下，90 天保留自動清理入口實際不可用）。
-- 改為：is_service_role() 分支＋保留 postgres 直連分支＋保留管理員分支，
-- 其餘邏輯（參數防呆、SHARE 鎖、摘要、dry-run、筆數核對、執行紀錄、
-- retention_cleanup 摘要列）一字不動。
-- ============================================================
create or replace function public.cleanup_audit_logs(
  p_dry_run boolean default true,
  p_retention_days integer default 90,
  p_as_of timestamptz default now()
)
returns table (
  action text,
  to_delete bigint,
  exceptions_retained bigint,
  oldest_created_at timestamptz,
  newest_created_at timestamptz
)
language plpgsql
security definer
set search_path = public
as $$
declare
  v_cutoff timestamptz;
  v_summary jsonb;
  v_expected_total bigint := 0;
  v_actual_deleted bigint := 0;
  v_exceptions_total bigint := 0;
  v_run_id uuid;
begin
  -- 參數防呆：保留天數須在合理範圍內，避免手誤傳 0 或負數造成誤刪。
  if p_retention_days < 1 or p_retention_days > 3650 then
    raise exception '保留天數須介於 1～3650 天之間（收到 % 天）', p_retention_days;
  end if;

  -- 呼叫者授權：只有 postgres／service_role／管理員可以執行清理。
  -- service_role 判斷改用統一 helper（原 session_user 判斷經 API 時恆為
  -- 'authenticator'，Edge Function 經 RPC 呼叫會被誤拒；見 A1 §3.1）。
  -- postgres 直連分支與管理員（is_admin）分支保留不動。
  if not public.is_service_role()
    and session_user <> 'postgres'
    and not public.is_admin() then
    raise exception '只有管理員或服務角色可以執行安全日誌清理';
  end if;

  -- F-RV-03：先鎖 retention_exceptions（SHARE MODE），再算摘要。
  lock table public.retention_exceptions in share mode;

  v_cutoff := p_as_of - make_interval(days => p_retention_days);

  select jsonb_object_agg(
           s.action,
           jsonb_build_object(
             'to_delete', s.to_delete,
             'exceptions_retained', s.exceptions_retained,
             'oldest_created_at', s.oldest_created_at,
             'newest_created_at', s.newest_created_at))
    into v_summary
    from (
      select a.action,
             count(*) filter (where not public.has_valid_retention_exception(a.id, p_as_of))::bigint as to_delete,
             count(*) filter (where public.has_valid_retention_exception(a.id, p_as_of))::bigint as exceptions_retained,
             min(a.created_at) filter (where not public.has_valid_retention_exception(a.id, p_as_of)) as oldest_created_at,
             max(a.created_at) filter (where not public.has_valid_retention_exception(a.id, p_as_of)) as newest_created_at
        from public.audit_log a
       where a.created_at < v_cutoff
       group by a.action
    ) s;

  v_summary := coalesce(v_summary, '{}'::jsonb);
  select coalesce(sum((v->>'to_delete')::bigint), 0),
         coalesce(sum((v->>'exceptions_retained')::bigint), 0)
    into v_expected_total, v_exceptions_total
    from jsonb_each(v_summary) as kv(k, v);

  if p_dry_run then
    return query
    select kv.k,
           (kv.v->>'to_delete')::bigint,
           (kv.v->>'exceptions_retained')::bigint,
           (kv.v->>'oldest_created_at')::timestamptz,
           (kv.v->>'newest_created_at')::timestamptz
      from jsonb_each(v_summary) as kv(k, v)
     order by kv.k;
    return;
  end if;

  delete from public.audit_log a
   where a.created_at < v_cutoff
     and not public.has_valid_retention_exception(a.id, p_as_of);
  get diagnostics v_actual_deleted = row_count;

  if v_actual_deleted <> v_expected_total then
    raise exception '清理筆數與 dry-run 摘要不一致（預期 % 筆、實際刪除 % 筆），期間範圍可能被並行改動，已回滾，請重新 dry-run 後再執行', v_expected_total, v_actual_deleted;
  end if;

  insert into public.retention_cleanup_runs
    (dry_run, retention_days, cutoff, deleted_total, deleted_by_action, exceptions_retained, executed_by)
  values
    (false, p_retention_days, v_cutoff, v_actual_deleted,
     (select coalesce(jsonb_object_agg(k, (v->>'to_delete')::bigint), '{}'::jsonb)
        from jsonb_each(v_summary) as kv(k, v)),
     v_exceptions_total, auth.uid())
  returning id into v_run_id;

  insert into public.audit_log (actor_id, action, target_type, target_id)
  values (auth.uid(), 'retention_cleanup', 'retention_cleanup_run', v_run_id);

  return query
  select kv.k,
         (kv.v->>'to_delete')::bigint,
         (kv.v->>'exceptions_retained')::bigint,
         (kv.v->>'oldest_created_at')::timestamptz,
         (kv.v->>'newest_created_at')::timestamptz
    from jsonb_each(v_summary) as kv(k, v)
   order by kv.k;
  return;
end;
$$;

-- ============================================================
-- 任務 2（A2 §3.4.1）：過渡別名表 event_context_aliases
-- 僅供 F-14 額度歸併，不是 Registry：只有兩欄身份對照＋原因，不存活動
-- 元數據（標題、時間、場館、藝人、來源），不做存在性檢查，不同步
-- events.json。Registry 落地時全量匯入 Registry 的 legacy／alias 映射後
-- 即可退役（由屆時的遷移任務決定，不屬 0014）。
-- 寫入路徑唯一：只有 relink_post_event() 可 INSERT。UPDATE／DELETE 由
-- 下方觸發器一律拒絕（append-only；canonical 本身日後被合併時，改為新增
-- 一列「舊 canonical → 新 canonical」，不改舊列）。
-- RLS：啟用、無任何政策（預設拒絕）；service_role 繞過 RLS。
-- 授權：顯式收回 0007 預設授權給 anon／authenticated 的權限（A4 R-COMP-14），
-- 只留 service_role。
-- ============================================================
create table if not exists public.event_context_aliases (
  alias_event_id     text not null primary key,
  canonical_event_id text not null,
  reason             text not null,
  created_at         timestamptz not null default now(),
  check (alias_event_id <> canonical_event_id)
);
create index if not exists idx_event_context_aliases_canonical
  on public.event_context_aliases (canonical_event_id);
alter table public.event_context_aliases enable row level security;
revoke all on public.event_context_aliases from anon, authenticated;
grant select, insert, update, delete on public.event_context_aliases to service_role;

-- 別名解析：追鏈最多 10 跳；成環或超深即拋錯（fail-closed，拒絕新建對話，
-- 不預設放行）。普通函數（STABLE），不計入 R-85。
create or replace function public.resolve_event_canonical(p_event_id text)
returns text
language plpgsql
stable
set search_path = public
as $$
declare
  v_current text := p_event_id;
  v_next text;
  v_seen text[] := '{}';
  i int := 0;
begin
  if v_current is null then return null; end if;
  loop
    if v_current = any(v_seen) then
      raise exception '活動別名成環，無法解析：%', p_event_id;
    end if;
    v_seen := v_seen || v_current;
    select canonical_event_id into v_next
      from public.event_context_aliases where alias_event_id = v_current;
    if not found or v_next is null then return v_current; end if;
    v_current := v_next; i := i + 1;
    if i > 10 then raise exception '活動別名鏈過深，無法解析：%', p_event_id; end if;
  end loop;
end;
$$;

-- 等價鍵集合：canonical 本身＋全部（傳遞）指向它的別名，轉為 context_key 陣列。
-- 普通函數（STABLE），不計入 R-85。
create or replace function public.context_keys_for_canonical(p_canonical text)
returns text[]
language sql
stable
set search_path = public
as $$
  with recursive eq(x) as (
    select p_canonical
    union
    select a.alias_event_id from public.event_context_aliases a join eq on a.canonical_event_id = eq.x
  )
  select array_agg('evt:' || x) from eq;
$$;

-- 別名表守衛：append-only＋INSERT 稽核。普通函數，不計入 R-85。
-- INSERT 時守衛本身寫一列 audit_log（action 含舊→新身份與原因；target_id
-- 取 NULL——audit_log.target_id 為 uuid，別名表主鍵為 text，身份寫入
-- action 文字；若屆時 audit_log 有 target 欄位擴充，再行調整）。
-- UPDATE／DELETE 一律拒絕。
create or replace function public.guard_event_context_aliases()
returns trigger
language plpgsql
set search_path = public
as $$
begin
  if tg_op = 'INSERT' then
    insert into public.audit_log (actor_id, action, target_type, target_id, actor_role) values (
      auth.uid(),
      'event.alias.created: ' || new.alias_event_id || ' -> ' || new.canonical_event_id
        || ' | reason: ' || new.reason, 'event_context_aliases', null, 'service_role');
    return new;
  end if;
  raise exception '活動別名一經建立不得修改或刪除';
end;
$$;

create trigger trg_event_context_aliases_guard
  before insert or update or delete on public.event_context_aliases
  for each row execute function public.guard_event_context_aliases();

-- ============================================================
-- 任務 2（A2 §3.4.2）：版本化程序 relink_post_event()
-- 活動重新關聯的唯一入口。SECURITY DEFINER（計入 R-85，17→20 之一），
-- search_path 鎖定；owner service_role（沿用 0012 模式：函數內
-- current_user 須為 service_role，否則守衛擋寫入）。
-- 身份檢查：依 A1 §5.1「統一判斷、單一來源」改用 is_service_role()
-- （D-CORR-02；A2 草稿的 session_user 寫法經 API 會靜默失效）。
-- 流程：帖子鎖 20261218 → 讀舊值（冪等返回）→ 原因必填 → 有對話且舊值
-- 非 NULL 且新值非 NULL 時寫別名列（斷開連結 evt→NULL 不寫別名列，
-- canonical_event_id 為 NOT NULL）→ 設交易級標記 → UPDATE posts
-- （觸發取代後的 guard_post_event_link，守衛見標記即放行並寫稽核列）。
-- 成環檢查（D-CORR-06）：寫入別名前先解析新值；若新值沿鏈回指舊值，
-- 即拒絕（fail-closed）。已有別名列時 ON CONFLICT DO NOTHING（append-only，
-- 不覆寫；舊 canonical 日後被合併時另寫新列）。
-- 二次 relink 補寫（D-REV-SEC09-01）：舊值本身已是別名時，(舊→新) 列
-- 因 PK 衝突被 DO NOTHING 丟棄，故另寫 (舊 canonical → 新 canonical) 列，
-- 使舊別名鏈整條跟上新 canonical。探針實證（審查員探針
-- /tmp/review-alias-probe.sql，逐字重跑於隔離庫）：C2 與 C1 同對同情境
-- 同日，建 C2 時即被未結束檢查拒絕，故 P2 在 relink 時根本沒有對話；
-- (舊→新) 列是被 v_has_conv 門檻跳過、而非被 PK 衝突丟棄——審查報告
-- §6 的機制描述不準確，但缺失 (舊 canonical → 新 canonical) 列、
-- 跨帖限額拆分重現的結論屬實。故 canonical 列不以本帖有無對話為條件；
-- 舊值非別名時此列即 (舊→新)，不重複寫；新舊 canonical 相同（同一
-- 家族內改寫）時跳過，防 CHECK 違反。成環仍不可能：新 canonical 若沿
-- 鏈回到舊家族，其終點即舊 canonical，恰為跳過條件。
-- 註：標記是程序護欄、不是安全邊界（service_role 本可自行設標記；
-- 但任何路徑的改寫皆由守衛寫稽核列，靜默改寫不存在）。
-- ============================================================
create or replace function public.relink_post_event(
  p_post_id uuid, p_new_event_id text, p_reason text)
returns text
language plpgsql
security definer
set search_path = public
as $$
declare
  v_old text;
  v_has_conv boolean;
  v_new_canonical text;
  v_old_canonical text;
begin
  if not public.is_service_role() then
    raise exception '只有 service_role 可以重新關聯活動';
  end if;
  if p_reason is null or btrim(p_reason) = '' then
    raise exception '重新關聯須填寫原因';
  end if;
  perform pg_advisory_xact_lock(20261218, hashtext(p_post_id::text));
  select event_id into v_old from public.posts where id = p_post_id;
  if not found then raise exception '找不到對應帖子'; end if;
  if v_old is not distinct from p_new_event_id then return p_new_event_id; end if;
  -- 成環檢查：新值沿別名鏈解析後若回指舊值，寫入舊→新即成環，拒絕。
  if p_new_event_id is not null then
    v_new_canonical := public.resolve_event_canonical(p_new_event_id);
    if v_new_canonical = v_old then
      raise exception '活動別名成環，無法重新關聯：%', p_new_event_id;
    end if;
  end if;
  -- 舊值 canonical（D-REV-SEC09-01）：舊值本身已是別名時，其 canonical
  -- 才是當下家族代表；二次 relink 須由此代表再指新 canonical，否則
  -- (舊→新) 列因 PK 衝突被丟棄、整條舊鏈跟不上新 canonical。
  if v_old is not null then
    v_old_canonical := public.resolve_event_canonical(v_old);
  end if;
  select exists (select 1 from public.conversations where post_id = p_post_id) into v_has_conv;
  -- 別名列：有對話且舊值非 NULL 且新值非 NULL 時才寫（斷開連結
  -- evt→NULL 沒有新的 canonical，不寫別名列——canonical_event_id
  -- 為 NOT NULL，寫 NULL 會違反約束；舊鍵的歸併由跨家族檢查覆蓋）。
  -- 先查存在性再寫入（D-REV-SEC09-01 附帶）：ON CONFLICT DO NOTHING
  -- 的推測寫入仍會觸發 BEFORE 觸發器，使守衛寫下「建立了不存在的
  -- 別名列」的幽靈稽核列（實證：衝突列 INSERT 0 0 仍產生 1 筆
  -- event.alias.created 稽核列；MC-24 別名列 12 筆／稽核列 14 筆）。
  -- 存在性檢查在先，衝突行不走到推測寫入；ON CONFLICT 僅留作並行
  -- 時的 backstop（並行落敗者仍可能留 1 筆幽靈列，未覆蓋，見報告）。
  if v_has_conv and v_old is not null and p_new_event_id is not null then
    if not exists (select 1 from public.event_context_aliases where alias_event_id = v_old) then
      insert into public.event_context_aliases (alias_event_id, canonical_event_id, reason)
      values (v_old, p_new_event_id, p_reason)
      on conflict (alias_event_id) do nothing;
    end if;
  end if;
  -- 二次 relink 補寫（D-REV-SEC09-01）：舊值已是別名時，另寫
  -- (舊 canonical → 新 canonical) 列。此列不以本帖有無對話為條件——
  -- 舊別名存在即證明家族另有對話歷史；被 relink 的帖子本身無對話時，
  -- 上方 (舊→新) 列根本不會嘗試寫入，canonical 列是唯一能接上舊鏈的
  -- 寫入（探針實證見上方註解）。新舊 canonical 相同（同一家族內改寫）
  -- 時跳過，避免 alias = canonical 違反 CHECK。存在性檢查在先的理由
  -- 同上（防幽靈稽核列）。
  if v_old is not null and p_new_event_id is not null
     and v_old_canonical is not null and v_old_canonical <> v_old
     and v_old_canonical <> v_new_canonical
     and not exists (select 1 from public.event_context_aliases where alias_event_id = v_old_canonical) then
    insert into public.event_context_aliases (alias_event_id, canonical_event_id, reason)
    values (v_old_canonical, v_new_canonical, p_reason)
    on conflict (alias_event_id) do nothing;
  end if;
  perform set_config('app.relink_via_procedure', 'true', true);
  perform set_config('app.relink_reason', p_reason, true);
  update public.posts set event_id = p_new_event_id where id = p_post_id;
  return p_new_event_id;
end;
$$;

alter function public.relink_post_event(uuid, text, text) owner to service_role;
revoke execute on function public.relink_post_event(uuid, text, text) from public, anon, authenticated;
grant execute on function public.relink_post_event(uuid, text, text) to service_role;

-- ============================================================
-- 任務 2（A2 §3.4.3）：連結守衛取代 guard_post_event_link()
-- 保留 0013 的全部規則（一般使用者 INSERT 自帶／UPDATE 改 event_id →
-- [F14_CTX_TAMPER]），新增：
--   service_role UPDATE 改 event_id 時：
--     若帖子已有任何對話，且無 app.relink_via_procedure 標記 → 拒絕，
--     新錯誤前綴 [F14_CTX_RELINK]（技術訊息；用戶文案由 UI V2 契約另定）。
--     若帖子尚無對話：直接改寫放行（初次連結／發布前糾正，無額度歷史可拆分）。
--     無論哪條放行路徑，守衛本身 INSERT 一列 audit_log（改寫留痕，DB 強制，
--     不依賴呼叫方記得寫入）。稽核列由守衛寫，不依賴呼叫方；actor_id 為 NULL
--     的限制與 R02 §5.3 相同（直連 SQL 無 JWT、service_role key 無 sub）。
--   0013 檔頭「事後糾正須同步寫 audit_log，由管理流程負責」的流程要求，
--   自 0014 起改為 DB 強制：任何 event_id 改寫皆留痕，無例外。
-- 普通函數（沿用 0013 模式：只檢查 NEW／OLD 的值；豁免判斷用 current_user，
-- 非 DEFINER，current_user 即呼叫者——經 API 的 service_role 寫 event_id
-- 不受影響，R02 §5.1 已核；不計入 R-85）。
-- ============================================================
create or replace function public.guard_post_event_link()
returns trigger
language plpgsql
as $$
begin
  if current_user <> 'service_role' then
    if tg_op = 'INSERT' and new.event_id is not null then
      raise exception '[F14_CTX_TAMPER] 不允許自行設定情境識別';
    end if;
    if tg_op = 'UPDATE' and new.event_id is distinct from old.event_id then
      raise exception '[F14_CTX_TAMPER] 不允許自行設定情境識別';
    end if;
  else
    -- service_role UPDATE 改 event_id：有對話的帖子須經版本化程序，
    -- 直接改寫即拒絕；無對話的帖子可直接改寫（初次連結路徑保留）。
    if tg_op = 'UPDATE' and new.event_id is distinct from old.event_id then
      if exists (select 1 from public.conversations where post_id = new.id)
        and current_setting('app.relink_via_procedure', true) is distinct from 'true' then
        raise exception '[F14_CTX_RELINK] 活動重新關聯須經版本化程序 relink_post_event，禁止直接改寫';
      end if;
      -- 守衛自寫稽核列（DB 強制留痕，actor_role='service_role' 供月度稽核
      -- Q-SR-2 對帳）。BEFORE 觸發器內寫入：若本次 UPDATE 隨後被其他守衛
      -- 拒絕，交易回滾一併撤銷本列，與 0013 的 service_role 豁免稽核同一模式。
      insert into public.audit_log (actor_id, action, target_type, target_id, actor_role) values (
        auth.uid(),
        'post.event_link.changed: ' || coalesce(old.event_id, '(未連結)') || ' -> '
          || coalesce(new.event_id, '(未連結)') || ' | reason: '
          || coalesce(current_setting('app.relink_reason', true), '直接改寫（無對話）'),
        'posts', new.id, 'service_role');
    end if;
  end if;
  return new;
end;
$$;

-- ============================================================
-- 任務 1＋任務 2＋任務 5 合併：情境守衛取代
-- guard_conversation_context_daily_limit()
-- 在 0013 邏輯基礎上改動（其餘逐字保留，含鎖 20261216、日計數、未結束檢查、
-- NOT NULL 不變）：
--   (A1 §5.3 項目 2／§5.4)：三處 session_user 判斷改為 is_service_role()；
--     豁免稽核列補 actor_role='service_role'＋detail；UPDATE 分支 service_role
--     實際改動 context_key 時寫入變更稽核列；INSERT 派生後一律由伺服器端
--     決定 created_by_role（service_role／authenticated，客戶端自帶值不採信）。
--   (A2 §3.5 改動 1)：UPDATE 分支除 context_key 外，post_id／initiator_id／
--     owner_id 改動亦拒絕，含 service_role——但 D-CORR-01 例外：
--     0008／0009 anonymize_user 的置 NULL（匿名化）允許，只拒絕改為非 NULL 新值。
--   (A2 §3.5 改動 2)：INSERT 派生 canonical 化（resolve_event_canonical）。
--   (A2 §3.5 改動 3)：未結束／日計數改為 context_key = ANY(v_keys) 等價鍵集合。
--   (A2 §3.4.5)：跨家族檢查（同一（對，帖子）、等價鍵集合之外）。
--   (A2 §3.3)：standalone 每對每日上限 K＝2（[F14_CTX_STANDALONE_DAILY]）。
--   (A5 §2.1)：全部日計數改為雙重 AT TIME ZONE 'UTC' 顯式錨定。
--   (A1 §5.4.3)：created_by_role 任何角色皆不得改動。
-- 鎖順序（固定，全域一致）：20261218（帖子，最先）→ 20261217（僅 standalone
--   分支）→ 20261216（情境，既有）→ 20261214（15 條總上限，既有觸發器）。
-- SECURITY DEFINER（沿用 0013 模式；計入 R-85，既有項目，不新增）。
-- ============================================================
create or replace function public.guard_conversation_context_daily_limit()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_event_id text;
  v_canonical text;
  v_keys text[];
  v_open integer;
  v_today integer;
  v_open_other integer;
  v_today_other integer;
  v_standalone integer;
  -- UTC 日邊界（SEC-09 A5 方案 A，顯式錨定，不依賴 session 時區）。
  v_utc_day_start timestamptz := (date_trunc('day', now() AT TIME ZONE 'UTC') AT TIME ZONE 'UTC');
begin
  -- ---------- UPDATE 分支：情境識別凍結 ----------
  if tg_op = 'UPDATE' then
    -- 改指封口（A2 §3.5 改動 1）：post_id 不得改指到另一帖子，含 service_role。
    if new.post_id is distinct from old.post_id then
      raise exception '[F14_CTX_TAMPER] 不允許修改對話關聯';
    end if;
    -- initiator_id／owner_id 不得改指到另一對，含 service_role；
    -- 例外（D-CORR-01）：0008／0009 anonymize_user 把被刪帳號一方置 NULL，
    -- 置 NULL 不是改指，故只拒絕「改為非 NULL 新值」的改寫。
    if (new.initiator_id is distinct from old.initiator_id and new.initiator_id is not null)
      or (new.owner_id is distinct from old.owner_id and new.owner_id is not null) then
      raise exception '[F14_CTX_TAMPER] 不允許修改對話關聯';
    end if;
    -- 角色標記凍結（A1 §5.4.3）：任何角色皆不得改動 created_by_role。
    if new.created_by_role is distinct from old.created_by_role then
      raise exception '[F14_CTX_TAMPER] 不允許修改情境識別';
    end if;
    -- context_key：service_role 可改（回填用途），但實際改動時須留稽核列；
    -- 一般使用者改動即拒絕。未改動（僅其他欄位）不寫列，避免噪音。
    if new.context_key is distinct from old.context_key then
      if public.is_service_role() then
        insert into public.audit_log (actor_id, action, target_type, target_id, actor_role, detail)
        values (auth.uid(), 'conversation.context_key.change.service_role', 'conversations', new.id,
                'service_role',
                jsonb_build_object('via', 'guard_conversation_context_daily_limit',
                                   'old_context_key', old.context_key,
                                   'new_context_key', new.context_key));
        return new;
      end if;
      raise exception '[F14_CTX_TAMPER] 不允許修改情境識別';
    end if;
    return new;
  end if;

  -- ---------- INSERT 分支 ----------
  -- 步驟 1：拒絕客戶端自帶鍵（S2）。service_role 不在此拒絕（管理流程），
  --   但下方一律以派生值覆寫，不採信自帶值。
  if not public.is_service_role() and new.context_key is not null then
    raise exception '[F14_CTX_TAMPER] 不允許自行設定情境識別';
  end if;

  -- 步驟 1b：角色標記一律由伺服器端決定（A1 §5.4.3），客戶端自帶值不採信。
  if public.is_service_role() then
    new.created_by_role := 'service_role';
  else
    new.created_by_role := 'authenticated';
  end if;

  -- 步驟 2：取帖子鎖（20261218），再讀帖派生鍵（SECURITY DEFINER 身份讀，
  --   不受 RLS 影響）。帖子不存在時 FK 已保證不會發生；防禦性處理：
  --   讀不到即拋錯，不得預設放行。
  perform pg_advisory_xact_lock(20261218, hashtext(new.post_id::text));
  select p.event_id into v_event_id
  from public.posts p
  where p.id = new.post_id;
  if not found then
    raise exception '找不到對應帖子，無法派生情境';
  end if;
  if v_event_id is not null then
    -- canonical 化（A2 §3.5 改動 2）：別名一律歸併為正規身份。
    v_canonical := public.resolve_event_canonical(v_event_id);
    new.context_key := 'evt:' || v_canonical;
    v_keys := public.context_keys_for_canonical(v_canonical);
  else
    -- D-3：未連結帖子採 fallback 獨立鍵放行，不拒絕。
    new.context_key := 'standalone:' || new.post_id::text;
    v_keys := array[new.context_key];
  end if;

  -- 步驟 3：service_role 受控例外——跳過日計數與未結束檢查，但須留稽核痕跡。
  --   管理員（is_admin()）不豁免，以 authenticated 身份發起對話時同樣受限。
  --   稽核列由守衛本身寫入（action 固定，原因由管理流程另行記錄）；
  --   若本次 INSERT 隨後被其他守衛拒絕，交易回滾會一併撤銷本列。
  --   豁免不跳過派生（派生改為 canonical 化後，service_role 建立的對話
  --   亦取 canonical 鍵）。
  if public.is_service_role() then
    insert into public.audit_log (actor_id, action, target_type, target_id, actor_role, detail)
    values (auth.uid(), 'conversation.create.service_role', 'conversations', new.id,
            'service_role',
            jsonb_build_object('via', 'guard_conversation_context_daily_limit',
                               'role', 'service_role'));
    return new;
  end if;

  -- 步驟 4：取建議鎖。standalone 分支先取 20261217（同一對的 standalone
  --   上限計數鎖），再取 20261216（情境鎖）。全域順序固定：
  --   20261218 → 20261217 → 20261216 → 20261214，無死結循環。
  if new.context_key like 'standalone:%' then
    perform pg_advisory_xact_lock(20261217,
      hashtext('standalone:' || least(new.initiator_id, new.owner_id)::text
        || ':' || greatest(new.initiator_id, new.owner_id)::text));
  end if;
  perform pg_advisory_xact_lock(20261216,
    hashtext(new.context_key || ':' || least(new.initiator_id, new.owner_id)::text
      || ':' || greatest(new.initiator_id, new.owner_id)::text));

  -- 步驟 5：未結束檢查（跨日有效；等價鍵集合歸併別名）。
  select count(*) into v_open
  from public.conversations
  where context_key = any(v_keys)
    and party_lo = least(new.initiator_id, new.owner_id)
    and party_hi = greatest(new.initiator_id, new.owner_id)
    and status in ('pending', 'accepted');
  if v_open >= 1 then
    raise exception '[F14_CTX_OPEN] 同一情境已有未結束的對話';
  end if;

  -- 步驟 6：當日計數檢查。全部四種狀態皆計（closed 仍計，關閉不退額度）；
  --   只看當日建立（日邊界為 UTC 日錨定）；失敗的 INSERT 不產生列、不消耗額度。
  select count(*) into v_today
  from public.conversations
  where context_key = any(v_keys)
    and party_lo = least(new.initiator_id, new.owner_id)
    and party_hi = greatest(new.initiator_id, new.owner_id)
    and created_at >= v_utc_day_start;
  if v_today >= 1 then
    raise exception '[F14_CTX_DAILY] 同一情境今日已建立過對話，請明日再試';
  end if;

  -- 步驟 7：跨家族檢查（A2 §3.4.5）：同一（對，帖子）在等價鍵集合之外
  --   已有未結束／當日對話（補填 NULL→evt、斷開 evt→NULL、部署前遺留
  --   無別名舊鍵），同樣擋下。
  select count(*) into v_open_other
  from public.conversations
  where post_id = new.post_id
    and party_lo = least(new.initiator_id, new.owner_id)
    and party_hi = greatest(new.initiator_id, new.owner_id)
    and context_key <> all(v_keys)
    and status in ('pending', 'accepted');
  if v_open_other >= 1 then
    raise exception '[F14_CTX_OPEN] 同一情境已有未結束的對話';
  end if;
  select count(*) into v_today_other
  from public.conversations
  where post_id = new.post_id
    and party_lo = least(new.initiator_id, new.owner_id)
    and party_hi = greatest(new.initiator_id, new.owner_id)
    and context_key <> all(v_keys)
    and created_at >= v_utc_day_start;
  if v_today_other >= 1 then
    raise exception '[F14_CTX_DAILY] 同一情境今日已建立過對話，請明日再試';
  end if;

  -- 步驟 8：standalone 每對每日上限 K＝2（A2 §3.3；K 值待 PM 批准，
  --   見 D-PEND-01）。規則：在既有「同對同情境同日 1 條」之上，加一層
  --   「同對同日、全部 standalone: 鍵合計最多 K 條」。由於每鍵每日最多
  --   1 條（既有日計數），此計數等於「當日已用的不同 standalone 鍵數」。
  if new.context_key like 'standalone:%' then
    select count(*) into v_standalone
    from public.conversations
    where context_key like 'standalone:%'
      and party_lo = least(new.initiator_id, new.owner_id)
      and party_hi = greatest(new.initiator_id, new.owner_id)
      and created_at >= v_utc_day_start;
    if v_standalone >= 2 then
      raise exception '[F14_CTX_STANDALONE_DAILY] 同一對今日已就多則未連結活動的帖子建立過對話';
    end if;
  end if;

  return new;
end;
$$;

-- ============================================================
-- 任務 2（A2 §3.5(f)）：一致性驗證視圖 v_context_key_audit（唯讀）
-- 用法：select * from public.v_context_key_audit where anomaly is not null;
-- 正常狀態應為 0 列。說明：0014 部署前遺留的舊鍵若無別名列，會落入第三類——
-- 部署時先跑 A2 §3.8 的一次性回填腳本再驗收。
-- 授權：管理／稽核專用視圖，顯式收回 anon／authenticated 的全部權限
-- （0007 預設授權會自動放行，見 A4 R-COMP-14；僅收回 SELECT 會殘留
-- 無效的寫權限位，見 D-REV-SEC09-01 觀察項 O-1），只留 service_role。
-- 注意：視圖依賴 resolve_event_canonical；p.event_id 為 NULL 時 resolve
-- 回傳 NULL，第三類條件中的 substr(...) <> NULL 為 NULL（不成立），故當下
-- 未連結帖子的舊 evt 鍵不會被第三類檢出——該情形由跨家族檢查在寫入時
-- 攔截，視圖另以「當下未連結但鍵為 evt:」列入月度稽核查詢 Q-04。
-- ============================================================
create or replace view public.v_context_key_audit as
select c.id as conversation_id, c.post_id, c.context_key,
       p.event_id as current_event_id,
       case
         when c.context_key not like 'evt:%' and c.context_key not like 'standalone:%'
           then '未知前綴'
         when c.context_key like 'standalone:%'
              and c.context_key <> 'standalone:' || c.post_id::text
           then 'standalone 鍵與帖子不符'
         when c.context_key like 'evt:%'
              and p.event_id is not null
              and public.resolve_event_canonical(substr(c.context_key, 5))
                  is distinct from public.resolve_event_canonical(p.event_id)
           then 'evt 鍵既非當下 canonical、亦非其別名'
-- 註（D-CORR-09，2026-12-04 實測修正）：原寫法以「鍵事件 ≠ 當下 canonical
-- 且鍵事件不在當下 canonical 的直接別名列」判定，未跟傳遞鏈——別名鏈 A→B→C
-- 時，舊對話鍵 evt:A 會被誤判異常（14y 實測）。改為雙邊皆經
-- resolve_event_canonical 解析後以 IS DISTINCT FROM 比較，傳遞別名即等價；
-- p.event_id 為 NULL（已斷開連結，14ab）時不判異常——對話保留舊鍵屬合法狀態。
         else null end as anomaly
from public.conversations c join public.posts p on p.id = c.post_id;

revoke all on public.v_context_key_audit from anon, authenticated;
grant select on public.v_context_key_audit to service_role;

-- ============================================================
-- 任務 3（A3 §5）：場館時區表 venue_timezones
-- 城市→IANA 時區對照（固定查詢、可審計、與行程來源一致）。解析器查詢
-- 來源；查無城市→tz_unknown（不預設 Asia/Seoul）。
-- 授權：RLS 啟用、SELECT 政策 using (true)（客戶端解析器查詢用），
-- 寫入只留 service_role（收回 0007 預設授權給 authenticated 的寫入權）。
-- 種子列來源：現有行程 venues（A3 §5 城市清單）。「線上／未公布」不建列，
-- 因為線上活動多半無固定時區（以 Asia/Seoul 換算會出錯），一律 tz_unknown。
-- ============================================================
create table if not exists public.venue_timezones (
  city          text primary key,
  timezone_iana text not null,
  aliases       text[] not null default '{}',
  source        text,
  updated_at    timestamptz not null default now()
);
alter table public.venue_timezones enable row level security;
create policy venue_timezones_select_all on public.venue_timezones
  for select using (true);
revoke insert, update, delete on public.venue_timezones from authenticated;
grant select, insert, update, delete on public.venue_timezones to service_role;

insert into public.venue_timezones (city, timezone_iana, aliases, source) values
  ('首爾', 'Asia/Seoul', array['大邱','釜山','高陽','龍仁','仁川'], 'A3 §5 種子列'),
  ('大邱', 'Asia/Seoul', '{}', 'A3 §5 種子列'),
  ('釜山', 'Asia/Seoul', '{}', 'A3 §5 種子列'),
  ('高陽', 'Asia/Seoul', '{}', 'A3 §5 種子列'),
  ('龍仁', 'Asia/Seoul', '{}', 'A3 §5 種子列'),
  ('仁川', 'Asia/Seoul', '{}', 'A3 §5 種子列'),
  ('台北', 'Asia/Taipei', array['高雄'], 'A3 §5 種子列'),
  ('高雄', 'Asia/Taipei', '{}', 'A3 §5 種子列'),
  ('香港', 'Asia/Hong_Kong', '{}', 'A3 §5 種子列'),
  ('廣州', 'Asia/Shanghai', array['上海','青島','澳門'], 'A3 §5 種子列'),
  ('上海', 'Asia/Shanghai', '{}', 'A3 §5 種子列'),
  ('青島', 'Asia/Shanghai', '{}', 'A3 §5 種子列'),
  ('澳門', 'Asia/Shanghai', '{}', 'A3 §5 種子列'),
  ('東京', 'Asia/Tokyo', array['大阪','埼玉'], 'A3 §5 種子列'),
  ('大阪', 'Asia/Tokyo', '{}', 'A3 §5 種子列'),
  ('埼玉', 'Asia/Tokyo', '{}', 'A3 §5 種子列'),
  ('吉隆坡', 'Asia/Kuala_Lumpur', '{}', 'A3 §5 種子列'),
  ('馬尼拉', 'Asia/Manila', '{}', 'A3 §5 種子列'),
  ('新加坡', 'Asia/Singapore', '{}', 'A3 §5 種子列'),
  ('雪梨', 'Australia/Sydney', '{}', 'A3 §5 種子列'),
  ('墨爾本', 'Australia/Melbourne', '{}', 'A3 §5 種子列'),
  ('奧克蘭（紐西蘭）', 'Pacific/Auckland', '{}', 'A3 §5 種子列'),
  ('洛杉磯', 'America/Los_Angeles', array['西雅圖'], 'A3 §5 種子列'),
  ('西雅圖', 'America/Los_Angeles', '{}', 'A3 §5 種子列'),
  ('多倫多', 'America/Toronto', '{}', 'A3 §5 種子列'),
  ('蒙特婁', 'America/Montreal', '{}', 'A3 §5 種子列'),
  ('紐約', 'America/New_York', array['紐瓦克'], 'A3 §5 種子列'),
  ('紐瓦克', 'America/New_York', '{}', 'A3 §5 種子列'),
  ('奧斯汀', 'America/Chicago', '{}', 'A3 §5 種子列'),
  ('溫哥華', 'America/Vancouver', '{}', 'A3 §5 種子列'),
  ('伊斯坦堡', 'Europe/Istanbul', '{}', 'A3 §5 種子列')
on conflict (city) do nothing;

-- ============================================================
-- 任務 3（A3 §5）：user_favorites 加 snapshot_timezone／snapshot_time_precision
-- 時區欄位：snapshot_timezone。精確度枚舉（A3 §4）：
--   exact（已換算為 UTC、時區已知）、date_only（全日程、只有日期）、
--   time_unknown（時間未公布）、unparseable（時間文字無法解析）、
--   tz_unknown（城市查無時區）、assumed_kst（legacy 值、僅標示未重算）、
--   client_supplied（客戶端自帶、伺服器未解析，見 D-CORR-04）。
-- CHECK 約束（A3 §5）：「無時區不換算」——有 starts_at 時必須有時區或
--   為 client_supplied；client_supplied 允許 timezone NULL（D-PEND-10；
--   客戶端自帶值以何者為準，待 PM 決策 D-04）。
-- ============================================================
alter table public.user_favorites
  add column if not exists snapshot_timezone text;
alter table public.user_favorites
  add column if not exists snapshot_time_precision text;
alter table public.user_favorites
  add constraint chk_snapshot_time_precision
  check (snapshot_time_precision is null
         or snapshot_time_precision in ('exact','date_only','time_unknown',
           'unparseable','tz_unknown','assumed_kst','client_supplied'));
alter table public.user_favorites
  add constraint chk_snapshot_time_consistency
  check (snapshot_starts_at is null
         or (snapshot_timezone is not null
             and coalesce(snapshot_time_precision, '') in ('exact','assumed_kst'))
         or coalesce(snapshot_time_precision, '') = 'client_supplied');
-- 注意：precision 的比較須以 coalesce 包裹，否則 precision 為 NULL 時
-- 「precision = 'client_supplied'」得 NULL，「FALSE OR FALSE OR NULL」= NULL，
-- CHECK 視 NULL 為通過，約束形同虛設（D-CORR-08，2026-12-04 實測發現：
-- 無時區 starts_at 竟寫入成功）。

-- ============================================================
-- 任務 3（A3 §6）：解析器 parse_snapshot_time()
-- 規則（A3 §6.1／§6.2；D-PEND-02／06／07／08 待 PM 決策）：
--   P-01 日期非法／缺失 → unparseable（starts_at NULL）。此處不能以
--        (p_date::date is null) 判斷（A3 草稿寫法無效：非法文字轉型即拋錯，
--        不會回 NULL；本函數全程不拋錯——見 D-CORR-03），改以正則＋月份／
--        日期範圍檢查；日期合法性以 make_date 於 BEGIN/EXCEPTION 內捕捉
--        （2 月 30 日之類正則過不了的非法日期由此擋下）。
--   P-02 時間缺失／未公布 → time_unknown；全日程 → date_only。
--   P-03 純 HH:MM：查場館表，查得 exact、查無 tz_unknown（刪除
--        Asia/Seoul 預設，見 A3 §2.2 P-02 修正說明——原 0012 回填的
--        Asia/Seoul 預設是 K2 錯誤的來源）。
--   P-04 'HH:MM KST' → Asia/Seoul exact。
--   P-05 全形括號 KST／JST／HKT 單一時刻 → 對應時區 exact。
--   P-06 含（CST）→ unparseable（CST 多義：中國／中美／古巴皆同縮寫，
--        城市不足以消歧時一律不換算，見 A3 §6.2 P-06）。
--   P-07 區間／多時刻／日期寫在 time 內 → unparseable。
--   P-08 24:00 接受為次日 00:00 exact（沿用 B05-18，待 PM 決策 D-PEND-06）。
--   P-09 其餘自由文字 → unparseable。
--   P-10 換算一律 ((date||' '||time)::timestamp AT TIME ZONE <來源時區>)。
-- 全函數不拋錯（除錯訊息文字外）：非法輸入一律回傳 unparseable 列，
-- 呼叫方（回填）得以繼續處理下一列。
-- 參數 p_location：預留（目前不參與解析；未來若 venue city 不足，
--   可由 location 欄位補查，待 PM 決策）。
-- ============================================================
create or replace function public.parse_snapshot_time(
  p_date text, p_time text, p_city text, p_location text,
  p_is_all_day boolean default false)
returns table (starts_at timestamptz, timezone text, time_precision text)
language plpgsql
stable
set search_path = public
as $$
declare
  v_date date;
  v_time text;
  v_tz text;
  v_ts timestamp;
  v_minutes int;
begin
  -- P-01：日期格式須為 YYYY-MM-DD 且為真實日期；非法／缺失 → unparseable。
  if p_date is null or p_date !~ '^\d{4}-\d{2}-\d{2}$' then
    return query select null::timestamptz, null::text, 'unparseable'::text; return;
  end if;
  begin
    v_date := make_date(
      substring(p_date, 1, 4)::int, substring(p_date, 6, 2)::int,
      substring(p_date, 9, 2)::int);
  exception when others then
    return query select null::timestamptz, null::text, 'unparseable'::text; return;
  end;
  -- P-02：全日程 → date_only。starts_at 回 NULL（只有日期、沒有時刻，
  --   不得以午夜錨點冒充時刻；CHECK 約束亦要求：starts_at 非 NULL 時
  --   precision 只允許 exact／assumed_kst，date_only 不在其列）。
  --   日期本身保留在 snapshot_date_text，排序以日期欄為準。
  if p_is_all_day then
    return query select null::timestamptz, null::text, 'date_only'::text; return;
  end if;
  v_time := nullif(btrim(coalesce(p_time, '')), '');
  -- P-02：時間缺失／未公布 → time_unknown（不猜測）。
  if v_time is null
    or v_time in ('未公布', '時間未公布', 'TBD', '待公布') then
    return query select null::timestamptz, null::text, 'time_unknown'::text; return;
  end if;
  -- P-06：含（CST）→ unparseable（多義，不消歧）。
  if v_time ~ '（CST）|\(CST\)' then
    return query select null::timestamptz, null::text, 'unparseable'::text; return;
  end if;
  -- P-07：區間／多時刻／日期寫在 time 內 → unparseable。
  if v_time ~ '~|–|-|～' or v_time ~ '\d{1,2}:\d{2}.*\d{1,2}:\d{2}'
    or v_time ~ '\d{4}[-/]\d{1,2}[-/]\d{1,2}'
    or v_time ~ '\d{1,2}月\d{1,2}日' then
    return query select null::timestamptz, null::text, 'unparseable'::text; return;
  end if;
  -- P-05：全形括號 KST／JST／HKT 單一時刻 → 對應時區 exact。
  if v_time ~ '^(\d{1,2}):(\d{2})（(KST|JST|HKT)）$' then
    v_tz := case substring(v_time from '（(KST|JST|HKT)）')
              when 'KST' then 'Asia/Seoul'
              when 'JST' then 'Asia/Tokyo'
              when 'HKT' then 'Asia/Hong_Kong' end;
    v_minutes := substring(v_time from '^(\d{1,2}):')::int * 60
               + substring(v_time from ':(\d{2})')::int;
    if v_minutes >= 24*60 then
      return query select null::timestamptz, null::text, 'unparseable'::text; return;
    end if;
    v_ts := v_date + make_interval(mins => v_minutes);
    return query select (v_ts at time zone v_tz), v_tz, 'exact'::text; return;
  end if;
  -- P-04：'HH:MM KST' 後綴 → Asia/Seoul exact。
  if v_time ~ '^(\d{1,2}):(\d{2})\s*KST$' then
    v_minutes := substring(v_time from '^(\d{1,2}):')::int * 60
               + substring(v_time from ':(\d{2})')::int;
    if v_minutes >= 24*60 then
      return query select null::timestamptz, null::text, 'unparseable'::text; return;
    end if;
    v_ts := v_date + make_interval(mins => v_minutes);
    return query select (v_ts at time zone 'Asia/Seoul'),
                        'Asia/Seoul'::text, 'exact'::text; return;
  end if;
  -- P-03／P-08：純 HH:MM（允許 24:00，視為次日 00:00 exact）。
  if v_time ~ '^(\d{1,2}):(\d{2})$' then
    v_minutes := substring(v_time from '^(\d{1,2}):')::int * 60
               + substring(v_time from ':(\d{2})')::int;
    if substring(v_time from ':(\d{2})')::int > 59
      or v_minutes > 24*60 then
      return query select null::timestamptz, null::text, 'unparseable'::text; return;
    end if;
    select timezone_iana into v_tz
      from public.venue_timezones where city = p_city;
    if v_tz is null then
      return query select null::timestamptz, null::text, 'tz_unknown'::text; return;
    end if;
    v_ts := v_date + make_interval(mins => v_minutes);
    return query select (v_ts at time zone v_tz), v_tz, 'exact'::text; return;
  end if;
  -- P-09：其餘自由文字 → unparseable。
  return query select null::timestamptz, null::text, 'unparseable'::text; return;
end;
$$;

-- ============================================================
-- 任務 3（A3 §7）：回填 v2 backfill_favorite_snapshots_v2()
-- 以 0012 的 v1 為底本逐欄對照，寫入欄位與 v1 完全相同（標題、藝人、
-- starts_at、date_text、場館、城市、地址、來源、標籤、taken_at、狀態），
-- 另加三個新欄位：每列呼叫 parse_snapshot_time() 寫入 starts_at／
-- timezone／precision（取代 v1 的 Asia/Seoul 預設換算）。
-- 找不到活動 → 狀態 removed、taken_at 取收藏建立時間（與 v1 相同；
--   標題保持 NULL，故重跑會再次計為 removed，與 B05-08 相同）。
-- title 缺失／空白計 errors（F-RV-02，與 v1 相同）。
-- 回傳 jsonb：{filled, removed, errors, error_event_ids, filled_exact,
--   filled_null_time}。單列失敗不中斷（BEGIN/EXCEPTION 內層捕捉）；
-- 重跑冪等（已填列不再處理；error_event_ids 每次回傳當次結果）。
-- SECURITY DEFINER（計入 R-85，17→20 之一）；owner service_role；
-- 授權兩層（沿用 0012 v1）：執行權只給 service_role＋函數內守衛。
-- 函數內守衛改用統一 helper is_service_role()（A1 §5.1；v1 的 JWT-only
-- 寫法改為 helper 後，直連 service_role 亦可執行，測試的 (b) 層——
-- tester＋臨時授權＋authenticated JWT——仍被拒，訊息與 v1 相同）。
-- 舊函數 backfill_favorite_snapshots() 不刪除、不停用（D-PEND-05），
-- 僅標記棄用（見本檔檔頭），避免 Edge Function 仍在呼叫舊版時中斷。
-- ============================================================
create or replace function public.backfill_favorite_snapshots_v2(p_events jsonb)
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
  v_filled_exact int := 0;
  v_filled_null_time int := 0;
  r record;
  v_ev jsonb;
  v_parsed record;
begin
  -- 只有 service_role 可以執行收藏快照回填（統一 helper；見上方說明）。
  if not public.is_service_role() then
    raise exception '只有 service_role 可以執行收藏快照回填';
  end if;
  -- p_events 須為 events.json 的 events 陣列（與 v1 相同）。
  if p_events is null or jsonb_typeof(p_events) <> 'array' then
    raise exception '回填參數須為活動陣列';
  end if;
  -- 只處理尚未建立快照的列（snapshot_title IS NULL）；已有快照者不動。
  -- 單列解析失敗只跳過該列、計入 errors，不讓整批回填回滾；該列保持
  -- snapshot_title 為 NULL，下次重跑可再試。
  for r in select * from public.user_favorites where snapshot_title is null loop
    begin
      select e into v_ev
      from jsonb_array_elements(p_events) as e
      where (e ->> 'id') = r.event_id
      limit 1;
      if v_ev is null then
        -- 找不到活動：狀態記為 removed，其餘快照欄位留 NULL；
        -- snapshot_taken_at 取收藏建立時間（收藏當下）。與 v1 相同。
        update public.user_favorites
           set snapshot_status = 'removed',
               snapshot_taken_at = r.created_at
         where user_id = r.user_id and event_id = r.event_id;
        v_removed := v_removed + 1;
        continue;
      end if;
      -- F-RV-02：title 缺失／空白（空字串或全空白）視為單列解析失敗——
      -- 不寫入、不計 filled、不改 status，計入 errors。
      if nullif(btrim(coalesce(v_ev ->> 'title', '')), '') is null then
        v_errors := v_errors + 1;
        v_error_ids := v_error_ids || r.event_id;
        continue;
      end if;
      select * into v_parsed
      from public.parse_snapshot_time(
        v_ev ->> 'date', v_ev ->> 'time', v_ev ->> 'city',
        v_ev ->> 'location',
        coalesce((v_ev ->> 'is_all_day')::boolean, false));
      -- 找得到活動且 title 有效：填入快照欄位（欄位清單與 v1 相同，
      -- 另加 snapshot_timezone／snapshot_time_precision；時間換算改由
      -- 解析器決定，不再預設 Asia/Seoul）。
      update public.user_favorites set
        snapshot_title = v_ev ->> 'title',
        snapshot_star = v_ev ->> 'star',
        snapshot_starts_at = v_parsed.starts_at,
        snapshot_date_text = nullif(btrim(concat_ws(' ', v_ev ->> 'date', v_ev ->> 'time')), ''),
        snapshot_location = v_ev ->> 'location',
        snapshot_city = v_ev ->> 'city',
        snapshot_address = v_ev ->> 'address',
        snapshot_source_url = v_ev ->> 'ticket_url',
        snapshot_tags = (select array_agg(x) from jsonb_array_elements_text(v_ev -> 'tags') as x),
        snapshot_taken_at = r.created_at,
        snapshot_status = 'active',
        snapshot_timezone = v_parsed.timezone,
        snapshot_time_precision = v_parsed.time_precision
      where user_id = r.user_id and event_id = r.event_id;
      v_filled := v_filled + 1;
      if v_parsed.time_precision = 'exact' then v_filled_exact := v_filled_exact + 1; end if;
      if v_parsed.starts_at is null then v_filled_null_time := v_filled_null_time + 1; end if;
    exception when others then
      v_errors := v_errors + 1;
      v_error_ids := v_error_ids || r.event_id;
    end;
  end loop;
  return jsonb_build_object(
    'filled', v_filled, 'removed', v_removed, 'errors', v_errors,
    'error_event_ids', to_jsonb(v_error_ids),
    'filled_exact', v_filled_exact, 'filled_null_time', v_filled_null_time);
end;
$$;

alter function public.backfill_favorite_snapshots_v2(jsonb) owner to service_role;
revoke execute on function public.backfill_favorite_snapshots_v2(jsonb) from public, anon, authenticated;
grant execute on function public.backfill_favorite_snapshots_v2(jsonb) to service_role;

-- ============================================================
-- 任務 3（A3 §7.2）：legacy 標示函數 mark_legacy_snapshot_times()
-- 冪等：只把 starts_at IS NOT NULL AND precision IS NULL 的列標為
-- assumed_kst／Asia/Seoul，不改數值。只標示、不重算（A3 §3 原則：
-- 既有快照不得以猜測值覆寫；legacy 值僅標示 assumed_kst，顯示時須附註）。
-- SECURITY DEFINER（計入 R-85，17→20 之一）；owner service_role；
-- 函數內守衛：統一 helper is_service_role()，另允許 session_user =
-- 'postgres'（遷移套用情境：遠端 supabase db push 以 postgres 執行，
-- 其 auth.jwt() 無 service_role 角色；沿用 cleanup_audit_logs 的
-- postgres 分支前例。postgres 超級使用者本就可繞過一切權限檢查，
-- 此分支不擴大攻擊面；測試一律不用 postgres 連線）。
-- 本遷移於文末呼叫一次（標示既有列）；其後新寫入皆由解析器／守衛
-- 決定 precision，不再需要本函數（保留供日後手動執行）。
-- ============================================================
create or replace function public.mark_legacy_snapshot_times()
returns integer
language plpgsql
security definer
set search_path = public
as $$
declare
  v_n int;
begin
  -- 守衛：統一 helper＋遷移情境 postgres 分支（見上方說明）。
  if not public.is_service_role() and session_user <> 'postgres' then
    raise exception '只有 service_role 可以標示 legacy 快照時間';
  end if;
  update public.user_favorites
     set snapshot_timezone = 'Asia/Seoul',
         snapshot_time_precision = 'assumed_kst'
   where snapshot_starts_at is not null
     and snapshot_time_precision is null;
  get diagnostics v_n = row_count;
  return v_n;
end;
$$;

alter function public.mark_legacy_snapshot_times() owner to service_role;
revoke execute on function public.mark_legacy_snapshot_times() from public, anon, authenticated;
grant execute on function public.mark_legacy_snapshot_times() to service_role;

-- ============================================================
-- 任務 3（A3 §8.1）：protect_favorite_snapshot() 覆寫
-- 0012 守衛邏輯一字不動（兩分支、欄位清單、錯誤訊息
-- '不允許修改此欄位'、taken_at／status 例外皆照 0012 原樣），
-- 兩分支皆加入 snapshot_timezone／snapshot_time_precision：
--   使用者分支：兩欄一律拒絕改動（與其他快照欄同規則）。
--   service_role 分支：僅舊值為 NULL 時可填（回填／修正用途）；已有值不得覆寫
--     （既有快照不得以猜測值覆寫，A3 §3）。
-- 注意：B05-15／B05-17 分句寫入時，timezone／precision 須排在 starts_at
--   之前寫入，否則中間狀態會觸發 CHECK 約束（starts_at 非 NULL 而
--   timezone／precision 仍為 NULL）；測試檔的欄位順序已相應調整。
-- ============================================================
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
      or new.snapshot_status is distinct from old.snapshot_status
      or new.snapshot_timezone is distinct from old.snapshot_timezone
      or new.snapshot_time_precision is distinct from old.snapshot_time_precision then
      raise exception '不允許修改此欄位';
    end if;
  else
    -- (b) service_role：snapshot_status 隨時可改；其餘快照內容欄位
    -- 採「按欄位粒度、首次為準」——只有舊值為 NULL 的欄位可填補新值，
    -- 已有非 NULL 值的欄位不得覆蓋（見 0012 F-RV-01 修復註）。
    -- snapshot_taken_at 例外：service_role 可寫（理由見 0012 註解），
    -- 故不在以下檢查之列；使用者寫入 taken_at 仍由 (a) 分支拒絕。
    if (new.snapshot_title is distinct from old.snapshot_title and old.snapshot_title is not null)
      or (new.snapshot_star is distinct from old.snapshot_star and old.snapshot_star is not null)
      or (new.snapshot_starts_at is distinct from old.snapshot_starts_at and old.snapshot_starts_at is not null)
      or (new.snapshot_date_text is distinct from old.snapshot_date_text and old.snapshot_date_text is not null)
      or (new.snapshot_location is distinct from old.snapshot_location and old.snapshot_location is not null)
      or (new.snapshot_city is distinct from old.snapshot_city and old.snapshot_city is not null)
      or (new.snapshot_address is distinct from old.snapshot_address and old.snapshot_address is not null)
      or (new.snapshot_source_url is distinct from old.snapshot_source_url and old.snapshot_source_url is not null)
      or (new.snapshot_tags is distinct from old.snapshot_tags and old.snapshot_tags is not null)
      or (new.snapshot_timezone is distinct from old.snapshot_timezone and old.snapshot_timezone is not null)
      or (new.snapshot_time_precision is distinct from old.snapshot_time_precision and old.snapshot_time_precision is not null) then
      raise exception '不允許修改此欄位';
    end if;
  end if;
  return new;
end;
$$;

-- ============================================================
-- 任務 3（A3 §8.1）：force_favorite_snapshot_defaults() 覆寫
-- 0012 強制邏輯一字不動（非 service_role 新增收藏時：snapshot_taken_at
-- 一律以伺服器時間寫入 now()、snapshot_status 一律為 'active'；
-- 快照內容欄位照客戶端所傳寫入，見 0012 註解），新增一條（D-CORR-04）：
-- 非 service_role 自帶 snapshot_starts_at 非 NULL 時，
-- snapshot_time_precision 強制為 'client_supplied'——伺服器不解析
-- 客戶端自帶值，僅標記其來源；CHECK 約束允許 client_supplied 的
-- timezone 為 NULL（D-PEND-10）。starts_at 為 NULL 時不強制
-- （客戶端自帶 precision='time_unknown' 等值照原值寫入，見 B05-02）。
-- ============================================================
create or replace function public.force_favorite_snapshot_defaults()
returns trigger
language plpgsql
as $$
begin
  if current_user <> 'service_role' then
    new.snapshot_taken_at := now();
    new.snapshot_status := 'active';
    if new.snapshot_starts_at is not null then
      new.snapshot_time_precision := 'client_supplied';
    end if;
  end if;
  return new;
end;
$$;

-- ============================================================
-- 任務 3（A3 §7.2，D-CORR-05）：legacy 標示執行一次
-- 本遷移以 SECURITY DEFINER 函數執行（owner service_role），不以裸 UPDATE
-- 寫入：裸 UPDATE 會被 protect_favorite_snapshot() 的使用者分支拒絕
-- （遷移以 service_role／postgres 執行，current_user 皆非一般使用者，
-- 但裸 UPDATE 的 current_user 仍不是 service_role，故走 (a) 分支被拒）。
-- 只標示、不改數值、冪等（僅 precision IS NULL 的列）。
-- 守衛放行路徑：本地重建以 service_role 執行遷移（helper 分支 (c)
-- session_user；重建腳本以 -U service_role 套用遷移）；遠端 supabase db push 以
-- postgres 執行（session_user 分支）。兩路徑皆已於函數內註明。
-- ============================================================
select public.mark_legacy_snapshot_times();

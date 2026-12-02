-- ============================================================
-- CHASING V0.2 / V02-SEC-06 階段 B（B02＋B03）
-- 0010：帳號刪除狀態機（S0-L5）＋頭像清理支援（S0-L4）
-- 來源：A02-EDGE-FUNCTION.md §2.2／§2.5／§2.6（六步刪除順序、
-- 冪等重試、頭像清理）；STAGE-B-PREP.md §6 第 3–4 項
-- （管理員手動清理 audit 動作 avatar_manual_cleanup；
-- 再驗證有效期閾值 10 分鐘；刪除狀態記錄放獨立小表）。
--
-- 設計前提（A02 §2.6）：資料庫 anonymize 與 Auth API 刪除是兩個
-- 系統的兩次操作，不得假設為單一原子交易。本表以明確的狀態機
-- 記錄每一步，任一步失敗都停在該步驟、可安全重試或轉人工處理。
--
-- 狀態機（整體 status）：
--   started → sessions_revoked → anonymized → auth_deleted
--     → avatar_cleaned → completed
--     → avatar_pending_manual → completed（頭像刪不掉時的人工路徑）
--   任一非終態 → failed（失敗後以同一冪等鍵重試可恢復，見
--   start_deletion_job；重試次數有界，見 max_attempts）。
--   終態：completed、failed。failed 之後不得再以 advance 推進，
--   只能以同一冪等鍵重新 start（恢復到階段對應的狀態）或以新
--   冪等鍵開新任務。
-- 三個階段分開追蹤：stage_sessions／stage_anonymize／stage_auth／
-- stage_avatar（pending／in_progress／done／failed／manual_required）。
--
-- 刻意不用外鍵：user_id 不設 references auth.users——
-- 若設 ON DELETE RESTRICT，Admin API 刪 Auth 帳號會被本表擋下；
-- 若設 CASCADE，刪 Auth 會連刪除狀態紀錄一併刪掉，失去稽核。
-- 任務列必須在 Auth 刪除後仍留存（供重試判定與人工覆核），故
-- user_id 只存值不設外鍵；使用者存在性由 Edge Function 與
-- start_deletion_job 在建立時檢查。
--
-- 存取控制：RLS 啟用且不設任何政策（預設拒絕）；0007 的預設授權
-- 會給 anon／authenticated 表級權限，本檔立即收回，只留
-- service_role。Edge Function 持 service_role 呼叫 RPC。
-- 依賴：本檔的 mark_avatar_manual_cleaned 寫入 audit_log 時使用
-- 0009 的 target_pseudonym／target_pseudonym_key_version 欄位
--（S0-L3 假名化）；套用順序須為 0009 → 0010。
-- 回滾：另立新 migration，以 DROP TABLE／DROP FUNCTION 還原，
-- 不可直接修改已套用的 migration 檔。
-- ============================================================

-- ------------------------------------------------------------
-- 刪除狀態表
-- ------------------------------------------------------------
create table if not exists public.account_deletion_jobs (
  id uuid primary key default gen_random_uuid(),
  -- 被刪帳號（刻意無外鍵，見檔頭說明；Auth 刪除後本列仍留存）
  user_id uuid not null,
  -- 冪等鍵：同一刪除請求重複呼叫時用同一鍵；由 Edge Function
  -- 產生（前端不提供），重試必須帶同一鍵才視為同一任務。
  idempotency_key text not null,
  -- 整體狀態（見檔頭狀態機）
  status text not null default 'started'
    check (status in ('started', 'sessions_revoked', 'anonymized',
      'auth_deleted', 'avatar_cleaned', 'avatar_pending_manual',
      'completed', 'failed')),
  -- 分階段狀態：匿名化、Storage 清理、Auth 刪除分開追蹤
  stage_sessions text not null default 'pending'
    check (stage_sessions in ('pending', 'in_progress', 'done', 'failed', 'manual_required')),
  stage_anonymize text not null default 'pending'
    check (stage_anonymize in ('pending', 'in_progress', 'done', 'failed', 'manual_required')),
  stage_auth text not null default 'pending'
    check (stage_auth in ('pending', 'in_progress', 'done', 'failed', 'manual_required')),
  stage_avatar text not null default 'pending'
    check (stage_avatar in ('pending', 'in_progress', 'done', 'failed', 'manual_required')),
  -- 重試次數（有界）：任務層級 attempts／max_attempts（預設 3 次，
  -- 含首次）；頭像階段另有 avatar_attempts／avatar_max_attempts
  --（預設 2 次＝首次＋重試一次，A02 §2.5；超過轉人工處理）。
  attempts int not null default 0 check (attempts >= 0),
  max_attempts int not null default 3 check (max_attempts between 1 and 5),
  avatar_attempts int not null default 0 check (avatar_attempts >= 0),
  avatar_max_attempts int not null default 2 check (avatar_max_attempts between 1 and 3),
  -- 錯誤碼與說明（只記錯誤碼與去識別化的原因，不得含密碼、
  -- Token、完整聯絡方式；前端顯示的友善訊息見 A02 §2.3）
  error_code text,
  error_detail text,
  -- 再驗證時間（Edge Function 寫入；start 時檢查距今不超過 10 分鐘）
  reauth_verified_at timestamptz,
  -- 頭像路徑快照：刪除前由伺服器端從 storage.objects 派生
  --（avatar_paths_for_user），只存 avatars/<user_id>/ 下的相對路徑，
  -- 絕不接受前端傳入的任意路徑；供步驟 5 刪檔與人工清理對照。
  avatar_paths text[] not null default '{}',
  -- 各階段完成時間戳
  sessions_revoked_at timestamptz,
  anonymized_at timestamptz,
  auth_deleted_at timestamptz,
  avatar_cleaned_at timestamptz,
  completed_at timestamptz,
  failed_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (user_id, idempotency_key)
);

-- 同一帳號同一時間只能有一個進行中的刪除任務（並行刪除請求的
-- 資料庫層防線；第二個不同冪等鍵的請求由 start_deletion_job
-- 以 DELETION_IN_PROGRESS 拒絕）。終態（completed／failed）
-- 不受此索引限制，失敗後可以新冪等鍵開新任務。
create unique index if not exists idx_deletion_jobs_one_active_per_user
  on public.account_deletion_jobs (user_id)
  where status not in ('completed', 'failed');

create index if not exists idx_deletion_jobs_user_created
  on public.account_deletion_jobs (user_id, created_at desc);

create trigger trg_deletion_jobs_updated_at
  before update on public.account_deletion_jobs
  for each row execute function public.set_updated_at();

alter table public.account_deletion_jobs enable row level security;

-- 0007 的預設授權會給 anon／authenticated 表級權限，本表只准
-- service_role 讀寫，立即收回（RLS 無政策亦已拒絕，此為縱深防禦）。
revoke all on public.account_deletion_jobs from anon, authenticated;
grant select, insert, update, delete on public.account_deletion_jobs to service_role;

-- ------------------------------------------------------------
-- 刪除進行中查詢（供刪除守衛觸發器使用）
-- SECURITY DEFINER（擁有者 service_role）：觸發器以一般使用者
-- 身份執行時仍須讀到本表（RLS 無政策會擋下一般使用者），故以
-- 函數擁有者身份讀取。為避免洩漏他人刪除狀態，非 service_role
-- 呼叫者只能查自己的 user_id（p_user_id <> auth.uid() 時回 false，
-- 不透露他人是否有刪除任務）；service_role 可查任意帳號。
-- ------------------------------------------------------------
create or replace function public.is_user_deletion_in_progress(p_user_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select case
    when coalesce((auth.jwt() ->> 'role'), '') = 'service_role' then
      exists (select 1 from public.account_deletion_jobs j
        where j.user_id = p_user_id
          and j.status not in ('completed', 'failed'))
    when auth.uid() = p_user_id then
      exists (select 1 from public.account_deletion_jobs j
        where j.user_id = p_user_id
          and j.status not in ('completed', 'failed'))
    else false
  end;
$$;

-- 函數擁有者須為 service_role（與 anonymize_user 相同理由）。
alter function public.is_user_deletion_in_progress(uuid) owner to service_role;

-- ------------------------------------------------------------
-- 刪除期間寫入守衛（S0-L5／F-12 預防）
-- 刪除進行中的帳號不得再寫入／編輯私人資料與使用者內容：
-- 覆蓋 profiles、user_preferences、user_follows、user_favorites、
-- user_events、user_fanclubs、notifications、posts、messages、
-- conversations、reviews、reports、claim_codes 的 INSERT／UPDATE。
-- service_role 豁免（anonymize_user、夾具、管理流程皆以
-- service_role 執行；函數擁有者 service_role 時 current_user
-- 即為 service_role）。殘留 JWT 的寫入亦由此擋下：session 撤銷
-- 後舊 JWT 失效；即使舊 JWT 在撤銷前已發出、請求在刪除開始後
-- 才到達，DB 層守衛仍拒絕寫入（JWT 撤銷本身靠 Auth 端，見
-- A02 §2.2 第 2 步；本守衛是 DB 層第二道防線）。
-- S2 風格：明確拒絕（拋錯），不靜默還原；錯誤訊息為通用繁體中文，
-- 不含表名、欄位名、SQL 結構。
-- 注意：本函數不得為 SECURITY DEFINER——豁免判斷依賴呼叫者的
-- current_user／JWT role，改為 DEFINER 會使 current_user 恆為
-- 擁有者、豁免永遠成立。讀取刪除狀態走上面的 SECURITY DEFINER
-- 輔助函數，不受此限。
-- ------------------------------------------------------------
create or replace function public.guard_deletion_in_progress()
returns trigger
language plpgsql
as $$
declare
  v_subject uuid;
begin
  -- service_role 豁免（anonymize／夾具／管理流程）
  if current_user = 'service_role'
    or coalesce((auth.jwt() ->> 'role'), '') = 'service_role' then
    return coalesce(new, old);
  end if;

  -- 只守 INSERT／UPDATE（寫入／編輯）；DELETE 不擋（刪自己的資料
  -- 不會產生新的殘留參照，anonymize 後亦無資料可刪）。
  if tg_op not in ('INSERT', 'UPDATE') then
    return coalesce(new, old);
  end if;

  -- 依表取「寫入主體」帳號。注意：不得以單一 CASE 表達式一次參照
  -- 各表的不同欄位（PL/pgSQL 會在執行該表達式時解析全部欄位，
  -- posts 沒有 user_id 便會報錯）；須以 IF／ELSIF 分支，讓每條
  -- 參照欄位的陳述式只在對應表觸發時才執行。
  -- 對話取發起人或帖主任一方在刪除中即擋（帖主刪帳號時，對方不應
  -- 再對其帖子發起新對話）；舉報取舉報人；領取碼取領取人；
  -- 其餘表取 user_id／作者／發送人／評價人。
  if tg_table_name = 'conversations' then
    if (new.initiator_id is not null
        and public.is_user_deletion_in_progress(new.initiator_id))
      or (new.owner_id is not null
        and public.is_user_deletion_in_progress(new.owner_id)) then
      raise exception '帳號刪除進行中，暫時無法寫入';
    end if;
    return new;
  elsif tg_table_name in ('profiles', 'user_preferences', 'user_follows',
      'user_favorites', 'user_events', 'user_fanclubs', 'notifications') then
    v_subject := new.user_id;
  elsif tg_table_name = 'posts' then
    v_subject := new.author_id;
  elsif tg_table_name = 'messages' then
    v_subject := new.sender_id;
  elsif tg_table_name = 'reviews' then
    v_subject := new.reviewer_id;
  elsif tg_table_name = 'reports' then
    v_subject := new.reporter_id;
  elsif tg_table_name = 'claim_codes' then
    v_subject := new.claimer_id;
  else
    return new;
  end if;

  if v_subject is not null
    and public.is_user_deletion_in_progress(v_subject) then
    raise exception '帳號刪除進行中，暫時無法寫入';
  end if;
  return new;
end;
$$;

create trigger trg_profiles_guard_deletion
  before insert or update on public.profiles
  for each row execute function public.guard_deletion_in_progress();
create trigger trg_user_preferences_guard_deletion
  before insert or update on public.user_preferences
  for each row execute function public.guard_deletion_in_progress();
create trigger trg_user_follows_guard_deletion
  before insert or update on public.user_follows
  for each row execute function public.guard_deletion_in_progress();
create trigger trg_user_favorites_guard_deletion
  before insert or update on public.user_favorites
  for each row execute function public.guard_deletion_in_progress();
create trigger trg_user_events_guard_deletion
  before insert or update on public.user_events
  for each row execute function public.guard_deletion_in_progress();
create trigger trg_user_fanclubs_guard_deletion
  before insert or update on public.user_fanclubs
  for each row execute function public.guard_deletion_in_progress();
create trigger trg_notifications_guard_deletion
  before insert or update on public.notifications
  for each row execute function public.guard_deletion_in_progress();
create trigger trg_posts_guard_deletion
  before insert or update on public.posts
  for each row execute function public.guard_deletion_in_progress();
create trigger trg_messages_guard_deletion
  before insert or update on public.messages
  for each row execute function public.guard_deletion_in_progress();
create trigger trg_conversations_guard_deletion
  before insert or update on public.conversations
  for each row execute function public.guard_deletion_in_progress();
create trigger trg_reviews_guard_deletion
  before insert or update on public.reviews
  for each row execute function public.guard_deletion_in_progress();
create trigger trg_reports_guard_deletion
  before insert or update on public.reports
  for each row execute function public.guard_deletion_in_progress();
create trigger trg_claim_codes_guard_deletion
  before insert or update on public.claim_codes
  for each row execute function public.guard_deletion_in_progress();

-- ------------------------------------------------------------
-- 頭像路徑驗證（S0-L4／B03）
-- 路徑必須由伺服器端從 JWT 的 user_id 派生：格式為
-- <user_id>/<檔名>，檔名為單一段（不得含 /、..、反斜線），
-- 不接受絕對路徑、前綴不符、他人前綴、任意路徑。
-- 本函數為純格式驗證，不讀資料；bucket 固定為 avatars，
-- 由呼叫端（Edge Function 以 from('avatars') 操作）保證。
-- ------------------------------------------------------------
create or replace function public.validate_avatar_path(p_user_id uuid, p_path text)
returns boolean
language sql
immutable
as $$
  select p_user_id is not null
    and p_path is not null
    -- 前綴須為 <user_id>/（與呼叫者 JWT 的 sub 完全一致）
    and starts_with(p_path, p_user_id::text || '/')
    -- 檔名須為單一段：前綴之後不得再有 /
    and position('/' in substring(p_path from length(p_user_id::text) + 2)) = 0
    -- 檔名不得為空、不得含 .. 或反斜線、不得首尾含空白
    --（首尾空白檔名在不同儲存後端／客戶端的處理不一致，
    -- 易造成資料列與檔案本體對不上的歧義，故拒絕）
    -- 檔名亦不得為單一 . 或 ..（F-R5 修復：'.' 不含 /、..、
    -- 反斜線與首尾空白，舊版會通過；avatars/<user_id>/. 並非
    -- 有效檔案。'..' 本已由 '%..%' 拒絕，此處一併明示。）
    and length(p_path) > length(p_user_id::text) + 1
    and substring(p_path from length(p_user_id::text) + 2) not in ('.', '..')
    and p_path not like '%..%'
    -- 檔名不得含反斜線（N-R1 修復）：舊版 LIKE 模式 '%\%' 的語義
    -- 為「以 % 結尾」（\% 為字面 %），既不匹配反斜線也不匹配 %，
    -- 與註解及 TS 版 validateAvatarPath（拒反斜線、允 %）分歧。
    -- 改以 position(chr(92)) 檢查：chr(92) 即反斜線，不依賴
    -- 字面量跳脫設定；% 在 Storage 物件名中無害，兩版皆允許
    --（舊版誤拒結尾為 % 的路徑亦隨之修正）。
    and position(chr(92) in p_path) = 0
    and btrim(substring(p_path from length(p_user_id::text) + 2))
      = substring(p_path from length(p_user_id::text) + 2);
$$;

-- ------------------------------------------------------------
-- 伺服器端派生的頭像路徑清單（S0-L4）
-- 只准 service_role 呼叫：從 storage.objects 讀出該帳號在
-- avatars bucket 下的全部物件相對路徑，供 Edge Function 步驟 5
-- 刪檔與寫入任務快照用；前端傳入的路徑一律忽略。
-- ------------------------------------------------------------
create or replace function public.avatar_paths_for_user(p_user_id uuid)
returns text[]
language plpgsql
security definer
set search_path = public
as $$
declare
  v_paths text[];
begin
  if coalesce((auth.jwt() ->> 'role'), '') <> 'service_role' then
    raise exception '只有 service_role 可以查詢頭像路徑';
  end if;
  select coalesce(array_agg(name order by name), '{}') into v_paths
  from storage.objects
  where bucket_id = 'avatars' and name like p_user_id::text || '/%';
  return v_paths;
end;
$$;

alter function public.avatar_paths_for_user(uuid) owner to service_role;

-- ------------------------------------------------------------
-- 孤兒頭像前綴清單（S0-L4 管理員發現路徑）
-- 列出 avatars bucket 內無對應 auth.users 列的物件前綴
--（即帳號已刪、檔案殘留的孤兒頭像），供管理員按手冊清理。
-- 只准 service_role 呼叫。
-- ------------------------------------------------------------
create or replace function public.list_orphan_avatar_prefixes()
returns setof text
language plpgsql
security definer
set search_path = public
as $$
begin
  if coalesce((auth.jwt() ->> 'role'), '') <> 'service_role' then
    raise exception '只有 service_role 可以查詢孤兒頭像';
  end if;
  return query
    select distinct split_part(name, '/', 1)
    from storage.objects
    where bucket_id = 'avatars'
      and split_part(name, '/', 1) not in (select id::text from auth.users);
end;
$$;

alter function public.list_orphan_avatar_prefixes() owner to service_role;

-- ------------------------------------------------------------
-- 建立／恢復刪除任務（冪等入口，第 1 步）
-- 只准 service_role 呼叫（Edge Function 持 service_role 金鑰）。
-- 參數：
--   p_reauth_verified_at：前端再驗證完成的時間；須在呼叫前
--     10 分鐘內（REAUTH_MAX_AGE，A02 §2.6 建議 10 分鐘），
--     過期即拒（REAUTH_REQUIRED），不得以舊驗證刪帳號。
--   p_max_attempts：任務重試上限（預設 3，含首次；有界重試，
--     超過轉人工處理，不得無限重試）。
-- 行為：
--   同一 (user_id, idempotency_key) 重複呼叫：
--     任務已 completed → 回傳已完成（冪等成功，不建新任務、不重跑）；
--     任務 failed 且 attempts < max_attempts → attempts+1，
--       狀態恢復到各階段對應的進度（由 stage_* 推導），繼續重試；
--     任務 failed 且已達上限 → 拋錯（重試次數已達上限）；
--     任務進行中 → 拋錯（DELETION_IN_PROGRESS，並行請求）。
--   不同冪等鍵、但該帳號已有進行中任務 → 拋錯
--     （DELETION_IN_PROGRESS）。
--   無進行中任務 → 建新任務（attempts=1，status='started'）。
-- 並行安全：先取使用者建議鎖（與 anonymize_user 相同做法），
-- 再加部分唯一索引（同一帳號只能有一個進行中任務）雙重防線。
-- 回傳 jsonb：{job_id, user_id, status, attempts, resumed,
--   already_completed}。
-- ------------------------------------------------------------
create or replace function public.start_deletion_job(
  p_user_id uuid,
  p_idempotency_key text,
  p_reauth_verified_at timestamptz,
  p_max_attempts int default 3
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_job public.account_deletion_jobs%rowtype;
  v_restored_status text;
begin
  if coalesce((auth.jwt() ->> 'role'), '') <> 'service_role' then
    raise exception '只有 service_role 可以建立刪除任務';
  end if;

  -- 同一帳號不可並行建立／恢復任務（建議鎖，交易結束釋放）
  perform pg_advisory_xact_lock(20261210, hashtext(p_user_id::text));

  -- 再驗證有效期：須在 10 分鐘內（建議閾值，見 A02 §2.6；
  -- 允許 1 分鐘時鐘偏差），過期或缺失即拒，Edge Function
  -- 收到後回 REAUTH_REQUIRED，不做任何寫入。
  if p_reauth_verified_at is null
    or p_reauth_verified_at < now() - interval '10 minutes'
    or p_reauth_verified_at > now() + interval '1 minute' then
    raise exception 'REAUTH_REQUIRED：請重新輸入密碼確認身份';
  end if;

  if p_idempotency_key is null or btrim(p_idempotency_key) = '' then
    raise exception '缺少冪等鍵';
  end if;
  if p_max_attempts is null or p_max_attempts < 1 or p_max_attempts > 5 then
    raise exception '重試上限須在 1 至 5 之間';
  end if;

  -- 同一冪等鍵已有任務：冪等重放／恢復，不建新任務。
  select * into v_job
  from public.account_deletion_jobs
  where user_id = p_user_id and idempotency_key = p_idempotency_key;

  if found then
    if v_job.status = 'completed' then
      return jsonb_build_object(
        'job_id', v_job.id, 'user_id', p_user_id,
        'status', 'completed', 'attempts', v_job.attempts,
        'resumed', false, 'already_completed', true);
    end if;
    if v_job.status <> 'failed' then
      raise exception 'DELETION_IN_PROGRESS：帳號刪除進行中，請稍候';
    end if;
    -- failed 任務：次數已達上限即拒（有界重試，超過轉人工處理）
    if v_job.attempts >= v_job.max_attempts then
      raise exception 'MAX_ATTEMPTS_EXCEEDED：重試次數已達上限，請聯絡管理員';
    end if;
    -- 由各階段狀態推導恢復點（失敗停在哪一步就從哪一步繼續，
    -- 已完成的階段不重跑：anonymize 重複呼叫視為成功、Auth 已刪
    -- 則跳過、頭像已刪則 list 驗證通過即視為成功，見 A02 §2.6）。
    -- 頭像分支的前提（N-R2）：advance 轉 failed 時保留轉換前的
    -- manual_required（見 advance 的 stage_avatar 分支），本
    -- CASE 才看得到它；否則 avatar_pending_manual 恢復分支經
    -- RPC 無法到達。
    v_restored_status := case
      when v_job.stage_avatar = 'manual_required' then 'avatar_pending_manual'
      when v_job.stage_avatar = 'done' then 'avatar_cleaned'
      when v_job.stage_auth = 'done' then 'auth_deleted'
      when v_job.stage_anonymize = 'done' then 'anonymized'
      when v_job.stage_sessions = 'done' then 'sessions_revoked'
      else 'started'
    end;
    update public.account_deletion_jobs
    set status = v_restored_status,
        attempts = v_job.attempts + 1,
        reauth_verified_at = p_reauth_verified_at,
        error_code = null,
        error_detail = null,
        failed_at = null,
        updated_at = now()
    where id = v_job.id;
    return jsonb_build_object(
      'job_id', v_job.id, 'user_id', p_user_id,
      'status', v_restored_status, 'attempts', v_job.attempts + 1,
      'resumed', true, 'already_completed', false);
  end if;

  -- 不同冪等鍵、但已有進行中任務：並行刪除請求，拒絕。
  if exists (select 1 from public.account_deletion_jobs
             where user_id = p_user_id
               and status not in ('completed', 'failed')) then
    raise exception 'DELETION_IN_PROGRESS：帳號刪除進行中，請稍候';
  end if;

  -- 帳號須存在（Auth 帳號已刪者不得再開新任務；已完成任務的
  -- 冪等重放已在上方處理，不受此限）。
  if not exists (select 1 from auth.users where id = p_user_id) then
    raise exception '找不到 Auth 使用者：%', p_user_id;
  end if;

  insert into public.account_deletion_jobs
    (user_id, idempotency_key, status, attempts, max_attempts, reauth_verified_at)
  values (p_user_id, p_idempotency_key, 'started', 1, p_max_attempts, p_reauth_verified_at)
  returning * into v_job;

  return jsonb_build_object(
    'job_id', v_job.id, 'user_id', p_user_id,
    'status', 'started', 'attempts', 1,
    'resumed', false, 'already_completed', false);
end;
$$;

alter function public.start_deletion_job(uuid, text, timestamptz, int) owner to service_role;

-- ------------------------------------------------------------
-- 推進刪除任務（條件 UPDATE，防並行競態）
-- 只准 service_role 呼叫（Edge Function 每完成一步呼叫一次）。
-- 以 (job_id, user_id, expected_status) 為條件更新：行鎖
--（FOR UPDATE）＋狀態比對，預期狀態不符即回 ok=false
--（STATUS_CONFLICT），不覆寫他人已推進的狀態；兩個並行的
-- Edge Function 實例不會把同一任務推向兩個不同狀態。
-- 狀態轉換表（非法轉換回 INVALID_TRANSITION）：
--   started → sessions_revoked／failed
--   sessions_revoked → anonymized／failed
--   anonymized → auth_deleted／failed
--   auth_deleted → avatar_cleaned／avatar_pending_manual／failed
--   avatar_cleaned → completed
--   avatar_pending_manual → completed／failed
-- 階段與整體狀態須一致（例如轉 anonymized 時 stage_anonymize
-- 須為 done；轉 failed 時階段須為 failed；轉 completed 時
-- stage_avatar 須為 done）。p_avatar_paths 若提供，逐一以
-- validate_avatar_path 驗證後寫入任務快照（伺服器端派生，
-- 不接受未驗證路徑）。
-- 回傳 jsonb：{ok, job_id, status, current_status, error_code}。
-- ------------------------------------------------------------
create or replace function public.advance_deletion_job(
  p_job_id uuid,
  p_user_id uuid,
  p_expected_status text,
  p_new_status text,
  p_stage text,
  p_stage_status text,
  p_error_code text default null,
  p_error_detail text default null,
  p_avatar_attempts int default null,
  p_avatar_paths text[] default null
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_job public.account_deletion_jobs%rowtype;
  v_allowed boolean;
  v_path text;
begin
  if coalesce((auth.jwt() ->> 'role'), '') <> 'service_role' then
    raise exception '只有 service_role 可以推進刪除任務';
  end if;

  -- 行鎖：同一任務的兩個推進請求序列化，後到者看到新狀態後
  -- 以 STATUS_CONFLICT 回覆，不覆寫。
  select * into v_job
  from public.account_deletion_jobs
  where id = p_job_id
  for update;

  if not found then
    return jsonb_build_object('ok', false, 'job_id', p_job_id,
      'status', null, 'current_status', null,
      'error_code', 'JOB_NOT_FOUND');
  end if;
  if v_job.user_id <> p_user_id then
    return jsonb_build_object('ok', false, 'job_id', p_job_id,
      'status', v_job.status, 'current_status', v_job.status,
      'error_code', 'USER_MISMATCH');
  end if;
  if v_job.status <> p_expected_status then
    return jsonb_build_object('ok', false, 'job_id', p_job_id,
      'status', v_job.status, 'current_status', v_job.status,
      'error_code', 'STATUS_CONFLICT');
  end if;

  -- 狀態轉換表
  v_allowed := case
    when p_expected_status = 'started' and p_new_status in ('sessions_revoked', 'failed') then true
    when p_expected_status = 'sessions_revoked' and p_new_status in ('anonymized', 'failed') then true
    when p_expected_status = 'anonymized' and p_new_status in ('auth_deleted', 'failed') then true
    when p_expected_status = 'auth_deleted' and p_new_status in ('avatar_cleaned', 'avatar_pending_manual', 'failed') then true
    when p_expected_status = 'avatar_cleaned' and p_new_status = 'completed' then true
    when p_expected_status = 'avatar_pending_manual' and p_new_status in ('completed', 'failed') then true
    else false
  end;
  if not v_allowed then
    return jsonb_build_object('ok', false, 'job_id', p_job_id,
      'status', v_job.status, 'current_status', v_job.status,
      'error_code', 'INVALID_TRANSITION');
  end if;

  -- 階段與整體狀態須一致
  if p_stage not in ('sessions', 'anonymize', 'auth', 'avatar')
    or p_stage_status not in ('pending', 'in_progress', 'done', 'failed', 'manual_required') then
    return jsonb_build_object('ok', false, 'job_id', p_job_id,
      'status', v_job.status, 'current_status', v_job.status,
      'error_code', 'INVALID_STAGE');
  end if;
  if p_new_status = 'failed' and p_stage_status <> 'failed' then
    return jsonb_build_object('ok', false, 'job_id', p_job_id,
      'status', v_job.status, 'current_status', v_job.status,
      'error_code', 'INVALID_STAGE');
  end if;
  if p_new_status = 'sessions_revoked'
    and not (p_stage = 'sessions' and p_stage_status = 'done') then
    return jsonb_build_object('ok', false, 'job_id', p_job_id,
      'status', v_job.status, 'current_status', v_job.status,
      'error_code', 'INVALID_STAGE');
  end if;
  if p_new_status = 'anonymized'
    and not (p_stage = 'anonymize' and p_stage_status = 'done') then
    return jsonb_build_object('ok', false, 'job_id', p_job_id,
      'status', v_job.status, 'current_status', v_job.status,
      'error_code', 'INVALID_STAGE');
  end if;
  if p_new_status = 'auth_deleted'
    and not (p_stage = 'auth' and p_stage_status = 'done') then
    return jsonb_build_object('ok', false, 'job_id', p_job_id,
      'status', v_job.status, 'current_status', v_job.status,
      'error_code', 'INVALID_STAGE');
  end if;
  if p_new_status = 'avatar_cleaned'
    and not (p_stage = 'avatar' and p_stage_status = 'done') then
    return jsonb_build_object('ok', false, 'job_id', p_job_id,
      'status', v_job.status, 'current_status', v_job.status,
      'error_code', 'INVALID_STAGE');
  end if;
  if p_new_status = 'avatar_pending_manual'
    and not (p_stage = 'avatar' and p_stage_status = 'manual_required') then
    return jsonb_build_object('ok', false, 'job_id', p_job_id,
      'status', v_job.status, 'current_status', v_job.status,
      'error_code', 'INVALID_STAGE');
  end if;
  if p_new_status = 'completed'
    and not (p_stage = 'avatar' and p_stage_status in ('done', 'manual_required')) then
    return jsonb_build_object('ok', false, 'job_id', p_job_id,
      'status', v_job.status, 'current_status', v_job.status,
      'error_code', 'INVALID_STAGE');
  end if;
  -- 注意：轉 completed 時不覆寫 stage_avatar——從 avatar_cleaned
  -- 來者保持 done，從 avatar_pending_manual 來者保持
  -- manual_required（頭像仍待人工清理，completed 只代表帳號刪除
  -- 本身完成；管理員以 mark_avatar_manual_cleaned 補清理後，
  -- 階段才會翻為 done）。見下方 UPDATE 的 stage_avatar 分支。

  -- 頭像重試有界：傳入的 avatar_attempts 不得超過上限
  --（Edge Function 首次＋重試一次＝2；超過即拒，轉人工處理）。
  if p_avatar_attempts is not null
    and p_avatar_attempts > v_job.avatar_max_attempts then
    return jsonb_build_object('ok', false, 'job_id', p_job_id,
      'status', v_job.status, 'current_status', v_job.status,
      'error_code', 'AVATAR_MAX_ATTEMPTS_EXCEEDED');
  end if;

  -- 頭像路徑快照：逐一驗證（前綴須為該帳號、單一段檔名）
  if p_avatar_paths is not null then
    foreach v_path in array p_avatar_paths loop
      if not public.validate_avatar_path(p_user_id, v_path) then
        return jsonb_build_object('ok', false, 'job_id', p_job_id,
          'status', v_job.status, 'current_status', v_job.status,
          'error_code', 'INVALID_AVATAR_PATH');
      end if;
    end loop;
  end if;

  update public.account_deletion_jobs
  set status = p_new_status,
      stage_sessions = case when p_stage = 'sessions' then p_stage_status else stage_sessions end,
      stage_anonymize = case when p_stage = 'anonymize' then p_stage_status else stage_anonymize end,
      stage_auth = case when p_stage = 'auth' then p_stage_status else stage_auth end,
      stage_avatar = case
        -- 轉 completed 時不覆寫階段（見上方驗證段註解）：從
        -- avatar_cleaned 來者保持 done，從 avatar_pending_manual
        -- 來者保持 manual_required，人工清理信號不丟失。
        when p_new_status = 'completed' then stage_avatar
        -- N-R2 修復：轉 failed 時亦保留轉換前的 manual_required
        --（只可能來自 avatar_pending_manual，其餘狀態的
        -- stage_avatar 不可能是 manual_required）。舊版以
        -- p_stage_status='failed' 蓋掉它，start_deletion_job
        -- 的恢復 CASE 便永遠看不到 manual_required、無法恢復
        -- 為 avatar_pending_manual，該分支經 RPC 無法到達；
        -- 與轉 completed 保留 manual_required 同一理由——
        -- 人工清理信號在失敗時仍有效，不得銷毀。其餘階段轉
        -- failed 時仍記 failed，恢復點由更早已完成的階段推導，
        -- 不受影響。
        when p_new_status = 'failed' and stage_avatar = 'manual_required' then 'manual_required'
        when p_stage = 'avatar' then p_stage_status else stage_avatar end,
      sessions_revoked_at = case
        when p_stage = 'sessions' and p_stage_status = 'done' then now()
        else sessions_revoked_at end,
      anonymized_at = case
        when p_stage = 'anonymize' and p_stage_status = 'done' then now()
        else anonymized_at end,
      auth_deleted_at = case
        when p_stage = 'auth' and p_stage_status = 'done' then now()
        else auth_deleted_at end,
      avatar_cleaned_at = case
        when p_stage = 'avatar' and p_stage_status = 'done' then now()
        else avatar_cleaned_at end,
      avatar_attempts = coalesce(p_avatar_attempts, avatar_attempts),
      avatar_paths = coalesce(p_avatar_paths, avatar_paths),
      -- 失敗時記錯誤碼；轉 avatar_pending_manual 時亦記錯誤碼
      --（AVATAR_DELETE_FAILED，供管理員發現待清理頭像）；
      -- 從 avatar_pending_manual 完成時保留該錯誤碼，其餘
      -- 成功轉換清掉錯誤碼。
      error_code = case
        when p_new_status in ('failed', 'avatar_pending_manual') then p_error_code
        when p_new_status = 'completed' and p_expected_status = 'avatar_pending_manual' then error_code
        else null end,
      error_detail = case
        when p_new_status in ('failed', 'avatar_pending_manual') then p_error_detail
        when p_new_status = 'completed' and p_expected_status = 'avatar_pending_manual' then error_detail
        else null end,
      completed_at = case when p_new_status = 'completed' then now() else completed_at end,
      failed_at = case when p_new_status = 'failed' then now() else null end,
      updated_at = now()
  where id = p_job_id;

  return jsonb_build_object('ok', true, 'job_id', p_job_id,
    'status', p_new_status, 'current_status', p_new_status,
    'error_code', null);
end;
$$;

alter function public.advance_deletion_job(uuid, uuid, text, text, text, text, text, text, int, text[]) owner to service_role;

-- ------------------------------------------------------------
-- 管理員手動清理頭像（S0-L4 人工路徑，B03）
-- 前置：管理員已在 Dashboard → Storage → avatars bucket 依任務
-- 快照（avatar_paths）手動刪除殘留檔案（見成果文件手冊）。
-- 本函數只准 service_role 呼叫；要求任務狀態為
-- avatar_pending_manual，清理路徑須逐一驗證（前綴為該帳號、
-- 且在任務快照內——絕不接受快照外的任意路徑）；通過後階段
-- avatar 記 done、整體狀態記 completed，並補一筆 audit_log
--（動作 avatar_manual_cleanup，行為人 NULL＝服務端／管理員操作，
-- 目標以假名化識別碼呈現，不寫原始 UUID——S0-L3 假名化，
-- 見 0009；p_target_pseudonym 由呼叫方以
-- audit_pseudonym(使用者 UUID, 金鑰, 版本) 算出後傳入，
-- 格式須為 psn:v<版本>:<64 位 hex>，不符即拒絕）。
-- 依賴：0009 的 audit_log.target_pseudonym／
-- target_pseudonym_key_version 欄位（套用順序 0009 → 0010）。
-- ------------------------------------------------------------
create or replace function public.mark_avatar_manual_cleaned(
  p_job_id uuid,
  p_user_id uuid,
  p_cleaned_paths text[],
  p_target_pseudonym text
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_job public.account_deletion_jobs%rowtype;
  v_path text;
  v_version int;
begin
  if coalesce((auth.jwt() ->> 'role'), '') <> 'service_role' then
    raise exception '只有 service_role 可以記錄手動清理';
  end if;

  select * into v_job
  from public.account_deletion_jobs
  where id = p_job_id
  for update;

  if not found then
    return jsonb_build_object('ok', false, 'job_id', p_job_id,
      'status', null, 'current_status', null,
      'error_code', 'JOB_NOT_FOUND');
  end if;
  if v_job.user_id <> p_user_id then
    return jsonb_build_object('ok', false, 'job_id', p_job_id,
      'status', v_job.status, 'current_status', v_job.status,
      'error_code', 'USER_MISMATCH');
  end if;
  if v_job.status <> 'avatar_pending_manual' then
    return jsonb_build_object('ok', false, 'job_id', p_job_id,
      'status', v_job.status, 'current_status', v_job.status,
      'error_code', 'STATUS_CONFLICT');
  end if;

  -- 假名格式驗證（S0-L3）：須為 psn:v<版本>:<64 位 hex>；
  -- 原始 UUID 不得寫入 audit_log 目標欄位。
  if p_target_pseudonym is null
    or p_target_pseudonym !~ '^psn:v[0-9]+:[0-9a-f]{64}$' then
    return jsonb_build_object('ok', false, 'job_id', p_job_id,
      'status', v_job.status, 'current_status', v_job.status,
      'error_code', 'INVALID_PSEUDONYM');
  end if;
  v_version := substring(p_target_pseudonym from '^psn:v([0-9]+):')::int;

  -- 清理路徑逐一驗證：前綴須為該帳號，且須在任務快照內
  --（快照外的任意路徑一律拒絕，防誤刪他人檔案）。
  if p_cleaned_paths is null or array_length(p_cleaned_paths, 1) is null then
    return jsonb_build_object('ok', false, 'job_id', p_job_id,
      'status', v_job.status, 'current_status', v_job.status,
      'error_code', 'INVALID_AVATAR_PATH');
  end if;
  foreach v_path in array p_cleaned_paths loop
    if not public.validate_avatar_path(p_user_id, v_path)
      or not (v_path = any (v_job.avatar_paths)) then
      return jsonb_build_object('ok', false, 'job_id', p_job_id,
        'status', v_job.status, 'current_status', v_job.status,
        'error_code', 'INVALID_AVATAR_PATH');
    end if;
  end loop;

  update public.account_deletion_jobs
  set stage_avatar = 'done',
      avatar_cleaned_at = now(),
      status = 'completed',
      completed_at = now(),
      updated_at = now()
  where id = p_job_id;

  insert into public.audit_log (actor_id, action, target_type, target_id, target_pseudonym, target_pseudonym_key_version)
  values (null, 'avatar_manual_cleanup', 'user', null, p_target_pseudonym, v_version);

  return jsonb_build_object('ok', true, 'job_id', p_job_id,
    'status', 'completed', 'current_status', 'completed',
    'error_code', null);
end;
$$;

alter function public.mark_avatar_manual_cleaned(uuid, uuid, text[], text) owner to service_role;

-- ------------------------------------------------------------
-- 執行權：刪除任務 RPC 只准 service_role（Edge Function 持
-- service_role 金鑰呼叫）。0007 的預設授權會自動放行
-- anon／authenticated，此處立即收回（與 0008 的 anonymize_user
-- 相同做法；日後若 DROP＋CREATE 重建本檔函數，須重複 REVOKE）。
-- 例外：is_user_deletion_in_progress、guard_deletion_in_progress、
-- validate_avatar_path 須由一般使用者寫入時經觸發器呼叫，
-- 保留執行權（見各函數註解；前兩者不讀敏感資料、後者為純驗證）。
-- ------------------------------------------------------------
revoke execute on function public.start_deletion_job(uuid, text, timestamptz, int) from public, anon, authenticated;
grant execute on function public.start_deletion_job(uuid, text, timestamptz, int) to service_role;
revoke execute on function public.advance_deletion_job(uuid, uuid, text, text, text, text, text, text, int, text[]) from public, anon, authenticated;
grant execute on function public.advance_deletion_job(uuid, uuid, text, text, text, text, text, text, int, text[]) to service_role;
revoke execute on function public.mark_avatar_manual_cleaned(uuid, uuid, text[], text) from public, anon, authenticated;
grant execute on function public.mark_avatar_manual_cleaned(uuid, uuid, text[], text) to service_role;
revoke execute on function public.avatar_paths_for_user(uuid) from public, anon, authenticated;
grant execute on function public.avatar_paths_for_user(uuid) to service_role;
revoke execute on function public.list_orphan_avatar_prefixes() from public, anon, authenticated;
grant execute on function public.list_orphan_avatar_prefixes() to service_role;

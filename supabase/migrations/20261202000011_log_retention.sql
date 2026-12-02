-- ============================================================
-- CHASING V0.2 / 階段 B
-- 0011：S0-L6 安全日誌 90 天保留期限（DECISIONS.md S0-L6，已批准）
-- 來源：STAGE-B-PREP.md §1（期限規則、清理對象清單、方案 A／B、dry-run 驗收標準）
--
-- 規則摘要：
--   一般安全日誌（audit_log，含 Edge Function 刪除流程寫入的稽核列）
--   預設保留 90 天（自 created_at 起算），到期清理。
--   例外保留須逐筆成立，每筆三項缺一不可：理由、覆核日期、解除條件；
--   缺任一項者視為應清理，不得例外保留。覆核日期到期未覆核者視為
--   應清理（不得靜默續留）；解除條件到期（release_due_at 已過）者可刪。
--   覆核日期上限（F-RV-01，協調員定案）：最長不得超過例外建立日起
--   365 天（CHECK 約束強制）；續留須重新登記理由並設新覆核日期，
--   每次續留亦不超過建立日＋365 天（續留守衛強制理由在案）。
--   錨點保護（F-RV-06）：created_at 是上限的錨點，觸發器強制 INSERT
--   時覆寫為 now()、UPDATE 時拒絕改寫——否則指定未來建立日即可使
--   上限實質無界（重審 RV2-365-B 重現：距今 729 天仍可寫入）。
--   例外變更留痕（F-RV-02）：retention_exceptions 有 updated_at／
--   updated_by（觸發器維護），新增／續留／解除皆寫入 audit_log
--   （retention_exception_created／_updated／_released，內容最小化，
--   不含原始日誌 UUID 與理由文字）。
--   並行安全（F-RV-03）：清理函數開頭鎖 retention_exceptions
--   （SHARE MODE），清理期間的例外寫入阻塞至清理提交，DELETE 執行
--   期間提交的例外不再被靜默刪除。
--
-- 例外記錄存放位置定案：獨立小表 public.retention_exceptions
-- （每筆例外對應一筆 audit_log 列，log_id 唯一），不塞進 audit_log。
-- 理由：audit_log 是只寫不改的稽核表（無 UPDATE／DELETE 政策），例外
-- 需要更新（續留／延後覆核）與解除（刪除例外列），不適合放在
-- append-only 的稽核表裡；獨立表可直接查詢、加索引、設 RLS。
-- 查詢方式：select * from public.retention_exceptions
--   where log_id = '<audit_log id>'；有效性以
--   public.has_valid_retention_exception(log_id, as_of) 判斷。
--
-- 90 天適用邊界（不得誤用）：本檔只清理 audit_log。業務資料
-- （帖子、對話、評價、收藏等）依 D013 及各自產品規則保留，不進清理
-- 函數；資料庫備份不受 90 天清理影響；匿名化保留的歷史依 D013
-- 保留至爭議／稽核需求結束，不適用 90 天自動清理；已刪除帳號的
-- 殘留孤兒頭像依 S0-L4 人工清理，發現即清理，不等 90 天。
--
-- 清理機制定案：先落地保底方案 B（管理員手動執行 SQL＋手冊，
-- 手冊見 b04-results.md「待合併文件文字」）；方案 A（Edge Function
-- ＋GitHub Actions 每月觸發）本輪只做設計與觸發鑑權方案說明
-- （見 b04-results.md「方案 A 設計」），不寫觸發用的 Edge Function
-- 程式碼——待 Edge Function 基礎（A02）穩定後再接。方案 B 永遠
-- 保留為方案 A 故障時的備援。
--
-- 回滾：另立新 migration，以 DROP FUNCTION／DROP TABLE 還原，
-- 不可直接修改已套用的 migration 檔。
-- ============================================================

-- ------------------------------------------------------------
-- retention_exceptions：例外保留記錄（獨立小表）
-- 一筆例外對應一筆 audit_log 列（log_id 唯一），逐筆成立。
-- 三項必填（以清理函數的判斷為準，見下方說明）：
--   reason            理由（何事、為何須保留）
--   review_due_at     覆核日期（下次覆核何時；到期未覆核即應清理）
--   release_condition 解除條件（何種情況到期可刪，例如爭議結案後 30 天）
-- 第四欄 release_due_at（可空）：解除條件可機器判斷的到期日。
--   有填且已過者，例外失效（解除條件到期可刪）；未填者以覆核日期
--   為唯一到期防線。管理員應在解除條件具體化時（例如爭議結案日
--   確定）補填此欄，否則解除條件到期無法自動判斷。
-- 注意：三項欄位刻意不設 NOT NULL——缺項的例外必須能寫入，清理
-- 函數才會將其判為無效並計入「應清理」（見 STAGE-B-PREP §1.4
-- 驗收標準第 3 點與草稿 D-B02）；寫入缺項例外時觸發器會發 NOTICE
-- 提醒建立者補齊，而非直接拒絕寫入。
-- ------------------------------------------------------------
create table if not exists public.retention_exceptions (
  id uuid primary key default gen_random_uuid(),
  log_id uuid not null unique references public.audit_log (id) on delete cascade,
  reason text,
  review_due_at timestamptz,
  release_condition text,
  release_due_at timestamptz,
  created_by uuid references auth.users (id) on delete set null,
  created_at timestamptz not null default now(),
  -- F-RV-02（例外變更留痕）：最後修改時間與修改者，由觸發器
  -- trg_retention_exceptions_maintain_updated 維護（updated_by 取
  -- 當前身份 auth.uid()；經 Dashboard SQL Editor 直接操作時無 JWT，
  -- updated_by 為 NULL，屬實記錄）。
  updated_at timestamptz not null default now(),
  updated_by uuid references auth.users (id) on delete set null,
  -- F-RV-01（覆核日期上限，協調員定案）：覆核日期最長不得超過例外
  -- 建立日起 365 天；超過者 INSERT 與 UPDATE 皆拒絕（見下方觸發器
  -- guard_retention_exception_renewal 的續留規則：續留須重新登記
  -- 理由並設新覆核日期，每次續留亦不超過建立日＋365 天）。
  -- F-RV-06（錨點保護）：created_at 由觸發器
  -- maintain_retention_exception_updated 鎖定（INSERT 覆寫為 now()、
  -- UPDATE 拒絕改寫），本 CHECK 的錨點才不會被未來日期操縱。
  constraint retention_exceptions_review_within_365d
    check (review_due_at is null
           or review_due_at <= created_at + interval '365 days')
);

-- 覆核到期查詢（管理員每月檢查即將到期的例外）與解除到期查詢用。
create index if not exists idx_retention_exceptions_review_due
  on public.retention_exceptions (review_due_at);
create index if not exists idx_retention_exceptions_release_due
  on public.retention_exceptions (release_due_at);

-- 清理範圍查詢用：audit_log 以 created_at 篩選到期列。
create index if not exists idx_audit_log_created_at
  on public.audit_log (created_at);

alter table public.retention_exceptions enable row level security;

-- 僅管理員可讀寫例外記錄；普通使用者經 Data API 查不到任何例外
-- （亦無從得知哪些日誌被例外保留）。
create policy "retention_exceptions 僅管理員可讀寫"
  on public.retention_exceptions
  for all
  using (public.is_admin())
  with check (public.is_admin());

-- ------------------------------------------------------------
-- retention_cleanup_runs：清理執行紀錄（每次實際清理一列）
-- 用途：管理員每月核對「上次清理時間」（方案 A 靜默停擺的告警信號，
-- 見 STAGE-B-PREP §1.3）；dry-run 不寫入本表（純讀不寫）。
-- deleted_by_action：每動作刪除筆數（jsonb，動作名 → 筆數）。
-- 只由清理函數以 service_role／postgres 寫入，不開放 API 寫入。
-- ------------------------------------------------------------
create table if not exists public.retention_cleanup_runs (
  id uuid primary key default gen_random_uuid(),
  run_at timestamptz not null default now(),
  dry_run boolean not null,
  retention_days integer not null,
  cutoff timestamptz not null,
  deleted_total bigint not null,
  deleted_by_action jsonb not null default '{}'::jsonb,
  exceptions_retained bigint not null,
  executed_by uuid references auth.users (id) on delete set null
);

create index if not exists idx_retention_cleanup_runs_run_at
  on public.retention_cleanup_runs (run_at desc);

alter table public.retention_cleanup_runs enable row level security;

-- 僅管理員可讀執行紀錄。
create policy "retention_cleanup_runs 僅管理員可讀"
  on public.retention_cleanup_runs
  for select
  using (public.is_admin());

-- 不開放任何 API 角色寫入執行紀錄（只走清理函數）。

-- ------------------------------------------------------------
-- 顯式授權（0007 模型：寬授權＋RLS 把關；chasing-dev 關閉自動授權，
-- 故新表／新函數皆須顯式授權，見 0007 檔頭說明）。
-- ------------------------------------------------------------
grant select on public.retention_exceptions to anon;
grant select, insert, update, delete on public.retention_exceptions to authenticated, service_role;
grant select on public.retention_cleanup_runs to anon;
grant select, insert, update, delete on public.retention_cleanup_runs to authenticated, service_role;

-- ------------------------------------------------------------
-- has_valid_retention_exception：判斷一筆例外是否有效
-- 有效條件（缺一不可）：
--   例外列存在，且 reason／review_due_at／release_condition 三項
--   皆非空（空白字串視同缺項），且覆核日期未過期（review_due_at
--   >= p_as_of），且解除條件到期日未填或未過期
--   （release_due_at is null or release_due_at >= p_as_of）。
-- p_as_of 預設 now()；清理函數傳入同一參考時間，確保一次清理內
-- 判斷一致（dry-run 與執行用同一 as_of 時筆數一致）。
-- ------------------------------------------------------------
create or replace function public.has_valid_retention_exception(
  p_log_id uuid,
  p_as_of timestamptz default now()
)
returns boolean
language sql
stable
set search_path = public
as $$
  select exists (
    select 1
      from public.retention_exceptions e
     where e.log_id = p_log_id
       and nullif(btrim(coalesce(e.reason, '')), '') is not null
       and e.review_due_at is not null
       and nullif(btrim(coalesce(e.release_condition, '')), '') is not null
       and e.review_due_at >= p_as_of
       and (e.release_due_at is null or e.release_due_at >= p_as_of)
  );
$$;

-- ------------------------------------------------------------
-- warn_incomplete_retention_exception：缺項例外寫入提醒
-- 例外三項缺一不可；缺項者清理時視為無效（對應日誌仍會被清理）。
-- 此觸發器只發 NOTICE 提醒建立者補齊，不拒絕寫入——拒絕寫入會使
-- dry-run 無法呈現「缺項即清理」的行為，且管理員可能須先建缺項
-- 例外再補資料；真正的強制點是清理函數的有效性判斷（單一執法點）。
-- ------------------------------------------------------------
create or replace function public.warn_incomplete_retention_exception()
returns trigger
language plpgsql
set search_path = public
as $$
begin
  if nullif(btrim(coalesce(new.reason, '')), '') is null
     or new.review_due_at is null
     or nullif(btrim(coalesce(new.release_condition, '')), '') is null then
    raise notice '例外保留記錄（log_id=%）缺少理由／覆核日期／解除條件其中一項，清理時將視為無效，對應日誌仍會被清理，請補齊', new.log_id;
  end if;
  return new;
end;
$$;

create trigger trg_retention_exceptions_warn_incomplete
  before insert or update on public.retention_exceptions
  for each row execute function public.warn_incomplete_retention_exception();

-- ------------------------------------------------------------
-- maintain_retention_exception_updated：例外變更留痕（F-RV-02）
-- 每次 INSERT／UPDATE 由觸發器維護 updated_at（寫入當下時間）與
-- updated_by（當前身份 auth.uid()；無 JWT 時為 NULL）。本函數只改
-- 當筆 NEW 的欄位、不讀其他資料、非 SECURITY DEFINER。
-- F-RV-06（覆核日期 365 天上限的錨點保護）：created_at 是 CHECK
-- 約束 retention_exceptions_review_within_365d 的錨點（覆核日期
-- 最長不得超過例外建立日起 365 天）。created_at 若可由寫入方任意
-- 指定（INSERT）或改寫（UPDATE），上限即可被未來日期完整繞過
-- （重審 RV2-365-B 重現：created_at='2027-12-02'＋覆核日
-- '2028-12-01' 成功寫入，距今 729 天）。故本觸發器同時鎖定
-- created_at：INSERT 時不論指定何值一律覆寫為 now()（建立日＝
-- 寫入當下）；UPDATE 時改寫 created_at 即明確拒絕（列保持原值）。
-- ------------------------------------------------------------
create or replace function public.maintain_retention_exception_updated()
returns trigger
language plpgsql
set search_path = public
as $$
begin
  -- 直接呼叫時 PostgreSQL 在函數體執行前即以
  -- 'trigger functions can only be called as triggers' 拒絕，
  -- 故以下 tg_op is null 的防衛分支實際上不可達，僅為縱深防禦
  -- （F-RV-08 更正：先前「直接呼叫即原樣回傳」的描述不準確）。
  if tg_op is null then
    return null;
  end if;
  -- F-RV-06：鎖定 created_at（上限錨點）。
  if tg_op = 'INSERT' then
    new.created_at := now();
  elsif tg_op = 'UPDATE' then
    if new.created_at is distinct from old.created_at then
      raise exception 'created_at 不可改寫：例外建立日為覆核日期 365 天上限的機器錨點，寫入後不得更改';
    end if;
  end if;
  new.updated_at := now();
  new.updated_by := auth.uid();
  return new;
end;
$$;

create trigger trg_retention_exceptions_maintain_updated
  before insert or update on public.retention_exceptions
  for each row execute function public.maintain_retention_exception_updated();

-- ------------------------------------------------------------
-- guard_retention_exception_renewal：續留守衛（F-RV-01，協調員定案）
-- 續留＝延長覆核日期（NEW.review_due_at > OLD.review_due_at）時，
-- 須同時登記保留理由：理由為空（NULL 或空白字串）者明確拒絕寫入。
-- 覆核日期超過建立日＋365 天者已由 CHECK 約束
-- retention_exceptions_review_within_365d 擋下，本守衛只管「延長
-- 時理由不得為空」這一項（理由文字本身是否逐字改寫不強制，避免逼
-- 管理員在理由不變時做無意義改字；續留的完整流程見管理員手冊）。
-- 注意：OLD.review_due_at 為 NULL（先前缺項）時不算延長，只補填
-- 日期不觸發本守衛；缺理由的例外仍會被清理函數判為無效（單一執法點）。
-- 本函數只讀當筆 OLD／NEW、不寫其他資料、非 SECURITY DEFINER。
-- ------------------------------------------------------------
create or replace function public.guard_retention_exception_renewal()
returns trigger
language plpgsql
set search_path = public
as $$
begin
  -- 直接呼叫時 PostgreSQL 在函數體執行前即以
  -- 'trigger functions can only be called as triggers' 拒絕，
  -- 故以下 tg_op is null 的防衛分支實際上不可達，僅為縱深防禦。
  if tg_op is null then
    return null;
  end if;
  if old.review_due_at is not null
     and new.review_due_at is not null
     and new.review_due_at > old.review_due_at
     and nullif(btrim(coalesce(new.reason, '')), '') is null then
    raise exception '續留須重新登記理由：延長覆核日期時，須同時登記保留理由（理由不得為空）';
  end if;
  return new;
end;
$$;

create trigger trg_retention_exceptions_guard_renewal
  before update on public.retention_exceptions
  for each row execute function public.guard_retention_exception_renewal();

-- ------------------------------------------------------------
-- log_retention_exception_change：例外變更寫入 audit_log（F-RV-02）
-- 例外的新增／續留（UPDATE）／解除（DELETE）皆寫入 audit_log 一筆：
--   retention_exception_created／_updated／_released
--   （target_type='retention_exception'，target_id 為例外列本身的 id）。
-- 寫入內容刻意最小化：只有動作、例外列 id、行為人（auth.uid()），
-- 不含原始日誌 UUID（log_id）、不含理由／解除條件文字（理由可能含
-- 案件細節，解除條件可能含聯絡方式），沿用 B01 假名化方向——稽核
-- 鏈以例外列 id 對照 retention_exceptions（解除後例外列已刪，稽核
-- 列仍保留例外 id 與時間，可追溯「何時有例外被解除」，但無法由此
-- 反推原始日誌內容）。
-- 級聯刪除不留痕：父日誌被清理函數刪除時，例外列隨之級聯消失——
-- 這不是管理員解除例外，故不寫 retention_exception_released（以
-- 父日誌是否仍在判斷：父日誌已不在＝級聯，跳過；父日誌仍在＝管理
-- 員直接刪除例外列，記為解除）。
-- 本函數為 SECURITY DEFINER（新增，理由見下；名稱與理由亦記於
-- fix-b04-results.md）：audit_log 依 0005 設計不開放任何 API 角色
-- INSERT（只走 service_role 寫入），管理員經 Data API 新增／修改
-- 例外時，若觸發器以呼叫者身份寫 audit_log，會被 RLS 擋下、整個
-- 例外寫入失敗。為使例外變更在任何呼叫路徑下皆留痕，觸發器須以
-- 函數擁有者身份寫入（擁有者為 postgres／service_role，bypassrls）。
-- 本函數只寫固定形狀的稽核列（動作字串固定、無呼叫者控制的自由
-- 文字），除 DELETE 分支以主鍵查父日誌存在性外，不讀其他資料
-- （該檢查僅判斷父日誌是否仍在、不回傳、不寫入任何內容），無法
-- 被用來偽造任意稽核內容或洩漏資料（F-RV-08 更正：先前「不讀
-- 其他資料」的描述不準確）。
-- ------------------------------------------------------------
create or replace function public.log_retention_exception_change()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  -- 直接呼叫時 PostgreSQL 在函數體執行前即以
  -- 'trigger functions can only be called as triggers' 拒絕，
  -- 故以下 tg_op is null 的防衛分支實際上不可達，僅為縱深防禦
  -- （F-RV-08 更正：先前「直接呼叫即原樣回傳、不寫稽核列」的
  -- 描述不準確——直接呼叫根本進不了函數體）。
  if tg_op is null then
    return null;
  end if;
  if tg_op = 'INSERT' then
    insert into public.audit_log (actor_id, action, target_type, target_id)
    values (auth.uid(), 'retention_exception_created', 'retention_exception', new.id);
    return new;
  elsif tg_op = 'UPDATE' then
    insert into public.audit_log (actor_id, action, target_type, target_id)
    values (auth.uid(), 'retention_exception_updated', 'retention_exception', new.id);
    return new;
  elsif tg_op = 'DELETE' then
    -- 父日誌仍在＝管理員直接解除例外，記一筆；父日誌已不在＝級聯，
    -- 不留痕（見上方說明）。
    if exists (select 1 from public.audit_log where id = old.log_id) then
      insert into public.audit_log (actor_id, action, target_type, target_id)
      values (auth.uid(), 'retention_exception_released', 'retention_exception', old.id);
    end if;
    return old;
  end if;
  return null;
end;
$$;

create trigger trg_retention_exceptions_audit_change
  after insert or update or delete on public.retention_exceptions
  for each row execute function public.log_retention_exception_change();

-- ------------------------------------------------------------
-- cleanup_audit_logs：安全日誌清理函數（dry-run／執行共用）
-- 參數：
--   p_dry_run        true＝dry-run（預設，只輸出不刪除、不寫入）；
--                    false＝實際執行刪除。
--   p_retention_days 保留天數，預設 90 天；須介於 1～3650 天之間，
--                    避免手誤傳 0 或負數造成誤刪。
--   p_as_of          參考時間，預設 now()；測試時傳入固定時間，
--                    使 90 天邊界可精確驗證（dry-run 與執行用同一
--                    as_of 時筆數一致）。
-- 截止點：created_at < p_as_of - 保留天數。第 90 天（剛好等於截止點）
-- 的紀錄保留（< 而非 <=），第 91 天起清理。
-- 清理對象：僅 audit_log（一般安全日誌，含 Edge Function 刪除流程
-- 寫入的稽核列）。業務表、備份、匿名化保留歷史、孤兒頭像皆不在此
-- 函數清理範圍內（見檔頭「90 天適用邊界」）。
-- 執行模式：刪除到期且無有效例外的日誌；例外保留者一筆不動。
-- 刪除後寫入 retention_cleanup_runs 一列（執行紀錄，含每動作筆數）
-- 及 audit_log 一筆 retention_cleanup 摘要（target_id 指向該次
-- 執行紀錄 id），使清理本身留痕。dry-run 不寫入任何資料。
-- 授權：僅 postgres（Dashboard SQL Editor）／service_role
-- （Edge Function）／is_admin() 管理員可呼叫；其餘呼叫者明確拒絕。
-- 注意：本函數為 SECURITY DEFINER，current_user 會變成函數擁有者，
-- 故須用 session_user 判斷真正的呼叫者。
-- 並行安全（F-RV-03 修復）：函數開頭先鎖 retention_exceptions
-- （SHARE MODE），再算摘要、再 DELETE。SHARE 鎖與例外寫入所需的
-- ROW EXCLUSIVE 衝突，故清理期間任何例外新增／修改／解除都會阻塞
-- 至清理提交；摘要與 DELETE 因此看到同一份已提交的例外集合，DELETE
-- 執行期間提交的例外不再可能被靜默刪除（舊版只靠筆數核對，覆蓋不
-- 了 DELETE 執行期的寫入——READ COMMITTED 下 DELETE 陳述的快照取
-- 於陳述開始時，執行期間才提交的例外對該快照不可見，見
-- review-b04.md F-RV-03）。例外寫入方在清理提交後恢復執行：若對應
-- 日誌已被刪，寫入因外鍵失敗而明確報錯（非靜默）；若日誌仍在（例
-- 外保留者），寫入成功。筆數核對仍保留為縱深防禦（例如清理期間有
-- 其他路徑刪了 audit_log 列，實際筆數少於摘要即拋錯回滾）。
-- 殘留情境：若另一會話同時持有待刪日誌列的列鎖、又嘗試寫例外，
-- 會形成鎖等待環、觸發死鎖偵測，其中一方明確報錯（40P01）、整個
-- 交易回滾，無靜默刪除（見 fix-b04-results.md 並行測試 B04-PAR-02）。
-- ------------------------------------------------------------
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
  if session_user not in ('postgres', 'service_role')
    and not public.is_admin() then
    raise exception '只有管理員或服務角色可以執行安全日誌清理';
  end if;

  -- F-RV-03：先鎖 retention_exceptions（SHARE MODE），再算摘要。
  -- 鎖放在授權檢查之後（未授權者不持鎖、快速失敗），摘要之前（摘
  -- 要與 DELETE 看到同一份已提交的例外集合）。dry-run 亦持鎖：使
  -- dry-run 結果在隨後的執行中穩定，且例外寫入方不會在 dry-run
  -- 期間看到一半的摘要。鎖隨交易結束釋放（清理通常為單一交易）。
  lock table public.retention_exceptions in share mode;

  -- 截止點：建立早於此時間的一般日誌即到期。
  v_cutoff := p_as_of - make_interval(days => p_retention_days);

  -- 先算摘要（同一交易內的快照）：每動作一列——將刪筆數、例外保留
  -- 筆數、將刪列的最早／最晚建立日期。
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

  -- 無到期日誌時摘要為 NULL，統一為空物件，後續流程照常（回傳 0 列、
  -- 執行模式仍寫一筆 deleted_total=0 的執行紀錄）。
  v_summary := coalesce(v_summary, '{}'::jsonb);
  select coalesce(sum((v->>'to_delete')::bigint), 0),
         coalesce(sum((v->>'exceptions_retained')::bigint), 0)
    into v_expected_total, v_exceptions_total
    from jsonb_each(v_summary) as kv(k, v);

  if p_dry_run then
    -- dry-run：純查詢，不寫入任何資料（不 DELETE、不寫執行紀錄、
    -- 不寫 audit_log）。回傳每動作一列。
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

  -- 執行模式：刪除到期且無有效例外的日誌；例外保留者一筆不動。
  delete from public.audit_log a
   where a.created_at < v_cutoff
     and not public.has_valid_retention_exception(a.id, p_as_of);
  get diagnostics v_actual_deleted = row_count;

  -- 核對（縱深防禦）：實際刪除筆數須等於摘要的將刪筆數。例外寫入
  -- 已由函數開頭的 SHARE 鎖擋下，本核對捕捉其他並行改動（例如清理
  -- 期間有其他路徑刪了 audit_log 列）；不一致即明確拋錯、整個
  -- 清理交易回滾，不靜默刪錯。
  if v_actual_deleted <> v_expected_total then
    raise exception '清理筆數與 dry-run 摘要不一致（預期 % 筆、實際刪除 % 筆），期間範圍可能被並行改動，已回滾，請重新 dry-run 後再執行', v_expected_total, v_actual_deleted;
  end if;

  -- 寫執行紀錄（供管理員每月核對「上次清理時間」）。
  insert into public.retention_cleanup_runs
    (dry_run, retention_days, cutoff, deleted_total, deleted_by_action, exceptions_retained, executed_by)
  values
    (false, p_retention_days, v_cutoff, v_actual_deleted,
     (select coalesce(jsonb_object_agg(k, (v->>'to_delete')::bigint), '{}'::jsonb)
        from jsonb_each(v_summary) as kv(k, v)),
     v_exceptions_total, auth.uid())
  returning id into v_run_id;

  -- 清理本身留痕：audit_log 一筆 retention_cleanup 摘要（不含個人資料，
  -- 只有執行紀錄 id；細節見 retention_cleanup_runs）。
  insert into public.audit_log (actor_id, action, target_type, target_id)
  values (auth.uid(), 'retention_cleanup', 'retention_cleanup_run', v_run_id);

  -- 回傳每動作一列（實際刪除筆數；與 dry-run 同條件時筆數一致）。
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

-- 函數執行權：清理函數內部以 session_user／is_admin() 把關呼叫者，
-- 故可授權給 API 角色（未授權者呼叫時明確拋錯，而非靜默無效）。
grant execute on function public.has_valid_retention_exception(uuid, timestamptz)
  to anon, authenticated, service_role;
grant execute on function public.cleanup_audit_logs(boolean, integer, timestamptz)
  to anon, authenticated, service_role;
grant execute on function public.warn_incomplete_retention_exception()
  to anon, authenticated, service_role;
-- F-RV-02 新增的觸發器函數：觸發使用者須持有 EXECUTE，否則例外寫入
-- 會失敗（0008 F-11 流程規範）；其中 log_retention_exception_change
-- 為 SECURITY DEFINER（見函數上方說明）。直接呼叫觸發器函數時，
-- PostgreSQL 在函數體執行前即以 'trigger functions can only be
-- called as triggers' 拒絕（F-RV-08 更正：先前「直接呼叫即原樣
-- 回傳」的描述不準確），連執行都進不去，更不會寫稽核列。
grant execute on function public.maintain_retention_exception_updated()
  to anon, authenticated, service_role;
grant execute on function public.guard_retention_exception_renewal()
  to anon, authenticated, service_role;
grant execute on function public.log_retention_exception_change()
  to anon, authenticated, service_role;

-- ------------------------------------------------------------
-- 方案 A 設計備註（本輪不寫 Edge Function 程式碼，見 b04-results.md）：
-- 未來 Edge Function cleanup-audit-logs 以 service_role 呼叫
-- cleanup_audit_logs(false, 90)；GitHub Actions 每月觸發，請求帶
-- Bearer 密鑰（GitHub Actions Secrets 與 Supabase Edge Function
-- Secrets 各存一份），Edge Function 以定時安全比較驗證，失敗回 401；
-- 觸發先 dry-run、確認後執行；執行紀錄寫入 retention_cleanup_runs，
-- 管理員每月核對上次清理時間，超過 35 天無成功執行紀錄即視為停擺、
-- 改走方案 B 手動執行。
-- ------------------------------------------------------------

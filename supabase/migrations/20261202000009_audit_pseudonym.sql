-- ============================================================
-- CHASING V0.2 / V02-SEC-06 階段 B — B01
-- 0009：Audit Log 假名化識別碼（S0-L3，已批准，見 DECISIONS.md）
-- 執行順序：0009 在 0008 之後（依賴 0008 的 audit_log.anonymized_at
-- 與 anonymize_user；本檔以 CREATE OR REPLACE 更新 anonymize_user，
-- 不修改 0008 檔案本文，歷史保持原樣）。
-- ============================================================
-- 設計摘要（完整說明見 dbtest/stage-b/b01-results.md）：
--   假名格式：psn:v<金鑰版本>:<HMAC-SHA256(user_uuid, 金鑰) 的 64 位 hex>
--     例：psn:v1:9f2c…（共 71 字元）。同一使用者＋同一金鑰＋同一版本
--     → 假名穩定一致，稽核鏈可追溯；不同金鑰／版本 → 假名不同。
--     不用 UUID 格式：UUID 形假名與真實使用者 UUID 無法區分，查詢時
--     易被誤認為可直接關聯帳號的識別碼；psn: 前綴使「已假名化」狀態
--     一目了然，也避免誤 join 回 auth.users。
--   金鑰：HMAC 金鑰絕不上 GitHub、絕不寫死在本檔、無預設金鑰、無
--     fallback 明文。金鑰由呼叫方（service_role／Edge Function）以
--     參數傳入；未傳金鑰即拋錯，拒絕執行。存放建議：Supabase Vault
--     或 Edge Function Secrets（見下方「金鑰存放與輪換」）。
--   誠實表述：假名化資料仍可能屬於個人資料（持有金鑰者可由假名
--     反推對應帳號），絕不宣稱「完全匿名化」；對外一律寫「假名化處理」。
-- ------------------------------------------------------------
-- 金鑰存放與輪換（供 A02 Edge Function 與管理員手冊引用）：
--   存放：金鑰放 Supabase Vault（建議，版本化保管）或 Edge Function
--     Secrets（AUDIT_HMAC_KEY）；二選一，不得同時寫進程式碼或文件。
--     資料庫內絕不存金鑰明文；migration 檔內絕不出現真實金鑰。
--   輪換：新金鑰以新版本號部署（例如 v1 → v2），新寫入的假名一律用
--     新版本；舊列保留舊假名與舊版本號（actor/target_pseudonym_key_version），
--     不重寫。輪換後舊假名仍可追溯——管理員持舊金鑰可重新算出同一假名
--     來查詢；舊金鑰須與新金鑰並存保管至舊假名不再需要追溯為止。
--     注意：帳號刪除後原始 UUID 已移除，舊假名無法再由原始 UUID
--     重新算出新版本假名（無從重算），故輪換絕不改寫既有假名；
--     跨版本對照須同時持有新舊金鑰，此為設計取捨，非缺陷。
--   遺失：金鑰遺失後，舊假名無法再由使用者 UUID 算出，只能以假名
--     本身查詢；稽核鏈不斷（假名仍穩定對照同一帳號的各筆紀錄），
--     但失去「由帳號反查其假名」的能力。金鑰須備份保管，不得單點存放。
-- ------------------------------------------------------------
-- 回填範圍（STAGE-B-PREP.md §6 待確認事項 1 的定案）：
--   0009 套用時不自動回填既有列（回填須金鑰，migration 執行時無金鑰
--   可用）。既有 audit_log 原始 UUID 由管理員／Edge Function 在套用後
--   以 service_role 呼叫 public.backfill_audit_pseudonyms(金鑰, 版本)
--   一次性回填；回填範圍：全部 actor_id 非空的列，以及
--   target_type = 'user' 且 target_id 非空的列（target_id 為多型欄位，
--   只有 target_type = 'user' 時才指向使用者 UUID，其餘如 posts 的
--   target_id 是活動／帖子識別碼，絕不假名化）。
--   未回填前，既有列仍保留原始 UUID（管理員唯讀、不對外暴露），為
--   已知過渡狀態，須在回填完成後才算關閉；回填為冪等，可重跑。
--   回填金鑰一致性（F-R3 修復，2026-12-02）：回填必須用與刪除相同的
--   金鑰與版本執行，否則同一帳號分裂為兩個假名（審查探針 R9）。
--   本檔以資料庫機制強制（不只寫文件）：audit_hmac_key_registry 登記
--   每個版本所用的金鑰指紋（sha256 前 16 位 hex，非金鑰明文），
--   anonymize_user 與 backfill 共用同一登記表；同一版本換金鑰即拒絕，
--   輪換須用新版本號。回填另校驗版本須等於既有假名的最新版本
--   （「當前版本」）。操作要求另見 dbtest/stage-b/fix-b01-results.md
--   「待合併文件文字」（REMOTE_APPLY.md 回填步驟）。
-- ------------------------------------------------------------
-- 存取控制（S0-L3 要求 4 的核查結果）：
--   現況 0005 政策「audit_log 僅管理員可讀」＋0007 授權已足夠：
--   一般使用者經 Data API 讀 audit_log 恆為空（R-34），寫入無政策
--   即被拒（R-33）；本檔不新增任何放寬政策。新假名欄位與新函數
--   同受此政策保護；新函數的 EXECUTE 只授予 service_role（見文末），
--   與 redact_pii／anonymize_user 一致。
-- 內容限制（S0-L3 要求 5 的核查結果）：
--   audit_log 本無自由文字欄位（只有 actor_id／action／target_type／
--   target_id），密碼／token／完整聯絡方式無處可存；既有寫入路徑
--   只有 anonymize_user 步驟 9（action／target_type 為固定字串）與
--   管理員手動寫入。mask_contact_on_write 只覆蓋 posts／reviews／
--   profiles，未覆蓋 audit_log——本檔補上觸發器 trg_audit_log_no_contact：
--   action／target_type 一旦含可識別的郵箱／手機，即明確拒絕寫入。
--   注意：此為 best-effort 檢查（與 redact_pii 同等範圍），不得對外
--   宣稱已完全消除所有個人識別資訊。
--   （F-R1／F-R4 修復，2026-12-02）觸發器另以資料庫約束強制兩點，
--   不再只寫文件：(a) action／target_type 含 UUID 格式字串即拒絕——
--   自由文字欄位夾帶原始 UUID 會使假名旁可直接對照真實帳號，S0-L3
--   「表內無原始 UUID 連結」的保證即失效；(b) 補 redact_pii 的缺口：
--   +886／+86 國際格式手機、空格或連字號分隔的手機亦拒絕（只在本
--   守衛內補強，不改 0008 的 redact_pii，與 F-23 第三波修復無衝突；
--   F-23 修好 redact_pii 後，本處仍為縱深防禦）。
-- 注意：本檔不新增 SECURITY DEFINER 函數——新函數只准 service_role
--   執行，service_role 本就有全部權限，無須 definer；且 08 回歸
--   R-85 斷言 SECURITY DEFINER 函數恰為核准的 4 個，新增 definer
--   會破壞基線。觸發器守衛函數亦為非 definer：呼叫 redact_pii 須
--   service_role 權限，若未來有非 service_role 寫入，寫入會因權限
--   不足而失敗（fail-closed），不會繞過檢查。
-- ============================================================

-- ------------------------------------------------------------
-- pgcrypto（HMAC）：與 Supabase 一致，裝進 extensions schema。
-- 本機測試庫若無 extensions schema，先建立；遠端 Supabase 已有
-- 此 schema，本句為無操作。函數以 search_path = public, extensions
-- 呼叫 hmac()，不論 pgcrypto 實際裝在哪個 schema 都能解析。
-- ------------------------------------------------------------
create schema if not exists extensions;
create extension if not exists pgcrypto with schema extensions;

-- ------------------------------------------------------------
-- audit_log 新增假名欄位
--   actor_pseudonym／target_pseudonym：假名化識別碼，格式
--     psn:v<版本>:<64 位小寫 hex>；NULL＝該側未假名化。
--   actor_pseudonym_key_version／target_pseudonym_key_version：
--     該側假名所用的金鑰版本；分兩欄是因為同一列的行為人與目標
--     可能是不同使用者、在不同時間、不同金鑰版本下被刪除，
--     單一版本欄無法同時記錄兩側（見 b01-results.md）。
--   不變量（CHECK 約束）：
--     (a) 每一側「原始 UUID 與假名互斥」：actor_id 與 actor_pseudonym
--         不同時有值；target_id 與 target_pseudonym 亦然。
--         刪除後原始連結已移除，只剩假名，不得兩者並存。
--     (b) 假名與版本號成對出現：有假名即有版本號，無假名即無版本號。
--     (c) 假名字串符合格式 psn:v<數字>:<64 位 hex>。
-- ------------------------------------------------------------
alter table public.audit_log add column if not exists actor_pseudonym text;
alter table public.audit_log add column if not exists target_pseudonym text;
alter table public.audit_log add column if not exists actor_pseudonym_key_version int;
alter table public.audit_log add column if not exists target_pseudonym_key_version int;

alter table public.audit_log add constraint audit_log_actor_id_xor_pseudonym
  check (actor_id is null or actor_pseudonym is null);
alter table public.audit_log add constraint audit_log_target_id_xor_pseudonym
  check (target_id is null or target_pseudonym is null);
alter table public.audit_log add constraint audit_log_actor_pseudonym_version_pair
  check ((actor_pseudonym is null) = (actor_pseudonym_key_version is null));
alter table public.audit_log add constraint audit_log_target_pseudonym_version_pair
  check ((target_pseudonym is null) = (target_pseudonym_key_version is null));
alter table public.audit_log add constraint audit_log_actor_pseudonym_format
  check (actor_pseudonym is null or actor_pseudonym ~ '^psn:v[0-9]+:[0-9a-f]{64}$');
alter table public.audit_log add constraint audit_log_target_pseudonym_format
  check (target_pseudonym is null or target_pseudonym ~ '^psn:v[0-9]+:[0-9a-f]{64}$');
-- (d) 假名字串內嵌版本與版本欄位一致（F-R2 修復，2026-12-02）：
--   格式約束只驗證「有假名即有版本號」，不驗證兩者相等；字串寫 v2、
--   欄位寫 1 的組合仍可寫入，輪換後依版本查帳的管理員可能誤判假名
--   所用金鑰。故增補本約束：字串 psn:v<N>: 的 N 須等於版本欄位。
--   split_part(..., ':', 2) 取第 2 段即 'v<N>'（格式約束已保證字串
--   形如 psn:v<數字>:<64 位 hex>，故第 2 段必為 'v<數字>'）。
alter table public.audit_log add constraint audit_log_actor_pseudonym_version_match
  check (actor_pseudonym is null or split_part(actor_pseudonym, ':', 2) = 'v' || actor_pseudonym_key_version::text);
alter table public.audit_log add constraint audit_log_target_pseudonym_version_match
  check (target_pseudonym is null or split_part(target_pseudonym, ':', 2) = 'v' || target_pseudonym_key_version::text);

-- 管理員以假名查稽核鏈的索引（假名＋時間；目標假名單獨索引）。
create index if not exists idx_audit_log_actor_pseudonym
  on public.audit_log (actor_pseudonym, created_at);
create index if not exists idx_audit_log_target_pseudonym
  on public.audit_log (target_pseudonym, created_at);

-- ------------------------------------------------------------
-- audit_hmac_key_registry：HMAC 金鑰版本登記表（F-R3 修復，2026-12-02）
--   用途：記錄每一個金鑰版本所用的金鑰「指紋」，使回填 helper 與
--   anonymize_user 能校驗「同一版本必須用同一把金鑰」——只比版本號
--   攔不住「同版本不同金鑰」（審查探針 R9：刪除用金鑰 A v1、回填用
--   金鑰 B v1，版本欄位皆為 1，鏈仍分裂）。指紋 = sha256(金鑰) 的
--   前 16 位 hex：可核對金鑰是否相同，無法還原金鑰明文（金鑰本身
--   絕不寫入本表）；審查報告建議前 8 位，此處取 16 位以降低碰撞機率，
--   仍不含金鑰任何可還原資訊。
--   規則（由 anonymize_user 與 backfill_audit_pseudonyms 共同執行）：
--     (a) 某版本首次出現時登記（版本，金鑰指紋）；
--     (b) 之後同一版本只能用同一指紋的金鑰，否則明確拒絕——輪換須
--         用新版本號（與檔頭「輪換」一節一致：新金鑰以新版本號部署）；
--     (c) 新版本首次出現即登記，不擋輪換。
--   存取：只准 service_role（RLS 開啟、無政策，預設拒絕；授權亦只給
--   service_role；service_role 具 bypassrls，不受 RLS 影響）。
--   注意：本表只記錄「哪個版本用哪把金鑰的指紋」，不記錄假名與
--   使用者的對應關係；刪除使用者不會在本表留下任何帳號連結。
-- ------------------------------------------------------------
create table if not exists public.audit_hmac_key_registry (
  key_version int primary key,
  key_fingerprint text not null,
  first_seen_at timestamptz not null default now(),
  last_seen_at timestamptz not null default now(),
  seen_count int not null default 1,
  constraint audit_hmac_key_registry_fingerprint_format
    check (key_fingerprint ~ '^[0-9a-f]{16}$')
);
comment on table public.audit_hmac_key_registry is
  'HMAC 金鑰版本登記：每版本對應一把金鑰的 sha256 指紋（前 16 位 hex，非金鑰明文），供 anonymize_user／backfill 校驗同一版本同一金鑰（F-R3）。';
alter table public.audit_hmac_key_registry enable row level security;
revoke all on table public.audit_hmac_key_registry from public, anon, authenticated;
grant select, insert, update on table public.audit_hmac_key_registry to service_role;

-- ------------------------------------------------------------
-- check_audit_hmac_key：金鑰版本登記校驗（F-R3 修復，2026-12-02）
--   內部 helper，只供 anonymize_user／backfill_audit_pseudonyms 呼叫；
--   不對外開放（EXECUTE 只給 service_role；非 SECURITY DEFINER——
--   本檔不新增 SECURITY DEFINER 函數，R-85 斷言不受影響）。
--   行為：以 sha256(金鑰) 前 16 位 hex 為指紋；某版本首次出現即登記；
--   之後同一版本須用同一指紋的金鑰，否則拋錯（輪換須用新版本號）。
--   例外即回滾：呼叫方函數拋錯時，本次登記亦隨交易回滾，不留半筆狀態。
-- ------------------------------------------------------------
create or replace function public.check_audit_hmac_key(p_hmac_key text, p_key_version int)
returns void
language plpgsql
set search_path = public, extensions
as $$
declare
  v_fingerprint text;
  v_existing text;
begin
  -- 指紋 = sha256(金鑰) 前 16 位 hex：可核對是否同一把金鑰，無法還原明文。
  v_fingerprint := substr(encode(extensions.digest(convert_to(p_hmac_key, 'UTF8'), 'sha256'), 'hex'), 1, 16);
  select key_fingerprint into v_existing
  from public.audit_hmac_key_registry
  where key_version = p_key_version;
  if v_existing is null then
    insert into public.audit_hmac_key_registry (key_version, key_fingerprint)
    values (p_key_version, v_fingerprint);
  elsif v_existing <> v_fingerprint then
    raise exception 'HMAC 金鑰與版本不符：版本 v% 已登記為另一把金鑰（指紋 %），同一版本必須用同一把金鑰；輪換請用新版本號', p_key_version, v_existing;
  else
    update public.audit_hmac_key_registry
    set last_seen_at = now(), seen_count = seen_count + 1
    where key_version = p_key_version;
  end if;
end;
$$;

revoke execute on function public.check_audit_hmac_key(text, int) from public, anon, authenticated;
grant execute on function public.check_audit_hmac_key(text, int) to service_role;

-- ------------------------------------------------------------
-- audit_pseudonym：假名化識別碼產生函數
--   HMAC-SHA256（pgcrypto hmac），金鑰由呼叫方參數傳入。
--   絕不用 md5(user_id) 或無金鑰雜湊：無金鑰雜湊可被任何人重算，
--   UUID 空間可枚舉，等同明文。HMAC 須金鑰才能算出，持有金鑰者
--   可反推（故仍可能屬個人資料），無金鑰者無法由假名反推原始 UUID。
--   參數：p_user_id（原始 UUID）、p_hmac_key（金鑰，不得為空）、
--     p_key_version（金鑰版本，預設 1，須 >= 1）。
--   執行權：只准 service_role（見文末 revoke／grant）；一般使用者
--     即使得知函數名，無金鑰也算不出他人的假名，且無權呼叫。
-- ------------------------------------------------------------
create or replace function public.audit_pseudonym(p_user_id uuid, p_hmac_key text, p_key_version int default 1)
returns text
language plpgsql
immutable
set search_path = public, extensions
as $$
begin
  -- 無預設金鑰、無 fallback：金鑰缺失即明確拋錯，不靜默改用弱雜湊。
  if p_user_id is null then
    raise exception 'audit_pseudonym：使用者 UUID 不可為空';
  end if;
  if p_hmac_key is null or length(p_hmac_key) = 0 then
    raise exception 'audit_pseudonym：未提供 HMAC 金鑰（須由呼叫方傳入，禁止預設金鑰）';
  end if;
  if p_key_version is null or p_key_version < 1 then
    raise exception 'audit_pseudonym：金鑰版本須為 >= 1 的整數';
  end if;
  -- hmac(資料, 金鑰, 演算法)：pgcrypto 的 hmac 要求資料與金鑰皆為 bytea，
  -- 故兩側皆以 convert_to(..., 'UTF8') 轉碼；同一 UUID 的字串形式唯一，
  -- 故同一輸入必得同一假名（穩定）。
  return 'psn:v' || p_key_version || ':' ||
    encode(hmac(convert_to(p_user_id::text, 'UTF8'), convert_to(p_hmac_key, 'UTF8'), 'sha256'), 'hex');
end;
$$;

-- ------------------------------------------------------------
-- backfill_audit_pseudonyms：既有 audit_log 原始 UUID 一次性回填
--   只准 service_role 執行（函數內 JWT role 守衛＋文末 revoke／grant
--   兩層，與 anonymize_user 相同模式；SECURITY DEFINER 不需要，
--   見檔頭說明）。
--   回填範圍：全部 actor_id 非空的列；以及 target_type = 'user'
--   且 target_id 非空的列。target_id 為多型欄位，非 user 目標
--   （如 posts）絕不動。已假名化的列（該側已為 NULL）自動跳過，
--   重跑安全（冪等）。回傳各側處理筆數與金鑰版本。
--   注意：回填是管理員／Edge Function 在 0009 套用後另行執行的
--   service_role 操作，不在 migration 內自動做（migration 執行時
--   無金鑰可用，也絕不把金鑰寫進 migration）。
--   金鑰一致性（F-R3 修復，2026-12-02）：回填必須用與刪除相同的金鑰
--   與版本執行。函數內兩道校驗：(a) 版本登記校驗（check_audit_hmac_key）——
--   同一版本換金鑰即拒絕；(b) 既有假名版本校驗——回填版本須等於既有
--   假名的最新版本（「當前版本」），舊版本回填即拒絕。任一校驗失敗，
--   整次回填回滾，不留半筆狀態。
-- ------------------------------------------------------------
create or replace function public.backfill_audit_pseudonyms(p_hmac_key text, p_key_version int default 1)
returns jsonb
language plpgsql
set search_path = public, extensions
as $$
declare
  v_actor_rows int := 0;
  v_target_rows int := 0;
  v_current_version int;
begin
  -- 只有 service_role 可以執行回填（與 anonymize_user 相同的守衛寫法：
  -- SECURITY DEFINER 函數內的 current_user 是函數擁有者，故以
  -- auth.jwt() 的 role 欄位判斷呼叫者；本函數非 definer，但同一寫法
  -- 在本機 stub 與遠端皆能正確反映呼叫者 JWT）。
  if coalesce((auth.jwt() ->> 'role'), '') <> 'service_role' then
    raise exception '只有 service_role 可以執行 audit_log 回填（backfill_audit_pseudonyms）';
  end if;
  if p_hmac_key is null or length(p_hmac_key) = 0 then
    raise exception 'backfill_audit_pseudonyms：未提供 HMAC 金鑰（須由呼叫方傳入，禁止預設金鑰）';
  end if;
  if p_key_version is null or p_key_version < 1 then
    raise exception 'backfill_audit_pseudonyms：金鑰版本須為 >= 1 的整數';
  end if;

  -- (F-R3a) 版本登記校驗：同一版本只能用同一把金鑰（指紋比對；首次
  -- 出現即登記）。刪除用金鑰 A、回填用金鑰 B（同版本）會在此被拒，
  -- 稽核鏈不會無聲分裂為兩個假名（審查探針 R9）。
  perform public.check_audit_hmac_key(p_hmac_key, p_key_version);

  -- (F-R3b) 既有假名版本校驗：audit_log 已有假名列時，回填版本須等於
  -- 既有假名的最新版本（「當前版本」），否則拒絕。舊版本回填會使新列
  -- 與既有鏈版本脫節。輪換後如需回填輪換前遺留的原始列，請以當前
  -- 版本的金鑰執行——遺留列屬未刪帳號者（已刪帳號的列在刪除時已全數
  -- 改寫，不會遺留），新假名與其既有鏈一致，不構成同一帳號分裂。
  select max(greatest(coalesce(actor_pseudonym_key_version, 0),
                      coalesce(target_pseudonym_key_version, 0)))
    into v_current_version
  from public.audit_log;
  if v_current_version is not null and v_current_version > 0
     and v_current_version <> p_key_version then
    raise exception '回填金鑰版本須與 audit_log 既有假名版本一致：當前版本為 v%，請以該版本的金鑰執行回填（舊版本金鑰仍須保管，見檔頭「輪換」一節）', v_current_version;
  end if;

  -- 行為人側：全部 actor_id 非空的列改寫為假名（anonymized_at 保留
  -- 首次標記時間，不因回填改寫）。
  update public.audit_log
  set actor_id = null,
      actor_pseudonym = public.audit_pseudonym(actor_id, p_hmac_key, p_key_version),
      actor_pseudonym_key_version = p_key_version,
      anonymized_at = coalesce(anonymized_at, now())
  where actor_id is not null;
  get diagnostics v_actor_rows = row_count;

  -- 目標側：只處理指向使用者的目標（target_type = 'user'）；
  -- 指向帖子／活動等的 target_id 絕不假名化。
  update public.audit_log
  set target_id = null,
      target_pseudonym = public.audit_pseudonym(target_id, p_hmac_key, p_key_version),
      target_pseudonym_key_version = p_key_version,
      anonymized_at = coalesce(anonymized_at, now())
  where target_type = 'user' and target_id is not null;
  get diagnostics v_target_rows = row_count;

  return jsonb_build_object(
    'actor_rows', v_actor_rows,
    'target_rows', v_target_rows,
    'key_version', p_key_version
  );
end;
$$;

-- ------------------------------------------------------------
-- guard_audit_log_no_contact：audit_log 寫入內容檢查（S0-L3 要求 5 的補強）
--   audit_log 只有 action／target_type 兩個文字欄位可能夾帶聯絡方式；
--   寫入（INSERT／UPDATE）時若任一欄位經 redact_pii 後有變化，
--   代表含有可識別的郵箱／手機，明確拒絕寫入（不靜默遮罩——稽核
--   紀錄不得被觸發器改寫原意；寫入方應自行修正後重寫）。
--   注意：redact_pii 只授權 service_role；本函數為非 SECURITY DEFINER，
--   故只有 service_role 能成功觸發本檢查，非 service_role 寫入會
--   因無權執行 redact_pii 而失敗（fail-closed）。audit_log 寫入本就
--   只走 service_role（無使用者 INSERT／UPDATE 政策），不影響合法路徑。
--   （F-R1 修復，2026-12-02）UUID 格式檢查：action／target_type 含
--   UUID 字串（8-4-4-4-12 位 hex，大小寫皆可）即拒絕。舊版只比對
--   redact_pii，首段含字母的 UUID（如 abcdefab-…）完全通過，假名旁
--   即可直接對照真實帳號，S0-L3「表內無原始 UUID 連結」的保證失效
--   （審查探針 R6）；數字開頭的 UUID 舊版被拒僅因 redact_pii 誤判前
--   8 位為電話，現以 UUID 守衛明確拒絕，訊息可區分。假名
--   psn:v<N>:<hex> 不是 UUID 格式，不會誤判。本檢查只針對自由文字
--   欄位；actor_id／target_id 欄位本身仍可存 UUID（寫入時的原始值由
--   刪除／回填流程改寫為假名）。
--   （F-R4 修復，2026-12-02）redact_pii 缺口補強：只在本守衛內補，
--   不改 0008 的 redact_pii，與 F-23 第三波修復無衝突；F-23 修好
--   redact_pii 後，本處仍為縱深防禦。(a) 國際格式手機：+886（台灣，
--   9xxxxxxxx）、+86（大陸，1[3-9]xxxxxxxxx）；(b) 空格／連字號分隔
--   的手機：先把空白與連字號去掉，再以 redact_pii 重驗一次——
--   '0912 345 678' 去分隔後即為 redact_pii 可識別的連續手機。
--   注意：本處為 best-effort（與 redact_pii 同等定位），不宣稱涵蓋一切寫法。
-- ------------------------------------------------------------
create or replace function public.guard_audit_log_no_contact()
returns trigger
language plpgsql
set search_path = public
as $$
declare
  -- 去除空白與連字號後的文字：供「空格／連字號分隔手機」檢查用（F-R4）。
  v_action_compact text;
  v_target_compact text;
begin
  -- (F-R1) 原始 UUID 不得寫入自由文字欄位。
  if new.action is not null and new.action ~* '[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}' then
    raise exception 'audit_log 不得寫入原始 UUID（action 含 UUID 格式字串）';
  end if;
  if new.target_type is not null and new.target_type ~* '[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}' then
    raise exception 'audit_log 不得寫入原始 UUID（target_type 含 UUID 格式字串）';
  end if;
  -- (既有) redact_pii 比對：郵箱／連續數字手機。
  if new.action is not null and public.redact_pii(new.action) <> new.action then
    raise exception 'audit_log 不得寫入聯絡方式（action 含郵箱或手機）';
  end if;
  if new.target_type is not null and public.redact_pii(new.target_type) <> new.target_type then
    raise exception 'audit_log 不得寫入聯絡方式（target_type 含郵箱或手機）';
  end if;
  -- (F-R4) 國際格式手機（+886／+86）與分隔書寫手機。
  if new.action is not null then
    v_action_compact := regexp_replace(new.action, '[\s\-]', '', 'g');
    if v_action_compact ~ '\+8869[0-9]{8}' or v_action_compact ~ '\+861[3-9][0-9]{9}'
       or public.redact_pii(v_action_compact) <> v_action_compact then
      raise exception 'audit_log 不得寫入聯絡方式（action 含國際格式或分隔書寫的手機）';
    end if;
  end if;
  if new.target_type is not null then
    v_target_compact := regexp_replace(new.target_type, '[\s\-]', '', 'g');
    if v_target_compact ~ '\+8869[0-9]{8}' or v_target_compact ~ '\+861[3-9][0-9]{9}'
       or public.redact_pii(v_target_compact) <> v_target_compact then
      raise exception 'audit_log 不得寫入聯絡方式（target_type 含國際格式或分隔書寫的手機）';
    end if;
  end if;
  return new;
end;
$$;

create trigger trg_audit_log_no_contact
  before insert or update on public.audit_log
  for each row execute function public.guard_audit_log_no_contact();

-- ------------------------------------------------------------
-- anonymize_user：帳號刪除／匿名化函數（0008 版的完整取代版）
--   本檔只改以下四處，其餘步驟、計數、回傳形狀與 0008 完全相同：
--   (a) 簽名新增 p_hmac_key（預設 NULL＝未提供）與 p_key_version
--       （預設 1）。p_hmac_key 無預設金鑰：未提供即拋錯，拒絕執行；
--       舊的一參數呼叫仍可解析（相容），但 service_role 不帶金鑰
--       呼叫會在守衛後被拒，絕不靜默沿用舊行為。
--       注意：A02 Edge Function 呼叫時須改傳金鑰（見 b01-results.md
--       「待合併文件文字」）；V0.2 部署前須完成此改動，否則刪除
--       流程會在金鑰守衛處失敗（fail-closed，非靜默成功）。
--   (b) 步驟 (6c)：稽核匿名化改為假名——actor 側 actor_id 置 NULL、
--       actor_pseudonym 寫入 HMAC 假名；target 側凡 target_type='user'
--       且 target_id 為被刪帳號者，亦改寫為假名（0008 只處理 actor 側，
--       target_id 保留原始 UUID 的舊設計已由 S0-L3 取代，見下方註解）。
--   (c) 步驟 (9)：account_deleted 紀錄不再寫原始 UUID——target_id 置
--       NULL、target_pseudonym 寫入假名；刪除流程本身的稽核紀錄仍
--       可追溯（管理員持金鑰算出同一假名即可查到該筆紀錄）。
--   (d) 步驟 (1c)：金鑰版本登記校驗（F-R3 修復，2026-12-02）——同一
--       版本必須用同一把金鑰（指紋比對；首次出現即登記），與
--       backfill_audit_pseudonyms 共用同一登記表；輪換須用新版本號。
--       刪除與回填的金鑰不一致時，後執行的一方會被拒絕，稽核鏈不會
--       無聲分裂為兩個假名（審查探針 R9）。
--   回傳值的 user_id 仍為原始 UUID：回傳只給 service_role 呼叫方
--   （Edge Function 須以此 UUID 刪除 Auth 帳號與 Storage 檔案），
--   不寫入 audit_log，不構成稽核紀錄中的直接連結。
-- ------------------------------------------------------------
-- 注意：PostgreSQL 的 CREATE OR REPLACE 只取代相同簽名的函數；
-- 0008 的一參數版 anonymize_user(uuid) 與本檔的三參數版是兩個
-- 不同的函數，不先 DROP 舊版，舊版會殘留並繼續以原始 UUID 寫入
-- audit_log（繞過假名化）。故先明確刪除舊簽名，再建立新版。
drop function if exists public.anonymize_user(uuid);

create or replace function public.anonymize_user(p_user_id uuid, p_hmac_key text default null, p_key_version int default 1)
returns jsonb
language plpgsql
security definer
set search_path = public, extensions
as $$
declare
  v_posts_deleted int := 0;
  v_posts_anonymized int := 0;
  v_posts_fallback int := 0;
  v_convs_anonymized int := 0;
  v_msgs_anonymized int := 0;
  v_reviews_anonymized int := 0;
  v_reports_anonymized int := 0;
  v_claims_deleted int := 0;
  v_claims_anonymized int := 0;
  v_audit_anonymized int := 0;
  v_audit_target_anonymized int := 0;
  v_notifications_deleted int := 0;
  v_follows_deleted int := 0;
  v_favorites_deleted int := 0;
  v_events_deleted int := 0;
  v_fanclubs_deleted int := 0;
  v_storage_deleted int := 0;
  v_storage_paths text[] := '{}';
begin
  -- (1) 守衛：只有 service_role 可以執行帳號刪除
  if coalesce((auth.jwt() ->> 'role'), '') <> 'service_role' then
    raise exception '只有 service_role 可以執行帳號刪除（anonymize_user）';
  end if;

  -- (1b) 金鑰守衛（0009 新增，S0-L3）：假名化須金鑰，無金鑰即拒絕。
  -- 金鑰絕無預設值、絕無 fallback；呼叫方（Edge Function）須由
  -- Vault／Edge Function Secrets 傳入。未傳金鑰而繼續刪除，會留下
  -- 無法追溯的稽核斷鏈，故寧可拒絕執行。
  if p_hmac_key is null or length(p_hmac_key) = 0 then
    raise exception '未提供 audit HMAC 金鑰：anonymize_user 須由呼叫方傳入 HMAC 金鑰（禁止預設金鑰）';
  end if;
  if p_key_version is null or p_key_version < 1 then
    raise exception 'anonymize_user：金鑰版本須為 >= 1 的整數';
  end if;

  -- (1c) 金鑰版本登記校驗（F-R3 修復，2026-12-02）：同一版本必須用同一把
  -- 金鑰（指紋比對；首次出現即登記）；輪換須用新版本號，否則拒絕。
  -- 與 backfill_audit_pseudonyms 共用同一登記表，刪除與回填的金鑰
  -- 不一致時，後執行的一方會被拒絕，稽核鏈不會無聲分裂。
  perform public.check_audit_hmac_key(p_hmac_key, p_key_version);

  -- 同一帳號不可並行執行兩次刪除（沿用 0003 訊息上限的建議鎖做法）
  perform pg_advisory_xact_lock(20261208, hashtext(p_user_id::text));

  -- 帳號須存在；profiles 缺列代表已刪除過，本函數不可重複執行。
  -- Edge Function 應以 audit_log 是否已有 account_deleted 紀錄
  --（target_pseudonym = 該帳號的假名）判斷是否已處理，而非重複呼叫本函數。
  if not exists (select 1 from auth.users where id = p_user_id) then
    raise exception '找不到 Auth 使用者：%', p_user_id;
  end if;
  if not exists (select 1 from public.profiles where user_id = p_user_id) then
    raise exception '找不到使用者檔案：可能已刪除或尚未建立：%', p_user_id;
  end if;

  -- (2) 領取碼：未完成（pending／expired）直接刪除；
  -- 已核銷（used）匿名化保留（claimer_id／used_by 置 NULL）。
  delete from public.claim_codes
  where claimer_id = p_user_id and status in ('pending', 'expired');
  get diagnostics v_claims_deleted = row_count;

  update public.claim_codes
  set claimer_id = null,
      used_by = null,
      anonymized_at = now()
  where (claimer_id = p_user_id or used_by = p_user_id)
    and status = 'used';
  get diagnostics v_claims_anonymized = row_count;

  -- (3) 對話：未關閉的先關閉（避免刪帳號後對方仍能繼續發訊息），
  -- 再把被刪帳號一方（initiator_id／owner_id）置 NULL。
  -- 注意：此處不可加 anonymized_at is null 過濾——對話雙方可能先後刪帳號：
  -- 若先刪的一方已把 anonymized_at 寫上，後刪的一方會被過濾掉，UUID 殘留
  --（round4 核查探針 A 實測：先刪 E 再刪 F，F 的 owner_id 仍殘留）。
  -- anonymized_at 用 coalesce 保留首次匿名化時間，不因第二方刪除而改寫。
  update public.conversations
  set status = 'closed',
      initiator_id = case when initiator_id = p_user_id then null else initiator_id end,
      owner_id = case when owner_id = p_user_id then null else owner_id end,
      anonymized_at = coalesce(anonymized_at, now())
  where (initiator_id = p_user_id or owner_id = p_user_id);
  get diagnostics v_convs_anonymized = row_count;

  -- (4) 訊息：被刪帳號發送的置 NULL＋內文遮罩；對方訊息不動
  --（對方的內容是對方的資料，不得因一方刪帳號而刪除或改寫）。
  update public.messages
  set sender_id = null,
      body = public.redact_pii(body),
      anonymized_at = now()
  where sender_id = p_user_id;
  get diagnostics v_msgs_anonymized = row_count;

  -- (5) 帖子：無任何參照的草稿（pending／rejected）硬刪除；
  -- 有對話／領取碼／舉報參照的草稿改匿名化保留（否則 RESTRICT 擋下，
  -- 且對方的對話／舉報會失去參照目標），計入 posts_fallback。
  delete from public.posts p
  where p.author_id = p_user_id
    and p.status in ('pending', 'rejected')
    and not exists (select 1 from public.conversations c where c.post_id = p.id)
    and not exists (select 1 from public.claim_codes cc where cc.post_id = p.id)
    and not exists (select 1 from public.reports r where r.target_post_id = p.id);
  get diagnostics v_posts_deleted = row_count;

  -- 匿名化保留的帖子中，原為草稿（pending／rejected）但因有參照而
  -- 無法刪除者即為 fallback：此時可刪的草稿已在上一步刪完，
  -- 剩下的草稿全是 fallback，先計數再匿名化。
  select count(*) into v_posts_fallback
  from public.posts
  where author_id = p_user_id and status in ('pending', 'rejected');

  update public.posts
  set author_id = null,
      title = public.redact_pii(title),
      body = public.redact_pii(body),
      -- venue／meet_where／meet_time 亦為作者手寫自由文字，可能含電話或郵箱
      --（round4 核查探針 B 實測：未遮罩前 venue 殘留手機號）；同以 redact_pii 處理。
      venue = public.redact_pii(venue),
      meet_where = public.redact_pii(meet_where),
      meet_time = public.redact_pii(meet_time),
      anonymized_at = now()
  where author_id = p_user_id;
  get diagnostics v_posts_anonymized = row_count;

  -- (6a) 評價：評價者／被評價者為被刪帳號者置 NULL；
  -- 內文只遮罩被刪帳號本人所寫（reviewer = 被刪帳號）的評價。
  update public.reviews
  set reviewer_id = case when reviewer_id = p_user_id then null else reviewer_id end,
      reviewee_id = case when reviewee_id = p_user_id then null else reviewee_id end,
      body = case when reviewer_id = p_user_id then public.redact_pii(body) else body end,
      anonymized_at = now()
  where reviewer_id = p_user_id or reviewee_id = p_user_id;
  get diagnostics v_reviews_anonymized = row_count;

  -- (6b) 舉報：舉報人／被舉報人／處理人為被刪帳號者置 NULL；
  -- 內文只遮罩舉報人本人所寫（reporter = 被刪帳號）的舉報。
  update public.reports
  set reporter_id = case when reporter_id = p_user_id then null else reporter_id end,
      target_user_id = case when target_user_id = p_user_id then null else target_user_id end,
      handled_by = case when handled_by = p_user_id then null else handled_by end,
      detail = case when reporter_id = p_user_id then public.redact_pii(detail) else detail end,
      anonymized_at = now()
  where reporter_id = p_user_id or target_user_id = p_user_id or handled_by = p_user_id;
  get diagnostics v_reports_anonymized = row_count;

  -- (6c) 稽核（0009 改為假名，取代 0008「target_id 保留原始 UUID」的舊設計）：
  -- 行為人側：actor_id 置 NULL，改寫 actor_pseudonym（HMAC 假名）＋版本號；
  -- 目標側：只有 target_type = 'user' 的目標才指向使用者 UUID，
  --   此類列的 target_id 置 NULL，改寫 target_pseudonym（同一假名）＋版本號；
  --   target_type 為 posts 等其他類型的列，其 target_id 不是使用者
  --   識別碼，絕不動（例如某帖子的稽核紀錄，其目標帖子 id 必須保留）。
  -- 假名在不同紀錄中一致，稽核鏈可追溯；原始 UUID 連結已移除。
  -- 注意：假名化資料仍可能屬個人資料，不得宣稱已完全匿名化。
  update public.audit_log
  set actor_id = null,
      actor_pseudonym = public.audit_pseudonym(p_user_id, p_hmac_key, p_key_version),
      actor_pseudonym_key_version = p_key_version,
      anonymized_at = now()
  where actor_id = p_user_id;
  get diagnostics v_audit_anonymized = row_count;

  update public.audit_log
  set target_id = null,
      target_pseudonym = public.audit_pseudonym(p_user_id, p_hmac_key, p_key_version),
      target_pseudonym_key_version = p_key_version,
      anonymized_at = coalesce(anonymized_at, now())
  where target_type = 'user' and target_id = p_user_id;
  get diagnostics v_audit_target_anonymized = row_count;

  -- (7) 私人表與通知：硬刪除。此時保留表已無被刪帳號的參照，
  -- RESTRICT 不再擋住；user_preferences 沒有使用者 DELETE 政策（S7），
  -- 但本函數以 service_role 執行，不受 RLS 限制。
  delete from public.notifications where user_id = p_user_id;
  get diagnostics v_notifications_deleted = row_count;
  delete from public.user_follows where user_id = p_user_id;
  get diagnostics v_follows_deleted = row_count;
  delete from public.user_favorites where user_id = p_user_id;
  get diagnostics v_favorites_deleted = row_count;
  delete from public.user_events where user_id = p_user_id;
  get diagnostics v_events_deleted = row_count;
  delete from public.user_fanclubs where user_id = p_user_id;
  get diagnostics v_fanclubs_deleted = row_count;
  delete from public.user_preferences where user_id = p_user_id;
  delete from public.profiles where user_id = p_user_id;

  -- (8) 頭像 Storage 列刪除：只刪 avatars/{user_id}/ 資料夾下的列。
  -- 注意：SQL 刪除 storage.objects 列不會刪除檔案本體；
  -- 檔案本體須由 Edge Function 以 Storage API 刪除，
  -- 路徑清單見回傳的 storage_paths_to_delete（bucket 內相對路徑，
  -- 不含 bucket 名稱，Edge Function 以 from('avatars').remove(paths) 刪除）。
  select coalesce(array_agg(name), '{}') into v_storage_paths
  from storage.objects
  where bucket_id = 'avatars' and name like p_user_id::text || '/%';
  delete from storage.objects
  where bucket_id = 'avatars' and name like p_user_id::text || '/%';
  get diagnostics v_storage_deleted = row_count;

  -- (9) 寫入稽核（0009 改為假名）：帳號刪除本身留痕，行為人為 NULL
  --（代表服務端操作）；目標不再寫原始 UUID——target_id 置 NULL，
  -- target_pseudonym 寫入被刪帳號的 HMAC 假名。刪除流程本身的稽核
  -- 紀錄仍可追溯：管理員持金鑰算出同一假名即可查到本筆紀錄。
  insert into public.audit_log (actor_id, action, target_type, target_id, target_pseudonym, target_pseudonym_key_version)
  values (null, 'account_deleted', 'user', null, public.audit_pseudonym(p_user_id, p_hmac_key, p_key_version), p_key_version);

  -- 回傳：待刪 Auth 帳號狀態。Edge Function 收到後，以 Admin API
  -- 刪除 Auth 帳號，並以 Storage API 刪除 storage_paths_to_delete
  -- 所列檔案；任一步失敗都可重試，匿名化結果已寫入，不會重複執行。
  -- 注意：回傳的 user_id 是原始 UUID，只給 service_role 呼叫方，
  --   不寫入 audit_log；audit_log 內的連結一律以假名呈現。
  return jsonb_build_object(
    'user_id', p_user_id,
    'status', 'ready_for_auth_deletion',
    'auth_deletion_pending', true,
    'deleted', jsonb_build_object(
      'profiles', 1,
      'user_preferences', 1,
      'user_follows', v_follows_deleted,
      'user_favorites', v_favorites_deleted,
      'user_events', v_events_deleted,
      'user_fanclubs', v_fanclubs_deleted,
      'notifications', v_notifications_deleted,
      'posts', v_posts_deleted,
      'claim_codes', v_claims_deleted,
      'storage_objects', v_storage_deleted
    ),
    'anonymized', jsonb_build_object(
      'posts', v_posts_anonymized,
      'posts_anonymized_fallback', v_posts_fallback,
      'conversations', v_convs_anonymized,
      'messages', v_msgs_anonymized,
      'reviews', v_reviews_anonymized,
      'reports', v_reports_anonymized,
      'claim_codes', v_claims_anonymized,
      'audit_log', v_audit_anonymized + v_audit_target_anonymized,
      'audit_log_actor', v_audit_anonymized,
      'audit_log_target', v_audit_target_anonymized
    ),
    'storage_paths_to_delete', to_jsonb(v_storage_paths),
    'note', '本函數不刪除 auth.users；請 Edge Function 以 Admin API 刪除 Auth 帳號，並以 Storage API 刪除 storage_paths_to_delete 所列檔案。'
  );
end;
$$;

-- 函數擁有者必須是 service_role（理由見 0008 權限設計說明）。
-- 遠端 Supabase 以 postgres 套用時，postgres 為超級使用者，可轉移擁有權；
-- 本地測試環境 migrations 已由 service_role 執行，此句為無操作。
alter function public.anonymize_user(uuid, text, int) owner to service_role;

-- 執行權：只准 service_role（0007 的預設授權會自動放行
-- anon／authenticated，此處立即收回）。
revoke execute on function public.anonymize_user(uuid, text, int) from public, anon, authenticated;
grant execute on function public.anonymize_user(uuid, text, int) to service_role;

-- ------------------------------------------------------------
-- 新函數執行權：只准 service_role（0007 預設授權會自動放行
-- anon／authenticated，此處立即收回，與 redact_pii／anonymize_user 一致）。
-- 注意：audit_pseudonym 即使被一般使用者呼叫也須金鑰才有意義，
-- 但不對外開放可減少濫用面；管理員查假名須經 Edge Function／
-- service_role 計算，不得由前端直接呼叫。
-- ------------------------------------------------------------
revoke execute on function public.audit_pseudonym(uuid, text, int) from public, anon, authenticated;
grant execute on function public.audit_pseudonym(uuid, text, int) to service_role;
revoke execute on function public.backfill_audit_pseudonyms(text, int) from public, anon, authenticated;
grant execute on function public.backfill_audit_pseudonyms(text, int) to service_role;

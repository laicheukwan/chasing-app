-- ============================================================
-- CHASING V0.2 / V02-SEC-08 第二階段
-- 0013：情境化 F-14-PAIR 守衛＋F-09 評價寫入暫停
-- 決策：F-14-PAIR（情境化計數，用戶定案，見 sec08/01-context-model.md）、
--   F-09（V02-SEC-07 已批准，2026-12-03：V0.4 前暫停 authenticated 的
--   reviews INSERT，見 sec08/02-f09-revoke-plan.md）。
-- 協調員定案 D-1～D-7（2026-12-03，見任務書）：
--   D-1 活動級粒度（同一活動不同物品共用額度，fail-closed）。
--   D-2 情報帖不豁免，統一規則。
--   D-3 未連結帖子（event_id IS NULL）採 fallback 獨立鍵放行
--     （context_key = 'standalone:' || post_id），不採 01 號文件建議的
--     拒絕 [F14_CTX_UNLINKED]。理由：多數帖子本就無對應活動，拒絕會阻斷
--     既有正常對話功能、超出批准範圍；fallback 仍對未連結帖子執行
--     每對每帖每日 1 條，嚴於現況。本檔不使用 [F14_CTX_UNLINKED]。
--   D-4 本輪不做活動註冊表（event_id 值域正確性依賴管理員簽發）。
--   D-5 DB 只定錯誤前綴與技術訊息；用戶可見文案由 UI V2 契約另定。
--   D-6 夾具重設範圍見 sec08/03-fixture-scope.md。
--   D-7 0013 是否與 0001–0012 同批首次遠端套用，留待部署決策（M-02 未定），
--     不阻塞實作；本檔不寫死套用批次。
-- 首次套用前置檢查：0013 首次套用時庫尚無對話列，可直接收緊
--   context_key NOT NULL；若日後套用在已有對話列的庫上，須先回填
--   （以 service_role 按當下 posts.event_id 派生舊列的 context_key，
--   未連結者回填 'standalone:' || post_id）再收緊，否則 NOT NULL 會失敗。
-- 與 01 §5.1 草稿的差異（實作時定案）：
--   (a) 情境鍵派生移至 service_role 豁免判斷之前：豁免只跳過日計數與
--     未結束檢查，不跳過派生；否則 service_role 寫入的列 context_key
--     為 NULL，違反本檔末尾的 NOT NULL 約束。
--   (b) service_role 豁免由守衛本身寫入 audit_log（action =
--     'conversation.create.service_role'，actor_id 取當下 auth.uid()，
--     未設定時為 NULL），使豁免可稽核、不依賴呼叫方記得寫入；呼叫方
--     仍應在管理流程紀錄原因（DB 無法得知原因）。
--   (c) context_key 不可改的檢查併入同一守衛函數的 UPDATE 分支
--     （01 §4.2 允許「由 0013 另立小守衛」或併入；併入可維持物件計數
--     為 2 函數／2 觸發器／2 索引，與 01 §4.1 清單一致）。
--     party_lo／party_hi 為生成列，PostgreSQL 本身即拒絕寫入，無須另檢。
-- 錯誤前綴契約（UI V2 以前綴匹配映射文案，不解析中文全文）：
--   [F14_CTX_DAILY] 同情境同日已建立過對話；[F14_CTX_OPEN] 同情境已有
--   未結束對話（部分唯一索引違規 23505 亦對映至此）；[F14_CTX_TAMPER]
--   客戶端偽造情境識別。錯誤訊息不含表名／欄位名（D014）。
-- 回滾（須另行批准）：drop trigger trg_conversations_guard_context_daily_limit；
--   drop trigger trg_posts_guard_event_link；
--   drop function guard_conversation_context_daily_limit()；
--   drop function guard_post_event_link()；drop index
--   uq_conversations_context_open、idx_conversations_context_pair_created；
--   alter table conversations drop column context_key, party_lo, party_hi；
--   alter table posts drop column event_id；
--   grant insert on public.reviews to authenticated;（F-09 恢復，V0.4）
-- 注意：0007 的 alter default privileges 只對未來新建的表生效，不會恢復
--   已存在 reviews 表的已收回權限；真正的恢復風險是有人重跑
--   `grant ... on all tables`（0007:24 模式），防範靠常駐探針 G-17。
-- ============================================================

-- ------------------------------------------------------------
-- (a) F-14-PAIR 情境化守衛
-- 情境 =（無向對，情境鍵）。情境鍵由伺服器端派生、不信任客戶端：
--   已連結共享活動的帖子：'evt:' || posts.event_id；
--   未連結活動的帖子（D-3）：'standalone:' || post_id。
-- 計數規則（用戶定案）：同對同情境同 UTC 日 1 條、雙向共用、
--   pending／accepted／declined／closed 全計、成功建立後關閉不退額度、
--   未成功不消耗、當日被拒不得同一情境反覆申請、次日可重申請但受
--   未結束對話約束、同一情境有未結束對話時跨日亦不得重建、
--   保留每帳號每日 15 條總上限（既有 guard_conversation_daily_limit）。
-- ------------------------------------------------------------

-- 情境鍵的唯一來源：帖子連結的共享活動 id（沿用 0002 user_favorites.event_id
-- 的命名空間，即 data/events.json 的 id）。text、可空、無 FK（活動不在 DB 內，
-- 無表可掛）；值域正確性由「只有 service_role 可寫」（下方守衛）保證。
alter table public.posts add column if not exists event_id text;

-- 日計數與未結束檢查的相等比較鍵。存成欄位而非每次 JOIN 推導：計數查詢須高效
-- 且可建索引；且鍵在建立當下凍結，事後改 event_id 不溯及既往。
alter table public.conversations add column if not exists context_key text;

-- 無向對的正規化形式（STORED 生成列，由伺服器端計算，客戶端不可寫入）。
-- 沒有它，雙向計數須寫 OR 查詢，索引難用、易錯。
alter table public.conversations
  add column if not exists party_lo uuid
    generated always as (least(initiator_id, owner_id)) stored;
alter table public.conversations
  add column if not exists party_hi uuid
    generated always as (greatest(initiator_id, owner_id)) stored;

-- 情境守衛：派生 context_key＋日計數＋未結束檢查＋凍結檢查，四合一。
-- SECURITY DEFINER（同 guard_conversation_daily_limit 模式）：計數須以函數
-- 擁有者身份執行，不受呼叫者 SELECT 權限影響；search_path 鎖定。
-- 觸發器字母序即執行序（BEFORE INSERT）：
--   trg_conversations_force_created_at（既有，先，正規化 created_at）
--   → trg_conversations_guard_context_daily_limit（本守衛，取情境鎖 20261216）
--   → trg_conversations_guard_daily_limit（既有，取發起人鎖 20261214，計 15 條）
--   → trg_conversations_guard_status（既有，狀態機檢查，不取鎖）。
-- 兩把鎖的取得順序在所有交易中一致，無死結循環。
create or replace function public.guard_conversation_context_daily_limit()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_event_id text;
  v_open integer;
  v_today integer;
begin
  -- ---------- UPDATE 分支：情境鍵凍結 ----------
  -- context_key 在 INSERT 當下由本函數派生，此後不可改（01 §4.2）。
  -- service_role 豁免（管理流程）；一般使用者改動即明確拒絕（S2）。
  if tg_op = 'UPDATE' then
    if session_user = 'service_role' then
      return new;
    end if;
    if new.context_key is distinct from old.context_key then
      raise exception '[F14_CTX_TAMPER] 不允許修改情境識別';
    end if;
    return new;
  end if;

  -- ---------- INSERT 分支 ----------
  -- 步驟 1：拒絕客戶端自帶鍵（S2）。service_role 不在此拒絕（管理流程），
  --   但下方一律以派生值覆寫，不採信自帶值。
  if session_user <> 'service_role' and new.context_key is not null then
    raise exception '[F14_CTX_TAMPER] 不允許自行設定情境識別';
  end if;

  -- 步驟 2：讀帖派生鍵（SECURITY DEFINER 身份讀，不受 RLS 影響）。
  --   帖子不存在時 FK 已保證不會發生；防禦性處理：讀不到即拋錯，
  --   不得預設放行（此分支無錯誤前綴，因其在正常流程中不可達）。
  select p.event_id into v_event_id
  from public.posts p
  where p.id = new.post_id;
  if not found then
    raise exception '找不到對應帖子，無法派生情境';
  end if;
  if v_event_id is not null then
    new.context_key := 'evt:' || v_event_id;
  else
    -- D-3：未連結帖子採 fallback 獨立鍵放行，不拒絕。
    new.context_key := 'standalone:' || new.post_id::text;
  end if;

  -- 步驟 3：service_role 受控例外——跳過日計數與未結束檢查，但須留稽核痕跡。
  --   管理員（is_admin()）不豁免，以 authenticated 身份發起對話時同樣受限。
  --   稽核列由守衛本身寫入（action 固定，原因由管理流程另行記錄）；
  --   若本次 INSERT 隨後被其他守衛拒絕，交易回滾會一併撤銷本列。
  if session_user = 'service_role' then
    insert into public.audit_log (actor_id, action, target_type, target_id)
    values (auth.uid(), 'conversation.create.service_role', 'conversations', new.id);
    return new;
  end if;

  -- 步驟 4：取建議鎖（第一鍵 20261216，與 20261214／20261202 區分；
  --   第二鍵為「同一情境、同一無向對」，須與計數查詢的鍵完全一致）。
  perform pg_advisory_xact_lock(20261216,
    hashtext(new.context_key || ':' || least(new.initiator_id, new.owner_id)::text
      || ':' || greatest(new.initiator_id, new.owner_id)::text));

  -- 步驟 5：未結束檢查（跨日有效）。未結束 = status IN ('pending','accepted')，
  --   不含 declined：declined 是帖主已作出的終局決定，若亦視為未結束，
  --   被拒後次日重申請的用戶規則會被架空（01 §5.4）。
  select count(*) into v_open
  from public.conversations
  where context_key = new.context_key
    and party_lo = least(new.initiator_id, new.owner_id)
    and party_hi = greatest(new.initiator_id, new.owner_id)
    and status in ('pending', 'accepted');
  if v_open >= 1 then
    raise exception '[F14_CTX_OPEN] 同一情境已有未結束的對話';
  end if;

  -- 步驟 6：當日計數檢查。全部四種狀態皆計（closed 仍計，關閉不退額度）；
  --   只看當日建立（created_at 已由先執行的 force_created_at 正規化為 now()，
  --   日邊界為資料庫時區日，即 UTC 日）；失敗的 INSERT 不產生列、不消耗額度。
  select count(*) into v_today
  from public.conversations
  where context_key = new.context_key
    and party_lo = least(new.initiator_id, new.owner_id)
    and party_hi = greatest(new.initiator_id, new.owner_id)
    and created_at >= date_trunc('day', now());
  if v_today >= 1 then
    raise exception '[F14_CTX_DAILY] 同一情境今日已建立過對話，請明日再試';
  end if;

  return new;
end;
$$;

create trigger trg_conversations_guard_context_daily_limit
  before insert or update on public.conversations
  for each row execute function public.guard_conversation_context_daily_limit();

-- 帖子連結守衛：只有 service_role 可以寫入／修改 posts.event_id。
-- 一般使用者 INSERT 自帶 event_id、或 UPDATE 改 event_id，即明確拒絕（S2），
-- 不靜默還原。普通函數（同 guard_post_status 模式）：只檢查 NEW／OLD 的值，
-- 不須跨表讀取；豁免判斷用 current_user（非 DEFINER，current_user 即呼叫者）。
-- 管理員在發布審核時填入規範的 event_id（或事後糾正，事後糾正須同步寫
-- audit_log，由管理流程負責）；作者如需連結活動，發帖時只能用自由文字說明，
-- 由管理員在發布時填入。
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
  end if;
  return new;
end;
$$;

create trigger trg_posts_guard_event_link
  before insert or update on public.posts
  for each row execute function public.guard_post_event_link();

-- 日計數與未結束檢查的支撐索引。
create index if not exists idx_conversations_context_pair_created
  on public.conversations (context_key, party_lo, party_hi, created_at);

-- 「同一情境同時最多一條未結束對話」的縱深防禦（部分唯一索引）。
-- 即使守衛函數被繞過，同一情境同時最多一條未結束對話的物理約束仍在。
-- 違規時 PostgreSQL 拋 unique_violation（SQLSTATE 23505）；UI V2 契約須把
-- 23505 對映到 [F14_CTX_OPEN]。注意此索引對 service_role 同樣生效
-- （索引無角色例外，與既有 uq_conversations_open 一致）。
create unique index if not exists uq_conversations_context_open
  on public.conversations (context_key, party_lo, party_hi)
  where status in ('pending', 'accepted');

-- 首次套用時庫尚無對話列，可直接收緊 NOT NULL；若日後套用在已有對話列的庫上，
-- 須先回填（按當下 posts.event_id 派生，未連結者 'standalone:' || post_id）
-- 再收緊（見檔頭「首次套用前置檢查」）。
alter table public.conversations alter column context_key set not null;

-- ------------------------------------------------------------
-- (b) F-09：V0.4 前暫停 authenticated 的 reviews INSERT 權限
-- 做法：只收回表級 INSERT 權限，不改 RLS 政策、不刪歷史評價。
--   - 收回後，一般使用者經 PostgREST／Data API 直接 INSERT reviews
--     即在權限層被拒（42501），RLS 評估不到達。
--   - RLS INSERT 政策（0004:95–112）全文保留為第二層：V0.4 恢復授權
--     後立即重新生效，was_accepted／closed／雙方身份三條件零重建。
--   - SELECT 授權不動：歷史評價繼續公開可讀。
--   - service_role 不受影響（另有授權＋BYPASSRLS）：管理／匯入寫入、
--     anonymize_user 的 UPDATE 匿名化皆照常。
--   - 0007 的 alter default privileges 只對「未來新建的表」生效，
--     不會恢復已存在 reviews 表的已收回權限。
--   - 真正的恢復風險是有人重跑 `grant ... on all tables`（0007:24
--     模式）：該語句會悄悄恢復 reviews INSERT。防範靠常駐探針 G-17
--    （每次完整回歸皆跑），不是靠本檔。
-- 恢復（V0.4，須另行批准）：新 migration 執行
--   grant insert on public.reviews to authenticated;
-- 並同步移除 dbtest/00b-grants.sql 的測試鏡像收回、翻轉 G-17／
-- F09-PAUSE-02 預期、恢復 V0.4 驗收測試原預期。
-- ------------------------------------------------------------
revoke insert on public.reviews from authenticated;

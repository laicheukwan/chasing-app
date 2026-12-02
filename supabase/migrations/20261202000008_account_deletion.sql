-- ============================================================
-- CHASING V0.2 / S0 帳號刪除（A01 審查決策，見 ARCHITECTURE.md）
-- 0008：帳號刪除與匿名化保留——刪除函數、PII 遮罩、保留標記
-- 來源：D013（帳號刪除：刪除郵箱、頭像、私人收藏、關注、偏好及
-- 其他非必要個人資料；僅匿名化保留必要的交易、對話及安全歷史紀錄）
-- 注意：本檔案不動 0001–0007 的檔案，只以新 migration 放寬保留表
-- 外鍵欄位的可空性（見下方「為什麼要 DROP NOT NULL」）。
-- 函數不刪 auth.users：Auth 帳號由 A02 的 Edge Function 在收到本函數
-- 回傳的 ready_for_auth_deletion 後，以 Admin API 刪除。
-- 回滾：另立新 migration，以 DROP FUNCTION／DROP COLUMN 還原，
-- 不可直接修改已套用的 migration 檔。
-- ============================================================

-- ------------------------------------------------------------
-- 每張表的處理方式一覽（刪除 vs 匿名化保留）
--   硬刪除（私人資料，刪帳號後不應殘留）：
--     profiles、user_preferences、user_follows、user_favorites、
--     user_events、user_fanclubs、notifications、
--     posts（status pending／rejected，且無對話／領取碼／舉報參照）、
--     claim_codes（status pending／expired）、
--     storage.objects（avatars/{user_id}/ 下的頭像檔案列）
--   匿名化保留（必要歷史：交易、對話、安全紀錄）：
--     posts（published／closed；或 pending／rejected 但有參照時改匿名化）、
--     conversations（關閉未關閉者，雙方欄位視帳號置 NULL）、
--     messages（發送人為被刪帳號者置 NULL＋內文遮罩；對方訊息不動）、
--     reviews（評價者／被評價者為被刪帳號者置 NULL；內文只遮罩被刪帳號本人所寫）、
--     reports（舉報人／被舉報人／處理人為被刪帳號者置 NULL；內文只遮罩舉報人本人所寫）、
--     claim_codes（status used：claimer_id／used_by 置 NULL）、
--     audit_log（actor_id 置 NULL；target_id 保留 UUID 供稽核追蹤，不含個人識別資訊）
--   對外顯示規則：profiles 缺列，或保留列的 anonymized_at 非空，
--     一律顯示「已刪除的使用者」。
-- ------------------------------------------------------------

-- ------------------------------------------------------------
-- 為什麼要 DROP NOT NULL（S0 衝突的解法）
-- 0001–0004 的保留表外鍵欄位皆為 NOT NULL＋ON DELETE RESTRICT：
-- posts.author_id、conversations.initiator_id／owner_id、
-- messages.sender_id、reviews.reviewer_id／reviewee_id、
-- reports.reporter_id。若不放寬，刪帳號只能硬刪這些歷史紀錄，
-- 與 D013「匿名化保留必要的交易、對話及安全歷史紀錄」衝突。
-- 本檔把上述 7 個欄位改為可空，置 NULL 即代表「該方帳號已刪除」；
-- 新寫入仍由 RLS 政策要求 auth.uid() = 作者／發送人，不會產生
-- 無主的新紀錄（service_role 寫入的匿名化列除外）。
-- 不採墓碑表（deleted_users）的理由：外鍵置 NULL 後，保留列已無
-- user_id 可再 join 回墓碑表，墓碑表無法驅動對外顯示；顯示必須靠
-- 保留列自身的 anonymized_at 標記。刪除稽核則由 audit_log 的
-- account_deleted 紀錄承擔（target_id 保留被刪帳號 UUID），
-- 不需另建一張只有管理員能讀的墓碑表。
-- ------------------------------------------------------------
alter table public.posts alter column author_id drop not null;
alter table public.conversations alter column initiator_id drop not null;
alter table public.conversations alter column owner_id drop not null;
alter table public.messages alter column sender_id drop not null;
alter table public.reviews alter column reviewer_id drop not null;
alter table public.reviews alter column reviewee_id drop not null;
alter table public.reports alter column reporter_id drop not null;

-- ------------------------------------------------------------
-- anonymized_at：匿名化保留標記（NULL＝未匿名化；非空＝該列所涉
-- 帳號已刪除）。對外顯示以此欄位判斷是否顯示「已刪除的使用者」，
-- 不以 user_id 欄位是否為 NULL 判斷（claim_codes.claimer_id、
-- reports.target_user_id、audit_log.actor_id 原本就可為 NULL，
-- 空值另有含義，不代表帳號已刪除）。
-- ------------------------------------------------------------
alter table public.posts add column if not exists anonymized_at timestamptz;
alter table public.conversations add column if not exists anonymized_at timestamptz;
alter table public.messages add column if not exists anonymized_at timestamptz;
alter table public.reviews add column if not exists anonymized_at timestamptz;
alter table public.reports add column if not exists anonymized_at timestamptz;
alter table public.claim_codes add column if not exists anonymized_at timestamptz;
alter table public.audit_log add column if not exists anonymized_at timestamptz;

-- ------------------------------------------------------------
-- reports_has_target 約束放寬：原約束要求舉報至少有一個目標
--（target_user_id／target_post_id／target_message_id 其一非空）。
-- 匿名化時「唯一目標就是被刪帳號」的舉報（例如 B 舉報 D，
-- 無帖子／訊息目標）會因 target_user_id 置 NULL 而違反此約束，
-- 導致整個刪除交易失敗。改為：匿名化過的舉報（anonymized_at
-- 非空）可無目標；未匿名化的舉報仍須有目標（原意不變）。
-- ------------------------------------------------------------
alter table public.reports drop constraint reports_has_target;
alter table public.reports add constraint reports_has_target check (
  target_user_id is not null
  or target_post_id is not null
  or target_message_id is not null
  or anonymized_at is not null
);

-- ------------------------------------------------------------
-- PII 遮罩（redact_pii）：歷史內容檢查的自動化部分
-- 檢查範圍與保留期限說明：
--   自動遮罩只處理「被刪帳號本人撰寫的文字」中的聯絡方式
--   （郵箱、中國大陸手機 1[3-9]xxxxxxxxx、台灣手機 09xxxxxxxx、
--   香港手機／+852），因為這是可由規則可靠識別的個人識別資訊。
--   中／台手機可含國碼前綴 +86／0086、+886／00886（可選空格／連字號
--   分隔）；台灣國際寫法去 0（+886 9xxxxxxxx），本地寫法保留 0，
--   兩種皆遮罩。不含「+」的裸國碼（如 8613812345678）不在範圍，
--   與香港模式（只認 +852）一致，避免誤傷普通長數字。
--   對方撰寫、提及被刪帳號的文字不自動改寫（那是對方的內容），
--   留待管理員在舉報／爭議處理時人工覆核。
--   姓名、通訊軟體帳號等寫在散文裡的識別資訊無法由規則可靠識別，
--   同樣列為人工覆核範圍，不在本函數假裝處理。
--   保留期限：匿名化保留的歷史（評價、舉報、稽核、已核銷領取碼、
--   已關閉對話與訊息）保留至相關爭議／稽核需求結束；建議管理員
--   每年覆核一次，逾期的匿名化紀錄由人工清理。V0.2 不做自動刪除，
--   避免營運無人值守時誤刪爭議證據。
--   注意：此為盡力而為（best-effort）的遮罩，不是保證——
--   呼叫端不得以「已遮罩」為由對外宣稱歷史內容絕無個人識別資訊。
-- ------------------------------------------------------------
create or replace function public.redact_pii(p_text text)
returns text
language sql
immutable
as $$
  select regexp_replace(
    regexp_replace(
      regexp_replace(
        regexp_replace(
          coalesce(p_text, ''),
          -- 郵箱
          '[A-Za-z0-9._%+\-]+@[A-Za-z0-9.\-]+\.[A-Za-z]{2,}', '[已移除的聯絡方式]', 'g'),
        -- 中國大陸手機（11 碼，1[3-9] 開頭；前後須為非數字，避免截斷更長的數字串）
        -- D1 修復（第三波）：可含可選國碼前綴 +86／0086（可選空格／連字號分隔），
        -- 比照香港模式；無空格的 +8613812345678、008613812345678 先前因國碼數字
        -- 破壞左邊界而漏判。\1 左邊界、\2 外層國碼組、\3 內層國碼、\4 右邊界。
        '(^|[^0-9])((\+86|0086)[\s\-]?)?1[3-9][0-9]{9}([^0-9]|$)', '\1[已移除的聯絡方式]\4', 'g'),
      -- 台灣手機（09 開頭 10 碼）
      -- D1 修復（第三波）：可含可選國碼前綴 +886／00886；國際寫法去 0
      -- （+886912345678）與本地寫法保留 0（+8860912345678）皆遮罩。
      -- 以 alternation 區分：去 0 形式只在有國碼前綴時成立，裸 9 開頭
      -- 9 位數字（如 912345678）不誤判；單純在 09 前加可選 0 會誤傷。
      -- \1 左邊界、\2 整支號碼、\3 內層國碼、\4 右邊界。
      '(^|[^0-9])((\+886|00886)[\s\-]?0?9[0-9]{8}|09[0-9]{8})([^0-9]|$)', '\1[已移除的聯絡方式]\4', 'g'),
    -- 香港手機（5／6／9 開頭 8 碼，可含 +852 前綴）
    '(^|[^0-9])((\+852[\s\-]?)?[569][0-9]{7})([^0-9]|$)', '\1[已移除的聯絡方式]\4', 'g');
$$;

-- 0007 設了 alter default privileges：新函數建立時會自動授權給
-- anon／authenticated。刪除函數與遮罩函數只准 service_role 執行，
-- 此處立即收回（遮罩函數本身不讀資料，但不對外開放可減少濫用面）。
revoke execute on function public.redact_pii(text) from public, anon, authenticated;
grant execute on function public.redact_pii(text) to service_role;

-- ------------------------------------------------------------
-- 寫入時聯絡方式遮罩（F-08，D005；S0-L2 自動遮罩）
-- posts／reviews／profiles 的公開欄位在寫入時即以 redact_pii 遮罩手機／郵箱，
-- 原文不進資料庫；前端遮罩不再是唯一防線。
-- 限制（best-effort，與 redact_pii 相同）：只處理連續數字的手機
-- （中／台／港）與郵箱；帶空格或橫線的手機、微信號、QQ 號、姓名等
-- 不在範圍，不得對外宣稱已完全消除聯絡方式。
-- 本函數為 SECURITY DEFINER：redact_pii 只授權 service_role，
-- 一般使用者寫入時觸發器須以函數擁有者身份呼叫遮罩，否則寫入會
-- 因權限不足失敗；函數只轉換當筆 NEW 的文字欄位、不讀任何資料，
-- 直接呼叫時 NEW 為 NULL 即原樣回傳 NULL，不洩漏資料（見測試 G-12）。
-- search_path 鎖定，避免搜尋路徑劫持。
-- 注意：本函數須保留 EXECUTE 授權（0007 預設授權）：觸發器函數須由
-- 觸發使用者持有 EXECUTE，收回會導致寫入失敗（F-11 流程規範）。
-- ------------------------------------------------------------
create or replace function public.mask_contact_on_write()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  -- NULL 保持 NULL：redact_pii 會把 NULL 轉為空字串，須先判斷。
  if tg_table_name = 'posts' then
    -- F-22（第 6 輪第二輪，P2）：title 亦為公開欄位，先前只遮罩 body／venue／
    -- meet_where／meet_time，標題含手機號會原文存入、公開可讀；此處補上。
    if new.title is not null then new.title := public.redact_pii(new.title); end if;
    if new.body is not null then new.body := public.redact_pii(new.body); end if;
    if new.venue is not null then new.venue := public.redact_pii(new.venue); end if;
    if new.meet_where is not null then new.meet_where := public.redact_pii(new.meet_where); end if;
    if new.meet_time is not null then new.meet_time := public.redact_pii(new.meet_time); end if;
  elsif tg_table_name = 'reviews' then
    if new.body is not null then new.body := public.redact_pii(new.body); end if;
  elsif tg_table_name = 'profiles' then
    -- F-23（第 6 輪第二輪，P2）：profiles 為公開可讀（select 政策 using (true)），
    -- bio／nickname 是公開自由文字欄位，寫入時同以 redact_pii 遮罩。
    -- 依據：已批准的 F-08「公開 posts、reviews 等欄位須有伺服器端防洩漏措施」
    -- 中的「等欄位」涵蓋其他公開自由文字欄位；此為協調員依該決策所做的
    -- 實施決定（見 dbtest/round6-results.md 第二輪章節），供用戶最終確認。
    if new.nickname is not null then new.nickname := public.redact_pii(new.nickname); end if;
    if new.bio is not null then new.bio := public.redact_pii(new.bio); end if;
  end if;
  return new;
end;
$$;

create trigger trg_posts_mask_contact
  before insert or update on public.posts
  for each row execute function public.mask_contact_on_write();

create trigger trg_reviews_mask_contact
  before insert or update on public.reviews
  for each row execute function public.mask_contact_on_write();

-- F-23：profiles 公開可讀，bio／nickname 寫入時遮罩聯絡方式（見上方函數註解）。
create trigger trg_profiles_mask_contact
  before insert or update on public.profiles
  for each row execute function public.mask_contact_on_write();

-- ------------------------------------------------------------
-- anonymize_user：帳號刪除／匿名化函數（S0 核心）
-- 只能由 service_role 執行；A02 的 Edge Function 持 service_role
-- 金鑰呼叫，呼叫前須先完成使用者身份再驗證（見 T-V02-03）。
-- 執行順序（RESTRICT 外鍵要求，缺一不可）：
--   1. 守衛＋同一帳號建議鎖＋帳號存在檢查
--   2. 領取碼：未完成的先刪（先刪才不會擋住之後刪帖子）
--   3. 對話：未關閉的先關閉，再把被刪帳號一方置 NULL
--   4. 訊息：被刪帳號發送的置 NULL＋內文遮罩
--   5. 帖子：無參照的草稿（pending／rejected）刪除；其餘匿名化保留
--   6. 評價、舉報、稽核：被刪帳號一方置 NULL（＋本人文字遮罩）
--   7. 私人表與通知：硬刪除（此時已無任何 RESTRICT 參照擋住）
--   8. 頭像 Storage 列刪除（檔案本體由 Edge Function 以 Storage API 刪）
--   9. 寫入 audit_log（account_deleted），回傳待刪 Auth 帳號狀態
-- 本函數絕不刪除 auth.users：Auth 帳號刪除是不可逆的身份操作，
-- 由 Edge Function 在收到 ready_for_auth_deletion 回傳後，
-- 以 Admin API 執行；若該步失敗，匿名化結果仍保留，可重試 Auth 刪除。
-- 單一交易：任一步驟失敗即全部回滾，不會留下刪一半的帳號。
-- 權限設計（兩層，缺一不可）：
--   (a) 執行權：REVOKE FROM public／anon／authenticated，只 GRANT 給
--       service_role——一般使用者在權限層即被拒（42501）。
--   (b) 函數內守衛：以呼叫者的 JWT role 判斷是否為 service_role。
--       注意：SECURITY DEFINER 函數內的 current_user 是函數擁有者，
--       不是呼叫者，所以不能用 current_user 分辨呼叫者；
--       auth.jwt() 仍反映呼叫者的 JWT，role 欄位才是正確依據。
--   函數擁有者必須是 service_role（見下方 OWNER TO）：
--   0001／0003 的守衛觸發器以 current_user 判斷是否為 service_role；
--   若函數由 postgres 擁有，函數內 current_user = 'postgres'，
--   守衛會把匿名化改寫靜默還原（S2 機制），函數回傳成功、實際卻
--   未匿名化。改由 service_role 擁有，函數內 current_user 才是
--   'service_role'，守衛放行。本地測試環境 migrations 本就以
--   service_role 執行，此句為無操作；遠端 Supabase 以 postgres
--   套用時此句才生效。
-- ------------------------------------------------------------
create or replace function public.anonymize_user(p_user_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = public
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

  -- 同一帳號不可並行執行兩次刪除（沿用 0003 訊息上限的建議鎖做法）
  perform pg_advisory_xact_lock(20261208, hashtext(p_user_id::text));

  -- 帳號須存在；profiles 缺列代表已刪除過，本函數不可重複執行。
  -- Edge Function 應以 audit_log 是否已有 account_deleted 紀錄
  --（target_id = 該帳號）判斷是否已處理，而非重複呼叫本函數。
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

  -- (6c) 稽核：行為人為被刪帳號者置 NULL；target_id 保留 UUID 供追蹤。
  update public.audit_log
  set actor_id = null,
      anonymized_at = now()
  where actor_id = p_user_id;
  get diagnostics v_audit_anonymized = row_count;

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

  -- (9) 寫入稽核：帳號刪除本身留痕（actor_id 為 NULL，代表服務端操作；
  -- target_id 保留被刪帳號 UUID，供日後追蹤，不含個人識別資訊）。
  insert into public.audit_log (actor_id, action, target_type, target_id)
  values (null, 'account_deleted', 'user', p_user_id);

  -- 回傳：待刪 Auth 帳號狀態。Edge Function 收到後，以 Admin API
  -- 刪除 Auth 帳號，並以 Storage API 刪除 storage_paths_to_delete
  -- 所列檔案；任一步失敗都可重試，匿名化結果已寫入，不會重複執行。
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
      'audit_log', v_audit_anonymized
    ),
    'storage_paths_to_delete', to_jsonb(v_storage_paths),
    'note', '本函數不刪除 auth.users；請 Edge Function 以 Admin API 刪除 Auth 帳號，並以 Storage API 刪除 storage_paths_to_delete 所列檔案。'
  );
end;
$$;

-- 函數擁有者必須是 service_role（理由見上方權限設計說明）。
-- 遠端 Supabase 以 postgres 套用時，postgres 為超級使用者，可轉移擁有權；
-- 本地測試環境 migrations 已由 service_role 執行，此句為無操作。
alter function public.anonymize_user(uuid) owner to service_role;

-- 執行權：只准 service_role（見上方 (a)；0007 的預設授權會自動放行
-- anon／authenticated，此處立即收回）。
revoke execute on function public.anonymize_user(uuid) from public, anon, authenticated;
grant execute on function public.anonymize_user(uuid) to service_role;

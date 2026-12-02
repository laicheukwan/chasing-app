-- ============================================================
-- CHASING V0.2 / A01 後端基礎設施
-- 0003：posts、conversations、messages
-- 來源：設計文件《CHASING 帳號系統與雲端資料架構升級》第 7、8 頁
-- 注意：對話與訊息的完整功能屬 V0.3；本檔案只建表與權限，
-- 不實作 V0.3 前端流程。訊息上限（D003）由伺服器端計數強制執行。
-- ============================================================

-- ------------------------------------------------------------
-- posts：統一承接無料、周邊與場館情報三類內容，一張表一種狀態機
-- 只有 published 才對其他人可見；軟刪除（deleted_at），不硬刪。
-- ------------------------------------------------------------
create table if not exists public.posts (
  id uuid primary key default gen_random_uuid(),
  author_id uuid not null references auth.users (id) on delete restrict,
  kind text not null check (kind in ('info', 'free', 'goods')),
  star_id text,
  title text not null,
  body text,
  status text not null default 'pending'
    check (status in ('pending', 'published', 'rejected', 'closed')),
  price numeric(12, 2),
  deal_type text,
  venue text,
  meet_where text,
  meet_time text,
  deleted_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists idx_posts_author_id on public.posts (author_id);
create index if not exists idx_posts_status on public.posts (status);
-- 已發布帖子公開列表常用查詢（依建立時間倒序）
create index if not exists idx_posts_published_created on public.posts (created_at desc)
  where status = 'published' and deleted_at is null;

create trigger trg_posts_updated_at
  before update on public.posts
  for each row execute function public.set_updated_at();

-- 帖子狀態守衛：使用者新增一律進 pending，任何人不得自行把帖子改為 published；
-- author_id 不可轉移，created_at 不可改（F-05）。已發布帖子改內容後轉 pending
-- 重新審核（F-04，已批准決策）。service_role（管理流程）不受限。
-- S2：非法寫入改為明確拒絕，不再靜默改值（INSERT 降級、UPDATE 還原皆改為拋錯）。
create or replace function public.guard_post_status()
returns trigger
language plpgsql
as $$
begin
  if tg_op = 'INSERT' then
    if current_user <> 'service_role' then
      -- S2：帶非 pending 狀態新增時明確拒絕，不再靜默降為 pending；
      -- status 為 pending（含欄位預設值）時放行，合法插入不受影響。
      if new.status is distinct from 'pending' then
        raise exception '新增的帖子必須先經過審核';
      end if;
    end if;
    return new;
  end if;
  if current_user <> 'service_role' then
    if new.status = 'published' and old.status <> 'published' then
      raise exception '只有管理員可以將帖子設為已發布';
    end if;
    -- F-05：created_at 改動即拒絕（防頂帖：公開列表按 created_at 倒序），不轉 pending。
    if new.created_at is distinct from old.created_at then
      raise exception '不允許修改此欄位';
    end if;
    -- S2：轉移 author_id 時明確拒絕，不再靜默還原為舊值。
    if new.author_id is distinct from old.author_id then
      raise exception '不允許轉移帖子作者';
    end if;
    -- F-04（已批准決策：作者可以修改自己發布的帖子，修改後必須重新審核）：
    -- 已發布帖子的內容欄位任一改動，即把狀態轉為 pending 重新審核。
    -- 狀態轉換本身就是決策規定的審核流程，作者看得到帖子變為 pending，
    -- 不是 D014 禁止的靜默還原。只改 status 為 closed／pending、或純下架
    --（只設 deleted_at、內容不動）時不受影響。
    -- F-21（第 6 輪第二輪，P1）：條件不可含「new.deleted_at is null」——
    -- 舊條件讓作者可用兩次 UPDATE 繞過重審：先改內容＋設 deleted_at
    --（下架中改內容不轉 pending），再取消 deleted_at 恢復顯示，
    -- 未審核的新內容即以 published 狀態公開。現改為：已發布帖子內容欄位
    -- 任一改動即轉 pending，無論是否同時下架；改內容＋下架後再取消下架，
    -- 狀態已是 pending，不會回到 published。
    -- 縱深防禦：已發布帖子由已軟刪恢復為未刪除時亦轉 pending——下架期間
    -- 的內容即使未被改動，恢復顯示前亦須重新審核，避免下架狀態被用作
    -- 繞過審核的中繼。
    if old.status = 'published'
      and new.status = 'published'
      and (new.title is distinct from old.title
        or new.body is distinct from old.body
        or new.kind is distinct from old.kind
        or new.price is distinct from old.price
        or new.deal_type is distinct from old.deal_type
        or new.venue is distinct from old.venue
        or new.meet_where is distinct from old.meet_where
        or new.meet_time is distinct from old.meet_time
        or new.star_id is distinct from old.star_id
        or (old.deleted_at is not null and new.deleted_at is null)) then
      new.status := 'pending';
    end if;
  end if;
  return new;
end;
$$;

create trigger trg_posts_guard_status
  before insert or update on public.posts
  for each row execute function public.guard_post_status();

-- F-25（第 6 輪第三輪，P1）：posts INSERT 自帶 created_at 可偽造——
-- 未來日期帖經管理員發布後即永久置頂（公開列表按 created_at desc 排序）。
-- 非 service_role 的 INSERT 一律強制覆寫 created_at 為 now()
--（共用 force_created_at_now，0001）；service_role 豁免。
create trigger trg_posts_force_created_at
  before insert on public.posts
  for each row execute function public.force_created_at_now();

-- F-14（資料庫層緩解，V0.2）：posts 每人每日最多建立 35 條（防洗版）。
-- 仿 guard_message_limit() 模式（下方 messages 段）：交易級建議鎖＋按日計數；
-- 完整的滑動視窗頻率限制、IP 層限流、行為分析仍屬 V0.3（Edge Function／
-- API 閘道層），本上限只是緩解，不是完整速率限制。
-- SECURITY DEFINER：計數須以函數擁有者身份執行，不受呼叫者 SELECT 權限影響
--（與 guard_message_limit 同理）；search_path 鎖定。
-- 注意：SECURITY DEFINER 函數內的 current_user 是函數擁有者（非呼叫者），
-- 故 service_role 豁免須用 session_user 判斷（實測確認）。
-- service_role 不受限（管理流程／夾具／匿名化）；postgres 經 SQL Editor 操作
-- 亦受限（與既有守衛只放行 service_role 的設計一致）。
-- 上限數字（B07 修復 D2，2026-12-02 親手量測）：對照庫（無 F-14 上限）跑完
-- 基線套件 03–15（16 號檔前）後量測，方法為 created_at >= date_trunc('day', now())
-- 按 author_id 分組計數取最大值；實測最大值為 A 的 22 則（前 5 名：A 22、B 1，
-- 其餘為 0；審查員實測亦為 22，交叉核對一致）。
-- 公式：量測最大值 × 1.5、取整至 5 的倍數——22 × 1.5 = 33，取整至 5 的倍數為 35。
-- 舊值 25（B07 初版，量測依據有誤）僅比基線最大值多 3，餘裕不足；新值 35
-- 比基線最大值多 13（約 59% 餘裕）。最終數字仍待產品確認。
-- 「日」以資料庫時區的日為準（Supabase 為 UTC 日，非 KST 日）。
create or replace function public.guard_post_daily_limit()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_count integer;
begin
  if session_user = 'service_role' then
    return new;
  end if;
  perform pg_advisory_xact_lock(20261214, hashtext(new.author_id::text));
  select count(*) into v_count
  from public.posts
  where author_id = new.author_id
    and created_at >= date_trunc('day', now());
  if v_count >= 35 then
    raise exception '每人每日最多建立 35 則帖子';
  end if;
  return new;
end;
$$;

create trigger trg_posts_guard_daily_limit
  before insert on public.posts
  for each row execute function public.guard_post_daily_limit();

alter table public.posts enable row level security;

-- 所有人可讀已發布且未刪除的帖子；作者可讀自己的任何狀態帖子
create policy "posts 已發布公開可讀，作者可讀自己的"
  on public.posts for select
  using (
    (status = 'published' and deleted_at is null)
    or auth.uid() = author_id
  );

-- 新增只能以自己為作者
create policy "posts 只能以自己為作者新增"
  on public.posts for insert
  with check (auth.uid() = author_id);

-- 只能改自己的帖子（狀態改為 published 由觸發器擋下）
create policy "posts 只能改自己的"
  on public.posts for update
  using (auth.uid() = author_id)
  with check (auth.uid() = author_id);

-- 硬刪除不開放給一般使用者；下架走 deleted_at 軟刪除
-- （service_role 不受 RLS 限制，可由管理流程執行）

-- ------------------------------------------------------------
-- conversations：由「聯絡申請」升級而來
-- 先申請、對方同意後才進入可對話狀態；一組（帖子、申請人）只能有一條
-- 未關閉對話，靠唯一約束防重複申請。
-- ------------------------------------------------------------
create table if not exists public.conversations (
  id uuid primary key default gen_random_uuid(),
  post_id uuid not null references public.posts (id) on delete restrict,
  initiator_id uuid not null references auth.users (id) on delete restrict,
  owner_id uuid not null references auth.users (id) on delete restrict,
  status text not null default 'pending'
    check (status in ('pending', 'accepted', 'declined', 'closed')),
  -- F-09：是否曾被接受過（衍生欄位）。status 只是當前狀態，pending→closed
  --（申請人撤回／帖主關閉）與 declined→closed 的對話同樣是 closed，
  -- 無法區分是否曾經 accepted；reviews 政策須憑本欄位判斷評價資格。
  -- 只由 guard_conversation_status 在合法接受時置 true，使用者不得自行改動。
  was_accepted boolean not null default false,
  contact_revealed_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint conversations_initiator_not_owner check (initiator_id <> owner_id)
);

create index if not exists idx_conversations_post_id on public.conversations (post_id);
create index if not exists idx_conversations_initiator_id on public.conversations (initiator_id);
create index if not exists idx_conversations_owner_id on public.conversations (owner_id);

-- 未關閉對話每組（帖子、申請人）唯一；已關閉的可再申請
create unique index if not exists uq_conversations_open
  on public.conversations (post_id, initiator_id)
  where status <> 'closed';

create trigger trg_conversations_updated_at
  before update on public.conversations
  for each row execute function public.set_updated_at();

-- 對話狀態守衛：pending → accepted / declined 只有帖子作者（owner）可以；
-- 已非 pending 後只允許改為 closed；關鍵欄位不可轉移。
-- 新增一律進 pending，不得自行寫入 accepted 或偽造聯絡方式揭露時間（M1）。
-- S2：非法寫入改為明確拒絕，不再靜默改值（INSERT 降級、UPDATE 還原皆改為拋錯）。
create or replace function public.guard_conversation_status()
returns trigger
language plpgsql
as $$
begin
  if current_user = 'service_role' then
    return new;
  end if;
  if tg_op = 'INSERT' then
    -- S2：帶非 pending 狀態或自行寫入聯絡方式揭露時間時明確拒絕，不再靜默改寫；
    -- status 為 pending（含欄位預設值）且未寫入揭露時間時放行，合法申請不受影響。
    if new.status is distinct from 'pending' then
      raise exception '新增的對話必須先經過審核';
    end if;
    if new.contact_revealed_at is not null then
      raise exception '不允許自行設定聯絡方式揭露時間';
    end if;
    -- F-09：was_accepted 是衍生欄位，新增時只能是預設 false；
    -- 自帶 true 即明確拒絕（防偽造「曾被接受」的資格再評價）。
    if new.was_accepted is distinct from false then
      raise exception '不允許自行設定對話接受狀態';
    end if;
    -- F-02：聯絡申請只能向帖子作者、針對已發布帖子提出；帖子未發布、
    -- 已軟刪或作者已刪帳號（author_id 為 NULL）時一律拒絕。
    -- 注意：此查詢受 posts 的 RLS 限制——未發布帖子對申請人不可見，
    -- 查不到同樣拒絕，與政策層的檢查一致（縱深防禦）。
    if not exists (select 1 from public.posts p
                   where p.id = new.post_id
                     and p.author_id = new.owner_id
                     and p.status = 'published'
                     and p.deleted_at is null) then
      raise exception '只能向已發布帖子的作者提出聯絡申請';
    end if;
    return new;
  end if;
  if old.status = 'pending'
    and new.status in ('accepted', 'declined')
    and auth.uid() <> old.owner_id then
    raise exception '只有帖子作者可以接受或拒絕聯絡申請';
  end if;
  if old.status <> 'pending'
    and new.status <> old.status
    and new.status <> 'closed' then
    raise exception '對話狀態不允許此變更';
  end if;
  -- F-09：was_accepted 為衍生欄位——合法 pending→accepted 時由觸發器置 true
  --（本次接受本身已由上方帖主身份檢查把關，置 true 不是靜默還原非法寫入）；
  -- 其餘任何與舊值不同的改動（例如 declined→closed 時自帶 true 偽造資格、
  -- 直接把已接受改回 false 洗白）一律明確拒絕。
  if old.status = 'pending' and new.status = 'accepted' then
    new.was_accepted := true;
  elsif new.was_accepted is distinct from old.was_accepted then
    raise exception '不允許自行設定對話接受狀態';
  end if;
  -- M1/S11 補漏（第 5 輪審查 F-01，P0）：UPDATE 亦不得改動 contact_revealed_at；
  -- 揭露時間只能由管理流程（service_role）寫入，函數開頭已對 service_role 提前放行，
  -- 故此處只擋一般使用者。INSERT 分支早已擋下自行寫入，UPDATE 分支先前漏了。
  if new.contact_revealed_at is distinct from old.contact_revealed_at then
    raise exception '不允許修改此欄位';
  end if;
  -- F-05：created_at 改動即拒絕（防偽造對話建立時間）。
  if new.created_at is distinct from old.created_at then
    raise exception '不允許修改此欄位';
  end if;
  -- S2：改動關鍵欄位時明確拒絕，不再靜默還原為舊值。
  if new.post_id is distinct from old.post_id
    or new.initiator_id is distinct from old.initiator_id
    or new.owner_id is distinct from old.owner_id then
    raise exception '不允許修改此欄位';
  end if;
  return new;
end;
$$;

create trigger trg_conversations_guard_status
  before insert or update on public.conversations
  for each row execute function public.guard_conversation_status();

-- F-25（第 6 輪第三輪，P1）：conversations INSERT 自帶 created_at 可偽造——
-- 非 service_role 的 INSERT 一律強制覆寫 created_at 為 now()
--（共用 force_created_at_now，0001）；service_role 豁免。
create trigger trg_conversations_force_created_at
  before insert on public.conversations
  for each row execute function public.force_created_at_now();

-- F-14（資料庫層緩解，V0.2）：對話每人每日最多新增 15 條（防跨多帖子向同一
-- 受害者各開一條對話、各發 10 條訊息，繞過單會話上限的騷擾向量）。
-- 模式與 guard_post_daily_limit 相同（advisory-lock＋按日計數、SECURITY DEFINER、
-- session_user 豁免 service_role）。
-- 上限數字（B07 修復 D2，2026-12-02 親手量測）：對照庫（無 F-14 上限）跑完
-- 基線套件 03–15（16 號檔前）後量測，方法為 created_at >= date_trunc('day', now())
-- 按 initiator_id 分組計數取最大值；實測最大值為 B 的 10 條（C 為 7 條；
-- 審查員實測亦為 B 10／C 7，交叉核對一致）。
-- 公式：量測最大值 × 1.5、取整至 5 的倍數——10 × 1.5 = 15。
-- 舊值 10（B07 初版，量測依據有誤）恰等於基線最大嘗試量、零餘裕；新值 15
-- 比基線最大值多 5（50% 餘裕）。最終數字仍待產品確認。
-- 注意：triage 另建議的「每 (initiator, owner) 對每日 1 條」本輪未實作——
-- 現有基線夾具與測試（02b 的 C1–C5、03 的 C6／C8、10 的 R-99）單日即有
-- 同一對（B→A）多條合法對話，1 條上限會直接擋掉基線；須產品確認並重設
-- 夾具／測試後再以追蹤 migration 實作，見成果文件。
create or replace function public.guard_conversation_daily_limit()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_count integer;
begin
  if session_user = 'service_role' then
    return new;
  end if;
  perform pg_advisory_xact_lock(20261214, hashtext(new.initiator_id::text));
  select count(*) into v_count
  from public.conversations
  where initiator_id = new.initiator_id
    and created_at >= date_trunc('day', now());
  if v_count >= 15 then
    raise exception '每人每日最多建立 15 條對話';
  end if;
  return new;
end;
$$;

create trigger trg_conversations_guard_daily_limit
  before insert on public.conversations
  for each row execute function public.guard_conversation_daily_limit();

alter table public.conversations enable row level security;

-- 只有對話雙方可讀寫；非參與者以任何方式都查不到
create policy "conversations 只有雙方可讀"
  on public.conversations for select
  using (auth.uid() = initiator_id or auth.uid() = owner_id);

-- F-02：聯絡申請只能向帖子作者、針對已發布帖子提出（原政策只驗申請人身份，
-- 不驗 owner 與帖子狀態）。帖子作者已刪帳號（author_id 為 NULL）時
-- author_id = owner_id 恆不成立，申請同樣被拒。
drop policy if exists "conversations 只能以自己為申請人新增" on public.conversations;

create policy "conversations 只能以自己為申請人新增"
  on public.conversations for insert
  with check (
    auth.uid() = initiator_id
    and exists (
      select 1 from public.posts p
      where p.id = post_id
        and p.author_id = owner_id
        and p.status = 'published'
        and p.deleted_at is null
    )
  );

create policy "conversations 只有雙方可改狀態"
  on public.conversations for update
  using (auth.uid() = initiator_id or auth.uid() = owner_id)
  with check (auth.uid() = initiator_id or auth.uid() = owner_id);

-- ------------------------------------------------------------
-- messages：真人聊天訊息（V0.3 功能，本表先建）
-- 上限：每人每會話最多 10 條（D003），由伺服器端計數擋下第 11 條，
-- 不能只靠前端；V0.3 可改為伺服器端可配置上限。
-- 冪等鍵 client_msg_id：雙擊或重送只會得到同一筆結果。
-- 聯絡方式（手機號、通訊帳號）在顯示層自動打碼，原始內容的存取只限對話雙方。
-- ------------------------------------------------------------
create table if not exists public.messages (
  id uuid primary key default gen_random_uuid(),
  conversation_id uuid not null references public.conversations (id) on delete restrict,
  sender_id uuid not null references auth.users (id) on delete restrict,
  body text not null,
  client_msg_id text not null,
  read_at timestamptz,
  created_at timestamptz not null default now(),
  unique (conversation_id, client_msg_id)
);

create index if not exists idx_messages_conversation_id on public.messages (conversation_id, created_at);

-- 每人每會話最多 10 條：伺服器端計數，超過即拒絕寫入。
-- 並行保護（S1）：同一（會話、發送人）先取交易級建議鎖，避免兩個並行寫入
-- 同時看到 9 條而雙雙放行；鎖在交易結束時自動釋放。
-- F-08：本函數為 SECURITY DEFINER——0007 已收回 authenticated 對 messages
-- 的直接 SELECT，觸發器內部計數若以呼叫者身份執行，會因無 SELECT 權限而失敗，
-- 連合法寫入都會被擋；改為以函數擁有者身份執行，計數不受權限收回影響。
-- search_path 鎖定，避免搜尋路徑劫持。本函數只計數、不回傳資料，
-- 直接呼叫時 NEW 為 NULL 即回傳 NULL，不洩漏資料（見測試 G-12）。
create or replace function public.guard_message_limit()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  msg_count integer;
begin
  perform pg_advisory_xact_lock(20261202, hashtext(new.conversation_id::text || ':' || new.sender_id::text));
  select count(*) into msg_count
  from public.messages
  where conversation_id = new.conversation_id
    and sender_id = new.sender_id;
  if msg_count >= 10 then
    raise exception '每人每會話最多 10 條訊息';
  end if;
  return new;
end;
$$;

create trigger trg_messages_guard_limit
  before insert on public.messages
  for each row execute function public.guard_message_limit();

-- F-25（第 6 輪第三輪，P1）：messages INSERT 自帶 created_at 可偽造——
-- 非 service_role 的 INSERT 一律強制覆寫 created_at 為 now()
--（共用 force_created_at_now，0001）；service_role 豁免。
create trigger trg_messages_force_created_at
  before insert on public.messages
  for each row execute function public.force_created_at_now();

alter table public.messages enable row level security;

-- 只有對話雙方可讀訊息
create policy "messages 只有對話雙方可讀"
  on public.messages for select
  using (
    exists (
      select 1 from public.conversations c
      where c.id = conversation_id
        and (c.initiator_id = auth.uid() or c.owner_id = auth.uid())
    )
  );

-- 只能以自己為發送人新增，且必須是對話參與者
-- F-03：只有 accepted 對話可發訊息（原政策不驗對話狀態，pending 就能發送，
-- 繞過「先申請、對方同意後才進入可對話狀態」的流程）。
create policy "messages 只有參與者可以自己名義發送"
  on public.messages for insert
  with check (
    auth.uid() = sender_id
    and exists (
      select 1 from public.conversations c
      where c.id = conversation_id
        and c.status = 'accepted'
        and (c.initiator_id = auth.uid() or c.owner_id = auth.uid())
    )
  );

-- 已讀標記：只有對話雙方可改，且只能改 read_at
create policy "messages 只有對話雙方可標已讀"
  on public.messages for update
  using (
    exists (
      select 1 from public.conversations c
      where c.id = conversation_id
        and (c.initiator_id = auth.uid() or c.owner_id = auth.uid())
    )
  )
  with check (
    exists (
      select 1 from public.conversations c
      where c.id = conversation_id
        and (c.initiator_id = auth.uid() or c.owner_id = auth.uid())
    )
  );

-- 訊息內容保護（M2）：update 政策只驗參與者身份、不驗欄位，須由觸發器補上——
-- 非 service_role 只能改 read_at，conversation_id／sender_id／body／
-- client_msg_id／created_at 一律明確拒絕改動（S2，防竄改他人訊息、冒充發送人、跨會話搬移），
-- 不再靜默還原為舊值；只改 read_at（標已讀）的合法操作不受影響。
create or replace function public.protect_message_fields()
returns trigger
language plpgsql
as $$
begin
  if current_user = 'service_role' then
    return new;
  end if;
  -- S2：改動 read_at 以外欄位時明確拒絕，不再靜默還原為舊值。
  if new.conversation_id is distinct from old.conversation_id
    or new.sender_id is distinct from old.sender_id
    or new.body is distinct from old.body
    or new.client_msg_id is distinct from old.client_msg_id
    or new.created_at is distinct from old.created_at then
    raise exception '只能標記訊息為已讀，不允許修改其他內容';
  end if;
  return new;
end;
$$;

create trigger trg_messages_protect_fields
  before update on public.messages
  for each row execute function public.protect_message_fields();

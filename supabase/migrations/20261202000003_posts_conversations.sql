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
-- author_id 不可轉移。service_role（管理流程）不受限。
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
    -- S2：轉移 author_id 時明確拒絕，不再靜默還原為舊值。
    if new.author_id is distinct from old.author_id then
      raise exception '不允許轉移帖子作者';
    end if;
  end if;
  return new;
end;
$$;

create trigger trg_posts_guard_status
  before insert or update on public.posts
  for each row execute function public.guard_post_status();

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
  -- M1/S11 補漏（第 5 輪審查 F-01，P0）：UPDATE 亦不得改動 contact_revealed_at；
  -- 揭露時間只能由管理流程（service_role）寫入，函數開頭已對 service_role 提前放行，
  -- 故此處只擋一般使用者。INSERT 分支早已擋下自行寫入，UPDATE 分支先前漏了。
  if new.contact_revealed_at is distinct from old.contact_revealed_at then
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

alter table public.conversations enable row level security;

-- 只有對話雙方可讀寫；非參與者以任何方式都查不到
create policy "conversations 只有雙方可讀"
  on public.conversations for select
  using (auth.uid() = initiator_id or auth.uid() = owner_id);

create policy "conversations 只能以自己為申請人新增"
  on public.conversations for insert
  with check (auth.uid() = initiator_id);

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
create or replace function public.guard_message_limit()
returns trigger
language plpgsql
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
create policy "messages 只有參與者可以自己名義發送"
  on public.messages for insert
  with check (
    auth.uid() = sender_id
    and exists (
      select 1 from public.conversations c
      where c.id = conversation_id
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

-- ============================================================
-- CHASING V0.2 / A01 後端基礎設施
-- 0004：claim_codes、reviews、reports
-- 來源：設計文件《CHASING 帳號系統與雲端資料架構升級》第 7、8 頁
-- 注意：領取碼與評價的完整功能屬 V0.4；本檔案只建表與權限，
-- 不實作 V0.4 前端流程。舉報只負責「受理與排隊」，不自動懲罰任何人。
-- ============================================================

-- ------------------------------------------------------------
-- claim_codes：取代前端隨機碼與假 QR
-- 代碼由伺服器產生、只存雜湊、一次性核銷並記錄核銷人；
-- 明文代碼絕不進資料庫，QR 圖案由代碼內容生成真 QR。
-- 新增與核銷只走 service_role（Edge Function），不開放使用者直接寫入。
-- ------------------------------------------------------------
create table if not exists public.claim_codes (
  id uuid primary key default gen_random_uuid(),
  post_id uuid not null references public.posts (id) on delete restrict,
  claimer_id uuid references auth.users (id) on delete restrict,
  code_hash text not null,
  status text not null default 'pending'
    check (status in ('pending', 'used', 'expired')),
  used_by uuid references auth.users (id) on delete restrict,
  used_at timestamptz,
  expires_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists idx_claim_codes_post_id on public.claim_codes (post_id);
create index if not exists idx_claim_codes_claimer_id on public.claim_codes (claimer_id);
-- 領取碼雜湊唯一（S12）：同一碼不應發給兩人
create unique index if not exists uq_claim_codes_code_hash on public.claim_codes (code_hash);

create trigger trg_claim_codes_updated_at
  before update on public.claim_codes
  for each row execute function public.set_updated_at();

alter table public.claim_codes enable row level security;

-- 領取者看自己的碼；帖子作者看與自己帖子相關的碼
create policy "claim_codes 領取者與帖子作者可讀"
  on public.claim_codes for select
  using (
    auth.uid() = claimer_id
    or exists (
      select 1 from public.posts p
      where p.id = post_id and p.author_id = auth.uid()
    )
  );

-- 不開放使用者直接新增／修改／刪除（只走 Edge Function + service_role）

-- ------------------------------------------------------------
-- reviews：評價（V0.4 功能，本表先建）
-- 一條已完成對話每方只能評一次（唯一約束）；信用分由這些紀錄彙總，
-- 不接受任何前端直接寫入（見 0001 的 protect_profile_server_fields）。
-- ------------------------------------------------------------
create table if not exists public.reviews (
  id uuid primary key default gen_random_uuid(),
  conversation_id uuid not null references public.conversations (id) on delete restrict,
  reviewer_id uuid not null references auth.users (id) on delete restrict,
  reviewee_id uuid not null references auth.users (id) on delete restrict,
  stars integer not null check (stars between 1 and 5),
  body text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (conversation_id, reviewer_id),
  constraint reviews_reviewer_not_reviewee check (reviewer_id <> reviewee_id)
);

create index if not exists idx_reviews_reviewee_id on public.reviews (reviewee_id);

create trigger trg_reviews_updated_at
  before update on public.reviews
  for each row execute function public.set_updated_at();

alter table public.reviews enable row level security;

-- 已公開評價人人可讀
create policy "reviews 公開可讀"
  on public.reviews for select
  using (true);

-- 只能為自己參與且已完成（closed）的對話新增評價，且評價對象須是對方
create policy "reviews 只能評價自己已完成的對話"
  on public.reviews for insert
  with check (
    auth.uid() = reviewer_id
    and exists (
      select 1 from public.conversations c
      where c.id = conversation_id
        and c.status = 'closed'
        and (
          (c.initiator_id = auth.uid() and c.owner_id = reviewee_id)
          or (c.owner_id = auth.uid() and c.initiator_id = reviewee_id)
        )
    )
  );

-- 評價寫入後不可由使用者修改或刪除（有爭議走舉報與申訴流程）
-- （service_role 不受 RLS 限制，可由管理流程執行隱藏等處置）

-- ------------------------------------------------------------
-- reports：舉報（V0.2 過渡期：前端先記本機待處理清單，等後端接手）
-- 舉報只受理、不自動懲罰；處置由管理員在審核流程中決定並留紀錄。
-- ------------------------------------------------------------
create table if not exists public.reports (
  id uuid primary key default gen_random_uuid(),
  reporter_id uuid not null references auth.users (id) on delete restrict,
  target_user_id uuid references auth.users (id) on delete restrict,
  target_post_id uuid references public.posts (id) on delete restrict,
  target_message_id uuid references public.messages (id) on delete restrict,
  type text not null,
  detail text,
  status text not null default 'open'
    check (status in ('open', 'reviewing', 'actioned', 'dismissed')),
  handled_by uuid references auth.users (id) on delete restrict,
  handled_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint reports_has_target check (
    target_user_id is not null
    or target_post_id is not null
    or target_message_id is not null
  )
);

create index if not exists idx_reports_status on public.reports (status, created_at);
create index if not exists idx_reports_reporter_id on public.reports (reporter_id);

create trigger trg_reports_updated_at
  before update on public.reports
  for each row execute function public.set_updated_at();

alter table public.reports enable row level security;

-- 只能新增自己的舉報
create policy "reports 只能新增自己的舉報"
  on public.reports for insert
  with check (auth.uid() = reporter_id);

-- 只能看到自己舉報的處理狀態，看不到他人舉報
create policy "reports 只能看自己的舉報"
  on public.reports for select
  using (auth.uid() = reporter_id);

-- 管理員可讀佇列、更新狀態、執行處置
create policy "reports 管理員可讀佇列"
  on public.reports for select
  using (public.is_admin());

create policy "reports 管理員可更新狀態"
  on public.reports for update
  using (public.is_admin())
  with check (public.is_admin());

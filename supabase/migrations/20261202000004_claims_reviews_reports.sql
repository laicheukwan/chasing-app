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

-- F-25（第 6 輪第三輪，P1）：reviews INSERT 自帶 created_at 可偽造——
-- 非 service_role 的 INSERT 一律強制覆寫 created_at 為 now()
--（共用 force_created_at_now，0001）；service_role 豁免。
create trigger trg_reviews_force_created_at
  before insert on public.reviews
  for each row execute function public.force_created_at_now();

alter table public.reviews enable row level security;

-- 已公開評價人人可讀
create policy "reviews 公開可讀"
  on public.reviews for select
  using (true);

-- 只能為自己參與且已完成（closed）的對話新增評價，且評價對象須是對方
-- F-09：須曾被接受過（c.was_accepted）。只驗 status='closed' 不夠——
-- pending→closed（申請人撤回／帖主關閉）與 declined→closed 的對話
-- 同樣是 closed，卻無任何實際交易；不加此條件即可留公開假評價。
create policy "reviews 只能評價自己已完成的對話"
  on public.reviews for insert
  with check (
    auth.uid() = reviewer_id
    and exists (
      select 1 from public.conversations c
      where c.id = conversation_id
        and c.status = 'closed'
        and c.was_accepted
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

-- 舉報欄位守衛（F-06，P1）：處理狀態與處理人員是伺服器管理欄位，
-- 不得由舉報人自行寫入（與已修的 M1 同類缺陷）。
-- INSERT：狀態只能是 open，不得自帶 handled_by／handled_at。
-- UPDATE：只有 service_role 或管理員可改；管理員只得改狀態與處理資訊
--（status／handled_by／handled_at），舉報人／目標／類型／內文／建立時間不可改。
-- service_role 全面放行：S0 匿名化流程由 service_role 執行，須改寫
-- reporter_id／target_user_id／handled_by／detail（見 0008），
-- 若連 service_role 都只准改狀態與處理資訊，匿名化會被擋下；
-- 此處以 current_user = 'service_role' 提前放行，與 0003 各守衛一致。
create or replace function public.guard_report_fields()
returns trigger
language plpgsql
as $$
begin
  if tg_op = 'INSERT' then
    if current_user = 'service_role' then
      return new;
    end if;
    if new.status is distinct from 'open'
      or new.handled_by is not null
      or new.handled_at is not null then
      raise exception '不允許自行設定舉報處理狀態';
    end if;
    return new;
  end if;
  if current_user = 'service_role' then
    return new;
  end if;
  if public.is_admin() then
    if new.reporter_id is distinct from old.reporter_id
      or new.target_user_id is distinct from old.target_user_id
      or new.target_post_id is distinct from old.target_post_id
      or new.target_message_id is distinct from old.target_message_id
      or new.type is distinct from old.type
      or new.detail is distinct from old.detail
      or new.created_at is distinct from old.created_at then
      raise exception '不允許修改此欄位';
    end if;
    return new;
  end if;
  raise exception '只有管理員可以處理舉報';
end;
$$;

create trigger trg_reports_guard_fields
  before insert or update on public.reports
  for each row execute function public.guard_report_fields();

-- F-25（第 6 輪第三輪，P1）：reports INSERT 自帶 created_at 可偽造——
-- 偽造較早日期可插隊舉報佇列。非 service_role 的 INSERT 一律強制覆寫
-- created_at 為 now()（共用 force_created_at_now，0001）；service_role 豁免。
create trigger trg_reports_force_created_at
  before insert on public.reports
  for each row execute function public.force_created_at_now();

-- F-14（資料庫層緩解，V0.2）：舉報每人每日最多建立 10 則（防塞爆舉報佇列）。
-- 模式與 guard_post_daily_limit 相同（advisory-lock＋按日計數、SECURITY DEFINER、
-- session_user 豁免 service_role）。
-- 上限數字（B07 修復 D2，2026-12-02 親手量測）：對照庫（無 F-14 上限）跑完
-- 基線套件 03–15（16 號檔前）後量測，方法為 created_at >= date_trunc('day', now())
-- 按 reporter_id 分組計數取最大值；實測最大值為 A 的 4 則（審查員實測亦為 4，
-- 交叉核對一致）。公式：量測最大值 × 1.5、取整至 5 的倍數——4 × 1.5 = 6，
-- 取整至 5 的倍數為 10，與 triage 建議初值 10 一致，故數字維持 10 不變
--（比基線最大值多 6，150% 餘裕）。最終數字仍待產品確認。
create or replace function public.guard_report_daily_limit()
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
  perform pg_advisory_xact_lock(20261214, hashtext(new.reporter_id::text));
  select count(*) into v_count
  from public.reports
  where reporter_id = new.reporter_id
    and created_at >= date_trunc('day', now());
  if v_count >= 10 then
    raise exception '每人每日最多建立 10 則舉報';
  end if;
  return new;
end;
$$;

create trigger trg_reports_guard_daily_limit
  before insert on public.reports
  for each row execute function public.guard_report_daily_limit();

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

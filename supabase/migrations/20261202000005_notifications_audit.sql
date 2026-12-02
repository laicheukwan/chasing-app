-- ============================================================
-- CHASING V0.2 / A01 後端基礎設施
-- 0005：notifications、audit_log
-- 來源：設計文件《CHASING 帳號系統與雲端資料架構升級》第 7、8 頁
-- audit_log 只寫不改：審核、處置、核銷、帳號刪除等敏感動作全部留痕，
-- 僅管理員可讀；一般使用者沒有任何寫入權限。
-- ============================================================

-- ------------------------------------------------------------
-- notifications：站內通知（申請、回覆、核銷、審核結果）
-- 以 Realtime 推送新通知，列表以查詢為準。
-- 新增只走 service_role（Edge Function／觸發器），不開放使用者直接寫入。
-- ------------------------------------------------------------
create table if not exists public.notifications (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete restrict,
  type text not null,
  ref_id uuid,
  read_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists idx_notifications_user_id on public.notifications (user_id, created_at);

create trigger trg_notifications_updated_at
  before update on public.notifications
  for each row execute function public.set_updated_at();

alter table public.notifications enable row level security;

-- 只能看自己的通知
create policy "notifications 只能看自己的"
  on public.notifications for select
  using (auth.uid() = user_id);

-- 只能標記自己的通知為已讀（read_at 之外欄位由觸發器保護見下）
create policy "notifications 只能標記自己的已讀"
  on public.notifications for update
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

-- 非 service_role 呼叫時，改動收件人、類型與關聯 id 即明確拒絕（S2），
-- 不再靜默還原為舊值；只改 read_at（標已讀）的合法操作不受影響。
-- S2 原因：靜默還原會讓前端誤以為寫入成功，錯誤也難以追蹤。
create or replace function public.protect_notification_fields()
returns trigger
language plpgsql
as $$
begin
  if current_user <> 'service_role' then
    -- S2：改動受保護欄位時明確拒絕，不再靜默還原為舊值。
    -- F-05：created_at 亦不可改（防偽造通知時間順序）。
    if new.user_id is distinct from old.user_id
      or new.type is distinct from old.type
      or new.ref_id is distinct from old.ref_id
      or new.created_at is distinct from old.created_at then
      raise exception '不允許修改此欄位';
    end if;
  end if;
  return new;
end;
$$;

create trigger trg_notifications_protect_fields
  before update on public.notifications
  for each row execute function public.protect_notification_fields();

-- ------------------------------------------------------------
-- audit_log：稽核紀錄（只寫不改）
-- 帳號刪除時舉報與稽核紀錄不消失，改為去識別化保存，供處理未結案件。
-- ------------------------------------------------------------
create table if not exists public.audit_log (
  id uuid primary key default gen_random_uuid(),
  actor_id uuid references auth.users (id) on delete restrict,
  action text not null,
  target_type text,
  target_id uuid,
  created_at timestamptz not null default now()
);

create index if not exists idx_audit_log_actor_id on public.audit_log (actor_id, created_at);
create index if not exists idx_audit_log_target on public.audit_log (target_type, target_id);

alter table public.audit_log enable row level security;

-- 僅管理員可讀
create policy "audit_log 僅管理員可讀"
  on public.audit_log for select
  using (public.is_admin());

-- 不開放任何使用者新增／修改／刪除（只走 service_role 寫入）

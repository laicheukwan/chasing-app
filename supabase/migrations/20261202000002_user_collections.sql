-- ============================================================
-- CHASING V0.2 / A01 後端基礎設施
-- 0002：個人集合資料——關注、收藏、個人行程、已加入頻道
-- 來源：設計文件《CHASING 帳號系統與雲端資料架構升級》第 6、9 頁
-- 共通規則：只讀寫自己的列；集合操作以聯集與明確加入／移除合併，
-- 不以整包覆蓋，避免一台設備的舊快取洗掉另一台的新資料。
-- 注意：star_id / fanclub_id 入庫前須先定穩定代碼表；現有前端代碼
-- s1 至 s10 是本機序號，增刪藝人時序號會位移，不可直接寫入關注紀錄。
-- 共享行程不入庫：收藏只存 event_id 參照，行程內容永遠以
-- data/events.json 共享 JSON 為準；行程下架時收藏顯示「已結束／已移除」。
-- ============================================================

-- ------------------------------------------------------------
-- user_follows：關注藝人（預設私人，不公開）
-- ------------------------------------------------------------
create table if not exists public.user_follows (
  user_id uuid not null references auth.users (id) on delete restrict,
  star_id text not null,
  created_at timestamptz not null default now(),
  primary key (user_id, star_id)
);

alter table public.user_follows enable row level security;

create policy "follows 只能讀寫自己的列"
  on public.user_follows for all
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

-- ------------------------------------------------------------
-- user_favorites：收藏活動（只存 event_id 字串，不複製行程內容）
-- ------------------------------------------------------------
create table if not exists public.user_favorites (
  user_id uuid not null references auth.users (id) on delete restrict,
  event_id text not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  primary key (user_id, event_id)
);

create trigger trg_user_favorites_updated_at
  before update on public.user_favorites
  for each row execute function public.set_updated_at();

alter table public.user_favorites enable row level security;

create policy "favorites 只能讀寫自己的列"
  on public.user_favorites for all
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

-- ------------------------------------------------------------
-- user_events：個人行程（可獨立建立，也可由共享行程一鍵轉入並保留參照）
-- ------------------------------------------------------------
create table if not exists public.user_events (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete restrict,
  title text not null,
  starts_at timestamptz,
  location text,
  note text,
  linked_event_id text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists idx_user_events_user_id on public.user_events (user_id);

create trigger trg_user_events_updated_at
  before update on public.user_events
  for each row execute function public.set_updated_at();

alter table public.user_events enable row level security;

create policy "user_events 只能讀寫自己的列"
  on public.user_events for all
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

-- ------------------------------------------------------------
-- user_fanclubs：已加入頻道（取代本機 joinedFanclubs 陣列）
-- ------------------------------------------------------------
create table if not exists public.user_fanclubs (
  user_id uuid not null references auth.users (id) on delete restrict,
  fanclub_id text not null,
  created_at timestamptz not null default now(),
  primary key (user_id, fanclub_id)
);

alter table public.user_fanclubs enable row level security;

create policy "fanclubs 只能讀寫自己的列"
  on public.user_fanclubs for all
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

-- ------------------------------------------------------------
-- N-01（第 6 輪第二輪，P2）：四張集合表皆有 created_at＋使用者 for all
-- UPDATE 政策，且先前無任何守衛——同 F-05 類別，使用者可偽造自己集合資料的
-- created_at。比照 F-05 掛共用 protect_created_at（0001）：改動即明確拒絕；
-- 正常關注／收藏／行程寫入不受影響；service_role 不受限。
-- ------------------------------------------------------------
create trigger trg_user_follows_protect_created_at
  before update on public.user_follows
  for each row execute function public.protect_created_at();

create trigger trg_user_favorites_protect_created_at
  before update on public.user_favorites
  for each row execute function public.protect_created_at();

create trigger trg_user_events_protect_created_at
  before update on public.user_events
  for each row execute function public.protect_created_at();

create trigger trg_user_fanclubs_protect_created_at
  before update on public.user_fanclubs
  for each row execute function public.protect_created_at();

-- ------------------------------------------------------------
-- F-25（第 6 輪第三輪，P1）：四張集合表 INSERT 自帶 created_at 可偽造——
-- 與已定 P1 的 F-05（UPDATE 偽造 created_at）同一利用向量。比照修法：
-- INSERT 分支強制覆寫為 now()（非明確拒絕；created_at 是伺服器端產生的
-- 中繼資料，客戶端本不應提供；覆寫是標準伺服器端正規化），只對非
-- service_role 覆寫，service_role 豁免。共用 force_created_at_now（0001）。
-- profiles／notifications／audit_log／claim_codes 無
-- 使用者 INSERT 路徑（無 INSERT 政策），不在本修復範圍。
-- 更正（B06／N-06，P3）：user_preferences 實有使用者 INSERT 政策
-- （0001「preferences 只能新增自己的列」），先前將其列入「無使用者
-- INSERT 路徑」是錯誤的；其覆寫觸發器 trg_user_preferences_force_created_at
-- 已補在 0001（共用 force_created_at_now，F-25 同一修法）。
-- ------------------------------------------------------------
create trigger trg_user_follows_force_created_at
  before insert on public.user_follows
  for each row execute function public.force_created_at_now();

create trigger trg_user_favorites_force_created_at
  before insert on public.user_favorites
  for each row execute function public.force_created_at_now();

create trigger trg_user_events_force_created_at
  before insert on public.user_events
  for each row execute function public.force_created_at_now();

create trigger trg_user_fanclubs_force_created_at
  before insert on public.user_fanclubs
  for each row execute function public.force_created_at_now();

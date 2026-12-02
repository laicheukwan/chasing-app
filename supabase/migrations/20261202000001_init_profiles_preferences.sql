-- ============================================================
-- CHASING V0.2 / A01 後端基礎設施
-- 0001：共用輔助函數、profiles、user_preferences、註冊觸發器
-- 來源：設計文件《CHASING 帳號系統與雲端資料架構升級》第 6、9 頁
-- 注意：本檔案只寫入版本庫，不在本機執行（無 Supabase 專案可測）。
-- 回滾：另立新 migration，以 DROP TABLE / DROP FUNCTION 還原，
--        不可直接修改已套用的 migration 檔。
-- ============================================================

-- 共用：updated_at 自動更新（所有業務表共用）
create or replace function public.set_updated_at()
returns trigger
language plpgsql
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

-- 共用：判斷呼叫者是否為管理員。
-- 管理員身份放在 Auth 的 app_metadata（使用者自己改不到），不放 user_metadata。
-- F-18（T-REV-06(3) 待辦）：加 search_path 鎖定，避免搜尋路徑劫持
--（同檔案其他 SECURITY DEFINER 函數已有此模式；本函數雖非 SECURITY DEFINER，
-- 鎖定 search_path 仍是縱深防禦——auth.jwt() 以 schema 全名呼叫，不受影響）。
create or replace function public.is_admin()
returns boolean
language sql
stable
set search_path = public
as $$
  select coalesce((auth.jwt() -> 'app_metadata' ->> 'is_admin')::boolean, false);
$$;

-- ------------------------------------------------------------
-- profiles：公開檔案，與 auth.users 一對一
-- user_id 即永久 user_id，永不改變；郵箱不進本表（只在 Auth 內部）。
-- credit_score / deals_count 只由伺服器彙總寫入，前端不可改（見下方觸發器）。
-- ------------------------------------------------------------
create table if not exists public.profiles (
  user_id uuid primary key references auth.users (id) on delete restrict,
  nickname text not null default 'No.1',
  avatar_path text,
  bio text,
  credit_score numeric(3, 1) not null default 4.5,
  deals_count integer not null default 0,
  is_new boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create trigger trg_profiles_updated_at
  before update on public.profiles
  for each row execute function public.set_updated_at();

-- 非 service_role 呼叫時，改動 credit_score／deals_count 即明確拒絕（S2），
-- 不再靜默還原為舊值；使用者即使直接呼叫 API 也改不了自己的信用分。
-- S2 原因：靜默還原會讓前端誤以為寫入成功，錯誤也難以追蹤。
create or replace function public.protect_profile_server_fields()
returns trigger
language plpgsql
as $$
begin
  if current_user <> 'service_role' then
    -- S2：改動伺服器彙總欄位時明確拒絕，不再靜默還原為舊值。
    -- F-05：created_at 亦不可改（防偽造加入時間）。
    if new.credit_score is distinct from old.credit_score
      or new.deals_count is distinct from old.deals_count
      or new.created_at is distinct from old.created_at then
      raise exception '不允許修改此欄位';
    end if;
  end if;
  return new;
end;
$$;

create trigger trg_profiles_protect_server_fields
  before update on public.profiles
  for each row execute function public.protect_profile_server_fields();

-- F-10：頭像路徑守衛——avatar_path 只能是自己的 avatars 資料夾
--（`avatars/<自己的 user_id>/%`），拒絕他人頭像路徑與任意外部 URL。
-- 原因：冒充他人頭像造成身份混淆；外部 URL 若被前端以 <img> 渲染，可作追蹤像素
--（profiles select 政策為公開可讀，影響面是全站訪客）。0006 的 Storage 政策
-- 只管檔案上傳，不管本欄位值，故須由本觸發器補上。
-- CHECK constraint 不可用，因 auth.uid() 非 immutable。
-- NULL（未設頭像）與自己路徑放行；service_role 豁免（管理流程／匿名化）。
-- D5（B07 修復，2026-12-02）：補三項邊界缺口——
-- （a）空檔名：模式改為 `avatars/<uid>/_%`（LIKE 的 `_` 恰配一字元），
--   `avatars/<uid>/`（斜線後無檔名）不再通過；
-- （b）路徑遍歷字串：`..` 作為路徑段出現（`/../`、結尾 `/..`、開頭 `../`）
--   即拒絕。Storage key 雖為字面字串、不會真的遍歷，但拒絕可避免日後有
--   按路徑解析的程式誤判／繞過；檔名內含 `..`（如 `a..b.jpg`）非路徑段，不擋；
-- （c）長度上限 1024 字元：Storage 物件 key（S3）上限為 1024 位元組，
--   合法頭像路徑為 `avatars/`＋36 字元 UUID＋`/`＋檔名，遠低於此值，
--   1024 留有充分餘裕，同時封死以超長字串佔用欄位／繞過前端長度檢查的濫用；
-- （d）auth.uid() 為 NULL 時拒絕：無 JWT（如 postgres 經 SQL Editor）即無法
--   證明寫入者身份，不得寫入任何頭像路徑。service_role 豁免以 session_user
--   判斷（不用 current_user：本函數目前非 SECURITY DEFINER 時兩者相同，
--   但 session_user 恆為真實呼叫者，日後若改為 SECURITY DEFINER 也不會誤判；
--   與 F-14 三守衛的豁免口徑一致）。註冊時 handle_new_user 以 NULL 寫入
--   profiles，在 auth.uid() 檢查前即放行，不受影響；匿名化走 service_role，
--   亦不受影響。
create or replace function public.guard_avatar_path()
returns trigger
language plpgsql
as $$
begin
  if session_user = 'service_role' then
    return new;
  end if;
  if new.avatar_path is null then
    return new;
  end if;
  if auth.uid() is null then
    raise exception '未登入時不允許設定頭像路徑';
  end if;
  if char_length(new.avatar_path) > 1024 then
    raise exception '頭像路徑過長（上限 1024 字元）';
  end if;
  if new.avatar_path not like 'avatars/' || auth.uid()::text || '/_%'
    or new.avatar_path like '%/../%'
    or new.avatar_path like '%/..'
    or new.avatar_path like '../%' then
    raise exception '頭像路徑必須位於自己的 avatars 資料夾';
  end if;
  return new;
end;
$$;

create trigger trg_profiles_guard_avatar_path
  before insert or update on public.profiles
  for each row execute function public.guard_avatar_path();

-- 共用：created_at 守衛（F-05／N-01）——沒有專屬欄位守衛的表
--（user_preferences、0002 的四張集合表）共用本函數：非 service_role
-- 改動 created_at 即明確拒絕（防偽造建立時間），不再靜默還原。
-- 注意：本函數只覆蓋 UPDATE 的改動；INSERT 時自帶 created_at 由
-- force_created_at_now（見下方，F-25）強制覆寫為 now()，不在此限。
create or replace function public.protect_created_at()
returns trigger
language plpgsql
as $$
begin
  if current_user <> 'service_role' then
    if new.created_at is distinct from old.created_at then
      raise exception '不允許修改此欄位';
    end if;
  end if;
  return new;
end;
$$;

-- 共用：INSERT 時強制以伺服器時間寫入 created_at（F-25，P1）——
-- created_at 是伺服器端產生的中繼資料，各表皆為 default now()，客戶端
-- 本不應提供；非 service_role 自帶 created_at（過去或未來日期）一律
-- 覆寫為 now()，不再採信客戶端值（公開列表按 created_at desc 排序，
-- 未來日期帖經發布後即永久置頂；其餘表亦有時序／佇列插隊風險）。
-- service_role 豁免：夾具／管理匯入／匿名化流程保留控制權。
-- 注意：本函數只覆蓋 INSERT；UPDATE 的改動仍由 protect_created_at 明確拒絕（F-05）。
create or replace function public.force_created_at_now()
returns trigger
language plpgsql
as $$
begin
  if current_user <> 'service_role' then
    new.created_at := now();
  end if;
  return new;
end;
$$;

alter table public.profiles enable row level security;

-- 公開欄位人人可讀（本表沒有郵箱等私人欄位）
create policy "profiles 公開可讀"
  on public.profiles for select
  using (true);

-- 只能改自己的列；新增由註冊觸發器執行，不開放使用者自行新增
create policy "profiles 只能改自己的列"
  on public.profiles for update
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

-- ------------------------------------------------------------
-- user_preferences：主題、語言、通知偏好（取代本機散落的設定鍵）
-- ------------------------------------------------------------
create table if not exists public.user_preferences (
  user_id uuid primary key references auth.users (id) on delete restrict,
  theme_mode text not null default 'light' check (theme_mode in ('light', 'dark')),
  language text not null default 'zh-CN',
  notify_flags jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create trigger trg_user_preferences_updated_at
  before update on public.user_preferences
  for each row execute function public.set_updated_at();

alter table public.user_preferences enable row level security;

-- 只能讀寫自己的列；不開放 DELETE（S7）——刪列後 handle_new_user 不會重建，
-- 偏好設定會永久遺失，故分拆為 select／insert／update 三條政策。
create policy "preferences 只能讀自己的列"
  on public.user_preferences for select
  using (auth.uid() = user_id);

create policy "preferences 只能新增自己的列"
  on public.user_preferences for insert
  with check (auth.uid() = user_id);

create policy "preferences 只能改自己的列"
  on public.user_preferences for update
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

-- N-01（第 6 輪第二輪，P2）：user_preferences 的 created_at 亦不可改
--（F-05 類別；本表先前無任何守衛，審查員另發現此處同樣可改）。
-- 本表無專屬欄位守衛，故掛共用 protect_created_at（見上方）。
create trigger trg_user_preferences_protect_created_at
  before update on public.user_preferences
  for each row execute function public.protect_created_at();

-- B06（N-06，P3）：user_preferences 實有使用者 INSERT 政策（上方「preferences
-- 只能新增自己的列」），先前 0002 註解稱其「無使用者 INSERT 路徑」說法錯誤；
-- 未掛覆寫觸發器時，使用者 INSERT 自帶 created_at（過去或未來日期）可偽造
-- 建立時間（F-25 同一向量，P1）。比照 0002 四張集合表，掛共用
-- force_created_at_now（非 service_role 的 INSERT 一律覆寫為 now()，
-- service_role 豁免）；0002 的錯誤註解同步修正。
create trigger trg_user_preferences_force_created_at
  before insert on public.user_preferences
  for each row execute function public.force_created_at_now();

-- ------------------------------------------------------------
-- 註冊觸發器：Auth 註冊成功時自動建立 profiles 與 user_preferences
-- 未驗證郵箱前可瀏覽（訪客等級），不可發帖、聯絡與領取。
-- ------------------------------------------------------------
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into public.profiles (user_id, nickname)
  values (new.id, 'No.1')
  on conflict (user_id) do nothing;

  insert into public.user_preferences (user_id)
  values (new.id)
  on conflict (user_id) do nothing;

  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

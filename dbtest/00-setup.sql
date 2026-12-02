-- CHASING V0.2 本地測試環境：stub schema（Supabase 專屬物件的本機替身）
-- 用途：讓 supabase/migrations 0001–0006 能在本機 PostgreSQL 套用、RLS 能實測。
-- 注意：這是測試替身，不是產品程式碼；不要提交進 supabase/migrations/。
-- 身份模擬：以 session 變數 app.current_user / app.is_admin / app.role 模擬 JWT；
-- 測試時用 select set_config('app.current_user', '<uuid>', false) 切換身份，
-- 不設即為匿名（auth.uid() 回 NULL）。

-- ---------- 角色（RLS 只對非超級使用者生效，測試一律不用 postgres 連線） ----------
do $$
begin
  if not exists (select 1 from pg_roles where rolname = 'tester') then
    create role tester login nosuperuser nocreatedb nocreaterole;
  end if;
  if not exists (select 1 from pg_roles where rolname = 'service_role') then
    create role service_role login nosuperuser nocreatedb nocreaterole bypassrls;
  end if;
  -- Supabase API 角色的本機替身（anon／authenticated）由 rebuild.sh 以 postgres
  -- 超級使用者建立（service_role 無權建角色）；表級權限由 0007 給予，
  -- 這裡不授表權，否則驗證不到 0007 的效果。
end
$$;

grant all on database chasing_test to tester, service_role;
grant connect on database chasing_test to anon, authenticated;

-- ---------- auth schema stub ----------
create schema if not exists auth;

create table if not exists auth.users (
  id uuid primary key,
  email text,
  created_at timestamptz not null default now(),
  raw_app_meta_data jsonb not null default '{}'::jsonb,
  raw_user_meta_data jsonb not null default '{}'::jsonb
);

-- auth.uid()：讀 session 變數，未設定／空字串即匿名（NULL）。
-- 注意：set_config(..., null) 後 current_setting 回傳 ''，須先 nullif 掉，否則 ''::uuid 會拋錯。
create or replace function auth.uid()
returns uuid
language sql
stable
as $$
  select nullif(current_setting('app.current_user', true), '')::uuid;
$$;

-- auth.jwt()：以 session 變數拼出最小 JWT 形狀，只供 is_admin() 讀取
create or replace function auth.jwt()
returns jsonb
language sql
stable
as $$
  select jsonb_build_object(
    'app_metadata', jsonb_build_object(
      'is_admin', coalesce(current_setting('app.is_admin', true)::boolean, false)
    ),
    'role', coalesce(current_setting('app.role', true), 'authenticated'),
    'sub', current_setting('app.current_user', true)
  );
$$;

-- ---------- storage schema stub ----------
create schema if not exists storage;

create table if not exists storage.buckets (
  id text primary key,
  name text not null,
  public boolean not null default false,
  file_size_limit bigint,
  allowed_mime_types text[],
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists storage.objects (
  id uuid primary key default gen_random_uuid(),
  bucket_id text not null,
  name text not null,
  owner uuid,
  metadata jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- storage.foldername('uuid/avatar.jpg') -> ['uuid','avatar.jpg']
create or replace function storage.foldername(text)
returns text[]
language sql
immutable
as $$
  select string_to_array($1, '/');
$$;

alter table storage.objects enable row level security;

-- Supabase 專案建立時預設授予的權限（本機 stub 須手動補上，否則 RLS
-- policy 再正確也讀不到表——Supabase 預設對 anon/authenticated/service_role
-- 授予 public schema 全部表的 CRUD；本地以 tester 扮演 authenticated、
-- service_role 扮演服務端角色）
grant usage on schema public to tester, service_role;
grant select, insert, update, delete on all tables in schema public to tester, service_role;
grant usage on schema storage to tester, service_role;
grant select, insert, update, delete on all tables in schema storage to tester, service_role;
-- auth.uid() / auth.jwt() 在 RLS policy 與 guard 內被呼叫，測試角色須有 schema 用量
grant usage on schema auth to tester, service_role;

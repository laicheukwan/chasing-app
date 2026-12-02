-- CHASING V0.2 RLS 測試：02a 使用者與結果表（以 postgres 超級使用者執行）
-- 測試帳號：A=11111111… B=22222222… C（管理員測試用）=33333333…
-- 插入 auth.users 會觸發 handle_new_user，自動建立 profiles＋user_preferences。

insert into auth.users (id, email) values
  ('11111111-1111-1111-1111-111111111111', 'a@test.local'),
  ('22222222-2222-2222-2222-222222222222', 'b@test.local'),
  ('33333333-3333-3333-3333-333333333333', 'c@test.local')
on conflict (id) do nothing;

-- 觸發器是否自動建檔
select 'trigger-check' as check_name,
  (select count(*) from public.profiles where user_id in
    ('11111111-1111-1111-1111-111111111111','22222222-2222-2222-2222-222222222222','33333333-3333-3333-3333-333333333333')) as profiles_rows,
  (select count(*) from public.user_preferences where user_id in
    ('11111111-1111-1111-1111-111111111111','22222222-2222-2222-2222-222222222222','33333333-3333-3333-3333-333333333333')) as prefs_rows;

-- 結果表（測試腳本寫入用）
drop table if exists public.test_results;
create table public.test_results (
  test_id text primary key,
  status text not null,
  detail text
);
grant all on public.test_results to tester, service_role, anon, authenticated;

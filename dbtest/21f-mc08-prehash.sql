-- CHASING V0.2 階段 B — SEC-09 場景 B 事前準備：21f-mc08-prehash.sql
-- 執行於場景 B 隔離庫 chasing_sec09_scenb，狀態為 0001–0013＋夾具（02a／02b／02c），
-- 尚未套用 0014。由 rebuild-sec09.sh 在套用 0014 單檔之前執行。
-- 內容：(1) 建立標記列（U85 的帖子／對話／收藏，皆為 0014 之前既有資料）；
-- (2) 對 conversations／posts／user_favorites／reviews／audit_log 五表逐欄雜湊，
-- 存入 public.mc08_pre_hash，供 21e-mc07-scenb.sql 比對（MC-08）。
-- 雜湊欄位清單須與 21e 的事後雜湊完全一致（排除 0014 新增欄位：
-- conversations.created_by_role、audit_log.actor_role／detail、
-- user_favorites.snapshot_timezone／snapshot_time_precision）。
-- 標記帳號：U85=85858585-8585-4858-8858-585858585858。

\c chasing_sec09_scenb service_role

insert into auth.users (id, email) values
  ('85858585-8585-4858-8858-585858585858', 'u85@test.local')
on conflict (id) do nothing;

insert into public.posts (id, author_id, kind, title, body, status, created_at, event_id)
values ('aaaaaaaa-8501-4000-8000-000000000001', '85858585-8585-4858-8858-585858585858', 'free', 'MC-08 標記帖', '內文', 'published', now() - interval '1 day', 'mc-08-event')
on conflict (id) do nothing;

insert into public.conversations (id, post_id, initiator_id, owner_id, created_at)
values ('bbbbbbbb-8501-4000-8000-000000000001', 'aaaaaaaa-8501-4000-8000-000000000001',
        '11111111-1111-1111-1111-111111111111', '85858585-8585-4858-8858-585858585858', now() - interval '1 day')
on conflict (id) do nothing;

insert into public.user_favorites (user_id, event_id)
values ('85858585-8585-4858-8858-585858585858', 'mc-08-fav')
on conflict (user_id, event_id) do nothing;

create table if not exists public.mc08_pre_hash (
  table_name text primary key,
  row_count bigint not null,
  row_hash text not null,
  captured_at timestamptz not null default now()
);

delete from public.mc08_pre_hash;

insert into public.mc08_pre_hash (table_name, row_count, row_hash)
select 'conversations', count(*),
  md5(coalesce(string_agg(
    id::text || '|' || coalesce(post_id::text, '') || '|' || coalesce(initiator_id::text, '') || '|' ||
    coalesce(owner_id::text, '') || '|' || status || '|' || was_accepted::text || '|' ||
    coalesce(contact_revealed_at::text, '') || '|' || created_at::text || '|' || updated_at::text || '|' ||
    coalesce(context_key, '') || '|' || coalesce(party_lo::text, '') || '|' || coalesce(party_hi::text, '') || '|' ||
    coalesce(anonymized_at::text, ''), chr(10) order by id), ''))
from public.conversations;

insert into public.mc08_pre_hash (table_name, row_count, row_hash)
select 'posts', count(*),
  md5(coalesce(string_agg(
    id::text || '|' || author_id::text || '|' || kind || '|' || title || '|' || coalesce(body, '') || '|' ||
    status || '|' || coalesce(price::text, '') || '|' || coalesce(deal_type, '') || '|' || coalesce(venue, '') || '|' ||
    coalesce(meet_where, '') || '|' || coalesce(meet_time, '') || '|' || coalesce(deleted_at::text, '') || '|' ||
    created_at::text || '|' || updated_at::text || '|' || coalesce(event_id, ''), chr(10) order by id), ''))
from public.posts;

insert into public.mc08_pre_hash (table_name, row_count, row_hash)
select 'user_favorites', count(*),
  md5(coalesce(string_agg(
    user_id::text || '|' || event_id || '|' || coalesce(snapshot_title, '') || '|' || coalesce(snapshot_star, '') || '|' ||
    coalesce(snapshot_starts_at::text, '') || '|' || coalesce(snapshot_date_text, '') || '|' || coalesce(snapshot_location, '') || '|' ||
    coalesce(snapshot_city, '') || '|' || coalesce(snapshot_address, '') || '|' || coalesce(snapshot_source_url, '') || '|' ||
    coalesce(snapshot_tags::text, '') || '|' || coalesce(snapshot_taken_at::text, '') || '|' || snapshot_status,
    chr(10) order by user_id, event_id), ''))
from public.user_favorites;

insert into public.mc08_pre_hash (table_name, row_count, row_hash)
select 'reviews', count(*),
  md5(coalesce(string_agg(
    id::text || '|' || conversation_id::text || '|' || reviewer_id::text || '|' || reviewee_id::text || '|' ||
    stars::text || '|' || coalesce(body, '') || '|' || created_at::text || '|' || updated_at::text,
    chr(10) order by id), ''))
from public.reviews;

insert into public.mc08_pre_hash (table_name, row_count, row_hash)
select 'audit_log', count(*),
  md5(coalesce(string_agg(
    id::text || '|' || coalesce(actor_id::text, '') || '|' || action || '|' || coalesce(target_type, '') || '|' ||
    coalesce(target_id::text, '') || '|' || created_at::text,
    chr(10) order by id), ''))
from public.audit_log;

select table_name, row_count, row_hash from public.mc08_pre_hash order by table_name;

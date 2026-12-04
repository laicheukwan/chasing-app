-- CHASING V0.2 階段 B — SEC-10 場景 B／規模檔事前雜湊：25-sec10-scenb-prehash.sql
-- 執行於場景 B 庫（0001–0014＋夾具）或規模檔庫（0001–0014＋10k 規模檔），
-- 在僅套用 0015 單檔之前。對 conversations／posts／user_favorites／
-- reviews／audit_log 五表逐表記錄列數與全列雜湊，存入 public.mc15_pre_hash，
-- 供 25-sec10-migrate.sql 的 S10-MIG-04 比對（0015 不寫入、不刪除、不改
-- 任何列，雜湊須一致）。本表為測試 scaffolding，S10-MIG-04 比對後不刪除
-- （場景 B／規模檔庫不跑 MC-02，不影響物件計數）。
-- 注意：本檔以 service_role 執行；資料庫名寫死 chasing_sec10_scenb，
-- 各庫複本由重建腳本以 sed 換名（原檔不動）。

\c chasing_sec10_scenb service_role

drop table if exists public.mc15_pre_hash;
create table public.mc15_pre_hash (tbl text primary key, cnt int, hash text);

insert into public.mc15_pre_hash
select 'conversations', count(*), md5(coalesce(string_agg(t::text, '' order by t::text), '')) from public.conversations t
union all
select 'posts', count(*), md5(coalesce(string_agg(t::text, '' order by t::text), '')) from public.posts t
union all
select 'user_favorites', count(*), md5(coalesce(string_agg(t::text, '' order by t::text), '')) from public.user_favorites t
union all
select 'reviews', count(*), md5(coalesce(string_agg(t::text, '' order by t::text), '')) from public.reviews t
union all
select 'audit_log', count(*), md5(coalesce(string_agg(t::text, '' order by t::text), '')) from public.audit_log t;

select * from public.mc15_pre_hash order by tbl;

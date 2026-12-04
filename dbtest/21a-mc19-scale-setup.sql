-- CHASING V0.2 階段 B — SEC-09 規模檔建立：21a-mc19-scale-setup.sql
-- 執行於規模檔隔離庫 chasing_sec09_scale，狀態為 0001–0013＋夾具（02a／02b），
-- 尚未套用 0014。由 rebuild-sec09.sh 在套用 0014 之前執行。
-- 內容：生成式夾具——10,000 則帖子（作者 U87，事件 scale-ev-00001～10000）、
-- 10,000 條對話（U86→U87，各帖一件、事件各異，避開情境唯一索引）、
-- 10,001 則收藏（U86，事件 scale-fav-00001～10000＋scale-fav-bad，皆未回填）。
-- 隨後重建腳本套用 0014（計時記入日誌），再跑 21a-mc19-scale-verify.sql。
-- 規模檔不得混入其他測試的夾具（會拖慢回歸），故用獨立隔離庫。
-- 帳號：U86=86868686-8686-4868-8868-686868686868／U87=87878787-8787-4878-8878-787878787878。
-- 注意：本檔以 service_role／tester 切換執行；資料庫名寫死 chasing_sec09_scale。

\c chasing_sec09_scale service_role

insert into auth.users (id, email) values
  ('86868686-8686-4868-8868-686868686868', 'u86@test.local'),
  ('87878787-8787-4878-8878-787878787878', 'u87@test.local')
on conflict (id) do nothing;

-- 10,000 則帖子（deterministic UUID：00000000-0000-4000-8000-＋12 位序號）。
insert into public.posts (id, author_id, kind, title, body, status, created_at, event_id)
select ('00000000-0000-4000-8000-' || lpad(i::text, 12, '0'))::uuid,
       '87878787-8787-4878-8878-787878787878', 'free', '規模帖 ' || i, '內文', 'published',
       now() - interval '1 day', 'scale-ev-' || lpad(i::text, 5, '0')
from generate_series(1, 10000) i
on conflict (id) do nothing;

-- 10,000 條對話（各帖一件、事件各異；service_role 寫入，0013 守衛派生鍵）。
insert into public.conversations (id, post_id, initiator_id, owner_id, created_at)
select ('22222222-2222-4222-8222-' || lpad(i::text, 12, '0'))::uuid,
       ('00000000-0000-4000-8000-' || lpad(i::text, 12, '0'))::uuid,
       '86868686-8686-4868-8868-686868686868', '87878787-8787-4878-8878-787878787878',
       now() - interval '1 day'
from generate_series(1, 10000) i
on conflict (id) do nothing;

-- 10,001 則收藏（皆未回填；最後一則 scale-fav-bad 供單列異常測試）。
\c chasing_sec09_scale tester
do $$
begin
  perform set_config('app.current_user', '86868686-8686-4868-8868-686868686868', false);
  insert into public.user_favorites (user_id, event_id)
  select '86868686-8686-4868-8868-686868686868', 'scale-fav-' || lpad(i::text, 5, '0')
  from generate_series(1, 10000) i
  on conflict (user_id, event_id) do nothing;
  insert into public.user_favorites (user_id, event_id)
  values ('86868686-8686-4868-8868-686868686868', 'scale-fav-bad')
  on conflict (user_id, event_id) do nothing;
end $$;

\c chasing_sec09_scale service_role
select 'scale posts' as what, count(*) from public.posts where author_id = '87878787-8787-4878-8878-787878787878'
union all
select 'scale conversations', count(*) from public.conversations where initiator_id = '86868686-8686-4868-8868-686868686868'
union all
select 'scale favorites (title null)', count(*) from public.user_favorites where user_id = '86868686-8686-4868-8868-686868686868' and snapshot_title is null;

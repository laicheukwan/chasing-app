-- CHASING V0.2 RLS 測試：03c 管理員路徑（以 service_role 執行，須在 03 跑完後執行）
-- R-55：service_role 可發布帖子（管理員流程路徑，守衛＋RLS 皆繞過）。
update public.posts set status = 'published' where id = 'aaaaaaaa-0006-4000-8000-000000000006';
insert into public.test_results (test_id, status, detail)
select 'R-55', case when status = 'published' then 'PASS' else 'FAIL' end,
  'service_role 發布 P6：狀態=' || status
from public.posts where id = 'aaaaaaaa-0006-4000-8000-000000000006';

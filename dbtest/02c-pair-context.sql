-- CHASING V0.2 階段 B — F-14-PAIR 情境夾具（僅 B07 庫，0013 專用）
-- 為已發布的 P1..P5 各寫入不同的 event_id（test-ctx-p1～p5，合成鍵），
-- 使 C1..C5 分屬五個不同情境、同日 5 條皆合法；若五帖共用同一情境鍵，
-- C2 起即被情境守衛拒絕。P6／P7 保持 event_id NULL（未連結帖子走 D-3
-- fallback 獨立鍵）。
-- 單獨成檔的原因：對照庫（0001–0012）沒有 posts.event_id 欄位，寫入 02b
-- 會使對照庫建庫失敗；本檔只在 rebuild-b07.sh 的 B07 庫建庫流程中、
-- 02b 夾具之後、基線回歸之前執行（service_role，不含 \connect，庫名由呼叫端指定）。
update public.posts set event_id = case id
  when 'aaaaaaaa-0001-4000-8000-000000000001' then 'test-ctx-p1'
  when 'aaaaaaaa-0002-4000-8000-000000000002' then 'test-ctx-p2'
  when 'aaaaaaaa-0003-4000-8000-000000000003' then 'test-ctx-p3'
  when 'aaaaaaaa-0004-4000-8000-000000000004' then 'test-ctx-p4'
  when 'aaaaaaaa-0005-4000-8000-000000000005' then 'test-ctx-p5'
end
where id in
  ('aaaaaaaa-0001-4000-8000-000000000001','aaaaaaaa-0002-4000-8000-000000000002',
   'aaaaaaaa-0003-4000-8000-000000000003','aaaaaaaa-0004-4000-8000-000000000004',
   'aaaaaaaa-0005-4000-8000-000000000005');

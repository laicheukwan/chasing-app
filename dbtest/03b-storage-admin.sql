-- CHASING V0.2 RLS 測試：03b 管理員預置（以 service_role 執行）
-- 只寫入 B 的頭像物件（供 R-42／R-43 越權更新／刪除測試用）。
-- 注意：不要在這裡發布 P6——R-12 要測使用者自行發布被拒，P6 必須保持 pending。
insert into storage.objects (bucket_id, name, owner)
values ('avatars', '22222222-2222-2222-2222-222222222222/avatar.jpg', '22222222-2222-2222-2222-222222222222')
on conflict do nothing;

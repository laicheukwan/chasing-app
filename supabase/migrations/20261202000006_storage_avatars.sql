-- ============================================================
-- CHASING V0.2 / A01 後端基礎設施
-- 0006：頭像 Storage（avatars bucket）
-- 來源：設計文件《CHASING 帳號系統與雲端資料架構升級》第 6 頁
-- 頭像不存進資料表：profiles.avatar_path 只存 Storage 路徑
-- （如 avatars/{user_id}/avatar.jpg），圖片本體放 Storage。
-- 這同時解決現行 Data URL 塞爆 localStorage 的問題。
-- 注意：本檔案操作 storage schema，須在 Supabase 專案內執行；
-- 若以 SQL 編輯器執行，需確認 storage schema 可寫。
-- ============================================================

-- 公開 bucket：頭像圖人人可讀；檔案上限 512 KB、僅圖片格式（S8，設計文件第 8 頁要求）
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('avatars', 'avatars', true, 524288, array['image/jpeg', 'image/png', 'image/webp'])
on conflict (id) do nothing;

-- 公開讀取頭像圖
drop policy if exists "avatars 公開可讀" on storage.objects;

create policy "avatars 公開可讀"
  on storage.objects for select
  using (bucket_id = 'avatars');

-- 只能上傳到自己的資料夾（路徑第一段須是自己的 user_id）
drop policy if exists "avatars 只能上傳自己的資料夾" on storage.objects;

create policy "avatars 只能上傳自己的資料夾"
  on storage.objects for insert
  with check (
    bucket_id = 'avatars'
    and auth.uid()::text = (storage.foldername(name))[1]
  );

-- 只能更新自己資料夾內的檔案
drop policy if exists "avatars 只能更新自己的檔案" on storage.objects;

create policy "avatars 只能更新自己的檔案"
  on storage.objects for update
  using (
    bucket_id = 'avatars'
    and auth.uid()::text = (storage.foldername(name))[1]
  )
  with check (
    bucket_id = 'avatars'
    and auth.uid()::text = (storage.foldername(name))[1]
  );

-- 只能刪除自己資料夾內的檔案
drop policy if exists "avatars 只能刪除自己的檔案" on storage.objects;

create policy "avatars 只能刪除自己的檔案"
  on storage.objects for delete
  using (
    bucket_id = 'avatars'
    and auth.uid()::text = (storage.foldername(name))[1]
  );

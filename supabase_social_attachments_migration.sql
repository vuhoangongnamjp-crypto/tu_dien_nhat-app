-- Minami: hỗ trợ nhiều ảnh, video và tài liệu trong một bài đăng.
-- Chạy một lần trong Supabase Dashboard > SQL Editor.

alter table public.posts
  add column if not exists attachments jsonb not null default '[]'::jsonb;

-- Giữ bucket công khai để các URL media đã lưu có thể hiển thị trong Feed.
insert into storage.buckets (id, name, public, file_size_limit)
values ('community-media', 'community-media', true, 52428800)
on conflict (id) do update
set public = true,
    file_size_limit = 52428800;

drop policy if exists "Community media public read" on storage.objects;
create policy "Community media public read"
  on storage.objects for select
  using (bucket_id = 'community-media');

drop policy if exists "Community media auth upload" on storage.objects;
create policy "Community media auth upload"
  on storage.objects for insert
  with check (
    bucket_id = 'community-media'
    and auth.role() = 'authenticated'
  );

drop policy if exists "Community media owner delete" on storage.objects;
create policy "Community media owner delete"
  on storage.objects for delete
  using (
    bucket_id = 'community-media'
    and auth.uid() = owner
  );

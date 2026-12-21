-- Run once in Supabase SQL Editor before using profile photos.
-- Existing profile data and policies are preserved.
alter table public.profiles add column if not exists avatar_url text;
alter table public.profiles add column if not exists cover_url text;

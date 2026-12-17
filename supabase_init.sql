create extension if not exists "pgcrypto";

create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  display_name text not null,
  avatar_url text,
  jlpt_level text not null default 'N5',
  bio text not null default '',
  updated_at timestamptz not null default now()
);

create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer set search_path = public
as $$
begin
  insert into public.profiles (id, display_name, avatar_url)
  values (
    new.id,
    coalesce(
      new.raw_user_meta_data->>'full_name',
      new.raw_user_meta_data->>'name',
      split_part(coalesce(new.email, 'hocvien'), '@', 1)
    ),
    new.raw_user_meta_data->>'avatar_url'
  )
  on conflict (id) do nothing;
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute procedure public.handle_new_user();

create table if not exists public.friendships (
  id uuid primary key default gen_random_uuid(),
  requester_id uuid not null references public.profiles(id) on delete cascade,
  addressee_id uuid not null references public.profiles(id) on delete cascade,
  status text not null default 'pending' check (status in ('pending', 'accepted', 'blocked')),
  created_at timestamptz not null default now(),
  unique (requester_id, addressee_id),
  check (requester_id <> addressee_id)
);

create table if not exists public.posts (
  id uuid primary key default gen_random_uuid(),
  author_id uuid not null references public.profiles(id) on delete cascade,
  content text not null,
  jlpt_tag text check (jlpt_tag in ('N5', 'N4', 'N3', 'N2', 'N1', 'LIFE', 'GENERAL')),
  image_url text,
  doc_url text,
  doc_name text,
  attachments jsonb not null default '[]'::jsonb,
  created_at timestamptz not null default now()
);

create table if not exists public.messages (
  id uuid primary key default gen_random_uuid(),
  sender_id uuid not null references public.profiles(id) on delete cascade,
  receiver_id uuid not null references public.profiles(id) on delete cascade,
  content text not null,
  attachment_url text,
  created_at timestamptz not null default now(),
  check (sender_id <> receiver_id)
);

alter table public.profiles enable row level security;
alter table public.friendships enable row level security;
alter table public.posts enable row level security;
alter table public.messages enable row level security;

drop policy if exists "Public profiles read" on public.profiles;
drop policy if exists "Users insert own profile" on public.profiles;
drop policy if exists "Users update own profile" on public.profiles;

drop policy if exists "Posts read all" on public.posts;
drop policy if exists "Users insert own posts" on public.posts;
drop policy if exists "Users update own posts" on public.posts;
drop policy if exists "Users delete own posts" on public.posts;

drop policy if exists "Friendships read involved" on public.friendships;
drop policy if exists "Friendships insert requester" on public.friendships;
drop policy if exists "Friendships update involved" on public.friendships;

drop policy if exists "Messages read involved" on public.messages;
drop policy if exists "Messages send own" on public.messages;

create policy "Public profiles read"
  on public.profiles for select using (true);

create policy "Users insert own profile"
  on public.profiles for insert with check (auth.uid() = id);

create policy "Users update own profile"
  on public.profiles for update using (auth.uid() = id) with check (auth.uid() = id);

create policy "Posts read all"
  on public.posts for select using (true);

create policy "Users insert own posts"
  on public.posts for insert with check (auth.uid() = author_id);

create policy "Users update own posts"
  on public.posts for update using (auth.uid() = author_id) with check (auth.uid() = author_id);

create policy "Users delete own posts"
  on public.posts for delete using (auth.uid() = author_id);

create policy "Friendships read involved"
  on public.friendships for select
  using (auth.uid() = requester_id or auth.uid() = addressee_id);

create policy "Friendships insert requester"
  on public.friendships for insert
  with check (auth.uid() = requester_id);

create policy "Friendships update involved"
  on public.friendships for update
  using (auth.uid() = requester_id or auth.uid() = addressee_id);

create policy "Messages read involved"
  on public.messages for select
  using (auth.uid() = sender_id or auth.uid() = receiver_id);

create policy "Messages send own"
  on public.messages for insert
  with check (auth.uid() = sender_id);

do $$
begin
  if not exists (
    select 1
    from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'public'
      and tablename = 'messages'
  ) then
    alter publication supabase_realtime add table public.messages;
  end if;
end $$;

insert into storage.buckets (id, name, public)
values ('community-media', 'community-media', true)
on conflict (id) do nothing;

drop policy if exists "Community media public read" on storage.objects;
drop policy if exists "Community media auth upload" on storage.objects;
drop policy if exists "Community media owner delete" on storage.objects;

create policy "Community media public read"
  on storage.objects for select
  using (bucket_id = 'community-media');

create policy "Community media auth upload"
  on storage.objects for insert
  with check (bucket_id = 'community-media' and auth.role() = 'authenticated');

create policy "Community media owner delete"
  on storage.objects for delete
  using (bucket_id = 'community-media' and auth.uid() = owner);

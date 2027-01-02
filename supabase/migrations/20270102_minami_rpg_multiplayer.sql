-- MINAMI RPG: additive player character metadata and private scene channels.
alter table public.profiles
  add column if not exists game_character_gender text
  check (game_character_gender in ('male', 'female'));

create index if not exists profiles_game_character_gender_idx
  on public.profiles (game_character_gender);

drop policy if exists "minami rpg members can receive scene presence and broadcast" on realtime.messages;
create policy "minami rpg members can receive scene presence and broadcast"
on realtime.messages
for select
to authenticated
using (
  realtime.topic() like 'minami-rpg:%'
  and realtime.messages.extension in ('presence', 'broadcast')
);

drop policy if exists "minami rpg members can send scene presence and broadcast" on realtime.messages;
create policy "minami rpg members can send scene presence and broadcast"
on realtime.messages
for insert
to authenticated
with check (
  realtime.topic() like 'minami-rpg:%'
  and realtime.messages.extension in ('presence', 'broadcast')
);

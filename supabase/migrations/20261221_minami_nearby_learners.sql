-- MINAMI nearby learners. Run once in Supabase SQL Editor.
alter table public.profiles
  add column if not exists nearby_latitude double precision,
  add column if not exists nearby_longitude double precision,
  add column if not exists nearby_visible boolean not null default false,
  add column if not exists nearby_updated_at timestamptz;

create or replace function public.update_my_nearby_location(p_latitude double precision, p_longitude double precision)
returns void language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then raise exception 'Vui lòng đăng nhập.'; end if;
  if p_latitude < -90 or p_latitude > 90 or p_longitude < -180 or p_longitude > 180 then raise exception 'Tọa độ không hợp lệ.'; end if;
  insert into public.profiles (id, nearby_latitude, nearby_longitude, nearby_visible, nearby_updated_at)
  values (auth.uid(), p_latitude, p_longitude, true, now())
  on conflict (id) do update set nearby_latitude=excluded.nearby_latitude, nearby_longitude=excluded.nearby_longitude, nearby_visible=true, nearby_updated_at=now();
end; $$;

create or replace function public.find_nearby_profiles()
returns table (id uuid, display_name text, jlpt_level text, distance_km double precision)
language plpgsql security definer set search_path = public as $$
declare my_lat double precision; my_lon double precision;
begin
  if auth.uid() is null then raise exception 'Vui lòng đăng nhập.'; end if;
  select p.nearby_latitude, p.nearby_longitude into my_lat, my_lon from public.profiles p where p.id=auth.uid() and p.nearby_visible=true;
  if my_lat is null or my_lon is null then raise exception 'Bạn cần bật Tìm quanh đây trước.'; end if;
  return query
  select p.id, coalesce(p.display_name,'Học viên MINAMI'), coalesce(p.jlpt_level,'N5'),
    (6371 * acos(least(1.0,greatest(-1.0,sin(radians(my_lat))*sin(radians(p.nearby_latitude))+cos(radians(my_lat))*cos(radians(p.nearby_latitude))*cos(radians(p.nearby_longitude-my_lon))))))::double precision
  from public.profiles p
  where p.id<>auth.uid() and p.nearby_visible=true and p.nearby_updated_at>now()-interval '24 hours'
    and p.nearby_latitude is not null and p.nearby_longitude is not null
    and (6371 * acos(least(1.0,greatest(-1.0,sin(radians(my_lat))*sin(radians(p.nearby_latitude))+cos(radians(my_lat))*cos(radians(p.nearby_latitude))*cos(radians(p.nearby_longitude-my_lon))))))<=50
  order by 4 limit 50;
end; $$;

create or replace function public.disable_my_nearby_sharing()
returns void language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then raise exception 'Vui lòng đăng nhập.'; end if;
  update public.profiles set nearby_visible=false, nearby_latitude=null, nearby_longitude=null, nearby_updated_at=null where id=auth.uid();
end; $$;

revoke all on function public.update_my_nearby_location(double precision,double precision) from public;
revoke all on function public.find_nearby_profiles() from public;
revoke all on function public.disable_my_nearby_sharing() from public;
grant execute on function public.update_my_nearby_location(double precision,double precision) to authenticated;
grant execute on function public.find_nearby_profiles() to authenticated;
grant execute on function public.disable_my_nearby_sharing() to authenticated;

alter table public.trips add column cover_path text unique;

insert into storage.buckets(id, name, public, file_size_limit, allowed_mime_types)
values ('trip-covers', 'trip-covers', false, 5242880,
  array['image/jpeg', 'image/png', 'image/webp']);

create policy trip_cover_upload on storage.objects for insert to authenticated
  with check (
    bucket_id = 'trip-covers'
    and split_part(name, '/', 1) = auth.uid()::text
    and split_part(name, '/', 2) ~ '^[0-9a-f]{32}\.(jpg|jpeg|png|webp)$'
    and array_length(string_to_array(name, '/'), 1) = 2
  );

create policy trip_cover_read on storage.objects for select to authenticated
  using (
    bucket_id = 'trip-covers' and (
      split_part(name, '/', 1) = auth.uid()::text
      or exists (select 1 from public.trips t where t.cover_path = name)
    )
  );

create function private.trip_cover_can_delete(p_path text) returns boolean
language plpgsql security definer set search_path = ''
as $$
begin
  if auth.uid() is null or split_part(p_path, '/', 1) <> auth.uid()::text then
    return false;
  end if;
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(p_path, 0));
  return not exists (select 1 from public.trips where cover_path = p_path);
end $$;

revoke all on function private.trip_cover_can_delete(text) from public, anon, authenticated;
grant execute on function private.trip_cover_can_delete(text) to authenticated;

create policy trip_cover_cleanup on storage.objects for delete to authenticated
  using (bucket_id = 'trip-covers' and private.trip_cover_can_delete(name));

create function public.create_trip_with_cover(
  p_title text, p_destination text, p_start date, p_end date,
  p_description text, p_cover text
) returns uuid
language plpgsql security definer set search_path = ''
as $$
declare
  v_trip uuid;
begin
  if auth.uid() is null or p_cover is null
    or split_part(p_cover, '/', 1) <> auth.uid()::text then
    raise exception 'La portada no pertenece a tu cuenta.' using errcode = '42501';
  end if;

  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(p_cover, 0));
  select id into v_trip from public.trips where cover_path = p_cover;
  if found then return v_trip; end if;

  if not exists (
    select 1 from storage.objects where bucket_id = 'trip-covers' and name = p_cover
  ) then
    raise exception 'Sube la portada antes de guardar el viaje.';
  end if;

  v_trip := public.save_trip(null, p_title, p_destination, p_start, p_end, p_description);
  update public.trips set cover_path = p_cover where id = v_trip;
  return v_trip;
end $$;

revoke all on function public.create_trip_with_cover(text, text, date, date, text, text)
  from public, anon, authenticated;
grant execute on function public.create_trip_with_cover(text, text, date, date, text, text)
  to authenticated;

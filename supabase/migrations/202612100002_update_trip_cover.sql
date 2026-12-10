begin;

create function public.update_trip_with_cover(
  p_id uuid, p_title text, p_destination text, p_start date, p_end date,
  p_description text, p_cover text
) returns text
language plpgsql security definer set search_path = ''
as $$
declare v_previous_path text;
begin
  if p_id is null then raise exception 'Selecciona un viaje para editar.'; end if;

  -- Reuse the owner, archive and date checks and keep both changes in one transaction.
  perform public.save_trip(p_id, p_title, p_destination, p_start, p_end, p_description);
  select cover_path into v_previous_path from public.trips where id = p_id;
  if p_cover is not distinct from v_previous_path then return null; end if;

  if p_cover is not null then
    if split_part(p_cover, '/', 1) <> auth.uid()::text then
      raise exception 'La portada no pertenece a tu cuenta.' using errcode = '42501';
    end if;
    perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(p_cover, 0));
    if not exists (
      select 1 from storage.objects where bucket_id = 'trip-covers' and name = p_cover
    ) then
      raise exception 'Sube la portada antes de guardar el viaje.';
    end if;
  end if;

  update public.trips set cover_path = p_cover where id = p_id;
  return v_previous_path;
end $$;

revoke all on function public.update_trip_with_cover(uuid, text, text, date, date, text, text)
  from public, anon, authenticated;
grant execute on function public.update_trip_with_cover(uuid, text, text, date, date, text, text)
  to authenticated;

commit;

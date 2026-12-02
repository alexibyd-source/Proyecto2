begin;

create table private.invitation_attempts (
  user_id uuid primary key references auth.users(id) on delete cascade,
  window_start timestamptz not null,
  attempts integer not null
);

create or replace function public.create_invitation(p_trip uuid, p_email text, p_role public.trip_role) returns text
language plpgsql security definer set search_path = ''
as $$
declare
  v_bytes bytea;
  v_number integer;
  v_token text;
  v_attempt integer;
begin
  perform private.lock_trip(p_trip, true);
  p_email := lower(trim(p_email));
  if p_email is null or p_email !~ '^[^[:space:]@]+@[^[:space:]@]+[.][^[:space:]@]+$' then
    raise exception 'Introduce un correo válido.';
  end if;
  if exists (select 1 from public.trip_invitations where trip_id = p_trip and email = p_email
    and used_at is null and revoked_at is null and expires_at > now()) then
    raise exception 'Ya existe una invitación pendiente para este correo.';
  end if;

  for v_attempt in 1..20 loop
    loop
      v_bytes := extensions.gen_random_bytes(3);
      v_number := get_byte(v_bytes, 0) * 65536 + get_byte(v_bytes, 1) * 256 + get_byte(v_bytes, 2);
      exit when v_number < 16000000;
    end loop;
    v_token := lpad((v_number % 1000000)::text, 6, '0');
    insert into public.trip_invitations(trip_id, email, role, token_hash)
    values (p_trip, p_email, p_role, extensions.digest(p_email || ':' || v_token, 'sha256'))
    on conflict (token_hash) do nothing;
    if found then return v_token; end if;
  end loop;
  raise exception 'No se pudo generar un código. Vuelve a intentarlo.';
end $$;

create or replace function public.accept_invitation(p_code text) returns uuid
language plpgsql security definer set search_path = ''
as $$
declare
  v_invite public.trip_invitations;
  v_trip public.trips;
  v_email text;
  v_user uuid := auth.uid();
  v_short boolean;
  v_now timestamptz := statement_timestamp();
begin
  select lower(email) into v_email from auth.users where id = v_user and email_confirmed_at is not null;
  if v_email is null then raise exception 'Inicia sesión con un correo confirmado.' using errcode = '42501'; end if;

  p_code := trim(p_code);
  v_short := p_code ~ '^[0-9]{6}$';
  if v_short then
    insert into private.invitation_attempts as a (user_id, window_start, attempts)
    values (v_user, v_now, 1)
    on conflict (user_id) do update
      set attempts = case when a.window_start <= v_now - interval '15 minutes' then 1 else a.attempts + 1 end,
          window_start = case when a.window_start <= v_now - interval '15 minutes' then v_now else a.window_start end
      where a.attempts < 10 or a.window_start <= v_now - interval '15 minutes';
    if not found then return null; end if;

    select * into v_invite from public.trip_invitations
      where token_hash = extensions.digest(v_email || ':' || p_code, 'sha256') and email = v_email;
    -- Devolver null mantiene el incremento aunque el código sea incorrecto.
    if not found then return null; end if;
  else
    select * into v_invite from public.trip_invitations where token_hash = extensions.digest(p_code, 'sha256');
    if not found then raise exception 'Código de invitación inválido.'; end if;
  end if;

  select * into v_trip from public.trips where id = v_invite.trip_id for update;
  select * into v_invite from public.trip_invitations where id = v_invite.id for update;
  if v_invite.used_by = v_user then return v_invite.trip_id; end if;
  if v_email <> v_invite.email then raise exception 'La invitación pertenece a otra cuenta.'; end if;
  if v_invite.revoked_at is not null then raise exception 'La invitación ha sido revocada.'; end if;
  if v_invite.used_at is not null then raise exception 'La invitación ya se ha utilizado.'; end if;
  if v_invite.expires_at <= now() then raise exception 'La invitación ha caducado.'; end if;
  if v_trip.archived_at is not null then raise exception 'El viaje está archivado.'; end if;
  insert into public.trip_members(trip_id, user_id, role) values (v_invite.trip_id, v_user, v_invite.role)
    on conflict (trip_id, user_id) do nothing;
  update public.trip_invitations set used_at = now(), used_by = v_user where id = v_invite.id;
  return v_invite.trip_id;
end $$;

commit;

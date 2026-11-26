create schema if not exists extensions;
create extension if not exists pgcrypto with schema extensions;
create schema if not exists private;

create type public.trip_role as enum ('owner', 'editor', 'reader');
create type public.activity_category as enum ('transporte', 'alojamiento', 'comida', 'visita', 'tiempo libre');
create table public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  display_name text not null check (length(trim(display_name)) between 1 and 80)
);
create function private.new_profile() returns trigger language plpgsql security definer set search_path = ''
as $$
begin
  insert into public.profiles values (new.id, left(coalesce(nullif(trim(new.raw_user_meta_data->>'display_name'), ''), 'Viajero'), 80));
  return new;
end $$;
create trigger new_profile after insert on auth.users for each row execute function private.new_profile();
insert into public.profiles select id, 'Viajero' from auth.users on conflict do nothing;

create table public.trips (
  id uuid primary key default gen_random_uuid(),
  title text not null check (trim(title) <> ''),
  destination text not null check (trim(destination) <> ''),
  start_date date not null,
  end_date date not null check (end_date >= start_date),
  description text,
  archived_at timestamptz
);
create table public.trip_members (
  trip_id uuid not null references public.trips(id),
  user_id uuid not null references public.profiles(id),
  role public.trip_role not null,
  joined_at timestamptz not null default now(),
  primary key (trip_id, user_id)
);
create unique index one_owner_per_trip on public.trip_members(trip_id) where role = 'owner';
create index trips_by_member on public.trip_members(user_id, trip_id);
create table public.trip_invitations (
  id uuid primary key default gen_random_uuid(),
  trip_id uuid not null references public.trips(id),
  email text not null,
  role public.trip_role not null check (role <> 'owner'),
  token_hash bytea not null unique,
  expires_at timestamptz not null default (now() + interval '7 days'),
  used_at timestamptz,
  used_by uuid references public.profiles(id),
  revoked_at timestamptz
);
create table public.activities (
  id uuid primary key default gen_random_uuid(),
  trip_id uuid not null,
  created_by uuid not null,
  title text not null check (trim(title) <> ''),
  date date not null,
  start_time time not null,
  end_time time check (end_time > start_time),
  category public.activity_category not null,
  address text,
  notes text,
  foreign key (trip_id, created_by) references public.trip_members(trip_id, user_id)
);
create index agenda_by_trip on public.activities(trip_id, date, start_time);
create table public.expenses (
  id uuid primary key default gen_random_uuid(),
  trip_id uuid not null,
  created_by uuid not null,
  paid_by uuid not null,
  title text not null check (trim(title) <> ''),
  amount_cents integer not null check (amount_cents > 0),
  date date not null,
  category text not null check (trim(category) <> ''),
  unique (trip_id, id),
  foreign key (trip_id, created_by) references public.trip_members(trip_id, user_id),
  foreign key (trip_id, paid_by) references public.trip_members(trip_id, user_id)
);
create table public.expense_splits (
  trip_id uuid not null,
  expense_id uuid not null,
  user_id uuid not null,
  amount_cents integer not null check (amount_cents >= 0),
  position integer not null check (position > 0),
  primary key (expense_id, user_id),
  unique (expense_id, position),
  foreign key (trip_id, expense_id) references public.expenses(trip_id, id) on delete cascade,
  foreign key (trip_id, user_id) references public.trip_members(trip_id, user_id)
);
create table public.trip_documents (
  id uuid primary key default gen_random_uuid(),
  trip_id uuid not null,
  created_by uuid not null,
  title text not null check (trim(title) <> ''),
  storage_path text not null unique,
  mime_type text not null check (mime_type in ('application/pdf', 'image/jpeg', 'image/png')),
  size_bytes integer not null check (size_bytes between 1 and 10485760),
  created_at timestamptz not null default now(),
  foreign key (trip_id, created_by) references public.trip_members(trip_id, user_id)
);
create index documents_by_trip on public.trip_documents(trip_id);

create function private.role_for(p_trip uuid) returns public.trip_role
language sql stable security definer set search_path = ''
as $$ select role from public.trip_members where trip_id = p_trip and user_id = auth.uid() $$;
create function private.can_see_profile(p_user uuid) returns boolean
language sql stable security definer set search_path = ''
as $$
  select p_user = auth.uid() or exists (
    select 1 from public.trip_members where user_id = p_user and private.role_for(trip_id) is not null
  )
$$;

alter table public.profiles enable row level security;
alter table public.trips enable row level security;
alter table public.trip_members enable row level security;
alter table public.trip_invitations enable row level security;
alter table public.activities enable row level security;
alter table public.expenses enable row level security;
alter table public.expense_splits enable row level security;
alter table public.trip_documents enable row level security;
create policy profiles_read on public.profiles for select to authenticated using (private.can_see_profile(id));
create policy profiles_edit on public.profiles for update to authenticated using (id = auth.uid()) with check (id = auth.uid());
create policy trips_read on public.trips for select to authenticated using (private.role_for(id) is not null);
create policy members_read on public.trip_members for select to authenticated using (private.role_for(trip_id) is not null);
create policy invites_read on public.trip_invitations for select to authenticated using (private.role_for(trip_id) = 'owner');
create policy activities_read on public.activities for select to authenticated using (private.role_for(trip_id) is not null);
create policy expenses_read on public.expenses for select to authenticated using (private.role_for(trip_id) is not null);
create policy splits_read on public.expense_splits for select to authenticated using (private.role_for(trip_id) is not null);
create policy documents_read on public.trip_documents for select to authenticated using (private.role_for(trip_id) is not null);

revoke all on public.profiles, public.trips, public.trip_members, public.trip_invitations,
  public.activities, public.expenses, public.expense_splits, public.trip_documents from anon, authenticated, public;
grant select on public.profiles, public.trips, public.trip_members,
  public.activities, public.expenses, public.expense_splits, public.trip_documents to authenticated;
grant update (display_name) on public.profiles to authenticated;
grant select (id, trip_id, email, role, expires_at, used_at, revoked_at) on public.trip_invitations to authenticated;

-- A lock on the trip serializes changes to dates, archive status, roles and content.
create function private.lock_trip(p_trip uuid, p_owner_only boolean default false,
  p_author uuid default null, p_allow_archived boolean default false) returns public.trips
language plpgsql security definer set search_path = ''
as $$
declare v_trip public.trips; v_role public.trip_role;
begin
  if auth.uid() is null then raise exception 'Vuelve a iniciar sesión.' using errcode = '42501'; end if;
  select * into v_trip from public.trips where id = p_trip for update;
  v_role := private.role_for(p_trip);
  if v_role is null or v_role = 'reader' or
    (v_role <> 'owner' and (p_owner_only or (p_author is not null and p_author <> auth.uid()))) then
    raise exception 'Tu rol no permite esta operación.' using errcode = '42501';
  end if;
  if v_trip.archived_at is not null and not p_allow_archived then
    raise exception 'El viaje está archivado. Recarga para consultar su estado.';
  end if;
  return v_trip;
end $$;

create function public.save_trip(p_id uuid, p_title text, p_destination text,
  p_start date, p_end date, p_description text) returns uuid
language plpgsql security definer set search_path = ''
as $$
begin
  if auth.uid() is null then raise exception 'Vuelve a iniciar sesión.' using errcode = '42501'; end if;
  if p_id is null then
    insert into public.trips(title, destination, start_date, end_date, description)
      values (trim(p_title), trim(p_destination), p_start, p_end, p_description) returning id into p_id;
    insert into public.trip_members(trip_id, user_id, role) values (p_id, auth.uid(), 'owner');
  else
    perform private.lock_trip(p_id, true);
    if exists (select 1 from public.activities where trip_id = p_id and date not between p_start and p_end) then
      raise exception 'Hay actividades fuera del nuevo intervalo.';
    end if;
    update public.trips set title = trim(p_title), destination = trim(p_destination),
      start_date = p_start, end_date = p_end, description = p_description where id = p_id;
  end if;
  return p_id;
end $$;

create function public.archive_trip(p_trip uuid, p_archive boolean) returns void
language plpgsql security definer set search_path = ''
as $$
begin
  perform private.lock_trip(p_trip, true, null, true);
  update public.trips set archived_at = case when p_archive then coalesce(archived_at, now()) end where id = p_trip;
end $$;

create function public.change_member_role(p_trip uuid, p_user uuid, p_role public.trip_role) returns void
language plpgsql security definer set search_path = ''
as $$
begin
  perform private.lock_trip(p_trip, true);
  if p_role is null or p_role = 'owner' then raise exception 'Selecciona editor o lector.'; end if;
  update public.trip_members set role = p_role where trip_id = p_trip and user_id = p_user and role <> 'owner';
  if not found then raise exception 'No se puede cambiar el rol de ese miembro.'; end if;
end $$;

create function public.create_invitation(p_trip uuid, p_email text, p_role public.trip_role) returns text
language plpgsql security definer set search_path = ''
as $$
declare v_token text := encode(extensions.gen_random_bytes(24), 'hex');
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
  insert into public.trip_invitations(trip_id, email, role, token_hash)
    values (p_trip, p_email, p_role, extensions.digest(v_token, 'sha256'));
  return v_token;
end $$;

create function public.revoke_invitation(p_trip uuid, p_id uuid) returns void
language plpgsql security definer set search_path = ''
as $$
begin
  perform private.lock_trip(p_trip, true);
  update public.trip_invitations set revoked_at = now() where trip_id = p_trip and id = p_id
    and used_at is null and revoked_at is null and expires_at > now();
  if not found then raise exception 'La invitación ya no está pendiente.'; end if;
end $$;

create function public.accept_invitation(p_code text) returns uuid
language plpgsql security definer set search_path = ''
as $$
declare v_invite public.trip_invitations; v_trip public.trips; v_email text;
begin
  select lower(email) into v_email from auth.users where id = auth.uid() and email_confirmed_at is not null;
  if v_email is null then raise exception 'Inicia sesión con un correo confirmado.' using errcode = '42501'; end if;
  select * into v_invite from public.trip_invitations where token_hash = extensions.digest(trim(p_code), 'sha256');
  if not found then raise exception 'Código de invitación inválido.'; end if;
  select * into v_trip from public.trips where id = v_invite.trip_id for update;
  select * into v_invite from public.trip_invitations where id = v_invite.id for update;
  if v_invite.used_by = auth.uid() then return v_invite.trip_id; end if;
  if v_email <> v_invite.email then raise exception 'La invitación pertenece a otra cuenta.'; end if;
  if v_invite.revoked_at is not null then raise exception 'La invitación ha sido revocada.'; end if;
  if v_invite.used_at is not null then raise exception 'La invitación ya se ha utilizado.'; end if;
  if v_invite.expires_at <= now() then raise exception 'La invitación ha caducado.'; end if;
  if v_trip.archived_at is not null then raise exception 'El viaje está archivado.'; end if;
  insert into public.trip_members(trip_id, user_id, role) values (v_invite.trip_id, auth.uid(), v_invite.role)
    on conflict (trip_id, user_id) do nothing;
  update public.trip_invitations set used_at = now(), used_by = auth.uid() where id = v_invite.id;
  return v_invite.trip_id;
end $$;

create function public.save_activity(p_trip uuid, p_id uuid, p_title text,
  p_date date, p_start time, p_end time, p_category public.activity_category, p_address text, p_notes text) returns uuid
language plpgsql security definer set search_path = ''
as $$
declare v_trip public.trips; v_author uuid;
begin
  v_trip := private.lock_trip(p_trip);
  if p_date not between v_trip.start_date and v_trip.end_date then raise exception 'La fecha está fuera del viaje.'; end if;
  if p_id is null then
    insert into public.activities(trip_id, created_by, title, date, start_time, end_time, category, address, notes)
    values (p_trip, auth.uid(), trim(p_title), p_date, p_start, p_end, p_category, p_address, p_notes) returning id into p_id;
  else
    select created_by into v_author from public.activities where id = p_id and trip_id = p_trip;
    if not found then raise exception 'La actividad ya no existe.'; end if;
    perform private.lock_trip(p_trip, false, v_author);
    update public.activities set title = trim(p_title), date = p_date, start_time = p_start,
      end_time = p_end, category = p_category, address = p_address, notes = p_notes where id = p_id;
  end if;
  return p_id;
end $$;

create function public.save_expense(p_trip uuid, p_id uuid, p_title text, p_amount integer,
  p_date date, p_category text, p_paid_by uuid, p_splits jsonb) returns uuid
language plpgsql security definer set search_path = ''
as $$
declare v_author uuid; v_sum bigint;
begin
  perform private.lock_trip(p_trip);
  if p_amount is null or p_amount <= 0 or p_splits is null or jsonb_typeof(p_splits) <> 'array' then
    raise exception 'Introduce un importe positivo y un reparto.';
  end if;
  select sum((entry->>'amount_cents')::integer) into v_sum from jsonb_array_elements(p_splits) entry;
  if v_sum is distinct from p_amount::bigint then raise exception 'El reparto debe sumar exactamente el importe total.'; end if;
  if p_id is null then
    insert into public.expenses(trip_id, created_by, title, amount_cents, date, category, paid_by)
    values (p_trip, auth.uid(), trim(p_title), p_amount, p_date, p_category, p_paid_by) returning id into p_id;
  else
    select created_by into v_author from public.expenses where trip_id = p_trip and id = p_id;
    if not found then raise exception 'El gasto ya no existe.'; end if;
    perform private.lock_trip(p_trip, false, v_author);
    update public.expenses set title = trim(p_title), amount_cents = p_amount, date = p_date,
      category = p_category, paid_by = p_paid_by where id = p_id;
    delete from public.expense_splits where expense_id = p_id;
  end if;
  insert into public.expense_splits(trip_id, expense_id, user_id, amount_cents, position)
    select p_trip, p_id, (entry->>'user_id')::uuid, (entry->>'amount_cents')::integer, ordinal::integer
    from jsonb_array_elements(p_splits) with ordinality as parts(entry, ordinal);
  return p_id;
end $$;

insert into storage.buckets(id, name, public, file_size_limit, allowed_mime_types)
values ('trip-documents', 'trip-documents', false, 10485760, array['application/pdf', 'image/jpeg', 'image/png']);

create function private.path_trip(p_path text) returns uuid
language sql immutable set search_path = ''
as $$
  select case when split_part(p_path, '/', 1) ~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
    then split_part(p_path, '/', 1)::uuid end
$$;
create function private.document_storage_allowed(p_path text, p_upload boolean) returns boolean
language sql stable security definer set search_path = ''
as $$
  select exists (
    select 1 from public.trips t where t.id = private.path_trip(p_path)
      and (not p_upload or t.archived_at is null)
      and (
        (private.role_for(t.id) in ('owner', 'editor') and split_part(p_path, '/', 2) = auth.uid()::text)
        or (not p_upload and private.role_for(t.id) = 'owner')
        or (not p_upload and split_part(p_path, '/', 2) = auth.uid()::text)
      )
      and not exists (select 1 from public.trip_documents d where d.storage_path = p_path)
  )
$$;
create function private.check_storage_write(p_path text, p_upload boolean) returns boolean
language plpgsql volatile security definer set search_path = ''
as $$
begin
  if not private.document_storage_allowed(p_path, p_upload) then return false; end if;
  perform 1 from public.trips where id = private.path_trip(p_path) for update;
  return private.document_storage_allowed(p_path, p_upload);
end $$;

create function public.abandoned_documents(p_trip uuid) returns setof text
language sql stable security definer set search_path = ''
as $$
  select name from storage.objects where bucket_id = 'trip-documents'
    and private.path_trip(name) = p_trip and created_at < now() - interval '1 hour'
    and private.document_storage_allowed(name, false)
  limit 100
$$;

create policy storage_upload on storage.objects for insert to authenticated
  with check (bucket_id = 'trip-documents' and private.check_storage_write(name, true));
create policy storage_read on storage.objects for select to authenticated using (
  bucket_id = 'trip-documents' and (
    exists (select 1 from public.trip_documents d where d.storage_path = name and private.role_for(d.trip_id) is not null)
    or private.document_storage_allowed(name, false)
  )
);
create policy storage_cleanup on storage.objects for delete to authenticated
  using (bucket_id = 'trip-documents' and private.check_storage_write(name, false));

create function public.register_document(p_trip uuid, p_title text, p_path text) returns uuid
language plpgsql security definer set search_path = ''
as $$
declare v_id uuid; v_metadata jsonb;
begin
  perform private.lock_trip(p_trip);
  if private.path_trip(p_path) is distinct from p_trip or split_part(p_path, '/', 2) <> auth.uid()::text then
    raise exception 'La ruta no pertenece a tu cuenta y viaje.';
  end if;
  select id into v_id from public.trip_documents where storage_path = p_path and created_by = auth.uid();
  if found then return v_id; end if;
  select metadata into v_metadata from storage.objects where bucket_id = 'trip-documents' and name = p_path for update;
  if not found then raise exception 'El archivo todavía no está disponible.' using errcode = 'P0002'; end if;
  insert into public.trip_documents(trip_id, created_by, title, storage_path, mime_type, size_bytes)
    values (p_trip, auth.uid(), trim(p_title), p_path, v_metadata->>'mimetype', (v_metadata->>'size')::integer)
    returning id into v_id;
  return v_id;
end $$;

create function public.rename_document(p_trip uuid, p_id uuid, p_title text) returns void
language plpgsql security definer set search_path = ''
as $$
declare v_author uuid;
begin
  perform private.lock_trip(p_trip);
  select created_by into v_author from public.trip_documents where trip_id = p_trip and id = p_id;
  if not found then raise exception 'El documento ya no existe.'; end if;
  perform private.lock_trip(p_trip, false, v_author);
  update public.trip_documents set title = trim(p_title) where id = p_id;
end $$;

create function public.delete_trip_item(p_trip uuid, p_kind text, p_id uuid) returns text
language plpgsql security definer set search_path = ''
as $$
declare v_author uuid; v_path text;
begin
  perform private.lock_trip(p_trip);
  case p_kind
    when 'activity' then select created_by into v_author from public.activities where trip_id = p_trip and id = p_id;
    when 'expense' then select created_by into v_author from public.expenses where trip_id = p_trip and id = p_id;
    when 'document' then select created_by, storage_path into v_author, v_path from public.trip_documents where trip_id = p_trip and id = p_id;
    else raise exception 'Tipo de elemento desconocido.';
  end case;
  if v_author is null then raise exception 'El elemento ya no existe.'; end if;
  perform private.lock_trip(p_trip, false, v_author);
  case p_kind
    when 'activity' then delete from public.activities where id = p_id;
    when 'expense' then delete from public.expenses where id = p_id;
    when 'document' then delete from public.trip_documents where id = p_id;
  end case;
  return v_path;
end $$;

revoke all on all functions in schema private from public, anon, authenticated;
grant execute on function private.role_for(uuid), private.can_see_profile(uuid),
  private.document_storage_allowed(text, boolean), private.check_storage_write(text, boolean) to authenticated;

do $$
declare v_function regprocedure;
begin
  for v_function in
    select p.oid::regprocedure from pg_proc p join pg_namespace n on n.oid = p.pronamespace
    where n.nspname = 'public' and p.proname in ('save_trip', 'archive_trip', 'change_member_role',
      'create_invitation', 'revoke_invitation', 'accept_invitation', 'save_activity', 'save_expense',
      'register_document', 'rename_document', 'delete_trip_item', 'abandoned_documents')
  loop
    execute format('revoke all on function %s from public, anon, authenticated', v_function);
    execute format('grant execute on function %s to authenticated', v_function);
  end loop;
end $$;

create policy agenda_broadcast_read on realtime.messages for select to authenticated using (
  extension = 'broadcast' and split_part(realtime.topic(), ':', 1) = 'agenda'
  and private.role_for(private.path_trip(split_part(realtime.topic(), ':', 2))) is not null
);
grant execute on function private.path_trip(text) to authenticated;

create function private.notify_agenda() returns trigger language plpgsql security definer set search_path = ''
as $$
begin
  perform realtime.send('{}'::jsonb, 'activity_changed',
    'agenda:' || coalesce(new.trip_id, old.trip_id)::text, true);
  return null;
end $$;
revoke all on function private.notify_agenda() from public, anon, authenticated;
create trigger activity_changed after insert or update or delete on public.activities
  for each row execute function private.notify_agenda();

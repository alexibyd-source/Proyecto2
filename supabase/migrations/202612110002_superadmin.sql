begin;

create table private.superadmins (
  user_id uuid primary key references auth.users(id) on delete cascade
);
create table private.admin_audit (
  id bigint generated always as identity primary key,
  actor_id uuid not null,
  action text not null,
  target_id uuid not null,
  created_at timestamptz not null default now()
);
revoke all on private.superadmins, private.admin_audit from public, anon, authenticated;

create function public.is_superadmin() returns boolean
language sql stable security definer set search_path = ''
as $$
  select exists (
    select 1 from private.superadmins a join auth.users u on u.id = a.user_id
    where a.user_id = auth.uid() and (u.banned_until is null or u.banned_until <= now())
      and exists (select 1 from auth.sessions s where s.user_id = u.id
        and s.id::text = auth.jwt()->>'session_id')
  )
$$;

create function private.require_superadmin() returns void
language plpgsql stable set search_path = ''
as $$
begin
  if not public.is_superadmin() then
    raise exception 'Se requiere acceso de superadministrador.' using errcode = '42501';
  end if;
end
$$;

create function public.admin_summary() returns jsonb
language plpgsql stable security definer set search_path = ''
as $$
begin
  perform private.require_superadmin();
  return jsonb_build_object(
    'users', (select count(*) from auth.users),
    'active_trips', (select count(*) from public.trips where archived_at is null),
    'archived_trips', (select count(*) from public.trips where archived_at is not null),
    'expenses', (select count(*) from public.expenses),
    'activity', (select coalesce(jsonb_agg(to_jsonb(a) order by a.id desc), '[]'::jsonb)
      from (select log.*, p.display_name as actor_name from private.admin_audit log
        left join public.profiles p on p.id = log.actor_id order by log.id desc limit 30) a)
  );
end
$$;

create function public.admin_list_users(p_search text, p_offset integer) returns jsonb
language plpgsql stable security definer set search_path = ''
as $$
begin
  perform private.require_superadmin();
  return (select coalesce(jsonb_agg(to_jsonb(q) order by q.created_at desc, q.id), '[]'::jsonb)
    from (
      select u.id, u.email, p.display_name, u.created_at,
        u.email_confirmed_at is not null as confirmed,
        coalesce(u.banned_until > now(), false) as blocked,
        a.user_id is not null as superadmin
      from auth.users u
      left join public.profiles p on p.id = u.id
      left join private.superadmins a on a.user_id = u.id
      where nullif(trim(p_search), '') is null
        or strpos(lower(coalesce(u.email, '')), lower(trim(p_search))) > 0
        or strpos(lower(coalesce(p.display_name, '')), lower(trim(p_search))) > 0
      order by u.created_at desc, u.id
      limit 25 offset greatest(p_offset, 0)
    ) q);
end
$$;

create function public.admin_list_trips(p_search text, p_offset integer) returns jsonb
language plpgsql stable security definer set search_path = ''
as $$
begin
  perform private.require_superadmin();
  return (select coalesce(jsonb_agg(to_jsonb(q) order by q.start_date desc, q.id), '[]'::jsonb)
    from (
      select t.id, t.title, t.destination, t.start_date, t.archived_at,
        p.display_name as owner_name,
        (select count(*) from public.trip_members m where m.trip_id = t.id) as members
      from public.trips t
      left join public.trip_members m on m.trip_id = t.id and m.role = 'owner'
      left join public.profiles p on p.id = m.user_id
      where nullif(trim(p_search), '') is null
        or strpos(lower(t.title), lower(trim(p_search))) > 0
        or strpos(lower(t.destination), lower(trim(p_search))) > 0
      order by t.start_date desc, t.id
      limit 25 offset greatest(p_offset, 0)
    ) q);
end
$$;

create function public.admin_archive_trip(p_trip uuid, p_archive boolean) returns void
language plpgsql security definer set search_path = ''
as $$
begin
  perform private.require_superadmin();
  if p_archive is null then raise exception 'Indica el estado del viaje.'; end if;
  update public.trips set archived_at = case when p_archive then now() else null end
    where id = p_trip and (archived_at is not null) <> p_archive;
  if found then
    insert into private.admin_audit(actor_id, action, target_id)
      values (auth.uid(), case when p_archive then 'trip_archived' else 'trip_reactivated' end, p_trip);
  end if;
end
$$;

create function public.admin_set_superadmin(p_user uuid, p_enable boolean) returns void
language plpgsql security definer set search_path = ''
as $$
begin
  perform pg_advisory_xact_lock(476882134);
  perform private.require_superadmin();
  if p_user is null or p_user = auth.uid() or p_enable is null then
    raise exception 'Selecciona otra cuenta para cambiar su acceso.' using errcode = '42501';
  end if;
  if p_enable then
    insert into private.superadmins(user_id)
      select id from auth.users where id = p_user and email_confirmed_at is not null
        and (banned_until is null or banned_until <= now())
      on conflict do nothing;
  else
    delete from private.superadmins where user_id = p_user;
  end if;
  if found then
    insert into private.admin_audit(actor_id, action, target_id)
      values (auth.uid(), case when p_enable then 'admin_granted' else 'admin_revoked' end, p_user);
  end if;
end
$$;

create function public.admin_account_actor(p_user uuid) returns uuid
language plpgsql stable security definer set search_path = ''
as $$
begin
  perform private.require_superadmin();
  if p_user is null or p_user = auth.uid()
    or exists (select 1 from private.superadmins where user_id = p_user) then
    raise exception 'Revoca primero el acceso de superadministrador de la otra cuenta.' using errcode = '42501';
  end if;
  return auth.uid();
end
$$;

create function public.admin_log_account_action(p_actor uuid, p_user uuid, p_block boolean) returns void
language sql security definer set search_path = ''
as $$
  insert into private.admin_audit(actor_id, action, target_id)
    values (p_actor, case when p_block then 'user_blocked' else 'user_unblocked' end, p_user)
$$;

revoke all on function private.require_superadmin() from public, anon, authenticated;
revoke all on function public.is_superadmin(), public.admin_summary(),
  public.admin_list_users(text, integer), public.admin_list_trips(text, integer),
  public.admin_archive_trip(uuid, boolean), public.admin_set_superadmin(uuid, boolean),
  public.admin_account_actor(uuid) from public, anon, authenticated;
grant execute on function public.is_superadmin(), public.admin_summary(),
  public.admin_list_users(text, integer), public.admin_list_trips(text, integer),
  public.admin_archive_trip(uuid, boolean), public.admin_set_superadmin(uuid, boolean),
  public.admin_account_actor(uuid) to authenticated;

revoke all on function public.admin_log_account_action(uuid, uuid, boolean)
  from public, anon, authenticated, service_role;
grant execute on function public.admin_log_account_action(uuid, uuid, boolean) to service_role;

commit;

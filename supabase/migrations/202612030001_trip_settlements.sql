begin;

create table public.trip_payments (
  id uuid primary key default gen_random_uuid(),
  trip_id uuid not null,
  payer_id uuid not null,
  recipient_id uuid not null,
  amount_cents bigint not null check (amount_cents > 0),
  request_id text not null check (request_id ~ '^[0-9a-f]{32}$'),
  status text not null default 'pending' check (status in ('pending', 'confirmed', 'rejected', 'cancelled')),
  created_at timestamptz not null default now(),
  resolved_at timestamptz,
  check (payer_id <> recipient_id),
  check ((status = 'pending') = (resolved_at is null)),
  unique (trip_id, payer_id, request_id),
  foreign key (trip_id, payer_id) references public.trip_members(trip_id, user_id),
  foreign key (trip_id, recipient_id) references public.trip_members(trip_id, user_id)
);

alter table public.trip_payments enable row level security;
revoke all on public.trip_payments from public, anon, authenticated;
grant select (id, trip_id, payer_id, recipient_id, amount_cents, status, created_at, resolved_at)
  on public.trip_payments to authenticated;
create policy trip_payments_read on public.trip_payments for select to authenticated
  using (private.role_for(trip_id) is not null);

create function private.trip_payment_balances(p_trip uuid)
returns table (member_id uuid, paid_cents bigint, assigned_cents bigint, pending_cents bigint)
language sql stable set search_path = ''
as $$
  with entries (member_id, paid, assigned, settlement) as (
    select paid_by, amount_cents, 0, 0::bigint from public.expenses where trip_id = p_trip
    union all
    select user_id, 0, amount_cents, 0::bigint from public.expense_splits where trip_id = p_trip
    union all
    select payer_id, 0, 0, amount_cents from public.trip_payments where trip_id = p_trip and status = 'confirmed'
    union all
    select recipient_id, 0, 0, -amount_cents from public.trip_payments where trip_id = p_trip and status = 'confirmed'
  )
  select m.user_id, coalesce(sum(e.paid), 0), coalesce(sum(e.assigned), 0),
    (coalesce(sum(e.paid), 0) - coalesce(sum(e.assigned), 0) + coalesce(sum(e.settlement), 0))::bigint
  from public.trip_members m left join entries e on e.member_id = m.user_id
  where m.trip_id = p_trip group by m.user_id;
$$;

create function private.trip_payment_plan(p_trip uuid)
returns table (payer_id uuid, recipient_id uuid, amount_cents bigint)
language sql stable set search_path = ''
as $$
  -- Pair deterministic slices of the total debt with slices of the total credit.
  with net as (select * from private.trip_payment_balances(p_trip)),
  debts as (
    select member_id, -pending_cents as amount, sum(-pending_cents) over (order by member_id) as finish
    from net where pending_cents < 0
  ),
  credits as (
    select member_id, pending_cents as amount, sum(pending_cents) over (order by member_id) as finish
    from net where pending_cents > 0
  )
  select d.member_id, c.member_id,
    (least(d.finish, c.finish) - greatest(d.finish - d.amount, c.finish - c.amount))::bigint
  from debts d join credits c on d.finish > c.finish - c.amount and c.finish > d.finish - d.amount;
$$;

create function private.lock_trip_payments(p_trip uuid) returns void
language plpgsql set search_path = ''
as $$
declare v_trip public.trips;
begin
  if private.role_for(p_trip) is null then
    raise exception 'Solo los miembros del viaje pueden gestionar sus pagos.' using errcode = '42501';
  end if;
  -- Same row lock as expense edits, role changes and archiving.
  select * into v_trip from public.trips where id = p_trip for update;
  if v_trip.archived_at is not null then
    raise exception 'El viaje está archivado. No se pueden modificar sus pagos.';
  end if;
end $$;

create function public.trip_settlement(p_trip uuid) returns jsonb
language plpgsql stable security definer set search_path = ''
as $$
begin
  if private.role_for(p_trip) is null then
    raise exception 'Solo los miembros del viaje pueden ver la liquidación.' using errcode = '42501';
  end if;
  return jsonb_build_object(
    'archived', (select archived_at is not null from public.trips where id = p_trip),
    'balances', coalesce((
      select jsonb_agg(to_jsonb(b) || jsonb_build_object('name', p.display_name) order by p.display_name, b.member_id)
      from private.trip_payment_balances(p_trip) b join public.profiles p on p.id = b.member_id
    ), '[]'::jsonb),
    'proposals', coalesce((
      select jsonb_agg(to_jsonb(plan) order by plan.payer_id, plan.recipient_id)
      from private.trip_payment_plan(p_trip) plan
    ), '[]'::jsonb),
    'payments', coalesce((
      select jsonb_agg(to_jsonb(payment) - 'request_id' order by payment.created_at desc, payment.id desc)
      from public.trip_payments payment where payment.trip_id = p_trip
    ), '[]'::jsonb)
  );
end $$;

create function public.register_trip_payment(p_trip uuid, p_recipient uuid, p_amount bigint, p_request_id text)
returns uuid language plpgsql security definer set search_path = ''
as $$
declare v_payment public.trip_payments; v_limit bigint; v_user uuid := auth.uid();
begin
  perform private.lock_trip_payments(p_trip);
  if p_amount is null or p_amount <= 0 or p_request_id is null or p_request_id !~ '^[0-9a-f]{32}$' then
    raise exception 'Introduce un importe de pago válido.';
  end if;
  select * into v_payment from public.trip_payments
    where trip_id = p_trip and payer_id = v_user and request_id = p_request_id;
  if found then
    if v_payment.recipient_id is distinct from p_recipient or v_payment.amount_cents <> p_amount then
      raise exception 'Ya se registró un pago distinto con esta solicitud. Recarga el balance.';
    end if;
    return v_payment.id;
  end if;
  select amount_cents into v_limit from private.trip_payment_plan(p_trip)
    where payer_id = v_user and recipient_id = p_recipient;
  if p_amount > coalesce(v_limit, 0) then
    raise exception 'El importe supera la deuda pendiente con este destinatario. Recarga el balance.';
  end if;
  insert into public.trip_payments (trip_id, payer_id, recipient_id, amount_cents, request_id)
    values (p_trip, v_user, p_recipient, p_amount, p_request_id) returning id into v_payment.id;
  return v_payment.id;
end $$;

create function public.resolve_trip_payment(p_trip uuid, p_payment uuid, p_action text) returns void
language plpgsql security definer set search_path = ''
as $$
declare v_payment public.trip_payments; v_target text; v_limit bigint;
begin
  perform private.lock_trip_payments(p_trip);
  select * into v_payment from public.trip_payments where trip_id = p_trip and id = p_payment;
  if not found then raise exception 'El pago no existe.'; end if;

  v_target := case p_action when 'confirm' then 'confirmed' when 'reject' then 'rejected'
    when 'cancel' then 'cancelled' end;
  if v_target is null then raise exception 'Acción de pago inválida.'; end if;
  if auth.uid() is distinct from (case when p_action = 'cancel' then v_payment.payer_id else v_payment.recipient_id end) then
    raise exception 'Tu cuenta no puede realizar esta acción sobre el pago.' using errcode = '42501';
  end if;
  if v_payment.status = v_target then return; end if;
  if v_payment.status <> 'pending' then raise exception 'El pago ya fue resuelto. Recarga el balance.'; end if;

  if p_action = 'confirm' then
    select amount_cents into v_limit from private.trip_payment_plan(p_trip)
      where payer_id = v_payment.payer_id and recipient_id = v_payment.recipient_id;
    if v_payment.amount_cents > coalesce(v_limit, 0) then
      raise exception 'El pago supera la deuda pendiente actual. Puedes rechazarlo y solicitar otro importe.';
    end if;
  end if;
  update public.trip_payments set status = v_target, resolved_at = clock_timestamp() where id = v_payment.id;
end $$;

revoke all on function private.trip_payment_balances(uuid), private.trip_payment_plan(uuid),
  private.lock_trip_payments(uuid) from public, anon, authenticated;
revoke all on function public.trip_settlement(uuid), public.register_trip_payment(uuid, uuid, bigint, text),
  public.resolve_trip_payment(uuid, uuid, text) from public, anon, authenticated;
grant execute on function public.trip_settlement(uuid), public.register_trip_payment(uuid, uuid, bigint, text),
  public.resolve_trip_payment(uuid, uuid, text) to authenticated;

create policy settlement_broadcast_read on realtime.messages for select to authenticated using (
  extension = 'broadcast' and split_part(realtime.topic(), ':', 1) = 'settlement'
  and private.role_for(private.path_trip(split_part(realtime.topic(), ':', 2))) is not null
);

create function private.notify_trip_settlement() returns trigger
language plpgsql security definer set search_path = ''
as $$
begin
  perform realtime.send('{}'::jsonb, 'settlement_changed',
    'settlement:' || coalesce(new.trip_id, old.trip_id)::text, true);
  return null;
end $$;
revoke all on function private.notify_trip_settlement() from public, anon, authenticated;

create trigger payment_balance_changed after insert or update on public.trip_payments
  for each row execute function private.notify_trip_settlement();
create trigger expense_balance_changed after insert or update or delete on public.expenses
  for each row execute function private.notify_trip_settlement();

commit;

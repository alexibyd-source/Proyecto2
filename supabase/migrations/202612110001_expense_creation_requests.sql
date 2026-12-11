begin;

create table private.expense_creation_requests (
  trip_id uuid not null,
  user_id uuid not null,
  request_id text not null,
  payload_hash bytea not null,
  -- Keep the receipt if the expense is deleted so a retry cannot recreate it.
  expense_id uuid not null,
  primary key (trip_id, user_id, request_id),
  foreign key (trip_id, user_id) references public.trip_members(trip_id, user_id) on delete cascade
);
revoke all on private.expense_creation_requests from public, anon, authenticated;

create function public.create_expense(
  p_trip uuid, p_title text, p_amount integer, p_date date, p_category text,
  p_paid_by uuid, p_splits jsonb, p_request_id text
) returns uuid
language plpgsql security definer set search_path = ''
as $$
declare
  v_user uuid := auth.uid();
  v_hash bytea;
  v_request private.expense_creation_requests;
  v_expense_id uuid;
begin
  perform private.lock_trip(p_trip);
  if p_request_id is null or p_request_id !~ '^[0-9a-f]{32}$' then
    raise exception 'La solicitud para guardar el gasto no es válida.';
  end if;

  v_hash := extensions.digest(jsonb_build_array(
    trim(p_title), p_amount, p_date, p_category, p_paid_by, p_splits
  )::text, 'sha256');
  select * into v_request from private.expense_creation_requests
    where trip_id = p_trip and user_id = v_user and request_id = p_request_id;
  if found then
    if v_request.payload_hash <> v_hash then
      raise exception 'El gasto ya se guardó con los datos anteriores. Vuelve a Gastos y recarga para revisarlo.';
    end if;
    return v_request.expense_id;
  end if;

  v_expense_id := public.save_expense(p_trip, null, p_title, p_amount, p_date, p_category, p_paid_by, p_splits);
  insert into private.expense_creation_requests (trip_id, user_id, request_id, payload_hash, expense_id)
    values (p_trip, v_user, p_request_id, v_hash, v_expense_id);
  return v_expense_id;
end $$;

revoke all on function public.create_expense(uuid, text, integer, date, text, uuid, jsonb, text)
  from public, anon, authenticated;
grant execute on function public.create_expense(uuid, text, integer, date, text, uuid, jsonb, text)
  to authenticated;

commit;

-- Ejecutar en el SQL Editor del proyecto de Supabase que utiliza la web.
begin;

do $$
declare
  cuenta uuid;
  lisboa uuid;
  sintra uuid;
begin
  select id into cuenta
  from auth.users
  where lower(email) = 'alexibyd@gmail.com' and email_confirmed_at is not null;

  if cuenta is null then
    raise exception 'La cuenta alexibyd@gmail.com debe estar registrada y confirmada en este proyecto.';
  end if;

  -- Identificadores reservados para este ejemplo. Una segunda ejecución conserva las ediciones.
  insert into public.trips (id, title, destination, start_date, end_date, description)
  values ('d576a843-0144-4a2d-b1ef-2a853bc77259', 'Escapada a Lisboa · Ejemplo',
    'Lisboa, Portugal', '2030-04-03', '2030-04-05',
    'Un fin de semana para conocer Belém y Alfama.')
  on conflict (id) do nothing
  returning id into lisboa;

  insert into public.trips (id, title, destination, start_date, end_date, description)
  values ('538f2cfa-d7db-4277-8fa4-0617f6415d3b', 'Un día en Sintra · Ejemplo',
    'Sintra, Portugal', '2030-03-16', '2030-03-16',
    'Visita al Palacio da Pena y paseo por el centro histórico.')
  on conflict (id) do nothing
  returning id into sintra;

  insert into public.trip_members (trip_id, user_id, role)
  select trip_id, cuenta, 'owner'::public.trip_role
  from (values (lisboa), (sintra)) as viajes(trip_id)
  where trip_id is not null;

  perform set_config('request.jwt.claim.sub', cuenta::text, true);

  if lisboa is not null then
    perform public.save_activity(lisboa, null, 'Visita a Belém', '2030-04-03',
      '10:00', '11:30', 'visita', 'Mosteiro dos Jerónimos', '');
    perform public.save_activity(lisboa, null, 'Almuerzo en el mercado', '2030-04-03',
      '13:00', null, 'comida', 'Mercado da Ribeira', '');
    perform public.save_activity(lisboa, null, 'Paseo por Alfama', '2030-04-04',
      '11:00', null, 'visita', 'Miradouro de Santa Luzia', '');

    perform public.save_expense(lisboa, null, 'Alojamiento', 12000, '2030-04-03',
      'alojamiento', cuenta, jsonb_build_array(
        jsonb_build_object('user_id', cuenta, 'amount_cents', 12000)));
    perform public.save_expense(lisboa, null, 'Transporte', 3000, '2030-04-03',
      'transporte', cuenta, jsonb_build_array(
        jsonb_build_object('user_id', cuenta, 'amount_cents', 3000)));

    -- El código generado se descarta. La invitación solo sirve de ejemplo en la lista.
    perform public.create_invitation(lisboa, 'ines@example.com', 'reader');
  end if;

  if sintra is not null then
    perform public.save_activity(sintra, null, 'Palacio da Pena', '2030-03-16',
      '10:30', null, 'visita', 'Estrada da Pena', '');
    perform public.archive_trip(sintra, true);
  end if;
end $$;

commit;

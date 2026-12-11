-- Ejecutar con las 100 cuentas de prueba ya confirmadas en Supabase Auth.
-- Cada bloque de diez viajeros comparte un viaje. Al repetir la carga se
-- conservan los cambios que hayan hecho en la aplicación.
begin;

do $$
declare
  cuentas uuid[];
  grupo uuid[];
  ciudades text[] := array[
    'Lisboa', 'Sevilla', 'Granada', 'Oporto', 'Valencia',
    'Bilbao', 'Córdoba', 'Salamanca', 'Barcelona', 'Madrid'
  ];
  visitas text[] := array[
    'Paseo por Alfama', 'Real Alcázar', 'Mirador de San Nicolás',
    'Paseo por la Ribeira', 'Mercado Central', 'Museo Guggenheim',
    'Mezquita-Catedral', 'Plaza Mayor', 'Parc Güell', 'Museo del Prado'
  ];
  viaje uuid;
  llegada date;
  reparto jsonb;
  parte_alojamiento integer;
begin
  select array_agg(u.id order by n) into cuentas
  from generate_series(1, 100) as serie(n)
  join auth.users u on lower(u.email) = 'viajero' || lpad(n::text, 3, '0') || '@example.test'
    and u.email_confirmed_at is not null;
  if cardinality(cuentas) is distinct from 100 then
    raise exception 'Se necesitan las 100 cuentas confirmadas, desde viajero001@example.test hasta viajero100@example.test.';
  end if;

  for g in 1..cardinality(ciudades) loop
    viaje := ('c1ed1000-2026-4d10-8000-' || lpad(g::text, 12, '0'))::uuid;
    grupo := cuentas[(g - 1) * 10 + 1 : g * 10];
    llegada := date '2027-05-01' + (g - 1) * 4;
    insert into public.trips(id, title, destination, start_date, end_date, description)
    values (viaje, 'Escapada a ' || ciudades[g] || ' · Prueba', ciudades[g],
      llegada, llegada + 2, 'Fin de semana compartido entre diez viajeros de prueba.')
    on conflict (id) do nothing;
    if not found then
      if not exists (select 1 from public.trip_members where trip_id = viaje
          and user_id = grupo[1] and role = 'owner') then
        raise exception 'El identificador del viaje de prueba % ya está en uso por otra cuenta.', viaje;
      end if;
      continue;
    end if;

    insert into public.trip_members(trip_id, user_id, role)
    select viaje, cuenta,
      (case when posicion = 1 then 'owner' when posicion <= 5 then 'editor' else 'reader' end)::public.trip_role
    from unnest(grupo) with ordinality as integrantes(cuenta, posicion);

    perform set_config('request.jwt.claim.sub', grupo[1]::text, true);
    perform public.save_activity(viaje, null, 'Llegada y reparto de habitaciones', llegada,
      '16:00', '17:00', 'alojamiento', 'Recepción del alojamiento', '');
    parte_alojamiento := 5000 + 10 * g;
    select jsonb_agg(jsonb_build_object('user_id', cuenta, 'amount_cents', parte_alojamiento)
      order by posicion) into reparto
    from unnest(grupo) with ordinality as integrantes(cuenta, posicion);
    perform public.save_expense(viaje, null, 'Alojamiento del grupo', parte_alojamiento * 10,
      llegada, 'alojamiento', grupo[1], reparto);

    perform set_config('request.jwt.claim.sub', grupo[2]::text, true);
    perform public.save_activity(viaje, null, visitas[g], llegada + 1,
      '10:00', '12:00', 'visita', ciudades[g], 'Nos vemos en la entrada a las 10:00.');
    perform public.save_expense(viaje, null, 'Billetes de autobús', 2400, llegada,
      'transporte', grupo[2], jsonb_build_array(
        jsonb_build_object('user_id', grupo[2], 'amount_cents', 600),
        jsonb_build_object('user_id', grupo[4], 'amount_cents', 600),
        jsonb_build_object('user_id', grupo[7], 'amount_cents', 600),
        jsonb_build_object('user_id', grupo[9], 'amount_cents', 600)));

    perform set_config('request.jwt.claim.sub', grupo[3]::text, true);
    perform public.save_expense(viaje, null, 'Merienda después de la visita', 3001, llegada + 1,
      'comida', grupo[6], jsonb_build_array(
        jsonb_build_object('user_id', grupo[3], 'amount_cents', 1001),
        jsonb_build_object('user_id', grupo[6], 'amount_cents', 1000),
        jsonb_build_object('user_id', grupo[8], 'amount_cents', 1000)));
  end loop;

  viaje := 'c1ed1000-2026-4d10-8000-000000000011';
  insert into public.trips(id, title, destination, start_date, end_date, description)
  values (viaje, 'Fin de semana en Segovia · Privado', 'Segovia',
    '2027-07-02', '2027-07-04', 'Viaje individual del viajero 001.')
  on conflict (id) do nothing;
  if found then
    insert into public.trip_members(trip_id, user_id, role) values (viaje, cuentas[1], 'owner');
  elsif not exists (select 1 from public.trip_members where trip_id = viaje
      and user_id = cuentas[1] and role = 'owner') then
    raise exception 'El identificador del viaje privado de prueba ya está en uso por otra cuenta.';
  end if;
end $$;

commit;

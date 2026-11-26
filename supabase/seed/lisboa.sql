-- Run with the SQL Editor after creating the four confirmed demo accounts.
-- The sample is idempotent on a dedicated demo database.
begin;
do $$
declare
  lucia uuid;
  ana uuid;
  marcos uuid;
  visitante uuid;
  lisboa uuid;
  roma uuid;
begin
  select id into lucia from auth.users where lower(email) = 'lucia@example.com' and email_confirmed_at is not null;
  select id into ana from auth.users where lower(email) = 'ana@example.com' and email_confirmed_at is not null;
  select id into marcos from auth.users where lower(email) = 'marcos@example.com' and email_confirmed_at is not null;
  select id into visitante from auth.users where lower(email) = 'visitante@example.com' and email_confirmed_at is not null;
  if lucia is null or ana is null or marcos is null or visitante is null then
    raise exception 'Crea las cuatro cuentas de demostración confirmadas antes de ejecutar el seed.';
  end if;
  update public.profiles set display_name = case id when lucia then 'Lucía' when ana then 'Ana'
    when marcos then 'Marcos' else 'Visitante' end where id in (lucia, ana, marcos, visitante);

  if exists (select 1 from public.trips t join public.trip_members m on m.trip_id = t.id
    where m.user_id = lucia and m.role = 'owner' and t.title = 'Escapada a Lisboa · Ejemplo') then
    return;
  end if;

  perform set_config('request.jwt.claim.sub', lucia::text, true);
  lisboa := public.save_trip(null, 'Escapada a Lisboa · Ejemplo', 'Lisboa', '2030-04-03', '2030-04-05', 'Datos de demostración.');
  roma := public.save_trip(null, 'Roma · Viaje privado', 'Roma', '2030-05-01', '2030-05-04', '');
  insert into public.trip_members(trip_id, user_id, role) values (lisboa, ana, 'editor'), (lisboa, marcos, 'reader');

  perform set_config('request.jwt.claim.sub', ana::text, true);
  perform public.save_activity(lisboa, null, 'Visita a Belém', '2030-04-03', '10:00', '11:30', 'visita', 'Belém', '');
  perform public.save_expense(lisboa, null, 'Alojamiento', 12000, '2030-04-03', 'alojamiento', ana,
    jsonb_build_array(jsonb_build_object('user_id', ana, 'amount_cents', 4000),
      jsonb_build_object('user_id', marcos, 'amount_cents', 4000), jsonb_build_object('user_id', lucia, 'amount_cents', 4000)));

  perform set_config('request.jwt.claim.sub', lucia::text, true);
  perform public.save_expense(lisboa, null, 'Transporte', 3000, '2030-04-03', 'transporte', marcos,
    jsonb_build_array(jsonb_build_object('user_id', marcos, 'amount_cents', 1500),
      jsonb_build_object('user_id', lucia, 'amount_cents', 1500)));
end $$;
commit;

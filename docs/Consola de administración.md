# Consola de administración

En **Mis viajes → Mi cuenta → Administración**, una cuenta con acceso de superadministrador puede consultar las cifras generales, buscar usuarios y viajes, bloquear o desbloquear el inicio de sesión, conceder o revocar acceso de superadmin y archivar o reactivar viajes. El resumen muestra las últimas acciones administrativas registradas, su autor y su destinatario.

## Activación en otro proyecto

1. Aplica la migración `202612110002_superadmin.sql` después de las migraciones anteriores.
2. Desde el SQL Editor de Supabase, asigna el acceso inicial a una cuenta confirmada de tu proyecto. Sustituye el correo por el de esa cuenta.

```sql
insert into private.superadmins (user_id)
select id from auth.users
where lower(email) = lower('admin@ejemplo.com')
  and email_confirmed_at is not null
on conflict do nothing;
```

3. Despliega la función server-side con `supabase functions deploy admin-accounts --remote=TU_PROYECTO`. Supabase proporciona las credenciales de servidor a la función. Flutter usa la configuración pública habitual.
4. Recarga la app e inicia sesión con la cuenta autorizada. Prueba también con una cuenta normal para verificar que el menú y la API administrativa requieren autorización.

## Acceso y acciones

- El rol global se comprueba en Supabase con la cuenta y la sesión activas. La asignación inicial se hace desde SQL y la consola permite gestionar las demás.
- El bloqueo afecta a los nuevos inicios de sesión. Una sesión de usuario ya abierta puede conservar su acceso hasta que expire su token. [Comportamiento de Supabase Auth](https://supabase.com/docs/guides/auth/managing-user-data#removing-account-access)
- La consola permite gestionar el estado de los viajes. La agenda, los gastos y los archivos privados siguen usando los permisos de cada viaje.

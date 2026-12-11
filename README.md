# ViajeTogether

Aplicación Flutter para organizar viajes en grupo, compartir la agenda en directo, repartir gastos y guardar documentos privados.

## Instalación

1. Instala Flutter **3.50.1** con Dart **3.14.0**, versiones usadas en el desarrollo. Para Android utiliza un SDK y un emulador o teléfono. Para iOS necesitas macOS, Xcode y un simulador o teléfono.
2. Crea un proyecto de Supabase para la demo. En **Authentication → URL Configuration**, añade `viajeencomun://auth/callback` a las URL de redirección. Mantén habilitado el proveedor de correo y sigue los pasos de [Resend para los correos de autenticación](#resend-para-los-correos-de-autenticación).
3. Ejecuta las [migraciones de Supabase](supabase/migrations) en orden de fecha en el SQL Editor de un proyecto nuevo. Si ya usas Supabase CLI vinculada a tu proyecto, también puedes aplicarlas con `supabase db push`. Comprueba que Realtime está habilitado.
4. Copia la URL del proyecto y la clave **publicable** del diálogo Connect. En la raíz, ejecuta estos comandos sustituyendo los valores de ejemplo.

```powershell
flutter pub get
flutter devices
flutter run -d <DISPOSITIVO> --dart-define="SUPABASE_URL=https://TU_PROYECTO.supabase.co" --dart-define="SUPABASE_KEY=TU_CLAVE_PUBLICABLE"
```

Abre la misma app en el dispositivo o emulador que recibirá el enlace de recuperación. Las claves de servicio y las contraseñas quedan fuera del código fuente.

## Resend para los correos de autenticación

Supabase Auth genera los enlaces de confirmación, recuperación y cambio de correo. Al activar el SMTP personalizado, Resend entrega esos mensajes, incluidos los que se solicitan con **Reenviar enlace**.

1. Verifica tu dominio en Resend y crea una clave con permiso de envío. Desactiva el seguimiento de clics para evitar que Resend reescriba los enlaces de autenticación. [Guía de SMTP de Supabase](https://supabase.com/docs/guides/auth/auth-smtp)
2. En Supabase, abre **Authentication → Email → SMTP Settings** y activa **Enable custom SMTP**. Guarda los siguientes valores. [Guía oficial de Resend para Supabase](https://resend.com/docs/send-with-supabase-smtp)

   | Campo | Valor |
   | --- | --- |
   | Sender email | Una dirección de tu dominio verificado, por ejemplo `no-reply@correo.tudominio.es` |
   | Sender name | `ViajeTogether` |
   | Host | `smtp.resend.com` |
   | Port | `465` |
   | Username | `resend` |
   | Password | Tu clave de API de Resend |

3. En **Authentication → Sign In / Providers → Email**, comprueba que **Confirm email** esté activado para probar el registro y reenvío. Guarda la clave de Resend solo en la configuración SMTP de Supabase.
4. Registra una cuenta con un buzón de prueba al que tengas acceso. Antes de confirmarla, usa **Reenviar enlace** cuando haya pasado el intervalo de reenvío de Supabase. Comprueba en **Emails** de Resend que se entregaron los mensajes, abre el último enlace en el mismo navegador o dispositivo y verifica que puedes iniciar sesión. Repite la comprobación con **Recuperar contraseña**.

## Publicar en GitHub Pages

1. Sube el repositorio a GitHub con `main` como rama principal.
2. En **Settings → Secrets and variables → Actions → Variables**, crea las variables de repositorio `SUPABASE_URL` con la URL del proyecto y `SUPABASE_KEY` con su clave publicable (`sb_publishable_…`). Usa la clave publicable porque se incorpora al código que descarga el navegador.
3. En **Settings → Pages**, selecciona **GitHub Actions** como origen. En **Actions**, ejecuta **Publicar en GitHub Pages** desde `main`. El enlace aparecerá al finalizar. Los cambios que subas a `main` activarán el despliegue.
4. En Supabase, abre **Authentication → URL Configuration** y añade el enlace publicado con la barra final en **Redirect URLs**. Usa el mismo enlace en **Site URL** si es la URL principal de tu entorno de pruebas.

Si dejas las dos variables sin configurar, GitHub Pages publica la vista de demostración de Lisboa con datos de ejemplo y acceso de lectura. Cuando configures ambas variables, ejecuta de nuevo el flujo para publicar la versión con inicio de sesión.

## Cuentas y datos de demostración

En **Authentication → Users**, crea cuatro usuarios confirmados en el proyecto de prueba. Elige una contraseña de demo que no utilices en otros servicios.

| Correo | Uso |
|---|---|
| `lucia@example.com` | Propietaria de Lisboa y del viaje privado a Roma |
| `ana@example.com` | Editora del viaje compartido |
| `marcos@example.com` | Lector incluido en el reparto |
| `visitante@example.com` | Cuenta ajena a los viajes |

Ejecuta [el seed](supabase/seed/lisboa.sql) en el SQL Editor. El ejemplo precargado usa «Escapada a Lisboa · Ejemplo» para dejar disponible el nombre «Escapada a Lisboa» durante la demostración. Como Lucía, abre el viaje de ejemplo y sube [billete.png](supabase/seed/billete.png) desde **Documentos**. Esto crea el archivo y sus metadatos siguiendo el flujo normal de la app.

### Cargar la demo en la cuenta de Alex

1. Comprueba en **Authentication → Users** que `alexibyd@gmail.com` tenga una cuenta confirmada en el proyecto de Supabase que usa la web publicada.
2. Ejecuta [demo_alex.sql](supabase/seed/demo_alex.sql) en el **SQL Editor** de ese proyecto. Carga Lisboa con agenda, gastos e invitación de ejemplo, y Sintra en **Archivados**. Alex figura como propietario y único miembro, así que los gastos suman 150 € y el saldo es cero. El perfil actual se conserva. Volver a ejecutar el script no duplica los viajes ni sobrescribe sus cambios.
3. Entra en la web con esa cuenta y abre **Mis viajes**. Para añadir el documento privado, abre Lisboa y sube [billete.png](supabase/seed/billete.png) desde **Documentos**. El viaje y el archivo quedan disponibles en cualquier dispositivo donde se inicie sesión con esa cuenta.

## Modelo y permisos

La [guía de la consola de administración](docs/Consola%20de%20administraci%C3%B3n.md) explica cómo habilitar el acceso de superadmin y probarlo.

- `profiles` enlaza con Auth. Un usuario puede actualizar su nombre y consultar los perfiles de compañeros del mismo viaje.
- `trips` tiene miembros, invitaciones, actividades, gastos y documentos. `trip_members` identifica al usuario y su rol con una clave compuesta. Las actividades, gastos y documentos referencian a ese miembro para conservar la autoría.
- `expense_splits` referencia al gasto y a un miembro del mismo viaje. El pagador también debe ser miembro. Los repartos mantienen su orden y se guardan en céntimos enteros. Los lectores pueden aparecer en los repartos.
- Si se pierde la respuesta al crear un gasto, el formulario reutiliza el identificador de la solicitud y Supabase devuelve el gasto anterior. Si el formulario cambió entre intentos, avisa para revisar el gasto ya guardado. En proyectos existentes, aplica [la migración de reintentos de gastos](supabase/migrations/202612110001_expense_creation_requests.sql) antes de actualizar la app.
- RLS limita la lectura al grupo del viaje. Las escrituras del dominio pasan por funciones PostgreSQL con comprobaciones de rol, autor y archivado. El propietario puede modificar cualquier elemento y gestionar el viaje. El editor solo puede modificar o borrar lo que ha creado. El lector puede consultar.
- El bloqueo de la fila del viaje coordina escrituras con archivado, cambios de fechas y cambios de rol. Las altas de viajes, la aceptación y los repartos son transacciones. Las invitaciones guardan el hash del código, caducan a los siete días y su aceptación repetida devuelve la misma membresía. Los códigos nuevos se muestran en cuatro grupos y permiten distinguir un código inválido de una invitación para otra cuenta. Los códigos de seis dígitos ya emitidos siguen siendo válidos según su estado original y mantienen un aviso genérico cuando el correo o el código no coinciden.
- El bucket privado comprueba pertenencia al viaje. El documento se registra después de confirmar que existe el objeto en Storage. La app reintenta con la misma ruta, intenta limpiar al cancelar y, al deslizar hacia abajo en Documentos, busca archivos abandonados con más de una hora. Para abrir un documento se genera una URL firmada válida durante 60 segundos.
- La agenda usa un canal privado por viaje. Los cambios emiten un aviso sin contenido y los clientes vuelven a consultar bajo RLS. La app también recarga al recuperar la suscripción, al regresar del segundo plano y al volver a la pestaña. [Supabase Realtime Broadcast](https://supabase.com/docs/guides/realtime/broadcast)

## Portada del viaje

En **Crear viaje**, puedes añadir una portada JPG, PNG o WebP de hasta 5 MB. El propietario puede añadirla, cambiarla o quitarla desde **Gestionar viaje → Editar viaje**. El cambio se muestra al guardar, en **Mis viajes** y en la cabecera del viaje. El archivo se guarda en un bucket privado al que pueden acceder los miembros del viaje.

Si tu proyecto de Supabase ya está en uso, aplica las migraciones pendientes en orden de fecha, incluidas [la de portadas](supabase/migrations/202612050001_trip_covers.sql) y [la de edición de portadas](supabase/migrations/202612100002_update_trip_cover.sql).

## Liquidación de deudas

Para mostrar un pago ficticio con Stripe Checkout, sigue la [guía de la demo académica](docs/Stripe%20-%20Demo%20acad%C3%A9mica.md).

En **Gastos → Ver balance → Quién paga a quién**, cada persona puede registrar un pago total o parcial de su deuda. El destinatario confirma que ha recibido el dinero. El saldo pendiente baja solo tras la confirmación. El historial conserva los pagos confirmados, rechazados y cancelados. Cualquier miembro, incluido un lector, puede intervenir como pagador o destinatario de sus propios pagos.

En un proyecto que ya estaba en uso, aplica [la migración de liquidación](supabase/migrations/202612030001_trip_settlements.sql) antes de publicar la nueva versión de la web. Supabase serializa las confirmaciones con el mismo bloqueo del viaje que usan las escrituras de gastos y vuelve a calcular cuánto se debe en el momento de confirmar. Si el primer pago deja un saldo insuficiente, el segundo sigue pendiente y el destinatario puede rechazarlo.

## Pruebas

```powershell
flutter analyze
flutter test
```

Las pruebas de Dart cubren reparto, validación y saldo de Lisboa. Las pruebas de widgets simulan el teclado y comprueban un formulario en 360 × 640 y 800 × 900.

Para ejecutar la prueba de integración en el proyecto de demostración, crea las cuatro cuentas con la misma contraseña de prueba. Usa variables de entorno en una consola privada y ciérrala al terminar.

```powershell
$env:SUPABASE_URL = 'https://TU_PROYECTO.supabase.co'
$env:SUPABASE_KEY = 'TU_CLAVE_PUBLICABLE'
$env:DEMO_PASSWORD = 'CONTRASEÑA_DE_LAS_CUATRO_CUENTAS'
flutter test test/integration/supabase_test.dart
```

Cada ejecución crea un viaje de prueba archivado al finalizar. La prueba sin variables se omite. Comprueba aceptación doble, correo equivocado, aviso de agenda, permisos directos, persistencia de gastos y saldos, rechazo de importes inválidos, privacidad de archivos y bloqueo por cambio de rol o archivado. También comprueba la confirmación de pagos parciales, los reintentos y dos confirmaciones simultáneas que excederían la deuda.

## Demostración con dos sesiones

1. Abre Lucía en un dispositivo y Ana en otro. Lucía crea «Escapada a Lisboa» y genera una invitación de editora. Si pruebas primero el código con Marcos, la app indica que la invitación pertenece a otra cuenta y Ana aún puede aceptarla. Pega el mismo código en dos sesiones de Ana para comprobar que aparece una sola vez en Miembros.
2. Lucía deja la agenda abierta. Ana añade una visita y cambia la hora. Lucía debe ver los cambios sin pulsar recargar. Desconecta una sesión y modifica la actividad desde la otra. Al recuperar la conexión, comprueba que aparece el cambio y se confirma que la agenda está actualizada.
3. Consulta el balance del viaje precargado. El total es **150,00 €** y los saldos de Ana, Marcos y Lucía son **+80,00 €**, **−25,00 €** y **−55,00 €**. En el viaje nuevo añade a Marcos como lector y reparte 10 € entre los tres. Deben guardarse 3,34 €, 3,33 € y 3,33 € en el orden elegido. Un reparto personalizado de 19,99 € para un total de 20 € debe fallar.
4. Abre el billete desde una sesión del viaje. La prueba de integración usa la misma ruta con la cuenta ajena y espera que Storage rechace la descarga.
5. Deja abierto el formulario de una actividad en Ana y archiva el viaje desde Lucía. El intento de guardar debe fallar. Comprueba que todavía se puede leer la agenda y que Lucía puede reactivar el viaje.

Para demostrar la liquidación, registra un pago de 10 € de Marcos a Ana en el viaje precargado. Antes de confirmarlo, Marcos sigue debiendo 25 €. Cuando Ana confirma, quedan 15 € pendientes y el pago aparece como confirmado en el historial.

## Vista previa en Chrome

Para recorrer las pantallas de Flutter con los datos de Lisboa sin configurar una cuenta, desde la raíz ejecuta:

```powershell
flutter run -d chrome --web-hostname 127.0.0.1 --web-port 7357 -t tool/preview.dart
```

Abre **Explorar viaje** para ver la agenda de Lisboa, consultar gastos y el balance, abrir el billete de ejemplo y revisar miembros e invitaciones. En **Archivados** encontrarás el viaje de Sintra. En el menú **Mi cuenta** puedes abrir **Mi perfil** y **Demo de acceso** para probar el registro, el reenvío de confirmación y la recuperación de contraseña. Los datos del viaje son de solo lectura y los correos se simulan.

### Conectar la versión de Chrome a Supabase

En Authentication → URL Configuration añade `http://127.0.0.1:7358/` a Redirect URLs para confirmar el correo y recuperar la contraseña desde Chrome. Arranca con la URL y la clave publicable de tu proyecto:

```powershell
flutter run -d web-server --web-hostname 127.0.0.1 --web-port 7358 --dart-define="SUPABASE_URL=https://TU_PROYECTO.supabase.co" --dart-define="SUPABASE_KEY=TU_CLAVE_PUBLICABLE"
```

Abre la dirección en tu Chrome habitual. Usa el mismo perfil de Chrome para pedir y abrir el enlace. Si en la app aparece que el correo sigue sin confirmar, usa el botón de reenvío para pedir un enlace con la dirección actual.

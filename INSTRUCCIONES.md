# Instrucciones para Codex: Viaje en Comun

## Objetivo

Implementa desde cero una aplicacion movil completa llamada **Viaje en Comun**, siguiendo el enunciado proporcionado en `Enunciado.txt`.

Trabaja en este directorio como raiz del proyecto. El proyecto puede empezar sin codigo existente y debe quedar preparado para desarrollo, demostracion y entrega.

## Stack obligatorio

- Flutter para la aplicacion movil.
- Supabase para Auth, PostgreSQL, Storage y Realtime.
- Migraciones SQL versionadas para crear el proyecto desde cero.
- RLS en todas las tablas expuestas.
- Politicas de Storage para archivos privados.
- Claves publicables solo en Flutter; nunca service role keys ni secretos.

No sustituyas Supabase ni implementes una API propia que omita RLS.

## Alcance funcional

Implementa los siguientes flujos completos, con estados de carga, vacio, error y recuperacion:

1. Registro, inicio y cierre de sesion, recuperacion de cuenta y perfil visible.
2. Creacion y gestion de viajes con titulo, destino, fechas, descripcion y archivo.
3. Mis viajes ordenados por fecha de inicio y consulta de viajes archivados.
4. Invitaciones por correo con rol editor o lector, caducidad de siete dias, revocacion y uso unico.
5. Agenda compartida por dias y horas, con categorias y filtros.
6. Gastos con pagador, participantes, partes iguales o importes personalizados.
7. Resumen de gastos y balances exactos al centimo.
8. Documentos privados PDF/JPEG/PNG de hasta 10 MB.
9. Archivado y reactivacion de viajes.

## Modelo y operaciones atomicas

Crea como minimo las tablas:

- `profiles`
- `trips`
- `trip_members`
- `trip_invitations`
- `activities`
- `expenses`
- `expense_splits`
- `trip_documents`

Incluye relaciones, claves ajenas, restricciones UNIQUE y comprobaciones necesarias. Como minimo:

- Un usuario no puede ser miembro dos veces del mismo viaje.
- Un usuario no puede aparecer dos veces en el reparto de un gasto.
- El pagador y los participantes deben ser miembros del viaje.
- Las fechas y horas deben cumplir las reglas del enunciado.
- Los importes se almacenan como centimos enteros.

Haz atomicos mediante RPC o funciones PostgreSQL:

- Creacion de un viaje con su propietario.
- Aceptacion de una invitacion y actualizacion de `used_at`.
- Creacion y actualizacion de un gasto con todos sus repartos.

Las funciones deben verificar la identidad y los permisos de la cuenta ejecutora. Crear o aceptar elementos de escritura sobre un viaje archivado debe fallar.

## Permisos por viaje

Implementa exactamente la matriz de permisos del enunciado:

| Accion | Propietario | Editor | Lector |
|---|---:|---:|---:|
| Consultar viaje, miembros y contenido | Si | Si | Si |
| Crear actividades, gastos y documentos | Si | Si | No |
| Editar/eliminar elementos propios | Si | Solo propios | No |
| Editar datos generales | Si | No | No |
| Crear/revocar invitaciones | Si | No | No |
| Cambiar rol de otro miembro | Si | No | No |
| Archivar/reactivar viaje | Si | No | No |

Un usuario lector puede aparecer en repartos. Supabase debe aplicar los permisos por RLS y tambien por las funciones RPC. Las consultas directas y las llamadas RPC deben rechazar accesos no autorizados.

## Reglas detalladas

### Viajes

- El formulario incluye titulo, destino, fecha de inicio, fecha de fin y descripcion opcional.
- Las fechas se muestran en formato espanol.
- Los viajes se ordenan por fecha de inicio.
- Al cambiar las fechas de un viaje, rechaza el cambio si deja actividades fuera del intervalo.
- Archivar conserva la lectura para los miembros.
- Reactivar solo puede hacerlo el propietario.

### Invitaciones

- Validan el correo de la cuenta que acepta.
- Caducan a los siete dias.
- Deben distinguirse caducada, revocada y perteneciente a otra cuenta.
- Dos dispositivos que acepten casi a la vez deben producir una sola membresia.
- Repetir una aceptacion valida devuelve el estado existente sin duplicar.
- Evita solicitudes duplicadas desde botones pulsados varias veces.

### Actividades

- Campos: titulo, fecha, hora de inicio, categoria, hora de fin opcional, direccion opcional y notas.
- Categorias: transporte, alojamiento, comida, visita y tiempo libre.
- Fecha dentro del viaje.
- Hora de fin posterior a inicio cuando se indique.
- Cada actividad pertenece a un solo dia.
- Mostrar agenda agrupada por dia y ordenada por hora.
- Incluir filtro por categoria y estado vacio.
- Actualizar con Supabase Realtime.
- Volver a consultar tras reconexion o al volver a la pantalla.

### Gastos

- Campos: concepto, importe positivo, fecha, categoria, pagador y participantes.
- El importe se representa internamente en centimos.
- Partes iguales:
  - Divide entre participantes.
  - Los centimos sobrantes se asignan de uno en uno siguiendo el orden seleccionado.
  - Ejemplo: 1000 centimos entre tres personas producen 334, 333 y 333 centimos.
- Partes personalizadas:
  - Permite introducir cada importe.
  - Solo guarda si la suma coincide exactamente con el total.
- Crea/actualiza el gasto y sus repartos atomicamente.
- Muestra detalle y filtros por categoria y pagador.
- Si falla una validacion no queda ningun registro parcial.

### Resumen y balances

Calcula:

- Gasto total.
- Importe pagado por cada miembro.
- Importe asignado a cada miembro.
- Saldo = pagado - asignado.
- Saldo positivo: la persona debe recibir.
- Saldo negativo: la persona debe aportar.
- Saldo cero: al dia.

La suma de todos los saldos debe ser exactamente cero. Extrae el calculo de saldo y reparto a una unidad independiente de la interfaz para poder probarla sin iniciar Flutter.

Ejemplo de referencia: 150 euros totales entre Ana, Marcos y Lucia producen +8000, -2500 y -5500 centimos respectivamente.

### Documentos

- Propietario/editores pueden subir PDF, JPEG y PNG de hasta 10 MB.
- El bucket de Storage debe ser privado.
- Solo miembros del viaje pueden abrir o descargar.
- Los permisos de eliminacion siguen la matriz de roles.
- Muestra progreso durante la subida.
- Solo hace visible el documento cuando el archivo y sus metadatos existen.
- Ante fallo, permite reintentar y elimina o limpia archivos/metadatos huérfanos sin dejar entradas invalidas.

## Interfaz Flutter

- Organiza el codigo por funcionalidades y separa servicios, modelos, estado y vistas.
- Usa una solucion de estado y navegacion clara y mantenible.
- Valida formularios y coloca el error junto al campo afectado.
- Muestra carga, lista vacia, error y recuperacion.
- Bloquea reenvios mientras una operacion sigue activa.
- Limpia los datos del usuario anterior al cerrar sesion.
- Muestra al usuario las acciones permitidas segun su rol, sin confiar solo en Flutter para aplicar permisos.
- Si la sesion caduca durante una operacion, explica el motivo y ofrece volver a identificarse.
- Muestra importes en formato espanol y utiliza etiquetas claras: «Debe aportar», «Debe recibir» y «Al dia».
- Comprueba visualmente al menos dos tamanos de pantalla y el uso con el teclado abierto.

## Realtime

Configura canales y suscripciones para actividades de los viajes abiertos. Cuando una actividad cambie, actualiza la agenda. Cuando se pierda y recupere la conexion, vuelve a cargar desde Supabase y refleja cambios ocurridos mientras estaba desconectado.

## Seguridad

- Activa RLS en todas las tablas expuestas.
- Las politicas deben basarse en pertenencia al viaje y rol.
- Configura politicas de Storage que comprueben pertenencia al viaje.
- Usa solo la clave publicable de Supabase en Flutter.
- No anadas claves de servicio al repositorio ni a la configuracion de la app.
- Verifica tambien permisos con usuarios reales desde SQL o pruebas de integracion.

## Migraciones y datos de demostracion

Entrega migraciones que permitan levantar el proyecto desde cero. Prepara datos de demostracion con:

- Una cuenta propietaria que cree «Escapada a Lisboa».
- Una cuenta editora invitada.
- Una cuenta lectora.
- Al menos otro viaje privado al que no pertenezca la cuenta ajena.
- Actividades, gastos, repartos y documentos de ejemplo.

## Pruebas obligatorias

A la minima, prueba:

- Reparto de un gasto de 1000 centimos entre tres personas.
- Reparto y persistencia del ejemplo de Lisboa.
- Rechazo de un reparto de 1999 centimos para un gasto de 2000 centimos.
- Cálculo de saldos y suma total cero.
- Escritura rechazada por un usuario sin permisos.
- Acceso privado rechazado a un documento por una cuenta ajena al viaje.
- Repeticion concurrente de aceptacion de una invitacion.
- Creacion o cambio bloqueado cuando el viaje esta archivado.

Las pruebas pueden ser unitarias, de integracion o una combinacion reproducible con pasos documentados.

## README obligatorio

El README debe explicar:

- Requisitos y versiones.
- Creacion y configuracion del proyecto Supabase.
- Configuracion de URL y clave publicable en Flutter.
- Ejecucion de migraciones.
- Preparacion de cuentas y datos de demostracion.
- Arranque de la aplicacion.
- Ejecucion de pruebas.
- Esquema breve del modelo.
- Decisiones de permisos, RLS, transacciones y Realtime.
- Pasos reproducibles de demostracion con dos sesiones.

## Criterios de aceptación

La implementacion debe cumplir como minimo:

1. Lucia crea «Escapada a Lisboa» y queda como propietaria.
2. Marcos introduce el codigo emitido para Ana y recibe rechazo; la invitacion sigue disponible para Ana.
3. Ana acepta desde dos dispositivos casi simultaneamente y solo existe una membresia.
4. Una editora añade una actividad y aparece en Realtime en otra sesion.
5. Un lector intenta modificar directamente una actividad y Supabase rechaza la operacion.
6. Un gasto de 1000 centimos entre tres personas guarda 334, 333 y 333 centimos segun el orden seleccionado.
7. Un reparto de 1999 centimos para un gasto de 2000 centimos falla sin dejar registros parciales.
8. Los gastos de demostracion producen un total de 150 euros y saldos +80 euros, -25 euros y -55 euros.
9. Una cuenta ajena no puede descargar un documento aunque conozca su ruta.
10. Lucía archiva el viaje mientras Ana tiene abierto un formulario y Ana recibe el error al intentar guardar.

## Flujo de trabajo solicitado

1. Inspecciona el enunciado y el estado actual del directorio.
2. Si no existe proyecto Flutter, crealo con una estructura mantenible.
3. Añade primero el esquema PostgreSQL y las migraciones.
4. Implementa las funciones/RPC y las politicas RLS.
5. Conecta Flutter a Supabase.
6. Implementa los flujos funcionales.
7. Anade pruebas para la logica de reparto, balances, permisos y documentos.
8. Crea datos de demostracion y documentacion.
9. Ejecuta las verificaciones disponibles y corrige todos los errores.

## Forma de entrega

Entrega al menos:

- Repositorio Flutter funcional.
- Migraciones SQL completas.
- Configuracion de demostracion sin secretos.
- README de instalacion.
- Datos de demostracion.
- Pruebas reproducibles.
- Indicación clara de qué ampliaciones se implementaron, si alguna.

Haz cambios precisos, mantenibles y funcionales de extremo a extremo. Antes de finalizar, describe brevemente qué archivos y reglas se añadieron y qué verificaciones ejecutaste.

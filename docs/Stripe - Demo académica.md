# Demo académica de Stripe

En **Gastos → Ver balance**, el icono de tarjeta abre un Checkout alojado por Stripe para un pago ficticio de **1,00 €**. La pantalla consulta la sesión de Stripe y muestra si el pago se confirmó. La demo vive fuera de la liquidación entre viajeros y no escribe en el balance.

## Preparación

1. Abre o crea un [sandbox de Stripe](https://dashboard.stripe.com/sandboxes).
2. En Supabase, abre **Edge Functions → Secrets**. Configura `STRIPE_DEMO_SECRET_KEY` con la clave secreta del sandbox (`sk_test_` o una clave restringida `rk_test_` con permisos de lectura y escritura de Checkout Sessions). Configura `STRIPE_DEMO_RETURN_URL` con la URL HTTPS de la app, por ejemplo `https://alexibyd-source.github.io/Proyecto2/`. Guarda la clave solo en los [secretos de Edge Functions](https://supabase.com/docs/guides/functions/secrets).
3. Desde la carpeta Flutter que contiene `supabase/config.toml`, despliega la función con `supabase functions deploy stripe-demo --project-ref TU_PROYECTO`. La función comprueba el token de Supabase Auth y acepta únicamente claves de prueba. Checkout se abre en el navegador, así que Flutter no requiere una clave de Stripe.
4. Ejecuta el workflow **Publicar en GitHub Pages** tras desplegar la función. La web conectada a Supabase incluye la demo por defecto. Usa la variable de repositorio `STRIPE_DEMO_ENABLED` con valor `false` para ocultarla en un despliegue. Para probarla desde la carpeta Flutter de la entrega, ejecuta:

```powershell
flutter run -d chrome --dart-define-from-file=../.env --dart-define=STRIPE_DEMO_ENABLED=true
```

## Comprobación

1. Inicia sesión en ViajeTogether y abre el balance de un viaje.
2. Abre **Demo de Stripe**, prepara el pago y pulsa **Abrir Stripe Checkout**.
3. Usa `4242 4242 4242 4242`, una fecha futura y un CVC de tres cifras. Vuelve a la pantalla original y pulsa **Comprobar pago**. Debe aparecer «Stripe ha confirmado el pago de prueba». [Tarjetas de prueba de Stripe](https://docs.stripe.com/testing)
4. Repite con `4000 0000 0000 0002` para probar un rechazo. La pantalla original debe seguir mostrando el pago sin confirmar. Comprueba en ambos casos que el saldo del viaje conserva sus importes.

El servidor lee el estado directamente de Stripe y solo lo muestra a la cuenta que creó la sesión. La redirección de Checkout sirve para volver a la app. Para esta demostración de solo lectura no hay entrega de producto ni cambios de saldo que dependan de un webhook.

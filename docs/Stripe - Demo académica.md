# Demo académica de Stripe

En **Gastos → Ver balance**, la sección **Demo de Stripe** permite hacer un pago ficticio de **1,00 €**. En la web, el formulario de Stripe aparece dentro del balance. En la app móvil, se abre Checkout en el navegador. La demo consulta el estado de la sesión y nunca altera las deudas del viaje.

## Preparación

1. Abre o crea un [sandbox de Stripe](https://dashboard.stripe.com/sandboxes).
2. En Supabase, abre **Edge Functions → Secrets**. Configura `STRIPE_DEMO_SECRET_KEY` con la clave secreta del sandbox, `STRIPE_DEMO_PUBLISHABLE_KEY` con la clave publicable `pk_test_` del mismo sandbox y `STRIPE_DEMO_RETURN_URL` con la URL HTTPS de la app. Guarda la clave secreta solo en los [secretos de Edge Functions](https://supabase.com/docs/guides/functions/secrets).
3. Desde la carpeta Flutter que contiene `supabase/config.toml`, despliega la función con `supabase functions deploy stripe-demo --remote=TU_PROYECTO`. La función comprueba el token de Supabase Auth y acepta únicamente claves de prueba.
4. Ejecuta el workflow **Publicar en GitHub Pages** tras desplegar la función. La web conectada a Supabase incluye la demo por defecto. Usa la variable de repositorio `STRIPE_DEMO_ENABLED` con valor `false` para ocultarla en un despliegue. Para probarla desde la carpeta Flutter de la entrega, ejecuta:

```powershell
flutter run -d chrome --dart-define-from-file=../.env --dart-define=STRIPE_DEMO_ENABLED=true
```

## Comprobación

1. Inicia sesión en ViajeTogether y abre el balance de un viaje.
2. En **Demo de Stripe**, pulsa **Preparar pago de prueba**. En la web se muestra el formulario en el balance. En la app móvil, pulsa **Abrir Stripe Checkout**.
3. Usa `4242 4242 4242 4242`, una fecha futura y un CVC de tres cifras. La web comprueba el pago al completarlo. Si vuelves desde el navegador en la app móvil, pulsa **Comprobar pago**. Debe aparecer «Stripe ha confirmado el pago de prueba». [Tarjetas de prueba de Stripe](https://docs.stripe.com/testing)
4. Repite con `4000 0000 0000 0002` para probar un rechazo. La pantalla original debe seguir mostrando el pago sin confirmar. Comprueba en ambos casos que el saldo del viaje conserva sus importes.

El servidor lee el estado directamente de Stripe y solo lo muestra a la cuenta que creó la sesión. La redirección de Checkout sirve para volver a la app. Para esta demostración de solo lectura no hay entrega de producto ni cambios de saldo que dependan de un webhook.

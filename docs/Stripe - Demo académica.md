# Demo académica de Stripe

En **Gastos → Ver balance → Quién paga a quién**, la persona que debe dinero puede pulsar **Pagar … con Stripe (prueba)**. Supabase calcula el importe pendiente para el destinatario seleccionado. En la web, el formulario aparece en la misma tarjeta del balance. En la app móvil se abre Checkout en el navegador. El pago es ficticio y no altera las deudas.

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
2. Desde la cuenta que tiene una deuda, pulsa **Pagar … con Stripe (prueba)** en la propuesta correspondiente. Comprueba que, por ejemplo, una deuda de **100 €** abre Checkout con **100 €**. En la app móvil, pulsa **Abrir Stripe Checkout**.
3. Usa `4242 4242 4242 4242`, una fecha futura y un CVC de tres cifras. La web comprueba el pago al completarlo. Si vuelves desde el navegador en la app móvil, pulsa **Comprobar pago**. Debe aparecer «Stripe ha confirmado el pago de prueba». [Tarjetas de prueba de Stripe](https://docs.stripe.com/testing)
4. Repite con `4000 0000 0000 0002` para probar un rechazo. La pantalla original debe seguir mostrando el pago sin confirmar. Comprueba en ambos casos que el saldo del viaje conserva sus importes.

Stripe exige un mínimo de **0,50 €** para un pago con tarjeta en euros. El servidor lee el estado directamente de Stripe y solo lo muestra a la cuenta que creó la sesión. Para esta demostración no hay entrega de producto ni cambios de saldo que dependan de un webhook. [Límites de Stripe por moneda](https://docs.stripe.com/currencies#minimum-and-maximum-charge-amounts)

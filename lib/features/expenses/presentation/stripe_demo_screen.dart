import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/services/backend.dart';
import '../../../core/widgets/common.dart';

const stripeDemoEnabled = bool.fromEnvironment('STRIPE_DEMO_ENABLED');

class StripeDemoScreen extends StatefulWidget {
  const StripeDemoScreen({super.key, required this.backend});

  final Backend backend;

  @override
  State<StripeDemoScreen> createState() => _StripeDemoScreenState();
}

class _StripeDemoScreenState extends State<StripeDemoScreen> {
  var requestId = newOperationId();
  String? sessionId;
  Uri? checkoutUrl;
  String? message;
  bool busy = false;
  bool finished = false;

  Future<void> runRequest() async {
    if (busy) return;
    setState(() {
      busy = true;
      message = null;
    });
    final id = sessionId;
    try {
      final response = await widget.backend.client.functions.invoke(
        'stripe-demo',
        body: id == null
            ? {'action': 'create', 'requestId': requestId}
            : {'action': 'status', 'sessionId': id},
      );
      final data = response.data as Map<String, dynamic>;
      if (!mounted) return;
      if (id == null) {
        final url = Uri.parse(data['url'] as String);
        if (url.scheme != 'https' || url.host != 'checkout.stripe.com') {
          throw const FormatException('URL de Checkout inválida');
        }
        setState(() {
          checkoutUrl = url;
          sessionId = data['id'] as String;
        });
      } else {
        final status = data['status'];
        setState(() {
          finished = status == 'paid' || status == 'expired';
          message = switch (status) {
            'paid' => 'Stripe ha confirmado el pago de prueba.',
            'expired' => 'La sesión de pago de prueba ha caducado.',
            _ => 'Stripe todavía no ha confirmado el pago de prueba.',
          };
        });
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => message = 'No se pudo consultar la demo de Stripe. Reintenta en unos instantes.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> openCheckout() async {
    try {
      if (await launchUrl(checkoutUrl!, mode: LaunchMode.externalApplication)) {
        return;
      }
    } catch (_) {
      // Show the same message if the platform could not open Checkout.
    }
    if (mounted) setState(() => message = 'No se pudo abrir Stripe Checkout.');
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: const Masthead(back: true),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Text('Demo de Stripe', style: display(36)),
            const SizedBox(height: 12),
            const Text(
              'Pago ficticio de 1,00 €. El saldo del viaje sigue gestionándose en la liquidación.',
            ),
            const SizedBox(height: 8),
            const Text(
              'Usa la tarjeta de prueba 4242 4242 4242 4242, una fecha futura y un CVC de tres cifras.',
            ),
            const SizedBox(height: 20),
            if (busy) const LinearProgressIndicator(),
            if (message != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Semantics(liveRegion: true, child: Text(message!)),
              ),
            if (finished)
              JournalButton(
                onPressed: () => setState(() {
                  requestId = newOperationId();
                  sessionId = null;
                  checkoutUrl = null;
                  finished = false;
                  message = null;
                }),
                child: const Text('Nueva prueba'),
              )
            else ...[
              if (checkoutUrl != null) ...[
                JournalButton(
                  onPressed: busy ? null : openCheckout,
                  child: const Text('Abrir Stripe Checkout'),
                ),
                const SizedBox(height: 8),
              ],
              JournalButton(
                onPressed: busy ? null : runRequest,
                child: Text(
                  sessionId == null
                      ? 'Preparar pago de prueba'
                      : 'Comprobar pago',
                ),
              ),
            ],
          ],
        ),
      ),
    ),
  );
}

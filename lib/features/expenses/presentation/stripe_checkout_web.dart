import 'dart:js_interop';

import 'package:material_ui/material_ui.dart';
import 'package:web/web.dart' as web;

@JS('mountStripeDemo')
external JSFunction _mountStripeDemo(
  web.HTMLElement host,
  String publishableKey,
  String clientSecret,
  JSFunction onHeight,
  JSFunction onComplete,
  JSFunction onError,
);

Widget stripeCheckout({
  required String publishableKey,
  required String clientSecret,
  required VoidCallback onComplete,
}) => _StripeCheckout(
  publishableKey: publishableKey,
  clientSecret: clientSecret,
  onComplete: onComplete,
);

class _StripeCheckout extends StatefulWidget {
  const _StripeCheckout({
    required this.publishableKey,
    required this.clientSecret,
    required this.onComplete,
  });

  final String publishableKey;
  final String clientSecret;
  final VoidCallback onComplete;

  @override
  State<_StripeCheckout> createState() => _StripeCheckoutState();
}

class _StripeCheckoutState extends State<_StripeCheckout> {
  JSFunction? _unmount;
  double _height = 540;
  bool _failed = false;
  int _attempt = 0;

  void _reportError() {
    if (mounted) setState(() => _failed = true);
  }

  void _createElement(Object element) {
    _unmount?.callAsFunction();
    _unmount = null;
    try {
      _unmount = _mountStripeDemo(
        element as web.HTMLElement,
        widget.publishableKey,
        widget.clientSecret,
        ((double height) {
          if (mounted && height != _height) setState(() => _height = height);
        }).toJS,
        (() {
          if (mounted) widget.onComplete();
        }).toJS,
        _reportError.toJS,
      );
    } catch (_) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _reportError());
    }
  }

  @override
  void dispose() {
    _unmount?.callAsFunction();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_failed) {
      return Column(
        children: [
          const Text('No se pudo cargar el formulario de Stripe.'),
          TextButton(
            onPressed: () => setState(() {
              _failed = false;
              _attempt++;
            }),
            child: const Text('Volver a cargar el formulario'),
          ),
        ],
      );
    }
    return SizedBox(
      height: _height,
      child: HtmlElementView.fromTagName(
        key: ValueKey(_attempt),
        tagName: 'div',
        onElementCreated: _createElement,
      ),
    );
  }
}

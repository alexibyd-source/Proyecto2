import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/constants/branding.dart';
import '../core/services/backend.dart';
import '../core/widgets/journal.dart';
import '../core/widgets/travel_appearance.dart';
import '../features/auth/presentation/auth_screen.dart';
import '../features/trips/presentation/trips_screen.dart';

class TravelApp extends StatefulWidget {
  const TravelApp({super.key});
  @override
  State<TravelApp> createState() => _TravelAppState();
}

class _TravelAppState extends State<TravelApp> {
  final backend = Backend();
  late final StreamSubscription<AuthState> subscription;
  final messenger = GlobalKey<ScaffoldMessengerState>();
  String? user;
  bool recovery = false;
  String? authNotice;

  @override
  void initState() {
    super.initState();
    user = backend.client.auth.currentUser?.id;
    subscription = backend.client.auth.onAuthStateChange.listen(
      (change) {
        final next = change.session?.user.id;
        final recovering = change.event == AuthChangeEvent.passwordRecovery;
        if (next == user && !recovering) return;
        if (next != user) messenger.currentState?.clearSnackBars();
        setState(() {
          user = next;
          recovery = recovering;
        });
      },
      onError: (Object failure) {
        if (!mounted) return;
        final expired =
            user != null && backend.client.auth.currentSession == null;
        setState(() {
          authNotice = expired
              ? 'Tu sesión ha caducado. Vuelve a identificarte.'
              : errorText(failure);
          if (expired) {
            user = null;
            recovery = false;
          }
        });
        messenger.currentState?.showSnackBar(
          SnackBar(content: Text(authNotice!)),
        );
      },
    );
  }

  @override
  void dispose() {
    unawaited(subscription.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TravelAppearance(
    builder: (mode) => MaterialApp(
      key: ValueKey((user, recovery)),
      title: appName,
      debugShowCheckedModeBanner: false,
      locale: const Locale('es', 'ES'),
      supportedLocales: const [Locale('es', 'ES')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      scaffoldMessengerKey: messenger,
      theme: travelTheme(),
      darkTheme: travelTheme(Brightness.dark),
      themeMode: mode,
      home: user == null || recovery
          ? AuthScreen(
              backend: backend,
              recovery: recovery,
              notice: authNotice,
              onRecovered: () => setState(() {
                recovery = false;
                authNotice = null;
              }),
            )
          : TripsScreen(backend: backend),
    ),
  );
}

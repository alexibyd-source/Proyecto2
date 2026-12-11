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
  const TravelApp({super.key, this.backend = const Backend()});

  final Backend backend;
  @override
  State<TravelApp> createState() => _TravelAppState();
}

class _TravelAppState extends State<TravelApp> {
  late final StreamSubscription<AuthState> subscription;
  final messenger = GlobalKey<ScaffoldMessengerState>();
  String? user;
  bool recovery = false;
  String? authNotice;

  @override
  void initState() {
    super.initState();
    final auth = widget.backend.client.auth;
    user = auth.currentUser?.id;
    subscription = auth.onAuthStateChange.listen(
      (change) {
        final next = change.session?.user.id;
        final recovering = change.event == AuthChangeEvent.passwordRecovery;
        final notice = switch (change.signOutReason) {
          SignOutReason.sessionExpired => sessionExpiredMessage,
          SignOutReason.sessionMissing => sessionMissingMessage,
          _ => null,
        };
        if (next == user && !recovering && notice == null) return;
        if (next != user) messenger.currentState?.clearSnackBars();
        setState(() {
          user = next;
          recovery = recovering;
          authNotice = notice;
        });
      },
      onError: (Object failure) {
        if (!mounted) return;
        final lostSession = user != null && auth.currentSession == null;
        final notice = lostSession && !expiredSession(failure)
            ? sessionExpiredMessage
            : errorText(failure);
        if (lostSession || user == null || recovery) {
          if (lostSession) messenger.currentState?.clearSnackBars();
          setState(() {
            authNotice = notice;
            if (lostSession) {
              user = null;
              recovery = false;
            }
          });
          return;
        }
        messenger.currentState?.showSnackBar(SnackBar(content: Text(notice)));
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
              backend: widget.backend,
              recovery: recovery,
              notice: authNotice,
              onRecovered: () => setState(() {
                recovery = false;
                authNotice = null;
              }),
            )
          : TripsScreen(backend: widget.backend),
    ),
  );
}

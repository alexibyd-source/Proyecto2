import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:viaje_en_comun/app/app.dart';
import 'package:viaje_en_comun/core/services/backend.dart';
import 'package:viaje_en_comun/core/widgets/common.dart';
import 'package:viaje_en_comun/features/trips/presentation/trips_screen.dart';

void main() {
  testWidgets('La caducidad cierra las pantallas privadas y avisa al entrar', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final backend = _AuthBackend();
    final auth = backend.client.auth;
    addTearDown(auth.events.close);
    await tester.pumpWidget(TravelApp(backend: backend));
    await tester.pumpAndSettle();
    final trips = find.byType(TripsScreen);
    expect(trips, findsOneWidget);

    unawaited(
      showDialog<void>(
        context: tester.element(trips),
        builder: (_) => const AlertDialog(content: Text('Viaje privado')),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Viaje privado'), findsOneWidget);

    auth.endSession(SignOutReason.sessionExpired);
    await tester.pumpAndSettle();
    final notice = find.text('Tu sesión ha caducado. Vuelve a iniciar sesión.');
    final signIn = find.widgetWithText(JournalButton, 'Iniciar sesión');
    expect(notice.hitTestable(), findsOneWidget);
    await tester.ensureVisible(signIn);
    await tester.pumpAndSettle();
    expect(signIn.hitTestable(), findsOneWidget);
    expect(find.text('Viaje privado'), findsNothing);
    expect(trips, findsNothing);

    auth.startSession();
    await tester.pumpAndSettle();
    expect(trips, findsOneWidget);
    auth.endSession(SignOutReason.userInitiated);
    await tester.pumpAndSettle();
    expect(signIn, findsOneWidget);
    expect(notice, findsNothing);
  });

  testWidgets('Un error de conexión conserva la sesión abierta', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final backend = _AuthBackend();
    final auth = backend.client.auth;
    addTearDown(auth.events.close);
    await tester.pumpWidget(TravelApp(backend: backend));
    await tester.pumpAndSettle();

    auth.events.addError(const SocketException('sin conexión'));
    await tester.pumpAndSettle();
    expect(find.byType(TripsScreen), findsOneWidget);
    expect(find.textContaining('Sin conexión'), findsOneWidget);
    expect(find.widgetWithText(JournalButton, 'Iniciar sesión'), findsNothing);
  });

  testWidgets('Un fallo de sesión en Storage ofrece volver a identificarse', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showOperationError(
                context,
                const StorageException('JWT expired', statusCode: '401'),
              ),
              child: const Text('Abrir documento'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Abrir documento'));
    await tester.pumpAndSettle();
    expect(find.text(sessionExpiredMessage), findsOneWidget);
    expect(
      find.widgetWithText(SnackBarAction, 'Volver a iniciar sesión'),
      findsOneWidget,
    );
  });
}

class _AuthBackend extends Backend {
  @override
  final _AuthSupabaseClient client = _AuthSupabaseClient();

  @override
  Future<List<RowData>> trips() async => [];

  @override
  Future<String> profileName() async => 'Lucía';
}

class _AuthSupabaseClient extends Fake implements SupabaseClient {
  @override
  final _AuthClient auth = _AuthClient();
}

class _AuthClient extends Fake implements GoTrueClient {
  final events = StreamController<AuthState>();
  final _session = Session(
    accessToken: 'test-token',
    tokenType: 'bearer',
    user: const User(
      id: 'lucia',
      appMetadata: {},
      userMetadata: {},
      aud: 'authenticated',
      createdAt: '2026-01-01',
    ),
  );

  @override
  late Session? currentSession = _session;

  @override
  User? get currentUser => currentSession?.user;

  @override
  Stream<AuthState> get onAuthStateChange => events.stream;

  void startSession() {
    currentSession = _session;
    events.add(AuthState(AuthChangeEvent.signedIn, _session));
  }

  void endSession(SignOutReason reason) {
    currentSession = null;
    events.add(
      AuthState(AuthChangeEvent.signedOut, null, signOutReason: reason),
    );
  }
}

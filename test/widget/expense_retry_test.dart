import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:viaje_en_comun/core/services/backend.dart';
import 'package:viaje_en_comun/core/widgets/journal.dart';
import 'package:viaje_en_comun/features/expenses/presentation/expenses.dart';
import 'package:viaje_en_comun/features/trips/presentation/trip_screen.dart';

void main() {
  testWidgets('Reintentar el alta de un gasto conserva la solicitud', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(800, 1000);
    addTearDown(tester.view.reset);
    final backend = _LostResponseBackend();
    final access = TripAccess(
      backend,
      {'id': 'lisboa', 'role': 'owner'},
      [
        {
          'user_id': backend.user,
          'profiles': {'display_name': 'Lucía'},
        },
      ],
      () async {},
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: travelTheme(),
        locale: const Locale('es', 'ES'),
        supportedLocales: const [Locale('es', 'ES')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        initialRoute: '/gasto',
        routes: {
          '/': (_) => const Scaffold(body: Text('Gastos')),
          '/gasto': (_) => ExpenseEditor(access: access),
        },
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Concepto'),
      'Billete',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Importe en euros'),
      '12,00',
    );
    await tester.tap(find.widgetWithText(ChoiceTile, 'Lucía'));
    await tester.pumpAndSettle();

    Future<void> tapSubmit(String label) async {
      final button = find.widgetWithText(JournalButton, label);
      await tester.ensureVisible(button);
      await tester.tap(button);
      await tester.pumpAndSettle();
    }

    await tapSubmit('Guardar');
    await tapSubmit('Reintentar');

    expect(backend.calls.map((call) => call.name), [
      'create_expense',
      'create_expense',
    ]);
    expect(
      backend.calls.first.params['p_request_id'],
      matches(r'^[0-9a-f]{32}$'),
    );
    expect(backend.calls.last.params, backend.calls.first.params);
    expect(find.text('Gastos'), findsOneWidget);
  });
}

class _LostResponseBackend extends Backend {
  final calls = <({String name, RowData params})>[];

  @override
  String get user => 'lucia';

  @override
  Future<String> rpc(String name, RowData parameters) async {
    calls.add((name: name, params: parameters));
    if (calls.length == 1) {
      throw const SocketException('Se perdió la respuesta');
    }
    return 'gasto-guardado';
  }
}

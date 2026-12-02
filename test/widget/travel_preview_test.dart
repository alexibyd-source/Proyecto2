import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:viaje_en_comun/core/services/backend.dart';
import 'package:viaje_en_comun/core/widgets/journal.dart';
import 'package:viaje_en_comun/features/trips/presentation/trip_screen.dart';

import '../../tool/preview.dart' as preview;

void main() {
  testWidgets('La cabecera sigue visible al cargar otra sección', (
    tester,
  ) async {
    final backend = _SlowExpenses();
    await tester.pumpWidget(
      MaterialApp(
        theme: travelTheme(),
        locale: const Locale('es', 'ES'),
        supportedLocales: const [Locale('es', 'ES')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: TripScreen(backend: backend, id: 'lisboa'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Visita a Belém'), findsOneWidget);

    await tester.tap(find.text('Gastos'));
    await tester.pump();
    expect(find.text('Escapada a Lisboa'), findsOneWidget);
    expect(find.byType(SignatureTabs), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('Visita a Belém'), findsNothing);

    backend.release.complete();
    await tester.pumpAndSettle();
    expect(find.text('Ver balance'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  for (final size in [const Size(375, 760), const Size(1280, 800)]) {
    testWidgets('Agenda, filtros y balance en ${size.width.toInt()} px', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(preview.previewApp());
      await tester.pumpAndSettle();

      await tester.tap(find.text('Explorar viaje'));
      await tester.pumpAndSettle();
      expect(find.text('Visita a Belém'), findsOneWidget);
      await tester.tap(find.text('Todas'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('comida'));
      await tester.pumpAndSettle();
      expect(find.text('Almuerzo en el mercado'), findsOneWidget);
      expect(find.text('Visita a Belém'), findsNothing);

      await tester.tap(find.text('Gastos'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ver balance'));
      await tester.pumpAndSettle();
      expect(find.text('150,00 €'), findsOneWidget);
      expect(find.text('Debe recibir'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}

class _SlowExpenses extends preview.LisboaPreview {
  final release = Completer<void>();

  @override
  Future<List<RowData>> expenses(String id) async {
    await release.future;
    return super.expenses(id);
  }
}

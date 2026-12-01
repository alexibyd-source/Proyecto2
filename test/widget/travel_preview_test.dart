import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../tool/preview.dart' as preview;

void main() {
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

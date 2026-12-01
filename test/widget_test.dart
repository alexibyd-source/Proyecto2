import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:viaje_en_comun/core/widgets/common.dart';
import 'package:viaje_en_comun/main.dart';

void main() {
  testWidgets('explica cómo arrancar cuando falta Supabase', (tester) async {
    await tester.pumpWidget(const ConfigurationApp());
    expect(
      tester.widget<MaterialApp>(find.byType(MaterialApp)).title,
      'ViajeTogether',
    );
    expect(find.textContaining('ViajeTogether'), findsOneWidget);
    expect(find.textContaining('SUPABASE_URL y SUPABASE_KEY'), findsOneWidget);
  });

  for (final size in [const Size(360, 640), const Size(800, 900)]) {
    testWidgets('formulario desplazable con teclado en $size', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      addTearDown(tester.view.reset);
      var saved = '';
      await tester.pumpWidget(MaterialApp(
          home: Builder(
              builder: (context) => Scaffold(
                    body: TextButton(
                        onPressed: () => openForm(
                            context,
                            'Editar',
                            [
                              textField('Título', null, (_) {},
                                  validator: requiredText),
                              const SizedBox(height: 200),
                              textField(
                                  'Destino', null, (value) => saved = value,
                                  validator: requiredText),
                            ],
                            () async {}),
                        child: const Text('Abrir')),
                  ))));
      await tester.tap(find.text('Abrir'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Guardar'));
      await tester.tap(find.text('Guardar'));
      await tester.pump();
      expect(find.text('Completa este campo'), findsWidgets);
      await tester.enterText(find.byType(TextFormField).first, 'Lisboa');
      await tester.ensureVisible(find.byType(TextFormField).last);
      await tester.enterText(find.byType(TextFormField).last, 'Portugal');
      tester.view.viewInsets = const FakeViewPadding(bottom: 280);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Guardar'));
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();
      expect(saved, 'Portugal');
      expect(tester.takeException(), isNull);
    });
  }
}

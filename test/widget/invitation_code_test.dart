import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:viaje_en_comun/core/services/backend.dart';
import 'package:viaje_en_comun/core/widgets/journal.dart';
import 'package:viaje_en_comun/features/members/presentation/members.dart';
import 'package:viaje_en_comun/features/trips/presentation/trip_screen.dart';

class _InvitationBackend extends Backend {
  @override
  Future<String> rpc(String name, RowData parameters) async =>
      '04605-9FADE-C8052-124DD';
}

void main() {
  testWidgets('Centra el código y confirma la copia sin cerrar el diálogo', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(375, 760);
    addTearDown(tester.view.reset);
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    String? copied;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        copied = call.arguments['text'] as String;
      }
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: travelTheme(),
        home: Scaffold(
          body: Members(
            access: TripAccess(
              _InvitationBackend(),
              {'id': 'lisboa', 'role': 'owner'},
              [],
              () async {},
            ),
            invitations: [
              {
                'email': 'ines@example.com',
                'role': 'reader',
                'revoked_at': '2030-04-04T10:00:00Z',
              },
            ],
          ),
        ),
      ),
    );
    expect(find.text('ines@example.com'), findsNothing);
    await tester.tap(find.text('Historial'));
    await tester.pumpAndSettle();
    expect(find.text('ines@example.com'), findsOneWidget);

    await tester.tap(find.text('Invitar'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), 'ines@example.com');
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();

    final dialog = find.byType(AlertDialog);
    final code = find.byType(SelectableText);
    expect(tester.widget<SelectableText>(code).data, '04605-9FADE-C8052-124DD');
    expect(tester.widget<SelectableText>(code).textAlign, TextAlign.center);
    expect(tester.getCenter(code).dx, closeTo(tester.getCenter(dialog).dx, 1));
    await tester.tap(find.text('Copiar código'));
    await tester.pumpAndSettle();
    expect(copied, '04605-9FADE-C8052-124DD');
    expect(find.text('Código copiado'), findsOneWidget);
    expect(dialog, findsOneWidget);
  });
}

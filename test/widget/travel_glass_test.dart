import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:glisse_flutter/glisse_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:viaje_en_comun/core/widgets/travel_glass.dart';
import 'package:viaje_en_comun/features/trips/presentation/trip_navigation.dart';

void main() {
  testWidgets('Travel menus retain selection when glass is enabled', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);

    String? action;
    TripSection? section;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              TravelPopupMenuButton<String>(
                tooltip: 'Opciones',
                initialValue: 'current',
                onSelected: (value) => action = value,
                itemBuilder: (_) => const [
                  CheckedPopupMenuItem(
                    value: 'current',
                    checked: true,
                    child: Text('Actual'),
                  ),
                  PopupMenuItem(value: 'edit', child: Text('Editar')),
                ],
              ),
              TripNavigation(
                selected: TripSection.agenda,
                onSelect: (value) => section = value,
                side: false,
              ),
            ],
          ),
        ),
      ),
    );

    expect(find.byType(Glass), findsNWidgets(kIsWeb ? 1 : 0));
    await tester.tap(find.text('Gastos'));
    expect(section, TripSection.expenses);

    await tester.tap(find.byTooltip('Opciones'));
    await tester.pumpAndSettle();
    expect(find.byType(Glass), findsNWidgets(kIsWeb ? 2 : 0));
    expect(find.byIcon(Icons.done), findsOneWidget);

    await tester.tap(find.text('Editar'));
    await tester.pumpAndSettle();
    expect(action, 'edit');
    expect(find.text('Editar'), findsNothing);
  });
}

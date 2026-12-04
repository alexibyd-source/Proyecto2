import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:glisse_flutter/glisse_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:viaje_en_comun/core/widgets/travel_glass.dart';
import 'package:viaje_en_comun/features/trips/presentation/trip_navigation.dart';

void main() {
  testWidgets('Trip tabs remain usable below the glass bar minimum width', (
    tester,
  ) async {
    TripSection? section;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 280,
              child: TripNavigation(
                selected: TripSection.agenda,
                onSelect: (value) => section = value,
                side: false,
              ),
            ),
          ),
        ),
      ),
    );

    expect(find.byType(GlassTabBar<TripSection>), findsNothing);
    expect(find.byType(Glass), findsOneWidget);
    await tester.tapAt(tester.getCenter(find.bySemanticsLabel('Documentos')));
    expect(section, TripSection.documents);
    expect(tester.takeException(), isNull);
  });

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
              SizedBox(
                width: 375,
                child: TripNavigation(
                  selected: TripSection.agenda,
                  onSelect: (value) => section = value,
                  side: false,
                ),
              ),
            ],
          ),
        ),
      ),
    );

    expect(find.byType(GlassTabBar<TripSection>), findsOneWidget);
    await tester.tapAt(tester.getCenter(find.bySemanticsLabel('Gastos')));
    expect(section, TripSection.expenses);

    await tester.dragFrom(
      tester.getCenter(find.bySemanticsLabel('Agenda')),
      tester.getCenter(find.bySemanticsLabel('Documentos')) -
          tester.getCenter(find.bySemanticsLabel('Agenda')),
    );
    await tester.pumpAndSettle();
    expect(section, TripSection.documents);

    await tester.tap(find.byTooltip('Opciones'));
    await tester.pumpAndSettle();
    expect(find.byType(Glass), findsNWidgets(kIsWeb ? 1 : 0));
    expect(find.byIcon(Icons.done), findsOneWidget);

    await tester.tap(find.text('Editar'));
    await tester.pumpAndSettle();
    expect(action, 'edit');
    expect(find.text('Editar'), findsNothing);
  });
}

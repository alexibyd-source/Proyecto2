import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:viaje_en_comun/core/services/backend.dart';
import 'package:viaje_en_comun/core/widgets/common.dart'
    show LoadingPanel, panelTimeout;
import 'package:viaje_en_comun/core/widgets/journal.dart';
import 'package:viaje_en_comun/features/trips/presentation/trip_navigation.dart';
import 'package:viaje_en_comun/features/trips/presentation/trip_screen.dart';

import '../../tool/preview.dart' as preview;

void main() {
  testWidgets('Cambia entre claro, oscuro y dispositivo y conserva el tema', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    addTearDown(() => SharedPreferences.setMockInitialValues({}));
    final dispatcher = tester.binding.platformDispatcher;
    dispatcher.platformBrightnessTestValue = Brightness.light;
    addTearDown(dispatcher.clearPlatformBrightnessTestValue);

    await tester.pumpWidget(preview.previewApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Explorar viaje'));
    await tester.pumpAndSettle();

    Future<void> select(String label) async {
      await tester.tap(find.byTooltip('Tema de la aplicación'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.ancestor(
          of: find.text(label),
          matching: find.byWidgetPredicate(
            (widget) => widget is CheckedPopupMenuItem<ThemeMode>,
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    Brightness tripBrightness() =>
        Theme.of(tester.element(find.text('Plan del viaje'))).brightness;

    expect(tripBrightness(), Brightness.light);
    await select('Oscuro');
    expect(tripBrightness(), Brightness.dark);

    await select('Del dispositivo');
    dispatcher.platformBrightnessTestValue = Brightness.dark;
    await tester.pumpAndSettle();
    expect(tripBrightness(), Brightness.dark);
    dispatcher.platformBrightnessTestValue = Brightness.light;
    await tester.pumpAndSettle();
    expect(tripBrightness(), Brightness.light);

    dispatcher.platformBrightnessTestValue = Brightness.dark;
    await tester.pumpAndSettle();
    await select('Claro');
    expect(tripBrightness(), Brightness.light);

    await select('Oscuro');
    dispatcher.platformBrightnessTestValue = Brightness.light;
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(preview.previewApp());
    await tester.pumpAndSettle();
    expect(
      Theme.of(tester.element(find.text('Mis viajes'))).brightness,
      Brightness.dark,
    );
  });

  testWidgets('Busca viajes por destino y permite limpiar el filtro', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1280, 900);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(preview.previewApp());
    await tester.pumpAndSettle();

    final search = find.widgetWithText(TextField, 'Buscar viajes');
    await tester.enterText(search, '  LÍSBOA  ');
    await tester.pumpAndSettle();
    expect(find.text('1 resultado'), findsOneWidget);
    expect(find.text('Escapada a Lisboa'), findsOneWidget);

    await tester.enterText(search, 'Roma');
    await tester.pumpAndSettle();
    expect(find.text('No hay viajes que coincidan'), findsOneWidget);
    expect(find.text('Escapada a Lisboa'), findsNothing);

    await tester.tap(find.byTooltip('Limpiar búsqueda'));
    await tester.pumpAndSettle();
    expect(find.text('Escapada a Lisboa'), findsOneWidget);
  });

  testWidgets('La cabecera sigue visible al cargar otra sección', (
    tester,
  ) async {
    final backend = _SlowExpenses();
    await _pumpTrip(tester, backend);
    expect(find.text('Visita a Belém'), findsOneWidget);

    await tester.tapAt(tester.getCenter(find.bySemanticsLabel('Gastos')));
    await tester.pump();
    expect(find.text('Escapada a Lisboa'), findsOneWidget);
    final menu = find.byType(TripNavigation);
    expect(tester.widget<TripNavigation>(menu).selected, TripSection.expenses);
    expect(find.text('Reparto de gastos'), findsOneWidget);
    expect(find.text('Cargando gastos…'), findsOneWidget);
    expect(find.byType(LoadingPanel), findsOneWidget);
    expect(find.text('Visita a Belém'), findsNothing);

    await tester.tapAt(tester.getCenter(find.bySemanticsLabel('Documentos')));
    await tester.pumpAndSettle();
    backend.release.complete();
    await tester.pumpAndSettle();
    expect(find.text('Archivos del viaje'), findsOneWidget);
    expect(tester.widget<TripNavigation>(menu).selected, TripSection.documents);
    expect(find.text('Ver balance'), findsNothing);

    await tester.tapAt(tester.getCenter(find.bySemanticsLabel('Gastos')));
    await tester.pumpAndSettle();
    expect(find.text('Ver balance'), findsOneWidget);
    expect(find.byType(LoadingPanel), findsNothing);
  });

  testWidgets(
    'Un tiempo de espera conserva la navegación y permite reintentar',
    (tester) async {
      final backend = _SlowExpenses();
      await _pumpTrip(tester, backend);
      await tester.tapAt(tester.getCenter(find.bySemanticsLabel('Gastos')));
      await tester.pumpAndSettle();
      expect(find.byType(LoadingPanel), findsOneWidget);

      await tester.pump(panelTimeout);
      await tester.pumpAndSettle();
      expect(find.text('No se pudo cargar esta sección'), findsOneWidget);
      expect(find.text('Escapada a Lisboa'), findsOneWidget);
      expect(find.bySemanticsLabel('Documentos'), findsOneWidget);

      await tester.tap(find.text('Reintentar'));
      await tester.pumpAndSettle();
      expect(find.text('Ver balance'), findsOneWidget);
      expect(find.text('Reintentar'), findsNothing);

      backend.release.complete();
      await tester.pumpAndSettle();
    },
  );

  testWidgets('La agenda confirma la última recarga tras reconectar', (
    tester,
  ) async {
    final backend = _RealtimePreview();
    await _pumpTrip(tester, backend);
    final activities = await backend.activities('lisboa');
    final channel = backend.client.agenda;
    final refreshing = find.text('Conexión recuperada. Actualizando agenda…');
    final updated = find.text('Conexión recuperada. Agenda actualizada.');

    channel.status(RealtimeSubscribeStatus.channelError, null);
    await tester.pump();
    expect(find.textContaining('Agenda en directo desconectada'), findsOneWidget);

    final interrupted = backend.holdNextAgendaLoad();
    channel.status(RealtimeSubscribeStatus.subscribed, null);
    await tester.pump();
    expect(refreshing, findsOneWidget);

    channel.status(RealtimeSubscribeStatus.channelError, null);
    final latest = backend.holdNextAgendaLoad();
    channel.status(RealtimeSubscribeStatus.subscribed, null);
    await tester.pump();
    interrupted.complete(activities);
    await tester.pump();
    expect(refreshing, findsOneWidget);
    expect(updated, findsNothing);

    latest.complete([
      {...activities.first, 'title': 'Actividad actualizada durante el corte'},
    ]);
    await tester.pumpAndSettle();
    expect(find.text('Actividad actualizada durante el corte'), findsOneWidget);
    expect(refreshing, findsNothing);
    expect(updated, findsOneWidget);
  });

  testWidgets('Al volver a Agenda se puede reintentar una recarga fallida', (
    tester,
  ) async {
    final backend = _RealtimePreview();
    await _pumpTrip(tester, backend);
    await tester.tapAt(tester.getCenter(find.bySemanticsLabel('Gastos')));
    await tester.pumpAndSettle();

    final channel = backend.client.agenda;
    channel.status(RealtimeSubscribeStatus.timedOut, null);
    final agendaLoad = backend.holdNextAgendaLoad();
    channel.status(RealtimeSubscribeStatus.subscribed, null);
    await tester.pump();
    expect(backend.nextAgendaLoad, same(agendaLoad));

    await tester.tapAt(tester.getCenter(find.bySemanticsLabel('Agenda')));
    await tester.pump();
    final refreshing = find.text('Conexión recuperada. Actualizando agenda…');
    expect(refreshing, findsOneWidget);

    agendaLoad.completeError(StateError('Falló la recarga'));
    await tester.pumpAndSettle();
    expect(refreshing, findsNothing);
    expect(find.text('Conexión recuperada. Agenda actualizada.'), findsNothing);
    expect(find.text('No se pudo cargar esta sección'), findsOneWidget);

    await tester.tap(find.text('Reintentar'));
    await tester.pumpAndSettle();
    expect(find.text('Visita a Belém'), findsOneWidget);
  });

  testWidgets('Editar viaje conserva la portada o permite quitarla al guardar', (
    tester,
  ) async {
    final backend = _CoverPreview();
    final initialCover = backend.coverPath;
    await _pumpTrip(tester, backend);

    Future<void> openEdit() async {
      await tester.tap(find.byTooltip('Gestionar viaje'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Editar viaje'));
      await tester.pumpAndSettle();
    }

    Future<void> save() async {
      final button = find.text('Guardar');
      await tester.ensureVisible(button);
      await tester.tap(button);
      await tester.pumpAndSettle();
    }

    await openEdit();
    expect(find.text('Cambiar portada'), findsOneWidget);
    await save();
    expect(backend.lastRpc, 'save_trip');
    expect(backend.coverPath, initialCover);

    await openEdit();
    final remove = find.text('Quitar portada');
    await tester.ensureVisible(remove);
    await tester.tap(remove);
    await tester.pumpAndSettle();
    expect(find.text('Añadir portada'), findsOneWidget);
    expect(backend.coverPath, initialCover);
    await save();
    expect(backend.lastRpc, 'update_trip_with_cover');
    expect(backend.coverPath, isNull);
    expect(backend.cleanedCovers, [initialCover]);
  });

  testWidgets('La demo abre documentos, miembros, perfil y acceso', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1280, 900);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(preview.previewApp());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Explorar viaje'));
    await tester.pumpAndSettle();
    await tester.tapAt(tester.getCenter(find.bySemanticsLabel('Documentos')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Billete de ejemplo'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    await tester.tap(find.text('Cerrar'));
    await tester.pumpAndSettle();
    await tester.tapAt(tester.getCenter(find.bySemanticsLabel('Miembros')));
    await tester.pumpAndSettle();
    expect(find.text('ines@example.com'), findsNothing);
    expect(find.text('ana@example.com'), findsNothing);
    await tester.tap(find.text('Pendientes'));
    await tester.pumpAndSettle();
    expect(find.text('ines@example.com'), findsOneWidget);
    expect(find.text('ana@example.com'), findsNothing);
    final history = find.text('Historial');
    await tester.scrollUntilVisible(
      history,
      100,
      scrollable: find.ancestor(
        of: find.text('Pendientes'),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.tap(history);
    await tester.pumpAndSettle();
    expect(find.text('ana@example.com'), findsOneWidget);

    Navigator.of(tester.element(find.text('ana@example.com'))).pop();
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Archivados (1)'));
    await tester.tap(find.text('Archivados (1)'));
    await tester.pumpAndSettle();
    expect(find.text('Un día en Sintra'), findsOneWidget);
    await tester.tap(find.byTooltip('Mi cuenta'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mi perfil'));
    await tester.pumpAndSettle();
    expect(find.text('lucia@example.com'), findsOneWidget);

    Navigator.of(tester.element(find.text('lucia@example.com'))).pop();
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Mi cuenta'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Demo de acceso'));
    await tester.pumpAndSettle();
    final password = find.widgetWithText(TextField, 'Contraseña');
    expect(tester.widget<TextField>(password).obscureText, isTrue);
    await tester.tap(find.byTooltip('Mostrar contraseña'));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(password).obscureText, isFalse);
    await tester.tap(find.text('Crear cuenta'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Crear cuenta').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reenviar enlace a lucia@example.com'));
    await tester.pumpAndSettle();
    expect(
      find.text('Reenvío simulado para lucia@example.com.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Recuperar contraseña'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Enviar correo'));
    await tester.pumpAndSettle();
    expect(find.text('Cambiar contraseña'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final size in [
    const Size(340, 760),
    const Size(375, 760),
    const Size(500, 800),
    const Size(1280, 800),
  ]) {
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
      final navigation = find.byType(TripNavigation);
      final wide = size.width >= 820;
      expect(tester.widget<TripNavigation>(navigation).side, wide);
      if (!wide) {
        final expectedWidth = (size.width - 32).clamp(0, 336);
        expect(
          tester.getTopLeft(navigation).dx,
          (size.width - expectedWidth) / 2,
        );
        expect(tester.getSize(navigation).width, expectedWidth);
      }
      expect(find.text('Visita a Belém'), findsOneWidget);
      await tester.tap(find.text('Todas'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('comida'));
      await tester.pumpAndSettle();
      expect(find.text('Almuerzo en el mercado'), findsOneWidget);
      expect(find.text('Visita a Belém'), findsNothing);

      await tester.tapAt(tester.getCenter(find.bySemanticsLabel('Gastos')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ver balance'));
      await tester.pumpAndSettle();
      expect(find.text('150,00 €'), findsOneWidget);
      expect(find.text('Debe recibir'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Marcos → Ana'), 180);
      expect(find.text('Quién paga a quién'), findsOneWidget);
      expect(find.text('Marcos → Ana'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}

Future<void> _pumpTrip(WidgetTester tester, Backend backend) async {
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
}

class _SlowExpenses extends preview.LisboaPreview {
  final release = Completer<void>();
  int attempts = 0;

  @override
  Future<List<RowData>> expenses(String id) async {
    if (attempts++ == 0) await release.future;
    return super.expenses(id);
  }
}

class _RealtimePreview extends preview.LisboaPreview {
  @override
  bool get preview => false;

  @override
  final _AgendaClient client = _AgendaClient();

  Completer<List<RowData>>? nextAgendaLoad;

  Completer<List<RowData>> holdNextAgendaLoad() =>
      nextAgendaLoad = Completer<List<RowData>>();

  @override
  Future<List<RowData>> activities(String id) {
    final pending = nextAgendaLoad;
    nextAgendaLoad = null;
    return pending?.future ?? super.activities(id);
  }
}

class _AgendaClient extends Fake implements SupabaseClient {
  final agenda = _AgendaChannel();

  @override
  RealtimeChannel channel(
    String name, {
    RealtimeChannelConfig opts = const RealtimeChannelConfig(),
  }) => agenda;

  @override
  Future<String> removeChannel(RealtimeChannel channel) async => 'ok';
}

class _AgendaChannel extends Fake implements RealtimeChannel {
  late void Function(RealtimeSubscribeStatus, Object?) status;

  @override
  RealtimeChannel onBroadcast({
    required String event,
    required void Function(Map<String, dynamic>) callback,
  }) => this;

  @override
  RealtimeChannel subscribe([
    void Function(RealtimeSubscribeStatus, Object?)? callback,
    Duration? timeout,
  ]) {
    status = callback!;
    return this;
  }
}

class _CoverPreview extends _RealtimePreview {
  String? coverPath = 'lucia/portada.png';
  String? lastRpc;
  final cleanedCovers = <String>[];

  @override
  Future<RowData> trip(String id) async => {
    ...await super.trip(id),
    'cover_path': coverPath,
  };

  @override
  Future<String> tripCoverUrl(String path) async =>
      throw StateError('Sin Storage en la prueba de widgets');

  @override
  Future<dynamic> rpc(String name, RowData parameters) async {
    lastRpc = name;
    if (name == 'update_trip_with_cover') {
      final previous = coverPath;
      coverPath = parameters['p_cover'] as String?;
      return previous;
    }
    return 'lisboa';
  }

  @override
  Future<void> cleanTripCovers(List<String> paths) async =>
      cleanedCovers.addAll(paths);
}

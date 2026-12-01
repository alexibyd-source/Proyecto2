import 'package:material_ui/material_ui.dart';
import 'package:viaje_en_comun/core/constants/branding.dart';
import 'package:viaje_en_comun/core/widgets/journal.dart';
import 'package:viaje_en_comun/core/services/backend.dart';
import 'package:viaje_en_comun/features/trips/presentation/trips_screen.dart';

void main() => runApp(previewApp());

Widget previewApp() => MaterialApp(
  title: appName,
  debugShowCheckedModeBanner: false,
  locale: const Locale('es', 'ES'),
  supportedLocales: const [Locale('es', 'ES')],
  localizationsDelegates: GlobalMaterialLocalizations.delegates,
  theme: travelTheme(),
  home: TripsScreen(backend: LisboaPreview()),
);

class LisboaPreview extends Backend {
  @override
  bool get preview => true;
  @override
  String get user => 'marcos';

  static const lisboa = {
    'id': 'lisboa',
    'title': 'Escapada a Lisboa',
    'destination': 'Lisboa, Portugal',
    'description': 'Un fin de semana para conocer Belém y Alfama.',
    'start_date': '2030-04-03',
    'end_date': '2030-04-05',
    'role': 'reader',
    'archived_at': null,
  };

  @override
  Future<List<RowData>> trips() async => [lisboa];

  @override
  Future<RowData> trip(String id) async => lisboa;

  @override
  Future<List<RowData>> members(String id) async => [
    {
      'user_id': 'lucia',
      'role': 'owner',
      'profiles': {'display_name': 'Lucía'},
    },
    {
      'user_id': 'ana',
      'role': 'editor',
      'profiles': {'display_name': 'Ana'},
    },
    {
      'user_id': 'marcos',
      'role': 'reader',
      'profiles': {'display_name': 'Marcos'},
    },
  ];

  @override
  Future<List<RowData>> activities(String id) async => [
    {
      'id': 'belem',
      'created_by': 'ana',
      'title': 'Visita a Belém',
      'date': '2030-04-03',
      'start_time': '10:00',
      'end_time': '11:30',
      'category': 'visita',
      'address': 'Mosteiro dos Jerónimos',
    },
    {
      'id': 'almuerzo',
      'created_by': 'lucia',
      'title': 'Almuerzo en el mercado',
      'date': '2030-04-03',
      'start_time': '13:00',
      'end_time': null,
      'category': 'comida',
      'address': 'Mercado da Ribeira',
    },
    {
      'id': 'alfama',
      'created_by': 'ana',
      'title': 'Paseo por Alfama',
      'date': '2030-04-04',
      'start_time': '11:00',
      'end_time': null,
      'category': 'visita',
      'address': 'Miradouro de Santa Luzia',
    },
  ];

  @override
  Future<List<RowData>> expenses(String id) async => [
    {
      'id': 'alojamiento',
      'created_by': 'ana',
      'paid_by': 'ana',
      'title': 'Alojamiento',
      'category': 'alojamiento',
      'date': '2030-04-03',
      'amount_cents': 12000,
      'expense_splits': <RowData>[
        {'user_id': 'ana', 'amount_cents': 4000, 'position': 1},
        {'user_id': 'marcos', 'amount_cents': 4000, 'position': 2},
        {'user_id': 'lucia', 'amount_cents': 4000, 'position': 3},
      ],
    },
    {
      'id': 'transporte',
      'created_by': 'lucia',
      'paid_by': 'marcos',
      'title': 'Transporte',
      'category': 'transporte',
      'date': '2030-04-03',
      'amount_cents': 3000,
      'expense_splits': <RowData>[
        {'user_id': 'marcos', 'amount_cents': 1500, 'position': 1},
        {'user_id': 'lucia', 'amount_cents': 1500, 'position': 2},
      ],
    },
  ];

  @override
  Future<List<RowData>> documents(String id) async => [
    {
      'id': 'billete',
      'title': 'Billete de ejemplo',
      'created_by': 'lucia',
      'mime_type': 'image/png',
      'created_at': '2030-04-03T08:00:00Z',
    },
  ];
}

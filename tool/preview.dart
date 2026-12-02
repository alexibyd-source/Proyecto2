import 'package:material_ui/material_ui.dart';
import 'package:viaje_en_comun/core/constants/branding.dart';
import 'package:viaje_en_comun/core/widgets/journal.dart';
import 'package:viaje_en_comun/core/widgets/travel_appearance.dart';
import 'package:viaje_en_comun/core/services/backend.dart';
import 'package:viaje_en_comun/features/auth/presentation/auth_screen.dart';
import 'package:viaje_en_comun/features/trips/presentation/trips_screen.dart';

void main() => runApp(previewApp());

Widget previewApp() {
  final backend = LisboaPreview();
  return TravelAppearance(
    builder: (mode) => MaterialApp(
      title: appName,
      debugShowCheckedModeBanner: false,
      locale: const Locale('es', 'ES'),
      supportedLocales: const [Locale('es', 'ES')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: travelTheme(),
      darkTheme: travelTheme(Brightness.dark),
      themeMode: mode,
      home: TripsScreen(
        backend: backend,
        openPreviewAuth: (context) => Navigator.of(context).push<void>(
          MaterialPageRoute(
            builder: (context) => AuthScreen(
              backend: backend,
              recovery: false,
              notice: 'Demostración con datos ficticios.',
              onRecovered: () => Navigator.of(context).pop(),
            ),
          ),
        ),
      ),
    ),
  );
}

class LisboaPreview extends Backend {
  @override
  bool get preview => true;
  @override
  String get user => 'lucia';
  @override
  String get userEmail => 'lucia@example.com';
  @override
  Future<String> profileName() async => 'Lucía Santos';

  static const lisboa = {
    'id': 'lisboa',
    'title': 'Escapada a Lisboa',
    'destination': 'Lisboa, Portugal',
    'description': 'Un fin de semana para conocer Belém y Alfama.',
    'start_date': '2030-04-03',
    'end_date': '2030-04-05',
    'role': 'owner',
    'archived_at': null,
  };

  static const sintra = {
    'id': 'sintra',
    'title': 'Un día en Sintra',
    'destination': 'Sintra, Portugal',
    'description': 'Visita al Palacio da Pena y paseo por el centro histórico.',
    'start_date': '2030-03-16',
    'end_date': '2030-03-16',
    'role': 'reader',
    'archived_at': '2030-03-17T09:00:00Z',
  };

  @override
  Future<List<RowData>> trips() async => [lisboa, sintra];

  @override
  Future<RowData> trip(String id) async => id == 'sintra' ? sintra : lisboa;

  @override
  Future<List<RowData>> invites(String id) async => [
    {
      'id': 'ines',
      'email': 'ines@example.com',
      'role': 'reader',
      'expires_at': DateTime.now()
          .add(const Duration(days: 6))
          .toIso8601String(),
    },
    {
      'id': 'ana',
      'email': 'ana@example.com',
      'role': 'editor',
      'expires_at': '2030-04-04T09:00:00Z',
      'used_at': '2030-03-29T10:00:00Z',
    },
  ];

  @override
  Future<List<RowData>> members(String id) async => [
    {
      'user_id': 'lucia',
      'role': id == 'sintra' ? 'reader' : 'owner',
      'profiles': {'display_name': 'Lucía'},
    },
    {
      'user_id': 'ana',
      'role': id == 'sintra' ? 'owner' : 'editor',
      'profiles': {'display_name': 'Ana'},
    },
    {
      'user_id': 'marcos',
      'role': 'reader',
      'profiles': {'display_name': 'Marcos'},
    },
  ];

  @override
  Future<List<RowData>> activities(String id) async => id == 'sintra'
      ? [
          {
            'id': 'pena',
            'created_by': 'ana',
            'title': 'Palacio da Pena',
            'date': '2030-03-16',
            'start_time': '10:30',
            'category': 'visita',
            'address': 'Estrada da Pena',
          },
        ]
      : [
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
  Future<List<RowData>> expenses(String id) async => id == 'sintra'
      ? []
      : [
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
  Future<List<RowData>> documents(String id) async => id == 'sintra'
      ? []
      : [
          {
            'id': 'billete',
            'title': 'Billete de ejemplo',
            'created_by': 'lucia',
            'mime_type': 'image/png',
            'created_at': '2030-04-03T08:00:00Z',
            'asset_path': 'supabase/seed/billete.png',
          },
        ];
}

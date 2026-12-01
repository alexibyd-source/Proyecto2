import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app/app.dart';
import 'core/constants/branding.dart';
import 'core/services/backend.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (backendUrl.isEmpty || publishableKey.isEmpty) {
    runApp(const ConfigurationApp());
    return;
  }
  try {
    await Supabase.initialize(url: backendUrl, publishableKey: publishableKey);
    runApp(const TravelApp());
  } catch (_) {
    runApp(const ConfigurationApp());
  }
}

class ConfigurationApp extends StatelessWidget {
  const ConfigurationApp({super.key});

  @override
  Widget build(BuildContext context) => const MaterialApp(
    title: appName,
    home: Scaffold(
      body: Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            '$appName\nConfigura SUPABASE_URL y SUPABASE_KEY para iniciar.',
            textAlign: TextAlign.center,
          ),
        ),
      ),
    ),
  );
}

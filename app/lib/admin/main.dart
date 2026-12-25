import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config.dart';
import 'app.dart';
import 'backend.dart';
import 'demo_backend.dart';

/// The team's page, built apart from the app: `flutter build web -t lib/admin/main.dart`.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final AdminBackend backend;
  if (supabaseUrl.isEmpty) {
    backend = DemoAdminBackend(state: Access.open);
  } else {
    await Supabase.initialize(url: supabaseUrl, publishableKey: supabaseKey);
    backend = SupabaseAdminBackend(Supabase.instance.client);
  }
  runApp(AdminApp(backend: backend));
}

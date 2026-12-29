import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app.dart';
import 'app_state.dart';
import 'config.dart';
import 'data/backend.dart';
import 'data/demo_backend.dart';
import 'data/supabase_backend.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  final Backend backend;
  if (supabaseUrl.isEmpty) {
    backend = DemoBackend();
  } else {
    await Supabase.initialize(url: supabaseUrl, publishableKey: supabaseKey);
    backend = SupabaseBackend(Supabase.instance.client);
  }
  final state = AppState(
    backend,
    prefs,
    openDemo: backend is DemoBackend ? null : ({required inside}) => openDemo(prefs, inside: inside),
  );
  runApp(CampusApp(state: state));
  await state.start();
}

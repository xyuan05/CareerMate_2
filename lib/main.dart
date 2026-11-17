import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app.dart';
import 'core/constants/supabase_config.dart';
import 'providers/app_state.dart';
import 'services/authentication_service.dart';
import 'services/careermate_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (!SupabaseConfig.isConfigured) {
    runApp(const _NotConfiguredApp());
    return;
  }

  await Supabase.initialize(
    url: SupabaseConfig.url,
    publishableKey: SupabaseConfig.publishableKey,
  );
  final client = Supabase.instance.client;

  final backend = CareerMateService(client.functions);
  final authService = AuthenticationService(client.auth);

  runApp(
    MultiProvider(
      providers: [
        Provider<CareerMateService>.value(value: backend),
        ChangeNotifierProvider(
          create: (_) => AppState(auth: authService, backend: backend),
        ),
      ],
      child: const CareerMateApp(),
    ),
  );
}

/// Shown when lib/core/constants/supabase_config.dart still has placeholder values.
class _NotConfiguredApp extends StatelessWidget {
  const _NotConfiguredApp();

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        body: Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'CareerMate is not connected to Supabase yet.\n\n'
              'Set your project URL and publishable key in '
              'lib/core/constants/supabase_config.dart.',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ),
    );
  }
}

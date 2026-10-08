import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'core/config/app_config.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  final problem = AppConfig.fromEnvironment().problem;
  if (problem != null) {
    runApp(ConfigErrorApp(message: problem));
    return;
  }

  runApp(
    // Riverpod 3 retries failing providers automatically by default; screens
    // here offer an explicit "Try again" instead, so turn that off.
    ProviderScope(retry: (_, _) => null, child: const TamilyaApp()),
  );
}

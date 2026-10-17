import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'core/config/app_config.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  _registerAssetLicenses();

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

/// Credits for bundled third-party media (shown on Flutter's licence page).
void _registerAssetLicenses() {
  LicenseRegistry.addLicense(() async* {
    yield const LicenseEntryWithLineBreaks(
      ['Welcome photo'],
      '"Chennai-Skyline-from-Mount" by Karthikeyan321, via Wikimedia Commons.\n'
      'https://commons.wikimedia.org/wiki/File:Chennai-Skyline-from-Mount.jpg\n'
      'Licensed under CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). '
      'Cropped and resized; faded in the app.',
    );
  });
}

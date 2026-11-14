import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tamilya/app.dart';
import 'package:tamilya/core/i18n/i18n.dart';
import 'package:tamilya/core/i18n/ta_strings.dart';
import 'package:tamilya/core/utils/date_utils.dart';

import 'helpers/fakes.dart';

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));
  tearDown(() => debugSetLanguage(AppLanguage.en));

  test('tr falls back to English for unknown strings', () {
    expect(tr('Totally unknown string'), 'Totally unknown string');
  });

  test('dictionary values are non-empty and keys have no placeholders', () {
    for (final MapEntry(:key, :value) in taStrings.entries) {
      expect(value.trim(), isNotEmpty, reason: key);
      expect(key.contains(r'$'), isFalse, reason: key);
    }
  });

  testWidgets('switching to Tamil translates the shell and dates', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: signedInOverrides(testUser),
        child: const TamilyaApp(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.widgetWithText(NavigationDestination, 'Home'), findsOneWidget);

    await tester.tap(find.byTooltip('Account'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('தமிழ்'));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(NavigationDestination, 'முகப்பு'), findsOneWidget);
    expect(find.widgetWithText(NavigationDestination, 'ரீல்கள்'), findsOneWidget); // Reels (Jobs is under More)
    expect(find.text('சமூக ஓட்டம்'), findsOneWidget); // Community Stream
    expect(timeAgo(DateTime.now().subtract(const Duration(hours: 3))), '3 மணி முன்');
    expect(dayGroupLabel(DateTime.now()), 'இன்று');

    // And back to English (the menu tooltip is translated too).
    await tester.tap(find.byTooltip('கணக்கு'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(NavigationDestination, 'Home'), findsOneWidget);
  });
}

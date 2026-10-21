import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tamilya/app.dart';
import 'package:tamilya/features/auth/domain/entities/auth_entities.dart';
import 'package:tamilya/features/auth/presentation/controllers/auth_controller.dart';

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  testWidgets('no stored token: splash → greeting → login validation', (tester) async {
    await tester.pumpWidget(
      ProviderScope(retry: (_, _) => null, child: const TamilyaApp()),
    );
    await tester.pumpAndSettle();

    // Greeting
    expect(find.text('Tamilya'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Login'), findsOneWidget);
    expect(find.widgetWithText(OutlinedButton, 'Create account'), findsOneWidget);

    // Login — submitting empty fields shows client-side errors, no request.
    await tester.tap(find.widgetWithText(FilledButton, 'Login'));
    await tester.pumpAndSettle();
    expect(find.text('Welcome back'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Login'));
    await tester.pump();
    expect(find.text('Username or email is required'), findsOneWidget);
    expect(find.text('Password is required'), findsOneWidget);

    // Back to greeting.
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(OutlinedButton, 'Create account'), findsOneWidget);
  });

  testWidgets('guest screens fit a small phone with large text in dark mode', (tester) async {
    tester.view
      ..physicalSize = const Size(320, 640)
      ..devicePixelRatio = 1.0
      ..platformDispatcher.textScaleFactorTestValue = 1.3
      ..platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.view.reset);
    addTearDown(tester.view.platformDispatcher.clearAllTestValues);

    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          countriesProvider.overrideWith((ref) async => const [
                Country(id: 1, name: 'India', iso2: 'IN', dialCode: '+91', flagEmoji: ''),
                Country(id: 2, name: 'United Kingdom', iso2: 'GB', dialCode: '+44', flagEmoji: ''),
              ]),
        ],
        child: const TamilyaApp(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Tamilya'), findsOneWidget);

    // On a short screen the greeting scrolls; the buttons sit below the fold.
    await tester.ensureVisible(find.widgetWithText(OutlinedButton, 'Create account'));
    await tester.tap(find.widgetWithText(OutlinedButton, 'Create account'));
    await tester.pumpAndSettle();
    // Step 1: country, with the default pre-selected.
    expect(find.text('Where do you live?'), findsOneWidget);
    expect(find.textContaining('India'), findsWidgets);
    await tester.ensureVisible(find.widgetWithText(FilledButton, 'Continue'));
    await tester.tap(find.widgetWithText(FilledButton, 'Continue'));
    await tester.pumpAndSettle();

    // Step 2: the dial code comes from the chosen country.
    expect(find.text('Create account'), findsOneWidget);
    expect(find.text('+91'), findsOneWidget);

    // Submit the empty form: every validator fires, nothing overflows.
    await tester.ensureVisible(find.widgetWithText(FilledButton, 'Send code'));
    await tester.tap(find.widgetWithText(FilledButton, 'Send code'));
    await tester.pumpAndSettle();
    expect(find.text('Display name is required'), findsOneWidget);
    expect(find.text('Username is required'), findsOneWidget);

    // Back steps to the country, then out to the welcome screen.
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('Where do you live?'), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.widgetWithText(FilledButton, 'Login'));
    await tester.tap(find.widgetWithText(FilledButton, 'Login'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Forgot password?'));
    await tester.tap(find.text('Forgot password?'));
    await tester.pumpAndSettle();
    expect(find.text('Forgot password'), findsOneWidget);
  });
}

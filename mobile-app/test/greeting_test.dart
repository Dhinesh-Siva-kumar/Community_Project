import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tamilya/app.dart';

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  Future<void> pumpApp(WidgetTester tester, Size size) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(retry: (_, _) => null, child: const TamilyaApp()));
    await tester.pumpAndSettle();
  }

  testWidgets('welcome shows the photo header, headline and actions', (tester) async {
    await pumpApp(tester, const Size(390, 844));

    expect(find.text('Tamilya'), findsOneWidget);
    expect(find.text('Connecting people across the world'), findsOneWidget);
    expect(find.text('EN'), findsOneWidget);
    expect(find.text('தமிழ்'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Login'), findsOneWidget);
    expect(find.widgetWithText(OutlinedButton, 'Create account'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('starts in the light theme even when the device is dark', (tester) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    await pumpApp(tester, const Size(390, 844));

    final context = tester.element(find.text('Tamilya'));
    expect(Theme.of(context).brightness, Brightness.light);
  });

  testWidgets('small phone with large text scrolls to the actions without overflow', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pumpApp(tester, const Size(320, 640));

    expect(find.text('Tamilya'), findsOneWidget);
    await tester.ensureVisible(find.widgetWithText(OutlinedButton, 'Create account'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('language switch translates the welcome', (tester) async {
    await pumpApp(tester, const Size(390, 844));

    await tester.tap(find.text('தமிழ்'));
    await tester.pumpAndSettle();
    expect(find.text('உலகெங்கும் மக்களை இணைக்கிறோம்'), findsOneWidget);

    // And back via the other segment.
    await tester.tap(find.text('EN'));
    await tester.pumpAndSettle();
    expect(find.text('Connecting people across the world'), findsOneWidget);
  });
}

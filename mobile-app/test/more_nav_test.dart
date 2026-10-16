import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tamilya/app.dart';

import 'helpers/fakes.dart';

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  Future<void> tap(WidgetTester tester, Finder f) async {
    await tester.ensureVisible(f);
    await tester.pumpAndSettle();
    await tester.tap(f);
    await tester.pumpAndSettle();
  }

  int selectedTab(WidgetTester tester) => tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex;

  testWidgets('pages opened from More keep the bottom bar with More active', (tester) async {
    await tester.pumpWidget(
      ProviderScope(retry: (_, _) => null, overrides: signedInOverrides(testUser), child: const TamilyaApp()),
    );
    await tester.pumpAndSettle();
    expect(selectedTab(tester), 0); // Home

    for (final page in ['Events', 'My posts', 'Student Connect']) {
      await tap(tester, find.widgetWithText(NavigationDestination, 'More'));
      await tap(tester, find.descendant(of: find.byType(BottomSheet), matching: find.text(page)));
      expect(find.widgetWithText(AppBar, page), findsOneWidget);
      expect(selectedTab(tester), 4, reason: page); // More

      // More again: the sheet highlights the page we are on.
      await tap(tester, find.widgetWithText(NavigationDestination, 'More'));
      final tile = find.descendant(of: find.byType(BottomSheet), matching: find.text(page));
      expect(tester.getSemantics(tile), isSemantics(isSelected: true), reason: page);
      Navigator.of(tester.element(tile)).pop();
      await tester.pumpAndSettle();

      // A tab jumps back into the shell.
      await tap(tester, find.widgetWithText(NavigationDestination, 'Home'));
      expect(selectedTab(tester), 0);
      expect(find.text('Your Activity'), findsOneWidget);
    }
  });
}

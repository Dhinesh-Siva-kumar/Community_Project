import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:tamilya/features/profile/data/profile_repository_impl.dart';
import 'package:tamilya/features/profile/presentation/change_password_screen.dart';

import '../helpers/fakes.dart';

void main() {
  testWidgets('change password: validates, then sends current and new password', (tester) async {
    final repo = FakeProfileRepository(testUser);
    final router = GoRouter(routes: [
      GoRoute(path: '/', builder: (_, _) => const Scaffold(body: Text('profile'))),
      GoRoute(path: '/password', builder: (_, _) => const ChangePasswordScreen()),
    ]);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [profileRepositoryProvider.overrideWithValue(repo)],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    unawaited(router.push('/password'));
    await tester.pumpAndSettle();

    final fields = find.byType(TextFormField);
    final submit = find.widgetWithText(FilledButton, 'Change password');

    // Nothing entered: nothing is sent.
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(find.text('Enter your current password'), findsOneWidget);
    expect(repo.lastPasswordChange, isNull);

    // A new password equal to the current one is refused.
    await tester.enterText(fields.at(0), 'Same#Pass1');
    await tester.enterText(fields.at(1), 'Same#Pass1');
    await tester.enterText(fields.at(2), 'Same#Pass1');
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(find.text('The new password must be different from the current one'), findsOneWidget);
    expect(repo.lastPasswordChange, isNull);

    await tester.enterText(fields.at(1), 'New#Pass22');
    await tester.enterText(fields.at(2), 'New#Pass22');
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(repo.lastPasswordChange, (current: 'Same#Pass1', next: 'New#Pass22'));
    expect(find.text('profile'), findsOneWidget); // popped back to the profile
  });
}

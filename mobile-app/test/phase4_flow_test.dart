import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tamilya/app.dart';
import 'package:tamilya/features/listings/domain/listing.dart';

import 'helpers/fakes.dart';

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  Future<FakeListingsRepository> pumpApp(WidgetTester tester) async {
    final listings = FakeListingsRepository();
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: signedInOverrides(testUser, listings: listings),
        child: const TamilyaApp(),
      ),
    );
    await tester.pumpAndSettle();
    return listings;
  }

  Future<void> tap(WidgetTester tester, Finder f) async {
    await tester.ensureVisible(f);
    await tester.pumpAndSettle();
    await tester.tap(f);
    await tester.pumpAndSettle();
  }

  testWidgets('jobs: filter, save, Saved scope, detail with interest', (tester) async {
    final listings = await pumpApp(tester);
    // Jobs moved from the tab bar to More when Reels took its tab.
    await tap(tester, find.widgetWithText(NavigationDestination, 'More'));
    await tap(tester, find.descendant(of: find.byType(BottomSheet), matching: find.text('Jobs')));

    expect(find.text('Delivery Driver'), findsOneWidget);
    expect(find.text('Tamil Teacher'), findsOneWidget);

    await tap(tester, find.widgetWithText(FilterChip, 'Part-time'));
    expect(find.text('Delivery Driver'), findsNothing);
    expect(listings.queries.last.$2.filters['jobType'], 'Part-time');
    await tap(tester, find.widgetWithText(FilterChip, 'Part-time')); // clear
    expect(find.text('Delivery Driver'), findsOneWidget);

    await tap(tester, find.byTooltip('Save').first);
    expect(listings.saved, {'j1'});

    await tap(tester, find.descendant(of: find.byType(SegmentedButton<ListingScope>), matching: find.text('Saved')));
    expect(find.text('Delivery Driver'), findsOneWidget);
    expect(find.text('Tamil Teacher'), findsNothing);

    await tap(tester, find.text('Delivery Driver'));
    expect(find.text('Drive and deliver parcels across Chennai.'), findsOneWidget);
    expect(find.text('20,000 – 30,000 INR'), findsOneWidget);
    expect(find.byIcon(Icons.bookmark), findsOneWidget); // saved state carried over

    await tap(tester, find.text("I'm interested"));
    expect(find.text('Interested'), findsOneWidget);
    expect(listings.interested, {'j1'});

    // Unsave from detail: the Saved list behind it drops the job.
    await tap(tester, find.byTooltip('Remove from saved'));
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Delivery Driver'), findsNothing);
  });

  testWidgets('business: category chips and detail hours + contact', (tester) async {
    await pumpApp(tester);
    await tap(tester, find.widgetWithText(NavigationDestination, 'Business'));

    expect(find.widgetWithText(FilterChip, 'Grocery'), findsOneWidget);
    await tap(tester, find.text('Anna Stores'));
    expect(find.text('Monday'), findsOneWidget);
    expect(find.text('09:00 – 21:00'), findsOneWidget);
    expect(find.text('Tuesday'), findsOneWidget);
    expect(find.text('Closed'), findsNWidgets(6));
    expect(find.widgetWithText(OutlinedButton, 'Call'), findsOneWidget);
  });

  testWidgets('events from More, upcoming/past chips, detail links', (tester) async {
    final listings = await pumpApp(tester);
    await tap(tester, find.widgetWithText(NavigationDestination, 'More'));
    await tap(tester, find.descendant(of: find.byType(BottomSheet), matching: find.text('Events')));

    expect(find.widgetWithText(AppBar, 'Events'), findsOneWidget);
    expect(find.text('Pongal Meetup'), findsOneWidget);
    expect(listings.queries.last.$2.filters['status'], 'upcoming');

    await tap(tester, find.widgetWithText(FilterChip, 'Past'));
    expect(listings.queries.last.$2.filters['status'], 'completed');
    await tap(tester, find.widgetWithText(FilterChip, 'Upcoming'));

    await tap(tester, find.text('Pongal Meetup'));
    expect(find.text('Join online'), findsOneWidget);
    expect(find.textContaining('Mon, 12 Oct 2026 · 18:00'), findsOneWidget);
  });

  testWidgets('home job row opens the job detail', (tester) async {
    await pumpApp(tester);
    await tester.dragUntilVisible(find.text('Delivery Driver'), find.byType(Scrollable).first, const Offset(0, -300));
    await tester.pumpAndSettle();
    await tap(tester, find.text('Delivery Driver'));
    expect(find.text('Apply'), findsOneWidget);
  });

  testWidgets('listings fit a small phone with large text in dark mode', (tester) async {
    tester.view
      ..physicalSize = const Size(320, 640)
      ..devicePixelRatio = 1.0
      ..platformDispatcher.textScaleFactorTestValue = 1.3
      ..platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.view.reset);
    addTearDown(tester.view.platformDispatcher.clearAllTestValues);

    await pumpApp(tester);
    // Jobs moved from the tab bar to More when Reels took its tab.
    await tap(tester, find.widgetWithText(NavigationDestination, 'More'));
    await tap(tester, find.descendant(of: find.byType(BottomSheet), matching: find.text('Jobs')));
    await tap(tester, find.text('Delivery Driver'));
    await tester.drag(find.byType(ListView).last, const Offset(0, -2000));
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tap(tester, find.widgetWithText(NavigationDestination, 'Business'));
    await tap(tester, find.text('Anna Stores'));
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}

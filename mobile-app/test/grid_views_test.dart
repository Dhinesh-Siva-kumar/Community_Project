import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tamilya/app.dart';
import 'package:tamilya/features/auth/domain/entities/app_user.dart';
import 'package:tamilya/features/community/presentation/widgets/community_grid_tile.dart';
import 'package:tamilya/features/listings/presentation/widgets/listing_cards.dart';

import 'helpers/fakes.dart';

/// Grid / list views on every browse page, on a phone with large text in
/// dark mode (the layout must never overflow).
void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  void phone(WidgetTester tester, {double width = 390}) {
    tester.view
      ..physicalSize = Size(width, 844)
      ..devicePixelRatio = 1.0
      ..platformDispatcher.textScaleFactorTestValue = 1.5
      ..platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.view.reset);
    addTearDown(tester.view.platformDispatcher.clearAllTestValues);
  }

  Future<void> pump(WidgetTester tester, AppUser user, {FakeListingsRepository? listings, FakeAdminToolsRepository? adminTools}) async {
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: signedInOverrides(user, listings: listings, adminTools: adminTools),
        child: const TamilyaApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder f) async {
    await tester.ensureVisible(f);
    await tester.pumpAndSettle();
    await tester.tap(f);
    await tester.pumpAndSettle();
  }

  Future<void> openMore(WidgetTester tester, String item) async {
    await tap(tester, find.widgetWithText(NavigationDestination, 'More'));
    await tap(tester, find.descendant(of: find.byType(BottomSheet), matching: find.text(item)));
  }

  testWidgets('jobs open as a two-column grid; save from the cover; switch to list', (tester) async {
    phone(tester);
    final listings = FakeListingsRepository();
    await pump(tester, testUser, listings: listings);
    await tap(tester, find.widgetWithText(NavigationDestination, 'Jobs'));

    final tiles = find.byType(ListingGridTile);
    expect(tiles, findsNWidgets(2));
    expect(tester.getTopLeft(tiles.first).dy, tester.getTopLeft(tiles.last).dy);
    expect(tester.getSize(tiles.first).height, tester.getSize(tiles.last).height);
    expect(find.text('20,000 – 30,000 INR'), findsOneWidget); // salary pill
    expect(tester.takeException(), isNull);

    await tap(tester, find.byTooltip('Save').first);
    expect(listings.saved, {'j1'});
    expect(find.byTooltip('Remove from saved'), findsOneWidget);

    await tap(tester, find.byTooltip('Show as list'));
    expect(find.byType(ListingGridTile), findsNothing);
    expect(find.byType(ListingCard), findsNWidgets(2));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('business and events grids fit; very small phones use one column', (tester) async {
    phone(tester, width: 320);
    await pump(tester, testUser);
    await tap(tester, find.widgetWithText(NavigationDestination, 'Business'));
    expect(find.byType(ListingGridTile), findsWidgets);
    expect(find.text('Anna Stores'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await openMore(tester, 'Events');
    final tile = find.byType(ListingGridTile);
    expect(tile, findsOneWidget);
    // One column on a 320 px phone: the card spans the content width.
    expect(tester.getSize(tile).width, greaterThan(250));
    expect(find.text('OCT'), findsOneWidget); // date tile on the cover
    expect(find.text('Pongal Meetup'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('student connect discover: profile cards with View profile', (tester) async {
    phone(tester);
    await pump(tester, testUser);
    await openMore(tester, 'Student Connect');

    expect(find.text('Divya'), findsOneWidget);
    expect(find.widgetWithText(OutlinedButton, 'View profile'), findsWidgets);
    expect(tester.takeException(), isNull);

    await tap(tester, find.widgetWithText(OutlinedButton, 'View profile').first);
    expect(find.text('Happy to help with applications.'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tap(tester, find.byTooltip('Show as list'));
    expect(find.widgetWithText(OutlinedButton, 'View profile'), findsNothing);
    expect(find.text('Divya'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('admin pages keep the list by default and offer the grid', (tester) async {
    phone(tester);
    await pump(tester, testAdmin, adminTools: FakeAdminToolsRepository());
    await tap(tester, find.widgetWithText(NavigationDestination, 'Community'));

    expect(find.byType(CommunityGridTile), findsNothing);
    await tap(tester, find.byTooltip('Show as grid'));
    expect(find.byType(CommunityGridTile), findsWidgets);
    expect(find.text('Active'), findsWidgets);
    expect(find.byTooltip('Actions'), findsWidgets);
    expect(tester.takeException(), isNull);

    await openMore(tester, 'Jobs');
    expect(find.byType(ListingCard), findsWidgets);
    await tap(tester, find.byTooltip('Show as grid'));
    expect(find.byType(ListingGridTile), findsWidgets);
    expect(find.byTooltip('Save'), findsNothing); // no bookmarks for admins
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}

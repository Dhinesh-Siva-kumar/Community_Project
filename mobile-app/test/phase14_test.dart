import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tamilya/app.dart';
import 'package:tamilya/features/listings/data/listings_repository_impl.dart';
import 'package:tamilya/features/listings/domain/listing.dart';

import 'helpers/api_harness.dart';
import 'helpers/fakes.dart';

void main() {
  test('category CRUD requests', () async {
    registerFallbackValue(RequestOptions());
    final api = ApiHarness();
    await api.signIn();
    final repo = ListingsRepositoryImpl(api.dio);
    api
      ..on('GET /business/categories', [
        (200, [
          {'id': 'k1', 'name': 'Grocery', 'isActive': false, 'displayOrder': 2, 'isCritical': true, '_count': {'businesses': 3}},
        ]),
      ])
      ..on('POST /events/categories', [(201, {'id': 'e9'})])
      ..on('PUT /business/categories/k1', [(200, {'id': 'k1'})])
      ..on('DELETE /business/categories/k1', [(200, {'message': 'ok'})]);

    final c = (await repo.categories(ListingKind.business, activeOnly: false)).single;
    expect(api.requests.last.queryParameters, isEmpty);
    expect((c.isActive, c.displayOrder, c.isCritical, c.count), (false, 2, true, 3));
    await repo.saveCategory(ListingKind.events, {'name': 'Music'});
    expect(ApiHarness.bodyOf(api.requests.last), {'name': 'Music'});
    await repo.saveCategory(ListingKind.business, {'isActive': true}, id: 'k1');
    expect(api.requests.last.method, 'PUT');
    await repo.deleteCategory(ListingKind.business, 'k1');
    expect(api.requests.last.method, 'DELETE');
  });

  group('admin screens', () {
    setUp(() => FlutterSecureStorage.setMockInitialValues({}));

    Future<FakeListingsRepository> pumpAdmin(WidgetTester tester) async {
      tester.view
        ..physicalSize = const Size(800, 2000)
        ..devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final listings = FakeListingsRepository();
      await tester.pumpWidget(ProviderScope(
        retry: (_, _) => null,
        overrides: signedInOverrides(testAdmin, listings: listings),
        child: const TamilyaApp(),
      ));
      await tester.pumpAndSettle();
      return listings;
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

    testWidgets('admin jobs: status filter, add, delete any job', (tester) async {
      final listings = await pumpAdmin(tester);
      await openMore(tester, 'Jobs');

      await tap(tester, find.widgetWithText(FilterChip, 'Pending approval'));
      expect(listings.queries.last.$2.filters['approvalStatus'], 'PENDING');
      await tap(tester, find.widgetWithText(FilterChip, 'Pending approval'));

      expect(find.text('Add'), findsOneWidget);
      await tap(tester, find.text('Tamil Teacher')); // not the admin's own job
      await tap(tester, find.byTooltip('Manage'));
      await tap(tester, find.text('Delete'));
      await tap(tester, find.descendant(of: find.byType(AlertDialog), matching: find.text('Delete')));
      expect(listings.deleted.single, (ListingKind.jobs, 'j2'));
    });

    testWidgets('business categories: add, disable, delete', (tester) async {
      final listings = await pumpAdmin(tester);
      await openMore(tester, 'Business');
      await tap(tester, find.text('Categories'));
      expect(find.text('Grocery'), findsOneWidget);

      await tap(tester, find.text('Add category'));
      await tester.enterText(find.widgetWithText(TextField, 'Name'), 'Restaurants');
      await tap(tester, find.text('Save'));
      expect(listings.categoryWrites.last, 'create:Restaurants:true');

      await tap(tester, find.byType(Switch).first);
      expect(listings.categoryWrites.last, 'update:k1:null:false');

      await tap(tester, find.byTooltip('Delete'));
      await tap(tester, find.descendant(of: find.byType(AlertDialog), matching: find.text('Delete')));
      expect(listings.categoryWrites.last, 'delete:k1');
    });
  });
}

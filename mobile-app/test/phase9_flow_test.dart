import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tamilya/app.dart';
import 'package:tamilya/features/community/domain/entities/community.dart';
import 'package:tamilya/features/community/presentation/controllers/community_controllers.dart';
import 'package:tamilya/features/listings/domain/listing.dart';

import 'helpers/fakes.dart';

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  Future<void> pumpApp(
    WidgetTester tester, {
    FakeCommunityRepository? communities,
    FakeListingsRepository? listings,
  }) async {
    tester.view
      ..physicalSize = const Size(800, 2400)
      ..devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: signedInOverrides(testUser, communities: communities, listings: listings),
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

  Finder field(String label) => find.widgetWithText(TextFormField, label);

  Future<void> pickCountry(WidgetTester tester) async {
    await tap(tester, find.widgetWithText(InputDecorator, 'Country *'));
    await tap(tester, find.text('India').last);
  }

  testWidgets('new community needs an image and categories; edit saves the full set', (tester) async {
    final repo = FakeCommunityRepository()
      ..mine.add(const Community(
        id: 'm1',
        name: 'Salem Runners',
        description: 'We run',
        image: '/uploads/communities/s.png',
        status: 'NEEDS_INFO',
        rejectionReason: 'Add rules',
        countryId: 99,
        country: 'India',
        interestIds: [3],
        isPrivate: true,
      ));
    await pumpApp(tester, communities: repo);
    await tap(tester, find.widgetWithText(NavigationDestination, 'Community'));

    await tap(tester, find.text('New community'));
    await tester.enterText(field('Community name *'), 'Madurai Readers');
    await tester.enterText(field('Description *'), 'Book club');
    await tap(tester, find.text('Create community'));
    expect(find.text('Categories (up to 3) is required'), findsOneWidget);
    expect(find.text('Country is required'), findsOneWidget);

    await tap(tester, find.widgetWithText(InputDecorator, 'Categories (up to 3) *'));
    await tap(tester, find.widgetWithText(CheckboxListTile, 'Culture'));
    await tap(tester, find.text('Done'));
    await pickCountry(tester);
    await tap(tester, find.text('Create community'));
    expect(find.text('Please add a community image.'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tap(tester, find.descendant(of: find.byType(SegmentedButton<CommunityScope>), matching: find.text('Mine')));
    expect(find.text('Needs more info'), findsOneWidget);
    expect(find.text('Admin note: Add rules'), findsOneWidget);

    await tap(tester, find.widgetWithText(TextButton, 'Edit'));
    expect(find.textContaining('Admin asked for changes: Add rules'), findsOneWidget);
    await tap(tester, find.text('Add rule'));
    await tester.enterText(field('Rule 1'), 'No spam');
    await tester.enterText(field('Community name *'), 'Salem Runners Club');
    await tap(tester, find.text('Save changes'));

    final input = repo.saved.single;
    expect(input.name, 'Salem Runners Club');
    expect(input.rules, ['No spam']);
    expect(input.interestIds, [3]);
    expect(input.image, '/uploads/communities/s.png');
    expect(find.text('Community updated'), findsOneWidget);
  });

  testWidgets('edit my post from My posts', (tester) async {
    final repo = FakeCommunityRepository();
    await pumpApp(tester, communities: repo);
    await tap(tester, find.widgetWithText(NavigationDestination, 'Community'));
    await tap(tester, find.text('Tamil Coders')); // joined community
    await tap(tester, find.text('New post'));
    await tester.enterText(find.byType(TextFormField), 'First draft of my post');
    await tap(tester, find.widgetWithText(FilledButton, 'Post'));
    await tap(tester, find.text('My posts'));

    await tap(tester, find.widgetWithText(TextButton, 'Edit'));
    expect(find.text('Edit post'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField), 'Final version of my post');
    await tap(tester, find.text('Save changes'));

    expect(repo.edits.single.$2, 'Final version of my post');
    expect(find.text('Post updated'), findsOneWidget);
    expect(find.text('Final version of my post'), findsOneWidget);
  });

  testWidgets('post a job: required fields, then submitted to review', (tester) async {
    final listings = FakeListingsRepository();
    await pumpApp(tester, listings: listings);
    // Jobs moved from the tab bar to More when Reels took its tab.
    await tap(tester, find.widgetWithText(NavigationDestination, 'More'));
    await tap(tester, find.descendant(of: find.byType(BottomSheet), matching: find.text('Jobs')));
    await tap(tester, find.text('Post a job'));

    await tap(tester, find.text('Submit for review'));
    expect(find.text('Job title is required'), findsOneWidget);
    expect(listings.savedForms, isEmpty);

    await tester.enterText(field('Job title *'), 'Tamil Tutor');
    await tester.enterText(field('Job description *'), 'Teach Tamil to kids on weekends.');
    await tap(tester, find.widgetWithText(ChoiceChip, 'Part-time'));
    await tap(tester, find.widgetWithText(ChoiceChip, 'Remote'));
    await tester.enterText(field('Skills (comma separated)'), 'Tamil, Teaching');
    await pickCountry(tester);
    await tap(tester, find.text('Submit for review'));

    final (kind, id, fields, _) = listings.savedForms.single;
    expect(kind, ListingKind.jobs);
    expect(id, isNull);
    expect(fields['title'], 'Tamil Tutor');
    expect(fields['jobType'], 'Part-time');
    expect(fields['workMode'], 'Remote');
    expect(fields['skills'], ['Tamil', 'Teaching']);
    expect(fields.containsKey('cityId'), isFalse); // remote jobs drop the city
    expect(find.textContaining('an admin will review it'), findsOneWidget);
  });

  testWidgets('business form: at least one contact method', (tester) async {
    final listings = FakeListingsRepository();
    await pumpApp(tester, listings: listings);
    await tap(tester, find.widgetWithText(NavigationDestination, 'Business'));
    await tap(tester, find.text('Add business'));

    await tester.enterText(field('Business name *'), 'Kumar Bakery');
    await tap(tester, find.widgetWithText(InputDecorator, 'Category *'));
    await tap(tester, find.text('Grocery').last);
    await tester.enterText(field('Description *'), 'Fresh bread every morning.');
    await tester.enterText(field('Street address *'), '12 Main Road');
    await pickCountry(tester);
    await tap(tester, find.widgetWithText(InputDecorator, 'State / Region'));
    await tap(tester, find.text('Tamil Nadu'));
    await tap(tester, find.widgetWithText(InputDecorator, 'City *'));
    await tap(tester, find.text('Chennai'));
    await tap(tester, find.text('Submit for review'));
    expect(find.textContaining('at least one contact method'), findsOneWidget);

    await tester.enterText(field('Phone'), '+91 98000 00000');
    await tap(tester, find.text('Submit for review'));
    final fields = listings.savedForms.single.$3;
    expect(fields['cityId'], 70);
    expect(fields['city'], 'Chennai');
    expect(fields['categoryId'], 'k1');
    expect((fields['openingHoursJson']! as Map)['mode'], 'SAME');
  });

  testWidgets('owner can delete their job from its page', (tester) async {
    final listings = FakeListingsRepository();
    await pumpApp(tester, listings: listings);
    // Jobs moved from the tab bar to More when Reels took its tab.
    await tap(tester, find.widgetWithText(NavigationDestination, 'More'));
    await tap(tester, find.descendant(of: find.byType(BottomSheet), matching: find.text('Jobs')));
    await tap(tester, find.text('Delivery Driver'));

    await tap(tester, find.byTooltip('Manage'));
    await tap(tester, find.text('Delete'));
    await tap(tester, find.descendant(of: find.byType(AlertDialog), matching: find.text('Delete')));
    expect(listings.deleted.single, (ListingKind.jobs, 'j1'));

    // Someone else's job has no Manage menu.
    await tap(tester, find.text('Tamil Teacher'));
    expect(find.byTooltip('Manage'), findsNothing);
  });
}

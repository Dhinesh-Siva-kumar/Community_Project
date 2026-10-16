import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tamilya/app.dart';
import 'package:tamilya/features/approval/domain/approval_repository.dart';
import 'package:tamilya/features/auth/domain/entities/app_user.dart';
import 'package:tamilya/features/community/presentation/controllers/community_controllers.dart';
import 'package:tamilya/features/community/presentation/widgets/community_card.dart';
import 'package:tamilya/features/community/presentation/widgets/community_grid_tile.dart';
import 'package:tamilya/features/feed/domain/entities/post.dart';
import 'package:tamilya/features/home/domain/entities/home_entities.dart';

import 'helpers/fakes.dart';

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  Future<void> pumpApp(
    WidgetTester tester,
    AppUser user, {
    FakeCommunityRepository? communities,
    FakeNotificationsRepository? notifications,
    FakeApprovalRepository? approval,
    FakeHomeRepository? home,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: signedInOverrides(
          user,
          home: home,
          communities: communities,
          notifications: notifications,
          approval: approval,
        ),
        child: const TamilyaApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Scrolls [f] into view (small screens) and taps it.
  Future<void> tapVisible(WidgetTester tester, Finder f) async {
    await tester.ensureVisible(f);
    await tester.pumpAndSettle();
    await tester.tap(f);
    await tester.pumpAndSettle();
  }

  Future<void> tapTab(WidgetTester tester, String label) async {
    await tester.tap(find.widgetWithText(NavigationDestination, label));
    await tester.pumpAndSettle();
  }

  group('community', () {
    testWidgets('list: all / joined / trending / search', (tester) async {
      final repo = FakeCommunityRepository();
      await pumpApp(tester, testUser, communities: repo);
      await tapTab(tester, 'Community');

      expect(find.text('Chennai Tamils'), findsOneWidget);
      expect(find.text('Tamil Coders'), findsOneWidget);

      Finder segment(String label) =>
          find.descendant(of: find.byType(SegmentedButton<CommunityScope>), matching: find.text(label));
      await tester.tap(segment('Joined'));
      await tester.pumpAndSettle();
      expect(find.text('Chennai Tamils'), findsNothing);
      expect(find.text('Tamil Coders'), findsOneWidget);

      await tester.tap(segment('Trending'));
      await tester.pumpAndSettle();
      expect(repo.lastFilters['sortBy'], 'members');
      expect(find.text('Chennai Tamils'), findsOneWidget);

      await tester.tap(segment('All'));
      await tester.pumpAndSettle();
      expect(repo.lastFilters.containsKey('sortBy'), isFalse);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'chennai');
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      expect(find.text('Chennai Tamils'), findsOneWidget);
      expect(find.text('Tamil Coders'), findsNothing);
    });

    testWidgets('join, write a post, see it pending in My posts', (tester) async {
      final repo = FakeCommunityRepository();
      await pumpApp(tester, testUser, communities: repo);
      await tapTab(tester, 'Community');

      await tester.tap(find.text('Chennai Tamils'));
      await tester.pumpAndSettle();
      expect(find.text('41 members · 2 posts'), findsOneWidget);
      expect(find.text('New post'), findsNothing);

      await tester.tap(find.widgetWithText(FilledButton, 'Join'));
      await tester.pumpAndSettle();
      expect(find.descendant(of: find.byType(SnackBar), matching: find.text('Welcome to Chennai Tamils!')),
          findsOneWidget);
      expect(find.widgetWithText(OutlinedButton, 'Joined'), findsOneWidget);
      expect(find.text('42 members · 2 posts'), findsOneWidget);

      await tester.tap(find.text('New post'));
      await tester.pumpAndSettle();
      expect(find.text('Posting in Chennai Tamils'), findsOneWidget);

      // Empty post is rejected on the client.
      await tapVisible(tester, find.widgetWithText(FilledButton, 'Post'));
      expect(find.text('Write something to post'), findsOneWidget);
      expect(repo.created, isEmpty);

      await tester.tap(find.widgetWithText(ChoiceChip, 'Enquiry'));
      await tester.enterText(find.byType(TextFormField), 'Any good Tamil schools nearby?');
      await tapVisible(tester, find.widgetWithText(FilledButton, 'Post'));

      expect(repo.created.single.type, PostType.enquiry);
      expect(find.text('Post submitted — it will appear after approval.'), findsOneWidget);

      await tester.tap(find.text('My posts'));
      await tester.pumpAndSettle();
      expect(find.text('Any good Tamil schools nearby?'), findsOneWidget);
      expect(find.text('Pending approval'), findsOneWidget);
    });

    testWidgets('members and about tabs', (tester) async {
      await pumpApp(tester, testUser);
      await tapTab(tester, 'Community');
      await tester.tap(find.text('Chennai Tamils'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Members'));
      await tester.pumpAndSettle();
      expect(find.text('Priya S'), findsOneWidget);

      await tester.tap(find.text('About'));
      await tester.pumpAndSettle();
      expect(find.text('1. Be kind'), findsOneWidget);
      expect(find.text('Arun'), findsOneWidget);
    });
  });

  group('notifications', () {
    testWidgets('filter, open a post, mark all read', (tester) async {
      final notifications = FakeNotificationsRepository();
      await pumpApp(tester, testUser, notifications: notifications);

      // Bell badge shows the unread count (2).
      expect(find.descendant(of: find.byType(Badge), matching: find.text('2')), findsOneWidget);
      await tester.tap(find.byTooltip('Notifications (2 unread)'));
      await tester.pumpAndSettle();
      expect(find.text('Welcome to Tamilya!'), findsOneWidget);

      await tester.tap(find.widgetWithText(ChoiceChip, 'Unread'));
      await tester.pumpAndSettle();
      expect(find.text('Welcome to Tamilya!'), findsNothing);
      expect(find.text('Priya and 2 others liked your post'), findsOneWidget);

      await tester.tap(find.text('Your post has been approved.'));
      await tester.pumpAndSettle();
      expect(find.text('Welcome to Chennai Tamils!'), findsOneWidget); // post p1 content
      expect(notifications.items.first.isRead, isTrue);

      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mark all read'));
      await tester.pumpAndSettle();
      expect(notifications.items.every((n) => n.isRead), isTrue);
      expect(find.text("You're all caught up."), findsOneWidget);
    });
  });

  group('admin approval', () {
    testWidgets('approve a post, reject a community with a reason', (tester) async {
      final approval = FakeApprovalRepository();
      await pumpApp(tester, testAdmin, approval: approval);
      await tapTab(tester, 'Approval');

      expect(find.text('Posts (1)'), findsOneWidget);
      expect(find.text('Selling my bicycle, DM me'), findsOneWidget);

      await tester.tap(find.widgetWithText(FilledButton, 'Approve'));
      await tester.pumpAndSettle();
      await tester.tap(find.descendant(of: find.byType(AlertDialog), matching: find.text('Approve')));
      await tester.pumpAndSettle();
      expect(find.text('Post approved'), findsOneWidget);
      expect(find.text('No posts waiting for review.'), findsOneWidget);
      expect(approval.reviews.single, ('pp1', ReviewAction.approve, null));

      await tester.tap(find.text('Communities (2)'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Waiting for the creator to update it: Add a cover image'), findsOneWidget);
      // Only the PENDING community is actionable.
      expect(find.widgetWithText(TextButton, 'Reject'), findsOneWidget);

      await tester.tap(find.widgetWithText(TextButton, 'Reject'));
      await tester.pumpAndSettle();
      await tester.enterText(find.descendant(of: find.byType(AlertDialog), matching: find.byType(TextField)),
          'Duplicate of Madurai Runners Club');
      await tester.tap(find.descendant(of: find.byType(AlertDialog), matching: find.text('Reject')));
      await tester.pumpAndSettle();
      expect(approval.reviews.last, ('pc1', ReviewAction.reject, 'Duplicate of Madurai Runners Club'));
      expect(find.text('Madurai Runners'), findsNothing);
    });

    testWidgets('request more info needs a reason; jobs and mentor queues', (tester) async {
      final approval = FakeApprovalRepository();
      await pumpApp(tester, testAdmin, approval: approval);
      await tapTab(tester, 'Approval');

      await tester.tap(find.widgetWithText(OutlinedButton, 'More info'));
      await tester.pumpAndSettle();
      final send = find.descendant(of: find.byType(AlertDialog), matching: find.widgetWithText(FilledButton, 'Send'));
      expect(tester.widget<FilledButton>(send).onPressed, isNull);
      await tester.enterText(find.descendant(of: find.byType(AlertDialog), matching: find.byType(TextField)),
          'Which community is this for?');
      await tester.pump();
      await tester.tap(send);
      await tester.pumpAndSettle();
      expect(approval.reviews.single, ('pp1', ReviewAction.requestInfo, 'Which community is this for?'));

      await tapVisible(tester, find.text('Jobs (1)'));
      await tapVisible(tester, find.widgetWithText(FilledButton, 'Approve'));
      await tapVisible(tester, find.descendant(of: find.byType(AlertDialog), matching: find.text('Approve')));
      expect(approval.listingReviews.single.$2, 'pj1');

      await tapVisible(tester, find.text('Mentors (1)'));
      expect(find.text('Mentor bio: I help with visas'), findsOneWidget);
      await tapVisible(tester, find.widgetWithText(OutlinedButton, 'Reject'));
      await tester.enterText(find.descendant(of: find.byType(AlertDialog), matching: find.byType(TextField)), 'Not enough detail');
      await tester.pump();
      await tapVisible(tester, find.descendant(of: find.byType(AlertDialog), matching: find.text('Reject')));
      expect(approval.studentReviews.single, ('sm1', true, false, 'Not enough detail'));
    });
  });

  testWidgets('community grid: two-column cards, suggested rail, list toggle (large text, dark)', (tester) async {
    tester.view
      ..physicalSize = const Size(390, 844)
      ..devicePixelRatio = 1.0
      ..platformDispatcher.textScaleFactorTestValue = 1.5
      ..platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.view.reset);
    addTearDown(tester.view.platformDispatcher.clearAllTestValues);

    final home = FakeHomeRepository()
      ..suggestions.add(const CommunitySuggestion(id: 'c7', name: 'Madurai Makers', memberCount: 80));
    await pumpApp(tester, testUser, home: home);
    await tapTab(tester, 'Community');

    expect(find.text('Suggested for you'), findsOneWidget);
    expect(find.text('Madurai Makers'), findsOneWidget);
    final tiles = find.byType(CommunityGridTile);
    expect(tiles, findsNWidgets(2));
    // Two columns: both cards sit on the same row, at equal height.
    expect(tester.getTopLeft(tiles.first).dy, tester.getTopLeft(tiles.last).dy);
    expect(tester.getSize(tiles.first).height, tester.getSize(tiles.last).height);
    expect(find.widgetWithText(FilledButton, 'Join'), findsOneWidget);
    expect(find.widgetWithText(OutlinedButton, 'Joined'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byTooltip('Show as list'));
    await tester.pumpAndSettle();
    expect(find.byType(CommunityGridTile), findsNothing);
    expect(find.byType(CommunityCard), findsWidgets);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('new screens fit a small phone with large text in dark mode', (tester) async {
    tester.view
      ..physicalSize = const Size(320, 640)
      ..devicePixelRatio = 1.0
      ..platformDispatcher.textScaleFactorTestValue = 1.3
      ..platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.view.reset);
    addTearDown(tester.view.platformDispatcher.clearAllTestValues);

    await pumpApp(tester, testUser);
    await tapTab(tester, 'Community');
    // On a 320 px phone with large text the extended FAB spans the width;
    // scroll the card's title out from under it, like a user would.
    final cover = tester.getTopLeft(find.byType(CommunityGridTile).first) + const Offset(100, 40);
    await tester.dragFrom(cover, const Offset(0, -150));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Chennai Tamils'));
    await tester.pumpAndSettle();
    await tapVisible(tester, find.widgetWithText(FilledButton, 'Join'));
    for (final tab in ['My posts', 'Members', 'About', 'Posts']) {
      await tapVisible(tester, find.text(tab));
    }
    await tester.tap(find.text('New post'));
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Notifications (2 unread)'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox());
    await pumpApp(tester, testAdmin);
    await tapTab(tester, 'Approval');
    for (final tab in ['Communities (2)', 'Business (1)', 'Events (1)', 'Students (1)']) {
      await tapVisible(tester, find.text(tab));
    }
    expect(tester.takeException(), isNull);
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tamilya/core/theme/app_theme.dart';
import 'package:tamilya/core/utils/date_utils.dart';
import 'package:tamilya/features/community/domain/entities/community.dart';
import 'package:tamilya/features/community/presentation/widgets/community_card.dart';
import 'package:tamilya/features/community/presentation/widgets/community_grid_tile.dart';
import 'package:tamilya/features/listings/domain/listing.dart';
import 'package:tamilya/features/listings/presentation/widgets/business_cards.dart';
import 'package:tamilya/features/listings/presentation/widgets/event_cards.dart';
import 'package:tamilya/features/listings/presentation/widgets/job_cards.dart';
import 'package:tamilya/features/listings/presentation/widgets/listing_cards.dart';

void main() {
  group('date helpers', () {
    final now = DateTime(2026, 10, 12, 22, 30); // Monday night

    test('daysUntil counts calendar days', () {
      expect(daysUntil(DateTime(2026, 10, 12, 8), now: now), 0);
      expect(daysUntil(DateTime(2026, 10, 13, 1), now: now), 1);
      expect(daysUntil(DateTime(2026, 10, 17), now: now), 5);
      expect(daysUntil(DateTime(2026, 10, 10), now: now), -2);
    });

    test('relative day and days-left labels', () {
      expect(relativeDayLabel(-1), 'Past');
      expect(relativeDayLabel(0), 'Today');
      expect(relativeDayLabel(1), 'Tomorrow');
      expect(relativeDayLabel(5), 'In 5 days');
      expect(daysLeftLabel(0), 'Closes today');
      expect(daysLeftLabel(1), '1 day left');
      expect(daysLeftLabel(5), '5 days left');
    });

    test('job daysLeft ignores missing, expired and past deadlines', () {
      expect(const Job(id: 'a', title: 'A').daysLeft(now: now), isNull);
      expect(Job(id: 'b', title: 'B', applicationDeadline: DateTime(2026, 10, 15)).daysLeft(now: now), 3);
      expect(Job(id: 'c', title: 'C', applicationDeadline: DateTime(2026, 10, 15), isExpired: true).daysLeft(now: now), isNull);
      expect(Job(id: 'd', title: 'D', applicationDeadline: DateTime(2026, 10, 1)).daysLeft(now: now), isNull);
    });
  });

  group('Business.openStatus', () {
    // 2026-10-12 is a Monday, 2026-10-16 a Friday.
    const regular = Business(id: 'b', name: 'B', hours: {'MON': DayHours(open: '09:00', close: '21:00')});

    test('inside and outside the day hours', () {
      expect(regular.openStatus(DateTime(2026, 10, 12, 10)), OpenStatus.open);
      expect(regular.openStatus(DateTime(2026, 10, 12, 8, 59)), OpenStatus.closed);
      expect(regular.openStatus(DateTime(2026, 10, 12, 21)), OpenStatus.closed);
    });

    test('a day without hours is closed; no hours at all is unknown', () {
      expect(regular.openStatus(DateTime(2026, 10, 13, 10)), OpenStatus.closed);
      expect(const Business(id: 'x', name: 'X', openingHoursText: '9-5').openStatus(DateTime(2026, 10, 12, 10)), OpenStatus.unknown);
    });

    test('open 24 hours', () {
      const b = Business(id: 'b', name: 'B', hours: {'MON': DayHours(is24h: true)});
      expect(b.openStatus(DateTime(2026, 10, 12, 3)), OpenStatus.open);
    });

    test('closing after midnight carries into the next morning', () {
      const b = Business(id: 'b', name: 'B', hours: {'FRI': DayHours(open: '18:00', close: '02:00')});
      expect(b.openStatus(DateTime(2026, 10, 16, 17)), OpenStatus.closed);
      expect(b.openStatus(DateTime(2026, 10, 16, 23)), OpenStatus.open);
      expect(b.openStatus(DateTime(2026, 10, 17, 1, 30)), OpenStatus.open); // Saturday
      expect(b.openStatus(DateTime(2026, 10, 17, 3)), OpenStatus.closed);
    });
  });

  group('page-specific cards', () {
    Future<void> show(WidgetTester tester, Widget card, {Brightness brightness = Brightness.light}) async {
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: brightness == Brightness.light ? AppTheme.light : AppTheme.dark,
            home: Scaffold(body: SingleChildScrollView(padding: const EdgeInsets.all(16), child: card)),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    final soon = DateTime.now().add(const Duration(days: 5));
    final job = Job(
      id: 'j',
      title: 'Delivery Driver',
      companyName: 'Raja Travels',
      jobType: 'Full-time',
      workMode: 'On-site',
      city: 'Chennai',
      salaryMin: 20000,
      salaryMax: 30000,
      salaryCurrency: 'INR',
      expMin: 1,
      expMax: 3,
      applicationDeadline: soon,
    );

    testWidgets('each kind gets its own list and grid design', (tester) async {
      const business = Business(id: 'b', name: 'Anna Stores');
      final event = Event(id: 'e', title: 'Pongal Meetup', eventDate: DateTime(2026, 10, 12));
      for (final (listing, list, grid) in [
        (job, JobListCard, JobGridCard),
        (business, BusinessListCard, BusinessGridCard),
        (event, EventTicketCard, EventPosterCard),
      ]) {
        await show(tester, ListingCard(listing: listing, onTap: () {}));
        expect(find.byType(list), findsOneWidget);
        await show(tester, SizedBox(width: 200, height: 420, child: ListingGridTile(listing: listing, onTap: () {})));
        expect(find.byType(grid), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('job card: salary, experience and the deadline countdown', (tester) async {
      await show(tester, JobListCard(job: job, onTap: () {}, onToggleSave: () {}));
      expect(find.text('20,000 – 30,000 INR'), findsOneWidget);
      expect(find.text('1–3 yrs'), findsOneWidget);
      expect(find.text('5 days left'), findsOneWidget);
      expect(find.byTooltip('Save'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('expired jobs are dimmed and say so', (tester) async {
      await show(tester, JobListCard(job: const Job(id: 'x', title: 'Old job', isExpired: true), onTap: () {}));
      expect(find.text('Expired'), findsOneWidget);
      expect(tester.widget<Opacity>(find.byType(Opacity).first).opacity, 0.6);
    });

    testWidgets('business card: quick actions only for the contact data it has', (tester) async {
      var opened = false;
      await show(
        tester,
        BusinessListCard(
          business: const Business(id: 'b', name: 'Anna Stores', categoryName: 'Grocery', phone: '+919800000000', address: '1 Main St'),
          onTap: () => opened = true,
        ),
      );
      expect(find.text('Grocery'), findsOneWidget);
      expect(find.byTooltip('Call'), findsOneWidget);
      expect(find.byTooltip('Directions'), findsOneWidget);
      expect(find.byTooltip('WhatsApp'), findsNothing);
      await tester.tap(find.text('Anna Stores'));
      expect(opened, isTrue);
    });

    testWidgets('event ticket: date stub and relative day', (tester) async {
      final tomorrow = DateTime.now().add(const Duration(days: 1));
      await show(tester, EventTicketCard(event: Event(id: 'e', title: 'Pongal Meetup', eventDate: tomorrow, mode: 'Online'), onTap: () {}));
      expect(find.text('Tomorrow'), findsOneWidget);
      expect(find.text('${tomorrow.day}'), findsOneWidget);
      expect(find.text('Online'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('past events are dimmed with a Past pill', (tester) async {
      await show(tester, EventTicketCard(event: Event(id: 'e', title: 'Old meetup', eventDate: DateTime(2020)), onTap: () {}));
      expect(find.text('Past'), findsOneWidget);
      expect(tester.widget<Opacity>(find.byType(Opacity).first).opacity, 0.65);
    });

    testWidgets('community cards: counts, Popular and the join button', (tester) async {
      const c = Community(id: 'c', name: 'Chennai Tamils', categoryName: 'Culture', memberCount: 120, postCount: 34, isPrivate: true);
      await show(tester, CommunityCard(community: c, onTap: () {}, onToggleJoin: () {}));
      expect(find.text('120 members · 34 posts'), findsOneWidget);
      expect(find.text('Popular'), findsOneWidget);
      expect(find.byTooltip('Private'), findsOneWidget);
      expect(find.widgetWithText(FilledButton, 'Join'), findsOneWidget);

      await show(tester, SizedBox(width: 200, height: 420, child: CommunityGridTile(community: c, onTap: () {}, onToggleJoin: () {})));
      expect(find.text('120'), findsOneWidget);
      expect(find.text('Members'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('cards fit a narrow screen with large text in dark mode', (tester) async {
      tester.view
        ..physicalSize = const Size(320, 900)
        ..devicePixelRatio = 1.0
        ..platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.view.reset);
      addTearDown(tester.view.platformDispatcher.clearAllTestValues);

      final cards = <Widget>[
        JobListCard(job: job, onTap: () {}, onToggleSave: () {}, showStatus: true),
        BusinessListCard(
          business: const Business(id: 'b', name: 'A very long business name for a small phone', categoryName: 'Grocery', phone: '1', whatsapp: '1', address: 'x'),
          onTap: () {},
          onToggleSave: () {},
        ),
        EventTicketCard(event: Event(id: 'e', title: 'A rather long event title here', eventDate: DateTime.now(), eventTime: '18:00', eventEndTime: '21:00', category: 'Culture'), onTap: () {}, onToggleSave: () {}),
        CommunityCard(community: const Community(id: 'c', name: 'Chennai Tamils', categoryName: 'Culture', memberCount: 99, isHub: true), onTap: () {}, onToggleJoin: () {}),
      ];
      for (final card in cards) {
        await show(tester, card, brightness: Brightness.dark);
        expect(tester.takeException(), isNull);
      }
    });
  });
}

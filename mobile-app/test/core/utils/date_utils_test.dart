import 'package:flutter_test/flutter_test.dart';
import 'package:tamilya/core/utils/date_utils.dart';

void main() {
  group('parseServerDate', () {
    test('reads ISO-8601 (UTC) as the same instant', () {
      final d = parseServerDate('2026-10-07T04:30:00.000Z')!;
      expect(d.toUtc(), DateTime.utc(2026, 10, 7, 4, 30));
    });

    test('reads a bare date as a local calendar date', () {
      expect(parseServerDate('2026-10-12'), DateTime(2026, 10, 12));
    });

    test('reads JS Date.toString() with its GMT offset', () {
      final d = parseServerDate('Wed Oct 07 2026 10:00:00 GMT+0530 (India Standard Time)')!;
      expect(d.toUtc(), DateTime.utc(2026, 10, 7, 4, 30));
      final west = parseServerDate('Tue Jan 06 2026 20:15:00 GMT-0500 (Eastern Standard Time)')!;
      expect(west.toUtc(), DateTime.utc(2026, 1, 7, 1, 15));
    });

    test('returns null for missing or unreadable values', () {
      expect(parseServerDate(null), isNull);
      expect(parseServerDate(''), isNull);
      expect(parseServerDate('yesterday-ish'), isNull);
    });
  });

  test('timeAgo boundaries', () {
    final now = DateTime(2026, 10, 8, 12);
    expect(timeAgo(now.subtract(const Duration(seconds: 30)), now: now), 'just now');
    expect(timeAgo(now.subtract(const Duration(minutes: 5)), now: now), '5m ago');
    expect(timeAgo(now.subtract(const Duration(hours: 3)), now: now), '3h ago');
    expect(timeAgo(now.subtract(const Duration(days: 2)), now: now), '2d ago');
    expect(timeAgo(now.subtract(const Duration(days: 15)), now: now), '2w ago');
    expect(timeAgo(DateTime(2026, 7, 1), now: now), '1 Jul 2026');
  });

  test('greetingFor uses the web cut-offs', () {
    expect(greetingFor(DateTime(2026, 1, 1, 11, 59)), 'Good morning');
    expect(greetingFor(DateTime(2026, 1, 1, 12)), 'Good afternoon');
    expect(greetingFor(DateTime(2026, 1, 1, 16, 59)), 'Good afternoon');
    expect(greetingFor(DateTime(2026, 1, 1, 17)), 'Good evening');
  });

  test('dayGroupLabel', () {
    final now = DateTime(2026, 10, 8, 9);
    expect(dayGroupLabel(DateTime(2026, 10, 8, 23), now: now), 'Today');
    expect(dayGroupLabel(DateTime(2026, 10, 7, 1), now: now), 'Yesterday');
    expect(dayGroupLabel(DateTime(2026, 10, 3), now: now), 'Oct 3');
    expect(dayGroupLabel(DateTime(2025, 12, 31), now: now), 'Dec 31, 2025');
  });

  test('isoDate and firstName', () {
    expect(isoDate(DateTime(2026, 3, 5, 22)), '2026-03-05');
    expect(firstName('  Jo Kumar ', 'jo'), 'Jo');
    expect(firstName('', 'jo'), 'jo');
  });
}

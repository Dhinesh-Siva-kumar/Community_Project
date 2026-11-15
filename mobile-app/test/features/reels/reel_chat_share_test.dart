import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tamilya/features/chat/data/chat_repository.dart';
import 'package:tamilya/features/chat/presentation/chat_screens.dart';

import '../../helpers/api_harness.dart';

Map<String, dynamic> _message({Object? sharedReel}) => {
      'id': 'm1',
      'conversationId': 'c1',
      'senderId': 'u1',
      'text': '',
      'createdAt': '2026-11-15T10:00:00.000Z',
      'deliveredAt': null,
      'readAt': null,
      'sharedReel': sharedReel,
    };

void main() {
  group('reels shared in chat', () {
    late ApiHarness api;

    setUpAll(() => registerFallbackValue(RequestOptions()));

    setUp(() async {
      api = ApiHarness();
      await api.signIn();
    });

    test('a message carries the shared reel card', () {
      final m = ChatMessage.fromJson(_message(sharedReel: {
        'id': 'r1',
        'available': true,
        'caption': 'Pongal at home',
        'coverUrl': '/uploads/reels/r1.jpg',
        'durationMs': 46080,
        'user': {'id': 'u2', 'userName': 'anbu', 'displayName': '', 'avatar': null},
      }));
      final card = m.sharedReel!;
      expect((card.id, card.available, card.caption, card.coverUrl, card.durationMs), ('r1', true, 'Pongal at home', '/uploads/reels/r1.jpg', 46080));
      expect(card.authorName, 'anbu', reason: 'falls back to the user name when the display name is blank');
      expect(m.copyWith(readAt: DateTime(2026)).sharedReel, same(card));

      expect(ChatMessage.fromJson(_message(sharedReel: {'id': 'r2', 'available': false})).sharedReel!.available, isFalse);
      expect(ChatMessage.fromJson(_message()).sharedReel, isNull);
    });

    test('send includes reelId only when sharing a reel', () async {
      api.on('POST /chat/conversations/c1/messages', [(201, _message(sharedReel: {'id': 'r1', 'available': true}))]);
      final repo = ChatRepositoryImpl(api.dio);

      final m = await repo.send('c1', '', reelId: 'r1');
      expect(ApiHarness.bodyOf(api.requests.last), {'text': '', 'reelId': 'r1'});
      expect(m.sharedReel?.id, 'r1');

      await repo.send('c1', ' hi ');
      expect(ApiHarness.bodyOf(api.requests.last), {'text': 'hi'});
    });

    testWidgets('an unavailable reel shows a notice instead of a card', (tester) async {
      await tester.pumpWidget(const MaterialApp(
        home: Scaffold(body: SharedReelBubble(card: SharedReelCard(id: 'r1', available: false), mine: false)),
      ));
      expect(find.text('This reel is no longer available'), findsOneWidget);
    });
  });
}

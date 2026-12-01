import 'package:flutter_test/flutter_test.dart';
import 'package:tamilya/features/chat/data/chat_repository.dart';
import 'package:tamilya/features/chat/data/chat_socket.dart';

import '../../helpers/fakes.dart';

void main() {
  group('ChatSocket.send (offline REST path)', () {
    test('every send carries a fresh client id so a retry can be de-duplicated by the server', () async {
      final repo = FakeChatRepository();
      final socket = FakeChatSocket(repo);

      await socket.send('t1', 'one');
      await socket.send('t1', 'two');

      expect(repo.sentMessages, ['one', 'two']);
      expect(repo.sentClientIds, everyElement(isNotNull));
      expect(repo.sentClientIds.toSet().length, 2);
      expect(repo.sentClientIds.first, matches(RegExp(r'^[0-9a-f]{32}$')));
    });

    test('newClientId is random and within the 8..64 characters the server accepts', () {
      final ids = {for (var i = 0; i < 50; i++) ChatSocket.newClientId()};
      expect(ids.length, 50);
      expect(ids.every((id) => id.length >= 8 && id.length <= 64), isTrue);
    });
  });

  group('ChatConversation', () {
    test('parses the muted flag and copyWith keeps or changes it', () {
      final c = ChatConversation.fromJson({
        'id': 'c1',
        'muted': true,
        'otherUser': {'id': 'u2', 'displayName': 'Anbu'},
      });
      expect(c.muted, isTrue);
      expect(c.copyWith(unread: 2).muted, isTrue);
      expect(c.copyWith(muted: false).muted, isFalse);
      expect(ChatConversation.fromJson({'id': 'c2', 'otherUser': {'id': 'u3'}}).muted, isFalse);
    });
  });

  test('fake repository records mute, hide and report calls', () async {
    final repo = FakeChatRepository();
    await repo.setMuted('t1', muted: true);
    await repo.hideConversation('t1');
    await repo.reportMessage('m9', 'SPAM');
    expect(repo.mutedCalls, [true]);
    expect(repo.hidden, ['t1']);
    expect(repo.reportedMessages, ['m9:SPAM']);
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:tamilya/features/community_chat/data/community_chat_repository.dart';

void main() {
  test('a group message parses sender, reply, mentions and attachment', () {
    final m = CommunityChatMessage.fromJson({
      'id': 'm1',
      'communityId': 'c1',
      'senderId': 'u1',
      'sender': {'id': 'u1', 'displayName': 'Priya', 'avatar': '/uploads/a.jpg'},
      'text': 'Hi @Arun',
      'createdAt': '2026-01-02T10:00:00.000Z',
      'replyTo': {'id': 'm0', 'senderId': 'u2', 'senderName': 'Arun', 'text': 'Hello', 'deleted': false},
      'mentionIds': ['u2'],
      'mentions': [
        {'id': 'u2', 'displayName': 'Arun'},
      ],
      'attachment': {'url': '/uploads/chat/x.png', 'type': 'image'},
      'seenCount': 3,
    });
    expect(m.senderName, 'Priya');
    expect(m.replyTo?.senderName, 'Arun');
    expect(m.mentionNames, {'u2': 'Arun'});
    expect(m.attachment?.isImage, isTrue);
    expect(m.seenCount, 3);
    expect(m.isDeleted, isFalse);
    expect(m.copyWith(seenCount: 4).seenCount, 4);
  });

  test('a deleted message keeps its moderator flag', () {
    final m = CommunityChatMessage.fromJson({
      'id': 'm2',
      'communityId': 'c1',
      'senderId': 'u1',
      'text': '',
      'deletedAt': '2026-01-02T10:05:00.000Z',
      'deletedByModerator': true,
    });
    expect(m.isDeleted, isTrue);
    expect(m.deletedByModerator, isTrue);
  });

  test('chat is visible to members, and to a moderator while it is switched off', () {
    CommunityChatState s(Map<String, dynamic> j) => CommunityChatState.fromJson(j);
    expect(s({'available': true}).visible, isTrue);
    expect(s({'available': false, 'reason': 'DISABLED', 'isModerator': true}).visible, isTrue);
    expect(s({'available': false, 'reason': 'DISABLED'}).visible, isFalse);
    expect(s({'available': false, 'reason': 'NOT_MEMBER'}).visible, isFalse);
    expect(s({'available': false, 'reason': 'BANNED', 'isModerator': true}).visible, isFalse);
  });
}

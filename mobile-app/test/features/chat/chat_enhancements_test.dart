import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tamilya/app.dart';
import 'package:tamilya/features/chat/data/chat_repository.dart';
import 'package:tamilya/features/chat/presentation/chat_screens.dart';
import 'package:tamilya/features/chat/presentation/emoji_panel.dart';
import 'package:tamilya/features/community/presentation/screens/create_post_screen.dart' show imagePickerProvider;

import '../../helpers/api_harness.dart';
import '../../helpers/fakes.dart';

class _MockPicker extends Mock implements ImagePicker {}

final _emojiGroups = parseEmojiData(File('assets/emoji/emoji.json').readAsStringSync());

// A valid 1×1 PNG, so the preview dialog can decode it.
final _png = base64Decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==');

Future<void> _pumpApp(WidgetTester tester, FakeChatRepository chat, {ImagePicker? picker}) async {
  FlutterSecureStorage.setMockInitialValues({});
  tester.view
    ..physicalSize = const Size(800, 2400)
    ..devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: [
        ...signedInOverrides(testUser, chat: chat),
        if (picker != null) imagePickerProvider.overrideWithValue(picker),
        // Read the asset from disk: a real rootBundle load never settles under pumpAndSettle's fake clock.
        emojiDataProvider.overrideWith((ref) async => _emojiGroups),
      ],
      child: const TamilyaApp(),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _open(WidgetTester tester, String location) async {
  unawaited(GoRouter.of(tester.element(find.byType(Scaffold).first)).push(location));
  await tester.pumpAndSettle();
}

void main() {
  group('chat data', () {
    late ApiHarness api;

    setUpAll(() => registerFallbackValue(RequestOptions()));

    setUp(() async {
      api = ApiHarness();
      await api.signIn();
    });

    test('messages carry photos, edits and deletions; conversations carry presence', () {
      final m = ChatMessage.fromJson({
        'id': 'm1', 'conversationId': 'c1', 'senderId': 'u2', 'text': 'Look',
        'createdAt': '2026-11-15T10:00:00.000Z', 'editedAt': '2026-11-15T10:05:00.000Z', 'deletedAt': null,
        'attachment': {'url': '/uploads/chat/a.jpg', 'type': 'image', 'name': 'a.jpg'},
      });
      expect((m.attachment?.url, m.attachment?.name, m.editedAt != null, m.isDeleted), ('/uploads/chat/a.jpg', 'a.jpg', true, false));
      expect(m.copyWith(readAt: DateTime(2026)).attachment, same(m.attachment));

      final c = ChatConversation.fromJson({
        'id': 'c1',
        'otherUser': {'id': 'u2', 'displayName': 'Anbu', 'online': false, 'lastActiveAt': '2026-11-15T09:00:00.000Z'},
      });
      expect((c.online, c.lastActiveAt != null), (false, true));
      expect(c.copyWith(online: true).online, isTrue);
    });

    test('edit, delete, photo send and member search hit the right endpoints', () async {
      final msg = {'id': 'm1', 'conversationId': 'c1', 'senderId': 'u1', 'text': 'x'};
      api
        ..on('PATCH /chat/conversations/c1/messages/m1', [(200, msg)])
        ..on('DELETE /chat/conversations/c1/messages/m1', [(200, {...msg, 'deletedAt': '2026-11-15T10:00:00.000Z'})])
        ..on('POST /chat/conversations/c1/messages', [(201, msg)])
        ..on('GET /users/members', [
          (200, {'data': [{'id': 's3', 'displayName': 'Kavya', 'userName': 'kavya', 'occupation': 'Designer'}], 'total': 1}),
        ]);
      final repo = ChatRepositoryImpl(api.dio);

      await repo.edit('c1', 'm1', ' fixed ');
      expect(ApiHarness.bodyOf(api.requests.last), {'text': 'fixed'});

      expect((await repo.delete('c1', 'm1')).isDeleted, isTrue);

      await repo.send('c1', '', attachment: const ChatAttachment(url: '/uploads/chat/a.jpg', name: 'a.jpg'));
      expect(ApiHarness.bodyOf(api.requests.last), {
        'text': '',
        'attachment': {'url': '/uploads/chat/a.jpg', 'name': 'a.jpg', 'type': 'image'},
      });

      // Videos and documents keep their type; old payloads without one are photos.
      await repo.send('c1', '', attachment: const ChatAttachment(url: 'chat-private/x.pdf', name: 'x.pdf', type: 'file'));
      expect(ApiHarness.bodyOf(api.requests.last), {
        'text': '',
        'attachment': {'url': 'chat-private/x.pdf', 'name': 'x.pdf', 'type': 'file'},
      });
      final parsed = ChatAttachment.fromJson({'url': '/api/chat/attachments/1?token=t', 'type': 'video', 'size': 2048, 'mime': 'video/mp4'});
      expect((parsed.isVideo, parsed.size, formatFileSize(parsed.size)), (true, 2048, '2 KB'));
      expect(ChatAttachment.fromJson({'url': '/uploads/chat/a.jpg'}).isImage, isTrue);
      expect(ChatAttachment.fromJson({'url': 'v', 'type': 'video', 'thumbnail': 'data:image/jpeg;base64,AAAA'}).thumbnail, 'data:image/jpeg;base64,AAAA');

      api.on('GET /chat/messages/m1/attachment', [(200, {'url': '/api/chat/attachments/m1?token=new'})]);
      expect(await repo.attachmentUrl('m1'), '/api/chat/attachments/m1?token=new');

      final found = await repo.searchMembers('kav');
      expect(api.requests.last.queryParameters, {'search': 'kav', 'page': 1, 'limit': 20});
      expect((found.single.name, found.single.subtitle), ('Kavya', 'Designer'));
    });

    test('day labels and presence text', () {
      final now = DateTime(2026, 11, 15, 12);
      expect(chatDayLabel(DateTime(2026, 11, 15, 8), now: now), 'Today');
      expect(chatDayLabel(DateTime(2026, 11, 14, 23), now: now), 'Yesterday');
      expect(chatDayLabel(DateTime(2026, 3, 2), now: now), '2 March');
      expect(chatDayLabel(DateTime(2025, 3, 2), now: now), '2 March 2025');
      expect(presenceLabel(online: true), 'Online');
      expect(presenceLabel(online: false), isNull);
      expect(presenceLabel(online: false, lastActiveAt: DateTime.now().subtract(const Duration(minutes: 5))), 'Last seen 5m ago');
    });

    test('emoji data: every group filled, no duplicates, search ranks keywords', () {
      expect(_emojiGroups.length, 8);
      expect(_emojiGroups.every((g) => g.entries.isNotEmpty), isTrue);
      final all = [for (final g in _emojiGroups) ...g.entries.map((e) => e.e)];
      expect(all.toSet().length, all.length);
      expect(all.length, greaterThan(1500));
      expect(searchEmojis(_emojiGroups, 'pray').map((e) => e.e), contains('🙏'));
      expect(searchEmojis(_emojiGroups, '  '), isEmpty);
      final thumbs = _emojiGroups.expand((g) => g.entries).firstWhere((e) => e.name == 'thumbs up');
      expect(thumbs.withSkin(0), thumbs.e);
      expect(thumbs.withSkin(3), isNot(thumbs.e));
    });

    test('emojis go in at the cursor, replacing a selection', () {
      final c = TextEditingController(text: 'Hi there')..selection = const TextSelection.collapsed(offset: 2);
      insertEmoji(c, '👋');
      expect((c.text, c.selection.baseOffset), ('Hi👋 there', 4));
      c.selection = const TextSelection(baseOffset: 5, extentOffset: 10);
      insertEmoji(c, '🎉');
      expect(c.text, 'Hi👋 🎉');
      // Over the limit: nothing changes.
      expect(insertEmoji(c, '😀', maxLength: 3), isFalse);
      expect(c.text, 'Hi👋 🎉');
    });
  });

  group('chat screens', () {
    testWidgets('edit and delete your own message', (tester) async {
      final chat = FakeChatRepository()
        ..chat = [
          const ChatMessage(id: 'm1', conversationId: 't1', senderId: 's2', text: 'Vanakkam!'),
          const ChatMessage(id: 'm2', conversationId: 't1', senderId: 'u1', text: 'Helo'),
        ];
      await _pumpApp(tester, chat);
      await _open(tester, '/messages/t1');

      expect(find.text('Online'), findsOneWidget, reason: 'header shows the partner is online');

      // Someone else's message: copy only.
      await tester.longPress(find.text('Vanakkam!'));
      await tester.pumpAndSettle();
      expect(find.text('Copy text'), findsOneWidget);
      expect(find.text('Edit'), findsNothing);
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();

      await tester.longPress(find.text('Helo'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Edit'));
      await tester.pumpAndSettle();
      expect(find.text('Editing message'), findsOneWidget);
      await tester.enterText(find.widgetWithText(TextField, 'Helo'), 'Hello');
      await tester.tap(find.byTooltip('Save'));
      await tester.pumpAndSettle();
      expect(find.text('Hello'), findsOneWidget);
      expect(find.text('edited'), findsOneWidget);

      await tester.longPress(find.text('Hello'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
      await tester.pumpAndSettle();
      expect(find.text('This message was deleted'), findsOneWidget);
      expect(find.text('Hello'), findsNothing);
    });

    testWidgets('send a photo with a caption', (tester) async {
      registerFallbackValue(ImageSource.gallery);
      final picker = _MockPicker();
      when(() => picker.pickImage(
            source: any(named: 'source'),
            maxWidth: any(named: 'maxWidth'),
            imageQuality: any(named: 'imageQuality'),
          )).thenAnswer((_) async => XFile.fromData(_png, name: 'pic.png', mimeType: 'image/png'));
      final chat = FakeChatRepository();
      await _pumpApp(tester, chat, picker: picker);
      await _open(tester, '/messages/t1');

      await tester.tap(find.byTooltip('Attach'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Photo'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Choose from gallery'));
      await tester.pumpAndSettle();
      expect(find.text('Send photo'), findsOneWidget);
      await tester.enterText(find.widgetWithText(TextField, 'Add a caption (optional)'), 'Our street');
      await tester.tap(find.widgetWithText(FilledButton, 'Send'));
      await tester.pumpAndSettle();

      expect(chat.uploadedPhotos, ['photo.png'], reason: 'no file name from the picker: named from its type');
      expect(chat.chat.last.attachment?.url, '/uploads/chat/photo.png');
      expect(find.text('Our street'), findsOneWidget);
    });

    testWidgets('new message: suggestions, search, then the conversation opens', (tester) async {
      final chat = FakeChatRepository();
      await _pumpApp(tester, chat);
      await _open(tester, '/messages');

      await tester.tap(find.text('New message'));
      await tester.pumpAndSettle();
      expect(find.text('Meena'), findsOneWidget);
      expect(find.text('2 communities in common'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'kav');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Kavya Raman'));
      await tester.pumpAndSettle();

      expect(find.text('Vanakkam! How can I help?'), findsOneWidget, reason: 'landed in the conversation');
    });

    testWidgets('Messages is in the More menu and opens the inbox', (tester) async {
      final chat = FakeChatRepository();
      await _pumpApp(tester, chat);
      await tester.tap(find.widgetWithText(NavigationDestination, 'More'));
      await tester.pumpAndSettle();
      final tile = find.descendant(of: find.byType(BottomSheet), matching: find.text('Messages'));
      expect(tile, findsOneWidget);
      expect(find.descendant(of: find.byType(BottomSheet), matching: find.text('1')), findsOneWidget,
          reason: 'unread chats badge');
      await tester.tap(tile);
      await tester.pumpAndSettle();
      expect(find.text('Search conversations'), findsOneWidget);
    });

    testWidgets('emoji panel: open, pick, and the keyboard button closes it', (tester) async {
      final chat = FakeChatRepository();
      await _pumpApp(tester, chat);
      await _open(tester, '/messages/t1');

      await tester.tap(find.byTooltip('Emoji'));
      await tester.pumpAndSettle();
      expect(find.byType(EmojiPanel), findsOneWidget);
      await tester.tap(find.text('😂'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Animals & nature'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('🐶'));
      await tester.pump();
      expect(find.widgetWithText(TextField, '😂🐶'), findsOneWidget);

      // Search finds an emoji by keyword.
      await tester.enterText(find.descendant(of: find.byType(EmojiPanel), matching: find.byType(TextField)), 'pray');
      await tester.pumpAndSettle();
      expect(find.text('🙏'), findsWidgets);
      await tester.enterText(find.descendant(of: find.byType(EmojiPanel), matching: find.byType(TextField)), 'qqqq');
      await tester.pumpAndSettle();
      expect(find.text('No emoji found'), findsOneWidget);

      await tester.tap(find.byTooltip('Show keyboard'));
      await tester.pumpAndSettle();
      expect(find.byType(EmojiPanel), findsNothing);

      await tester.tap(find.byTooltip('Send'));
      await tester.pumpAndSettle();
      expect(chat.sentMessages, ['😂🐶']);
    });

    testWidgets('inbox search filters conversations', (tester) async {
      final chat = FakeChatRepository();
      await _pumpApp(tester, chat);
      await _open(tester, '/messages');

      expect(find.text('Anbu'), findsOneWidget);
      await tester.enterText(find.widgetWithText(TextField, 'Search conversations'), 'zzz');
      await tester.pumpAndSettle();
      expect(find.text('Anbu'), findsNothing);
      expect(find.text('No conversations match your search.'), findsOneWidget);
    });
  });
}

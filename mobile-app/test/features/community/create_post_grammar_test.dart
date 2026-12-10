import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tamilya/core/writing/writing.dart';
import 'package:tamilya/features/community/data/repositories/community_repository_impl.dart';
import 'package:tamilya/features/community/presentation/screens/create_post_screen.dart';

import '../../helpers/fakes.dart';

class _FakeWriting extends WritingRepository {
  _FakeWriting() : super(Dio());

  String? lastText;

  @override
  Future<GrammarResult> fixGrammar(String text) async {
    lastText = text;
    return text == 'already fine'
        ? const GrammarResult(corrected: 'already fine', changed: false)
        : const GrammarResult(corrected: 'Hello, my friends.', changed: true);
  }
}

void main() {
  testWidgets('post composer: Fix grammar replaces the draft and Undo restores it', (tester) async {
    final writing = _FakeWriting();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          writingRepositoryProvider.overrideWithValue(writing),
          communityRepositoryProvider.overrideWithValue(FakeCommunityRepository()),
        ],
        child: const MaterialApp(home: CreatePostScreen(communityId: 'c1')),
      ),
    );
    await tester.pumpAndSettle();
    final field = find.byType(TextFormField).first;
    final fix = find.byWidgetPredicate((w) => w is IconButton && w.tooltip == 'Fix grammar');

    // Disabled while the draft is empty.
    expect(tester.widget<IconButton>(fix).onPressed, isNull);

    await tester.enterText(field, 'helo my freinds');
    await tester.pump();
    await tester.tap(fix);
    await tester.pumpAndSettle();
    expect(writing.lastText, 'helo my freinds');
    expect(find.text('Hello, my friends.'), findsOneWidget);
    expect(find.text('Grammar fixed.'), findsOneWidget);

    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(find.text('helo my freinds'), findsOneWidget);
    expect(find.text('Undo'), findsNothing);

    // Unchanged text only shows a note.
    await tester.enterText(field, 'already fine');
    await tester.pump();
    await tester.tap(fix);
    await tester.pumpAndSettle();
    expect(find.text('No changes needed.'), findsOneWidget);
  });
}

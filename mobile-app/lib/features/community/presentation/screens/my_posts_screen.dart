import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:tamilya/core/i18n/i18n.dart';

import '../../../../core/network/api_exception.dart';
import '../../../../core/router/app_router.dart';
import '../../../../core/utils/extensions.dart';
import '../../../../core/widgets/paged_list.dart';
import '../../../../core/widgets/reason_dialog.dart';
import '../../../feed/domain/entities/post.dart';
import '../../../feed/presentation/widgets/post_card.dart';
import '../controllers/community_controllers.dart';
import 'community_detail_screen.dart';

/// More ▸ My posts: every post the user wrote, in any community and status.
class AllMyPostsScreen extends ConsumerStatefulWidget {
  const AllMyPostsScreen({super.key});

  @override
  ConsumerState<AllMyPostsScreen> createState() => _AllMyPostsScreenState();
}

class _AllMyPostsScreenState extends ConsumerState<AllMyPostsScreen> {
  String _status = '';

  Future<void> _delete(Post post) async {
    final ok = await confirmAction(
      context,
      title: tr('Delete this post?'),
      message: tr('This removes it for everyone. It cannot be undone.'),
      confirmLabel: tr('Delete'),
      destructive: true,
    );
    if (!ok || !mounted) return;
    try {
      await ref.read(allMyPostsProvider(_status).notifier).delete(post.id);
      ref.invalidate(communityPostsProvider(post.communityId));
      if (mounted) context.showSnack(tr('Post deleted'));
    } on ApiException catch (e) {
      if (mounted) context.showSnack(e.message, error: true);
    }
  }

  Future<void> _edit(Post post) async {
    final saved = await context.push<bool>(AppRoutes.editPost(post.communityId, post.id), extra: post);
    if (saved == true && mounted) {
      context.showSnack(tr('Post updated'));
      ref.invalidate(allMyPostsProvider(_status));
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = allMyPostsProvider(_status);
    return Scaffold(
      appBar: AppBar(title: Text(tr('My posts'))),
      body: SafeArea(
        child: PagedListView<Post>(
          provider: provider,
          emptyIcon: Icons.edit_note_outlined,
          emptyMessage: tr(_status.isEmpty ? "You haven't posted yet." : 'No posts with this status.'),
          header: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(children: [
              for (final (v, l) in const [
                ('', 'All'),
                ('PENDING', 'Pending'),
                ('APPROVED', 'Approved'),
                ('NEEDS_INFO', 'Needs info'),
                ('REJECTED', 'Rejected'),
              ])
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(label: Text(tr(l)), selected: _status == v, onSelected: (_) => setState(() => _status = v)),
                ),
            ]),
          ),
          itemBuilder: (context, post) => PostCard(
            key: ValueKey(post.id),
            post: post,
            actions: ref.read(provider.notifier),
            footer: PostStatusFooter(post: post, onDelete: () => _delete(post), onEdit: () => _edit(post)),
          ),
        ),
      ),
    );
  }
}

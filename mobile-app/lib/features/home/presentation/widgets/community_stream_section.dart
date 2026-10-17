import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:tamilya/core/i18n/i18n.dart';

import '../../../../core/router/app_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/async_section.dart';
import '../../../feed/presentation/controllers/feed_controller.dart';
import '../../../feed/presentation/widgets/feed_tabs.dart';
import '../../../feed/presentation/widgets/post_card.dart';

/// "Community Stream" header, filter tabs and the posts from joined communities.
class CommunityStreamSection extends ConsumerWidget {
  const CommunityStreamSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final posts = ref.watch(visiblePostsProvider);
    final tab = ref.watch(feedTabProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: const BoxDecoration(color: AppColors.success, shape: BoxShape.circle),
            ),
            const SizedBox(width: 8),
            Expanded(child: Text(tr('Community Stream'), style: theme.textTheme.titleMedium)),
          ],
        ),
        const SizedBox(height: 10),
        const FeedTabs(),
        const SizedBox(height: 10),
        AsyncSection(
          value: posts,
          skeletonHeight: 220,
          onRetry: () => ref.invalidate(feedControllerProvider),
          data: (list) {
            if (list.isEmpty) {
              return EmptyHint(
                icon: Icons.forum_outlined,
                message: tab == FeedTab.all
                    ? 'No posts yet. Join communities to see what people are sharing.'
                    : tr('No ${tab.label.toLowerCase()} posts right now.'),
                action: tab == FeedTab.all
                    ? OutlinedButton(
                        onPressed: () => context.go(AppRoutes.community),
                        child: Text(tr('Explore communities')),
                      )
                    : null,
              );
            }
            return Column(
              children: [
                for (final post in list)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: PostCard(
                      key: ValueKey(post.id),
                      post: post,
                      actions: ref.read(feedControllerProvider.notifier),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tamilya/core/i18n/i18n.dart';

import '../../../../core/utils/date_utils.dart';
import '../../../../core/widgets/dashboard_hero.dart';
import '../../../../core/widgets/dashboard_list_view.dart';
import '../../../auth/presentation/controllers/auth_controller.dart';
import '../controllers/home_providers.dart';
import '../widgets/activity_grid.dart';
import '../widgets/community_stream_section.dart';
import '../widgets/home_sections.dart';

/// Signed-in user's Home tab — mirrors the web `/home` dashboard
/// (single column on phones: hero, activity, stream, then the side-rail cards).
class UserHomeScreen extends ConsumerWidget {
  const UserHomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);

    return RefreshIndicator(
      onRefresh: () => refreshUserHome(ref),
      child: DashboardListView(
        children: [
          DashboardHero(
            name: user == null ? 'there' : firstName(user.displayName, user.userName),
            subtitle: tr("Here's what's happening in your communities."),
          ),
          const ActivityGrid(),
          const CommunityStreamSection(),
          const LatestJobsSection(),
          const SuggestedCommunitiesSection(),
          const UpcomingEventsSection(),
          const FeaturedBusinessesSection(),
        ],
      ),
    );
  }
}

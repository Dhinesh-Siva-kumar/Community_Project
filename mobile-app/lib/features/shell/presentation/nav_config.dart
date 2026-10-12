import 'package:flutter/material.dart';

import '../../../core/router/app_router.dart';

/// A bottom-navigation tab (one `StatefulShellBranch`).
class ShellTab {
  const ShellTab(this.label, this.icon, this.selectedIcon, this.path);

  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final String path;
}

/// An entry in the "More" sheet (a full-screen page pushed over the shell).
class MoreItem {
  const MoreItem(this.label, this.icon, this.path);

  final String label;
  final IconData icon;
  final String path;
}

/// Tabs and "More" entries per role — mirrors the web user/admin layouts.
class NavConfig {
  const NavConfig({
    required this.tabs,
    required this.more,
    required this.profilePath,
    this.isAdmin = false,
  });

  final List<ShellTab> tabs;
  final List<MoreItem> more;
  final String profilePath;
  final bool isAdmin;

  static const user = NavConfig(
    tabs: [
      ShellTab('Home', Icons.home_outlined, Icons.home, AppRoutes.home),
      ShellTab('Community', Icons.groups_outlined, Icons.groups, AppRoutes.community),
      ShellTab('Business', Icons.storefront_outlined, Icons.storefront, AppRoutes.business),
      ShellTab('Jobs', Icons.work_outline, Icons.work, AppRoutes.jobs),
    ],
    more: [
      MoreItem('Events', Icons.event_outlined, AppRoutes.events),
      MoreItem('My posts', Icons.article_outlined, AppRoutes.myPosts),
      MoreItem('Student Connect', Icons.school_outlined, AppRoutes.studentConnect),
      MoreItem('Profile', Icons.account_circle_outlined, AppRoutes.profile),
    ],
    profilePath: AppRoutes.profile,
  );

  static const admin = NavConfig(
    tabs: [
      ShellTab('Dashboard', Icons.dashboard_outlined, Icons.dashboard, AppRoutes.adminDashboard),
      ShellTab('Community', Icons.groups_outlined, Icons.groups, AppRoutes.adminCommunity),
      ShellTab('Approval', Icons.verified_outlined, Icons.verified, AppRoutes.adminApproval),
      ShellTab('Users', Icons.manage_accounts_outlined, Icons.manage_accounts, AppRoutes.adminUsers),
    ],
    more: [
      MoreItem('Business', Icons.storefront_outlined, AppRoutes.adminBusiness),
      MoreItem('Jobs', Icons.work_outline, AppRoutes.adminJobs),
      MoreItem('Events', Icons.event_outlined, AppRoutes.adminEvents),
      MoreItem('Students', Icons.school_outlined, AppRoutes.adminStudents),
      MoreItem('Analytics', Icons.insights_outlined, AppRoutes.adminAnalytics),
      MoreItem('Audit Log', Icons.history, AppRoutes.adminAuditLog),
      MoreItem('Profile', Icons.account_circle_outlined, AppRoutes.adminProfile),
    ],
    profilePath: AppRoutes.adminProfile,
    isAdmin: true,
  );
}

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
  const MoreItem(this.label, this.icon, this.path, {this.section = 'More', this.superAdminOnly = false});

  final String label;
  final IconData icon;
  final String path;

  /// Shown to Super Admins only (the server refuses Admins too).
  final bool superAdminOnly;

  /// Heading the item is grouped under in the More sheet.
  final String section;
}

/// Tabs and "More" entries per role — mirrors the web user/admin layouts.
class NavConfig {
  const NavConfig({required this.tabs, required this.more, required this.profilePath, this.isAdmin = false});

  final List<ShellTab> tabs;
  final List<MoreItem> more;
  final String profilePath;
  final bool isAdmin;

  static const user = NavConfig(
    tabs: [
      ShellTab('Home', Icons.home_outlined, Icons.home, AppRoutes.home),
      ShellTab('Community', Icons.groups_outlined, Icons.groups, AppRoutes.community),
      // Reels sits third, like the web's mobile tab bar; Jobs moved to More.
      ShellTab('Reels', Icons.slow_motion_video_outlined, Icons.slow_motion_video, AppRoutes.reels),
      ShellTab('Business', Icons.storefront_outlined, Icons.storefront, AppRoutes.business),
    ],
    more: [
      MoreItem('Messages', Icons.chat_rounded, AppRoutes.messages, section: 'Explore'),
      MoreItem('Student Connect', Icons.school_rounded, AppRoutes.studentConnect, section: 'Explore'),
      MoreItem('Jobs', Icons.work_rounded, AppRoutes.jobs, section: 'Explore'),
      MoreItem('Events', Icons.event_rounded, AppRoutes.events, section: 'Explore'),
      MoreItem('My posts', Icons.article_rounded, AppRoutes.myPosts, section: 'You'),
      MoreItem('Profile', Icons.account_circle_rounded, AppRoutes.profile, section: 'You'),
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
      MoreItem('Reels', Icons.slow_motion_video_rounded, AppRoutes.adminReels, section: 'Moderation'),
      MoreItem('Reports', Icons.flag_rounded, AppRoutes.adminReports, section: 'Moderation'),
      MoreItem('Messages', Icons.chat_rounded, AppRoutes.adminMessages, section: 'Manage'),
      MoreItem('Business', Icons.storefront_rounded, AppRoutes.adminBusiness, section: 'Manage'),
      MoreItem('Jobs', Icons.work_rounded, AppRoutes.adminJobs, section: 'Manage'),
      MoreItem('Events', Icons.event_rounded, AppRoutes.adminEvents, section: 'Manage'),
      MoreItem('Students', Icons.school_rounded, AppRoutes.adminStudents, section: 'Manage'),
      MoreItem('Analytics', Icons.insights_rounded, AppRoutes.adminAnalytics, section: 'Insights & account'),
      MoreItem('Audit Log', Icons.history_rounded, AppRoutes.adminAuditLog, section: 'Insights & account', superAdminOnly: true),
      MoreItem('Profile', Icons.account_circle_rounded, AppRoutes.adminProfile, section: 'Insights & account'),
    ],
    profilePath: AppRoutes.adminProfile,
    isAdmin: true,
  );
}

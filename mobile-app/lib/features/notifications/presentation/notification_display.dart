import 'package:flutter/material.dart';

import '../../../core/router/app_router.dart';

/// Icon / colour / destination for a notification type — a port of the web
/// `notification-display.ts` and `notificationRoute()`.
abstract final class NotificationDisplay {
  static const _postTypes = {
    'POST_APPROVED',
    'POST_REJECTED',
    'POST_NEEDS_INFO',
    'NEW_LIKE',
    'NEW_COMMENT',
    'COMMUNITY_POST',
  };

  /// Where tapping a notification goes, or null to stay on the list.
  static String? route(String type, String? relatedId, {required bool isAdmin}) {
    if (type.endsWith('_PENDING')) {
      if (!isAdmin) return null;
      return switch (type) {
        'POST_PENDING' => AppRoutes.adminApprovalTab('posts'),
        'COMMUNITY_PENDING' => AppRoutes.adminApprovalTab('communities'),
        'BUSINESS_PENDING' => AppRoutes.adminApprovalTab('business'),
        'JOB_PENDING' => AppRoutes.adminApprovalTab('jobs'),
        'EVENT_PENDING' => AppRoutes.adminApprovalTab('events'),
        'REEL_PENDING' => AppRoutes.adminReels,
        _ => AppRoutes.adminApproval,
      };
    }
    if (relatedId == null || relatedId.isEmpty) return null;
    if (_postTypes.contains(type)) return AppRoutes.postDetail(relatedId);
    // Reels: a published reel opens in the player; a processed draft, a
    // failure or a rejection opens the editor to publish / retry / fix it.
    if (!isAdmin && type == 'REEL_APPROVED') return AppRoutes.reelDetail(relatedId);
    if (!isAdmin && const {'REEL_READY', 'REEL_FAILED', 'REEL_REJECTED'}.contains(type)) return AppRoutes.reelEdit(relatedId);
    if (type == 'COMMUNITY_CHAT_MENTION') {
      return isAdmin ? AppRoutes.adminCommunityChat(relatedId) : AppRoutes.communityChat(relatedId);
    }
    // A rejected community is gone from the user's view; nothing to open.
    if (type.startsWith('COMMUNITY_') && type != 'COMMUNITY_REJECTED' && type != 'COMMUNITY_REMOVED') {
      return isAdmin ? AppRoutes.adminCommunityDetail(relatedId) : AppRoutes.communityDetail(relatedId);
    }
    return null;
  }

  static IconData icon(String type) {
    if (type == 'REEL_READY' || type == 'REEL_FAILED') return Icons.slow_motion_video;
    if (type == 'NEW_LIKE' || type == 'JOB_INTEREST') return Icons.favorite;
    if (type == 'NEW_COMMENT') return Icons.chat_bubble;
    if (type == 'COMMUNITY_MEMBER_JOINED') return Icons.group_add;
    if (type == 'COMMUNITY_CHAT_MENTION') return Icons.alternate_email;
    if (type == 'WELCOME') return Icons.waving_hand;
    if (type.endsWith('_PENDING')) return Icons.hourglass_top;
    if (type.endsWith('_APPROVED') || type == 'USER_UNBLOCKED' || type == 'TRUST_GRANTED') {
      return Icons.check_circle;
    }
    if (type.endsWith('_REJECTED') || type.endsWith('_REMOVED') || type == 'USER_BLOCKED') {
      return Icons.cancel;
    }
    if (type.endsWith('_NEEDS_INFO')) return Icons.help;
    if (type.startsWith('COMMUNITY')) return Icons.groups;
    if (type.startsWith('STUDENT')) return Icons.school;
    return Icons.notifications;
  }

  static Color color(String type) {
    if (type == 'NEW_LIKE' || type == 'JOB_INTEREST') return const Color(0xFFDB2777);
    if (type == 'NEW_COMMENT') return const Color(0xFF0284C7);
    if (type.endsWith('_APPROVED') ||
        type == 'USER_UNBLOCKED' ||
        type == 'COMMUNITY_MEMBER_JOINED' ||
        type == 'TRUST_GRANTED') {
      return const Color(0xFF16A34A);
    }
    if (type.endsWith('_REJECTED') ||
        type.endsWith('_REMOVED') ||
        type == 'USER_BLOCKED' ||
        type == 'ACCOUNT_DEACTIVATED') {
      return const Color(0xFFDC2626);
    }
    if (type.endsWith('_NEEDS_INFO')) return const Color(0xFF7C3AED);
    if (type.endsWith('_PENDING') ||
        type == 'WELCOME' ||
        type == 'TRUST_REVOKED' ||
        type == 'PASSWORD_RESET_BY_ADMIN') {
      return const Color(0xFFD97706);
    }
    return const Color(0xFF78716C);
  }
}

import 'package:flutter/material.dart';

import '../domain/entities/admin_entities.dart';

/// Display helpers for audit-log rows and activity items (ports of the web
/// dashboard's `titleCaseCode`, `auditTarget` and `activity*` maps).
abstract final class AuditFormat {
  /// `POST_APPROVED` → `Post Approved`.
  static String titleCaseCode(String code) => code
      .replaceAll('_', ' ')
      .toLowerCase()
      .split(' ')
      .map((w) => w.isEmpty ? w : '${w[0].toUpperCase()}${w.substring(1)}')
      .join(' ');

  /// "Community · Chennai Tamils" — resource type plus its name when known.
  static String target(AuditLogEntry log) {
    final resource = log.resource;
    if (resource == null || resource.isEmpty) return '';
    final label = titleCaseCode(resource);
    final m = log.metadata;
    final name = m['name'] ?? m['title'] ?? m['targetUser'] ?? m['deletedUser'] ?? m['createdUser'];
    return name == null ? label : '$label · $name';
  }

  /// Green for approvals/creations, red for rejections/removals, blue for edits.
  static Color actionColor(String action) {
    final a = action.toUpperCase();
    if (a.endsWith('APPROVED') || a.endsWith('CREATED') || a.endsWith('VERIFIED')) {
      return const Color(0xFF16A34A);
    }
    if (a.endsWith('REJECTED') ||
        a.endsWith('DELETED') ||
        a.endsWith('BLOCKED') ||
        a.endsWith('REMOVED')) {
      return const Color(0xFFDC2626);
    }
    if (a.endsWith('UPDATED') || a.contains('LOGIN')) return const Color(0xFF2563EB);
    return const Color(0xFF78716C);
  }

  static const activityTypes = [
    'user',
    'pending_post',
    'emergency_post',
    'post',
    'business',
    'event',
    'job',
  ];

  static String activityLabel(String type) => switch (type) {
        'user' => 'Member',
        'pending_post' => 'Pending post',
        'emergency_post' => 'Emergency',
        'post' => 'Post',
        'business' => 'Business',
        'event' => 'Event',
        'job' => 'Job',
        _ => titleCaseCode(type),
      };

  static IconData activityIcon(String type) => switch (type) {
        'user' => Icons.person_add_alt_1,
        'pending_post' => Icons.hourglass_top,
        'emergency_post' => Icons.warning_amber_rounded,
        'post' => Icons.article_outlined,
        'business' => Icons.storefront_outlined,
        'event' => Icons.event_outlined,
        'job' => Icons.work_outline,
        _ => Icons.timeline,
      };

  static Color activityColor(String type) => switch (type) {
        'user' => const Color(0xFFF59E0B),
        'pending_post' => const Color(0xFF855300),
        'emergency_post' => const Color(0xFFBA1A1A),
        'post' => const Color(0xFF005AC2),
        'business' => const Color(0xFF7C3AED),
        'event' => const Color(0xFFD97706),
        'job' => const Color(0xFF78716C),
        _ => const Color(0xFFA8A29E),
      };
}

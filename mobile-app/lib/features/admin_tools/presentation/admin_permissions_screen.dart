import 'package:flutter/material.dart';
import 'package:tamilya/core/i18n/i18n.dart';

import '../../../core/theme/app_colors.dart';

/// One row of the role permissions table.
typedef RolePermission = ({String label, String description, bool superAdmin, bool admin, bool user});

/// What each role can do — the same table as the web's Roles & permissions
/// window, matching what the server enforces. There is no separate Employee
/// role: staff accounts are Admins. Read-only.
const rolePermissions = <RolePermission>[
  (label: 'Access Admin Panel', description: 'Access the administrative dashboard', superAdmin: true, admin: true, user: false),
  (label: 'Manage Users', description: 'View, create and edit member accounts', superAdmin: true, admin: true, user: false),
  (label: 'Block Users', description: 'Block, unblock, deactivate and reset passwords of member accounts', superAdmin: true, admin: true, user: false),
  (label: 'Trusted badge', description: 'Give or remove the Trusted badge (members only; no extra rights)', superAdmin: true, admin: true, user: false),
  (label: 'Moderate content', description: 'Approve, reject and remove posts, communities, businesses, events, jobs and reels', superAdmin: true, admin: true, user: false),
  (label: 'View Reports', description: 'View and act on reported content', superAdmin: true, admin: true, user: false),
  (label: 'Send Notifications', description: 'Broadcast notifications to users', superAdmin: true, admin: true, user: false),
  (label: 'Dashboard & analytics', description: 'View platform statistics and analytics', superAdmin: true, admin: true, user: false),
  (label: 'Member activity history', description: 'See the actions recorded on one member, from their detail page', superAdmin: true, admin: true, user: false),
  (label: 'Full audit log', description: 'Every recorded action with IP address and device, plus audit export', superAdmin: true, admin: false, user: false),
  (label: 'Export user data', description: 'Download all accounts with email and phone (CSV)', superAdmin: true, admin: false, user: false),
  (label: 'Manage Admins', description: 'Create admins, change roles, and block, deactivate or reset admin accounts', superAdmin: true, admin: false, user: false),
  (label: 'Post and take part', description: 'Join communities, post, comment, message, and list businesses, events and jobs', superAdmin: true, admin: true, user: true),
];

class AdminPermissionsScreen extends StatelessWidget {
  const AdminPermissionsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    const roleWidth = 64.0;

    Widget roleHeader(String label) => SizedBox(
          width: roleWidth,
          child: Text(label, textAlign: TextAlign.center, style: theme.textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w700)),
        );

    Widget mark(bool allowed, String role, String permission) => SizedBox(
          width: roleWidth,
          child: Semantics(
            label: '$role: ${allowed ? tr('Allowed') : tr('Not allowed')}',
            excludeSemantics: true,
            child: Icon(
              allowed ? Icons.check_circle : Icons.remove_circle_outline,
              size: 20,
              color: allowed ? AppColors.success : theme.colorScheme.outline,
            ),
          ),
        );

    return Scaffold(
      appBar: AppBar(title: Text(tr('Role Permissions'))),
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
          Text(tr('What each role can do on the platform'), style: theme.textTheme.bodyMedium?.copyWith(color: muted)),
          const SizedBox(height: 12),
          Card(
            margin: EdgeInsets.zero,
            clipBehavior: Clip.antiAlias,
            child: Column(children: [
              Container(
                color: theme.colorScheme.surfaceContainerHigh,
                padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
                child: Row(children: [
                  Expanded(child: Text(tr('Permission'), style: theme.textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w700))),
                  roleHeader(tr('Super Admin')),
                  roleHeader(tr('Admin')),
                  roleHeader(tr('User')),
                ]),
              ),
              for (final (i, p) in rolePermissions.indexed) ...[
                if (i > 0) const Divider(height: 1),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
                  child: Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(tr(p.label), style: const TextStyle(fontWeight: FontWeight.w600)),
                        const SizedBox(height: 2),
                        Text(tr(p.description), style: theme.textTheme.bodySmall?.copyWith(color: muted)),
                      ]),
                    ),
                    mark(p.superAdmin, tr('Super Admin'), p.label),
                    mark(p.admin, tr('Admin'), p.label),
                    mark(p.user, tr('User'), p.label),
                  ]),
                ),
              ],
            ]),
          ),
          const SizedBox(height: 12),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(Icons.info_outline, size: 16, color: muted),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                tr('Role permissions are defined by the platform. Contact the developer to modify them.'),
                style: theme.textTheme.bodySmall?.copyWith(color: muted),
              ),
            ),
          ]),
        ]),
      ),
    );
  }
}

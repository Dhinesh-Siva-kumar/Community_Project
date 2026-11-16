import 'package:flutter/material.dart';
import 'package:tamilya/core/i18n/i18n.dart';

import '../../../core/theme/app_colors.dart';

/// One row of the role permissions table.
typedef RolePermission = ({String label, String description, bool superAdmin, bool admin, bool user});

/// What each role can do — the same table as the web's Role Permissions
/// window. Read-only: the rules live in the server.
const rolePermissions = <RolePermission>[
  (label: 'Manage Admins', description: 'Create and manage admin accounts', superAdmin: true, admin: false, user: false),
  (label: 'Manage Users', description: 'View, create, edit and delete user accounts', superAdmin: true, admin: true, user: false),
  (label: 'Manage Posts', description: 'Approve, reject and delete community posts', superAdmin: true, admin: true, user: true),
  (label: 'Manage Communities', description: 'Create, edit and delete communities', superAdmin: true, admin: true, user: true),
  (label: 'Manage Businesses', description: 'Create and manage business listings', superAdmin: true, admin: true, user: true),
  (label: 'Manage Events', description: 'Create and manage platform events', superAdmin: true, admin: true, user: true),
  (label: 'Manage Jobs', description: 'Post and manage job listings', superAdmin: true, admin: true, user: true),
  (label: 'Block Users', description: 'Block or unblock user accounts', superAdmin: true, admin: true, user: false),
  (label: 'Delete Content', description: 'Delete any post, comment or listing', superAdmin: true, admin: true, user: false),
  (label: 'View Reports', description: 'View and act on reported content', superAdmin: true, admin: true, user: false),
  (label: 'Send Notifications', description: 'Broadcast notifications to users', superAdmin: true, admin: true, user: false),
  (label: 'Access Admin Panel', description: 'Access the administrative dashboard', superAdmin: true, admin: true, user: false),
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

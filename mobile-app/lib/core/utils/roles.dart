import 'package:tamilya/core/i18n/i18n.dart';

/// True for any role with admin rights (ADMIN or SUPER_ADMIN), like the
/// backend's `isAdminRole`. Never compare a role to 'ADMIN' directly: a Super
/// Admin would then be treated as a member.
bool isAdminRole(String? role) => role == 'ADMIN' || role == 'SUPER_ADMIN';

/// "Super Admin", "Admin" or "Member", translated.
String roleLabel(String? role) => switch (role) {
      'SUPER_ADMIN' => tr('Super Admin'),
      'ADMIN' => tr('Admin'),
      _ => tr('Member'),
    };

/// Whether an admin with [callerRole] may block, delete or reset the password
/// of an account with [targetRole] (same rules as the server and the web):
/// members always, admins only by a Super Admin, Super Admins never.
bool canManageAccount({required String? callerRole, required String targetRole}) => switch (targetRole) {
      'SUPER_ADMIN' => false,
      'ADMIN' => callerRole == 'SUPER_ADMIN',
      _ => isAdminRole(callerRole),
    };

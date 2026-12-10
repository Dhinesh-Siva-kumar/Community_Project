import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:tamilya/core/i18n/i18n.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/reference/reference_data.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/utils/extensions.dart';
import '../../../core/utils/roles.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/app_avatar.dart';
import '../../../core/widgets/async_section.dart';
import '../../../core/widgets/form_fields.dart';
import '../../../core/widgets/loading_button.dart';
import '../../../core/widgets/password_field.dart';
import '../../../core/widgets/reason_dialog.dart';
import '../../admin_dashboard/presentation/audit_format.dart';
import '../../auth/domain/entities/heard_about.dart';
import '../../auth/presentation/controllers/auth_controller.dart';
import '../data/admin_tools_repository.dart';
import 'admin_broadcast_screen.dart';
import 'admin_tools_controllers.dart';

/// Block / unblock, trust / untrust, reset password and delete — shared by
/// the Users list menu and the user detail page. Returns true when done.
Future<bool> runUserAction(BuildContext context, WidgetRef ref, AdminUser u, String action) async {
  final repo = ref.read(adminToolsRepositoryProvider);
  Future<void> Function()? run;
  if (action == 'reset') {
    final pw = await showDialog<String>(context: context, builder: (_) => _ResetPasswordDialog(name: u.name));
    if (pw == null) return false;
    run = () => repo.resetPassword(u.id, pw);
  } else {
    final (title, message, label, destructive) = switch (action) {
      'block' => ('Block ${u.name}?', "They won't be able to sign in or post until unblocked.", 'Block', true),
      'unblock' => ('Unblock ${u.name}?', 'They can sign in and post again.', 'Unblock', false),
      'trust' => ('Mark ${u.name} as trusted?', 'Trusted members get a verified badge. It gives no extra rights: their posts still need approval.', 'Trust', false),
      'untrust' => ('Remove trusted status?', '${u.name} loses the verified badge.', 'Remove', true),
      'promote' => (
          'Make ${u.name} an admin?',
          "They'll gain full moderation access immediately.",
          'Promote',
          true,
        ),
      'demote' => (
          "Remove ${u.name}'s admin access?",
          "They'll immediately lose all admin permissions.",
          'Demote',
          true,
        ),
      _ => (
          'Delete ${u.name}?',
          'The account is deactivated and blocked. Their content stays. This can only be undone from the database.',
          'Delete',
          true,
        ),
    };
    if (!context.mounted) return false;
    final ok = await confirmAction(context, title: tr(title), message: tr(message), confirmLabel: tr(label), destructive: destructive);
    if (!ok) return false;
    run = switch (action) {
      'block' => () => repo.setBlocked(u.id, true),
      'unblock' => () => repo.setBlocked(u.id, false),
      'trust' => () => repo.setTrusted(u.id, true),
      'untrust' => () => repo.setTrusted(u.id, false),
      'promote' => () => repo.setRole(u.id, 'ADMIN'),
      'demote' => () => repo.setRole(u.id, 'USER'),
      _ => () => repo.deleteUser(u.id),
    };
  }
  try {
    await run();
    if (context.mounted) {
      context.showSnack(tr(switch (action) {
        'reset' => 'Password reset. Share the new password with the member securely.',
        'delete' => 'User deleted',
        'promote' => 'User promoted to admin',
        'demote' => 'Admin access removed',
        _ => 'Done',
      }));
    }
    return true;
  } on ApiException catch (e) {
    if (context.mounted) context.showSnack(e.message, error: true);
    return false;
  }
}

/// The ⋮ items for a (non-admin) user.
/// The actions the signed-in admin ([callerRole]) may take on [u]: none on a
/// Super Admin, and on an admin only when the caller is a Super Admin.
List<PopupMenuEntry<String>> userActionItems(AdminUser u, {required String? callerRole}) =>
    !canManageAccount(callerRole: callerRole, targetRole: u.role)
        ? const []
        : [
            PopupMenuItem(value: u.isBlocked ? 'unblock' : 'block', child: Text(tr(u.isBlocked ? 'Unblock' : 'Block'))),
            if (!u.isAdmin)
              PopupMenuItem(
                value: u.isTrusted ? 'untrust' : 'trust',
                child: Text(tr(u.isTrusted ? 'Remove trusted' : 'Mark trusted')),
              ),
            // Promote/demote is super-admin only, regardless of the target's role.
            if (callerRole == 'SUPER_ADMIN' && !u.isSuperAdmin)
              PopupMenuItem(
                value: u.isAdmin ? 'demote' : 'promote',
                child: Text(tr(u.isAdmin ? 'Demote to user' : 'Promote to admin')),
              ),
            PopupMenuItem(value: 'reset', child: Text(tr('Reset password'))),
            PopupMenuItem(value: 'delete', child: Text(tr('Delete user'))),
          ];

class _ResetPasswordDialog extends StatefulWidget {
  const _ResetPasswordDialog({required this.name});

  final String name;

  @override
  State<_ResetPasswordDialog> createState() => _ResetPasswordDialogState();
}

class _ResetPasswordDialogState extends State<_ResetPasswordDialog> {
  final _form = GlobalKey<FormState>();
  final _pw = TextEditingController();
  final _confirm = TextEditingController();

  @override
  void dispose() {
    _pw.dispose();
    _confirm.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(tr('Reset password')),
        content: Form(
          key: _form,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(tr('Set a new password for ${widget.name}. They will be notified.')),
            const SizedBox(height: 12),
            PasswordField(
              controller: _pw,
              label: tr('New password'),
              autofillHints: const [AutofillHints.newPassword],
              // Same policy as registration (backend common/password.ts).
              validator: (v) {
                final e = Validators.strongPassword(v);
                return e == null ? null : tr(e);
              },
            ),
            const SizedBox(height: 12),
            PasswordField(
              controller: _confirm,
              label: tr('Confirm password'),
              autofillHints: const [AutofillHints.newPassword],
              textInputAction: TextInputAction.done,
              validator: (v) => v != _pw.text ? tr('Passwords do not match') : null,
            ),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: Text(tr('Cancel'))),
          FilledButton(
            onPressed: () {
              if (_form.currentState!.validate()) Navigator.pop(context, _pw.text);
            },
            child: Text(tr('Reset')),
          ),
        ],
      );
}

// ── Users filter sheet ──────────────────────────────────────────────────────

class UserFilterSheet extends ConsumerWidget {
  const UserFilterSheet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final f = ref.watch(userSheetFiltersProvider);
    final q = ref.read(userSheetFiltersProvider.notifier);
    Widget section(String title, String key, List<(String, String)> options, {String? fallback}) => Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(tr(title), style: Theme.of(context).textTheme.labelLarge),
            const SizedBox(height: 6),
            Wrap(spacing: 8, runSpacing: 6, children: [
              for (final (v, l) in options)
                ChoiceChip(
                  label: Text(tr(l)),
                  selected: (f[key] ?? fallback) == v,
                  onSelected: (on) => q.set(key, on && v != fallback ? v : null),
                ),
            ]),
          ]),
        );
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(child: Text(tr('Filters'), style: Theme.of(context).textTheme.titleLarge)),
            TextButton(onPressed: q.clear, child: Text(tr('Clear filters'))),
          ]),
          section('Role', 'role', const [('USER', 'Members'), ('ADMIN', 'Admins'), ('SUPER_ADMIN', 'Super admins')]),
          section('Joined', 'joined', const [('today', 'Today'), ('7d', 'Last 7 days'), ('30d', 'Last 30 days'), ('90d', 'Last 90 days')]),
          section('Heard about', 'heardAbout', [for (final o in heardAboutOptions) (o.code, o.label)]),
          section('Sort by', 'sortBy', const [('joined', 'Newest'), ('name', 'Name'), ('email', 'Email'), ('role', 'Role')], fallback: 'joined'),
          FilledButton(onPressed: () => Navigator.of(context).pop(), child: Text(tr('Show results'))),
        ]),
      ),
    );
  }
}

// ── User detail ─────────────────────────────────────────────────────────────

class AdminUserDetailScreen extends ConsumerWidget {
  const AdminUserDetailScreen({super.key, required this.userId});

  final String userId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detail = ref.watch(adminUserDetailProvider(userId));
    final d = detail.value;
    final actions = d == null ? const <PopupMenuEntry<String>>[] : userActionItems(d.user, callerRole: ref.watch(currentUserProvider)?.role);
    return Scaffold(
      appBar: AppBar(
        title: Text(tr('User details')),
        actions: [
          if (d != null)
            IconButton(
              tooltip: tr('Send notification'),
              icon: const Icon(Icons.campaign_outlined),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => AdminBroadcastScreen(user: d.user)),
              ),
            ),
          if (d != null && actions.isNotEmpty)
            PopupMenuButton<String>(
              tooltip: tr('Actions'),
              itemBuilder: (_) => actions,
              onSelected: (a) async {
                final done = await runUserAction(context, ref, d.user, a);
                if (!done) return;
                ref.invalidate(adminUsersProvider);
                if (a == 'delete') {
                  if (context.mounted) Navigator.of(context).pop();
                } else {
                  ref
                    ..invalidate(adminUserDetailProvider(userId))
                    ..invalidate(adminUserActivityProvider(userId));
                }
              },
            ),
        ],
      ),
      body: SafeArea(
        child: AsyncSection<AdminUserDetail>(
          value: detail,
          onRetry: () => ref.invalidate(adminUserDetailProvider(userId)),
          data: (d) => RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(adminUserActivityProvider(userId));
              ref.invalidate(adminUserDetailProvider(userId));
              await ref.read(adminUserDetailProvider(userId).future);
            },
            child: _DetailBody(d: d),
          ),
        ),
      ),
    );
  }
}

class _DetailBody extends ConsumerWidget {
  const _DetailBody({required this.d});

  final AdminUserDetail d;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final u = d.user;
    final date = DateFormat.yMMMd();
    final rows = <(IconData, String, String?)>[
      (Icons.email_outlined, 'Email', u.email),
      (Icons.phone_outlined, 'Phone', u.phoneNo),
      (Icons.chat_outlined, 'WhatsApp', d.whatsappNo),
      (Icons.place_outlined, 'Location', [?d.location, ?d.state, ?u.country].join(', ')),
      (Icons.work_outline, 'Occupation', [?d.occupation, ?d.company].join(' · ')),
      (Icons.link, 'Website', d.website),
      (Icons.campaign_outlined, 'Heard about', d.heardAbout == null ? tr('Not provided') : tr(heardAboutLabel(d.heardAbout))),
      (Icons.calendar_today_outlined, 'Joined', u.createdAt == null ? null : date.format(u.createdAt!.toLocal())),
      (Icons.schedule, 'Last active', d.lastActiveAt == null ? null : timeAgo(d.lastActiveAt!)),
    ];
    final activity = ref.watch(adminUserActivityProvider(u.id));

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: [
        Center(child: AppAvatar(name: u.name, imagePath: u.avatar, size: 84)),
        const SizedBox(height: 10),
        Text(u.name, textAlign: TextAlign.center, style: theme.textTheme.titleLarge),
        Text('@${u.userName}', textAlign: TextAlign.center, style: TextStyle(color: theme.colorScheme.onSurfaceVariant)),
        const SizedBox(height: 10),
        Wrap(alignment: WrapAlignment.center, spacing: 6, runSpacing: 6, children: [
          Chip(
            avatar: u.isAdmin ? Icon(u.isSuperAdmin ? Icons.shield : Icons.admin_panel_settings_outlined, size: 16) : null,
            label: Text(roleLabel(u.role)),
            visualDensity: VisualDensity.compact,
          ),
          if (u.isTrusted)
            Chip(
              avatar: const Icon(Icons.verified, size: 16, color: AppColors.primaryDarker),
              label: Text(tr('Trusted')),
              visualDensity: VisualDensity.compact,
            ),
          if (u.isBlocked)
            Chip(
              label: Text(tr('Blocked'), style: TextStyle(color: theme.colorScheme.error)),
              visualDensity: VisualDensity.compact,
            ),
          if (!d.isActive) Chip(label: Text(tr('Deactivated')), visualDensity: VisualDensity.compact),
        ]),
        const SizedBox(height: 16),
        Row(children: [
          for (final (n, l) in [(d.posts, 'Posts'), (d.comments, 'Comments'), (d.communities, 'Communities')])
            Expanded(
              child: Card(
                margin: const EdgeInsets.symmetric(horizontal: 4),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Column(children: [
                    Text('$n', style: theme.textTheme.titleLarge),
                    Text(tr(l), style: theme.textTheme.labelMedium, overflow: TextOverflow.ellipsis),
                  ]),
                ),
              ),
            ),
        ]),
        const SizedBox(height: 12),
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(tr('Profile completion ${u.profileCompletion}%'), style: theme.textTheme.labelLarge),
              const SizedBox(height: 6),
              LinearProgressIndicator(value: u.profileCompletion / 100),
              const SizedBox(height: 12),
              for (final (icon, label, value) in rows)
                if (value != null && value.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Icon(icon, size: 18, color: theme.colorScheme.onSurfaceVariant),
                      const SizedBox(width: 10),
                      SizedBox(width: 96, child: Text(tr(label), style: theme.textTheme.labelMedium)),
                      Expanded(child: Text(value)),
                    ]),
                  ),
              if (d.bio != null) ...[
                const Divider(height: 20),
                Text(d.bio!),
              ],
            ]),
          ),
        ),
        const SizedBox(height: 16),
        Text(tr('Admin actions on this user'), style: theme.textTheme.titleMedium),
        const SizedBox(height: 6),
        ...activity.when(
          data: (logs) => logs.isEmpty
              ? [Text(tr('No admin actions recorded yet.'), style: TextStyle(color: theme.colorScheme.onSurfaceVariant))]
              : [
                  for (final log in logs)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      leading: Icon(Icons.history, color: AuditFormat.actionColor(log.action)),
                      title: Text(AuditFormat.titleCaseCode(log.action)),
                      subtitle: Text([log.actor?.name ?? 'System', if (log.createdAt != null) timeAgo(log.createdAt!)].join(' · ')),
                    ),
                ],
          loading: () => [const LinearProgressIndicator()],
          error: (e, _) => [Text(e is ApiException ? e.message : '$e', style: TextStyle(color: theme.colorScheme.error))],
        ),
      ],
    );
  }
}

// ── Add user ────────────────────────────────────────────────────────────────

class AddUserScreen extends ConsumerStatefulWidget {
  const AddUserScreen({super.key});

  @override
  ConsumerState<AddUserScreen> createState() => _AddUserScreenState();
}

class _AddUserScreenState extends ConsumerState<AddUserScreen> {
  final _form = GlobalKey<FormState>();
  final _userName = TextEditingController();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _password = TextEditingController();
  RefItem? _country;
  String _role = 'USER';
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    for (final c in [_userName, _name, _email, _phone, _password]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref.read(adminToolsRepositoryProvider).createUser(NewUserInput(
            userName: _userName.text,
            displayName: _name.text,
            password: _password.text,
            email: _email.text,
            phoneNo: _phone.text,
            countryId: int.tryParse(_country?.id ?? ''),
            role: _role,
          ));
      ref.invalidate(adminUsersProvider);
      if (!mounted) return;
      context.showSnack(tr('User created'));
      Navigator.of(context).pop();
    } on ApiException catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    // Same rule as the server (backend common/user-lookup.ts usernameSchema).
    final userNameRe = RegExp(r'^[A-Za-z0-9_\u0B80-\u0BFF]+$');
    final emailRe = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
    return Scaffold(
      appBar: AppBar(title: Text(tr('Add user'))),
      body: SafeArea(
        child: Form(
          key: _form,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              TextFormField(
                controller: _userName,
                decoration: InputDecoration(labelText: tr('Username'), prefixText: '@'),
                textInputAction: TextInputAction.next,
                validator: (v) {
                  final t = (v ?? '').trim();
                  if (t.length < 3 || t.length > 20) return tr('3–20 characters');
                  return userNameRe.hasMatch(t) ? null : tr('Letters, numbers and _ only');
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _name,
                decoration: InputDecoration(labelText: tr('Display name')),
                textInputAction: TextInputAction.next,
                validator: (v) => (v ?? '').trim().isEmpty ? tr('Display name is required') : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _email,
                decoration: InputDecoration(labelText: _role == 'ADMIN' ? tr('Email') : tr('Email or phone')),
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                // Same rules as the server: admins need an email, anyone needs email or phone.
                validator: (v) {
                  final t = (v ?? '').trim();
                  if (t.isNotEmpty && !emailRe.hasMatch(t)) return tr('Enter a valid email');
                  if (t.isEmpty && _role == 'ADMIN') return tr('Email is required for admin accounts');
                  if (t.isEmpty && _phone.text.trim().isEmpty) return tr('Enter an email or a phone number');
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _phone,
                decoration: InputDecoration(labelText: tr('Phone'), hintText: '+44…'),
                keyboardType: TextInputType.phone,
                textInputAction: TextInputAction.next,
              ),
              const SizedBox(height: 12),
              PasswordField(
                controller: _password,
                label: tr('Password'),
                autofillHints: const [AutofillHints.newPassword],
                validator: (v) {
                  final e = Validators.strongPassword(v);
                  return e == null ? null : tr(e);
                },
              ),
              const SizedBox(height: 12),
              LocationFields(
                country: _country,
                state: null,
                city: null,
                requireCountry: false,
                showDivisions: false,
                onChanged: (c, _, _) => setState(() => _country = c),
              ),
              // Only a Super Admin may create admin accounts (the server checks too).
              if (ref.watch(currentUserProvider)?.isSuperAdmin ?? false) ...[
                const SizedBox(height: 16),
                Text(tr('Role'), style: Theme.of(context).textTheme.labelLarge),
                const SizedBox(height: 6),
                SegmentedButton<String>(
                  segments: [
                    ButtonSegment(value: 'USER', label: Text(tr('Member')), icon: const Icon(Icons.person_outline)),
                    ButtonSegment(value: 'ADMIN', label: Text(tr('Admin')), icon: const Icon(Icons.admin_panel_settings_outlined)),
                  ],
                  selected: {_role},
                  onSelectionChanged: (s) => setState(() => _role = s.first),
                ),
                if (_role == 'ADMIN') ...[
                  const SizedBox(height: 6),
                  Text(
                    tr('Admins can approve content and manage members.'),
                    style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
                  ),
                ],
              ],
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
              ],
              const SizedBox(height: 20),
              LoadingButton(label: tr('Create user'), loading: _saving, onPressed: _save),
            ],
          ),
        ),
      ),
    );
  }
}

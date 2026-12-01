import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:tamilya/core/i18n/i18n.dart';

import '../../../core/config/app_config.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/extensions.dart';
import '../../../core/utils/launcher.dart';
import '../../../core/widgets/app_avatar.dart';
import '../../../core/widgets/async_section.dart';
import '../../../core/widgets/feedback_widgets.dart';
import '../../../core/widgets/form_scaffold.dart';
import '../../../core/widgets/legal_links.dart';
import '../../../core/widgets/loading_button.dart';
import '../../../core/widgets/paged_list.dart';
import '../../../core/widgets/reason_dialog.dart';
import '../../auth/presentation/controllers/auth_controller.dart';
import '../../chat/data/chat_repository.dart' show chatEnabledProvider;
import '../../community/domain/entities/community.dart';
import '../../community/presentation/screens/create_post_screen.dart';
import '../../feed/domain/entities/post.dart';
import '../../feed/presentation/widgets/post_card.dart';
import '../domain/profile.dart';
import 'account_safety.dart';
import 'profile_controllers.dart';

/// My profile (both roles): photo, details, completion, and shortcuts to
/// edit, saved posts, notification settings and logout.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key, required this.basePath});

  /// `/profile` or `/admin/profile` — sub-pages live under it.
  final String basePath;

  Future<void> _logout(BuildContext context, WidgetRef ref) async {
    final ok = await confirmAction(
      context,
      title: tr('Log out?'),
      message: tr("You'll need to sign in again to use Tamilya on this device."),
      confirmLabel: tr('Log out'),
    );
    if (ok) await ref.read(authControllerProvider.notifier).logout();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(profileProvider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: Text(tr('My profile'))),
      body: SafeArea(
        child: !profile.hasValue
            ? (profile.hasError
                ? ErrorView(
                    message: AsyncSection.errorMessage(profile.error),
                    onRetry: () => ref.invalidate(profileProvider),
                  )
                : const Center(child: CircularProgressIndicator()))
            : RefreshIndicator(
                onRefresh: () => ref.refresh(profileProvider.future),
                child: Builder(builder: (context) {
                  final p = profile.requireValue;
                  return ListView(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                    children: [
                      Center(child: AppAvatar(name: p.displayName, imagePath: p.avatar, size: 96)),
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Flexible(
                            child: Text(p.displayName,
                                textAlign: TextAlign.center, style: theme.textTheme.headlineSmall),
                          ),
                          if (p.isTrusted) ...[
                            const SizedBox(width: 6),
                            Tooltip(
                              message: tr('Trusted member'),
                              child: const Icon(Icons.verified, color: AppColors.primaryDarker),
                            ),
                          ],
                        ],
                      ),
                      Text(
                        '@${p.userName}${p.isAdmin ? ' · ${p.role == 'SUPER_ADMIN' ? tr('Super Admin') : tr('Administrator')}' : ''}',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                      ),
                      if (p.bio != null) ...[
                        const SizedBox(height: 10),
                        Text(p.bio!, textAlign: TextAlign.center),
                      ],
                      const SizedBox(height: 16),
                      _Completion(percent: p.profileCompletion),
                      const SizedBox(height: 8),
                      FilledButton.icon(
                        onPressed: () => context.push('$basePath/edit'),
                        icon: const Icon(Icons.edit_outlined),
                        label: Text(tr('Edit profile')),
                      ),
                      const SizedBox(height: 8),
                      _Details(profile: p),
                      const Divider(height: 32),
                      if (!p.isAdmin)
                        ListTile(
                          leading: const Icon(Icons.person_outline),
                          title: Text(tr('View my profile')),
                          subtitle: Text(tr('Followers, following and your posts')),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => context.push(AppRoutes.memberProfile(p.id)),
                        ),
                      if (!p.isAdmin)
                        ListTile(
                          leading: const Icon(Icons.bookmark_outline),
                          title: Text(tr('Saved posts')),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => context.push('$basePath/saved'),
                        ),
                      if (!p.isAdmin)
                        ListTile(
                          leading: const Icon(Icons.slow_motion_video_outlined),
                          title: Text(tr('My reels')),
                          subtitle: Text(tr('Your reels and the ones you saved')),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => context.push('$basePath/reels'),
                        ),
                      ListTile(
                        leading: const Icon(Icons.translate),
                        title: Text(tr('Language')),
                        trailing: Text(ref.watch(languageProvider).nativeName),
                        onTap: () => ref.read(languageProvider.notifier).toggle(),
                      ),
                      ListTile(
                        leading: const Icon(Icons.notifications_outlined),
                        title: Text(tr('Notification settings')),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => context.push('$basePath/notifications'),
                      ),
                      if (!p.isAdmin && (ref.watch(chatEnabledProvider).value ?? false))
                        SwitchListTile(
                          secondary: const Icon(Icons.chat_bubble_outline),
                          title: Text(tr('Allow chats')),
                          subtitle: Text(tr(p.chatAllowed
                              ? 'Anyone can message you'
                              : "You're hidden from member search and nobody can message you")),
                          value: p.chatAllowed,
                          onChanged: (on) async {
                            try {
                              await ref.read(profileProvider.notifier).setChatAllowed(on);
                            } on ApiException catch (e) {
                              if (context.mounted) context.showSnack(e.message, error: true);
                            }
                          },
                        ),
                      if (!p.isAdmin && (ref.watch(chatEnabledProvider).value ?? false))
                        SwitchListTile(
                          secondary: const Icon(Icons.circle),
                          title: Text(tr("Show when I'm online")),
                          subtitle: Text(tr(p.showPresence
                              ? "Others can see when you're online or when you were last active"
                              : "Your online status and last seen are hidden — and you won't see anyone else's either")),
                          value: p.showPresence,
                          onChanged: (on) async {
                            try {
                              await ref.read(profileProvider.notifier).setShowPresence(on);
                            } on ApiException catch (e) {
                              if (context.mounted) context.showSnack(e.message, error: true);
                            }
                          },
                        ),
                      ListTile(
                        leading: const Icon(Icons.block),
                        title: Text(tr('Blocked users')),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => context.push('$basePath/blocked'),
                      ),
                      ListTile(
                        leading: const Icon(Icons.privacy_tip_outlined),
                        title: Text(tr('Privacy Policy')),
                        trailing: const Icon(Icons.open_in_new, size: 18),
                        onTap: () => openExternal(context, legalUri(ref.read(appConfigProvider).apiBaseUrl, 'privacy')),
                      ),
                      ListTile(
                        leading: const Icon(Icons.description_outlined),
                        title: Text(tr('Terms of Use')),
                        trailing: const Icon(Icons.open_in_new, size: 18),
                        onTap: () => openExternal(context, legalUri(ref.read(appConfigProvider).apiBaseUrl, 'terms')),
                      ),
                      ListTile(
                        leading: Icon(Icons.logout, color: theme.colorScheme.error),
                        title: Text(tr('Log out'), style: TextStyle(color: theme.colorScheme.error)),
                        onTap: () => _logout(context, ref),
                      ),
                      if (!p.isAdmin)
                        ListTile(
                          leading: Icon(Icons.delete_forever_outlined, color: theme.colorScheme.error),
                          title: Text(tr('Delete account'), style: TextStyle(color: theme.colorScheme.error)),
                          onTap: () => deleteAccountFlow(context, ref),
                        ),
                    ],
                  );
                }),
              ),
      ),
    );
  }
}

class _Completion extends StatelessWidget {
  const _Completion({required this.percent});

  final int percent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(tr('Profile $percent% complete'), style: theme.textTheme.labelLarge),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: LinearProgressIndicator(
            value: percent / 100,
            minHeight: 8,
            color: percent >= 100 ? AppColors.success : AppColors.primaryDark,
            backgroundColor: theme.colorScheme.surfaceContainerHighest,
          ),
        ),
      ],
    );
  }
}

class _Details extends StatelessWidget {
  const _Details({required this.profile});

  final UserProfile profile;

  @override
  Widget build(BuildContext context) {
    final p = profile;
    final rows = <(IconData, String, String?, Uri?)>[
      (Icons.mail_outline, 'Email', p.email, null),
      (Icons.phone_outlined, 'Phone', p.phoneNo, null),
      (Icons.chat_outlined, 'WhatsApp', p.whatsappNo, null),
      (Icons.public, 'Country', [?p.location, ?p.state, ?p.country].join(', '), null),
      (Icons.work_outline, 'Work', [?p.occupation, ?p.company].join(' at '), null),
      (Icons.language, 'Website', p.website, p.website == null ? null : webUri(p.website!)),
      (Icons.link, 'LinkedIn', p.linkedinUrl, p.linkedinUrl == null ? null : webUri(p.linkedinUrl!)),
      (Icons.groups_outlined, 'Communities', p.communityCount > 0 ? '${p.communityCount} joined' : null, null),
    ];
    return Column(
      children: [
        for (final (icon, label, value, uri) in rows)
          if (value != null && value.isNotEmpty)
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: Icon(icon),
              title: Text(label),
              subtitle: Text(value),
              onTap: uri == null ? null : () => openExternal(context, uri),
            ),
      ],
    );
  }
}

// ── Edit ────────────────────────────────────────────────────────────────────

class EditProfileScreen extends ConsumerStatefulWidget {
  const EditProfileScreen({super.key});

  @override
  ConsumerState<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<EditProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final _c = <String, TextEditingController>{};
  PickedImage? _avatar;
  bool _saving = false;
  String? _error;

  static const _fields = [
    ('displayName', 'Display name', 60, 1),
    ('bio', 'Bio', 300, 3),
    ('whatsappNo', 'WhatsApp number', 20, 1),
    ('occupation', 'Occupation', 100, 1),
    ('company', 'Company', 100, 1),
    ('location', 'Area / locality', 100, 1),
    ('website', 'Website', 200, 1),
    ('linkedinUrl', 'LinkedIn URL', 200, 1),
  ];

  @override
  void initState() {
    super.initState();
    final p = ref.read(profileProvider).value;
    final initial = {
      'displayName': p?.displayName,
      'bio': p?.bio,
      'whatsappNo': p?.whatsappNo,
      'occupation': p?.occupation,
      'company': p?.company,
      'location': p?.location,
      'website': p?.website,
      'linkedinUrl': p?.linkedinUrl,
    };
    for (final (key, _, _, _) in _fields) {
      _c[key] = TextEditingController(text: initial[key] ?? '');
    }
  }

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickAvatar() async {
    try {
      final f = await ref.read(imagePickerProvider).pickImage(
            source: ImageSource.gallery,
            maxWidth: 800,
            imageQuality: 85,
          );
      if (f != null) {
        final bytes = await f.readAsBytes();
        if (mounted) setState(() => _avatar = PickedImage(name: f.name, bytes: bytes));
      }
    } on Exception {
      if (mounted) setState(() => _error = 'Could not open your photos.');
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate() || _saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    String t(String k) => _c[k]!.text.trim();
    try {
      await ref.read(profileProvider.notifier).save(
            ProfileUpdate(
              displayName: t('displayName'),
              bio: t('bio'),
              whatsappNo: t('whatsappNo'),
              occupation: t('occupation'),
              company: t('company'),
              location: t('location'),
              website: t('website'),
              linkedinUrl: t('linkedinUrl'),
            ),
            avatar: _avatar,
          );
      if (mounted) {
        context.showSnack(tr('Profile updated'));
        context.pop();
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = ref.watch(profileProvider).value;
    return FormScaffold(
      title: tr('Edit profile'),
      children: [
        Center(
          child: Stack(
            children: [
              _avatar != null
                  ? ClipOval(child: Image.memory(_avatar!.bytes, width: 96, height: 96, fit: BoxFit.cover))
                  : AppAvatar(name: p?.displayName ?? '', imagePath: p?.avatar, size: 96),
              Positioned(
                right: 0,
                bottom: 0,
                child: IconButton.filled(
                  tooltip: tr('Change photo'),
                  onPressed: _saving ? null : _pickAvatar,
                  icon: const Icon(Icons.photo_camera_outlined, size: 18),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Form(
          key: _formKey,
          child: Column(
            children: [
              for (final (key, label, max, lines) in _fields)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: TextFormField(
                    controller: _c[key],
                    enabled: !_saving,
                    maxLength: max,
                    minLines: lines,
                    maxLines: lines == 1 ? 1 : 5,
                    keyboardType: key == 'whatsappNo'
                        ? TextInputType.phone
                        : key == 'website' || key == 'linkedinUrl'
                            ? TextInputType.url
                            : null,
                    decoration: InputDecoration(labelText: label, counterText: ''),
                    validator: key == 'displayName'
                        ? (v) => (v ?? '').trim().length < 2 ? 'At least 2 characters' : null
                        : null,
                  ),
                ),
            ],
          ),
        ),
        Text(
          tr('Email, phone and country are fixed after registration.'),
          style: Theme.of(context).textTheme.bodySmall,
        ),
        if (_error != null) ...[const SizedBox(height: 12), ErrorBanner(message: _error!)],
        const SizedBox(height: 20),
        LoadingButton(label: tr('Save changes'), loading: _saving, onPressed: _save),
      ],
    );
  }
}

// ── Saved posts ─────────────────────────────────────────────────────────────

class SavedPostsScreen extends ConsumerWidget {
  const SavedPostsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(title: Text(tr('Saved posts'))),
      body: SafeArea(
        child: PagedListView<Post>(
          provider: savedPostsProvider,
          emptyIcon: Icons.bookmark_outline,
          emptyMessage: tr('Posts you save appear here.'),
          itemBuilder: (context, post) => PostCard(
            key: ValueKey(post.id),
            post: post,
            actions: ref.read(savedPostsProvider.notifier),
          ),
        ),
      ),
    );
  }
}

// ── Notification settings ───────────────────────────────────────────────────

class NotificationSettingsScreen extends ConsumerWidget {
  const NotificationSettingsScreen({super.key});

  /// Types a member can mute (same groups as the web Settings tab).
  static const groups = [
    ('Likes on my posts', ['NEW_LIKE']),
    ('Comments on my posts', ['NEW_COMMENT']),
    ('New posts in my communities', ['COMMUNITY_POST']),
    ('New members in my communities', ['COMMUNITY_MEMBER_JOINED']),
    ('Interest in my jobs', ['JOB_INTEREST']),
    ('Approval updates', [
      'POST_APPROVED', 'POST_REJECTED', 'POST_NEEDS_INFO', //
      'COMMUNITY_APPROVED', 'COMMUNITY_REJECTED', 'COMMUNITY_NEEDS_INFO',
      'BUSINESS_APPROVED', 'BUSINESS_REJECTED', 'BUSINESS_NEEDS_INFO',
      'EVENT_APPROVED', 'EVENT_REJECTED', 'EVENT_NEEDS_INFO',
      'JOB_APPROVED', 'JOB_REJECTED', 'JOB_NEEDS_INFO',
    ]),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.watch(preferencesProvider);

    Future<void> update(NotificationPreferences next) async {
      try {
        await ref.read(preferencesProvider.notifier).apply(next);
      } on ApiException catch (e) {
        if (context.mounted) context.showSnack(e.message, error: true);
      }
    }

    return Scaffold(
      appBar: AppBar(title: Text(tr('Notification settings'))),
      body: SafeArea(
        child: AsyncSection<NotificationPreferences>(
          value: prefs,
          onRetry: () => ref.invalidate(preferencesProvider),
          data: (p) => ListView(
            padding: const EdgeInsets.symmetric(vertical: 8),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                child: Text(tr('Notify me about')),
              ),
              for (final (label, types) in groups)
                SwitchListTile(
                  title: Text(label),
                  value: !types.every(p.mutedTypes.contains),
                  onChanged: (on) => unawaited(update(p.copyWith(
                    mutedTypes: on ? (p.mutedTypes.difference(types.toSet())) : {...p.mutedTypes, ...types},
                  ))),
                ),
              const Divider(),
              SwitchListTile(
                title: Text(tr('Email digest')),
                subtitle: Text(tr('A summary of unread notifications by email')),
                value: p.emailDigestEnabled,
                onChanged: (on) => unawaited(update(p.copyWith(emailDigestEnabled: on))),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

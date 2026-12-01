import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:tamilya/core/i18n/i18n.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/utils/extensions.dart';
import '../../../core/utils/launcher.dart';
import '../../../core/widgets/app_avatar.dart';
import '../../../core/widgets/async_section.dart';
import '../../../core/widgets/feedback_widgets.dart';
import '../../../core/widgets/grid_card.dart';
import '../../../core/widgets/paged_list.dart';
import '../../../core/widgets/reason_dialog.dart';
import '../../../core/widgets/view_mode.dart';
import '../../chat/data/chat_repository.dart';
import '../../chat/presentation/chat_providers.dart';
import '../../chat/presentation/chat_screens.dart';
import '../data/student_connect_repository.dart';
import 'discover_filter_sheet.dart';
import 'student_connect_controllers.dart';
import 'student_forms.dart';

/// Student Connect hub: Discover / Requests / Connections / Saved, plus the
/// user's own registration status. Registration and chat stay on the web.
class StudentConnectScreen extends ConsumerWidget {
  const StudentConnectScreen({super.key});

  static String profilePath(String userId) => '/student-connect/${Uri.encodeComponent(userId)}';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pending = ref.watch(studentRequestsProvider).value?.received.where((r) => r.status == 'pending').length ?? 0;
    final chat = ref.watch(studentConfigProvider).value?.chatEnabled ?? false;
    return DefaultTabController(
      key: ValueKey(chat),
      length: chat ? 5 : 4,
      child: Scaffold(
        appBar: AppBar(
          title: Text(tr('Student Connect')),
          bottom: TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: [
              Tab(text: tr('Discover')),
              Tab(
                child: Badge(
                  isLabelVisible: pending > 0,
                  label: Text(tr('$pending')),
                  offset: const Offset(12, -4),
                  child: Text(tr('Requests')),
                ),
              ),
              Tab(text: tr('Connections')),
              Tab(text: tr('Saved')),
              if (chat)
                Tab(
                  child: Badge(
                    isLabelVisible: (ref.watch(chatUnreadProvider).value ?? 0) > 0,
                    label: Text(tr('${ref.watch(chatUnreadProvider).value ?? 0}')),
                    offset: const Offset(12, -4),
                    child: Text(tr('Chats')),
                  ),
                ),
            ],
          ),
        ),
        body: SafeArea(
          child: TabBarView(children: [
            const _Discover(),
            const _Requests(),
            const _Connections(),
            const _Saved(),
            if (chat) const ChatInboxList(),
          ]),
        ),
      ),
    );
  }
}

/// The user's own Student Connect status, with Register / Edit / Mentor.
class _MyStatus extends ConsumerWidget {
  const _MyStatus();

  Future<void> _open(BuildContext context, WidgetRef ref, String path, Object? extra, String done) async {
    final saved = await context.push<bool>(path, extra: extra);
    if (saved == true && context.mounted) {
      ref.invalidate(myStudentProfileProvider);
      context.showSnack(done);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(myStudentProfileProvider);
    return me.maybeWhen(
      data: (p) {
        if (p == null) {
          return Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(tr("You're browsing as a guest. Create your student profile to connect with students and mentors.")),
                const SizedBox(height: 8),
                FilledButton(
                  onPressed: () => _open(context, ref, '/student-connect/profile', null, 'Profile created — an admin will verify it.'),
                  child: Text(tr('Create my student profile')),
                ),
              ]),
            ),
          );
        }
        final mentor = p.mentorStatus == 'verified' || p.mentorStatus == 'inactive';
        final (String text, IconData icon) = p.verified
            ? (
                'Your student profile is verified${p.isMentor ? ' · Verified mentor' : p.mentorStatus == 'pending' ? ' · Mentor application pending' : ''}.',
                Icons.verified_outlined,
              )
            : p.graduateStatus == 'prospective'
                ? ('You are registered as a prospective student.', Icons.school_outlined)
                : p.lastRejectionReason != null
                    ? ('Admin needs more info: ${p.lastRejectionReason}', Icons.help_outline)
                    : ('Your student profile is being reviewed.', Icons.hourglass_top);
        final canMentor = p.verified && p.graduateStatus != 'prospective' && p.mentorStatus != 'pending';
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          InfoBanner(message: text, icon: icon),
          Wrap(spacing: 8, children: [
            TextButton.icon(
              onPressed: () => _open(context, ref, '/student-connect/profile', p, 'Profile saved'),
              icon: const Icon(Icons.edit_outlined, size: 18),
              label: Text(tr('Edit my profile')),
            ),
            if (canMentor)
              TextButton.icon(
                onPressed: () => _open(context, ref, '/student-connect/mentor', p,
                    mentor ? 'Mentor settings saved' : 'Mentor application sent'),
                icon: const Icon(Icons.volunteer_activism_outlined, size: 18),
                label: Text(mentor ? 'Mentor settings' : 'Become a mentor'),
              ),
          ]),
        ]);
      },
      orElse: () => const SizedBox.shrink(),
    );
  }
}

class _StudentTile extends StatelessWidget {
  const _StudentTile({
    super.key,
    required this.name,
    required this.subtitle,
    this.photoUrl,
    this.verified = false,
    this.mentor = false,
    this.trailing,
    this.onTap,
  });

  final String name;
  final String subtitle;
  final String? photoUrl;
  final bool verified, mentor;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: ListTile(
        onTap: onTap,
        leading: AppAvatar(name: name, imagePath: photoUrl),
        title: Row(
          children: [
            Flexible(child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis)),
            if (verified) ...[
              const SizedBox(width: 4),
              const Icon(Icons.verified, size: 16, color: AppColors.primaryDarker),
            ],
          ],
        ),
        subtitle: Text(
          [if (mentor) 'Verified mentor', if (subtitle.isNotEmpty) subtitle].join(' · '),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: trailing,
      ),
    );
  }
}

// ── Discover ────────────────────────────────────────────────────────────────

class _Discover extends ConsumerStatefulWidget {
  const _Discover();

  @override
  ConsumerState<_Discover> createState() => _DiscoverState();
}

class _DiscoverState extends ConsumerState<_Discover> {
  late final _c = TextEditingController(text: ref.read(studentSearchProvider).q);
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(studentSearchProvider);
    final n = ref.read(studentSearchProvider.notifier);
    final grid = ref.watch(gridViewProvider('students'));
    return PagedListView<StudentProfile>(
      provider: discoverProvider,
      separator: grid ? 12 : 8,
      gridColumns: grid ? gridColumnsFor : null,
      emptyIcon: Icons.school_outlined,
      emptyMessage: tr('No students match yet. Try a different search.'),
      header: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _MyStatus(),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(
              child: TextField(
                controller: _c,
                onChanged: (v) {
                  _debounce?.cancel();
                  _debounce = Timer(const Duration(milliseconds: 350), () => n.setQuery(v));
                },
                decoration: InputDecoration(
                  hintText: tr('Search name, university or course'),
                  prefixIcon: const Icon(Icons.search),
                  isDense: true,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Badge(
              isLabelVisible: s.filters.isNotEmpty,
              label: Text('${s.filters.length}'),
              child: IconButton.outlined(
                tooltip: tr('Filters'),
                icon: const Icon(Icons.tune),
                onPressed: () => showModalBottomSheet<void>(
                  context: context,
                  isScrollControlled: true,
                  showDragHandle: true,
                  builder: (_) => const DiscoverFilterSheet(),
                ),
              ),
            ),
            const SizedBox(width: 8),
            const ViewModeToggle(page: 'students'),
          ]),
          const SizedBox(height: 8),
          Wrap(spacing: 8, children: [
            FilterChip(label: Text(tr('Mentors only')), selected: s.mentorOnly, onSelected: n.setMentorOnly),
            FilterChip(label: Text(tr('Verified only')), selected: s.verifiedOnly, onSelected: n.setVerifiedOnly),
          ]),
        ],
      ),
      itemBuilder: (context, p) => grid
          ? _StudentGridTile(
              key: ValueKey(p.userId),
              profile: p,
              onTap: () => context.push(StudentConnectScreen.profilePath(p.userId)),
            )
          : _StudentTile(
        key: ValueKey(p.userId),
        name: p.firstName,
        photoUrl: p.photoUrl,
        verified: p.verified,
        mentor: p.isMentor,
        subtitle: [p.studyText, p.placeText].where((t) => t.isNotEmpty).join('\n'),
        trailing: p.isConnected
            ? Icon(Icons.people_alt_outlined, semanticLabel: tr('Connected'))
            : p.isSaved
                ? Icon(Icons.bookmark, color: AppColors.primaryDarker, semanticLabel: tr('Saved'))
                : null,
        onTap: () => context.push(StudentConnectScreen.profilePath(p.userId)),
      ),
    );
  }
}

// ── Requests ────────────────────────────────────────────────────────────────

class _Requests extends ConsumerWidget {
  const _Requests();

  Future<void> _respond(BuildContext context, WidgetRef ref, StudentRequest r, bool accept) async {
    try {
      await ref.read(studentConnectRepositoryProvider).respond(r.id, accept: accept);
      ref
        ..invalidate(studentRequestsProvider)
        ..invalidate(studentConnectionsProvider);
      if (context.mounted) context.showSnack(accept ? 'You are now connected with ${r.firstName}' : 'Request declined');
    } on ApiException catch (e) {
      if (context.mounted) context.showSnack(e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final requests = ref.watch(studentRequestsProvider);
    final theme = Theme.of(context);
    return RefreshIndicator(
      onRefresh: () => ref.refresh(studentRequestsProvider.future),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          AsyncSection<StudentRequests>(
            value: requests,
            onRetry: () => ref.invalidate(studentRequestsProvider),
            data: (r) {
              final incoming = r.received.where((x) => x.status == 'pending').toList();
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(tr('Received'), style: theme.textTheme.titleMedium),
                  const SizedBox(height: 8),
                  if (incoming.isEmpty) EmptyHint(message: tr('No pending requests.'), icon: Icons.mark_email_read_outlined),
                  for (final x in incoming)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Card(
                        margin: EdgeInsets.zero,
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(children: [
                                AppAvatar(name: x.firstName, imagePath: x.photoUrl, size: 36),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    [x.firstName, ?x.course].join(' · '),
                                    style: theme.textTheme.titleSmall,
                                  ),
                                ),
                              ]),
                              const SizedBox(height: 8),
                              Text(x.message),
                              const SizedBox(height: 8),
                              Wrap(alignment: WrapAlignment.end, spacing: 8, children: [
                                TextButton(onPressed: () => _respond(context, ref, x, false), child: Text(tr('Decline'))),
                                FilledButton(
                                  style: FilledButton.styleFrom(minimumSize: const Size(0, 40)),
                                  onPressed: () => _respond(context, ref, x, true),
                                  child: Text(tr('Accept')),
                                ),
                              ]),
                            ],
                          ),
                        ),
                      ),
                    ),
                  const SizedBox(height: 16),
                  Text(tr('Sent'), style: theme.textTheme.titleMedium),
                  const SizedBox(height: 8),
                  if (r.sent.isEmpty) EmptyHint(message: tr("You haven't sent any requests."), icon: Icons.outbox_outlined),
                  for (final x in r.sent)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: _StudentTile(
                        name: x.firstName,
                        photoUrl: x.photoUrl,
                        verified: x.verified,
                        subtitle: [?x.course, if (x.createdAt != null) timeAgo(x.createdAt!)].join(' · '),
                        trailing: Text(_cap(x.status)),
                        onTap: () => context.push(StudentConnectScreen.profilePath(x.otherUserId)),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

String _cap(String s) => s.isEmpty ? s : '${s[0].toUpperCase()}${s.substring(1)}';

// ── Connections / Saved ─────────────────────────────────────────────────────

class _Connections extends ConsumerWidget {
  const _Connections();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final list = ref.watch(studentConnectionsProvider);
    return RefreshIndicator(
      onRefresh: () => ref.refresh(studentConnectionsProvider.future),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          AsyncSection<List<StudentConnection>>(
            value: list,
            onRetry: () => ref.invalidate(studentConnectionsProvider),
            data: (items) => items.isEmpty
                ? EmptyHint(message: tr('No connections yet. Find someone in Discover!'), icon: Icons.people_outline)
                : Column(children: [
                    for (final c in items)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: _StudentTile(
                          name: c.firstName,
                          photoUrl: c.photoUrl,
                          verified: c.verified,
                          subtitle: [?c.course, if (c.connectedAt != null) 'connected ${timeAgo(c.connectedAt!)}'].join(' · '),
                          onTap: () => context.push(StudentConnectScreen.profilePath(c.otherUserId)),
                        ),
                      ),
                  ]),
          ),
        ],
      ),
    );
  }
}

class _Saved extends ConsumerWidget {
  const _Saved();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final list = ref.watch(savedStudentsProvider);
    return RefreshIndicator(
      onRefresh: () => ref.refresh(savedStudentsProvider.future),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          AsyncSection<List<StudentProfile>>(
            value: list,
            onRetry: () => ref.invalidate(savedStudentsProvider),
            data: (items) => items.isEmpty
                ? EmptyHint(message: tr('Profiles you save appear here.'), icon: Icons.bookmark_outline)
                : Column(children: [
                    for (final p in items)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: _StudentTile(
                          name: p.firstName,
                          photoUrl: p.photoUrl,
                          verified: p.verified,
                          mentor: p.isMentor,
                          subtitle: p.studyText,
                          onTap: () => context.push(StudentConnectScreen.profilePath(p.userId)),
                        ),
                      ),
                  ]),
          ),
        ],
      ),
    );
  }
}

// ── Profile ─────────────────────────────────────────────────────────────────

class StudentProfileScreen extends ConsumerStatefulWidget {
  const StudentProfileScreen({super.key, required this.userId});

  final String userId;

  @override
  ConsumerState<StudentProfileScreen> createState() => _StudentProfileScreenState();
}

class _StudentProfileScreenState extends ConsumerState<StudentProfileScreen> {
  bool? _saved;
  bool _requested = false;

  Future<void> _toggleSave() async {
    try {
      final saved = await ref.read(studentConnectRepositoryProvider).toggleSaved(widget.userId);
      if (!mounted) return;
      setState(() => _saved = saved);
      if (ref.exists(discoverProvider)) ref.read(discoverProvider.notifier).setSaved(widget.userId, saved);
      ref.invalidate(savedStudentsProvider);
    } on ApiException catch (e) {
      if (mounted) context.showSnack(e.message, error: true);
    }
  }

  Future<void> _reportUser(StudentProfile p) async {
    final reason = await showDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text('${tr('Report')} ${p.firstName}'),
        children: [
          for (final (v, l) in const [
            ('spam', 'Spam'),
            ('harassment', 'Harassment'),
            ('misleading', 'Misleading information'),
            ('fake_profile', 'Fake profile'),
            ('other', 'Other'),
          ])
            SimpleDialogOption(onPressed: () => Navigator.of(context).pop(v), child: Text(tr(l))),
        ],
      ),
    );
    if (reason == null || !mounted) return;
    try {
      await ref.read(studentConnectRepositoryProvider).reportUser(p.userId, reason);
      if (mounted) context.showSnack(tr('Thanks — the admins will review your report.'));
    } on ApiException catch (e) {
      if (mounted) context.showSnack(e.message, error: true);
    }
  }

  Future<void> _block(StudentProfile p) async {
    final ok = await confirmAction(
      context,
      title: '${tr('Block')} ${p.firstName}?',
      message: tr("You won't see each other in Student Connect, and they can't message you."),
      confirmLabel: tr('Block'),
      destructive: true,
    );
    if (!ok || !mounted) return;
    try {
      await ref.read(studentConnectRepositoryProvider).blockUser(p.userId);
      ref
        ..invalidate(discoverProvider)
        ..invalidate(studentConnectionsProvider);
      if (mounted) {
        context.showSnack(tr('Blocked'));
        context.pop();
      }
    } on ApiException catch (e) {
      if (mounted) context.showSnack(e.message, error: true);
    }
  }

  Future<void> _connect(StudentProfile p) async {
    final controller = TextEditingController(text: tr('Hi ${p.firstName}, I would love to connect about studying abroad.'));
    final message = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(tr('Connect with ${p.firstName}')),
        content: TextField(
          controller: controller,
          maxLength: 1000,
          minLines: 3,
          maxLines: 6,
          decoration: InputDecoration(labelText: tr('Message')),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(tr('Cancel'))),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(64, 44)),
            onPressed: () => Navigator.of(context).pop(controller.text.trim()),
            child: Text(tr('Send request')),
          ),
        ],
      ),
    );
    controller.dispose();
    if (message == null || message.isEmpty || !mounted) return;
    try {
      await ref.read(studentConnectRepositoryProvider).requestConnection(p.userId, message);
      if (!mounted) return;
      setState(() => _requested = true);
      ref.invalidate(studentRequestsProvider);
      context.showSnack(tr('Request sent to ${p.firstName}'));
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.code == 'STUDENT_CONNECT_REQUEST_PENDING') setState(() => _requested = true);
      context.showSnack(
        e.code == 'STUDENT_PROFILE_REQUIRED'
            ? 'Register your student profile on the Tamilya website first.'
            : e.message,
        error: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(studentProfileProvider(widget.userId));
    final theme = Theme.of(context);
    final p = profile.value;
    final saved = _saved ?? p?.isSaved ?? false;

    return Scaffold(
      appBar: AppBar(
        title: Text(p?.firstName ?? 'Profile'),
        actions: [
          if (p != null)
            PopupMenuButton<String>(
              tooltip: tr('More options'),
              onSelected: (a) => a == 'block' ? _block(p) : _reportUser(p),
              itemBuilder: (_) => [
                PopupMenuItem(value: 'report', child: ListTile(leading: const Icon(Icons.flag_outlined), title: Text(tr('Report')))),
                PopupMenuItem(value: 'block', child: ListTile(leading: const Icon(Icons.block), title: Text(tr('Block')))),
              ],
            ),
          if (p != null)
            IconButton(
              tooltip: saved ? 'Remove from saved' : 'Save profile',
              onPressed: _toggleSave,
              icon: Icon(saved ? Icons.bookmark : Icons.bookmark_border, color: saved ? AppColors.primaryDarker : null),
            ),
        ],
      ),
      body: SafeArea(
        child: p == null
            ? (profile.hasError
                ? ErrorView(
                    message: AsyncSection.errorMessage(profile.error),
                    onRetry: () => ref.invalidate(studentProfileProvider(widget.userId)),
                  )
                : const Center(child: CircularProgressIndicator()))
            : ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                children: [
                  Center(child: AppAvatar(name: p.firstName, imagePath: p.photoUrl, size: 88)),
                  const SizedBox(height: 10),
                  Text(p.firstName, textAlign: TextAlign.center, style: theme.textTheme.headlineSmall),
                  Text(
                    [p.statusText, if (p.verified) 'Verified', if (p.isMentor) 'Mentor'].join(' · '),
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                  ),
                  const SizedBox(height: 16),
                  if (p.isConnected && (ref.watch(studentConfigProvider).value?.chatEnabled ?? false))
                    FilledButton.icon(
                      onPressed: () async {
                        try {
                          final conv = await ref.read(chatRepositoryProvider).start(p.userId, contextType: 'student_connect');
                          if (!context.mounted) return;
                          await context.push(AppRoutes.messageThread(conv.id), extra: p.firstName);
                        } on ApiException catch (e) {
                          if (context.mounted) context.showSnack(e.message, error: true);
                        }
                      },
                      icon: const Icon(Icons.chat_bubble_outline),
                      label: Text(tr('Message')),
                    )
                  else if (p.isConnected)
                    InfoBanner(message: tr("You're connected."), icon: Icons.people_alt_outlined)
                  else
                    FilledButton.icon(
                      onPressed: _requested ? null : () => _connect(p),
                      icon: const Icon(Icons.person_add_alt),
                      label: Text(_requested ? 'Request sent' : 'Connect'),
                    ),
                  if (p.email != null || p.phone != null) ...[
                    const SizedBox(height: 8),
                    Wrap(spacing: 8, children: [
                      if (p.email != null)
                        OutlinedButton.icon(
                          onPressed: () => openExternal(context, mailUri(p.email!)),
                          icon: const Icon(Icons.mail_outline),
                          label: Text(tr('Email')),
                        ),
                      if (p.phone != null)
                        OutlinedButton.icon(
                          onPressed: () => openExternal(context, telUri(p.phone!)),
                          icon: const Icon(Icons.call_outlined),
                          label: Text(tr('Call')),
                        ),
                    ]),
                  ],
                  const SizedBox(height: 8),
                  for (final (icon, label, value) in [
                    (Icons.school_outlined, 'University', p.universityName),
                    (Icons.menu_book_outlined, 'Course', [?p.course, ?p.studyLevel].join(' · ')),
                    (Icons.event_outlined, 'Year of study', p.yearOfStudy),
                    (Icons.place_outlined, 'Location', p.placeText),
                    (Icons.translate, 'Languages', p.languages.join(', ')),
                  ])
                    if (value != null && value.isNotEmpty)
                      ListTile(dense: true, contentPadding: EdgeInsets.zero, leading: Icon(icon), title: Text(label), subtitle: Text(value)),
                  if (p.shortIntro != null) ...[
                    Text(tr('About'), style: theme.textTheme.titleMedium),
                    const SizedBox(height: 4),
                    Text(p.shortIntro!),
                  ],
                  if (p.isMentor) ...[
                    const SizedBox(height: 16),
                    Text(tr('Mentoring'), style: theme.textTheme.titleMedium),
                    if (p.mentorBio != null) Padding(padding: const EdgeInsets.only(top: 4), child: Text(p.mentorBio!)),
                    if (p.availability != null) Text(tr('Availability: ${_cap(p.availability!)}')),
                    if (p.guidanceAreas.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Wrap(spacing: 6, runSpacing: 6, children: [
                        for (final a in p.guidanceAreas) Chip(label: Text(StudentProfile.areaLabel(a))),
                      ]),
                    ],
                  ],
                ],
              ),
      ),
    );
  }
}

/// Discover grid card: name-seeded cover, overlapping photo, verified tick,
/// mentor badge, study and place, connection / saved state, "View profile".
class _StudentGridTile extends StatelessWidget {
  const _StudentGridTile({super.key, required this.profile, required this.onTap});

  final StudentProfile profile;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = profile;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return GridCard(
      onTap: onTap,
      cover: CoverArt(
        path: null,
        seed: p.firstName,
        icon: Icons.school_rounded,
        badges: [
          if (p.isMentor) CoverBadge(icon: Icons.workspace_premium_outlined, label: tr('Verified mentor'), color: AppColors.amber700),
        ],
      ),
      overlap: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: scheme.surface, width: 3),
          boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 6, offset: Offset(0, 2))],
        ),
        child: AppAvatar(name: p.firstName, imagePath: p.photoUrl, size: 48),
      ),
      footer: SizedBox(
        width: double.infinity,
        child: OutlinedButton(
          style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
          onPressed: onTap,
          child: Text(tr('View profile'), maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
      ),
      children: [
        Row(children: [
          Flexible(
            child: Text(
              p.firstName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
          if (p.verified) ...[
            const SizedBox(width: 4),
            Icon(Icons.verified, size: 16, color: AppColors.primaryDarker, semanticLabel: tr('Verified')),
          ],
        ]),
        if (p.studyText.isNotEmpty) IconLine(icon: Icons.school_outlined, text: p.studyText, maxLines: 2, color: scheme.primary),
        if (p.placeText.isNotEmpty) IconLine(icon: Icons.place_outlined, text: p.placeText),
        if (p.isConnected || p.isSaved)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: p.isConnected
                ? InfoPill(icon: Icons.people_alt_outlined, label: tr('Connected'), color: AppColors.success)
                : InfoPill(icon: Icons.bookmark, label: tr('Saved'), color: AppColors.primaryDarker),
          ),
      ],
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:tamilya/core/i18n/i18n.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/extensions.dart';
import '../../../core/widgets/app_avatar.dart';
import '../../../core/widgets/async_section.dart';
import '../../../core/widgets/reason_dialog.dart';
import '../../approval/data/approval_repository_impl.dart';
import '../data/admin_students_repository.dart';
import '../data/student_connect_repository.dart';

final adminStudentDetailProvider = FutureProvider.autoDispose.family<AdminStudentDetail, String>(
  (ref, userId) => ref.watch(adminStudentsRepositoryProvider).student(userId),
);

final moderationThreadProvider = FutureProvider.autoDispose.family<List<ModerationMessage>, String>(
  (ref, threadId) => ref.watch(adminStudentsRepositoryProvider).threadMessages(threadId),
);

/// Shows a student's private verification document (images only on mobile).
Future<void> showVerificationDocument(BuildContext context, WidgetRef ref, String userId, {required bool isImage}) async {
  if (!isImage) {
    context.showSnack(tr('PDF documents can be viewed on the web admin console.'));
    return;
  }
  try {
    final bytes = await ref.read(approvalRepositoryProvider).verificationDocument(userId);
    if (!context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (context) => Dialog(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(child: InteractiveViewer(child: Image.memory(bytes))),
            TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(tr('Close'))),
          ],
        ),
      ),
    );
  } on ApiException catch (e) {
    if (context.mounted) context.showSnack(e.message, error: true);
  }
}

/// Activate / deactivate and revoke verification or mentor status. Returns
/// true when the action ran.
Future<bool> runStudentAction(BuildContext context, WidgetRef ref, AdminStudent s, String action) async {
  final repo = ref.read(adminStudentsRepositoryProvider);
  try {
    switch (action) {
      case 'deactivate' || 'activate':
        final on = action == 'activate';
        final ok = await confirmAction(
          context,
          title: tr(on ? 'Activate ${s.name}?' : 'Deactivate ${s.name}?'),
          message: tr(on ? 'Their profile shows in Student Connect again.' : 'Their profile is hidden from Student Connect.'),
          confirmLabel: tr(on ? 'Activate' : 'Deactivate'),
          destructive: !on,
        );
        if (!ok) return false;
        await repo.setActive(s.userId, on);
      case 'revoke-verification' || 'revoke-mentor':
        final mentor = action == 'revoke-mentor';
        final reason = await showReasonDialog(
          context,
          title: tr(mentor ? 'Revoke mentor status' : 'Revoke verification'),
          message: tr('The student is notified with your reason.'),
          confirmLabel: tr('Revoke'),
          mustProvide: true,
          destructive: true,
        );
        if (reason == null) return false;
        mentor ? await repo.revokeMentor(s.userId, reason) : await repo.revokeVerification(s.userId, reason);
      default:
        return false;
    }
    if (context.mounted) context.showSnack(tr('Done'));
    return true;
  } on ApiException catch (e) {
    if (context.mounted) context.showSnack(e.message, error: true);
    return false;
  }
}

List<PopupMenuEntry<String>> studentActionItems(AdminStudent s) => [
      PopupMenuItem(value: s.isActive ? 'deactivate' : 'activate', child: Text(tr(s.isActive ? 'Deactivate' : 'Activate'))),
      if (s.status == 'verified') PopupMenuItem(value: 'revoke-verification', child: Text(tr('Revoke verification'))),
      if (s.mentorStatus == 'verified' || s.mentorStatus == 'inactive')
        PopupMenuItem(value: 'revoke-mentor', child: Text(tr('Revoke mentor'))),
    ];

String studentStatusLabel(String status) => switch (status) {
      'verified' => 'Verified',
      'needs_info' => 'Needs info',
      'prospective' => 'Prospective',
      _ => 'Pending',
    };

/// Admin view of one student profile (`/admin/students/:userId`).
class AdminStudentDetailScreen extends ConsumerWidget {
  const AdminStudentDetailScreen({super.key, required this.userId, this.onChanged});

  final String userId;

  /// Called after an action so the list behind can refresh.
  final VoidCallback? onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detail = ref.watch(adminStudentDetailProvider(userId));
    final d = detail.value;
    return Scaffold(
      appBar: AppBar(
        title: Text(tr('Student details')),
        actions: [
          if (d != null)
            PopupMenuButton<String>(
              tooltip: tr('Actions'),
              itemBuilder: (_) => studentActionItems(d.summary),
              onSelected: (a) async {
                if (await runStudentAction(context, ref, d.summary, a)) {
                  ref.invalidate(adminStudentDetailProvider(userId));
                  onChanged?.call();
                }
              },
            ),
        ],
      ),
      body: SafeArea(
        child: AsyncSection<AdminStudentDetail>(
          value: detail,
          onRetry: () => ref.invalidate(adminStudentDetailProvider(userId)),
          data: (d) => _Body(d: d),
        ),
      ),
    );
  }
}

class _Body extends ConsumerWidget {
  const _Body({required this.d});

  final AdminStudentDetail d;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final s = d.summary;
    final p = d.profile;
    final rows = <(IconData, String, String?)>[
      (Icons.email_outlined, 'Email', s.email),
      (Icons.alternate_email, 'Username', d.userName == null ? null : '@${d.userName}'),
      (Icons.menu_book_outlined, 'Course', [?p.course, ?p.studyLevel, if (p.yearOfStudy != null) tr('Year ${p.yearOfStudy}')].join(' · ')),
      (Icons.account_balance_outlined, 'University', s.university),
      (Icons.place_outlined, 'Studying in', [?p.cityName, ?d.region, ?p.countryName].join(', ')),
      (Icons.home_outlined, 'From', d.previousCountry),
      (Icons.school_outlined, 'Status', p.statusText),
      (Icons.translate, 'Languages', p.languages.join(', ')),
      (Icons.event_available_outlined, 'Availability', p.availability),
      (Icons.calendar_today_outlined, 'Joined', s.createdAt == null ? null : DateFormat.yMMMd().format(s.createdAt!.toLocal())),
    ];
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: [
        Center(child: AppAvatar(name: s.name, imagePath: s.avatar ?? p.photoUrl, size: 84)),
        const SizedBox(height: 10),
        Text(s.name, textAlign: TextAlign.center, style: theme.textTheme.titleLarge),
        const SizedBox(height: 8),
        Wrap(alignment: WrapAlignment.center, spacing: 6, runSpacing: 6, children: [
          Chip(
            avatar: s.status == 'verified' ? const Icon(Icons.verified, size: 16, color: AppColors.primaryDarker) : null,
            label: Text(tr(studentStatusLabel(s.status))),
            visualDensity: VisualDensity.compact,
          ),
          if (s.mentorStatus != null && s.mentorStatus != 'none')
            Chip(label: Text(tr('Mentor: ${s.mentorStatus}')), visualDensity: VisualDensity.compact),
          if (!s.isActive)
            Chip(label: Text(tr('Inactive'), style: TextStyle(color: theme.colorScheme.error)), visualDensity: VisualDensity.compact),
        ]),
        const SizedBox(height: 14),
        Row(children: [
          for (final (n, l) in [(d.connections, 'Connections'), (d.reportsReceived, 'Reports received'), (d.reportsFiled, 'Reports filed')])
            Expanded(
              child: Card(
                margin: const EdgeInsets.symmetric(horizontal: 4),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
                  child: Column(children: [
                    Text('$n', style: theme.textTheme.titleLarge),
                    Text(tr(l), style: theme.textTheme.labelSmall, textAlign: TextAlign.center, maxLines: 2),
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
              if (p.shortIntro != null) ...[const Divider(height: 20), Text(p.shortIntro!)],
              if (p.lastRejectionReason != null) ...[
                const SizedBox(height: 8),
                Text(tr('Last admin note: ${p.lastRejectionReason}'), style: TextStyle(color: theme.colorScheme.error)),
              ],
            ]),
          ),
        ),
        if (p.mentorBio != null || p.guidanceAreas.isNotEmpty) ...[
          const SizedBox(height: 12),
          Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(tr('Mentoring'), style: theme.textTheme.titleSmall),
                if (p.mentorBio != null) ...[const SizedBox(height: 6), Text(p.mentorBio!)],
                if (p.guidanceAreas.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Wrap(spacing: 6, runSpacing: 6, children: [
                    for (final a in p.guidanceAreas) Chip(label: Text(StudentProfile.areaLabel(a)), visualDensity: VisualDensity.compact),
                  ]),
                ],
              ]),
            ),
          ),
        ],
        if (d.documentName != null) ...[
          const SizedBox(height: 12),
          OutlinedButton.icon(
            icon: const Icon(Icons.description_outlined),
            label: Text(tr('View document (${d.documentName})'), overflow: TextOverflow.ellipsis),
            onPressed: () => showVerificationDocument(context, ref, s.userId, isImage: d.documentIsImage),
          ),
        ],
      ],
    );
  }
}

/// Read-only view of a reported chat thread.
class ChatModerationScreen extends ConsumerWidget {
  const ChatModerationScreen({super.key, required this.threadId, this.reporterId, this.reporter, this.target});

  final String threadId;
  final String? reporterId, reporter, target;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final messages = ref.watch(moderationThreadProvider(threadId));
    return Scaffold(
      appBar: AppBar(title: Text(tr('Reported conversation'))),
      body: SafeArea(
        child: AsyncSection<List<ModerationMessage>>(
          value: messages,
          onRetry: () => ref.invalidate(moderationThreadProvider(threadId)),
          data: (list) => list.isEmpty
              ? EmptyHint(message: tr('No messages in this conversation.'))
              : ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: list.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, i) {
                    final m = list[i];
                    final fromReporter = m.senderUserId == reporterId;
                    return Align(
                      alignment: fromReporter ? Alignment.centerRight : Alignment.centerLeft,
                      child: ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.78),
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: fromReporter ? theme.colorScheme.primaryContainer : theme.colorScheme.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(
                                (fromReporter ? reporter : target) ?? tr(fromReporter ? 'Reporter' : 'Reported student'),
                                style: theme.textTheme.labelSmall,
                              ),
                              Text(m.text),
                              if (m.createdAt != null)
                                Text(DateFormat.yMMMd().add_jm().format(m.createdAt!.toLocal()), style: theme.textTheme.labelSmall),
                            ]),
                          ),
                        ),
                      ),
                    );
                  },
                ),
        ),
      ),
    );
  }
}

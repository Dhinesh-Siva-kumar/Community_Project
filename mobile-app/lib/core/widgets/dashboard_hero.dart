import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:tamilya/core/i18n/i18n.dart';

import '../theme/app_colors.dart';
import '../utils/date_utils.dart';

/// Warm amber greeting banner shared by the user Home and admin Dashboard:
/// time-of-day icon, date, "Good morning, Name!", subtitle and extras.
class DashboardHero extends StatelessWidget {
  const DashboardHero({
    super.key,
    required this.name,
    required this.subtitle,
    this.badge,
    this.children = const [],
    this.now,
  });

  final String name;
  final String subtitle;

  /// Small chip next to the date (e.g. "Administrator").
  final String? badge;

  /// Extra content under the subtitle (pills, "latest to join", …).
  final List<Widget> children;

  /// Injectable clock for tests.
  final DateTime? now;

  static IconData iconFor(DateTime t) => t.hour < 12
      ? Icons.wb_twilight_rounded
      : t.hour < 17
          ? Icons.wb_sunny_rounded
          : Icons.nights_stay_rounded;

  @override
  Widget build(BuildContext context) {
    final time = now ?? DateTime.now();
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final ink = dark ? AppColors.primaryLight : AppColors.amber900;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: dark
              ? [AppColors.amber900.withValues(alpha: 0.55), AppColors.darkLight]
              : const [AppColors.primaryLight, Color(0xFFFDE68A)],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Icon(iconFor(time), size: 20, color: dark ? AppColors.primary : AppColors.amber700),
              Text(
                DateFormat('EEEE, MMMM d').format(time),
                style: theme.textTheme.labelLarge?.copyWith(color: ink),
              ),
              if (badge != null)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: AppColors.primary,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    badge!,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: AppColors.onPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text.rich(
            TextSpan(
              children: [
                TextSpan(text: tr('${greetingFor(time)}, ')),
                TextSpan(
                  text: name,
                  style: TextStyle(color: dark ? AppColors.primary : AppColors.amber700),
                ),
                TextSpan(text: tr('!')),
              ],
            ),
            style: theme.textTheme.headlineSmall?.copyWith(color: ink, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(subtitle, style: theme.textTheme.bodyMedium?.copyWith(color: ink.withValues(alpha: 0.85))),
          ...children,
        ],
      ),
    );
  }
}

/// Rounded pill used inside [DashboardHero] (e.g. "12 active today").
class HeroPill extends StatelessWidget {
  const HeroPill({super.key, required this.icon, required this.label, this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final ink = dark ? AppColors.primaryLight : AppColors.amber900;
    return Material(
      color: (dark ? Colors.black : Colors.white).withValues(alpha: dark ? 0.25 : 0.7),
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 16, color: ink),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  style: TextStyle(color: ink, fontWeight: FontWeight.w600, fontSize: 13),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:tamilya/core/i18n/i18n.dart';

import '../theme/app_colors.dart';
import '../utils/date_utils.dart';

/// Compact greeting card shared by the user Home and admin Dashboard: the
/// web hero's world photo under a light cream wash, a glass time-of-day
/// icon, then date, "Good morning, Name!" and a one-line subtitle.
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

  /// Same cream as the web hero overlay (`rgba(253,246,228,.72)`).
  static const _cream = Color(0xFFFDF6E4);

  @override
  Widget build(BuildContext context) {
    final time = now ?? DateTime.now();
    final theme = Theme.of(context);
    // The card keeps its light look in both themes, like the web hero.
    const ink = AppColors.amber900;

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: _cream,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.primaryDarker.withValues(alpha: 0.18)),
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: Image.asset(
              'assets/images/home_hero_world.jpg',
              fit: BoxFit.cover,
              alignment: const Alignment(0.2, -0.1),
              excludeFromSemantics: true,
            ),
          ),
          // Light wash: stronger behind the text on the left.
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: [_cream.withValues(alpha: 0.9), _cream.withValues(alpha: 0.66)]),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.6),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: Colors.white.withValues(alpha: 0.85)),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.amber900.withValues(alpha: 0.12),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Icon(iconFor(time), size: 24, color: AppColors.amber700),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                DateFormat('EEEE, MMMM d').format(time),
                                style: theme.textTheme.labelMedium?.copyWith(
                                  color: ink.withValues(alpha: 0.8),
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              if (badge != null)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
                                  decoration: BoxDecoration(
                                    gradient: AppColors.brandGradient,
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
                          const SizedBox(height: 2),
                          Text.rich(
                            TextSpan(
                              children: [
                                TextSpan(text: tr('${greetingFor(time)}, ')),
                                TextSpan(
                                  text: name,
                                  style: const TextStyle(color: AppColors.primaryDarker),
                                ),
                                TextSpan(text: tr('!')),
                              ],
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleLarge?.copyWith(
                              color: AppColors.stone900,
                              fontWeight: FontWeight.w800,
                              height: 1.2,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(color: AppColors.stone700),
                ),
                ...children,
              ],
            ),
          ),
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
    const ink = AppColors.amber900;
    return Material(
      color: Colors.white.withValues(alpha: 0.75),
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
                  style: const TextStyle(color: ink, fontWeight: FontWeight.w600, fontSize: 13),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../theme/app_colors.dart';
import '../utils/media_url.dart';

/// Round user avatar: the uploaded photo when there is one, otherwise the
/// initials on an amber background (same as the web app).
class AppAvatar extends ConsumerWidget {
  const AppAvatar({super.key, required this.name, this.imagePath, this.size = 40});

  final String name;
  final String? imagePath;
  final double size;

  static String initialsOf(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    final first = parts.first.characters.first;
    final second = parts.length > 1 ? parts.last.characters.first : '';
    return '$first$second'.toUpperCase();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final url = ref.watch(mediaResolverProvider)(imagePath);
    final initials = Text(
      initialsOf(name),
      style: TextStyle(
        color: AppColors.onPrimary,
        fontWeight: FontWeight.w700,
        fontSize: size * 0.38,
      ),
    );

    return SizedBox.square(
      dimension: size,
      child: ClipOval(
        child: ColoredBox(
          color: AppColors.primary,
          child: url == null
              ? Center(child: initials)
              : Image.network(
                  url,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => Center(child: initials),
                ),
        ),
      ),
    );
  }
}

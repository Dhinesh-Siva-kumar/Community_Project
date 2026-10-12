import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../i18n/i18n.dart';
import '../network/api_exception.dart';
import '../network/dio_client.dart';
import '../network/json_utils.dart';
import '../theme/app_theme.dart';

/// `POST /translation` — translates user content into Tamil (the web's
/// TranslationService). Throws `ApiException` (503 when not configured).
class TranslationRepository {
  TranslationRepository(this._dio);

  final Dio _dio;

  Future<Map<String, String>> translate(Map<String, String> fields, {String targetLang = 'ta'}) => guardApi(() async {
        final res = await _dio.post<Object?>('/translation', data: {'fields': fields, 'targetLang': targetLang});
        final t = jsonObject(res.data)['translated'];
        return {
          if (t is Map<String, dynamic>)
            for (final e in t.entries)
              if (e.value is String) e.key: e.value as String,
        };
      });
}

final translationRepositoryProvider =
    Provider<TranslationRepository>((ref) => TranslationRepository(ref.watch(dioProvider)));

/// Tamil translation of one text, cached for the session.
final translatedTextProvider = FutureProvider.family<String, String>((ref, text) async {
  final out = await ref.watch(translationRepositoryProvider).translate({'text': text});
  return out['text'] ?? text;
});

/// "Translate" link under user-written text, shown while the app is in
/// Tamil. Tapping shows the machine translation below the original.
class TranslateButton extends ConsumerStatefulWidget {
  const TranslateButton({super.key, required this.text});

  final String text;

  @override
  ConsumerState<TranslateButton> createState() => _TranslateButtonState();
}

class _TranslateButtonState extends ConsumerState<TranslateButton> {
  bool _shown = false;

  @override
  Widget build(BuildContext context) {
    if (ref.watch(languageProvider) != AppLanguage.ta || widget.text.trim().isEmpty) {
      return const SizedBox.shrink();
    }
    final theme = Theme.of(context);
    final link = TextButton.styleFrom(
      padding: EdgeInsets.zero,
      minimumSize: const Size(0, 32),
      foregroundColor: AppTheme.linkColor(context),
    );
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          style: link,
          icon: const Icon(Icons.translate, size: 16),
          label: Text(tr(_shown ? 'Show original' : 'Translate')),
          onPressed: () => setState(() => _shown = !_shown),
        ),
      ),
      if (_shown)
        ref.watch(translatedTextProvider(widget.text)).when(
              data: (t) => Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(t, style: theme.textTheme.bodyMedium?.copyWith(height: 1.45)),
              ),
              loading: () => const Padding(padding: EdgeInsets.symmetric(vertical: 8), child: LinearProgressIndicator()),
              error: (e, _) => Text(
                e is ApiException ? e.message : tr('Translation failed'),
                style: TextStyle(color: theme.colorScheme.error),
              ),
            ),
    ]);
  }
}

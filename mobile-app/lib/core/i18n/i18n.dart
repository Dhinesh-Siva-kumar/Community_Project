import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'ta_strings.dart';

/// App languages — English and Tamil, like the web app.
enum AppLanguage {
  en('en', 'English'),
  ta('ta', 'தமிழ்');

  const AppLanguage(this.code, this.nativeName);
  final String code;
  final String nativeName;

  Locale get locale => Locale(code);
}

AppLanguage _current = AppLanguage.en;

/// The language currently shown (for code without a [BuildContext], e.g.
/// the `Accept-Language` header).
AppLanguage get currentLanguage => _current;

/// Resets the language without a provider (tests only).
@visibleForTesting
void debugSetLanguage(AppLanguage lang) => _current = lang;

/// Translates an English UI string. Unknown strings are returned unchanged,
/// so untranslated text stays readable.
String tr(String english) {
  if (_current == AppLanguage.en) return english;
  return taStrings[english] ?? english;
}

/// Persisted language choice. Changing it rebuilds the whole app.
class LanguageController extends Notifier<AppLanguage> {
  static const _key = 'app.language';
  static const _storage = FlutterSecureStorage();

  @override
  AppLanguage build() {
    Future(() async {
      try {
        final saved = await _storage.read(key: _key);
        final lang = AppLanguage.values.where((l) => l.code == saved).firstOrNull;
        if (lang != null && lang != state) set(lang, persist: false);
      } on Exception {
        // Keep English if storage is unavailable.
      }
    });
    return _current;
  }

  void set(AppLanguage lang, {bool persist = true}) {
    _current = lang;
    state = lang;
    if (persist) {
      _storage.write(key: _key, value: lang.code).catchError((Object _) {});
    }
  }

  void toggle() => set(state == AppLanguage.en ? AppLanguage.ta : AppLanguage.en);
}

final languageProvider = NotifierProvider<LanguageController, AppLanguage>(LanguageController.new);

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:tamilya/core/i18n/i18n.dart';

// ── Data ─────────────────────────────────────────────────────────────────────

/// One emoji from `assets/emoji/emoji.json` (built by `tools/build-emoji-data.mjs`, the same file the web uses).
class EmojiEntry {
  const EmojiEntry({
    required this.e,
    required this.name,
    this.keywords = const [],
    this.skins,
  });

  factory EmojiEntry.fromJson(Map<String, dynamic> j) => EmojiEntry(
    e: j['e'] as String,
    name: j['n'] as String,
    keywords: [for (final k in (j['k'] as List?) ?? const []) '$k'],
    skins: j['s'] is List ? [for (final s in j['s'] as List) '$s'] : null,
  );

  final String e, name;
  final List<String> keywords;

  /// The five uniform skin-tone variants, light to dark, when the emoji has them.
  final List<String>? skins;

  /// The emoji to insert for skin [tone] (0 = default, 1..5 = light to dark).
  String withSkin(int tone) =>
      tone > 0 && skins != null && skins!.length == 5 ? skins![tone - 1] : e;
}

class EmojiGroupData {
  const EmojiGroupData(this.id, this.entries);

  final String id;
  final List<EmojiEntry> entries;

  /// English label, translated with `tr()` where it is shown.
  String get label => switch (id) {
    'people' => 'Smileys & people',
    'animals' => 'Animals & nature',
    'food' => 'Food & drink',
    'travel' => 'Travel & places',
    'activities' => 'Activities',
    'objects' => 'Objects',
    'symbols' => 'Symbols',
    'flags' => 'Flags',
    _ => id,
  };

  IconData get icon => switch (id) {
    'people' => Icons.emoji_emotions_outlined,
    'animals' => Icons.pets_outlined,
    'food' => Icons.fastfood_outlined,
    'travel' => Icons.directions_car_outlined,
    'activities' => Icons.sports_soccer_outlined,
    'objects' => Icons.lightbulb_outline,
    'symbols' => Icons.favorite_border,
    'flags' => Icons.flag_outlined,
    _ => Icons.emoji_emotions_outlined,
  };
}

List<EmojiGroupData> parseEmojiData(String raw) {
  final json = jsonDecode(raw) as Map<String, dynamic>;
  return [
    for (final g in json['groups'] as List)
      EmojiGroupData((g as Map<String, dynamic>)['id'] as String, [
        for (final e in g['emojis'] as List)
          EmojiEntry.fromJson(e as Map<String, dynamic>),
      ]),
  ];
}

/// Loaded once, the first time a panel opens (154 KB, parsed in a few ms).
final emojiDataProvider = FutureProvider<List<EmojiGroupData>>((ref) async {
  return parseEmojiData(await rootBundle.loadString('assets/emoji/emoji.json'));
});

int _scoreToken(EmojiEntry item, String token) {
  final name = item.name;
  final words = name.split(RegExp(r'[\s:,\-]+'));
  if (name == token) return 100;
  if (name.startsWith(token)) return 90;
  if (words.any((w) => w.startsWith(token))) return 80;
  if (item.keywords.contains(token)) return 70;
  if (item.keywords.any((w) => w.startsWith(token))) return 60;
  // "smile" should also find "smiling face".
  final stem = token.length >= 4 ? token.substring(0, token.length - 1) : '';
  if (stem.isNotEmpty &&
      (words.any((w) => w.startsWith(stem)) ||
          item.keywords.any((w) => w.startsWith(stem)))) {
    return 50;
  }
  if (name.contains(token)) return 40;
  if (item.keywords.any((w) => w.contains(token))) return 30;
  return 0;
}

/// Emojis matching [query] (every word must match), best first, ties in standard order. Same ranking as the web picker.
List<EmojiEntry> searchEmojis(
  List<EmojiGroupData> groups,
  String query, {
  int limit = 150,
}) {
  final tokens = query
      .toLowerCase()
      .split(RegExp(r'\s+'))
      .where((t) => t.isNotEmpty)
      .toList();
  if (tokens.isEmpty) return const [];
  final hits = <(EmojiEntry, int, int)>[];
  var index = 0;
  for (final g in groups) {
    for (final item in g.entries) {
      index++;
      var total = 0;
      for (final t in tokens) {
        final s = _scoreToken(item, t);
        if (s == 0) {
          total = 0;
          break;
        }
        total += s;
      }
      if (total > 0) hits.add((item, total, index));
    }
  }
  hits.sort(
    (a, b) => b.$2 != a.$2 ? b.$2.compareTo(a.$2) : a.$3.compareTo(b.$3),
  );
  return [for (final h in hits.take(limit)) h.$1];
}

// ── Recents and skin tone (persisted) ────────────────────────────────────────

class EmojiPrefsState {
  const EmojiPrefsState({this.recents = const [], this.skin = 0});

  final List<String> recents;
  final int skin;
}

final emojiStorageProvider = Provider<FlutterSecureStorage>(
  (ref) => const FlutterSecureStorage(),
);

/// Recently used emojis (newest first, 32 max) and the chosen skin tone. Kept in the same secure storage as the
/// language setting, because the app has no other local preferences store.
class EmojiPrefs extends Notifier<EmojiPrefsState> {
  static const _recentsKey = 'emoji.recents';
  static const _skinKey = 'emoji.skin';
  static const _max = 32;

  @override
  EmojiPrefsState build() {
    _load();
    return const EmojiPrefsState();
  }

  FlutterSecureStorage get _storage => ref.read(emojiStorageProvider);

  Future<void> _load() async {
    try {
      final rawRecents = await _storage.read(key: _recentsKey);
      final rawSkin = await _storage.read(key: _skinKey);
      final recents = rawRecents == null
          ? <String>[]
          : [for (final e in jsonDecode(rawRecents) as List) '$e'];
      final skin = int.tryParse(rawSkin ?? '') ?? 0;
      state = EmojiPrefsState(
        recents: recents.take(_max).toList(),
        skin: skin.clamp(0, 5),
      );
    } catch (_) {
      // Unreadable storage: start empty.
    }
  }

  Future<void> remember(String emoji) async {
    final next = [
      emoji,
      ...state.recents.where((e) => e != emoji),
    ].take(_max).toList();
    state = EmojiPrefsState(recents: next, skin: state.skin);
    try {
      await _storage.write(key: _recentsKey, value: jsonEncode(next));
    } catch (_) {}
  }

  Future<void> setSkin(int tone) async {
    state = EmojiPrefsState(recents: state.recents, skin: tone);
    try {
      await _storage.write(key: _skinKey, value: '$tone');
    } catch (_) {}
  }
}

final emojiPrefsProvider = NotifierProvider<EmojiPrefs, EmojiPrefsState>(
  EmojiPrefs.new,
);

// ── Insert ───────────────────────────────────────────────────────────────────

/// Inserts [emoji] at the cursor of [controller] (replacing any selection) and keeps the cursor after it.
/// [maxLength] is in UTF-16 units, which is what the server counts; returns false (and changes nothing) if it would not fit.
bool insertEmoji(
  TextEditingController controller,
  String emoji, {
  int? maxLength,
}) {
  final value = controller.value;
  final text = value.text;
  final sel = value.selection;
  final start = sel.isValid ? sel.start : text.length;
  final end = sel.isValid ? sel.end : text.length;
  final next = text.replaceRange(start, end, emoji);
  if (maxLength != null && next.length > maxLength) return false;
  controller.value = TextEditingValue(
    text: next,
    selection: TextSelection.collapsed(offset: start + emoji.length),
  );
  return true;
}

/// Opens the emoji panel in a bottom sheet for a plain text field (comments, posts). Every pick is inserted at the
/// cursor of [controller] and the sheet stays open so several can be added; [maxLength] is in UTF-16 units.
Future<void> showEmojiSheet(
  BuildContext context,
  TextEditingController controller, {
  int? maxLength,
}) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (_) => EmojiPanel(
      height: 340,
      onPick: (emoji) => insertEmoji(controller, emoji, maxLength: maxLength),
    ),
  );
}

// ── Panel ────────────────────────────────────────────────────────────────────

const _toneColors = [
  Color(0xFFFCC21B),
  Color(0xFFF7D7C4),
  Color(0xFFD8B094),
  Color(0xFFBB9167),
  Color(0xFF8D5524),
  Color(0xFF5C3A1E),
];

/// The emoji panel shown in place of the keyboard: search, a tab per category (plus Recent), skin tone, and a grid.
class EmojiPanel extends ConsumerStatefulWidget {
  const EmojiPanel({super.key, required this.onPick, this.height = 320});

  final ValueChanged<String> onPick;
  final double height;

  @override
  ConsumerState<EmojiPanel> createState() => _EmojiPanelState();
}

class _EmojiPanelState extends ConsumerState<EmojiPanel> {
  final _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _pick(String emoji) {
    ref.read(emojiPrefsProvider.notifier).remember(emoji);
    widget.onPick(emoji);
  }

  Widget _grid({required int count, required Widget Function(int) item}) =>
      GridView.builder(
        padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: 46,
        ),
        itemCount: count,
        itemBuilder: (_, i) => item(i),
      );

  Widget _cell(String emoji, {String? label}) => Semantics(
    button: true,
    label: label ?? emoji,
    child: InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () => _pick(emoji),
      child: Center(child: Text(emoji, style: const TextStyle(fontSize: 26))),
    ),
  );

  Widget _skinButton(EmojiPrefsState prefs) => PopupMenuButton<int>(
    tooltip: tr('Skin tone'),
    onSelected: (t) => ref.read(emojiPrefsProvider.notifier).setSkin(t),
    itemBuilder: (_) => [
      for (var i = 0; i < _toneColors.length; i++)
        PopupMenuItem<int>(
          value: i,
          child: Row(
            children: [
              CircleAvatar(radius: 9, backgroundColor: _toneColors[i]),
              const SizedBox(width: 10),
              if (prefs.skin == i) const Icon(Icons.check, size: 16),
            ],
          ),
        ),
    ],
    child: Padding(
      padding: const EdgeInsets.all(8),
      child: CircleAvatar(radius: 11, backgroundColor: _toneColors[prefs.skin]),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final data = ref.watch(emojiDataProvider);
    final prefs = ref.watch(emojiPrefsProvider);

    return Container(
      height: widget.height,
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        border: Border(top: BorderSide(color: scheme.outlineVariant)),
      ),
      child: data.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Center(child: Text(tr("Couldn't load emojis."))),
        data: (groups) {
          final results = searchEmojis(groups, _query);
          final tabs = <({String label, IconData icon, Widget grid})>[
            if (prefs.recents.isNotEmpty)
              (
                label: 'Recent',
                icon: Icons.history,
                grid: _grid(
                  count: prefs.recents.length,
                  item: (i) => _cell(prefs.recents[i]),
                ),
              ),
            for (final g in groups)
              (
                label: g.label,
                icon: g.icon,
                grid: _grid(
                  count: g.entries.length,
                  item: (i) {
                    final item = g.entries[i];
                    return _cell(item.withSkin(prefs.skin), label: item.name);
                  },
                ),
              ),
          ];
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 8, 0, 0),
                child: Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 38,
                        child: TextField(
                          controller: _search,
                          onChanged: (v) => setState(() => _query = v.trim()),
                          textInputAction: TextInputAction.search,
                          decoration: InputDecoration(
                            hintText: tr('Search emoji'),
                            isDense: true,
                            prefixIcon: const Icon(Icons.search, size: 20),
                            suffixIcon: _query.isEmpty
                                ? null
                                : IconButton(
                                    tooltip: tr('Clear'),
                                    icon: const Icon(Icons.close, size: 18),
                                    onPressed: () {
                                      _search.clear();
                                      setState(() => _query = '');
                                    },
                                  ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(20),
                            ),
                            contentPadding: EdgeInsets.zero,
                          ),
                        ),
                      ),
                    ),
                    _skinButton(prefs),
                  ],
                ),
              ),
              Expanded(
                child: _query.isNotEmpty
                    ? (results.isEmpty
                          ? Center(child: Text(tr('No emoji found')))
                          : _grid(
                              count: results.length,
                              item: (i) => _cell(
                                results[i].withSkin(prefs.skin),
                                label: results[i].name,
                              ),
                            ))
                    : DefaultTabController(
                        // A new Recent tab appears after the first pick: rebuild the controller so indexes stay right.
                        key: ValueKey(tabs.length),
                        length: tabs.length,
                        child: Column(
                          children: [
                            TabBar(
                              isScrollable: true,
                              tabAlignment: TabAlignment.start,
                              labelPadding: const EdgeInsets.symmetric(
                                horizontal: 6,
                              ),
                              dividerHeight: 0,
                              tabs: [
                                for (final t in tabs)
                                  Tab(
                                    height: 40,
                                    child: Tooltip(
                                      message: tr(t.label),
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                        ),
                                        child: Icon(
                                          t.icon,
                                          semanticLabel: tr(t.label),
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            Expanded(
                              child: TabBarView(
                                children: [for (final t in tabs) t.grid],
                              ),
                            ),
                          ],
                        ),
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}

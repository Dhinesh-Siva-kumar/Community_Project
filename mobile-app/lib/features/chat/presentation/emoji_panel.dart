import 'package:flutter/material.dart';
import 'package:tamilya/core/i18n/i18n.dart';

/// One tab of the emoji panel.
class EmojiSection {
  const EmojiSection(this.label, this.icon, this.emojis);

  final String label;
  final IconData icon;
  final List<String> emojis;
}

/// The sections, in tab order. The first ones match the web chat's picker.
const emojiSections = <EmojiSection>[
  EmojiSection('Smileys', Icons.emoji_emotions_outlined, [
    '😀', '😁', '😂', '🤣', '😃', '😄', '😅', '😆', '😉', '😊', '🙂', '🙃',
    '😍', '🥰', '😘', '😗', '😚', '😋', '😛', '😜', '🤪', '😝', '🤗', '🤭',
    '🤫', '🤔', '🤐', '🤨', '😐', '😑', '😶', '😏', '😒', '🙄', '😬', '😌',
    '😔', '😪', '😴', '😷', '🤒', '🤕', '🤢', '🥵', '🥶', '😵', '🤯', '🥳',
    '😎', '🤓', '🧐', '😕', '😟', '🙁', '😮', '😯', '😲', '😳', '🥺', '😢',
    '😭', '😱', '😖', '😣', '😞', '😓', '😩', '😫', '🥱', '😤', '😡', '😠',
  ]),
  EmojiSection('Gestures', Icons.back_hand_outlined, [
    '👍', '👎', '👏', '🙏', '💪', '🙌', '🤝', '👋', '🤚', '✋', '🖐️', '👌',
    '🤌', '🤏', '✌️', '🤞', '🤟', '🤘', '🤙', '👈', '👉', '👆', '👇', '☝️',
    '✊', '👊', '🤛', '🤜', '🫶', '👐', '🤲', '✍️', '💅', '🤳', '🙋', '🙇',
    '🤷', '🤦', '💁', '🙆', '🙅', '🧑‍🤝‍🧑',
  ]),
  EmojiSection('Hearts', Icons.favorite_border, [
    '❤️', '🧡', '💛', '💚', '💙', '💜', '🤎', '🖤', '🤍', '💔', '❣️', '💕',
    '💞', '💓', '💗', '💖', '💘', '💝', '💟', '💯', '✨', '🌟', '⭐', '🔥',
    '✅', '❌', '⚠️', '❗', '❓', '💬', '💭', '👀',
  ]),
  EmojiSection('Celebrate', Icons.celebration_outlined, [
    '🎉', '🎊', '🎂', '🎁', '🎈', '🪔', '🎆', '🎇', '🧨', '🏆', '🥇', '🎖️',
    '🎶', '🎵', '🎤', '🎧', '💃', '🕺', '🌹', '🌸', '🌼', '🌻', '🌺', '💐',
    '🌾', '🍃', '🌴', '🌈', '☀️', '🌙', '⛅', '🌧️',
  ]),
  EmojiSection('Food', Icons.restaurant_outlined, [
    '☕', '🍵', '🥛', '🧃', '🥤', '🍹', '🍚', '🍛', '🍜', '🍲', '🥘', '🫓',
    '🥟', '🍕', '🍔', '🍟', '🌭', '🥪', '🌮', '🥗', '🍳', '🥞', '🧁', '🍰',
    '🍩', '🍪', '🍫', '🍬', '🍭', '🍦', '🍨', '🥭', '🍌', '🍎', '🍉', '🍇',
    '🥥', '🍍', '🍓', '🍒',
  ]),
  EmojiSection('Travel', Icons.flight_outlined, [
    '📍', '🗺️', '🧭', '🏠', '🏡', '🏢', '🏫', '🏥', '🛕', '🕌', '⛪', '🏛️',
    '🏖️', '🏝️', '⛰️', '🏞️', '🚗', '🚕', '🛺', '🚌', '🚆', '🚇', '✈️', '🛫',
    '🛬', '🚢', '🚲', '🛵', '⛽', '🚦', '🌍', '🌏',
  ]),
  EmojiSection('Objects', Icons.lightbulb_outline, [
    '📷', '📸', '📱', '💻', '⌨️', '🖥️', '📞', '📧', '✉️', '📅', '📆', '⏰',
    '⌛', '📚', '📖', '✏️', '📝', '📌', '📎', '🔗', '💼', '🎓', '🩺', '💊',
    '💰', '💳', '🛒', '🎮', '⚽', '🏏', '🏸', '🧘',
  ]),
];

/// Emojis picked this session, newest first (shared by every chat).
final List<String> _recentEmojis = [];

void _remember(String emoji) {
  _recentEmojis
    ..remove(emoji)
    ..insert(0, emoji);
  if (_recentEmojis.length > 24) _recentEmojis.removeLast();
}

/// Inserts [emoji] at the cursor of [controller] (replacing any selection)
/// and keeps the cursor after it.
void insertEmoji(TextEditingController controller, String emoji) {
  final value = controller.value;
  final text = value.text;
  final sel = value.selection;
  final start = sel.isValid ? sel.start : text.length;
  final end = sel.isValid ? sel.end : text.length;
  controller.value = TextEditingValue(
    text: text.replaceRange(start, end, emoji),
    selection: TextSelection.collapsed(offset: start + emoji.length),
  );
}

/// The emoji panel shown in place of the keyboard under the chat box:
/// a tab per section (plus Recent once something was picked) and a grid.
class EmojiPanel extends StatefulWidget {
  const EmojiPanel({super.key, required this.onPick, this.height = 280});

  final ValueChanged<String> onPick;
  final double height;

  @override
  State<EmojiPanel> createState() => _EmojiPanelState();
}

class _EmojiPanelState extends State<EmojiPanel> {
  late final List<EmojiSection> _sections = [
    if (_recentEmojis.isNotEmpty) EmojiSection('Recent', Icons.history, List.of(_recentEmojis)),
    ...emojiSections,
  ];

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DefaultTabController(
      length: _sections.length,
      child: Container(
        height: widget.height,
        decoration: BoxDecoration(
          color: scheme.surfaceContainerLow,
          border: Border(top: BorderSide(color: scheme.outlineVariant)),
        ),
        child: Column(children: [
          TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            labelPadding: const EdgeInsets.symmetric(horizontal: 6),
            dividerHeight: 0,
            tabs: [
              for (final s in _sections)
                Tab(
                  height: 40,
                  child: Tooltip(
                    message: tr(s.label),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Icon(s.icon, semanticLabel: tr(s.label)),
                    ),
                  ),
                ),
            ],
          ),
          Expanded(
            child: TabBarView(children: [
              for (final s in _sections)
                GridView.builder(
                  padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 46),
                  itemCount: s.emojis.length,
                  itemBuilder: (_, i) {
                    final e = s.emojis[i];
                    return InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: () {
                        _remember(e);
                        widget.onPick(e);
                      },
                      child: Center(child: Text(e, style: const TextStyle(fontSize: 26))),
                    );
                  },
                ),
            ]),
          ),
        ]),
      ),
    );
  }
}

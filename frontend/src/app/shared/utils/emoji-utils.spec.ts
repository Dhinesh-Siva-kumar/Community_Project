import { EmojiGroup, searchEmojis } from './emoji-search';
import { insertAtCursor } from './insert-at-cursor';

const GROUPS: EmojiGroup[] = [
  {
    id: 'people',
    emojis: [
      { e: '😀', n: 'grinning face', k: ['grin', 'smile', 'happy'] },
      { e: '🙂', n: 'slightly smiling face', k: ['happy'] },
      { e: '🙏', n: 'folded hands', k: ['pray', 'please', 'thanks'] },
      { e: '❤️', n: 'red heart', k: ['love'] },
    ],
  },
  { id: 'symbols', emojis: [{ e: '💕', n: 'two hearts', k: ['love'] }] },
];

describe('searchEmojis', () => {
  it('returns nothing for an empty query', () => {
    expect(searchEmojis(GROUPS, '   ')).toEqual([]);
  });

  it('finds an emoji by keyword', () => {
    expect(searchEmojis(GROUPS, 'pray').map((x) => x.e)).toEqual(['🙏']);
  });

  it('ranks an exact keyword above a stem match, and ignores case', () => {
    // "smile": 😀 has it as a keyword, 🙂 only matches "smiling" by its stem.
    expect(searchEmojis(GROUPS, 'SMILE').map((x) => x.e)).toEqual(['😀', '🙂']);
  });

  it('needs every word to match', () => {
    expect(searchEmojis(GROUPS, 'red heart').map((x) => x.e)).toEqual(['❤️']);
    expect(searchEmojis(GROUPS, 'red pray')).toEqual([]);
  });

  it('keeps the emoji order for equal scores', () => {
    expect(searchEmojis(GROUPS, 'love').map((x) => x.e)).toEqual(['❤️', '💕']);
  });

  it('returns nothing when nothing matches', () => {
    expect(searchEmojis(GROUPS, 'zzz')).toEqual([]);
  });
});

describe('insertAtCursor', () => {
  it('inserts at the caret', () => {
    expect(insertAtCursor('Hi there', '👋', 2, 2)).toEqual({ value: 'Hi👋 there', caret: 4 });
  });

  it('replaces a selection', () => {
    expect(insertAtCursor('Hi there', '🎉', 3, 8)).toEqual({ value: 'Hi 🎉', caret: 5 });
  });

  it('appends when there is no selection info', () => {
    expect(insertAtCursor('Hi', '😀', null, null)).toEqual({ value: 'Hi😀', caret: 4 });
  });

  it('counts a multi-part emoji in UTF-16 units and honours maxLength', () => {
    const family = '👨‍👩‍👧‍👦'; // 11 units
    expect(insertAtCursor('', family, 0, 0, 11)?.caret).toBe(11);
    expect(insertAtCursor('a', family, 1, 1, 11)).toBeNull();
  });
});

export interface EmojiItem {
  /** The emoji itself. */
  e: string;
  /** Lower-case English name, e.g. "waving hand". */
  n: string;
  /** Extra search keywords ("hello", "bye"). */
  k?: string[];
  /** The five uniform skin-tone variants, light to dark (only for emojis that have them). */
  s?: string[];
}

export interface EmojiGroup {
  id: string;
  emojis: EmojiItem[];
}

/** How well one query token matches an emoji (0 = no match). Name beats keyword; start of word beats middle. */
function scoreToken(item: EmojiItem, token: string): number {
  const name = item.n;
  if (name === token) return 100;
  if (name.startsWith(token)) return 90;
  if (name.split(/[\s:,-]+/).some((w) => w.startsWith(token))) return 80;
  const keywords = item.k ?? [];
  if (keywords.includes(token)) return 70;
  if (keywords.some((w) => w.startsWith(token))) return 60;
  // "smile" should also find "smiling face": a word that starts with the query minus its last letter.
  const stem = token.length >= 4 ? token.slice(0, -1) : '';
  if (stem && (name.split(/[\s:,-]+/).some((w) => w.startsWith(stem)) || keywords.some((w) => w.startsWith(stem)))) return 50;
  if (name.includes(token)) return 40;
  if (keywords.some((w) => w.includes(token))) return 30;
  return 0;
}

/**
 * Emojis matching `query` (every space-separated word must match), best matches first and
 * ties kept in the standard emoji order. An empty query returns nothing.
 */
export function searchEmojis(groups: readonly EmojiGroup[], query: string, limit = 150): EmojiItem[] {
  const tokens = query.toLowerCase().split(/\s+/).filter(Boolean);
  if (tokens.length === 0) return [];
  const hits: { item: EmojiItem; score: number; index: number }[] = [];
  let index = 0;
  for (const group of groups) {
    for (const item of group.emojis) {
      index++;
      let total = 0;
      for (const token of tokens) {
        const s = scoreToken(item, token);
        if (s === 0) { total = 0; break; }
        total += s;
      }
      if (total > 0) hits.push({ item, score: total, index });
    }
  }
  hits.sort((a, b) => b.score - a.score || a.index - b.index);
  return hits.slice(0, limit).map((h) => h.item);
}

// Minimal shape of Intl.Segmenter, so this compiles whatever `lib` the tsconfig targets.
interface GraphemeSegmenter {
  segment(input: string): Iterable<{ segment: string }>;
}

const segmenter: GraphemeSegmenter | null =
  typeof Intl !== 'undefined' && 'Segmenter' in Intl
    ? new (Intl as unknown as { Segmenter: new (l?: string, o?: { granularity: 'grapheme' }) => GraphemeSegmenter })
      .Segmenter(undefined, { granularity: 'grapheme' })
    : null;

/**
 * Shortens `text` to at most `max` UTF-16 units (what `String.length`, Zod `max` and the DB previews count),
 * adding `ellipsis` when something was cut. Cuts only between user-perceived characters, so an emoji
 * (👍🏽, 🏳️‍🌈, 👨‍👩‍👧‍👦, a flag) is kept whole or dropped whole, never left as a lone surrogate.
 */
export function truncateText(text: string, max: number, ellipsis = ''): string {
  if (text.length <= max) return text;
  const budget = Math.max(0, max - ellipsis.length);
  const parts = segmenter ? Array.from(segmenter.segment(text), (s) => s.segment) : Array.from(text);
  let out = '';
  for (const part of parts) {
    if (out.length + part.length > budget) break;
    out += part;
  }
  return out + ellipsis;
}

/** Escapes text for safe insertion into HTML (element content and quoted attributes). */
export function escapeHtml(value: string): string {
  return value
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;')
    .replace(/'/g, '&#39;');
}

/** Lower-case ASCII URL slug, max 80 chars. */
export function slugify(name: string): string {
  return name
    .toLowerCase()
    .normalize('NFKD')
    .replace(/[^a-z0-9]+/g, '-')
    .replace(/^-+|-+$/g, '')
    .slice(0, 80);
}

export interface InsertResult {
  /** The whole new text. */
  value: string;
  /** Where the caret goes afterwards (UTF-16 offset). */
  caret: number;
}

/**
 * Inserts `text` into `current` at the selection (replacing it), or at the end when there is no selection info.
 * Lengths are UTF-16 units, the same as `maxlength` on the element and the server's limit, so an emoji made of
 * several code points counts correctly. Returns null when the result would exceed `maxLength`.
 */
export function insertAtCursor(
  current: string,
  text: string,
  selectionStart: number | null | undefined,
  selectionEnd: number | null | undefined,
  maxLength?: number,
): InsertResult | null {
  const start = Math.min(selectionStart ?? current.length, current.length);
  const end = Math.min(Math.max(selectionEnd ?? start, start), current.length);
  const value = current.slice(0, start) + text + current.slice(end);
  if (maxLength !== undefined && value.length > maxLength) return null;
  return { value, caret: start + text.length };
}

/**
 * True when an edit actually changes a moderated field: a key present in `data`
 * whose value differs from the stored column. Clients usually resend the whole
 * form, so comparing against the row keeps unrelated edits (hours, toggles)
 * from pulling approved content back into the approval queue.
 * `fields` maps DTO keys to database column names.
 */
export function contentChanged(
  data: Record<string, unknown>,
  row: Record<string, unknown>,
  fields: Record<string, string>,
): boolean {
  return Object.entries(fields).some(([key, column]) => {
    const next = data[key];
    if (next === undefined) return false;
    return JSON.stringify(next ?? null) !== JSON.stringify(row[column] ?? null);
  });
}

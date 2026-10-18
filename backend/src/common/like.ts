/**
 * Escapes the LIKE/ILIKE metacharacters (backslash, `%`, `_`) in user input so a
 * search string is matched literally. Postgres uses backslash as the default LIKE
 * escape character.
 */
export function escapeLike(value: string): string {
  return value.replace(/[\\%_]/g, (ch) => '\\' + ch);
}

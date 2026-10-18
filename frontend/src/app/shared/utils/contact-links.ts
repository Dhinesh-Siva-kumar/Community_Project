/**
 * Builds `mailto:` / `tel:` URLs from user-supplied values. Anything that could
 * start a query string, fragment or extra recipient (`?`, `#`, `&`, `,`, `;`,
 * whitespace, control characters) is percent-encoded so a stored value like
 * `a@b.com?bcc=x@y.com` stays a single literal address instead of changing the
 * draft's headers.
 */
const UNSAFE_LINK_CHARS = /[\s?#&,;%<>"\\\u0000-\u001f]/g;

function encodeLinkValue(value: string): string {
  return value.trim().replace(UNSAFE_LINK_CHARS, (ch) => encodeURIComponent(ch));
}

export function mailtoHref(email: string): string {
  return `mailto:${encodeLinkValue(email)}`;
}

export function telHref(phone: string): string {
  return `tel:${encodeLinkValue(phone)}`;
}

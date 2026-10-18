import { mailtoHref, telHref } from './contact-links';

describe('contact-links', () => {
  it('keeps a normal address readable', () => {
    expect(mailtoHref('someone@example.com')).toBe('mailto:someone@example.com');
    expect(telHref('+91 98765 43210')).toBe('tel:+91%2098765%2043210');
  });

  it('encodes characters that would inject mail headers or extra recipients', () => {
    const href = mailtoHref('a@b.com?bcc=x@y.com&subject=hi');
    expect(href.startsWith('mailto:a@b.com')).toBeTrue();
    expect(href).not.toContain('?');
    expect(href).not.toContain('&');
    expect(mailtoHref('a@b.com,c@d.com')).not.toContain(',');
  });

  it('encodes control characters and line breaks', () => {
    expect(telHref('123\r\nBcc: x')).not.toMatch(/[\r\n]/);
  });
});

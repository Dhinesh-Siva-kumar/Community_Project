import { Pipe, PipeTransform } from '@angular/core';
import { DomSanitizer, SafeHtml } from '@angular/platform-browser';

function escapeHtml(text: string): string {
  return text
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;')
    .replace(/'/g, '&#39;');
}

function escapeRegExp(text: string): string {
  return text.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
}

/**
 * Wraps every case-insensitive occurrence of `query` in `<mark>` — used to
 * echo the search term back inside result titles/content on the search
 * results page. The source text is HTML-escaped first (it's user-generated
 * content — job titles, post content, etc.) so only the match markers
 * themselves are real markup; nothing from the underlying text can inject
 * HTML through this pipe.
 */
@Pipe({ name: 'highlight', standalone: true, pure: true })
export class HighlightPipe implements PipeTransform {
  constructor(private sanitizer: DomSanitizer) {}

  transform(text: string | null | undefined, query: string | null | undefined): SafeHtml {
    const safeText = escapeHtml(text ?? '');
    const q = (query ?? '').trim();
    if (!q) return this.sanitizer.bypassSecurityTrustHtml(safeText);

    const pattern = new RegExp(escapeRegExp(escapeHtml(q)), 'gi');
    const highlighted = safeText.replace(pattern, (match) => `<mark class="srp-mark">${match}</mark>`);
    return this.sanitizer.bypassSecurityTrustHtml(highlighted);
  }
}

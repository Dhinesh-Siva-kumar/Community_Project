import { Injectable, inject } from '@angular/core';
import { environment } from '../../../environments/environment';
import { ToastService } from './toast.service';

export type ShareEntityType = 'job' | 'business' | 'community' | 'event' | 'post' | 'reel';

/**
 * Single source of truth for "shareable link" logic — previously copied
 * three times (jobs.component.ts, user-dashboard.component.ts,
 * community-detail.component.ts), each with its own slightly-drifted
 * `getShareBaseOrigin()`/copy/WhatsApp implementation.
 *
 * Every shareable URL routes through the backend's `/share/<type>/:id` OG
 * page (see `backend/src/modules/share/`) rather than the raw Angular SPA
 * route — that's what makes WhatsApp/Facebook/etc. link previews render a
 * real title/description/image instead of a blank card, and it's also what
 * lets a crawler get static HTML while a human visitor gets redirected
 * straight into the app.
 */
@Injectable({ providedIn: 'root' })
export class ShareService {
  private toast = inject(ToastService);

  getBaseOrigin(): string {
    const wsOrigin = (environment.wsUrl || '').trim();
    if (wsOrigin) return wsOrigin.replace(/\/$/, '');

    const apiUrl = (environment.apiUrl || '').trim();
    if (apiUrl) {
      try { return new URL(apiUrl, window.location.origin).origin; }
      catch { /* fall through to current origin */ }
    }
    return window.location.origin.replace(/\/$/, '');
  }

  getShareUrl(type: ShareEntityType, id: string): string {
    return `${this.getBaseOrigin()}/share/${type}/${id}`;
  }

  copyLink(url: string): void {
    // navigator.clipboard is only defined on secure contexts (HTTPS, or
    // localhost) — on plain HTTP staging it's undefined, so calling
    // .writeText on it throws synchronously rather than rejecting a promise.
    if (navigator.clipboard?.writeText) {
      navigator.clipboard.writeText(url)
        .then(() => this.toast.success('shared.share.linkCopied'))
        .catch(() => this.toast.error('shared.share.failedCopyLink'));
      return;
    }
    if (this.copyWithHiddenTextarea(url)) this.toast.success('shared.share.linkCopied');
    else this.toast.error('shared.share.failedCopyLink');
  }

  /** execCommand('copy') fallback for insecure contexts where the Clipboard API doesn't exist. */
  private copyWithHiddenTextarea(text: string): boolean {
    const textarea = document.createElement('textarea');
    textarea.value = text;
    textarea.style.position = 'fixed';
    textarea.style.opacity = '0';
    textarea.style.left = '-9999px';
    document.body.appendChild(textarea);
    textarea.focus();
    textarea.select();
    let copied = false;
    try { copied = document.execCommand('copy'); } catch { copied = false; }
    document.body.removeChild(textarea);
    return copied;
  }

  shareWhatsapp(url: string, text?: string): void {
    const message = text ? `${text}\n\n${url}` : url;
    const target = `https://wa.me/?text=${encodeURIComponent(message)}`;
    const popup = window.open(target, '_blank', 'width=980,height=760');
    if (!popup) { window.location.href = target; return; }
    popup.opener = null;
  }

  canShareNative(): boolean {
    return typeof navigator !== 'undefined' && typeof navigator.share === 'function';
  }

  /** Returns true if the OS share sheet was actually invoked (including a
   * user-cancelled one) — false only means the caller should fall back to
   * something else (native share unsupported, or a real failure). */
  async shareNative(url: string, title?: string, text?: string): Promise<boolean> {
    if (!this.canShareNative()) return false;
    try {
      await navigator.share({ title, text, url });
      return true;
    } catch (err: unknown) {
      if ((err as { name?: string })?.name === 'AbortError') return true;
      return false;
    }
  }
}

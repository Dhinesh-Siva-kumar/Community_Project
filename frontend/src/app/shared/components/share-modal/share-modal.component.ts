import { ChangeDetectionStrategy, Component, inject, input, output } from '@angular/core';
import { CommonModule } from '@angular/common';
import { TranslatePipe } from '@ngx-translate/core';
import { ScrollLockDirective } from '../../directives/scroll-lock.directive';
import { ImageUrlPipe } from '../../pipes/image-url.pipe';
import { FeatureFlagsService } from '../../../core/services/feature-flags.service';
import { ShareService } from '../../../core/services/share.service';
import { SendInChatComponent } from '../send-in-chat/send-in-chat.component';

/**
 * The one Share popup — Copy Link, WhatsApp, "Other apps" (native OS share
 * sheet via the Web Share API) — replacing three near-identical
 * multi-platform popups previously copy-pasted into jobs.component.ts,
 * user-dashboard.component.ts, and community-detail.component.ts.
 *
 * "Other apps" is always shown — `navigator.share` only exists in a subset
 * of browsers (desktop Firefox/older Safari have no Web Share API at all,
 * and it requires a secure context), and even where it exists the call can
 * reject for reasons unrelated to the user cancelling. Previously the
 * button was hidden entirely when unsupported, and any failure was
 * swallowed silently — both looked like "the button doesn't work" from a
 * user's seat. Now it always attempts native share first where available,
 * and falls back to copying the link (so there's always a real result)
 * whenever native share is unsupported or fails for any reason other than
 * the user backing out of the OS share sheet.
 */
@Component({
  selector: 'app-share-modal',
  standalone: true,
  imports: [CommonModule, TranslatePipe, ScrollLockDirective, ImageUrlPipe, SendInChatComponent],
  changeDetection: ChangeDetectionStrategy.OnPush,
  templateUrl: './share-modal.component.html',
  styleUrls: ['./share-modal.component.scss'],
})
export class ShareModalComponent {
  readonly open = input(false);
  /** Caller-supplied, already-translated heading/subheading (each entity
   * type has its own wording, e.g. "Share this job" vs "Share this event"). */
  readonly heading = input('');
  readonly subheading = input('');
  readonly url = input.required<string>();
  /** Shown under the preview image/heading inside the popup body. */
  readonly previewText = input<string | null>(null);
  readonly previewImage = input<string | null>(null);
  /** Passed to WhatsApp/native share as the message text alongside the link. */
  readonly shareText = input<string | null>(null);
  /** When set, the popup also offers "Send in a message" (recent chats + member search). */
  readonly chatReelId = input<string | null>(null);

  readonly closed = output<void>();
  /**
   * Fires when the link actually goes somewhere: copied, WhatsApp, the OS share
   * sheet, or a chat message. Callers count shares from this, not from opening
   * the popup.
   */
  readonly shared = output<'copy' | 'whatsapp' | 'other' | 'chat'>();

  private shareSvc = inject(ShareService);
  protected flags = inject(FeatureFlagsService);

  protected canShareNative = this.shareSvc.canShareNative();

  close(): void {
    this.closed.emit();
  }

  copyLink(): void {
    this.shareSvc.copyLink(this.url());
    this.shared.emit('copy');
  }

  whatsapp(): void {
    this.shareSvc.shareWhatsapp(this.url(), this.shareText() ?? undefined);
    this.shared.emit('whatsapp');
  }

  async other(): Promise<void> {
    if (this.canShareNative) {
      const shared = await this.shareSvc.shareNative(this.url(), this.shareText() ?? undefined, this.shareText() ?? undefined);
      // `shareNative` returns true both on a real share and on the user
      // cancelling the OS sheet (AbortError) — either way there's nothing
      // more to do. It only returns false when native share genuinely
      // isn't usable, which is when the copy fallback below kicks in.
      if (shared) { this.shared.emit('other'); return; }
    }
    this.shareSvc.copyLink(this.url());
    this.shared.emit('copy');
  }
}

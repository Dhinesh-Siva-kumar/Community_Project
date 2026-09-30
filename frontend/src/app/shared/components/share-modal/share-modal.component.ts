import { ChangeDetectionStrategy, Component, inject, input, output } from '@angular/core';
import { CommonModule } from '@angular/common';
import { TranslatePipe } from '@ngx-translate/core';
import { ScrollLockDirective } from '../../directives/scroll-lock.directive';
import { ImageUrlPipe } from '../../pipes/image-url.pipe';
import { ShareService } from '../../../core/services/share.service';

/**
 * The one Share popup — Copy Link, WhatsApp, "Other apps" (native OS share
 * sheet via the Web Share API) — replacing three near-identical
 * multi-platform popups previously copy-pasted into jobs.component.ts,
 * user-dashboard.component.ts, and community-detail.component.ts.
 *
 * "Other apps" only renders where `navigator.share` actually exists
 * (mainly mobile browsers) — there's nothing useful to fall back to on a
 * desktop browser without it, so the button simply isn't shown there
 * rather than rendering something that does nothing.
 */
@Component({
  selector: 'app-share-modal',
  standalone: true,
  imports: [CommonModule, TranslatePipe, ScrollLockDirective, ImageUrlPipe],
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

  readonly closed = output<void>();

  private shareSvc = inject(ShareService);

  protected canShareNative = this.shareSvc.canShareNative();

  close(): void {
    this.closed.emit();
  }

  copyLink(): void {
    this.shareSvc.copyLink(this.url());
  }

  whatsapp(): void {
    this.shareSvc.shareWhatsapp(this.url(), this.shareText() ?? undefined);
  }

  async other(): Promise<void> {
    await this.shareSvc.shareNative(this.url(), this.shareText() ?? undefined, this.shareText() ?? undefined);
  }
}

import { Component, DestroyRef, effect, inject } from '@angular/core';
import { TranslatePipe } from '@ngx-translate/core';
import { ReelService } from '../../../core/services/reel.service';

/**
 * Instagram-style background-upload indicator. Lives only on the Reels
 * pages (feed/explore/My Reels) — it reads `ReelService.activeUpload()`,
 * which keeps updating after the create screen that started the upload has
 * redirected away, so the banner shows progress → processing → result no
 * matter which of those three pages the member is on.
 */
@Component({
  selector: 'app-reel-upload-banner',
  standalone: true,
  imports: [TranslatePipe],
  templateUrl: './reel-upload-banner.component.html',
  styleUrls: ['./reel-upload-banner.component.scss'],
})
export class ReelUploadBannerComponent {
  private reelService = inject(ReelService);
  private destroyRef = inject(DestroyRef);
  private doneTimer?: ReturnType<typeof setTimeout>;

  upload = this.reelService.activeUpload;

  constructor() {
    // Auto-dismiss a short while after it lands, like Instagram's toast.
    effect(() => {
      if (this.upload()?.status === 'done') {
        clearTimeout(this.doneTimer);
        this.doneTimer = setTimeout(() => this.reelService.dismissActiveUpload(), 4000);
      }
    });
    this.destroyRef.onDestroy(() => clearTimeout(this.doneTimer));
  }

  message(): string {
    const reel = this.upload()?.reel;
    return reel ? this.reelService.activeUploadMessage(reel) : '';
  }

  retry(): void {
    this.reelService.retryActiveUpload();
  }

  dismiss(): void {
    this.reelService.dismissActiveUpload();
  }
}

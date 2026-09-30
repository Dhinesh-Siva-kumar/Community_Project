import { ChangeDetectionStrategy, Component, inject, input } from '@angular/core';
import { CommonModule } from '@angular/common';
import { Router } from '@angular/router';
import { TranslatePipe } from '@ngx-translate/core';
import { AuthService } from '../../../core/services/auth.service';

/**
 * Non-blocking "register or log in" strip for a guest viewing a shared
 * item's real content (Job/Business/Community/Event/Post detail pages).
 * Renders nothing once logged in — self-contained, so it can just be
 * dropped at the top of any detail view without an `@if` wrapper.
 *
 * Deliberately does NOT hide the page's actual content the way the
 * (currently unused) GuestGateComponent does — the backend already
 * returns a guest-safe version of the data, and the point of a shareable
 * link is that the person who receives it can actually see what was
 * shared before deciding to sign up.
 */
@Component({
  selector: 'app-guest-preview-banner',
  standalone: true,
  imports: [CommonModule, TranslatePipe],
  changeDetection: ChangeDetectionStrategy.OnPush,
  templateUrl: './guest-preview-banner.component.html',
  styleUrls: ['./guest-preview-banner.component.scss'],
})
export class GuestPreviewBannerComponent {
  /** Overrides the default generic message with something entity-specific,
   * e.g. "Register or log in to apply for this job." */
  readonly message = input<string | null>(null);

  private router = inject(Router);
  protected authService = inject(AuthService);

  protected goRegister(): void {
    this.router.navigate(['/auth/register'], { queryParams: { returnUrl: this.router.url } });
  }

  protected goLogin(): void {
    this.router.navigate(['/auth/login'], { queryParams: { returnUrl: this.router.url } });
  }
}

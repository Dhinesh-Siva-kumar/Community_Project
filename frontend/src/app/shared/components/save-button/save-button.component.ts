import { ChangeDetectionStrategy, Component, effect, inject, input, output, signal } from '@angular/core';
import { CommonModule } from '@angular/common';
import { TranslatePipe } from '@ngx-translate/core';
import { Observable } from 'rxjs';
import { JobService } from '../../../core/services/job.service';
import { BusinessService } from '../../../core/services/business.service';
import { EventService } from '../../../core/services/event.service';
import { PostService } from '../../../core/services/post.service';
import { AuthService } from '../../../core/services/auth.service';
import { AuthPromptService } from '../../../core/services/auth-prompt.service';
import { ToastService } from '../../../core/services/toast.service';

export type SaveEntityType = 'job' | 'business' | 'post' | 'event';

/**
 * Self-contained bookmark/save toggle reused across Jobs, Business, Posts
 * and Events cards/detail pages, plus the profile's Saved tab — owns its own
 * save/unsave API call per `entityType` so the optimistic-toggle-with-revert
 * logic (mirrors dashboard's `toggleSavePost`) lives in exactly one place
 * instead of being re-implemented per page.
 *
 * `size`/`variant` let each page match its own local icon-button convention
 * instead of one look being forced everywhere: `sm` (default) sits next to
 * card-list edit/delete icons (um-iab, ev-card__action, ~32px); `lg` matches
 * a detail page's action row (bh-btn--icon, edp-action-btn--icon, ~44px);
 * `pill` mirrors the Business card's expand-on-hover Call/WhatsApp/Location
 * buttons.
 */
@Component({
  selector: 'app-save-button',
  standalone: true,
  imports: [CommonModule, TranslatePipe],
  changeDetection: ChangeDetectionStrategy.OnPush,
  templateUrl: './save-button.component.html',
  styleUrls: ['./save-button.component.scss'],
})
export class SaveButtonComponent {
  readonly entityType = input.required<SaveEntityType>();
  readonly entityId = input.required<string>();
  readonly isSaved = input(false);
  readonly size = input<'sm' | 'lg'>('sm');
  readonly variant = input<'icon' | 'pill'>('icon');

  readonly savedChange = output<boolean>();

  private jobService = inject(JobService);
  private businessService = inject(BusinessService);
  private eventService = inject(EventService);
  private postService = inject(PostService);
  private authService = inject(AuthService);
  private authPromptService = inject(AuthPromptService);
  private toast = inject(ToastService);

  protected saving = signal(false);
  protected savedState = signal(false);

  constructor() {
    // Keeps the local optimistic-toggle state in sync whenever the parent's
    // own isSaved input changes (e.g. the underlying list was refetched).
    effect(() => this.savedState.set(this.isSaved()));
  }

  protected toggle(event: MouseEvent): void {
    event.stopPropagation();
    if (this.saving()) return;

    if (!this.authService.isAuthenticated()) {
      this.authPromptService.prompt();
      return;
    }

    const wasSaved = this.savedState();
    this.saving.set(true);
    this.savedState.set(!wasSaved);
    this.savedChange.emit(!wasSaved);

    this.action(wasSaved).subscribe({
      next: () => this.saving.set(false),
      error: () => {
        this.savedState.set(wasSaved);
        this.savedChange.emit(wasSaved);
        this.toast.error(wasSaved ? 'Failed to unsave' : 'Failed to save');
        this.saving.set(false);
      },
    });
  }

  private action(wasSaved: boolean): Observable<void> {
    const id = this.entityId();
    switch (this.entityType()) {
      case 'job':      return wasSaved ? this.jobService.unsaveJob(id)      : this.jobService.saveJob(id);
      case 'business': return wasSaved ? this.businessService.unsaveBusiness(id) : this.businessService.saveBusiness(id);
      case 'event':    return wasSaved ? this.eventService.unsaveEvent(id)  : this.eventService.saveEvent(id);
      case 'post':     return wasSaved ? this.postService.unsavePost(id)   : this.postService.savePost(id);
    }
  }
}

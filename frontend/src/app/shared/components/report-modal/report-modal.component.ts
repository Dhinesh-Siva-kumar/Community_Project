import { Component, Input, Output, EventEmitter, signal } from '@angular/core';
import { CommonModule } from '@angular/common';
import { TranslatePipe } from '@ngx-translate/core';
import { ScrollLockDirective } from '../../directives/scroll-lock.directive';
import { ReportReason, REPORT_REASON_OPTIONS } from '../../constants/report-reasons';

/**
 * Shared Report popup — presentational only. The caller owns the actual
 * report/create-report service call (generic `/api/reports` for posts/jobs/
 * businesses/communities/events/users, or Student Connect's own
 * `createReport` for profiles/messages) and controls `submitting` while
 * that call is in flight.
 */
@Component({
  selector: 'app-report-modal',
  standalone: true,
  imports: [CommonModule, TranslatePipe, ScrollLockDirective],
  templateUrl: './report-modal.component.html',
  styleUrls: ['./report-modal.component.scss'],
})
export class ReportModalComponent {
  @Input() open = false;
  /** Caller-supplied, already-translated heading/subheading (each entity type has its own wording). */
  @Input() heading = '';
  @Input() subheading = '';
  /** Caller shows this while its own service call is in-flight. */
  @Input() submitting = false;

  @Output() closed = new EventEmitter<void>();
  @Output() submit = new EventEmitter<{ reason: ReportReason; details?: string }>();

  reasons = REPORT_REASON_OPTIONS;
  selectedReason = signal<ReportReason | null>(null);
  details = signal('');

  requestClose(): void {
    if (this.submitting) return;
    this.resetState();
    this.closed.emit();
  }

  selectReason(reason: ReportReason): void {
    this.selectedReason.set(reason);
  }

  /** "Other" needs a description (the API requires it too). */
  canSubmit(): boolean {
    const reason = this.selectedReason();
    if (!reason) return false;
    return reason !== 'OTHER' || this.details().trim().length > 0;
  }

  onSubmit(): void {
    const reason = this.selectedReason();
    if (!reason || this.submitting || !this.canSubmit()) return;
    const details = this.details().trim();
    this.submit.emit({ reason, details: details || undefined });
  }

  /** Called by the caller (e.g. after a successful create) to clear the form. */
  resetState(): void {
    this.selectedReason.set(null);
    this.details.set('');
  }
}

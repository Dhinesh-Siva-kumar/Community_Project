import { Component, Input, Output, EventEmitter, OnChanges, SimpleChanges, signal } from '@angular/core';
import { CommonModule } from '@angular/common';
import { TranslatePipe } from '@ngx-translate/core';
import { ScrollLockDirective } from '../../directives/scroll-lock.directive';

/**
 * Pre-submit confirmation shown on top of a Create Community form, after the
 * form has passed validation. Purely presentational — the host submits on
 * `confirmed`.
 *
 * Two shapes:
 *  - `requireAck` (user side): asks whether this is a genuine community and
 *    keeps Continue disabled until the "Yes, this is a genuine community"
 *    checkbox is ticked, with a note steering jobs/business posts elsewhere —
 *    users were creating Communities when they meant another module.
 *  - otherwise (admin side): a plain "Create this community?" confirm.
 */
@Component({
  selector: 'app-community-create-confirm-modal',
  standalone: true,
  imports: [CommonModule, TranslatePipe, ScrollLockDirective],
  templateUrl: './community-create-confirm-modal.component.html',
  styleUrls: ['./community-create-confirm-modal.component.scss'],
})
export class CommunityCreateConfirmModalComponent implements OnChanges {
  @Input() open = false;
  @Input() requireAck = false;
  @Input() communityName = '';

  @Output() confirmed = new EventEmitter<void>();
  @Output() cancelled = new EventEmitter<void>();

  acknowledged = signal(false);

  ngOnChanges(changes: SimpleChanges): void {
    // Every opening starts unticked — a previous confirm/cancel must not carry over.
    if (changes['open'] && this.open) this.acknowledged.set(false);
  }

  onAckChange(event: Event): void {
    this.acknowledged.set((event.target as HTMLInputElement).checked);
  }

  confirm(): void {
    if (this.requireAck && !this.acknowledged()) return;
    this.confirmed.emit();
  }

  cancel(): void {
    this.cancelled.emit();
  }
}

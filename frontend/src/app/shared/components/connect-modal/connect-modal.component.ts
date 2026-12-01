import { Component, Input, Output, EventEmitter, inject, signal } from '@angular/core';
import { CommonModule } from '@angular/common';
import { FormsModule } from '@angular/forms';
import { TranslatePipe, TranslateService } from '@ngx-translate/core';
import { StudentConnectService } from '../../../core/services/student-connect.service';
import { ToastService } from '../../../core/services/toast.service';
import { ScrollLockDirective } from '../../directives/scroll-lock.directive';
import { AvatarRingComponent } from '../avatar-ring/avatar-ring.component';
import { SearchableSelectComponent, SelectOption } from '../searchable-select/searchable-select.component';

/**
 * Send-a-connection-request popup (STUDENT_CONNECT_SPEC.md §5.8) — a
 * pre-filled message the requester can edit before sending.
 */
@Component({
  selector: 'app-connect-modal',
  standalone: true,
  imports: [CommonModule, FormsModule, TranslatePipe, ScrollLockDirective, AvatarRingComponent, SearchableSelectComponent],
  templateUrl: './connect-modal.component.html',
  styleUrls: ['./connect-modal.component.scss'],
})
export class ConnectModalComponent {
  private studentConnectService = inject(StudentConnectService);
  private toast = inject(ToastService);
  private translate = inject(TranslateService);

  @Input() open = false;
  @Input() targetUserId: string | null = null;
  @Input() targetInitial = '';
  @Input() targetName = '';
  @Input() targetCourse = '';
  @Input() targetUniversity = '';
  @Input() targetVerified = false;
  /** The mentor's guidance areas — offered as an optional "what do you want help with" topic. */
  @Input() targetGuidanceAreas: string[] = [];

  @Output() closed = new EventEmitter<void>();
  @Output() sent = new EventEmitter<void>();

  message = signal('');
  topic = signal('');
  sending = signal(false);

  topicOptions(): SelectOption[] {
    return [
      { value: '', label: this.translate.instant('user.studentConnect.connectModal.topicAny') },
      ...this.targetGuidanceAreas.map((area) => ({
        value: area,
        label: this.translate.instant('user.studentConnect.guidanceArea.' + area),
      })),
    ];
  }

  ngOnChanges(): void {
    if (this.open && this.targetName) {
      this.message.set(this.translate.instant('user.studentConnect.connectModal.prefill', {
        name: this.targetName, course: this.targetCourse, university: this.targetUniversity,
      }));
    }
  }

  requestClose(): void {
    if (this.sending()) return;
    this.closed.emit();
  }

  send(): void {
    const text = this.message().trim();
    if (!text || !this.targetUserId) return;

    this.sending.set(true);
    this.studentConnectService.createConnectionRequest(this.targetUserId, text, this.topic() || undefined).subscribe({
      next: () => {
        this.toast.success('user.studentConnect.connectModal.toastSent');
        this.sending.set(false);
        this.sent.emit();
        this.closed.emit();
      },
      error: () => {
        this.toast.error('user.studentConnect.connectModal.toastFailed');
        this.sending.set(false);
      },
    });
  }
}

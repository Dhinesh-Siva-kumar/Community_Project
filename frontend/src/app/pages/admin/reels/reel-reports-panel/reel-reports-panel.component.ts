import { Component, EventEmitter, Input, OnInit, Output, inject, signal } from '@angular/core';
import { FormsModule } from '@angular/forms';
import { Observable } from 'rxjs';
import { TranslatePipe } from '@ngx-translate/core';
import { Reel, Report } from '../../../../core/models';
import { ReelService } from '../../../../core/services/reel.service';
import { ReportService } from '../../../../core/services/report.service';
import { ToastService } from '../../../../core/services/toast.service';
import { ScrollLockDirective } from '../../../../shared/directives/scroll-lock.directive';
import { LocalizedDatePipe } from '../../../../shared/pipes/localized-date.pipe';
import { REPORT_REASON_OPTIONS } from '../../../../shared/constants/report-reasons';

/** Admin reason box shown before Hide / Remove, fed by this panel. */
export type ReelReportsPanelReasonAction = 'hide' | 'remove';

@Component({
  selector: 'app-reel-reports-panel',
  standalone: true,
  imports: [FormsModule, TranslatePipe, ScrollLockDirective, LocalizedDatePipe],
  templateUrl: './reel-reports-panel.component.html',
  styleUrls: ['./reel-reports-panel.component.scss'],
})
export class ReelReportsPanelComponent implements OnInit {
  private reportService = inject(ReportService);
  private reelService = inject(ReelService);
  private toast = inject(ToastService);

  @Input({ required: true }) reel!: Reel;
  @Output() close = new EventEmitter<void>();
  /** Fired after Hide/Remove succeeds, so the parent list can refresh. */
  @Output() reelChanged = new EventEmitter<void>();

  reports = signal<Report[]>([]);
  loading = signal(true);
  working = signal<string | null>(null);

  reasonAction = signal<ReelReportsPanelReasonAction | null>(null);
  reasonText = signal('');

  readonly tzLabel = new Intl.DateTimeFormat(undefined, { timeZoneName: 'short' })
    .formatToParts(new Date())
    .find((p) => p.type === 'timeZoneName')?.value ?? '';

  ngOnInit(): void {
    this.load();
  }

  load(): void {
    this.loading.set(true);
    this.reportService.adminList({ targetType: 'REEL', targetId: this.reel.id, limit: 100 }).subscribe({
      next: (res) => {
        this.reports.set(res.data);
        this.loading.set(false);
      },
      error: () => this.loading.set(false),
    });
  }

  pendingCount(): number {
    return this.reports().filter((r) => r.status === 'PENDING').length;
  }

  reasonLabelKey(reason: Report['reason']): string {
    return REPORT_REASON_OPTIONS.find((o) => o.value === reason)?.labelKey ?? 'shared.report.reasons.unspecified';
  }

  statusClass(status: string): string {
    return status === 'PENDING' ? 'rrp-status--rose' : status === 'REVIEWED' ? 'rrp-status--green' : 'rrp-status--gray';
  }

  resolveReport(report: Report, status: 'REVIEWED' | 'DISMISSED'): void {
    this.working.set(report.id);
    this.reportService.adminResolve(report.id, { status }).subscribe({
      next: () => {
        this.working.set(null);
        this.toast.success(status === 'REVIEWED' ? 'admin.reels.reportsPanel.toastReviewed' : 'admin.reels.reportsPanel.toastDismissed');
        this.load();
      },
      error: () => {
        this.working.set(null);
        this.toast.error('admin.reels.reportsPanel.toastFailed');
      },
    });
  }

  askReelAction(action: ReelReportsPanelReasonAction): void {
    this.reasonText.set('');
    this.reasonAction.set(action);
  }

  cancelReelAction(): void {
    this.reasonAction.set(null);
    this.reasonText.set('');
  }

  confirmReelAction(): void {
    const action = this.reasonAction();
    const reason = this.reasonText().trim();
    if (!action || reason.length < 3) return;
    this.working.set('reel');
    const request: Observable<unknown> = action === 'hide' ? this.reelService.hide(this.reel.id, reason) : this.reelService.remove(this.reel.id, reason);
    request.subscribe({
      next: () => {
        this.working.set(null);
        this.reasonAction.set(null);
        this.toast.success(action === 'hide' ? 'admin.reels.toast.hidden' : 'admin.reels.toast.removed');
        this.reelChanged.emit();
        this.load();
      },
      error: () => {
        this.working.set(null);
        this.toast.error('admin.reels.toast.failed');
      },
    });
  }
}

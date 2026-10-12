import { Component, OnDestroy, OnInit, inject, signal } from '@angular/core';
import { DatePipe } from '@angular/common';
import { FormsModule } from '@angular/forms';
import { TranslatePipe } from '@ngx-translate/core';
import { AdminStudentService } from '../../../../../../core/services/admin-student.service';
import { StudentConnectService } from '../../../../../../core/services/student-connect.service';
import { ToastService } from '../../../../../../core/services/toast.service';
import {
  AdminStudentReport, StudentChatMessage, StudentReportReason, StudentReportStatus,
} from '../../../../../../core/models';
import { SearchableSelectComponent, SelectOption } from '../../../../../../shared/components/searchable-select/searchable-select.component';
import { InlineSpinnerComponent } from '../../../../../../shared/components/inline-spinner/inline-spinner.component';
import { ImageUrlPipe } from '../../../../../../shared/pipes/image-url.pipe';
import { ImageErrorHandlerDirective } from '../../../../../../shared/directives/image-error-handler.directive';
import { ScrollLockDirective } from '../../../../../../shared/directives/scroll-lock.directive';
import { SmPagerComponent } from '../../sm-pager.component';
import { REPORT_REASON_OPTIONS } from '../../../../../../shared/constants/report-reasons';

@Component({
  selector: 'app-student-reports-tab',
  standalone: true,
  imports: [
    DatePipe, FormsModule, TranslatePipe, SearchableSelectComponent, InlineSpinnerComponent,
    ImageUrlPipe, ImageErrorHandlerDirective, ScrollLockDirective, SmPagerComponent,
  ],
  templateUrl: './student-reports-tab.component.html',
})
export class StudentReportsTabComponent implements OnInit, OnDestroy {
  private adminStudentService = inject(AdminStudentService);
  private studentConnectService = inject(StudentConnectService);
  private toast = inject(ToastService);

  /** Thread moderation only exists under the In-App Chat model. */
  chatEnabled = this.studentConnectService.chatEnabled;

  rows = signal<AdminStudentReport[]>([]);
  loading = signal(true);

  // Open reports are what an admin works through, so that's the default view.
  status = signal<StudentReportStatus | ''>('open');
  reason = signal<StudentReportReason | ''>('');
  search = signal('');
  sortDir = signal<'asc' | 'desc'>('desc');
  private searchDebounce: ReturnType<typeof setTimeout> | null = null;

  readonly statusOptions: SelectOption[] = [
    { value: '',          label: 'admin.students.reports.allStatuses' },
    { value: 'open',      label: 'admin.students.reports.status.open' },
    { value: 'reviewed',  label: 'admin.students.reports.status.reviewed' },
    { value: 'dismissed', label: 'admin.students.reports.status.dismissed' },
  ];
  readonly reasonOptions: SelectOption[] = [
    { value: '', label: 'admin.students.reports.allReasons' },
    ...REPORT_REASON_OPTIONS.map((o) => ({ value: o.value, label: o.labelKey })),
  ];

  page = signal(1);
  readonly pageSize = 20;
  total = signal(0);
  totalPages = signal(1);

  // Resolve dialog
  resolveTarget = signal<AdminStudentReport | null>(null);
  resolveStatus = signal<'reviewed' | 'dismissed'>('reviewed');
  resolveNote = signal('');
  resolveDeactivate = signal(false);
  resolving = signal(false);

  // Thread viewer
  threadReport = signal<AdminStudentReport | null>(null);
  threadMessages = signal<StudentChatMessage[]>([]);
  threadLoading = signal(false);

  ngOnInit(): void {
    this.load();
  }

  ngOnDestroy(): void {
    if (this.searchDebounce) clearTimeout(this.searchDebounce);
  }

  load(): void {
    this.loading.set(true);
    this.adminStudentService.listReports({
      page: this.page(),
      limit: this.pageSize,
      search: this.search() || undefined,
      status: this.status(),
      reason: this.reason(),
      sortDir: this.sortDir(),
    }).subscribe({
      next: (res) => {
        this.rows.set(res.data);
        this.total.set(res.total);
        this.totalPages.set(Math.max(1, res.totalPages));
        this.loading.set(false);
      },
      error: () => this.loading.set(false),
    });
  }

  onSearchInput(value: string): void {
    this.search.set(value);
    if (this.searchDebounce) clearTimeout(this.searchDebounce);
    this.searchDebounce = setTimeout(() => this.applyFilters(), 350);
  }

  applyFilters(): void {
    this.page.set(1);
    this.load();
  }

  toggleSortDir(): void {
    this.sortDir.set(this.sortDir() === 'asc' ? 'desc' : 'asc');
    this.applyFilters();
  }

  goToPage(p: number): void {
    if (p < 1 || p > this.totalPages() || p === this.page()) return;
    this.page.set(p);
    this.load();
  }

  statusClass(status: StudentReportStatus): string {
    return status === 'open' ? 'sm-badge--rose' : status === 'reviewed' ? 'sm-badge--green' : 'sm-badge--gray';
  }

  reasonLabelKey(reason: StudentReportReason): string {
    return REPORT_REASON_OPTIONS.find((o) => o.value === reason)?.labelKey ?? '';
  }

  // ── Resolve ──
  openResolve(report: AdminStudentReport, status: 'reviewed' | 'dismissed'): void {
    this.resolveStatus.set(status);
    this.resolveNote.set('');
    this.resolveDeactivate.set(false);
    this.resolveTarget.set(report);
  }

  confirmResolve(): void {
    const report = this.resolveTarget();
    if (!report) return;
    this.resolving.set(true);
    this.adminStudentService.resolveReport(report.id, {
      status: this.resolveStatus(),
      adminNote: this.resolveNote().trim() || undefined,
      deactivateTarget: this.resolveStatus() === 'reviewed' && this.resolveDeactivate(),
    }).subscribe({
      next: () => {
        this.toast.success(this.resolveStatus() === 'reviewed' ? 'admin.students.toast.reportReviewed' : 'admin.students.toast.reportDismissed');
        this.resolving.set(false);
        this.resolveTarget.set(null);
        this.load();
      },
      error: () => this.resolving.set(false),
    });
  }

  // ── Thread viewer (admin read-only, audit-logged server side) ──
  viewThread(report: AdminStudentReport): void {
    if (!report.messageThreadId) return;
    this.threadReport.set(report);
    this.threadMessages.set([]);
    this.threadLoading.set(true);
    this.studentConnectService.getThreadForModeration(report.messageThreadId).subscribe({
      next: (messages) => { this.threadMessages.set(messages); this.threadLoading.set(false); },
      error: () => this.threadLoading.set(false),
    });
  }

  closeThread(): void {
    this.threadReport.set(null);
  }

  senderName(msg: StudentChatMessage): string {
    const r = this.threadReport();
    if (!r) return '';
    if (msg.senderUserId === r.target.id) return r.target.firstName ?? r.target.displayName ?? '—';
    if (msg.senderUserId === r.reporter.id) return r.reporter.displayName ?? '—';
    return '—';
  }
}

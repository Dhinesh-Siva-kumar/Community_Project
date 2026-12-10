import { Component, OnDestroy, OnInit, inject, signal } from '@angular/core';
import { DatePipe } from '@angular/common';
import { FormsModule } from '@angular/forms';
import { Router } from '@angular/router';
import { TranslatePipe } from '@ngx-translate/core';
import { ReportService } from '../../../core/services/report.service';
import { ScrollLockDirective } from '../../../shared/directives/scroll-lock.directive';
import { InlineSpinnerComponent } from '../../../shared/components/inline-spinner/inline-spinner.component';
import { SearchableSelectComponent, SelectOption } from '../../../shared/components/searchable-select/searchable-select.component';
import { REPORT_REASON_OPTIONS } from '../../../shared/constants/report-reasons';
import { Report, ReportReason, ReportStatus, ReportTargetType } from '../../../core/models';

const TARGET_TYPES: ReportTargetType[] = ['USER', 'POST', 'BUSINESS', 'JOB', 'COMMUNITY', 'EVENT', 'REEL', 'REEL_COMMENT', 'CHAT_MESSAGE', 'COMMUNITY_CHAT_MESSAGE'];

// Only entity types with an admin-side detail route can be linked — these
// are the admin console's own pages (which an ADMIN account can actually
// reach; the /user/* browse pages are guarded against admin accounts via
// noAdminGuard and would otherwise bounce back to /admin/dashboard).
// Business and Job have no admin :id detail route yet, so they fall back
// to plain text, same as User/Post.
const VIEW_ROUTE: Partial<Record<ReportTargetType, string>> = {
  EVENT: '/admin/events',
  COMMUNITY: '/admin/community',
  REEL: '/admin/reels',
};

const TARGET_ICON: Record<ReportTargetType, string> = {
  USER: 'bi-person-fill',
  POST: 'bi-file-text-fill',
  BUSINESS: 'bi-shop',
  JOB: 'bi-briefcase-fill',
  COMMUNITY: 'bi-people-fill',
  EVENT: 'bi-calendar-event-fill',
  REEL: 'bi-camera-reels-fill',
  REEL_COMMENT: 'bi-chat-dots-fill',
  CHAT_MESSAGE: 'bi-chat-left-text-fill',
  COMMUNITY_CHAT_MESSAGE: 'bi-chat-square-text-fill',
};

@Component({
  selector: 'app-admin-reports',
  standalone: true,
  imports: [DatePipe, FormsModule, TranslatePipe, SearchableSelectComponent, InlineSpinnerComponent, ScrollLockDirective],
  templateUrl: './reports.component.html',
  styleUrls: ['./reports.component.scss'],
})
export class AdminReportsComponent implements OnInit, OnDestroy {
  private reportService = inject(ReportService);
  private router = inject(Router);

  rows = signal<Report[]>([]);
  loading = signal(true);

  status = signal<ReportStatus | ''>('PENDING');
  targetType = signal<ReportTargetType | ''>('');
  reason = signal<ReportReason | ''>('');
  search = signal('');
  private searchDebounce: ReturnType<typeof setTimeout> | null = null;

  readonly statusOptions: SelectOption[] = [
    { value: '', label: 'admin.reports.allStatuses' },
    { value: 'PENDING', label: 'admin.reports.status.pending' },
    { value: 'REVIEWED', label: 'admin.reports.status.reviewed' },
    { value: 'DISMISSED', label: 'admin.reports.status.dismissed' },
  ];
  readonly targetTypeOptions: SelectOption[] = [
    { value: '', label: 'admin.reports.allTargetTypes' },
    ...TARGET_TYPES.map((t) => ({ value: t, label: `admin.reports.targetType.${t}` })),
  ];
  readonly reasonOptions: SelectOption[] = [
    { value: '', label: 'admin.reports.allReasons' },
    ...REPORT_REASON_OPTIONS.map((o) => ({ value: o.value, label: o.labelKey })),
  ];

  page = signal(1);
  readonly pageSize = 20;
  total = signal(0);
  totalPages = signal(1);

  // Resolve dialog
  resolveTarget = signal<Report | null>(null);
  resolveStatus = signal<'REVIEWED' | 'DISMISSED'>('REVIEWED');
  resolveNote = signal('');
  resolveBlockTarget = signal(false);
  resolving = signal(false);

  ngOnInit(): void {
    this.load();
  }

  ngOnDestroy(): void {
    if (this.searchDebounce) clearTimeout(this.searchDebounce);
  }

  load(): void {
    this.loading.set(true);
    this.reportService.adminList({
      page: this.page(),
      limit: this.pageSize,
      search: this.search() || undefined,
      status: this.status() || undefined,
      targetType: this.targetType() || undefined,
      reason: this.reason() || undefined,
    }).subscribe({
      next: (res) => {
        this.rows.set(res.data);
        this.total.set(res.pagination.total);
        this.totalPages.set(Math.max(1, res.pagination.totalPages));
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

  goToPage(p: number): void {
    if (p < 1 || p > this.totalPages() || p === this.page()) return;
    this.page.set(p);
    this.load();
  }

  getPages(): number[] {
    const total = this.totalPages(), current = this.page(), maxVis = 5;
    let start = Math.max(1, current - Math.floor(maxVis / 2));
    const end = Math.min(total, start + maxVis - 1);
    start = Math.max(1, end - maxVis + 1);
    return Array.from({ length: end - start + 1 }, (_, i) => start + i);
  }

  statusClass(status: ReportStatus): string {
    return status === 'PENDING' ? 'ar-status--rose' : status === 'REVIEWED' ? 'ar-status--green' : 'ar-status--gray';
  }

  targetIcon(type: ReportTargetType): string {
    return TARGET_ICON[type];
  }

  reasonLabelKey(reason: ReportReason): string {
    // Some older reports carry no recognised reason; say so instead of showing a blank cell.
    return REPORT_REASON_OPTIONS.find((o) => o.value === reason)?.labelKey ?? 'shared.report.reasons.unspecified';
  }

  viewRoute(report: Report): string | null {
    return VIEW_ROUTE[report.targetType] ?? null;
  }

  viewTarget(report: Report): void {
    const base = this.viewRoute(report);
    if (!base) return;
    // Reels open directly to this reel's own card with its reports drawer.
    if (report.targetType === 'REEL') {
      this.router.navigate([base], { queryParams: { reel: report.targetId, reports: 1 } });
      return;
    }
    this.router.navigate([base, report.targetId]);
  }

  // ── Resolve ──
  openResolve(report: Report, status: 'REVIEWED' | 'DISMISSED'): void {
    this.resolveStatus.set(status);
    this.resolveNote.set('');
    this.resolveBlockTarget.set(false);
    this.resolveTarget.set(report);
  }

  closeResolve(): void {
    this.resolveTarget.set(null);
  }

  confirmResolve(): void {
    const report = this.resolveTarget();
    if (!report) return;
    this.resolving.set(true);
    this.reportService.adminResolve(report.id, {
      status: this.resolveStatus(),
      adminNote: this.resolveNote().trim() || undefined,
      blockTarget: this.resolveStatus() === 'REVIEWED' && report.targetType === 'USER' && this.resolveBlockTarget(),
    }).subscribe({
      next: () => {
        this.resolving.set(false);
        this.resolveTarget.set(null);
        this.load();
      },
      error: () => this.resolving.set(false),
    });
  }
}

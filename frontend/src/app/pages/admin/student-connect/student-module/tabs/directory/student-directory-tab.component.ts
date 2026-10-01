import { Component, OnDestroy, OnInit, inject, signal } from '@angular/core';
import { DatePipe } from '@angular/common';
import { FormsModule } from '@angular/forms';
import { RouterLink } from '@angular/router';
import { TranslatePipe } from '@ngx-translate/core';
import { AdminStudentService, AdminStudentsQueryParams } from '../../../../../../core/services/admin-student.service';
import { MasterDataService } from '../../../../../../core/services/master-data.service';
import { StudentConnectService } from '../../../../../../core/services/student-connect.service';
import { ToastService } from '../../../../../../core/services/toast.service';
import { AdminStudentDetail, AdminStudentRow, AdminStudentStatus, StudyLevel } from '../../../../../../core/models';
import { SearchableSelectComponent, SelectOption } from '../../../../../../shared/components/searchable-select/searchable-select.component';
import { InlineSpinnerComponent } from '../../../../../../shared/components/inline-spinner/inline-spinner.component';
import { ImageUrlPipe } from '../../../../../../shared/pipes/image-url.pipe';
import { ImageErrorHandlerDirective } from '../../../../../../shared/directives/image-error-handler.directive';
import { ScrollLockDirective } from '../../../../../../shared/directives/scroll-lock.directive';
import { SmPagerComponent } from '../../sm-pager.component';

type SortField = NonNullable<AdminStudentsQueryParams['sortBy']>;

@Component({
  selector: 'app-student-directory-tab',
  standalone: true,
  imports: [
    DatePipe, FormsModule, RouterLink, TranslatePipe, SearchableSelectComponent, InlineSpinnerComponent,
    ImageUrlPipe, ImageErrorHandlerDirective, ScrollLockDirective, SmPagerComponent,
  ],
  templateUrl: './student-directory-tab.component.html',
})
export class StudentDirectoryTabComponent implements OnInit, OnDestroy {
  private adminStudentService = inject(AdminStudentService);
  private masterDataService = inject(MasterDataService);
  private toast = inject(ToastService);
  private studentConnectService = inject(StudentConnectService);

  rows = signal<AdminStudentRow[]>([]);
  loading = signal(true);

  // Filters
  search = signal('');
  status = signal<AdminStudentStatus | ''>('');
  active = signal<'true' | 'false' | ''>('');
  countryId = signal<number | null>(null);
  studyLevel = signal<StudyLevel | ''>('');
  mentorOnly = signal(false);
  private searchDebounce: ReturnType<typeof setTimeout> | null = null;

  countryOptions = signal<SelectOption[]>([]);
  readonly statusOptions: SelectOption[] = [
    { value: '',           label: 'admin.students.filters.allStatuses' },
    { value: 'verified',   label: 'admin.students.status.verified' },
    { value: 'pending',    label: 'admin.students.status.pending' },
    { value: 'needs_info', label: 'admin.students.status.needs_info' },
    { value: 'prospective', label: 'admin.students.status.prospective' },
  ];
  readonly activeOptions: SelectOption[] = [
    { value: '',      label: 'admin.students.filters.allAccounts' },
    { value: 'true',  label: 'admin.students.filters.activeOnly' },
    { value: 'false', label: 'admin.students.filters.inactiveOnly' },
  ];
  readonly studyLevelOptions: SelectOption[] = [
    { value: '',           label: 'admin.students.filters.allLevels' },
    { value: "Bachelor's", label: "Bachelor's" },
    { value: "Master's",   label: "Master's" },
    { value: 'PhD',        label: 'PhD' },
    { value: 'Diploma',    label: 'Diploma' },
  ];

  // Sort / pagination
  sortBy = signal<SortField>('joined');
  sortDir = signal<'asc' | 'desc'>('desc');
  page = signal(1);
  readonly pageSize = 20;
  total = signal(0);
  totalPages = signal(1);

  // Detail drawer
  detail = signal<AdminStudentDetail | null>(null);
  detailLoading = signal(false);

  // Dialogs
  toggleTarget = signal<AdminStudentRow | null>(null);
  revokeTarget = signal<AdminStudentRow | null>(null);
  revokeReason = signal('');
  /** Same reason dialog serves both: removing the Verified Student badge or the Verified Mentor badge. */
  revokeKind = signal<'verification' | 'mentor'>('verification');
  actioningId = signal<string | null>(null);

  ngOnInit(): void {
    this.masterDataService.getCountries().subscribe({
      next: (list) => this.countryOptions.set([
        { value: '', label: 'admin.students.filters.allCountries' },
        ...list.map((c: { id: number; name: string }) => ({ value: c.id, label: c.name })),
      ]),
      error: () => {},
    });
    this.load();
  }

  ngOnDestroy(): void {
    if (this.searchDebounce) clearTimeout(this.searchDebounce);
  }

  load(): void {
    this.loading.set(true);
    this.adminStudentService.listStudents({
      page: this.page(),
      limit: this.pageSize,
      search: this.search() || undefined,
      status: this.status(),
      active: this.active(),
      countryId: this.countryId(),
      studyLevel: this.studyLevel(),
      mentorOnly: this.mentorOnly() ? 'true' : '',
      sortBy: this.sortBy(),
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

  // ── Filters ──
  onSearchInput(value: string): void {
    this.search.set(value);
    if (this.searchDebounce) clearTimeout(this.searchDebounce);
    this.searchDebounce = setTimeout(() => this.applyFilters(), 350);
  }

  applyFilters(): void {
    this.page.set(1);
    this.load();
  }

  hasActiveFilters(): boolean {
    return !!(this.search() || this.status() || this.active() || this.countryId() || this.studyLevel() || this.mentorOnly());
  }

  clearFilters(): void {
    this.search.set('');
    this.status.set('');
    this.active.set('');
    this.countryId.set(null);
    this.studyLevel.set('');
    this.mentorOnly.set(false);
    this.applyFilters();
  }

  toggleSort(field: SortField): void {
    if (this.sortBy() === field) {
      this.sortDir.set(this.sortDir() === 'asc' ? 'desc' : 'asc');
    } else {
      this.sortBy.set(field);
      this.sortDir.set(field === 'joined' ? 'desc' : 'asc');
    }
    this.applyFilters();
  }

  sortIcon(field: SortField): string {
    if (this.sortBy() !== field) return 'bi-arrow-down-up';
    return this.sortDir() === 'asc' ? 'bi-arrow-up' : 'bi-arrow-down';
  }

  goToPage(p: number): void {
    if (p < 1 || p > this.totalPages() || p === this.page()) return;
    this.page.set(p);
    this.load();
  }

  // ── Detail ──
  openDetail(row: AdminStudentRow): void {
    this.detailLoading.set(true);
    this.detail.set({
      ...row, previousCountryName: null, regionName: null, cityName: null,
      connectionsCount: 0, reportsReceivedCount: 0, reportsFiledCount: 0,
    });
    this.adminStudentService.getStudent(row.userId).subscribe({
      next: (d) => { this.detail.set(d); this.detailLoading.set(false); },
      error: () => this.detailLoading.set(false),
    });
  }

  /** Private proof-of-status document — opened via an authenticated blob fetch. */
  openDocument(row: AdminStudentRow): void {
    this.studentConnectService.openVerificationDocument(row.userId);
  }

  closeDetail(): void {
    this.detail.set(null);
  }

  // ── Activate / deactivate ──
  requestToggleActive(row: AdminStudentRow): void {
    this.toggleTarget.set(row);
  }

  confirmToggleActive(): void {
    const row = this.toggleTarget();
    if (!row) return;
    const next = !row.isActive;
    this.actioningId.set(row.userId);
    this.adminStudentService.setActive(row.userId, next).subscribe({
      next: () => {
        this.toast.success(next ? 'admin.students.toast.activated' : 'admin.students.toast.deactivated');
        this.patchRow(row.userId, { isActive: next });
        this.actioningId.set(null);
        this.toggleTarget.set(null);
      },
      error: () => this.actioningId.set(null),
    });
  }

  // ── Revoke verification ──
  requestRevoke(row: AdminStudentRow, kind: 'verification' | 'mentor' = 'verification'): void {
    this.revokeKind.set(kind);
    this.revokeReason.set('');
    this.revokeTarget.set(row);
  }

  confirmRevoke(): void {
    const row = this.revokeTarget();
    const reason = this.revokeReason().trim();
    if (!row || !reason) return;
    this.actioningId.set(row.userId);
    const req = this.revokeKind() === 'mentor'
      ? this.adminStudentService.revokeMentor(row.userId, reason)
      : this.adminStudentService.revokeVerification(row.userId, reason);
    req.subscribe({
      next: () => {
        this.toast.success(this.revokeKind() === 'mentor' ? 'admin.students.toast.mentorRevoked' : 'admin.students.toast.revoked');
        this.patchRow(row.userId, { status: 'needs_info', verificationStatus: 'pending', lastRejectionReason: reason });
        this.actioningId.set(null);
        this.revokeTarget.set(null);
      },
      error: () => this.actioningId.set(null),
    });
  }

  private patchRow(userId: string, patch: Partial<AdminStudentRow>): void {
    this.rows.update((list) => list.map((r) => (r.userId === userId ? { ...r, ...patch } : r)));
    const d = this.detail();
    if (d && d.userId === userId) this.detail.set({ ...d, ...patch });
  }

  statusClass(status: AdminStudentStatus): string {
    return status === 'verified' ? 'sm-badge--green' : status === 'needs_info' ? 'sm-badge--purple' : status === 'prospective' ? 'sm-badge--sky' : 'sm-badge--amber';
  }
}

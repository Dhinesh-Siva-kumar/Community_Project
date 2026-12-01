import { Component, OnInit, inject, signal, computed, ChangeDetectionStrategy } from '@angular/core';
import { CommonModule, DatePipe } from '@angular/common';
import { FormsModule } from '@angular/forms';
import { Router } from '@angular/router';
import { AuditService, AuditLogFilterParams, AuditLogActor } from '../../../core/services/audit.service';
import { ToastService } from '../../../core/services/toast.service';
import { AuditLog, AuditLogResponse } from '../../../core/models';
import { SelectOption, SearchableSelectComponent } from '../../../shared/components/searchable-select/searchable-select.component';
import { ScrollLockDirective } from '../../../shared/directives/scroll-lock.directive';
import {
  AUDIT_ACTION_OPTIONS, AUDIT_RESOURCE_OPTIONS,
  auditActionKey, auditResourceKey, titleCaseCode, getAuditActionColor, getAuditActionIcon,
} from '../../../core/constants/audit-actions';
import { DateInputComponent } from '../../../shared/components/date-input/date-input.component';
import { TranslatePipe, TranslateService } from '@ngx-translate/core';
import { LanguageService } from '../../../core/services/language.service';
import { LayoutService } from '../../../core/services/layout.service';
import { EnumLabelPipe } from '../../../shared/pipes/enum-label.pipe';
import { ImageUrlPipe } from '../../../shared/pipes/image-url.pipe';
import { enumLabelKey } from '../../../shared/constants/enum-labels';
import { parseCsv, downloadText } from '../../../shared/utils/csv';

/** ISO instant for the start/end of a YYYY-MM-DD day in the viewer's own timezone. */
function localDayBound(day: string, edge: 'start' | 'end'): string {
  const [y, m, d] = day.split('-').map(Number);
  const date = edge === 'start' ? new Date(y, m - 1, d, 0, 0, 0, 0) : new Date(y, m - 1, d, 23, 59, 59, 999);
  return date.toISOString();
}

// Remembers the last selected view mode (table/grid) across navigations.
const VIEW_STORAGE_KEY = 'admin-audit-log:viewMode';

@Component({
  selector: 'app-audit-log',
  standalone: true,
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [DateInputComponent, CommonModule, DatePipe, FormsModule, SearchableSelectComponent, ScrollLockDirective, TranslatePipe, EnumLabelPipe, ImageUrlPipe],
  templateUrl: './audit-log.component.html',
  styleUrls: ['./audit-log.component.scss'],
})
export class AuditLogComponent implements OnInit {
  private translate = inject(TranslateService);
  private language = inject(LanguageService);
  private auditService = inject(AuditService);
  private toast        = inject(ToastService);
  private router        = inject(Router);
  private layoutService = inject(LayoutService);

  // ── Data ──────────────────────────────────────────────────────────────────
  logs       = signal<AuditLog[]>([]);
  loading    = signal(true);
  total      = signal(0);
  totalPages = signal(1);
  currentPage = signal(1);
  pageSize   = signal(20);

  // ── Filter state ──────────────────────────────────────────────────────────
  filterAction   = signal('');
  filterResource = signal('');
  filterActorId  = signal('');
  filterDateFrom = signal('');
  filterDateTo   = signal('');
  filterQuery    = signal('');
  /** 'all' = full trail; 'admin' = Admin actions view (staff actors, no sign-in/out). */
  scope          = signal<'all' | 'admin'>('all');
  /** Skeleton only on the first load, so typing in search never loses focus. */
  loadedOnce     = signal(false);
  private searchTimer: ReturnType<typeof setTimeout> | null = null;

  activeFilterCount = computed(() =>
    [this.filterAction(), this.filterResource(), this.filterActorId(), this.filterDateFrom(), this.filterDateTo(), this.filterQuery()]
      .filter(Boolean).length,
  );

  /** Times are shown in the viewer's timezone; this names it, e.g. "Asia/Kolkata (UTC+05:30)". */
  readonly timezoneLabel = (() => {
    const tz = Intl.DateTimeFormat().resolvedOptions().timeZone || 'UTC';
    const off = -new Date().getTimezoneOffset();
    const sign = off >= 0 ? '+' : '-';
    const abs = Math.abs(off);
    const hh = String(Math.floor(abs / 60)).padStart(2, '0');
    const mm = String(abs % 60).padStart(2, '0');
    return `${tz} (UTC${sign}${hh}:${mm})`;
  })();

  // Actions/resources come from what is actually in the log (GET /facets), so
  // every recorded action can be filtered on; the static list is the fallback.
  private facetActions   = signal<string[]>(AUDIT_ACTION_OPTIONS);
  private facetResources = signal<string[]>(AUDIT_RESOURCE_OPTIONS);
  actionFilterOptions = computed<SelectOption[]>(() => {
    this.language.currentLang();
    return [
      { value: '', label: 'admin.auditLog.label.allActions' },
      ...this.facetActions().map((a) => ({ value: a, label: this.formatAction(a) })),
    ];
  });
  resourceFilterOptions = computed<SelectOption[]>(() => {
    this.language.currentLang();
    return [
      { value: '', label: 'admin.auditLog.label.allResources' },
      ...this.facetResources().map((r) => ({ value: r, label: this.formatResource(r) })),
    ];
  });
  readonly pageSizeOptions: SelectOption[] = [
    { value: 20,  label: '20' },
    { value: 50,  label: '50' },
    { value: 100, label: '100' },
  ];

  // Populated from GET /audit-logs/facets — only actors who actually have
  // audit history, rather than every platform user.
  actors = signal<AuditLogActor[]>([]);
  actorFilterOptions = computed<SelectOption[]>(() => [
    { value: '', label: 'admin.auditLog.label.allActors' },
    ...this.actors().map((a) => ({ value: a.id, label: a.displayName || a.userName })),
  ]);

  activeFilterChips = computed<{ key: string; label: string }[]>(() => {
    // Recompute these labels when the reader switches language.
    this.language.currentLang();
    const chips: { key: string; label: string }[] = [];
    if (this.filterAction())   chips.push({ key: 'action',   label: this.formatAction(this.filterAction()) });
    if (this.filterResource()) chips.push({ key: 'resource', label: this.formatResource(this.filterResource()) });
    if (this.filterActorId()) {
      const actor = this.actors().find((a) => a.id === this.filterActorId());
      chips.push({ key: 'actorId', label: this.translate.instant('filters.actor', { name: actor?.displayName ?? actor?.userName ?? '…' }) });
    }
    if (this.filterDateFrom()) chips.push({ key: 'dateFrom', label: this.translate.instant('filters.dateFrom', { date: this.filterDateFrom() }) });
    if (this.filterDateTo())   chips.push({ key: 'dateTo',   label: this.translate.instant('filters.dateTo', { date: this.filterDateTo() }) });
    if (this.filterQuery())    chips.push({ key: 'q',        label: this.translate.instant('filters.search', { value: this.filterQuery() }) });
    return chips;
  });

  exporting = signal(false);

  // ── Detail drawer ─────────────────────────────────────────────────────────
  selectedLog = signal<AuditLog | null>(null);

  // ── View mode (table / grid) ────────────────────────────────────────────
  viewMode = signal<'table' | 'grid'>('table');
  setViewMode(mode: 'table' | 'grid'): void {
    this.viewMode.set(mode);
    sessionStorage.setItem(VIEW_STORAGE_KEY, mode);
  }
  /** Resume the last selected table/grid view across navigations. Absent a
   * saved choice, mobile visitors start on the card grid instead of the
   * wide table. */
  private restoreSavedViewMode(): void {
    const saved = sessionStorage.getItem(VIEW_STORAGE_KEY);
    if (saved === 'table' || saved === 'grid') {
      this.viewMode.set(saved);
    } else if (this.layoutService.isMobile()) {
      this.viewMode.set('grid');
    }
  }

  ngOnInit(): void {
    this.restoreSavedViewMode();
    this.loadLogs();
    this.loadFacets();
  }

  // ── API ───────────────────────────────────────────────────────────────────
  private buildFilters(): Omit<AuditLogFilterParams, 'page' | 'limit'> {
    return {
      action:   this.filterAction()   || undefined,
      resource: this.filterResource() || undefined,
      actorId:  this.filterActorId()  || undefined,
      // The pickers give calendar days in the admin's own timezone; send the
      // exact local-day bounds so the filter matches the times shown.
      dateFrom: this.filterDateFrom() ? localDayBound(this.filterDateFrom(), 'start') : undefined,
      dateTo:   this.filterDateTo()   ? localDayBound(this.filterDateTo(), 'end')     : undefined,
      q:        this.filterQuery().trim() || undefined,
      scope:    this.scope(),
    };
  }

  private buildParams(): AuditLogFilterParams {
    return { page: this.currentPage(), limit: this.pageSize(), ...this.buildFilters() };
  }

  setScope(scope: 'all' | 'admin'): void {
    if (this.scope() === scope) return;
    this.scope.set(scope);
    this.onFilterChange();
  }

  onSearchInput(value: string): void {
    this.filterQuery.set(value);
    if (this.searchTimer) clearTimeout(this.searchTimer);
    this.searchTimer = setTimeout(() => this.onFilterChange(), 350);
  }

  loadLogs(): void {
    this.loading.set(true);
    this.auditService.getAuditLogs(this.buildParams()).subscribe({
      next: (res: AuditLogResponse) => {
        this.logs.set(res.data);
        this.total.set(res.total);
        this.totalPages.set(res.totalPages);
        this.loading.set(false);
        this.loadedOnce.set(true);
      },
      error: () => {
        this.toast.error('admin.auditLog.toast.failedLoadAuditLogs');
        this.loading.set(false);
        this.loadedOnce.set(true);
      },
    });
  }

  loadFacets(): void {
    this.auditService.getFacets().subscribe({
      next: (res) => {
        this.actors.set(res.actors);
        if (res.actions?.length) this.facetActions.set(res.actions);
        if (res.resources?.length) this.facetResources.set(res.resources);
      },
      error: () => { /* facet dropdowns are a nice-to-have; fail silently */ },
    });
  }

  // ── Filter actions ────────────────────────────────────────────────────────
  onFilterChange(): void {
    this.currentPage.set(1);
    this.loadLogs();
  }

  setActionFilter(v: string | number): void {
    this.filterAction.set(v as string);
    this.onFilterChange();
  }

  setResourceFilter(v: string | number): void {
    this.filterResource.set(v as string);
    this.onFilterChange();
  }

  setActorFilter(v: string | number): void {
    this.filterActorId.set(v as string);
    this.onFilterChange();
  }

  clearFilters(): void {
    this.filterAction.set('');
    this.filterResource.set('');
    this.filterActorId.set('');
    this.filterDateFrom.set('');
    this.filterDateTo.set('');
    this.filterQuery.set('');
    this.currentPage.set(1);
    this.loadLogs();
  }

  removeFilter(key: string): void {
    switch (key) {
      case 'action':   this.filterAction.set('');   break;
      case 'resource': this.filterResource.set(''); break;
      case 'actorId':  this.filterActorId.set('');  break;
      case 'dateFrom': this.filterDateFrom.set(''); break;
      case 'dateTo':   this.filterDateTo.set('');   break;
      case 'q':        this.filterQuery.set('');    break;
    }
    this.currentPage.set(1);
    this.loadLogs();
  }

  // ── Pagination ────────────────────────────────────────────────────────────
  goToPage(p: number): void {
    if (p < 1 || p > this.totalPages()) return;
    this.currentPage.set(p);
    this.loadLogs();
  }

  onPageSizeChange(size: number): void {
    this.pageSize.set(size);
    this.currentPage.set(1);
    this.loadLogs();
  }

  getPages(): number[] {
    const total = this.totalPages(), cur = this.currentPage();
    const max = 5, start = Math.max(1, Math.min(cur - 2, total - max + 1));
    return Array.from({ length: Math.min(max, total) }, (_, i) => start + i);
  }

  showingFrom(): number { return this.total() === 0 ? 0 : (this.currentPage() - 1) * this.pageSize() + 1; }
  showingTo():   number { return Math.min(this.currentPage() * this.pageSize(), this.total()); }

  // ── Row helpers ───────────────────────────────────────────────────────────
  getColor(action: string): string { return getAuditActionColor(action); }
  getIcon(action: string):  string { return getAuditActionIcon(action); }
  /** Translated action name, falling back to the title-cased code. */
  formatAction(action: string): string {
    const key = auditActionKey(action);
    const text = this.translate.instant(key);
    return text === key ? titleCaseCode(action) : (text as string);
  }
  formatResource(resource: string | null): string {
    if (!resource) return '';
    const key = auditResourceKey(resource);
    const text = this.translate.instant(key);
    return text === key ? titleCaseCode(resource) : (text as string);
  }

  getInitials(log: AuditLog): string {
    return (log.actor?.displayName ?? log.actor?.userName ?? '?').charAt(0).toUpperCase();
  }

  getMetaDesc(log: AuditLog): string {
    if (!log.metadata) return '';
    const m = log.metadata as Record<string, unknown>;
    if (m['createdUser'] && m['role']) {
      return this.translate.instant('audit.meta.createdUserWithRole', {
        name: m['createdUser'], role: this.translate.instant(enumLabelKey('role', String(m['role']))),
      });
    }
    if (m['createdUser'])  return this.translate.instant('audit.meta.createdUser', { name: m['createdUser'] });
    if (m['deletedUser'])  return this.translate.instant('audit.meta.deletedUser', { name: m['deletedUser'] });
    if (m['targetUser'])   return this.translate.instant('audit.meta.targetUser', { name: m['targetUser'] });
    if (m['from'] && m['to']) return this.translate.instant('audit.meta.roleChange', { from: m['from'], to: m['to'] });
    if (m['count'])        return this.translate.instant('audit.meta.sentToUsers', { count: m['count'] });
    if (m['name'])         return `${m['name']}`;
    if (m['title'])        return `${m['title']}`;
    if (m['fields'])       return this.translate.instant('audit.meta.fields', { fields: (m['fields'] as string[]).join(', ') });
    if (m['byAdmin'])      return this.translate.instant('audit.meta.byAdmin');
    if (m['adminPanel'])   return this.translate.instant('audit.meta.adminPanel');
    if (m['selfService'])  return this.translate.instant('audit.meta.selfService');
    if (m['google'])       return this.translate.instant('audit.meta.viaGoogle');
    return '';
  }

  // ── Detail drawer ─────────────────────────────────────────────────────────
  openDetail(log: AuditLog): void { this.selectedLog.set(log); }
  closeDetail(): void { this.selectedLog.set(null); }

  metadataEntries(log: AuditLog | null): { key: string; value: string }[] {
    if (!log?.metadata) return [];
    return Object.entries(log.metadata).map(([key, value]) => ({
      key,
      value: Array.isArray(value) ? value.join(', ') : String(value),
    }));
  }

  /** Best-effort browser/OS summary from a raw user-agent string. */
  describeUserAgent(ua: string | null): string {
    if (!ua) return this.translate.instant('admin.auditLog.unknownDevice');
    const os =
      /Windows/.test(ua) ? 'Windows' :
      /Mac OS/.test(ua) ? 'macOS' :
      /Android/.test(ua) ? 'Android' :
      /iPhone|iPad/.test(ua) ? 'iOS' :
      /Linux/.test(ua) ? 'Linux' : 'Unknown OS';
    const browser =
      /Edg\//.test(ua) ? 'Edge' :
      /Chrome\//.test(ua) ? 'Chrome' :
      /Firefox\//.test(ua) ? 'Firefox' :
      /Safari\//.test(ua) ? 'Safari' : 'Unknown browser';
    return `${browser} on ${os}`;
  }

  /** Where "View Record" should navigate for a given log, if a target page exists. */
  getResourceLink(log: AuditLog): string[] | null {
    if (!log.resourceId) return null;
    if (log.resource === 'communities') return ['/admin/community', log.resourceId];
    if (log.resource === 'users') return ['/admin/user-management'];
    return null;
  }

  getResourceLinkQueryParams(log: AuditLog): Record<string, string> | undefined {
    if (log.resource === 'users' && log.resourceId) return { userId: log.resourceId };
    return undefined;
  }

  viewResource(log: AuditLog): void {
    if (log.resource === 'posts' && log.metadata?.['communityId']) {
      this.router.navigate(['/admin/community', log.metadata['communityId'] as string], {
        fragment: `post-${log.resourceId}`,
      });
      return;
    }
    const link = this.getResourceLink(log);
    if (!link) return;
    this.router.navigate(link, { queryParams: this.getResourceLinkQueryParams(log) });
  }

  hasResourceLink(log: AuditLog): boolean {
    return !!this.getResourceLink(log) || (log.resource === 'posts' && !!log.metadata?.['communityId']);
  }

  // ── Export ────────────────────────────────────────────────────────────────
  // Built by the server with the same filters as the table (times in UTC, ISO
  // format) and recorded in the audit log as AUDIT_EXPORTED.
  exportCSV(): void {
    this.exporting.set(true);
    this.auditService.exportCsv(this.buildFilters()).subscribe({
      next: (csv) => {
        downloadText(csv, 'audit-log.csv', 'text/csv;charset=utf-8');
        const count = Math.max(0, parseCsv(csv).length - 1);
        this.toast.success(this.translate.instant('admin.auditLog.toast.exported', { count }));
        this.exporting.set(false);
      },
      error: () => { this.toast.error('admin.auditLog.toast.exportFailed'); this.exporting.set(false); },
    });
  }
}

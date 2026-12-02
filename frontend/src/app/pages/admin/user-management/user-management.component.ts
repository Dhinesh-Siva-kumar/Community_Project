import {
  Component, OnInit, HostListener, inject, signal, computed, ChangeDetectionStrategy,
} from '@angular/core';
import { CommonModule, DatePipe } from '@angular/common';
import { FormsModule } from '@angular/forms';
import { ActivatedRoute } from '@angular/router';
import { UserService, UserFilterParams } from '../../../core/services/user.service';
import { AuthService } from '../../../core/services/auth.service';
import { ToastService } from '../../../core/services/toast.service';
import { User, UserListResponse, Country } from '../../../core/models';
import { AddUserDrawerComponent }      from './panels/add-user-drawer/add-user-drawer.component';
import { UserDetailDrawerComponent }   from './panels/user-detail-drawer/user-detail-drawer.component';
import { SelectOption, SearchableSelectComponent } from '../../../shared/components/searchable-select/searchable-select.component';
import { TranslatePipe, TranslateService } from '@ngx-translate/core';
import { LanguageService } from '../../../core/services/language.service';
import { EnumLabelPipe } from '../../../shared/pipes/enum-label.pipe';
import { enumLabelKey } from '../../../shared/constants/enum-labels';
import { ScrollLockDirective } from '../../../shared/directives/scroll-lock.directive';
import { LayoutService } from '../../../core/services/layout.service';
import { ImageUrlPipe } from '../../../shared/pipes/image-url.pipe';
import { PermissionsModalComponent } from './panels/permissions-modal/permissions-modal.component';
import { isAdminRole, isSuperAdmin } from '../../../shared/utils/roles';
import { HEARD_ABOUT_OPTIONS, heardAboutLabelKey } from '../../../shared/constants/heard-about';
import { parseCsv, csvRowsToExcelHtml, downloadText } from '../../../shared/utils/csv';

type ConfirmActionType = 'block' | 'unblock' | 'trust' | 'untrust' | 'delete';

// Remembers the last selected view mode (table/grid) across navigations.
const VIEW_STORAGE_KEY = 'admin-user-management:viewMode';

@Component({
  selector: 'app-user-management',
  standalone: true,
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [
    CommonModule, DatePipe, FormsModule,
    AddUserDrawerComponent, UserDetailDrawerComponent, SearchableSelectComponent, ScrollLockDirective, TranslatePipe, EnumLabelPipe, ImageUrlPipe, PermissionsModalComponent],
  templateUrl: './user-management.component.html',
  styleUrls: ['./user-management.component.scss'],
})
export class UserManagementComponent implements OnInit {
  private translate = inject(TranslateService);
  private language = inject(LanguageService);
  private userService = inject(UserService);
  private authService = inject(AuthService);
  private toast       = inject(ToastService);
  private route        = inject(ActivatedRoute);
  private layoutService = inject(LayoutService);

  // ── Data ──────────────────────────────────────────────────────────────────
  users      = signal<User[]>([]);
  loading    = signal(true);
  // Gates the full-page skeleton — true only until the very first fetch
  // resolves, then stays true forever after. Later fetches (stat-card
  // click, search, filter, sort) still flip `loading`, but the live page
  // stays mounted throughout instead of unmounting into a skeleton and
  // back, which read as the whole page blinking.
  pageReady  = signal(false);
  /** Roles & permissions reference (read-only). */
  showPermissions = signal(false);
  stats      = signal({ total: 0, active: 0, blocked: 0, deactivated: 0, trusted: 0, adminCount: 0 });
  total      = signal(0);
  totalPages = signal(1);
  currentPage = signal(1);
  pageSize   = signal(20);

  // ── Floating header action (shows once scrolled past the page header) ─────
  showHeaderFab = signal(false);
  private scrollTicking = false;

  @HostListener('window:scroll')
  onWindowScroll(): void {
    if (this.scrollTicking) return;
    this.scrollTicking = true;
    requestAnimationFrame(() => {
      this.showHeaderFab.set(window.scrollY >= 120);
      this.scrollTicking = false;
    });
  }

  // ── Filter state ──────────────────────────────────────────────────────────
  searchInput  = signal('');      // live-bound to input
  appliedSearch = signal('');     // only updates on Search btn / Enter
  filterRole   = signal<'ADMIN' | 'USER' | 'SUPER_ADMIN' | ''>('');
  filterStatus = signal<'active' | 'blocked' | 'deactivated' | 'trusted' | ''>('');
  filterJoined = signal<'today' | '7d' | '30d' | '90d' | ''>('');
  filterCountry = signal<string>('');
  filterHeardAbout = signal<string>('');

  // ── Sort state — driven by clicking a table column header ──────────────────
  sortBy  = signal<'name' | 'email' | 'joined' | 'role'>('joined');
  sortDir = signal<'asc' | 'desc'>('desc');

  activeFilterCount = computed(() =>
    [this.appliedSearch(), this.filterRole(), this.filterStatus(), this.filterJoined(), this.filterCountry(), this.filterHeardAbout()]
      .filter(Boolean).length,
  );

  // ── Dropdown option lists (app-searchable-select) — same component the
  // rest of the admin console uses, so filters don't fall back to a native
  // OS <select> list that looks out of place next to everything else.
  readonly roleFilterOptions: SelectOption[] = [
    { value: '',            label: 'admin.userManagement.label.allRoles' },
    { value: 'SUPER_ADMIN', label: 'admin.userManagement.label.superAdmin' },
    { value: 'ADMIN',       label: 'admin.userManagement.label.admin' },
    { value: 'USER',        label: 'admin.userManagement.label.user' },
  ];
  readonly statusFilterOptions: SelectOption[] = [
    { value: '',        label: 'admin.userManagement.label.allStatus' },
    { value: 'active',  label: 'admin.userManagement.label.active' },
    { value: 'blocked', label: 'admin.userManagement.label.blocked' },
    { value: 'deactivated', label: 'admin.userStatus.deactivated' },
    { value: 'trusted', label: 'admin.userManagement.label.trusted' },
  ];
  readonly joinedFilterOptions: SelectOption[] = [
    { value: '',     label: 'admin.userManagement.label.allTime' },
    { value: 'today', label: 'admin.userManagement.label.today' },
    { value: '7d',    label: 'admin.userManagement.label.last7Days' },
    { value: '30d',   label: 'admin.userManagement.label.last30Days' },
    { value: '90d',   label: 'admin.userManagement.label.last3Months' },
  ];
  readonly heardAboutFilterOptions: SelectOption[] = [
    { value: '', label: 'admin.userManagement.allHeardAbout' },
    ...HEARD_ABOUT_OPTIONS.map((o) => ({ value: o.value, label: o.labelKey })),
  ];
  readonly pageSizeOptions: SelectOption[] = [
    { value: 20,  label: '20' },
    { value: 50,  label: '50' },
    { value: 100, label: '100' },
  ];

  filterCountryOptions: SelectOption[] = [];

  // Active filter chips for display
  activeFilterChips = computed<{ key: string; label: string; value: any }[]>(() => {
    // Recompute these labels when the reader switches language.
    this.language.currentLang();
    const chips: { key: string; label: string; value: any }[] = [];
    if (this.appliedSearch()) chips.push({ key: 'search', label: this.translate.instant('filters.search', { value: this.appliedSearch() }), value: this.appliedSearch() });
    if (this.filterRole()) chips.push({ key: 'role', label: this.translate.instant(enumLabelKey('role', this.filterRole())), value: this.filterRole() });
    if (this.filterStatus()) chips.push({ key: 'status', label: this.translate.instant(enumLabelKey('activeStatus', this.filterStatus())), value: this.filterStatus() });
    if (this.filterJoined()) chips.push({ key: 'joined', label: this.translate.instant('filters.joinedLast', { period: this.filterJoined() }), value: this.filterJoined() });
    if (this.filterCountry()) chips.push({ key: 'country', label: this.filterCountry(), value: this.filterCountry() });
    if (this.filterHeardAbout()) chips.push({ key: 'heardAbout', label: this.translate.instant(heardAboutLabelKey(this.filterHeardAbout()) ?? this.filterHeardAbout()), value: this.filterHeardAbout() });
    return chips;
  });

  // ── View mode (table / grid) ────────────────────────────────────────────
  viewMode = signal<'table' | 'grid'>('table');
  setViewMode(mode: 'table' | 'grid'): void {
    this.viewMode.set(mode);
    sessionStorage.setItem(VIEW_STORAGE_KEY, mode);
  }

  // ── Panel visibility (add-user + detail drawers only) ─────────────────────
  showAddDrawer        = signal(false);
  showDetailDrawer     = signal(false);
  detailUserId         = signal<string | null>(null);

  // ── Row action state ─────────────────────────────────────────────────────
  actionWorkingId = signal<string | null>(null);

  // ── Confirmation popup (block/unblock, trust/untrust, delete) ──────────────
  confirmAction = signal<{ type: ConfirmActionType; user: User } | null>(null);

  // ── Export ────────────────────────────────────────────────────────────────
  exportMenuOpen  = signal(false);
  exporting       = signal(false);

  // ── Dropdown per row ──────────────────────────────────────────────────────
  openDropdownId = signal<string | null>(null);

  ngOnInit(): void {
    this.restoreSavedViewMode();
    this.loadUsers();
    this.loadCountries();

    // Deep-link support — e.g. "View Record" from the Audit Log page opens
    // this user's detail drawer directly via /admin/user-management?userId=…
    const userId = this.route.snapshot.queryParamMap.get('userId');
    if (userId) this.viewUser(userId);
  }

  /** Resume the last selected table/grid view across navigations. Absent a
   * saved choice, mobile visitors start on the card grid instead of the
   * wide table (which only makes sense with the extra width a sidebar
   * layout has) — desktop still defaults to 'table' as before. */
  private restoreSavedViewMode(): void {
    const saved = sessionStorage.getItem(VIEW_STORAGE_KEY);
    if (saved === 'table' || saved === 'grid') {
      this.viewMode.set(saved);
    } else if (this.layoutService.isMobile()) {
      this.viewMode.set('grid');
    }
  }

  loadCountries(): void {
    this.authService.getCountries().subscribe({
      next: (res) => {
        this.filterCountryOptions = res.data.map((c: Country) => ({ value: c.name, label: c.name }));
      },
    });
  }

  // ── API ───────────────────────────────────────────────────────────────────
  loadUsers(): void {
    this.loading.set(true);
    const params: UserFilterParams = {
      page:    this.currentPage(),
      limit:   this.pageSize(),
      search:  this.appliedSearch() || undefined,
      role:    this.filterRole()   || undefined,
      status:  this.filterStatus() || undefined,
      joined:  this.filterJoined() || undefined,
      country: this.filterCountry() || undefined,
      heardAbout: this.filterHeardAbout() || undefined,
      sortBy:  this.sortBy(),
      sortDir: this.sortDir(),
    };
    this.userService.getUsers(params).subscribe({
      next: (res: UserListResponse) => {
        this.users.set(res.data);
        this.total.set(res.total);
        this.totalPages.set(res.totalPages);
        this.stats.set(res.stats);
        this.loading.set(false);
        this.pageReady.set(true);
      },
      error: () => {
        this.toast.error('admin.userManagement.toast.failedLoadUsers');
        this.loading.set(false);
        this.pageReady.set(true);
      },
    });
  }

  // ── Filter actions ────────────────────────────────────────────────────────
  applyFilters(): void {
    this.appliedSearch.set(this.searchInput());
    this.currentPage.set(1);
    this.loadUsers();
  }

  onSearchKeydown(e: KeyboardEvent): void {
    if (e.key === 'Enter') this.applyFilters();
  }

  onFilterChange(): void {
    this.currentPage.set(1);
    this.loadUsers();
  }

  // ── app-searchable-select handlers (typed value coercion) ──────────────────
  setRoleFilter(v: string | number): void {
    this.filterRole.set(v as 'ADMIN' | 'USER' | 'SUPER_ADMIN' | '');
    this.onFilterChange();
  }

  setStatusFilter(v: string | number): void {
    this.filterStatus.set(v as 'active' | 'blocked' | 'deactivated' | 'trusted' | '');
    this.onFilterChange();
  }

  setJoinedFilter(v: string | number): void {
    this.filterJoined.set(v as 'today' | '7d' | '30d' | '90d' | '');
    this.onFilterChange();
  }

  setCountryFilter(v: string | number): void {
    this.filterCountry.set(v as string);
    this.onFilterChange();
  }

  setHeardAboutFilter(v: string | number): void {
    this.filterHeardAbout.set(v as string);
    this.onFilterChange();
  }

  heardAboutKey(code: string | null | undefined): string | null {
    return heardAboutLabelKey(code);
  }

  // Clicking a sortable column header: same field toggles asc/desc,
  // a different field starts at desc — matches app-sort-bar's behavior.
  toggleSort(field: 'name' | 'email' | 'joined' | 'role'): void {
    if (this.sortBy() === field) {
      this.sortDir.set(this.sortDir() === 'asc' ? 'desc' : 'asc');
    } else {
      this.sortBy.set(field);
      this.sortDir.set('desc');
    }
    this.currentPage.set(1);
    this.loadUsers();
  }

  clearFilters(): void {
    this.searchInput.set('');
    this.appliedSearch.set('');
    this.filterRole.set('');
    this.filterStatus.set('');
    this.filterJoined.set('');
    this.filterCountry.set('');
    this.filterHeardAbout.set('');
    this.currentPage.set(1);
    this.loadUsers();
  }

  removeFilter(filterKey: string): void {
    switch (filterKey) {
      case 'search':
        this.searchInput.set('');
        this.appliedSearch.set('');
        break;
      case 'role':
        this.filterRole.set('');
        break;
      case 'status':
        this.filterStatus.set('');
        break;
      case 'joined':
        this.filterJoined.set('');
        break;
      case 'country':
        this.filterCountry.set('');
        break;
      case 'heardAbout':
        this.filterHeardAbout.set('');
        break;
    }
    this.currentPage.set(1);
    this.loadUsers();
  }

  setStatFilter(status: 'active' | 'blocked' | 'deactivated' | 'trusted' | ''): void {
    const current = this.filterStatus();
    this.filterStatus.set(current === status ? '' : status);
    this.onFilterChange();
  }

  // ── Pagination ────────────────────────────────────────────────────────────
  goToPage(p: number): void {
    if (p < 1 || p > this.totalPages()) return;
    this.currentPage.set(p);
    this.loadUsers();
  }

  onPageSizeChange(size: number): void {
    this.pageSize.set(size);
    this.currentPage.set(1);
    this.loadUsers();
  }

  getPages(): number[] {
    const total = this.totalPages(), cur = this.currentPage();
    const max = 5, start = Math.max(1, Math.min(cur - 2, total - max + 1));
    return Array.from({ length: Math.min(max, total) }, (_, i) => start + i);
  }

  showingFrom(): number { return (this.currentPage() - 1) * this.pageSize() + 1; }
  showingTo():   number { return Math.min(this.currentPage() * this.pageSize(), this.total()); }

  // ── Single-row actions ─────────────────────────────────────────────────────
  toggleRowDropdown(id: string, e: Event): void {
    e.stopPropagation();
    this.openDropdownId.set(this.openDropdownId() === id ? null : id);
  }

  closeDropdowns(): void {
    this.openDropdownId.set(null);
    this.exportMenuOpen.set(false);
  }

  viewUser(id: string): void {
    this.detailUserId.set(id);
    this.showDetailDrawer.set(true);
    this.closeDropdowns();
  }

  editUser(id: string): void {
    this.detailUserId.set(id);
    this.showDetailDrawer.set(true);
    this.closeDropdowns();
  }

  // ── Confirmation popup ───────────────────────────────────────────────────
  requestBlockToggle(user: User): void {
    // Block and unblock follow the same tier rules as the backend: only a
    // super admin can act on an admin, and nobody on a super admin.
    if (!this.canActOnUser(user)) return;
    this.confirmAction.set({ type: user.isBlocked ? 'unblock' : 'block', user });
  }

  requestTrustToggle(user: User): void {
    if (!this.canTrust(user)) return;
    this.confirmAction.set({ type: user.isTrusted ? 'untrust' : 'trust', user });
  }

  requestDelete(user: User): void {
    if (!this.canActOnUser(user)) return;
    this.confirmAction.set({ type: 'delete', user });
  }

  cancelConfirm(): void {
    this.confirmAction.set(null);
  }

  confirmActionExecute(): void {
    const ca = this.confirmAction();
    if (!ca) return;
    this.confirmAction.set(null);
    if (ca.type === 'block' || ca.type === 'unblock') this.toggleBlock(ca.user);
    else if (ca.type === 'trust' || ca.type === 'untrust') this.toggleTrust(ca.user);
    else this.deleteUser(ca.user);
  }

  confirmTitle(type: ConfirmActionType): string {
    const map: Record<ConfirmActionType, string> = {
      block: 'Block User', unblock: 'Unblock User',
      trust: 'Mark as Trusted', untrust: 'Remove Trust',
      delete: 'Delete User',
    };
    return map[type];
  }

  confirmIcon(type: ConfirmActionType): string {
    const map: Record<ConfirmActionType, string> = {
      block: 'bi-lock-fill', unblock: 'bi-unlock-fill',
      trust: 'bi-star-fill', untrust: 'bi-star',
      delete: 'bi-trash3-fill',
    };
    return map[type];
  }

  toggleBlock(user: User): void {
    this.actionWorkingId.set(user.id);
    const obs = user.isBlocked
      ? this.userService.unblockUser(user.id)
      : this.userService.blockUser(user.id);
    obs.subscribe({
      next: () => {
        this.users.update((list) =>
          list.map((u) => u.id === user.id ? { ...u, isBlocked: !user.isBlocked } : u),
        );
        this.toast.success(user.isBlocked ? 'User unblocked' : 'User blocked');
        this.actionWorkingId.set(null);
        this.closeDropdowns();
      },
      error: () => { this.toast.error('admin.userManagement.toast.actionFailed'); this.actionWorkingId.set(null); },
    });
  }

  toggleTrust(user: User): void {
    this.actionWorkingId.set(user.id);
    const obs = user.isTrusted
      ? this.userService.untrustUser(user.id)
      : this.userService.trustUser(user.id);
    obs.subscribe({
      next: () => {
        this.users.update((list) =>
          list.map((u) => u.id === user.id ? { ...u, isTrusted: !user.isTrusted } : u),
        );
        this.toast.success(user.isTrusted ? 'Trust removed' : 'User trusted');
        this.actionWorkingId.set(null);
        this.closeDropdowns();
      },
      error: () => { this.toast.error('admin.userManagement.toast.actionFailed'); this.actionWorkingId.set(null); },
    });
  }

  deleteUser(user: User): void {
    this.actionWorkingId.set(user.id);
    this.userService.softDeleteUser(user.id).subscribe({
      next: () => {
        this.users.update((list) => list.filter((u) => u.id !== user.id));
        this.total.update((t) => t - 1);
        this.toast.success('admin.userManagement.toast.userDeactivated');
        this.actionWorkingId.set(null);
        this.closeDropdowns();
      },
      error: () => { this.toast.error('admin.userManagement.toast.failedDeleteUser'); this.actionWorkingId.set(null); },
    });
  }

  // ── Panel handlers ────────────────────────────────────────────────────────
  onUserCreated(): void {
    this.showAddDrawer.set(false);
    this.loadUsers();
    this.toast.success('admin.userManagement.toast.userCreatedSuccessfully');
  }

  onUserUpdated(updated: User): void {
    this.users.update((list) => list.map((u) => u.id === updated.id ? updated : u));
    // A changed photo deserves a fresh load attempt.
    this.avatarFailed.update((s) => { const n = new Set(s); n.delete(updated.id); return n; });
  }

  // ── Export ────────────────────────────────────────────────────────────────
  toggleExportMenu(e: Event): void {
    e.stopPropagation();
    this.exportMenuOpen.update((v) => !v);
  }

  // Export is Super Admin only and produced by the server, which audits it
  // (USER_DATA_EXPORTED). Excel is the same server CSV rendered as a table.
  exportCSV(): void {
    this.runExport((csv) => downloadText(csv, 'users.csv', 'text/csv;charset=utf-8'));
  }

  exportExcel(): void {
    this.runExport((csv) => downloadText(csvRowsToExcelHtml(parseCsv(csv)), 'users.xls', 'application/vnd.ms-excel'));
  }

  private runExport(save: (csv: string) => void): void {
    this.exportMenuOpen.set(false);
    this.exporting.set(true);
    this.userService.exportUsersCsv().subscribe({
      next: (csv) => {
        save(csv);
        const count = Math.max(0, parseCsv(csv).length - 1);
        this.toast.success(this.translate.instant('admin.userManagement.toast.exported', { count }));
        this.exporting.set(false);
      },
      error: () => { this.toast.error('admin.userManagement.toast.exportFailed'); this.exporting.set(false); },
    });
  }

  // ── Helpers ───────────────────────────────────────────────────────────────
  getInitials(user: User): string {
    return (user.displayName ?? user.userName ?? '?').charAt(0).toUpperCase();
  }

  // Two-letter initials for the grid card view (matches Communities page style)
  getGridInitials(user: User): string {
    const name = (user.displayName ?? user.userName ?? '?').trim();
    const parts = name.split(/\s+/).slice(0, 2);
    const initials = parts.map((p) => p.charAt(0).toUpperCase()).join('');
    return initials || '?';
  }

  // Deterministic name-hash gradient — same palette/approach as the
  // Communities list page, so avatars carry the same visual energy.
  private static readonly AVATAR_GRADIENTS = [
    'linear-gradient(135deg, #F59E0B 0%, #D97706 100%)',
    'linear-gradient(135deg, #1C1917 0%, #44403C 100%)',
    'linear-gradient(135deg, #0EA5E9 0%, #0284C7 100%)',
    'linear-gradient(135deg, #16A34A 0%, #15803D 100%)',
    'linear-gradient(135deg, #7C3AED 0%, #6D28D9 100%)',
    'linear-gradient(135deg, #DC2626 0%, #B91C1C 100%)',
    'linear-gradient(135deg, #D97706 0%, #B45309 100%)',
    'linear-gradient(135deg, #0D9488 0%, #0F766E 100%)',
  ];

  /** Users whose photo failed to load (e.g. the file was removed) — they fall back to the initials avatar instead of a broken image. */
  avatarFailed = signal<ReadonlySet<string>>(new Set());

  onAvatarError(userId: string): void {
    this.avatarFailed.update((s) => new Set(s).add(userId));
  }

  getAvatarGradient(user: User): string {
    const name = user.displayName ?? user.userName ?? '?';
    let hash = 0;
    for (let i = 0; i < name.length; i++) {
      hash = (hash * 31 + name.charCodeAt(i)) & 0xffff;
    }
    return UserManagementComponent.AVATAR_GRADIENTS[hash % UserManagementComponent.AVATAR_GRADIENTS.length];
  }

  /** Deactivated (is_active=false) wins over Blocked: deactivation sets both flags. */
  getStatusLabel(user: User): string {
    if (!user.isActive) return this.translate.instant('admin.userStatus.deactivated');
    if (user.isBlocked) return this.translate.instant('admin.userStatus.blocked');
    return this.translate.instant('admin.userStatus.active');
  }

  /** Trusted is a member badge; staff accounts can't be trusted (backend refuses too). */
  canTrust(user: User): boolean {
    return !isAdminRole(user.role);
  }

  /** User data export is Super Admin only (GET /users/export). */
  canExport(): boolean {
    return isSuperAdmin(this.authService.currentUser()?.role);
  }

  /**
   * Mirrors the backend's role-tier rules in users.service.ts (block/delete/
   * reset-password): nobody acts on a super admin from this list; an admin
   * target can only be acted on by a super admin; a plain user is always
   * fair game. Gates the Block/Delete icon buttons in both the table and
   * card views.
   */
  canActOnUser(user: User): boolean {
    if (user.role === 'SUPER_ADMIN') return false;
    if (user.role === 'ADMIN') return this.authService.currentUser()?.role === 'SUPER_ADMIN';
    return true;
  }

}

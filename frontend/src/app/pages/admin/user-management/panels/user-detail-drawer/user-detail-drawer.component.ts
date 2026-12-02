import { Component, Input, Output, EventEmitter, OnInit, HostListener, inject, signal, computed, effect } from '@angular/core';
import { CommonModule, DatePipe } from '@angular/common';
import { FormsModule } from '@angular/forms';
import { finalize } from 'rxjs/operators';
import { UserService } from '../../../../../core/services/user.service';
import { AuthService } from '../../../../../core/services/auth.service';
import { ToastService } from '../../../../../core/services/toast.service';
import { UserDetail, User, AuditLog, AuditLogResponse } from '../../../../../core/models';
import { toProfileCompletionView, ProfileCompletionView } from '../../../../../shared/utils/profile-completion';
import { ImageUrlPipe } from '../../../../../shared/pipes/image-url.pipe';
import { TranslatePipe, TranslateService } from '@ngx-translate/core';
import { EnumLabelPipe } from '../../../../../shared/pipes/enum-label.pipe';
import { ScrollLockDirective } from '../../../../../shared/directives/scroll-lock.directive';
import { LanguageService } from '../../../../../core/services/language.service';
import { TranslationService } from '../../../../../core/services/translation.service';
import { InlineSpinnerComponent } from '../../../../../shared/components/inline-spinner/inline-spinner.component';
import { isAdminRole } from '../../../../../shared/utils/roles';
import { heardAboutLabelKey } from '../../../../../shared/constants/heard-about';

type DrawerTab = 'overview' | 'activity' | 'actions';
/** Actions that change access get an inline "are you sure?" step first. */
type ConfirmAction = 'block' | 'deactivate' | 'role';

const DRAWER_TABS: DrawerTab[] = ['overview', 'activity', 'actions'];

// Same mapping as the (now-retired) global activity-log-drawer, so a user's
// per-account log reads with the same color/icon language elsewhere in the app.
const ACTION_COLORS: Record<string, string> = {
  USER_CREATED: '#22c55e', USER_DELETED: '#ef4444', USER_BLOCKED: '#f59e0b',
  USER_UNBLOCKED: '#22c55e', ROLE_CHANGED: '#6366f1', PASSWORD_RESET: '#0ea5e9',
  PROFILE_UPDATE: '#8b5cf6', TRUST_GRANTED: '#f59e0b', TRUST_REVOKED: '#94a3b8',
};
const ACTION_ICONS: Record<string, string> = {
  USER_CREATED: 'bi-person-plus-fill', USER_DELETED: 'bi-trash-fill',
  USER_BLOCKED: 'bi-lock-fill', USER_UNBLOCKED: 'bi-unlock-fill',
  ROLE_CHANGED: 'bi-person-gear', PASSWORD_RESET: 'bi-key-fill',
  PROFILE_UPDATE: 'bi-pencil-fill', TRUST_GRANTED: 'bi-shield-fill-check',
  TRUST_REVOKED: 'bi-shield-x',
};

@Component({
  selector: 'app-user-detail-drawer',
  standalone: true,
  imports: [CommonModule, DatePipe, FormsModule, ImageUrlPipe, TranslatePipe, EnumLabelPipe, ScrollLockDirective, InlineSpinnerComponent],
  templateUrl: './user-detail-drawer.component.html',
  styleUrls: ['./user-detail-drawer.component.scss'],
})
export class UserDetailDrawerComponent implements OnInit {
  private translate = inject(TranslateService);
  readonly heardAboutKey = heardAboutLabelKey;
  @Input({ required: true }) userId!: string;
  @Output() close       = new EventEmitter<void>();
  @Output() userUpdated = new EventEmitter<User>();
  @Output() userDeleted = new EventEmitter<void>();

  private userService = inject(UserService);
  private authService = inject(AuthService);
  private toast       = inject(ToastService);
  language = inject(LanguageService);
  private translationService = inject(TranslationService);

  readonly tabs = DRAWER_TABS;

  isTranslatingBio = signal(false);
  private translatedBio = signal<string | null>(null);

  constructor() {
    effect(() => {
      const version = this.language.languageVersion();
      const isTamil = this.language.isTamil();
      const bio = this.user()?.bio;
      if (!isTamil || !bio) {
        this.translatedBio.set(null);
        return;
      }
      this.isTranslatingBio.set(true);
      this.translationService.translateFields({ bio }, 'ta')
        .pipe(finalize(() => this.isTranslatingBio.set(false)))
        .subscribe((translated) => {
          if (this.language.languageVersion() !== version) return;
          this.translatedBio.set(translated['bio'] ?? bio);
        });
    });
  }

  displayBio(): string | undefined {
    return this.translatedBio() ?? this.user()?.bio ?? undefined;
  }

  user      = signal<UserDetail | null>(null);
  loading   = signal(true);
  loadError = signal(false);
  activeTab = signal<DrawerTab>('overview');
  working   = signal<string | null>(null);

  /**
   * Mirrors the backend's role-tier rules in users.service.ts: nobody acts on
   * a super admin via this UI; an admin target can only be acted on by a
   * super admin; a plain user target is always fair game.
   */
  canActOnTarget = computed(() => {
    const targetRole = this.user()?.role;
    if (targetRole === 'SUPER_ADMIN') return false;
    if (targetRole === 'ADMIN') return this.authService.currentUser()?.role === 'SUPER_ADMIN';
    return true;
  });

  /** Staff (Admin / Super Admin) accounts: shown with their permissions, not the member checklist. */
  isStaff = computed(() => isAdminRole(this.user()?.role));

  /** What this staff account can do — same rules as the Roles & permissions table. */
  staffPermissionKeys = computed(() => {
    const base = [
      'admin.permissions.label.accessAdminPanel',
      'admin.permissions.label.manageUsers',
      'admin.permissions.label.moderateContent',
      'admin.permissions.label.viewReports',
      'admin.permissions.label.viewAnalytics',
    ];
    return this.user()?.role === 'SUPER_ADMIN'
      ? [...base, 'admin.permissions.label.manageAdmins', 'admin.permissions.label.viewAuditLog', 'admin.permissions.label.exportUserData']
      : base;
  });

  /** Only a super admin may promote/demote, and a super admin is never a valid target. */
  canChangeRole = computed(() =>
    this.authService.currentUser()?.role === 'SUPER_ADMIN' && this.user()?.role !== 'SUPER_ADMIN',
  );

  /** Posts / comments / communities — returned by the API, shown as a stat strip. */
  stats = computed(() => {
    const a = this.user()?.activity;
    return [
      { key: 'posts',       icon: 'bi-file-earmark-text', value: a?.posts ?? 0 },
      { key: 'comments',    icon: 'bi-chat-dots',         value: a?.comments ?? 0 },
      { key: 'communities', icon: 'bi-people',            value: a?.communities ?? 0 },
    ];
  });

  // ── Profile completion breakdown ─────────────────────────────
  // The percentage is derived server-side from exactly these fields (the same
  // list as the user's own Profile checklist), each worth an equal share.
  completionItems(): ProfileCompletionView[] {
    return toProfileCompletionView(this.user()?.profileCompletionBreakdown);
  }

  completionDoneCount(): number {
    return this.completionItems().filter((i) => i.complete).length;
  }

  /** Open by default only when something is missing — a 100% profile has nothing to explain. */
  showCompletionBreakdown = signal(true);

  // ── Actions ──────────────────────────────────────────────────
  confirming   = signal<ConfirmAction | null>(null);
  newPassword  = signal('');
  showResetPw  = signal(false);
  showPassword = signal(false);

  // Per-user activity log
  auditLogs       = signal<AuditLog[]>([]);
  auditLoading    = signal(false);
  auditLoaded     = false;
  auditTotal      = signal(0);
  auditTotalPages = signal(1);
  auditPage       = signal(1);

  ngOnInit(): void { this.loadUser(); }

  // ── Keyboard ─────────────────────────────────────────────────
  /** Escape backs out one step at a time: open confirmation → password form → drawer. */
  @HostListener('document:keydown.escape', ['$event'])
  onEscape(event: KeyboardEvent): void {
    event.preventDefault();
    if (this.confirming()) { this.confirming.set(null); return; }
    if (this.showResetPw() && !this.working()) { this.cancelResetPassword(); return; }
    this.close.emit();
  }

  /** Arrow keys move between tabs (WAI-ARIA tabs pattern). */
  onTabKeydown(event: KeyboardEvent, index: number): void {
    let next = index;
    if (event.key === 'ArrowRight') next = (index + 1) % this.tabs.length;
    else if (event.key === 'ArrowLeft') next = (index - 1 + this.tabs.length) % this.tabs.length;
    else if (event.key === 'Home') next = 0;
    else if (event.key === 'End') next = this.tabs.length - 1;
    else return;
    event.preventDefault();
    this.selectTab(this.tabs[next]);
    setTimeout(() => document.getElementById(`ud-tab-${this.tabs[next]}`)?.focus());
  }

  tabIcon(tab: DrawerTab): string {
    return tab === 'overview' ? 'bi-person-lines-fill' : tab === 'activity' ? 'bi-clock-history' : 'bi-sliders';
  }

  tabLabel(tab: DrawerTab): string {
    return tab === 'overview' ? 'admin.userDetail.overview' : tab === 'activity' ? 'admin.userDetail.activityLog' : 'common.actions';
  }

  selectTab(tab: DrawerTab): void {
    this.activeTab.set(tab);
    this.confirming.set(null);
    if (tab === 'activity' && !this.auditLoaded) this.loadAuditLog();
  }

  // ── Data ─────────────────────────────────────────────────────
  loadUser(): void {
    this.loading.set(true);
    this.loadError.set(false);
    this.userService.getUserById(this.userId).subscribe({
      next: (u) => {
        this.user.set(u);
        this.showCompletionBreakdown.set((u.profileCompletion ?? 0) < 100);
        this.loading.set(false);
        setTimeout(() => document.querySelector<HTMLElement>('.ud-drawer .ud-close')?.focus());
      },
      error: () => {
        this.toast.error('admin.userDetail.toast.failedLoadUser');
        this.loadError.set(true);
        this.loading.set(false);
      },
    });
  }

  loadAuditLog(): void {
    this.auditLoading.set(true);
    this.auditLoaded = true;
    this.userService.getAuditLogs({ page: this.auditPage(), limit: 15, userId: this.userId }).subscribe({
      next: (res: AuditLogResponse) => {
        this.auditLogs.set(res.data);
        this.auditTotal.set(res.total);
        this.auditTotalPages.set(res.totalPages);
        this.auditLoading.set(false);
      },
      error: () => { this.auditLoading.set(false); },
    });
  }

  goToAuditPage(p: number): void {
    if (p < 1 || p > this.auditTotalPages()) return;
    this.auditPage.set(p);
    this.loadAuditLog();
  }

  getActionColor(action: string): string { return ACTION_COLORS[action] ?? '#94a3b8'; }
  getActionIcon(action: string):  string { return ACTION_ICONS[action]  ?? 'bi-activity'; }

  formatAction(action: string): string {
    return action.replace(/_/g, ' ').toLowerCase().replace(/\b\w/g, (c) => c.toUpperCase());
  }

  getAuditDesc(log: AuditLog): string {
    const m = log.metadata as any;
    if (!m) return '';
    if (m.from && m.to) return this.translate.instant('audit.meta.roleChangeLong', { from: m.from, to: m.to });
    if (m.role)         return this.translate.instant('audit.meta.createdAs', { role: m.role });
    return '';
  }

  // ── Display helpers ──────────────────────────────────────────
  /** "3 hours ago" / "3 மணிநேரம் முன்பு" — exact date/time stays in the title attribute. */
  relativeTime(iso: string | null | undefined): string {
    if (!iso) return '';
    const diffSec = Math.round((new Date(iso).getTime() - Date.now()) / 1000);
    const abs = Math.abs(diffSec);
    const rtf = new Intl.RelativeTimeFormat(this.language.isTamil() ? 'ta' : 'en', { numeric: 'auto' });
    if (abs < 60)        return rtf.format(Math.round(diffSec), 'second');
    if (abs < 3600)      return rtf.format(Math.round(diffSec / 60), 'minute');
    if (abs < 86400)     return rtf.format(Math.round(diffSec / 3600), 'hour');
    if (abs < 2592000)   return rtf.format(Math.round(diffSec / 86400), 'day');
    if (abs < 31536000)  return rtf.format(Math.round(diffSec / 2592000), 'month');
    return rtf.format(Math.round(diffSec / 31536000), 'year');
  }

  /** Recently active = within the last 15 minutes (middleware refreshes every ~5). */
  isOnline(u: UserDetail): boolean {
    return !!u.lastActiveAt && Date.now() - new Date(u.lastActiveAt).getTime() < 15 * 60 * 1000;
  }

  copy(value: string | null | undefined, labelKey: string): void {
    if (!value) return;
    const label = this.translate.instant(labelKey);
    navigator.clipboard.writeText(value)
      .then(() => this.toast.success(this.translate.instant('admin.userDetail.toast.copied', { label })))
      .catch(() => this.toast.error(this.translate.instant('admin.userDetail.toast.copyFailed', { label })));
  }

  getInitials(u: UserDetail): string {
    return (u.displayName ?? u.userName ?? '?').charAt(0).toUpperCase();
  }

  /** Deactivated wins over Blocked: deactivation sets both flags. */
  getStatusLabel(u: UserDetail): string {
    if (!u.isActive) return this.translate.instant('admin.userStatus.deactivated');
    if (u.isBlocked) return this.translate.instant('admin.userStatus.blocked');
    return this.translate.instant('admin.userStatus.active');
  }

  // ── Actions ──────────────────────────────────────────────────
  toggleTrust(): void {
    const u = this.user();
    if (!u) return;
    this.working.set('trust');
    const obs = u.isTrusted ? this.userService.untrustUser(u.id) : this.userService.trustUser(u.id);
    obs.subscribe({
      next: () => {
        const updated = { ...u, isTrusted: !u.isTrusted };
        this.user.set(updated as UserDetail);
        this.userUpdated.emit(updated as User);
        this.toast.success(u.isTrusted ? 'admin.userDetail.toast.trustRemoved' : 'admin.userDetail.toast.userTrusted');
        this.working.set(null);
      },
      error: () => { this.toast.error('admin.userDetail.toast.actionFailed'); this.working.set(null); },
    });
  }

  requestRoleChange(): void {
    if (!this.canChangeRole()) return;
    this.confirming.set('role');
  }

  changeRole(): void {
    const u = this.user();
    if (!u || !this.canChangeRole()) return;
    this.confirming.set(null);
    const nextRole: 'USER' | 'ADMIN' = u.role === 'ADMIN' ? 'USER' : 'ADMIN';
    this.working.set('role');
    this.userService.changeUserRole(u.id, nextRole).subscribe({
      next: () => {
        const updated = { ...u, role: nextRole, roleLevel: nextRole === 'ADMIN' ? 100 : 1 };
        this.user.set(updated as UserDetail);
        this.userUpdated.emit(updated as User);
        this.toast.success(nextRole === 'ADMIN' ? 'admin.userDetail.toast.userPromoted' : 'admin.userDetail.toast.userDemoted');
        this.working.set(null);
      },
      error: () => { this.toast.error('admin.userDetail.toast.actionFailed'); this.working.set(null); },
    });
  }

  /** Unblocking restores access, so it's immediate; blocking asks first. */
  requestBlockToggle(): void {
    const u = this.user();
    if (!u) return;
    if (u.isBlocked) this.toggleBlock();
    else this.confirming.set('block');
  }

  toggleBlock(): void {
    const u = this.user();
    if (!u) return;
    this.confirming.set(null);
    this.working.set('block');
    const obs = u.isBlocked ? this.userService.unblockUser(u.id) : this.userService.blockUser(u.id);
    obs.subscribe({
      next: () => {
        const updated = { ...u, isBlocked: !u.isBlocked };
        this.user.set(updated as UserDetail);
        this.userUpdated.emit(updated as User);
        this.toast.success(u.isBlocked ? 'admin.userDetail.toast.userUnblocked' : 'admin.userDetail.toast.userBlocked');
        this.working.set(null);
      },
      error: () => { this.toast.error('admin.userDetail.toast.actionFailed'); this.working.set(null); },
    });
  }

  openResetPassword(): void {
    this.showResetPw.set(true);
    this.showPassword.set(false);
    this.newPassword.set('');
    setTimeout(() => document.getElementById('udNewPassword')?.focus());
  }

  cancelResetPassword(): void {
    this.showResetPw.set(false);
    this.newPassword.set('');
    this.showPassword.set(false);
  }

  /** 14 characters from an unambiguous alphabet (no 0/O, 1/l/I), crypto-random. */
  generatePassword(): void {
    const alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnpqrstuvwxyz23456789!@#$%&*?';
    const bytes = new Uint32Array(14);
    crypto.getRandomValues(bytes);
    this.newPassword.set(Array.from(bytes, (b) => alphabet[b % alphabet.length]).join(''));
    this.showPassword.set(true);
  }

  resetPassword(): void {
    const pw = this.newPassword().trim();
    if (!pw || pw.length < 8) { this.toast.error('admin.userDetail.toast.passwordMustLeast8Characters'); return; }
    const u = this.user();
    if (!u || this.working()) return;
    this.working.set('reset');
    this.userService.adminResetPassword(u.id, pw).subscribe({
      next: () => {
        this.toast.success('admin.userDetail.toast.passwordResetSuccessfully');
        this.cancelResetPassword();
        this.working.set(null);
      },
      error: () => { this.toast.error('admin.userDetail.toast.failedResetPassword'); this.working.set(null); },
    });
  }

  deleteUser(): void {
    const u = this.user();
    if (!u) return;
    this.confirming.set(null);
    this.working.set('delete');
    this.userService.softDeleteUser(u.id).subscribe({
      next: () => { this.toast.success('admin.userDetail.toast.userDeactivated'); this.userDeleted.emit(); this.close.emit(); },
      error: () => { this.toast.error('admin.userDetail.toast.failedDeleteUser'); this.working.set(null); },
    });
  }
}

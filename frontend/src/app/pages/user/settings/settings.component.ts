import { Component, computed, inject, signal } from '@angular/core';
import { Router, RouterLink } from '@angular/router';
import { FormBuilder, FormGroup, FormsModule, ReactiveFormsModule, Validators } from '@angular/forms';
import { TranslatePipe } from '@ngx-translate/core';
import { finalize } from 'rxjs/operators';
import { AuthService } from '../../../core/services/auth.service';
import { NotificationService } from '../../../core/services/notification.service';
import { ToastService } from '../../../core/services/toast.service';
import { FeatureFlagsService } from '../../../core/services/feature-flags.service';
import { UserService } from '../../../core/services/user.service';
import { ALL_NOTIFICATION_TYPES, BlockedMember, NotificationType } from '../../../core/models';
import { notificationTypeLabel } from '../../../shared/utils/notification-display';
import { ScrollLockDirective } from '../../../shared/directives/scroll-lock.directive';
import { ProfileInfoCardComponent } from '../../../shared/components/profile-info-card/profile-info-card.component';
import { ToggleComponent } from '../../../shared/components/toggle/toggle.component';

/**
 * Your own account settings — notification prefs, chat/privacy toggles, change
 * password, blocked members, delete account. Promoted out of the profile page's
 * old "Settings" tab into its own route (`/settings`) since none of this is
 * profile *content* — it always operates on the signed-in account, never a
 * `:userId` from the URL.
 */
@Component({
  selector: 'app-settings',
  standalone: true,
  imports: [
    ReactiveFormsModule, FormsModule, RouterLink, TranslatePipe,
    ScrollLockDirective, ProfileInfoCardComponent, ToggleComponent,
  ],
  templateUrl: './settings.component.html',
  styleUrls: ['./settings.component.scss'],
})
export class SettingsComponent {
  protected auth = inject(AuthService);
  private users = inject(UserService);
  protected flags = inject(FeatureFlagsService);
  private notificationService = inject(NotificationService);
  private toast = inject(ToastService);
  private router = inject(Router);
  private fb = inject(FormBuilder);

  readonly allNotificationTypes = ALL_NOTIFICATION_TYPES;

  preferencesLoading = signal(true);
  mutedTypes = signal<Set<NotificationType>>(new Set());
  emailDigestEnabled = signal(false);
  blockedMembers = signal<BlockedMember[]>([]);
  deleteConfirmText = signal('');
  deletingAccount = signal(false);
  showPasswordSection = signal(false);
  changingPassword = signal(false);

  selfChatAllowed = computed(() => this.auth.currentUser()?.chatAllowed !== false);
  selfShowPresence = computed(() => this.auth.currentUser()?.showPresence !== false);
  selfPrivateAccount = computed(() => !!this.auth.currentUser()?.isPrivate);

  passwordForm: FormGroup;

  constructor() {
    this.passwordForm = this.fb.group({
      currentPassword: ['', Validators.required],
      newPassword: ['', [Validators.required, Validators.minLength(8), Validators.maxLength(64)]],
      confirmPassword: ['', Validators.required],
    });
    this.loadNotificationPreferences();
  }

  notificationTypeLabelFor(type: NotificationType): string { return notificationTypeLabel(type); }
  isNotificationTypeEnabled(type: NotificationType): boolean { return !this.mutedTypes().has(type); }

  loadNotificationPreferences(): void {
    this.loadBlockedMembers();
    this.preferencesLoading.set(true);
    this.notificationService.getPreferences().subscribe({
      next: (prefs) => {
        this.mutedTypes.set(new Set(prefs.mutedTypes));
        this.emailDigestEnabled.set(prefs.emailDigestEnabled);
        this.preferencesLoading.set(false);
      },
      error: () => this.preferencesLoading.set(false),
    });
  }

  toggleNotificationType(type: NotificationType): void {
    const next = new Set(this.mutedTypes());
    if (next.has(type)) next.delete(type);
    else next.add(type);
    this.mutedTypes.set(next);
    this.notificationService.updatePreferences({ mutedTypes: Array.from(next) }).subscribe({ error: () => {} });
  }

  toggleEmailDigest(): void {
    const next = !this.emailDigestEnabled();
    this.emailDigestEnabled.set(next);
    this.notificationService.updatePreferences({ emailDigestEnabled: next }).subscribe({ error: () => {} });
  }

  loadBlockedMembers(): void {
    this.users.getBlockedMembers().subscribe({ next: (list) => this.blockedMembers.set(list), error: () => {} });
  }

  unblockMember(member: BlockedMember): void {
    this.users.unblockMember(member.id).subscribe({
      next: () => { this.blockedMembers.update((list) => list.filter((m) => m.id !== member.id)); this.toast.success('shared.block.unblocked'); },
      error: () => this.toast.error('shared.block.failed'),
    });
  }

  deleteAccount(): void {
    if (this.deleteConfirmText() !== 'DELETE' || this.deletingAccount()) return;
    this.deletingAccount.set(true);
    this.users.deleteOwnAccount().pipe(finalize(() => this.deletingAccount.set(false))).subscribe({
      next: () => {
        this.toast.success('user.profile.deleteAccount.deleted');
        this.auth.logout();
        this.router.navigate(['/landing']);
      },
      error: () => this.toast.error('user.profile.deleteAccount.failed'),
    });
  }

  toggleSelfChatAllowed(): void {
    const prev = this.selfChatAllowed();
    const apply = (v: boolean) => {
      const u = this.auth.currentUser();
      if (u) this.auth.currentUser.set({ ...u, chatAllowed: v });
    };
    apply(!prev);
    this.users.setChatAllowed(!prev).subscribe({ error: () => { apply(prev); this.toast.error('user.profile.chatAllowed.failed'); } });
  }

  toggleSelfShowPresence(): void {
    const prev = this.selfShowPresence();
    const apply = (v: boolean) => {
      const u = this.auth.currentUser();
      if (u) this.auth.currentUser.set({ ...u, showPresence: v });
    };
    apply(!prev);
    this.users.setShowPresence(!prev).subscribe({ error: () => { apply(prev); this.toast.error('user.profile.showPresence.failed'); } });
  }

  togglePrivateAccount(): void {
    const prev = this.selfPrivateAccount();
    const apply = (v: boolean) => {
      const u = this.auth.currentUser();
      if (u) this.auth.currentUser.set({ ...u, isPrivate: v });
    };
    apply(!prev);
    this.users.setPrivateAccount(!prev).subscribe({
      error: () => { apply(prev); this.toast.error('user.profile.privateAccount.failed'); },
    });
  }

  togglePasswordSection(): void { this.showPasswordSection.update(v => !v); this.passwordForm.reset(); }

  changePassword(): void {
    if (this.passwordForm.invalid) return;
    const { currentPassword, newPassword, confirmPassword } = this.passwordForm.value;
    if (newPassword !== confirmPassword) { this.toast.error('user.profile.toast.passwordsDoNotMatch'); return; }
    this.changingPassword.set(true);
    this.users.changePassword(currentPassword, newPassword).subscribe({
      next: () => { this.toast.success('user.profile.toast.passwordChangedSuccessfully'); this.showPasswordSection.set(false); this.passwordForm.reset(); this.changingPassword.set(false); },
      error: (err) => { this.toast.errorFrom(err, 'user.profile.toast.failedChangePassword'); this.changingPassword.set(false); },
    });
  }
}

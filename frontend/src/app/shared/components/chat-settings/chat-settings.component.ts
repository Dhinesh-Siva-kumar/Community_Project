import { ChangeDetectionStrategy, Component, computed, inject, input, OnInit, output, signal } from '@angular/core';
import { FormsModule } from '@angular/forms';
import { TranslatePipe } from '@ngx-translate/core';
import { AuthService } from '../../../core/services/auth.service';
import { NotificationService } from '../../../core/services/notification.service';
import { ToastService } from '../../../core/services/toast.service';
import { UserService } from '../../../core/services/user.service';
import { BlockedMember, NotificationType } from '../../../core/models';
import { ImageUrlPipe } from '../../pipes/image-url.pipe';
import { ToggleComponent } from '../toggle/toggle.component';

const CHAT_PUSH: NotificationType = 'CHAT_MESSAGE';

/**
 * Chat settings shown inside Messages: who can message you, whether others see
 * your online / last-seen status, message notifications, message requests and
 * blocked people. Every option is the same server setting as on the account
 * Settings page (`PUT /users/chat-settings`, notification preferences,
 * `/users/blocks`), so the two pages never disagree.
 */
@Component({
  selector: 'app-chat-settings',
  standalone: true,
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [FormsModule, TranslatePipe, ImageUrlPipe, ToggleComponent],
  templateUrl: './chat-settings.component.html',
  styleUrls: ['./chat-settings.component.scss'],
})
export class ChatSettingsComponent implements OnInit {
  private auth = inject(AuthService);
  private users = inject(UserService);
  private notifications = inject(NotificationService);
  private toast = inject(ToastService);

  /** Pending message requests, for the "Message requests" row. */
  readonly requestCount = input(0);
  readonly close = output<void>();
  readonly openRequests = output<void>();

  readonly chatAllowed = computed(() => this.auth.currentUser()?.chatAllowed !== false);
  readonly showPresence = computed(() => this.auth.currentUser()?.showPresence !== false);

  readonly prefsLoading = signal(true);
  private readonly mutedTypes = signal<NotificationType[]>([]);
  readonly messageNotifications = computed(() => !this.mutedTypes().includes(CHAT_PUSH));

  readonly blockedLoading = signal(true);
  readonly blocked = signal<BlockedMember[]>([]);
  readonly unblocking = signal<string | null>(null);

  ngOnInit(): void {
    this.notifications.getPreferences().subscribe({
      next: (p) => { this.mutedTypes.set(p.mutedTypes ?? []); this.prefsLoading.set(false); },
      error: () => this.prefsLoading.set(false),
    });
    this.users.getBlockedMembers().subscribe({
      next: (list) => { this.blocked.set(list); this.blockedLoading.set(false); },
      error: () => this.blockedLoading.set(false),
    });
  }

  toggleChatAllowed(): void {
    const prev = this.chatAllowed();
    this.patchUser({ chatAllowed: !prev });
    this.users.setChatAllowed(!prev).subscribe({
      error: () => { this.patchUser({ chatAllowed: prev }); this.toast.error('user.profile.chatAllowed.failed'); },
    });
  }

  toggleShowPresence(): void {
    const prev = this.showPresence();
    this.patchUser({ showPresence: !prev });
    this.users.setShowPresence(!prev).subscribe({
      error: () => { this.patchUser({ showPresence: prev }); this.toast.error('user.profile.showPresence.failed'); },
    });
  }

  /** Mutes/unmutes chat pushes. The server stores the whole muted list, so send it in full. */
  toggleMessageNotifications(): void {
    const prev = this.mutedTypes();
    const next = prev.includes(CHAT_PUSH) ? prev.filter((t) => t !== CHAT_PUSH) : [...prev, CHAT_PUSH];
    this.mutedTypes.set(next);
    this.notifications.updatePreferences({ mutedTypes: next }).subscribe({
      error: () => { this.mutedTypes.set(prev); this.toast.error('messages.settings.saveFailed'); },
    });
  }

  unblock(member: BlockedMember): void {
    if (this.unblocking()) return;
    this.unblocking.set(member.id);
    this.users.unblockMember(member.id).subscribe({
      next: () => {
        this.blocked.update((list) => list.filter((m) => m.id !== member.id));
        this.unblocking.set(null);
        this.toast.success('shared.block.unblocked');
      },
      error: () => { this.unblocking.set(null); this.toast.error('shared.block.failed'); },
    });
  }

  initial(name: string | null | undefined): string {
    return (name || '?').trim().charAt(0).toUpperCase();
  }

  private patchUser(patch: { chatAllowed?: boolean; showPresence?: boolean }): void {
    const u = this.auth.currentUser();
    if (u) this.auth.currentUser.set({ ...u, ...patch });
  }
}

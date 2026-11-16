import { ChangeDetectionStrategy, Component, DestroyRef, OnInit, computed, inject, input, output, signal } from '@angular/core';
import { takeUntilDestroyed } from '@angular/core/rxjs-interop';
import { TranslatePipe } from '@ngx-translate/core';
import { Subject, catchError, debounceTime, distinctUntilChanged, firstValueFrom, of, switchMap } from 'rxjs';
import { ChatService } from '../../../core/services/chat.service';
import { UserService } from '../../../core/services/user.service';
import { AuthService } from '../../../core/services/auth.service';
import { ToastService } from '../../../core/services/toast.service';
import { ImageUrlPipe } from '../../pipes/image-url.pipe';

interface Recipient {
  userId: string;
  name: string;
  avatar: string | null;
  conversationId?: string;
}

/**
 * "Send in a message" section of the Share popup: recent chats plus member
 * search, each with a Send button. The reel goes out as a chat message, which
 * the conversation shows as a reel card.
 */
@Component({
  selector: 'app-send-in-chat',
  standalone: true,
  imports: [TranslatePipe, ImageUrlPipe],
  changeDetection: ChangeDetectionStrategy.OnPush,
  templateUrl: './send-in-chat.component.html',
  styleUrls: ['./send-in-chat.component.scss'],
})
export class SendInChatComponent implements OnInit {
  readonly reelId = input.required<string>();
  /** Fires after each successful send (the server counts it as a share). */
  readonly sent = output<void>();

  private chat = inject(ChatService);
  private users = inject(UserService);
  private auth = inject(AuthService);
  private toast = inject(ToastService);
  private destroyRef = inject(DestroyRef);

  query = signal('');
  loading = signal(false);
  searching = signal(false);
  private searchResults = signal<Recipient[]>([]);
  /** Per recipient (user id): sending, or already sent while this popup is open. */
  state = signal<Record<string, 'sending' | 'sent'>>({});
  private query$ = new Subject<string>();

  private recent = computed<Recipient[]>(() =>
    this.chat.conversations().map((c) => ({
      userId: c.otherUser.id,
      name: c.otherUser.displayName ?? '',
      avatar: c.otherUser.avatar,
      conversationId: c.id,
    })),
  );

  recipients = computed<Recipient[]>(() => {
    const q = this.query().trim().toLowerCase();
    if (q.length < 2) return this.recent().slice(0, 8);
    const fromChats = this.recent().filter((r) => r.name.toLowerCase().includes(q));
    const known = new Set(fromChats.map((r) => r.userId));
    return [...fromChats, ...this.searchResults().filter((r) => !known.has(r.userId))].slice(0, 12);
  });

  ngOnInit(): void {
    if (!this.chat.conversations().length) {
      this.loading.set(true);
      this.chat.listConversations().subscribe({ complete: () => this.loading.set(false), error: () => this.loading.set(false) });
    }
    this.query$.pipe(
      debounceTime(300),
      distinctUntilChanged(),
      switchMap((q) => {
        if (q.length < 2) { this.searchResults.set([]); this.searching.set(false); return of(null); }
        this.searching.set(true);
        return this.users.searchMembers(q, 1, 12).pipe(catchError(() => of(null)));
      }),
      takeUntilDestroyed(this.destroyRef),
    ).subscribe((res) => {
      this.searching.set(false);
      if (!res) return;
      const me = this.auth.currentUser()?.id;
      this.searchResults.set(res.data
        .filter((m) => m.id !== me)
        .map((m) => ({ userId: m.id, name: m.displayName || m.userName, avatar: m.avatar ?? null })));
    });
  }

  onQuery(value: string): void {
    this.query.set(value);
    this.query$.next(value.trim());
  }

  async send(r: Recipient): Promise<void> {
    if (this.state()[r.userId]) return;
    this.setState(r.userId, 'sending');
    try {
      const conversationId = r.conversationId
        ?? this.chat.conversations().find((c) => c.otherUser.id === r.userId)?.id
        ?? (await firstValueFrom(this.chat.startConversation(r.userId, 'direct'))).id;
      await this.chat.send(conversationId, '', undefined, this.reelId());
      this.setState(r.userId, 'sent');
      this.sent.emit();
    } catch {
      this.setState(r.userId, null);
      this.toast.error('shared.share.sendFailed');
    }
  }

  initial(name: string): string {
    return (name.trim()[0] ?? '?').toUpperCase();
  }

  private setState(userId: string, value: 'sending' | 'sent' | null): void {
    this.state.update((s) => {
      const next = { ...s };
      if (value) next[userId] = value; else delete next[userId];
      return next;
    });
  }
}

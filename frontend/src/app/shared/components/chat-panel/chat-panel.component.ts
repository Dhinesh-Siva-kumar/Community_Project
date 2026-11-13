import { Component, Input, OnInit, OnDestroy, OnChanges, inject, signal, effect } from '@angular/core';
import { CommonModule } from '@angular/common';
import { FormsModule } from '@angular/forms';
import { TranslatePipe } from '@ngx-translate/core';
import { ProfileLinkDirective } from '../../directives/profile-link.directive';
import { Subscription } from 'rxjs';
import { finalize } from 'rxjs/operators';
import { StudentConnectService } from '../../../core/services/student-connect.service';
import { ChatService } from '../../../core/services/chat.service';
import { AuthService } from '../../../core/services/auth.service';
import { ToastService } from '../../../core/services/toast.service';
import { ChatConversation, ChatMessage, ReportReason } from '../../../core/models';
import { LanguageService } from '../../../core/services/language.service';
import { TranslationService } from '../../../core/services/translation.service';
import { InlineSpinnerComponent } from '../inline-spinner/inline-spinner.component';
import { ReportModalComponent } from '../report-modal/report-modal.component';

/**
 * One-to-one chat inbox + conversation pane, shared by the Messages page and
 * the Student Connect Chat tab. Conversations come from any feature
 * (`contextType`); report-message is only offered for Student Connect ones
 * because its report endpoint is Student Connect's.
 */
@Component({
  selector: 'app-chat-panel',
  standalone: true,
  imports: [CommonModule, FormsModule, TranslatePipe, InlineSpinnerComponent, ReportModalComponent, ProfileLinkDirective],
  templateUrl: './chat-panel.component.html',
  styleUrls: ['./chat-panel.component.scss'],
})
export class ChatPanelComponent implements OnInit, OnDestroy, OnChanges {
  private studentConnectService = inject(StudentConnectService);
  chat = inject(ChatService);
  private auth = inject(AuthService);
  private toast = inject(ToastService);
  language = inject(LanguageService);
  private translationService = inject(TranslationService);

  /** Set by the shell when arriving via a profile's "Open Chat" button. */
  @Input() openThreadForUserId: string | null = null;
  /** Set when arriving from the header chat icon or a push notification. */
  @Input() openConversationId: string | null = null;

  threads = this.chat.conversations;
  activeThreadId = signal<string | null>(null);
  messages = signal<ChatMessage[]>([]);
  otherTyping = signal(false);
  loadingThreads = signal(true);
  loadingMessages = signal(false);
  messageText = signal('');
  sending = signal(false);

  reportModalOpen = signal(false);
  reportTargetMessage = signal<ChatMessage | null>(null);
  reportSubmitting = signal(false);

  isTranslatingThreads = signal(false);
  private translatedThreadPreviews = signal<Map<string, string>>(new Map());
  isTranslatingMessages = signal(false);
  private translatedMessages = signal<Map<string, string>>(new Map());

  private subs = new Subscription();
  private typingTimer?: ReturnType<typeof setTimeout>;
  private lastTypingSent = 0;

  constructor() {
    effect(() => {
      const version = this.language.languageVersion();
      const isTamil = this.language.isTamil();
      const threads = this.threads();
      if (!isTamil || threads.length === 0) {
        this.translatedThreadPreviews.set(new Map());
        return;
      }
      const fields: Record<string, string> = {};
      for (const t of threads) {
        if (t.lastMessagePreview) fields[t.id] = t.lastMessagePreview;
      }
      if (Object.keys(fields).length === 0) return;

      this.isTranslatingThreads.set(true);
      this.translationService.translateFields(fields, 'ta')
        .pipe(finalize(() => this.isTranslatingThreads.set(false)))
        .subscribe((translated) => {
          if (this.language.languageVersion() !== version) return;
          this.translatedThreadPreviews.set(new Map(Object.entries(translated)));
        });
    });

    effect(() => {
      const version = this.language.languageVersion();
      const isTamil = this.language.isTamil();
      const messages = this.messages();
      if (!isTamil || messages.length === 0) {
        this.translatedMessages.set(new Map());
        return;
      }
      const fields: Record<string, string> = {};
      for (const m of messages) {
        if (m.text) fields[m.id] = m.text;
      }
      if (Object.keys(fields).length === 0) return;

      this.isTranslatingMessages.set(true);
      this.translationService.translateFields(fields, 'ta')
        .pipe(finalize(() => this.isTranslatingMessages.set(false)))
        .subscribe((translated) => {
          if (this.language.languageVersion() !== version) return;
          this.translatedMessages.set(new Map(Object.entries(translated)));
        });
    });
  }

  displayThreadPreview(thread: ChatConversation): string | undefined {
    return this.translatedThreadPreviews().get(thread.id) ?? thread.lastMessagePreview ?? undefined;
  }

  displayMessageText(message: ChatMessage): string {
    return this.translatedMessages().get(message.id) ?? message.text;
  }

  get activeThread(): ChatConversation | undefined {
    return this.threads().find((t) => t.id === this.activeThreadId());
  }

  get myId(): string | undefined {
    return this.auth.currentUser()?.id;
  }

  ngOnInit(): void {
    this.loadThreads(() => this.maybeOpenRequestedThread());

    this.subs.add(this.chat.message$.subscribe((m) => {
      if (m.conversationId !== this.activeThreadId()) return;
      this.addMessage(m);
      // Looking at the thread: incoming messages are read immediately.
      if (m.senderId !== this.myId) this.chat.markRead(m.conversationId);
    }));

    this.subs.add(this.chat.read$.subscribe((e) => {
      if (e.conversationId !== this.activeThreadId() || e.readerId === this.myId) return;
      this.messages.update((list) => list.map((m) =>
        m.senderId === this.myId && !m.readAt ? { ...m, readAt: e.readAt, deliveredAt: m.deliveredAt ?? e.readAt } : m));
    }));

    this.subs.add(this.chat.delivered$.subscribe((e) => {
      if (e.conversationId !== this.activeThreadId()) return;
      this.messages.update((list) => list.map((m) =>
        m.senderId === this.myId && !m.deliveredAt ? { ...m, deliveredAt: e.deliveredAt } : m));
    }));

    this.subs.add(this.chat.typing$.subscribe((e) => {
      if (e.conversationId !== this.activeThreadId() || e.userId === this.myId) return;
      clearTimeout(this.typingTimer);
      this.otherTyping.set(e.typing);
      // A lost "stopped typing" event must not leave the indicator stuck.
      if (e.typing) this.typingTimer = setTimeout(() => this.otherTyping.set(false), 5000);
    }));
  }

  ngOnChanges(): void {
    this.maybeOpenRequestedThread();
  }

  ngOnDestroy(): void {
    this.subs.unsubscribe();
    clearTimeout(this.typingTimer);
    this.chat.activeConversationId = null;
  }

  private addMessage(m: ChatMessage): void {
    this.messages.update((list) => list.some((x) => x.id === m.id) ? list : [...list, m]);
  }

  private maybeOpenRequestedThread(): void {
    const conversationId = this.openConversationId;
    if (conversationId) {
      if (this.activeThreadId() === conversationId) return;
      if (this.threads().some((t) => t.id === conversationId)) { this.openThread(conversationId); return; }
      // Started but still empty conversations are not in the inbox list.
      this.chat.getConversation(conversationId).subscribe({
        next: (conv) => {
          this.chat.conversations.update((list) => list.some((c) => c.id === conv.id) ? list : [conv, ...list]);
          this.openThread(conv.id);
        },
        error: () => {},
      });
      return;
    }
    const userId = this.openThreadForUserId;
    if (!userId) return;
    const existing = this.threads().find((t) => t.otherUser.id === userId);
    if (existing) { this.openThread(existing.id); return; }
    // No conversation yet (first message): the backend creates it, subject to its connection rules.
    this.chat.startConversation(userId, 'student_connect').subscribe({
      next: (conv) => {
        this.chat.conversations.update((list) => list.some((c) => c.id === conv.id) ? list : [conv, ...list]);
        this.openThread(conv.id);
      },
      error: () => this.toast.error('messages.sendFailed'),
    });
  }

  loadThreads(after?: () => void): void {
    this.loadingThreads.set(true);
    this.chat.listConversations().subscribe({
      next: () => { this.loadingThreads.set(false); after?.(); },
      error: () => this.loadingThreads.set(false),
    });
  }

  openThread(threadId: string): void {
    this.activeThreadId.set(threadId);
    this.chat.activeConversationId = threadId;
    this.otherTyping.set(false);
    this.loadMessages(threadId);
    this.chat.markRead(threadId);
  }

  /** Mobile back button — the list/conversation panes are two full-screen
   * views there (see .sc-chat-layout--thread-open in the stylesheet)
   * rather than the desktop's permanent side-by-side split. */
  closeThread(): void {
    this.activeThreadId.set(null);
    this.chat.activeConversationId = null;
  }

  private loadMessages(threadId: string): void {
    this.loadingMessages.set(true);
    this.chat.listMessages(threadId).subscribe({
      next: (list) => { this.messages.set(list); this.loadingMessages.set(false); },
      error: () => this.loadingMessages.set(false),
    });
  }

  onInput(value: string): void {
    this.messageText.set(value);
    const threadId = this.activeThreadId();
    const now = Date.now();
    if (threadId && value && now - this.lastTypingSent > 2500) {
      this.lastTypingSent = now;
      this.chat.setTyping(threadId, true);
    }
  }

  async send(): Promise<void> {
    const threadId = this.activeThreadId();
    const text = this.messageText().trim();
    if (!threadId || !text || this.sending()) return;

    this.sending.set(true);
    try {
      this.addMessage(await this.chat.send(threadId, text));
      this.messageText.set('');
      this.chat.setTyping(threadId, false);
      this.lastTypingSent = 0;
    } catch {
      this.toast.error('messages.sendFailed');
    } finally {
      this.sending.set(false);
    }
  }

  /** Tick state of one of my messages: sent -> delivered -> read. */
  statusOf(m: ChatMessage): 'sent' | 'delivered' | 'read' {
    return m.readAt ? 'read' : m.deliveredAt ? 'delivered' : 'sent';
  }

  reportMessage(msg: ChatMessage): void {
    this.reportTargetMessage.set(msg);
    this.reportModalOpen.set(true);
  }

  closeReportModal(): void {
    this.reportModalOpen.set(false);
    this.reportTargetMessage.set(null);
  }

  submitMessageReport(payload: { reason: ReportReason; details?: string }): void {
    const msg = this.reportTargetMessage();
    const otherUserId = this.activeThread?.otherUser.id;
    if (!msg || !otherUserId) return;
    this.reportSubmitting.set(true);
    this.studentConnectService.createReport(otherUserId, payload.reason, msg.id).subscribe({
      next: () => {
        this.toast.success('user.studentConnect.reportModal.toastSubmitted');
        this.reportSubmitting.set(false);
        this.closeReportModal();
      },
      error: () => {
        this.toast.error('user.studentConnect.reportModal.toastFailed');
        this.reportSubmitting.set(false);
      },
    });
  }
}

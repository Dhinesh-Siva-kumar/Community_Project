import { Component, Input, OnInit, OnChanges, inject, signal, effect, computed } from '@angular/core';
import { CommonModule } from '@angular/common';
import { FormsModule } from '@angular/forms';
import { TranslatePipe } from '@ngx-translate/core';
import { ChatThreadComponent } from '../chat-thread/chat-thread.component';
import { finalize } from 'rxjs/operators';
import { StudentConnectService } from '../../../core/services/student-connect.service';
import { ChatService } from '../../../core/services/chat.service';
import { ToastService } from '../../../core/services/toast.service';
import { ChatConversation, ChatMessage, ReportReason } from '../../../core/models';
import { LanguageService } from '../../../core/services/language.service';
import { TranslationService } from '../../../core/services/translation.service';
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
  imports: [CommonModule, FormsModule, TranslatePipe, ReportModalComponent, ChatThreadComponent],
  templateUrl: './chat-panel.component.html',
  styleUrls: ['./chat-panel.component.scss'],
})
export class ChatPanelComponent implements OnInit, OnChanges {
  private studentConnectService = inject(StudentConnectService);
  chat = inject(ChatService);
  private toast = inject(ToastService);
  language = inject(LanguageService);
  private translationService = inject(TranslationService);

  /** Set by the shell when arriving via a profile's "Open Chat" button. */
  @Input() openThreadForUserId: string | null = null;
  /** Set when arriving from the header chat icon or a push notification. */
  @Input() openConversationId: string | null = null;

  /** "chats" = accepted conversations (plus requests I sent); "requests" = incoming message requests. */
  box = signal<'chats' | 'requests'>('chats');
  threads = computed(() => this.box() === 'requests' ? this.chat.requests() : this.chat.conversations());
  activeThreadId = signal<string | null>(null);
  loadingThreads = signal(true);

  reportModalOpen = signal(false);
  reportTargetMessage = signal<ChatMessage | null>(null);
  reportSubmitting = signal(false);

  isTranslatingThreads = signal(false);
  private translatedThreadPreviews = signal<Map<string, string>>(new Map());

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
  }

  displayThreadPreview(thread: ChatConversation): string | undefined {
    return this.translatedThreadPreviews().get(thread.id) ?? thread.lastMessagePreview ?? undefined;
  }

  get activeThread(): ChatConversation | undefined {
    const id = this.activeThreadId();
    return this.chat.conversations().find((t) => t.id === id) ?? this.chat.requests().find((t) => t.id === id);
  }

  setBox(box: 'chats' | 'requests'): void {
    this.box.set(box);
    this.activeThreadId.set(null);
    this.chat.activeConversationId = null;
  }

  ngOnInit(): void {
    this.loadThreads(() => this.maybeOpenRequestedThread());
  }

  ngOnChanges(): void {
    this.maybeOpenRequestedThread();
  }

  private maybeOpenRequestedThread(): void {
    const conversationId = this.openConversationId;
    if (conversationId) {
      if (this.activeThreadId() === conversationId) return;
      if (this.chat.conversations().some((t) => t.id === conversationId)) { this.box.set('chats'); this.openThread(conversationId); return; }
      if (this.chat.requests().some((t) => t.id === conversationId)) { this.box.set('requests'); this.openThread(conversationId); return; }
      // Started but still empty conversations are not in the inbox list.
      this.chat.getConversation(conversationId).subscribe({
        next: (conv) => {
          if (conv.requestStatus === 'PENDING' && !conv.requestedByMe) {
            this.chat.requests.update((list) => list.some((c) => c.id === conv.id) ? list : [conv, ...list]);
            this.box.set('requests');
          } else {
            this.chat.conversations.update((list) => list.some((c) => c.id === conv.id) ? list : [conv, ...list]);
            this.box.set('chats');
          }
          this.openThread(conv.id);
        },
        error: () => {},
      });
      return;
    }
    const userId = this.openThreadForUserId;
    if (!userId) return;
    const existing = this.chat.conversations().find((t) => t.otherUser.id === userId);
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
    this.chat.listRequests().subscribe({ error: () => {} });
    this.chat.listConversations().subscribe({
      next: () => { this.loadingThreads.set(false); after?.(); },
      error: () => this.loadingThreads.set(false),
    });
  }

  openThread(threadId: string): void {
    this.activeThreadId.set(threadId);
  }

  /** Mobile back button — the list/conversation panes are two full-screen
   * views there (see .sc-chat-layout--thread-open in the stylesheet)
   * rather than the desktop's permanent side-by-side split. */
  closeThread(): void {
    this.activeThreadId.set(null);
    this.chat.activeConversationId = null;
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

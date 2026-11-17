import {
  ChangeDetectionStrategy, Component, ElementRef, HostListener, OnChanges, OnDestroy, OnInit, SimpleChanges, ViewChild,
  computed, effect, inject, input, output, signal,
} from '@angular/core';
import { CommonModule } from '@angular/common';
import { FormsModule } from '@angular/forms';
import { RouterLink } from '@angular/router';
import { TranslatePipe } from '@ngx-translate/core';
import { Subscription } from 'rxjs';
import { finalize } from 'rxjs/operators';
import { ChatService } from '../../../core/services/chat.service';
import { AuthService } from '../../../core/services/auth.service';
import { ToastService } from '../../../core/services/toast.service';
import { LanguageService } from '../../../core/services/language.service';
import { TranslationService } from '../../../core/services/translation.service';
import { ChatConversation, ChatMessage } from '../../../core/models';
import { ImageCompressionService } from '../../../core/services/image-compression.service';
import { UPLOAD_CONFIG } from '../../../core/constants/upload.constants';
import { ImageUrlPipe } from '../../pipes/image-url.pipe';
import { AutofocusDirective } from '../../directives/autofocus.directive';
import { InlineSpinnerComponent } from '../inline-spinner/inline-spinner.component';
import { ImageViewerComponent } from '../image-viewer/image-viewer.component';

const PAGE_SIZE = 30;
/** Largest original accepted from the picker; it is shrunk before upload, so this only guards absurd files. */
const MAX_IMAGE_BYTES = UPLOAD_CONFIG.MAX_FILE_SIZE_MB * 1024 * 1024;
/** Chat photos are sized for a phone screen (same limits the server enforces for the chat folder). */
const CHAT_IMAGE_MAX_DIMENSION = 1600;
const CHAT_IMAGE_TARGET_BYTES = 600 * 1024;
const EMOJIS = [
  '😀', '😁', '😂', '🤣', '😊', '😍', '😘', '😎', '🤔', '😢', '😭', '😡',
  '👍', '👎', '👏', '🙏', '💪', '🙌', '🤝', '👋', '❤️', '💔', '🔥', '🎉',
  '✨', '💯', '✅', '❌', '🌟', '🎂', '🌹', '☕', '🍕', '🎶', '📷', '📍',
];

/**
 * One open one-to-one conversation: header, message history (date separators,
 * edit / delete, image attachments) and the composer. Shared by the Messages page
 * and the Student Connect chat tab; the parent owns the conversation list.
 */
@Component({
  selector: 'app-chat-thread',
  standalone: true,
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [
    CommonModule, FormsModule, RouterLink, TranslatePipe, ImageUrlPipe, AutofocusDirective, InlineSpinnerComponent,
    ImageViewerComponent,
  ],
  templateUrl: './chat-thread.component.html',
  styleUrls: ['./chat-thread.component.scss'],
})
export class ChatThreadComponent implements OnInit, OnChanges, OnDestroy {
  chat = inject(ChatService);
  private auth = inject(AuthService);
  private toast = inject(ToastService);
  language = inject(LanguageService);
  private translationService = inject(TranslationService);
  private imageCompression = inject(ImageCompressionService);

  conversation = input.required<ChatConversation>();
  showBack = input(false);
  showInfoToggle = input(false);
  /** Student Connect conversations can report a message through that module's endpoint. */
  reportable = input(false);

  back = output<void>();
  toggleInfo = output<void>();
  report = output<ChatMessage>();
  /** Messages that carry an attachment, for the details panel's "shared media". */
  mediaChange = output<ChatMessage[]>();

  @ViewChild('scroller') scroller?: ElementRef<HTMLElement>;
  @ViewChild('composer') composer?: ElementRef<HTMLTextAreaElement>;

  messages = signal<ChatMessage[]>([]);
  loading = signal(false);
  hasMore = signal(false);
  loadingMore = signal(false);
  otherTyping = signal(false);
  text = signal('');
  sending = signal(false);
  pendingImage = signal<{ file: File; preview: string; originalBytes: number } | null>(null);
  preparingImage = signal(false);
  emojiOpen = signal(false);
  emojis = EMOJIS;

  editingId = signal<string | null>(null);
  editText = signal('');
  confirmDeleteId = signal<string | null>(null);

  isTranslating = signal(false);
  private translated = signal<Map<string, string>>(new Map());

  // Tapping a photo opens the shared full-screen viewer on every photo in the
  // conversation, so you can page through them like in any messaging app.
  viewerOpen = signal(false);
  viewerIndex = signal(0);
  /** Every still-visible photo in load order — the viewer's gallery. */
  photos = computed(() => this.messages().filter((m) => m.attachment && !m.deletedAt));
  photoUrls = computed(() => this.photos().map((m) => m.attachment!.url));

  online = computed(() => this.chat.isOnline(this.conversation().otherUser.id));
  /** Rendered rows: each message plus the date to show above it when the day changes. */
  rows = computed(() => {
    let lastDay = '';
    return this.messages().map((m) => {
      const day = new Date(m.createdAt).toDateString();
      const dateLabel = day !== lastDay ? m.createdAt : null;
      lastDay = day;
      return { m, dateLabel };
    });
  });

  private subs = new Subscription();
  private typingTimer?: ReturnType<typeof setTimeout>;
  private lastTypingSent = 0;
  private stickToBottom = true;

  constructor() {
    effect(() => {
      const version = this.language.languageVersion();
      const isTamil = this.language.isTamil();
      const fields: Record<string, string> = {};
      for (const m of this.messages()) if (m.text && !m.deletedAt) fields[m.id] = m.text;
      if (!isTamil || Object.keys(fields).length === 0) { this.translated.set(new Map()); return; }
      this.isTranslating.set(true);
      this.translationService.translateFields(fields, 'ta')
        .pipe(finalize(() => this.isTranslating.set(false)))
        .subscribe((t) => {
          if (this.language.languageVersion() === version) this.translated.set(new Map(Object.entries(t)));
        });
    });
  }

  get myId(): string | undefined {
    return this.auth.currentUser()?.id;
  }

  ngOnInit(): void {
    const mine = (id: string) => id === this.conversation().id;

    this.subs.add(this.chat.message$.subscribe((m) => {
      if (!mine(m.conversationId)) return;
      this.upsert(m);
      this.scrollToBottomSoon(m.senderId === this.myId);
      if (m.senderId !== this.myId) this.chat.markRead(m.conversationId);
    }));
    this.subs.add(this.chat.updated$.subscribe((m) => {
      if (!mine(m.conversationId)) return;
      this.messages.update((l) => l.map((x) => x.id === m.id ? { ...x, ...m } : x));
      this.emitMedia();
    }));
    this.subs.add(this.chat.read$.subscribe((e) => {
      if (!mine(e.conversationId) || e.readerId === this.myId) return;
      this.messages.update((l) => l.map((m) =>
        m.senderId === this.myId && !m.readAt ? { ...m, readAt: e.readAt, deliveredAt: m.deliveredAt ?? e.readAt } : m));
    }));
    this.subs.add(this.chat.delivered$.subscribe((e) => {
      if (!mine(e.conversationId)) return;
      this.messages.update((l) => l.map((m) => m.senderId === this.myId && !m.deliveredAt ? { ...m, deliveredAt: e.deliveredAt } : m));
    }));
    this.subs.add(this.chat.typing$.subscribe((e) => {
      if (!mine(e.conversationId) || e.userId === this.myId) return;
      clearTimeout(this.typingTimer);
      this.otherTyping.set(e.typing);
      // A lost "stopped typing" event must not leave the indicator stuck.
      if (e.typing) this.typingTimer = setTimeout(() => this.otherTyping.set(false), 5000);
    }));
    this.open();
  }

  ngOnChanges(changes: SimpleChanges): void {
    const prev = changes['conversation']?.previousValue as ChatConversation | undefined;
    if (prev && prev.id !== this.conversation().id) this.open();
  }

  ngOnDestroy(): void {
    this.subs.unsubscribe();
    clearTimeout(this.typingTimer);
    this.chat.activeConversationId = null;
    this.releasePreview();
  }

  private open(): void {
    const id = this.conversation().id;
    this.chat.activeConversationId = id;
    this.messages.set([]);
    this.otherTyping.set(false);
    this.text.set('');
    this.cancelEdit();
    this.confirmDeleteId.set(null);
    this.emojiOpen.set(false);
    this.clearImage();
    this.loading.set(true);
    this.stickToBottom = true;
    this.chat.listMessages(id, undefined, PAGE_SIZE).subscribe({
      next: (list) => {
        if (id !== this.conversation().id) return;
        this.messages.set(list);
        this.hasMore.set(list.length >= PAGE_SIZE);
        this.loading.set(false);
        this.emitMedia();
        this.scrollToBottomSoon(true);
      },
      error: () => this.loading.set(false),
    });
    this.chat.markRead(id);
  }

  loadEarlier(): void {
    const first = this.messages()[0];
    if (!first || this.loadingMore()) return;
    const id = this.conversation().id;
    const el = this.scroller?.nativeElement;
    const prevHeight = el?.scrollHeight ?? 0;
    this.loadingMore.set(true);
    this.chat.listMessages(id, first.createdAt, PAGE_SIZE).subscribe({
      next: (older) => {
        if (id !== this.conversation().id) return;
        this.messages.update((l) => [...older.filter((o) => !l.some((x) => x.id === o.id)), ...l]);
        this.hasMore.set(older.length >= PAGE_SIZE);
        this.loadingMore.set(false);
        this.emitMedia();
        // Keep the reader's place instead of jumping to the top of the older page.
        setTimeout(() => { if (el) el.scrollTop = el.scrollHeight - prevHeight; });
      },
      error: () => this.loadingMore.set(false),
    });
  }

  private upsert(m: ChatMessage): void {
    this.messages.update((l) => l.some((x) => x.id === m.id) ? l : [...l, m]);
    this.emitMedia();
  }

  private emitMedia(): void {
    this.mediaChange.emit(this.messages().filter((m) => m.attachment && !m.deletedAt));
  }

  onScroll(): void {
    const el = this.scroller?.nativeElement;
    if (el) this.stickToBottom = el.scrollHeight - el.scrollTop - el.clientHeight < 80;
  }

  private scrollToBottomSoon(force: boolean): void {
    if (!force && !this.stickToBottom) return;
    setTimeout(() => {
      const el = this.scroller?.nativeElement;
      if (el) el.scrollTop = el.scrollHeight;
    });
  }

  /** 0:46 style length for a shared reel's card. */
  reelTime(ms: number): string {
    const s = Math.round(ms / 1000);
    return `${Math.floor(s / 60)}:${String(s % 60).padStart(2, '0')}`;
  }

  displayText(m: ChatMessage): string {
    return this.translated().get(m.id) ?? m.text;
  }

  statusOf(m: ChatMessage): 'sent' | 'delivered' | 'read' {
    return m.readAt ? 'read' : m.deliveredAt ? 'delivered' : 'sent';
  }

  // ── Composer ──
  onInput(value: string): void {
    this.text.set(value);
    this.autosize();
    const now = Date.now();
    if (value && now - this.lastTypingSent > 2500) {
      this.lastTypingSent = now;
      this.chat.setTyping(this.conversation().id, true);
    }
  }

  /** Enter sends; Shift+Enter inserts a newline. */
  onComposerKey(event: KeyboardEvent): void {
    if (event.key === 'Enter' && !event.shiftKey && !event.isComposing) {
      event.preventDefault();
      void this.send();
    }
  }

  private autosize(): void {
    const el = this.composer?.nativeElement;
    if (!el) return;
    el.style.height = 'auto';
    el.style.height = `${Math.min(el.scrollHeight, 140)}px`;
  }

  addEmoji(emoji: string): void {
    const el = this.composer?.nativeElement;
    const start = el?.selectionStart ?? this.text().length;
    const end = el?.selectionEnd ?? start;
    this.text.set(this.text().slice(0, start) + emoji + this.text().slice(end));
    setTimeout(() => {
      if (!el) return;
      el.focus();
      el.setSelectionRange(start + emoji.length, start + emoji.length);
      this.autosize();
    });
  }

  async onFilePicked(event: Event): Promise<void> {
    const input = event.target as HTMLInputElement;
    const file = input.files?.[0];
    input.value = '';
    if (!file) return;
    if (!file.type.startsWith('image/')) { this.toast.error('messages.imageOnly'); return; }
    if (file.size > MAX_IMAGE_BYTES) { this.toast.error('messages.imageTooLarge'); return; }

    // Shrink in the browser first (like WhatsApp/Messenger): a 6MB phone photo uploads as a few hundred KB.
    this.preparingImage.set(true);
    try {
      const small = await this.imageCompression.compressToTarget(file, CHAT_IMAGE_TARGET_BYTES, CHAT_IMAGE_MAX_DIMENSION);
      this.releasePreview();
      this.pendingImage.set({ file: small, preview: URL.createObjectURL(small), originalBytes: file.size });
    } finally {
      this.preparingImage.set(false);
    }
  }

  sizeLabel(bytes: number): string {
    return this.imageCompression.getFileSizeString(bytes);
  }

  clearImage(): void {
    this.releasePreview();
    this.pendingImage.set(null);
  }

  private releasePreview(): void {
    const p = this.pendingImage();
    if (p) URL.revokeObjectURL(p.preview);
  }

  canSend(): boolean {
    return !this.sending() && !this.preparingImage() && (!!this.text().trim() || !!this.pendingImage());
  }

  async send(): Promise<void> {
    if (!this.canSend()) return;
    const id = this.conversation().id;
    const text = this.text().trim();
    const image = this.pendingImage();
    this.sending.set(true);
    try {
      let attachment: { url: string; name?: string; type: 'image' } | undefined;
      if (image) {
        const up = await new Promise<{ path: string; originalname: string }>((resolve, reject) =>
          this.chat.uploadAttachment(image.file).subscribe({ next: resolve, error: reject }));
        attachment = { url: up.path, name: up.originalname, type: 'image' };
      }
      this.upsert(await this.chat.send(id, text, attachment));
      this.text.set('');
      this.clearImage();
      this.emojiOpen.set(false);
      setTimeout(() => this.autosize());
      this.chat.setTyping(id, false);
      this.lastTypingSent = 0;
      this.scrollToBottomSoon(true);
    } catch {
      this.toast.error('messages.sendFailed');
    } finally {
      this.sending.set(false);
    }
  }

  // ── Edit / delete ──
  menuId = signal<string | null>(null);

  /** Opens the full-screen viewer at the tapped photo. */
  openPhoto(m: ChatMessage): void {
    const index = this.photos().findIndex((p) => p.id === m.id);
    if (index < 0) return;
    this.viewerIndex.set(index);
    this.viewerOpen.set(true);
  }

  closePhoto(): void {
    this.viewerOpen.set(false);
  }

  toggleMenu(id: string, event: Event): void {
    event.stopPropagation();
    this.menuId.set(this.menuId() === id ? null : id);
  }

  @HostListener('document:click')
  @HostListener('document:keydown.escape')
  closeMenu(): void {
    if (this.menuId()) this.menuId.set(null);
  }

  startEdit(m: ChatMessage): void {
    this.confirmDeleteId.set(null);
    this.menuId.set(null);
    this.editingId.set(m.id);
    this.editText.set(m.text);
  }

  cancelEdit(): void {
    this.editingId.set(null);
  }

  saveEdit(m: ChatMessage): void {
    const text = this.editText().trim();
    if (!text) return;
    if (text === m.text) { this.cancelEdit(); return; }
    this.chat.editMessage(m.conversationId, m.id, text).subscribe({
      next: (u) => { this.messages.update((l) => l.map((x) => x.id === u.id ? { ...x, ...u } : x)); this.cancelEdit(); },
      error: () => this.toast.error('messages.updateFailed'),
    });
  }

  askDelete(m: ChatMessage): void {
    this.cancelEdit();
    this.menuId.set(null);
    this.confirmDeleteId.set(m.id);
  }

  confirmDelete(m: ChatMessage): void {
    this.chat.deleteMessage(m.conversationId, m.id).subscribe({
      next: (u) => {
        this.messages.update((l) => l.map((x) => x.id === u.id ? { ...x, ...u } : x));
        this.confirmDeleteId.set(null);
        this.emitMedia();
      },
      error: () => { this.confirmDeleteId.set(null); this.toast.error('messages.updateFailed'); },
    });
  }
}

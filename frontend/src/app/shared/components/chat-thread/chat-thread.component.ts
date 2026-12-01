import {
  ChangeDetectionStrategy, Component, ElementRef, HostListener, OnChanges, OnDestroy, OnInit, SimpleChanges, ViewChild,
  computed, effect, inject, input, output, signal,
} from '@angular/core';
import { CommonModule } from '@angular/common';
import { FormsModule } from '@angular/forms';
import { RouterLink } from '@angular/router';
import { TranslatePipe, TranslateService } from '@ngx-translate/core';
import { Subscription } from 'rxjs';
import { finalize } from 'rxjs/operators';
import { ChatService, ChatUploadResult } from '../../../core/services/chat.service';
import { environment } from '../../../../environments/environment';
import { AuthService } from '../../../core/services/auth.service';
import { ToastService } from '../../../core/services/toast.service';
import { ReportService } from '../../../core/services/report.service';
import { ReportModalComponent } from '../report-modal/report-modal.component';
import { ReportReason } from '../../constants/report-reasons';
import { LanguageService } from '../../../core/services/language.service';
import { TranslationService } from '../../../core/services/translation.service';
import { ChatConversation, ChatMessage } from '../../../core/models';
import { ImageCompressionService } from '../../../core/services/image-compression.service';
import { CHAT_FILE_CONFIG, UPLOAD_CONFIG } from '../../../core/constants/upload.constants';
import { ImageUrlPipe } from '../../pipes/image-url.pipe';
import { AutofocusDirective } from '../../directives/autofocus.directive';
import { InlineSpinnerComponent } from '../inline-spinner/inline-spinner.component';
import { EmojiPickerComponent } from '../emoji-picker/emoji-picker.component';
import { insertAtCursor } from '../../utils/insert-at-cursor';
import { ImageViewerComponent } from '../image-viewer/image-viewer.component';
import { ForwardPickerComponent } from '../forward-picker/forward-picker.component';

const PAGE_SIZE = 30;
/** Most messages one reconnect resync will fetch before falling back to reloading the thread. */
const RESYNC_LIMIT = 100;
/** Largest original accepted from the picker; it is shrunk before upload, so this only guards absurd files. */
const MAX_IMAGE_BYTES = UPLOAD_CONFIG.MAX_FILE_SIZE_MB * 1024 * 1024;
/** Chat photos are sized for a phone screen (same limits the server enforces for the chat folder). */
const CHAT_IMAGE_MAX_DIMENSION = 1600;
const CHAT_IMAGE_TARGET_BYTES = 600 * 1024;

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
    ImageViewerComponent, ReportModalComponent, EmojiPickerComponent, ForwardPickerComponent,
  ],
  templateUrl: './chat-thread.component.html',
  styleUrls: ['./chat-thread.component.scss'],
})
export class ChatThreadComponent implements OnInit, OnChanges, OnDestroy {
  chat = inject(ChatService);
  private auth = inject(AuthService);
  private toast = inject(ToastService);
  private reports = inject(ReportService);
  private translate = inject(TranslateService);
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
  /** A video or document waiting to be sent (photos use `pendingImage`). */
  pendingFile = signal<{ file: File; kind: 'video' | 'file' } | null>(null);
  attachMenuOpen = signal(false);
  /** 0..1 while a video/document uploads; null otherwise. */
  uploadProgress = signal<number | null>(null);
  /** Fresh links for attachments whose message token expired (message id -> url). */
  private freshUrls = signal<Map<string, string>>(new Map());
  private refreshing = new Set<string>();
  readonly fileConfig = CHAT_FILE_CONFIG;
  emojiOpen = signal(false);

  // Conversation actions (header menu) and message report.
  headMenuOpen = signal(false);
  reportingMessage = signal<ChatMessage | null>(null);
  reportSubmitting = signal(false);

  editingId = signal<string | null>(null);
  editText = signal('');
  confirmDeleteId = signal<string | null>(null);

  forwardOpen = signal(false);
  forwardMessageId = signal<string | null>(null);

  isTranslating = signal(false);
  private translated = signal<Map<string, string>>(new Map());

  // Tapping a photo opens the shared full-screen viewer on every photo in the
  // conversation, so you can page through them like in any messaging app.
  viewerOpen = signal(false);
  viewerIndex = signal(0);
  /** Every still-visible photo in load order — the viewer's gallery. */
  photos = computed(() => this.messages().filter((m) => this.isImage(m) && !m.deletedAt));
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
      if (m.senderId !== this.myId && this.tabVisible()) this.chat.markRead(m.conversationId);
    }));
    this.subs.add(this.chat.updated$.subscribe((m) => {
      if (!mine(m.conversationId)) return;
      this.messages.update((l) => l.map((x) => x.id === m.id ? { ...x, ...m } : x));
      this.emitMedia();
    }));
    this.subs.add(this.chat.read$.subscribe((e) => {
      if (!mine(e.conversationId) || e.readerId === this.myId) return;
      // Only messages that existed when the reader caught up are read; later ones are still unread.
      this.messages.update((l) => l.map((m) =>
        m.senderId === this.myId && !m.readAt && m.createdAt <= e.readAt
          ? { ...m, readAt: e.readAt, deliveredAt: m.deliveredAt ?? e.readAt } : m));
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
    this.subs.add(this.chat.reconnected$.subscribe(() => this.resync()));
    this.open();
  }

  private tabVisible(): boolean {
    return typeof document === 'undefined' || document.visibilityState === 'visible';
  }

  /** Back in front: everything that arrived while the tab was hidden is now seen. */
  @HostListener('document:visibilitychange')
  onVisibilityChange(): void {
    if (this.tabVisible()) this.chat.markRead(this.conversation().id);
  }

  /**
   * After a socket reconnect, fetch what was missed while offline. Asking for everything after a message a
   * little way back also refreshes recent edits/deletes; if the gap is bigger than one request, reload the thread.
   */
  private resync(): void {
    const id = this.conversation().id;
    const list = this.messages();
    if (list.length === 0) { this.open(); return; }
    const anchor = list[Math.max(0, list.length - PAGE_SIZE)];
    this.chat.listMessages(id, { afterId: anchor.id, limit: RESYNC_LIMIT }).subscribe({
      next: (fresh) => {
        if (id !== this.conversation().id) return;
        if (fresh.length >= RESYNC_LIMIT) { this.open(); return; }
        this.messages.update((l) => this.mergeById(l, fresh));
        this.emitMedia();
        this.scrollToBottomSoon(false);
        if (this.tabVisible()) this.chat.markRead(id);
      },
      error: () => undefined,
    });
  }

  /** Union by id (the incoming copy wins), ordered by time. */
  private mergeById(existing: ChatMessage[], incoming: ChatMessage[]): ChatMessage[] {
    const byId = new Map(existing.map((m) => [m.id, m]));
    for (const m of incoming) byId.set(m.id, { ...byId.get(m.id), ...m });
    return [...byId.values()].sort((a, b) => (a.createdAt < b.createdAt ? -1 : a.createdAt > b.createdAt ? 1 : a.id < b.id ? -1 : 1));
  }

  ngOnChanges(changes: SimpleChanges): void {
    const prev = changes['conversation']?.previousValue as ChatConversation | undefined;
    if (prev && prev.id !== this.conversation().id) this.open();
  }

  ngOnDestroy(): void {
    this.stopTyping();
    this.subs.unsubscribe();
    clearTimeout(this.typingTimer);
    this.chat.activeConversationId = null;
    this.releasePreview();
  }

  private open(): void {
    this.stopTyping();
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
    this.chat.listMessages(id, { limit: PAGE_SIZE }).subscribe({
      next: (list) => {
        if (id !== this.conversation().id) return;
        // Keep any live message that arrived while this request was in flight.
        this.messages.update((live) => this.mergeById(list, live));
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
    this.chat.listMessages(id, { beforeId: first.id, limit: PAGE_SIZE }).subscribe({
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
    } else if (!value && this.lastTypingSent) {
      this.stopTyping();
    }
  }

  /** Tells the other side we stopped typing (cleared box, sent, switched thread or left). */
  stopTyping(): void {
    if (!this.lastTypingSent) return;
    this.lastTypingSent = 0;
    this.chat.setTyping(this.conversation().id, false);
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
    const r = insertAtCursor(this.text(), emoji, el?.selectionStart, el?.selectionEnd, 2000);
    if (!r) return; // would pass the 2000 limit the server enforces
    this.text.set(r.value);
    setTimeout(() => {
      if (!el) return;
      el.focus();
      el.setSelectionRange(r.caret, r.caret);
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

  isImage(m: ChatMessage): boolean {
    return !!m.attachment && (m.attachment.type ?? 'image') === 'image';
  }

  /** Validates a picked video / document against the same allow-list and caps the server enforces. */
  onAttachPicked(event: Event, kind: 'video' | 'file'): void {
    const input = event.target as HTMLInputElement;
    const file = input.files?.[0];
    input.value = '';
    this.attachMenuOpen.set(false);
    if (!file) return;
    const ext = (file.name.split('.').pop() ?? '').toLowerCase();
    const allowed: readonly string[] = kind === 'video' ? CHAT_FILE_CONFIG.VIDEO_EXTENSIONS : CHAT_FILE_CONFIG.FILE_EXTENSIONS;
    if (!allowed.includes(ext)) { this.toast.error(kind === 'video' ? 'messages.videoUnsupported' : 'messages.fileUnsupported'); return; }
    const maxMb = kind === 'video' ? CHAT_FILE_CONFIG.VIDEO_MAX_MB : CHAT_FILE_CONFIG.FILE_MAX_MB;
    if (file.size > maxMb * 1024 * 1024) { this.toast.error(kind === 'video' ? 'messages.videoTooLarge' : 'messages.fileTooLarge'); return; }
    this.clearImage();
    this.pendingFile.set({ file, kind });
  }

  clearFile(): void {
    this.pendingFile.set(null);
  }

  /** Bootstrap icon for a document, by extension. */
  fileIcon(name: string | null | undefined): string {
    const ext = (name?.split('.').pop() ?? '').toLowerCase();
    if (ext === 'pdf') return 'bi-file-earmark-pdf';
    if (['doc', 'docx'].includes(ext)) return 'bi-file-earmark-word';
    if (['xls', 'xlsx', 'csv'].includes(ext)) return 'bi-file-earmark-excel';
    if (['ppt', 'pptx'].includes(ext)) return 'bi-file-earmark-ppt';
    if (ext === 'zip') return 'bi-file-earmark-zip';
    return 'bi-file-earmark-text';
  }

  sizeLabel(bytes: number): string {
    return this.imageCompression.getFileSizeString(bytes);
  }

  clearImage(): void {
    this.releasePreview();
    this.pendingImage.set(null);
    this.pendingFile.set(null);
  }

  private releasePreview(): void {
    const p = this.pendingImage();
    if (p) URL.revokeObjectURL(p.preview);
  }

  /** Why the composer is locked: the partner turned chat off, or the viewer did. */
  chatBlockedReason = computed<'partner' | 'self' | 'waiting' | 'declined' | null>(() => {
    if (this.auth.currentUser()?.chatAllowed === false) return 'self';
    if (this.conversation().otherUser.chatAllowed === false) return 'partner';
    const c = this.conversation();
    if (c.requestStatus === 'DECLINED' && c.requestedByMe) return 'declined';
    // The requester gets one message; after that they wait for the recipient to accept or reply.
    if (c.requestStatus === 'PENDING' && c.requestedByMe && this.messages().some((m) => m.senderId === this.myId && !m.deletedAt)) return 'waiting';
    return null;
  });

  /** The other member asked to message me and I haven't answered: show Accept / Decline / Block. */
  incomingRequest = computed(() => this.conversation().requestStatus === 'PENDING' && !this.conversation().requestedByMe);
  /** While my request is pending only plain text is allowed (no photos). */
  attachmentsLocked = computed(() => this.conversation().requestStatus === 'PENDING' && !!this.conversation().requestedByMe);
  requestBusy = signal(false);

  acceptRequest(): void {
    this.requestBusy.set(true);
    this.chat.acceptRequest(this.conversation().id).pipe(finalize(() => this.requestBusy.set(false))).subscribe({
      next: () => this.toast.success('messages.request.accepted'),
      error: () => this.toast.error('messages.updateFailed'),
    });
  }

  declineRequest(): void {
    this.requestBusy.set(true);
    this.chat.declineRequest(this.conversation().id).pipe(finalize(() => this.requestBusy.set(false))).subscribe({
      next: () => { this.toast.success('messages.request.declined'); this.back.emit(); },
      error: () => this.toast.error('messages.updateFailed'),
    });
  }

  blockMember(): void {
    this.headMenuOpen.set(false);
    if (!window.confirm(this.translate.instant('messages.request.blockConfirm'))) return;
    this.requestBusy.set(true);
    this.chat.blockFromChat(this.conversation().id).pipe(finalize(() => this.requestBusy.set(false))).subscribe({
      next: () => { this.toast.success('messages.request.blocked'); this.back.emit(); },
      error: () => this.toast.error('messages.updateFailed'),
    });
  }

  canSend(): boolean {
    return !this.chatBlockedReason() && !this.sending() && !this.preparingImage() && (!!this.text().trim() || !!this.pendingImage() || !!this.pendingFile());
  }

  async send(): Promise<void> {
    if (!this.canSend()) return;
    const id = this.conversation().id;
    const text = this.text().trim();
    const image = this.pendingImage();
    const doc = this.pendingFile();
    this.sending.set(true);
    try {
      let attachment: { url: string; name?: string; type: 'image' | 'video' | 'file' } | undefined;
      if (doc) {
        this.uploadProgress.set(0);
        const up = await new Promise<ChatUploadResult>((resolve, reject) =>
          this.chat.uploadChatFile(doc.file).subscribe({
            next: (e) => { if ('progress' in e) this.uploadProgress.set(e.progress); else resolve(e.done); },
            error: reject,
          }));
        attachment = { url: up.url, name: up.name, type: up.type };
      } else if (image) {
        const up = await new Promise<{ path: string; originalname: string }>((resolve, reject) =>
          this.chat.uploadAttachment(image.file).subscribe({ next: resolve, error: reject }));
        attachment = { url: up.path, name: up.originalname, type: 'image' };
      }
      this.upsert(await this.chat.send(id, text, attachment));
      this.text.set('');
      this.clearImage();
      this.emojiOpen.set(false);
      setTimeout(() => this.autosize());
      this.stopTyping();
      this.scrollToBottomSoon(true);
    } catch (err) {
      const code = (err as { error?: { code?: string }; code?: string } | undefined);
      const errCode = code?.error?.code ?? code?.code;
      this.toast.error(errCode === 'CHAT_DISABLED' ? 'messages.chatDisabled'
        : errCode === 'UPLOAD_TOO_LARGE' ? 'messages.fileTooLarge'
        : errCode === 'UPLOAD_INVALID_TYPE' ? 'messages.fileUnsupported' : 'messages.sendFailed');
    } finally {
      this.sending.set(false);
      this.uploadProgress.set(null);
    }
  }

  // ── Expiring attachment links ──
  /** The link to use for a video/document: a refreshed one if the original expired. */
  attachmentUrl(m: ChatMessage): string {
    return this.freshUrls().get(m.id) ?? m.attachment?.url ?? '';
  }

  private fetchFresh(m: ChatMessage, then?: (url: string) => void): void {
    if (this.refreshing.has(m.id)) return;
    this.refreshing.add(m.id);
    this.chat.refreshAttachment(m.id).pipe(finalize(() => this.refreshing.delete(m.id))).subscribe({
      next: ({ url }) => {
        this.freshUrls.update((map) => new Map(map).set(m.id, url));
        then?.(url);
      },
      error: () => this.toast.error('messages.attachmentUnavailable'),
    });
  }

  /** A video whose token expired fails to load: fetch a new link once and retry. */
  onVideoError(m: ChatMessage): void {
    if (!this.freshUrls().has(m.id)) this.fetchFresh(m);
  }

  /** Opens a document; if its link is about to expire, mint a new one first. */
  onFileClick(event: Event, m: ChatMessage): void {
    if (!this.tokenExpiringSoon(this.attachmentUrl(m))) return;
    event.preventDefault();
    this.fetchFresh(m, (url) => window.open(this.absoluteUrl(url), '_blank', 'noopener'));
  }

  private absoluteUrl(path: string): string {
    return path.startsWith('http') ? path : `${environment.wsUrl}${path}`;
  }

  /** Reads `exp` from the `token` query param (a JWT) without verifying it; true when under 10 minutes remain. */
  private tokenExpiringSoon(url: string): boolean {
    try {
      const token = new URL(url, 'http://x').searchParams.get('token');
      const payload = token ? JSON.parse(atob(token.split('.')[1].replace(/-/g, '+').replace(/_/g, '/'))) : null;
      return !!payload?.exp && payload.exp * 1000 - Date.now() < 10 * 60 * 1000;
    } catch {
      return false;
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
    if (this.headMenuOpen()) this.headMenuOpen.set(false);
    if (this.attachMenuOpen()) this.attachMenuOpen.set(false);
  }

  toggleHeadMenu(event: Event): void {
    event.stopPropagation();
    this.headMenuOpen.set(!this.headMenuOpen());
  }

  toggleMute(): void {
    const conv = this.conversation();
    const next = !conv.muted;
    this.headMenuOpen.set(false);
    this.chat.setMuted(conv.id, next).subscribe({
      next: () => this.toast.success(next ? 'messages.mutedToast' : 'messages.unmutedToast'),
      error: () => this.toast.error('messages.updateFailed'),
    });
  }

  /** "Delete for me": confirms, hides the conversation from this user's inbox and closes it. */
  hideConversation(): void {
    this.headMenuOpen.set(false);
    if (!window.confirm(this.translate.instant('messages.hideConfirm'))) return;
    this.chat.hideConversation(this.conversation().id).subscribe({
      next: () => { this.toast.success('messages.hiddenToast'); this.back.emit(); },
      error: () => this.toast.error('messages.updateFailed'),
    });
  }

  openReport(m: ChatMessage): void {
    this.reportingMessage.set(m);
  }

  submitReport(e: { reason: ReportReason; details?: string }): void {
    const m = this.reportingMessage();
    if (!m || this.reportSubmitting()) return;
    this.reportSubmitting.set(true);
    this.reports.createReport('CHAT_MESSAGE', m.id, e.reason, e.details).subscribe({
      next: () => { this.reportSubmitting.set(false); this.reportingMessage.set(null); this.toast.success('shared.report.toastSubmitted'); },
      error: (err) => {
        this.reportSubmitting.set(false);
        if (err?.status === 409) { this.reportingMessage.set(null); this.toast.success('shared.report.toastSubmitted'); return; }
        this.toast.error('shared.report.toastFailed');
      },
    });
  }

  /** Clipboard API on secure contexts; a hidden-textarea execCommand fallback on plain HTTP staging. */
  copyText(m: ChatMessage): void {
    this.menuId.set(null);
    const text = m.text;
    if (!text) return;
    if (navigator.clipboard?.writeText) {
      navigator.clipboard.writeText(text)
        .then(() => this.toast.success('messages.copiedToast'))
        .catch(() => this.toast.error('messages.copyFailedToast'));
      return;
    }
    if (this.copyWithHiddenTextarea(text)) this.toast.success('messages.copiedToast');
    else this.toast.error('messages.copyFailedToast');
  }

  private copyWithHiddenTextarea(text: string): boolean {
    const textarea = document.createElement('textarea');
    textarea.value = text;
    textarea.style.position = 'fixed';
    textarea.style.opacity = '0';
    textarea.style.left = '-9999px';
    document.body.appendChild(textarea);
    textarea.focus();
    textarea.select();
    let copied = false;
    try { copied = document.execCommand('copy'); } catch { copied = false; }
    document.body.removeChild(textarea);
    return copied;
  }

  openForward(m: ChatMessage): void {
    this.menuId.set(null);
    this.forwardMessageId.set(m.id);
    this.forwardOpen.set(true);
  }

  closeForward(): void {
    this.forwardOpen.set(false);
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

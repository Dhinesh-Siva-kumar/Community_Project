import {
  ChangeDetectionStrategy, Component, ElementRef, HostListener, OnDestroy, OnInit, ViewChild,
  computed, inject, input, output, signal,
} from '@angular/core';
import { CommonModule } from '@angular/common';
import { FormsModule } from '@angular/forms';
import { RouterLink } from '@angular/router';
import { TranslatePipe, TranslateService } from '@ngx-translate/core';
import { Subject, Subscription, debounceTime, distinctUntilChanged, switchMap, of, catchError } from 'rxjs';
import { finalize } from 'rxjs/operators';
import { CommunityChatService } from '../../../core/services/community-chat.service';
import { ChatUploadResult } from '../../../core/services/chat.service';
import { environment } from '../../../../environments/environment';
import { AuthService } from '../../../core/services/auth.service';
import { ToastService } from '../../../core/services/toast.service';
import { ReportService } from '../../../core/services/report.service';
import { ReportModalComponent } from '../report-modal/report-modal.component';
import { ReportReason } from '../../constants/report-reasons';
import {
  CommunityChatMentionable, CommunityChatMessage, CommunityChatSeen, CommunityChatState,
} from '../../../core/models';
import { ImageCompressionService } from '../../../core/services/image-compression.service';
import { CHAT_FILE_CONFIG, UPLOAD_CONFIG } from '../../../core/constants/upload.constants';
import { ImageUrlPipe } from '../../pipes/image-url.pipe';
import { AutofocusDirective } from '../../directives/autofocus.directive';
import { EmojiPickerComponent } from '../emoji-picker/emoji-picker.component';
import { insertAtCursor } from '../../utils/insert-at-cursor';
import { ImageViewerComponent } from '../image-viewer/image-viewer.component';

const PAGE_SIZE = 30;
const RESYNC_LIMIT = 100;
const MAX_IMAGE_BYTES = UPLOAD_CONFIG.MAX_FILE_SIZE_MB * 1024 * 1024;
const CHAT_IMAGE_MAX_DIMENSION = 1600;
const CHAT_IMAGE_TARGET_BYTES = 600 * 1024;
const MAX_TEXT = 2000;

/** A piece of message text: plain, or an @mention to highlight. */
interface TextPart { text: string; mention: boolean; mine: boolean }

/**
 * The group chat of one community: history (grouped by day), live messages, replies, @mentions, typing,
 * "seen by" counts, photo/video/document attachments and moderation. The parent owns the room's lifetime
 * (it joins the socket room and keeps the unread badge); this component renders and sends.
 */
@Component({
  selector: 'app-community-chat',
  standalone: true,
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [
    CommonModule, FormsModule, RouterLink, TranslatePipe, ImageUrlPipe, AutofocusDirective,
    ImageViewerComponent, ReportModalComponent, EmojiPickerComponent,
  ],
  templateUrl: './community-chat.component.html',
  styleUrls: ['../chat-thread/chat-thread.component.scss', './community-chat.component.scss'],
})
export class CommunityChatComponent implements OnInit, OnDestroy {
  private chat = inject(CommunityChatService);
  private auth = inject(AuthService);
  private toast = inject(ToastService);
  private reports = inject(ReportService);
  private translate = inject(TranslateService);
  private imageCompression = inject(ImageCompressionService);

  communityId = input.required<string>();
  state = input.required<CommunityChatState>();
  /** Muted / chat switched off: the parent updates its copy of the room state. */
  stateChange = output<Partial<CommunityChatState>>();

  @ViewChild('scroller') scroller?: ElementRef<HTMLElement>;
  @ViewChild('composer') composer?: ElementRef<HTMLTextAreaElement>;

  messages = signal<CommunityChatMessage[]>([]);
  loading = signal(false);
  hasMore = signal(false);
  loadingMore = signal(false);
  text = signal('');
  sending = signal(false);
  pendingImage = signal<{ file: File; preview: string; originalBytes: number } | null>(null);
  preparingImage = signal(false);
  pendingFile = signal<{ file: File; kind: 'video' | 'file' } | null>(null);
  attachMenuOpen = signal(false);
  uploadProgress = signal<number | null>(null);
  emojiOpen = signal(false);
  readonly fileConfig = CHAT_FILE_CONFIG;
  private freshUrls = signal<Map<string, string>>(new Map());
  private refreshing = new Set<string>();

  // Reply, edit, delete
  replyTarget = signal<CommunityChatMessage | null>(null);
  editingId = signal<string | null>(null);
  editText = signal('');
  confirmDeleteId = signal<string | null>(null);
  menuId = signal<string | null>(null);
  headMenuOpen = signal(false);

  // Typing ("Priya is typing…")
  private typingUsers = signal<Map<string, string>>(new Map());
  private typingTimers = new Map<string, ReturnType<typeof setTimeout>>();
  typingLabel = computed(() => {
    const names = [...this.typingUsers().values()];
    if (names.length === 0) return '';
    if (names.length === 1) return this.translate.instant('communityChat.typingOne', { name: names[0] });
    if (names.length === 2) return this.translate.instant('communityChat.typingTwo', { a: names[0], b: names[1] });
    return this.translate.instant('communityChat.typingMany');
  });

  // @mentions: the dropdown follows the "@word" before the caret; chosen people are remembered for the send.
  mentionQuery = signal<string | null>(null);
  mentionOptions = signal<CommunityChatMentionable[]>([]);
  mentionIndex = signal(0);
  private chosenMentions = new Map<string, string>(); // id -> display name
  private mentionSearch$ = new Subject<string>();

  // Seen by
  seenFor = signal<CommunityChatMessage | null>(null);
  seenList = signal<CommunityChatSeen[] | null>(null);

  // Photos viewer + report
  viewerOpen = signal(false);
  viewerIndex = signal(0);
  photos = computed(() => this.messages().filter((m) => this.isImage(m) && !m.deletedAt));
  photoUrls = computed(() => this.photos().map((m) => m.attachment!.url));
  reportingMessage = signal<CommunityChatMessage | null>(null);
  reportSubmitting = signal(false);

  /** Rendered rows: the date label on a day change, and whether to show the sender (first of a run). */
  rows = computed(() => {
    let lastDay = '';
    let lastSender = '';
    return this.messages().map((m) => {
      const day = new Date(m.createdAt).toDateString();
      const dateLabel = day !== lastDay ? m.createdAt : null;
      const showSender = dateLabel !== null || m.senderId !== lastSender;
      lastDay = day;
      lastSender = m.senderId;
      return { m, dateLabel, showSender };
    });
  });

  private subs = new Subscription();
  private lastTypingSent = 0;
  private stickToBottom = true;

  get myId(): string | undefined {
    return this.auth.currentUser()?.id;
  }

  ngOnInit(): void {
    const mine = (id: string) => id === this.communityId();

    this.subs.add(this.chat.message$.subscribe((m) => {
      if (!mine(m.communityId)) return;
      this.upsert(m);
      this.clearTyping(m.senderId);
      this.scrollToBottomSoon(m.senderId === this.myId);
      if (m.senderId !== this.myId && this.tabVisible()) this.chat.markRead(m.communityId);
    }));
    this.subs.add(this.chat.updated$.subscribe((m) => {
      if (!mine(m.communityId)) return;
      this.messages.update((l) => l.map((x) => x.id === m.id ? { ...x, ...m, seenCount: x.seenCount } : x));
    }));
    this.subs.add(this.chat.read$.subscribe((e) => {
      if (!mine(e.communityId) || e.readerId === this.myId) return;
      // Own messages the reader has newly caught up on get one more "seen".
      this.messages.update((l) => l.map((m) =>
        m.senderId === this.myId && !m.deletedAt && m.createdAt <= e.readAt && (!e.previousReadAt || m.createdAt > e.previousReadAt)
          ? { ...m, seenCount: m.seenCount + 1 } : m));
    }));
    this.subs.add(this.chat.typing$.subscribe((e) => {
      if (!mine(e.communityId) || e.userId === this.myId) return;
      if (!e.typing) { this.clearTyping(e.userId); return; }
      this.typingUsers.update((map) => new Map(map).set(e.userId, e.displayName || '…'));
      clearTimeout(this.typingTimers.get(e.userId));
      // A lost "stopped typing" event must not leave the indicator stuck.
      this.typingTimers.set(e.userId, setTimeout(() => this.clearTyping(e.userId), 5000));
    }));
    this.subs.add(this.chat.reconnected$.subscribe((id) => { if (mine(id)) this.resync(); }));
    this.subs.add(this.mentionSearch$.pipe(
      debounceTime(150),
      distinctUntilChanged(),
      switchMap((q) => this.chat.mentionable(this.communityId(), q).pipe(catchError(() => of([] as CommunityChatMentionable[])))),
    ).subscribe((list) => { this.mentionOptions.set(list); this.mentionIndex.set(0); }));
    this.open();
  }

  ngOnDestroy(): void {
    this.stopTyping();
    this.subs.unsubscribe();
    for (const t of this.typingTimers.values()) clearTimeout(t);
    this.releasePreview();
  }

  private tabVisible(): boolean {
    return typeof document === 'undefined' || document.visibilityState === 'visible';
  }

  @HostListener('document:visibilitychange')
  onVisibilityChange(): void {
    if (this.tabVisible()) this.chat.markRead(this.communityId());
  }

  private clearTyping(userId: string): void {
    clearTimeout(this.typingTimers.get(userId));
    this.typingTimers.delete(userId);
    if (!this.typingUsers().has(userId)) return;
    this.typingUsers.update((map) => { const next = new Map(map); next.delete(userId); return next; });
  }

  // ── Loading ──
  private open(): void {
    const id = this.communityId();
    this.loading.set(true);
    this.stickToBottom = true;
    this.chat.listMessages(id, { limit: PAGE_SIZE }).subscribe({
      next: (list) => {
        // Keep any live message that arrived while this request was in flight.
        this.messages.update((live) => this.mergeById(list, live));
        this.hasMore.set(list.length >= PAGE_SIZE);
        this.loading.set(false);
        this.scrollToBottomSoon(true);
      },
      error: () => { this.loading.set(false); this.toast.error('communityChat.loadFailed'); },
    });
    this.chat.markRead(id);
  }

  private resync(): void {
    const id = this.communityId();
    const list = this.messages();
    if (list.length === 0) { this.open(); return; }
    const anchor = list[Math.max(0, list.length - PAGE_SIZE)];
    this.chat.listMessages(id, { afterId: anchor.id, limit: RESYNC_LIMIT }).subscribe({
      next: (fresh) => {
        if (fresh.length >= RESYNC_LIMIT) { this.messages.set([]); this.open(); return; }
        this.messages.update((l) => this.mergeById(l, fresh));
        this.scrollToBottomSoon(false);
        if (this.tabVisible()) this.chat.markRead(id);
      },
      error: () => undefined,
    });
  }

  private mergeById(existing: CommunityChatMessage[], incoming: CommunityChatMessage[]): CommunityChatMessage[] {
    const byId = new Map(existing.map((m) => [m.id, m]));
    for (const m of incoming) byId.set(m.id, { ...byId.get(m.id), ...m });
    return [...byId.values()].sort((a, b) => (a.createdAt < b.createdAt ? -1 : a.createdAt > b.createdAt ? 1 : a.id < b.id ? -1 : 1));
  }

  loadEarlier(): void {
    const first = this.messages()[0];
    if (!first || this.loadingMore()) return;
    const el = this.scroller?.nativeElement;
    const prevHeight = el?.scrollHeight ?? 0;
    this.loadingMore.set(true);
    this.chat.listMessages(this.communityId(), { beforeId: first.id, limit: PAGE_SIZE }).subscribe({
      next: (older) => {
        this.messages.update((l) => [...older.filter((o) => !l.some((x) => x.id === o.id)), ...l]);
        this.hasMore.set(older.length >= PAGE_SIZE);
        this.loadingMore.set(false);
        setTimeout(() => { if (el) el.scrollTop = el.scrollHeight - prevHeight; });
      },
      error: () => this.loadingMore.set(false),
    });
  }

  private upsert(m: CommunityChatMessage): void {
    this.messages.update((l) => l.some((x) => x.id === m.id) ? l : [...l, m]);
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

  /** Scrolls to the message a reply points at (when it is in the loaded history). */
  jumpTo(id: string | null | undefined): void {
    if (!id) return;
    const el = this.scroller?.nativeElement.querySelector<HTMLElement>(`[data-mid="${id}"]`);
    if (!el) return;
    el.scrollIntoView({ block: 'center', behavior: 'smooth' });
    el.classList.add('cc__flash');
    setTimeout(() => el.classList.remove('cc__flash'), 1400);
  }

  // ── Text with @mentions highlighted ──
  partsOf(m: CommunityChatMessage): TextPart[] {
    const names = (m.mentions ?? []).filter((x) => x.displayName).map((x) => ({ id: x.id, token: `@${x.displayName}` }));
    if (names.length === 0 || !m.text) return [{ text: m.text, mention: false, mine: false }];
    // Longest names first so "@Ann Marie" wins over "@Ann".
    names.sort((a, b) => b.token.length - a.token.length);
    const parts: TextPart[] = [];
    let rest = m.text;
    while (rest) {
      let hit: { at: number; token: string; id: string } | null = null;
      for (const n of names) {
        const at = rest.indexOf(n.token);
        if (at >= 0 && (!hit || at < hit.at)) hit = { at, token: n.token, id: n.id };
      }
      if (!hit) { parts.push({ text: rest, mention: false, mine: false }); break; }
      if (hit.at > 0) parts.push({ text: rest.slice(0, hit.at), mention: false, mine: false });
      parts.push({ text: hit.token, mention: true, mine: hit.id === this.myId });
      rest = rest.slice(hit.at + hit.token.length);
    }
    return parts;
  }

  mentionsMe(m: CommunityChatMessage): boolean {
    return !!this.myId && m.mentionIds.includes(this.myId) && !m.deletedAt;
  }

  reelTime(ms: number): string {
    const s = Math.round(ms / 1000);
    return `${Math.floor(s / 60)}:${String(s % 60).padStart(2, '0')}`;
  }

  // ── Composer ──
  onInput(value: string): void {
    this.text.set(value);
    this.autosize();
    this.updateMentionQuery();
    const now = Date.now();
    if (value && now - this.lastTypingSent > 2500) {
      this.lastTypingSent = now;
      this.chat.setTyping(this.communityId(), true);
    } else if (!value && this.lastTypingSent) {
      this.stopTyping();
    }
  }

  stopTyping(): void {
    if (!this.lastTypingSent) return;
    this.lastTypingSent = 0;
    this.chat.setTyping(this.communityId(), false);
  }

  onComposerKey(event: KeyboardEvent): void {
    if (this.mentionQuery() !== null && this.mentionOptions().length > 0) {
      if (event.key === 'ArrowDown') { event.preventDefault(); this.mentionIndex.update((i) => (i + 1) % this.mentionOptions().length); return; }
      if (event.key === 'ArrowUp') { event.preventDefault(); this.mentionIndex.update((i) => (i - 1 + this.mentionOptions().length) % this.mentionOptions().length); return; }
      if (event.key === 'Enter' || event.key === 'Tab') { event.preventDefault(); this.pickMention(this.mentionOptions()[this.mentionIndex()]); return; }
    }
    if (event.key === 'Escape' && this.mentionQuery() !== null) { this.mentionQuery.set(null); return; }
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

  /** Looks for an "@word" ending at the caret; opens the suggestion list for it. */
  private updateMentionQuery(): void {
    const el = this.composer?.nativeElement;
    const caret = el?.selectionStart ?? this.text().length;
    const before = this.text().slice(0, caret);
    const match = /(?:^|\s)@([^\s@]{0,30})$/.exec(before);
    if (!match) { this.mentionQuery.set(null); return; }
    this.mentionQuery.set(match[1]);
    this.mentionSearch$.next(match[1]);
  }

  pickMention(user: CommunityChatMentionable | undefined): void {
    if (!user) return;
    const el = this.composer?.nativeElement;
    const caret = el?.selectionStart ?? this.text().length;
    const value = this.text();
    const before = value.slice(0, caret);
    const at = before.lastIndexOf('@');
    if (at < 0) return;
    const name = user.displayName || user.userName;
    const insert = `@${name} `;
    const next = `${value.slice(0, at)}${insert}${value.slice(caret)}`;
    if (next.length > MAX_TEXT) { this.toast.error('communityChat.tooLong'); return; }
    this.chosenMentions.set(user.id, name);
    this.text.set(next);
    this.mentionQuery.set(null);
    setTimeout(() => {
      if (!el) return;
      const pos = at + insert.length;
      el.focus();
      el.setSelectionRange(pos, pos);
      this.autosize();
    });
  }

  /** Ids of chosen mentions whose "@name" is still in the text. */
  private mentionIdsFor(text: string): string[] {
    return [...this.chosenMentions.entries()].filter(([, name]) => text.includes(`@${name}`)).map(([id]) => id);
  }

  addEmoji(emoji: string): void {
    const el = this.composer?.nativeElement;
    const r = insertAtCursor(this.text(), emoji, el?.selectionStart, el?.selectionEnd, MAX_TEXT);
    if (!r) return;
    this.text.set(r.value);
    setTimeout(() => {
      if (!el) return;
      el.focus();
      el.setSelectionRange(r.caret, r.caret);
      this.autosize();
    });
  }

  startReply(m: CommunityChatMessage): void {
    this.menuId.set(null);
    this.replyTarget.set(m);
    setTimeout(() => this.composer?.nativeElement.focus());
  }

  async onFilePicked(event: Event): Promise<void> {
    const input = event.target as HTMLInputElement;
    const file = input.files?.[0];
    input.value = '';
    if (!file) return;
    if (!file.type.startsWith('image/')) { this.toast.error('messages.imageOnly'); return; }
    if (file.size > MAX_IMAGE_BYTES) { this.toast.error('messages.imageTooLarge'); return; }
    this.preparingImage.set(true);
    try {
      const small = await this.imageCompression.compressToTarget(file, CHAT_IMAGE_TARGET_BYTES, CHAT_IMAGE_MAX_DIMENSION);
      this.releasePreview();
      this.pendingImage.set({ file: small, preview: URL.createObjectURL(small), originalBytes: file.size });
      this.pendingFile.set(null);
    } finally {
      this.preparingImage.set(false);
    }
  }

  isImage(m: CommunityChatMessage): boolean {
    return !!m.attachment && (m.attachment.type ?? 'image') === 'image';
  }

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

  /** Chat is locked for this user: switched off, or they were removed from it. */
  locked = computed(() => !this.state().available);

  canSend(): boolean {
    return !this.locked() && !this.sending() && !this.preparingImage()
      && (!!this.text().trim() || !!this.pendingImage() || !!this.pendingFile());
  }

  async send(): Promise<void> {
    if (!this.canSend()) return;
    const id = this.communityId();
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
      const message = await this.chat.send(id, {
        text, attachment, replyToId: this.replyTarget()?.id, mentionIds: this.mentionIdsFor(text),
      });
      this.upsert(message);
      this.text.set('');
      this.replyTarget.set(null);
      this.chosenMentions.clear();
      this.mentionQuery.set(null);
      this.clearImage();
      this.emojiOpen.set(false);
      setTimeout(() => this.autosize());
      this.stopTyping();
      this.scrollToBottomSoon(true);
    } catch (err) {
      const e = err as { error?: { code?: string }; code?: string } | undefined;
      const code = e?.error?.code ?? e?.code;
      this.toast.error(code === 'CHAT_DISABLED' || code === 'CHAT_BANNED' ? 'communityChat.cannotSend'
        : code === 'CHAT_BAD_MENTION' ? 'communityChat.badMention'
        : code === 'UPLOAD_TOO_LARGE' ? 'messages.fileTooLarge'
        : code === 'UPLOAD_INVALID_TYPE' ? 'messages.fileUnsupported' : 'messages.sendFailed');
    } finally {
      this.sending.set(false);
      this.uploadProgress.set(null);
    }
  }

  // ── Expiring attachment links ──
  attachmentUrl(m: CommunityChatMessage): string {
    return this.freshUrls().get(m.id) ?? m.attachment?.url ?? '';
  }

  private fetchFresh(m: CommunityChatMessage, then?: (url: string) => void): void {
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

  onVideoError(m: CommunityChatMessage): void {
    if (!this.freshUrls().has(m.id)) this.fetchFresh(m);
  }

  onFileClick(event: Event, m: CommunityChatMessage): void {
    if (!this.tokenExpiringSoon(this.attachmentUrl(m))) return;
    event.preventDefault();
    this.fetchFresh(m, (url) => window.open(url.startsWith('http') ? url : `${environment.wsUrl}${url}`, '_blank', 'noopener'));
  }

  private tokenExpiringSoon(url: string): boolean {
    try {
      const token = new URL(url, 'http://x').searchParams.get('token');
      const payload = token ? JSON.parse(atob(token.split('.')[1].replace(/-/g, '+').replace(/_/g, '/'))) : null;
      return !!payload?.exp && payload.exp * 1000 - Date.now() < 10 * 60 * 1000;
    } catch {
      return false;
    }
  }

  openPhoto(m: CommunityChatMessage): void {
    const index = this.photos().findIndex((p) => p.id === m.id);
    if (index < 0) return;
    this.viewerIndex.set(index);
    this.viewerOpen.set(true);
  }

  // ── Menus ──
  toggleMenu(id: string, event: Event): void {
    event.stopPropagation();
    this.menuId.set(this.menuId() === id ? null : id);
  }

  toggleHeadMenu(event: Event): void {
    event.stopPropagation();
    this.headMenuOpen.set(!this.headMenuOpen());
  }

  @HostListener('document:click')
  @HostListener('document:keydown.escape')
  closeMenu(): void {
    if (this.menuId()) this.menuId.set(null);
    if (this.headMenuOpen()) this.headMenuOpen.set(false);
    if (this.attachMenuOpen()) this.attachMenuOpen.set(false);
  }

  toggleMute(): void {
    const next = !this.state().muted;
    this.headMenuOpen.set(false);
    this.chat.setMuted(this.communityId(), next).subscribe({
      next: () => { this.stateChange.emit({ muted: next }); this.toast.success(next ? 'messages.mutedToast' : 'messages.unmutedToast'); },
      error: () => this.toast.error('messages.updateFailed'),
    });
  }

  turnOff(): void {
    this.headMenuOpen.set(false);
    if (!window.confirm(this.translate.instant('communityChat.turnOffConfirm'))) return;
    this.chat.setChatEnabled(this.communityId(), false).subscribe({
      next: () => { this.stateChange.emit({ chatEnabled: false, available: false, reason: 'DISABLED' }); this.toast.success('communityChat.turnedOff'); },
      error: () => this.toast.error('messages.updateFailed'),
    });
  }

  // ── Edit / delete / moderate ──
  canEdit(m: CommunityChatMessage): boolean {
    return m.senderId === this.myId && !m.deletedAt && !!m.text;
  }

  canDelete(m: CommunityChatMessage): boolean {
    return !m.deletedAt && (m.senderId === this.myId || this.state().isModerator);
  }

  startEdit(m: CommunityChatMessage): void {
    this.confirmDeleteId.set(null);
    this.menuId.set(null);
    this.editingId.set(m.id);
    this.editText.set(m.text);
  }

  cancelEdit(): void {
    this.editingId.set(null);
  }

  saveEdit(m: CommunityChatMessage): void {
    const text = this.editText().trim();
    if (!text) return;
    if (text === m.text) { this.cancelEdit(); return; }
    // Keep the mentions whose "@name" survived the edit.
    const kept = (m.mentions ?? []).filter((x) => x.displayName && text.includes(`@${x.displayName}`)).map((x) => x.id);
    this.chat.editMessage(this.communityId(), m.id, text, kept).subscribe({
      next: (u) => { this.messages.update((l) => l.map((x) => x.id === u.id ? { ...x, ...u, seenCount: x.seenCount } : x)); this.cancelEdit(); },
      error: () => this.toast.error('messages.updateFailed'),
    });
  }

  askDelete(m: CommunityChatMessage): void {
    this.cancelEdit();
    this.menuId.set(null);
    this.confirmDeleteId.set(m.id);
  }

  confirmDelete(m: CommunityChatMessage): void {
    this.chat.deleteMessage(this.communityId(), m.id).subscribe({
      next: (u) => {
        this.messages.update((l) => l.map((x) => x.id === u.id ? { ...x, ...u, seenCount: x.seenCount } : x));
        this.confirmDeleteId.set(null);
        if (this.replyTarget()?.id === m.id) this.replyTarget.set(null);
      },
      error: () => { this.confirmDeleteId.set(null); this.toast.error('messages.updateFailed'); },
    });
  }

  /** Owner / admin: take a member out of this chat (they stay in the community). */
  removeFromChat(m: CommunityChatMessage): void {
    this.menuId.set(null);
    const name = m.sender.displayName ?? '';
    if (!window.confirm(this.translate.instant('communityChat.removeMemberConfirm', { name }))) return;
    this.chat.banMember(this.communityId(), m.senderId).subscribe({
      next: () => this.toast.success('communityChat.memberRemoved'),
      error: () => this.toast.error('messages.updateFailed'),
    });
  }

  // ── Seen by ──
  showSeen(m: CommunityChatMessage): void {
    this.seenFor.set(m);
    this.seenList.set(null);
    this.chat.seenBy(this.communityId(), m.id).subscribe({
      next: (list) => this.seenList.set(list),
      error: () => { this.seenList.set([]); },
    });
  }

  closeSeen(): void {
    this.seenFor.set(null);
  }

  // ── Report ──
  openReport(m: CommunityChatMessage): void {
    this.menuId.set(null);
    this.reportingMessage.set(m);
  }

  submitReport(e: { reason: ReportReason; details?: string }): void {
    const m = this.reportingMessage();
    if (!m || this.reportSubmitting()) return;
    this.reportSubmitting.set(true);
    this.reports.createReport('COMMUNITY_CHAT_MESSAGE', m.id, e.reason, e.details).subscribe({
      next: () => { this.reportSubmitting.set(false); this.reportingMessage.set(null); this.toast.success('shared.report.toastSubmitted'); },
      error: (err) => {
        this.reportSubmitting.set(false);
        if (err?.status === 409) { this.reportingMessage.set(null); this.toast.success('shared.report.toastSubmitted'); return; }
        this.toast.error('shared.report.toastFailed');
      },
    });
  }
}

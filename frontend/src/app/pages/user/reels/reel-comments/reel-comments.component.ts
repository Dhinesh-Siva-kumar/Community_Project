import { Component, ElementRef, HostListener, ViewChild, effect, inject, input, output, signal } from '@angular/core';
import { FormsModule } from '@angular/forms';
import { RouterLink } from '@angular/router';
import { TranslatePipe } from '@ngx-translate/core';
import { Reel, ReelComment } from '../../../../core/models';
import { ReelService } from '../../../../core/services/reel.service';
import { AuthService } from '../../../../core/services/auth.service';
import { AuthPromptService } from '../../../../core/services/auth-prompt.service';
import { RelativeTimeService } from '../../../../core/services/relative-time.service';
import { ReportService } from '../../../../core/services/report.service';
import { ToastService } from '../../../../core/services/toast.service';
import { WritingService } from '../../../../core/services/writing.service';
import { ImageUrlPipe } from '../../../../shared/pipes/image-url.pipe';
import { ScrollLockDirective } from '../../../../shared/directives/scroll-lock.directive';
import { EmojiPickerComponent } from '../../../../shared/components/emoji-picker/emoji-picker.component';
import { insertAtCursor } from '../../../../shared/utils/insert-at-cursor';

/**
 * Comments for one reel, as a bottom sheet on phones and a side panel on
 * desktop. Opens whenever `reel` is set; the parent clears it on `closed`.
 * Follows the app's modal pattern (an `@if` overlay + appScrollLock) rather
 * than a dialog library.
 */
@Component({
  selector: 'app-reel-comments',
  standalone: true,
  imports: [FormsModule, RouterLink, TranslatePipe, ImageUrlPipe, ScrollLockDirective, EmojiPickerComponent],
  templateUrl: './reel-comments.component.html',
  styleUrls: ['./reel-comments.component.scss'],
})
export class ReelCommentsComponent {
  private reelService = inject(ReelService);
  private auth = inject(AuthService);
  private authPrompt = inject(AuthPromptService);
  private relativeTime = inject(RelativeTimeService);
  private reportService = inject(ReportService);
  private toast = inject(ToastService);
  private writingService = inject(WritingService);

  readonly reel = input<Reel | null>(null);
  readonly closed = output<void>();
  /** The reel's comment total after an add/delete, so the feed can update its counter. */
  readonly countChange = output<number>();

  comments = signal<ReelComment[]>([]);
  total = signal(0);
  loading = signal(false);
  loadingMore = signal(false);
  loadFailed = signal(false);
  nextCursor = signal<string | null>(null);
  draft = signal('');
  sending = signal(false);
  /** Comment id awaiting a second tap to confirm deletion. */
  confirmingDelete = signal<string | null>(null);
  deleting = signal<string | null>(null);
  private confirmDeleteTimer?: ReturnType<typeof setTimeout>;

  // ── Fix grammar ──────────────────────────────────────────────────────────
  fixingGrammar = signal(false);
  grammarUndo = signal<string | null>(null);
  grammarError = signal<string | null>(null);
  grammarNoChange = signal(false);

  isAuthenticated = this.auth.isAuthenticated;
  maxLength = () => this.reelService.config()?.commentMaxLength ?? 1000;

  constructor() {
    // Load whenever a different reel is opened.
    effect(() => {
      const reel = this.reel();
      if (reel) this.load(reel.id);
    });
  }

  private load(reelId: string): void {
    this.comments.set([]);
    this.nextCursor.set(null);
    this.draft.set('');
    clearTimeout(this.confirmDeleteTimer);
    this.confirmingDelete.set(null);
    this.grammarUndo.set(null);
    this.grammarError.set(null);
    this.grammarNoChange.set(false);
    this.loadFailed.set(false);
    this.loading.set(true);
    this.reelService.getComments(reelId).subscribe({
      next: (page) => {
        if (this.reel()?.id !== reelId) return;
        this.comments.set(page.data);
        this.nextCursor.set(page.nextCursor);
        this.total.set(page.total);
        this.loading.set(false);
      },
      error: () => {
        this.loadFailed.set(true);
        this.loading.set(false);
      },
    });
  }

  retry(): void {
    const reel = this.reel();
    if (reel) this.load(reel.id);
  }

  loadMore(): void {
    const reel = this.reel();
    const cursor = this.nextCursor();
    if (!reel || !cursor || this.loadingMore()) return;
    this.loadingMore.set(true);
    this.reelService.getComments(reel.id, cursor).subscribe({
      next: (page) => {
        this.comments.update((list) => [...list, ...page.data]);
        this.nextCursor.set(page.nextCursor);
        this.loadingMore.set(false);
      },
      error: () => this.loadingMore.set(false),
    });
  }

  submit(): void {
    const reel = this.reel();
    const content = this.draft().trim();
    if (!reel || !content || this.sending()) return;
    if (!this.isAuthenticated()) {
      this.authPrompt.prompt();
      return;
    }

    this.sending.set(true);
    this.reelService.addComment(reel.id, content).subscribe({
      next: (comment) => {
        this.comments.update((list) => [comment, ...list]);
        this.total.set(comment.commentCount);
        this.countChange.emit(comment.commentCount);
        this.draft.set('');
        this.sending.set(false);
      },
      error: (err) => {
        this.toast.error(err?.status === 429 ? 'user.reels.toast.slowDown' : 'user.reels.toast.commentFailed');
        this.sending.set(false);
      },
    });
  }

  /** Two-step delete: first tap asks, second tap deletes. The ask auto-resets after 4s. */
  requestDelete(comment: ReelComment): void {
    clearTimeout(this.confirmDeleteTimer);
    if (this.confirmingDelete() !== comment.id) {
      this.confirmingDelete.set(comment.id);
      this.confirmDeleteTimer = setTimeout(() => this.confirmingDelete.set(null), 4000);
      return;
    }
    this.deleting.set(comment.id);
    this.reelService.deleteComment(comment.id).subscribe({
      next: (res) => {
        this.comments.update((list) => list.filter((c) => c.id !== comment.id));
        this.total.set(res.commentCount);
        this.countChange.emit(res.commentCount);
        this.deleting.set(null);
        this.confirmingDelete.set(null);
      },
      error: () => {
        this.toast.error('user.reels.toast.actionFailed');
        this.deleting.set(null);
        this.confirmingDelete.set(null);
      },
    });
  }

  fixGrammar(): void {
    const text = this.draft().trim();
    if (!text || this.fixingGrammar()) return;
    this.grammarError.set(null);
    this.grammarNoChange.set(false);
    this.fixingGrammar.set(true);
    this.writingService.fixGrammar(text).subscribe({
      next: ({ corrected, changed }) => {
        this.fixingGrammar.set(false);
        if (changed) {
          this.grammarUndo.set(this.draft());
          this.draft.set(corrected);
        } else {
          this.grammarNoChange.set(true);
        }
      },
      error: () => {
        this.fixingGrammar.set(false);
        this.grammarError.set('shared.writing.unavailable');
      },
    });
  }

  undoGrammar(): void {
    const previous = this.grammarUndo();
    if (previous === null) return;
    this.draft.set(previous);
    this.grammarUndo.set(null);
  }

  report(comment: ReelComment): void {
    if (!this.isAuthenticated()) {
      this.authPrompt.prompt();
      return;
    }
    this.reportService.createReport('REEL_COMMENT', comment.id, 'INAPPROPRIATE_CONTENT').subscribe({
      next: () => this.toast.success('shared.report.toastSubmitted'),
      error: (err) =>
        err?.status === 409 ? this.toast.info('user.reels.toast.alreadyReported') : this.toast.error('shared.report.toastFailed'),
    });
  }

  close(): void {
    this.closed.emit();
  }

  @HostListener('document:keydown.escape')
  onEscape(): void {
    // Escape first closes the emoji picker, then the panel.
    if (this.emojiOpen()) return;
    if (this.reel()) this.close();
  }

  @ViewChild('commentInput') commentInput?: ElementRef<HTMLInputElement>;
  emojiOpen = signal(false);

  addEmoji(emoji: string): void {
    const el = this.commentInput?.nativeElement;
    const r = insertAtCursor(this.draft(), emoji, el?.selectionStart, el?.selectionEnd, this.maxLength());
    if (!r) return;
    this.draft.set(r.value);
    setTimeout(() => {
      el?.focus();
      el?.setSelectionRange(r.caret, r.caret);
    });
  }

  onDraft(value: string): void {
    this.draft.set(value);
    this.grammarUndo.set(null);
    this.grammarError.set(null);
    this.grammarNoChange.set(false);
  }

  /** Tapping the composer counts as "tapped elsewhere" for a pending delete confirmation. */
  resetDeleteConfirm(): void {
    clearTimeout(this.confirmDeleteTimer);
    this.confirmingDelete.set(null);
  }

  name(comment: ReelComment): string {
    return comment.user.displayName || comment.user.userName;
  }

  isOwn(comment: ReelComment): boolean {
    return comment.user.id === this.auth.currentUser()?.id;
  }

  when(comment: ReelComment): string {
    return this.relativeTime.short(comment.createdAt);
  }
}

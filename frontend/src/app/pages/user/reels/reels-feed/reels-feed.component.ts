import {
  AfterViewInit,
  Component,
  ElementRef,
  HostListener,
  OnDestroy,
  OnInit,
  QueryList,
  ViewChild,
  ViewChildren,
  computed,
  inject,
  signal,
} from '@angular/core';
import { ActivatedRoute, Router, RouterLink } from '@angular/router';
import { TranslatePipe, TranslateService } from '@ngx-translate/core';
import { of } from 'rxjs';
import { catchError } from 'rxjs/operators';
import { Reel, ReelFeedTab } from '../../../../core/models';
import { ReelService } from '../../../../core/services/reel.service';
import { UserService } from '../../../../core/services/user.service';
import { AuthService } from '../../../../core/services/auth.service';
import { AuthPromptService } from '../../../../core/services/auth-prompt.service';
import { LayoutService } from '../../../../core/services/layout.service';
import { ReportService } from '../../../../core/services/report.service';
import { ShareService } from '../../../../core/services/share.service';
import { ToastService } from '../../../../core/services/toast.service';
import { ImageUrlPipe } from '../../../../shared/pipes/image-url.pipe';
import { ShareModalComponent } from '../../../../shared/components/share-modal/share-modal.component';
import { ReportModalComponent } from '../../../../shared/components/report-modal/report-modal.component';
import { ReelUploadBannerComponent } from '../../../../shared/components/reel-upload-banner/reel-upload-banner.component';
import { ReportReason } from '../../../../shared/constants/report-reasons';
import { ReelFitMode, reelFitMode } from '../../../../shared/utils/reel-fit';
import { ReelCommentsComponent } from '../reel-comments/reel-comments.component';

const MUTE_KEY = 'reels.muted';

/**
 * Full-screen vertical reels feed.
 *
 * - One reel per screen (CSS scroll-snap); an IntersectionObserver decides
 *   which one is "active". Only the active reel plays.
 * - Only the active reel and its two neighbours get a real <video>; the rest
 *   show their cover image, so scrolling a long feed does not hold dozens of
 *   decoders or download videos nobody watches.
 * - Playback starts muted: browsers refuse to autoplay with sound until the
 *   visitor has interacted with the page. Unmuting is remembered for the tab.
 */
@Component({
  selector: 'app-reels-feed',
  standalone: true,
  imports: [RouterLink, TranslatePipe, ImageUrlPipe, ShareModalComponent, ReportModalComponent, ReelCommentsComponent, ReelUploadBannerComponent],
  templateUrl: './reels-feed.component.html',
  styleUrls: ['./reels-feed.component.scss'],
})
export class ReelsFeedComponent implements OnInit, AfterViewInit, OnDestroy {
  private reelService = inject(ReelService);
  private users = inject(UserService);
  private auth = inject(AuthService);
  private authPrompt = inject(AuthPromptService);
  private layout = inject(LayoutService);
  private reportService = inject(ReportService);
  private shareService = inject(ShareService);
  private toast = inject(ToastService);
  private translate = inject(TranslateService);
  private route = inject(ActivatedRoute);
  private router = inject(Router);

  @ViewChild('scroller') private scroller?: ElementRef<HTMLElement>;
  @ViewChildren('slide') private slides?: QueryList<ElementRef<HTMLElement>>;

  readonly tabs: { id: ReelFeedTab; label: string }[] = [
    { id: 'forYou', label: 'user.reels.tabs.forYou' },
    { id: 'trending', label: 'user.reels.tabs.trending' },
    { id: 'latest', label: 'user.reels.tabs.latest' },
  ];

  /** `/user/reels` normally; `/admin/reels/watch` when the admin console reuses this page (see app.routes.ts). */
  base = (this.route.snapshot.data['base'] as string | undefined) ?? '/user/reels';

  config = this.reelService.config;
  tab = signal<ReelFeedTab>('forYou');
  reels = signal<Reel[]>([]);
  loading = signal(true);
  loadingMore = signal(false);
  loadFailed = signal(false);
  nextCursor = signal<string | null>(null);
  activeIndex = signal(0);
  paused = signal(false);
  /** Playback position of the active reel, 0-100, for the top progress line. */
  progress = signal(0);
  muted = signal(this.readMuted());
  online = signal(typeof navigator === 'undefined' ? true : navigator.onLine);
  /** Ids whose <video> failed to load or play. */
  playbackErrors = signal<Set<string>>(new Set());
  /** Reel whose "more info" panel (full caption, hashtags, category, music) is open. */
  moreInfoFor = signal<string | null>(null);
  busy = signal<Set<string>>(new Set());

  commentsFor = signal<Reel | null>(null);
  shareFor = signal<Reel | null>(null);
  reportFor = signal<Reel | null>(null);
  reportSubmitting = signal(false);

  isAuthenticated = this.auth.isAuthenticated;
  activeReel = computed<Reel | null>(() => this.reels()[this.activeIndex()] ?? null);
  shareUrl = computed(() => {
    const reel = this.shareFor();
    return reel ? this.shareService.getShareUrl('reel', reel.id) : '';
  });

  private observer?: IntersectionObserver;
  /** Reel opened from a share link / profile grid — pinned to the top of the feed. */
  private pinnedId: string | null = null;
  // Watch-time bookkeeping for the active reel.
  private watching: { id: string; watchedMs: number; lastTime: number; completed: boolean } | null = null;
  /** Pending single-tap, cancelled (and turned into a like) if a second tap arrives first. */
  private tapTimer: ReturnType<typeof setTimeout> | null = null;
  /** Reel whose heart animation is showing (double-tap-to-like feedback). */
  showHeart = signal<string | null>(null);
  private heartTimer: ReturnType<typeof setTimeout> | null = null;
  // Drives `progress` every frame instead of relying on the sparse `timeupdate`
  // event, so the bottom progress line fills smoothly instead of in visible steps.
  private progressRafId: number | null = null;

  ngOnInit(): void {
    this.layout.immersive.set(true);
    this.reelService.loadConfig().subscribe((config) => {
      if (!config?.enabled) {
        this.router.navigate(['/home']);
        return;
      }
      this.pinnedId = this.route.snapshot.paramMap.get('id');
      this.reload();
    });
  }

  ngAfterViewInit(): void {
    this.slides?.changes.subscribe(() => this.observeSlides());
    this.startProgressLoop();
  }

  ngOnDestroy(): void {
    this.flushView();
    this.observer?.disconnect();
    this.stopProgressLoop();
    if (this.tapTimer) clearTimeout(this.tapTimer);
    if (this.heartTimer) clearTimeout(this.heartTimer);
    // Release every decoder/network connection when leaving the feed.
    this.videos().forEach((video) => {
      video.pause();
      video.removeAttribute('src');
      video.load();
    });
    this.layout.immersive.set(false);
  }

  // ── Loading ──────────────────────────────────────────────────────────────

  selectTab(tab: ReelFeedTab): void {
    if (tab === this.tab() && !this.loadFailed()) return;
    this.pinnedId = null;
    this.tab.set(tab);
    this.reload();
  }

  reload(): void {
    this.flushView();
    this.loading.set(true);
    this.loadFailed.set(false);
    this.reels.set([]);
    this.nextCursor.set(null);
    this.activeIndex.set(0);
    this.paused.set(false);
    this.progress.set(0);

    const pinned$ = this.pinnedId ? this.reelService.getReel(this.pinnedId).pipe(catchError(() => of(null))) : of(null);
    pinned$.subscribe((pinned) => {
      if (this.pinnedId && !pinned) this.toast.error('user.reels.toast.notAvailable');
      this.reelService.getFeed(this.tab()).subscribe({
        next: (page) => {
          const rest = pinned ? page.data.filter((r) => r.id !== pinned.id) : page.data;
          this.reels.set(pinned ? [pinned, ...rest] : rest);
          this.nextCursor.set(page.nextCursor);
          this.loading.set(false);
        },
        error: () => {
          this.reels.set(pinned ? [pinned] : []);
          this.loadFailed.set(!pinned);
          this.loading.set(false);
        },
      });
    });
  }

  private loadMore(): void {
    const cursor = this.nextCursor();
    if (!cursor || this.loadingMore()) return;
    this.loadingMore.set(true);
    this.reelService.getFeed(this.tab(), cursor).subscribe({
      next: (page) => {
        const known = new Set(this.reels().map((r) => r.id));
        this.reels.update((list) => [...list, ...page.data.filter((r) => !known.has(r.id))]);
        this.nextCursor.set(page.nextCursor);
        this.loadingMore.set(false);
      },
      // Recoverable: the next scroll towards the end tries again.
      error: () => this.loadingMore.set(false),
    });
  }

  // ── Active-reel tracking and playback ────────────────────────────────────

  private observeSlides(): void {
    const root = this.scroller?.nativeElement;
    if (!root || typeof IntersectionObserver === 'undefined') return;
    this.observer?.disconnect();
    this.observer = new IntersectionObserver(
      (entries) => {
        for (const entry of entries) {
          if (!entry.isIntersecting) continue;
          const index = Number((entry.target as HTMLElement).dataset['index']);
          if (!Number.isNaN(index) && index !== this.activeIndex()) this.activate(index);
        }
      },
      { root, threshold: 0.6 },
    );
    this.slides?.forEach((slide) => this.observer!.observe(slide.nativeElement));
    // First render (or a reload): start the reel that is on screen.
    queueMicrotask(() => this.syncPlayback());
  }

  private activate(index: number): void {
    this.flushView();
    this.activeIndex.set(index);
    this.paused.set(false);
    this.moreInfoFor.set(null);
    this.progress.set(0);
    if (index >= this.reels().length - 3) this.loadMore();
    // The neighbouring <video> elements are created by this change; wait a tick.
    setTimeout(() => this.syncPlayback());
  }

  /** Whether this slide gets a real <video> (active reel ± 1). */
  shouldLoad(index: number): boolean {
    return Math.abs(index - this.activeIndex()) <= 1;
  }

  /** 'cover' fills the player edge-to-edge; 'contain' shows the whole frame over a blurred backdrop. */
  fitMode(reel: Reel): ReelFitMode {
    return reelFitMode(reel.width, reel.height);
  }

  private videos(): HTMLVideoElement[] {
    return Array.from(this.scroller?.nativeElement.querySelectorAll<HTMLVideoElement>('video') ?? []);
  }

  private videoFor(reelId: string): HTMLVideoElement | undefined {
    return this.videos().find((v) => v.dataset['reel'] === reelId);
  }

  /** Reads the active video's currentTime every animation frame so the progress line fills smoothly. */
  private startProgressLoop(): void {
    if (this.progressRafId !== null || typeof requestAnimationFrame === 'undefined') return;
    const tick = (): void => {
      const reel = this.activeReel();
      const video = reel ? this.videoFor(reel.id) : undefined;
      if (video && !video.paused && video.duration) {
        this.progress.set((video.currentTime / video.duration) * 100);
      }
      this.progressRafId = requestAnimationFrame(tick);
    };
    this.progressRafId = requestAnimationFrame(tick);
  }

  private stopProgressLoop(): void {
    if (this.progressRafId !== null) {
      cancelAnimationFrame(this.progressRafId);
      this.progressRafId = null;
    }
  }

  /** Plays the active reel and stops every other one. */
  private syncPlayback(): void {
    const active = this.activeReel();
    for (const video of this.videos()) {
      if (active && video.dataset['reel'] === active.id) {
        video.muted = this.muted();
        if (this.paused()) continue;
        video.play().catch(() => {
          // Autoplay refused (usually: sound without a prior gesture). Retry
          // muted once; if that is refused too, show the play button.
          if (!video.muted) {
            video.muted = true;
            this.muted.set(true);
            video.play().catch(() => this.paused.set(true));
          } else {
            this.paused.set(true);
          }
        });
      } else {
        video.pause();
        if (video.currentTime > 0) video.currentTime = 0;
      }
    }
    if (active && this.watching?.id !== active.id) {
      this.watching = { id: active.id, watchedMs: 0, lastTime: 0, completed: false };
    }
  }

  togglePlay(reel: Reel): void {
    const video = this.videoFor(reel.id);
    if (!video) return;
    if (video.paused) {
      this.paused.set(false);
      video.play().catch(() => this.paused.set(true));
    } else {
      video.pause();
      this.paused.set(true);
    }
  }

  /**
   * Disambiguates a single tap (play/pause, after a short delay to see if a
   * second tap follows) from a double tap (like + heart), the same idea as
   * the mobile app's `_doubleTapLike`.
   */
  onStageTap(reel: Reel): void {
    if (this.tapTimer) {
      clearTimeout(this.tapTimer);
      this.tapTimer = null;
      this.doubleTapLike(reel);
    } else {
      this.tapTimer = setTimeout(() => {
        this.tapTimer = null;
        this.togglePlay(reel);
      }, 250);
    }
  }

  private doubleTapLike(reel: Reel): void {
    if (!reel.isLiked) this.toggleLike(reel);
    this.showHeart.set(reel.id);
    if (this.heartTimer) clearTimeout(this.heartTimer);
    this.heartTimer = setTimeout(() => this.showHeart.set(null), 750);
  }

  toggleMute(event: Event): void {
    event.stopPropagation();
    const muted = !this.muted();
    this.muted.set(muted);
    this.videos().forEach((video) => (video.muted = muted));
    try {
      sessionStorage.setItem(MUTE_KEY, String(muted));
    } catch {
      // storage unavailable — the choice simply lasts for this page view
    }
  }

  private readMuted(): boolean {
    try {
      return sessionStorage.getItem(MUTE_KEY) !== 'false';
    } catch {
      return true;
    }
  }

  onTimeUpdate(reel: Reel, event: Event): void {
    const video = event.target as HTMLVideoElement;
    if (this.watching?.id !== reel.id) return;
    const time = video.currentTime;
    const delta = time - this.watching.lastTime;
    // Count real playback only — a seek or a loop restart is not watch time.
    if (delta > 0 && delta < 1.5) this.watching.watchedMs += delta * 1000;
    this.watching.lastTime = time;
  }

  /** Loops manually (no `loop` attribute) so reaching the end can be recorded. */
  onEnded(reel: Reel, event: Event): void {
    if (this.watching?.id === reel.id) {
      this.watching.completed = true;
      this.watching.lastTime = 0;
      this.progress.set(0);
    }
    const video = event.target as HTMLVideoElement;
    video.currentTime = 0;
    if (!this.paused()) video.play().catch(() => this.paused.set(true));
  }

  onVideoError(reel: Reel): void {
    this.playbackErrors.update((set) => new Set(set).add(reel.id));
  }

  retryPlayback(reel: Reel, event: Event): void {
    event.stopPropagation();
    this.playbackErrors.update((set) => {
      const next = new Set(set);
      next.delete(reel.id);
      return next;
    });
    setTimeout(() => {
      this.videoFor(reel.id)?.load();
      this.syncPlayback();
    });
  }

  /** Sends what was watched of the reel that is being left. */
  private flushView(): void {
    const watched = this.watching;
    this.watching = null;
    if (!watched || watched.watchedMs < 500) return;
    this.reelService.recordView(watched.id, watched.watchedMs, watched.completed);
  }

  /**
   * Same as `flushView`, for the moment the tab actually closes: a normal
   * HttpClient request made here would be aborted before it lands, so this
   * uses a `keepalive` fetch instead. Does not clear `this.watching` — the
   * tab closing means there is nothing left to keep tracking anyway.
   */
  @HostListener('window:pagehide')
  onPageHide(): void {
    const watched = this.watching;
    if (!watched || watched.watchedMs < 500) return;
    this.reelService.recordViewOnUnload(watched.id, watched.watchedMs, watched.completed);
  }

  // ── Keyboard / connectivity ──────────────────────────────────────────────

  @HostListener('document:keydown', ['$event'])
  onKeydown(event: KeyboardEvent): void {
    if (this.commentsFor() || this.shareFor() || this.reportFor()) return;
    const target = event.target as HTMLElement | null;
    if (target && /^(INPUT|TEXTAREA|SELECT)$/.test(target.tagName)) return;

    if (event.key === 'ArrowDown' || event.key === 'ArrowUp') {
      event.preventDefault();
      this.scrollTo(this.activeIndex() + (event.key === 'ArrowDown' ? 1 : -1));
    } else if (event.key === ' ' || event.key === 'k') {
      const reel = this.activeReel();
      if (reel) {
        event.preventDefault();
        this.togglePlay(reel);
      }
    } else if (event.key === 'm') {
      this.toggleMute(event);
    }
  }

  scrollTo(index: number): void {
    const slide = this.slides?.get(Math.max(0, Math.min(index, this.reels().length - 1)));
    slide?.nativeElement.scrollIntoView({ behavior: 'smooth', block: 'start' });
  }

  @HostListener('window:online')
  onOnline(): void {
    this.online.set(true);
    if (this.loadFailed()) this.reload();
  }

  @HostListener('window:offline')
  onOffline(): void {
    this.online.set(false);
  }

  /** Pause when the tab is hidden; nobody is watching. */
  @HostListener('document:visibilitychange')
  onVisibilityChange(): void {
    const reel = this.activeReel();
    if (!reel) return;
    const video = this.videoFor(reel.id);
    if (document.hidden) video?.pause();
    else if (!this.paused()) video?.play().catch(() => this.paused.set(true));
  }

  // ── Engagement ───────────────────────────────────────────────────────────

  private requireAccount(): boolean {
    if (this.isAuthenticated()) return true;
    this.authPrompt.prompt();
    return false;
  }

  private patch(id: string, change: (reel: Reel) => Reel): void {
    this.reels.update((list) => list.map((r) => (r.id === id ? change(r) : r)));
  }

  /** Follow/unfollow affects every reel by that creator currently in the feed, not just the one in view. */
  private patchByAuthor(authorId: string, change: (reel: Reel) => Reel): void {
    this.reels.update((list) => list.map((r) => (r.user.id === authorId ? change(r) : r)));
  }

  private setBusy(key: string, on: boolean): void {
    this.busy.update((set) => {
      const next = new Set(set);
      if (on) next.add(key);
      else next.delete(key);
      return next;
    });
  }

  toggleLike(reel: Reel, event?: Event): void {
    event?.stopPropagation();
    const key = `like:${reel.id}`;
    if (!this.requireAccount() || this.busy().has(key)) return;

    const liked = !reel.isLiked;
    const apply = (isLiked: boolean, likes: number) =>
      this.patch(reel.id, (r) => ({ ...r, isLiked, counts: { ...r.counts, likes: Math.max(0, likes) } }));

    // Optimistic, rolled back if the server disagrees.
    apply(liked, reel.counts.likes + (liked ? 1 : -1));
    this.setBusy(key, true);
    (liked ? this.reelService.like(reel.id) : this.reelService.unlike(reel.id)).subscribe({
      next: (res) => {
        apply(liked, res.likeCount);
        this.setBusy(key, false);
      },
      error: (err) => {
        // 409 (already liked) / 404 (already unliked) mean the server is
        // already in the state the user asked for — keep it.
        const settled = (liked && err?.status === 409) || (!liked && err?.status === 404);
        if (!settled) {
          apply(reel.isLiked, reel.counts.likes);
          this.toast.error('user.reels.toast.actionFailed');
        }
        this.setBusy(key, false);
      },
    });
  }

  toggleSave(reel: Reel, event?: Event): void {
    event?.stopPropagation();
    const key = `save:${reel.id}`;
    if (!this.requireAccount() || this.busy().has(key)) return;

    const saved = !reel.isSaved;
    this.patch(reel.id, (r) => ({ ...r, isSaved: saved }));
    this.setBusy(key, true);
    (saved ? this.reelService.save(reel.id) : this.reelService.unsave(reel.id)).subscribe({
      next: () => {
        this.toast.success(saved ? 'user.reels.toast.saved' : 'user.reels.toast.unsaved');
        this.setBusy(key, false);
      },
      error: (err) => {
        const settled = (saved && err?.status === 409) || (!saved && err?.status === 404);
        if (!settled) {
          this.patch(reel.id, (r) => ({ ...r, isSaved: reel.isSaved }));
          this.toast.error('user.reels.toast.actionFailed');
        }
        this.setBusy(key, false);
      },
    });
  }

  /**
   * Follow/request-to-follow the reel's creator. Hidden entirely once
   * accepted (Instagram hides the button the moment you follow someone) —
   * so this only ever has to handle NONE -> follow and PENDING -> cancel.
   */
  toggleFollow(reel: Reel, event?: Event): void {
    event?.stopPropagation();
    if (!this.requireAccount()) return;
    const authorId = reel.user.id;
    const key = `follow:${authorId}`;
    if (this.busy().has(key) || reel.user.followStatus === 'ACCEPTED') return;

    const requesting = reel.user.followStatus === 'NONE';
    this.setBusy(key, true);
    (requesting ? this.users.followMember(authorId) : this.users.unfollowMember(authorId)).subscribe({
      next: (r) => {
        this.patchByAuthor(authorId, (x) => ({
          ...x,
          user: { ...x.user, followStatus: r.followStatus, isFollowing: r.followStatus === 'ACCEPTED' },
        }));
        this.setBusy(key, false);
        if (requesting) this.toast.success(r.followStatus === 'PENDING' ? 'profile.public.follow.requestSent' : 'profile.public.follow.nowFollowing');
      },
      error: () => { this.setBusy(key, false); this.toast.error('profile.public.actionFailed'); },
    });
  }

  openComments(reel: Reel, event?: Event): void {
    event?.stopPropagation();
    this.commentsFor.set(reel);
  }

  onCommentCount(count: number): void {
    const reel = this.commentsFor();
    if (reel) this.patch(reel.id, (r) => ({ ...r, counts: { ...r.counts, comments: count } }));
  }

  openShare(reel: Reel, event?: Event): void {
    event?.stopPropagation();
    this.shareFor.set(reel);
    this.sharedOutside = false;
  }

  /** Copy link / WhatsApp / other apps count once per popup; each chat send was already counted by the server. */
  private sharedOutside = false;

  onShared(channel: 'copy' | 'whatsapp' | 'other' | 'chat'): void {
    const reel = this.shareFor();
    if (!reel) return;
    if (channel !== 'chat') {
      if (this.sharedOutside) return;
      this.sharedOutside = true;
      this.reelService.recordShare(reel.id);
    }
    this.patch(reel.id, (r) => ({ ...r, counts: { ...r.counts, shares: r.counts.shares + 1 } }));
  }

  openReport(reel: Reel, event?: Event): void {
    event?.stopPropagation();
    if (this.requireAccount()) this.reportFor.set(reel);
  }

  submitReport(payload: { reason: ReportReason; details?: string }, modal: ReportModalComponent): void {
    const reel = this.reportFor();
    if (!reel || this.reportSubmitting()) return;
    this.reportSubmitting.set(true);
    this.reportService.createReport('REEL', reel.id, payload.reason, payload.details).subscribe({
      next: () => {
        this.toast.success('shared.report.toastSubmitted');
        this.finishReport(modal);
      },
      error: (err) => {
        // Reporting the same reel twice is not an error worth alarming anyone about.
        if (err?.status === 409) this.toast.info('user.reels.toast.alreadyReported');
        else this.toast.error('shared.report.toastFailed');
        this.finishReport(modal);
      },
    });
  }

  private finishReport(modal: ReportModalComponent): void {
    this.reportSubmitting.set(false);
    modal.resetState();
    this.reportFor.set(null);
  }

  /** Hashtags, category/location, music, and the full caption — only worth a button when there's actually something there. */
  hasMoreInfo(reel: Reel): boolean {
    return !!reel.hashtags.length || !!reel.category || !!reel.location || !!reel.music;
  }

  toggleMoreInfo(reel: Reel, event: Event): void {
    event.stopPropagation();
    this.moreInfoFor.update((id) => (id === reel.id ? null : reel.id));
  }

  shareText(reel: Reel): string {
    return reel.caption || this.translate.instant('user.reels.share.defaultText', { name: this.displayName(reel) });
  }

  displayName(reel: Reel): string {
    return reel.user.displayName || reel.user.userName;
  }

  initial(reel: Reel): string {
    return this.displayName(reel).charAt(0).toUpperCase();
  }

  /** 1234 → 1.2K, as on every short-video rail. */
  compact(value: number): string {
    if (value >= 1_000_000) return `${(value / 1_000_000).toFixed(1).replace(/\.0$/, '')}M`;
    if (value >= 1_000) return `${(value / 1_000).toFixed(1).replace(/\.0$/, '')}K`;
    return String(value);
  }
}

import { Component, DestroyRef, computed, inject, signal } from '@angular/core';
import { DatePipe, NgClass } from '@angular/common';
import { ActivatedRoute, Router, RouterLink } from '@angular/router';
import { takeUntilDestroyed } from '@angular/core/rxjs-interop';
import { TranslatePipe } from '@ngx-translate/core';
import { Observable, Subscription, combineLatest } from 'rxjs';
import { map } from 'rxjs/operators';
import { AuthService } from '../../../core/services/auth.service';
import { ChatService } from '../../../core/services/chat.service';
import { PostService } from '../../../core/services/post.service';
import { ShareService } from '../../../core/services/share.service';
import { ToastService } from '../../../core/services/toast.service';
import { UserService } from '../../../core/services/user.service';
import { MemberProfile, Post, ProfileActivity, ProfileCommunity } from '../../../core/models';
import { ImageUrlPipe } from '../../../shared/pipes/image-url.pipe';
import { ImageErrorHandlerDirective } from '../../../shared/directives/image-error-handler.directive';
import { PostVideoComponent } from '../../../shared/components/post-video/post-video.component';
import { ImageViewerComponent } from '../../../shared/components/image-viewer/image-viewer.component';
import { timeAgo } from '../../../shared/utils/time-ago';

export type ProfileTabId = 'overview' | 'about' | 'posts' | 'activity' | 'communities' | 'media';
const TAB_IDS: ProfileTabId[] = ['overview', 'about', 'posts', 'activity', 'communities', 'media'];
const TAB_ICONS: Record<ProfileTabId, string> = {
  overview: 'bi-grid-1x2', about: 'bi-person-lines-fill', posts: 'bi-journal-text',
  activity: 'bi-activity', communities: 'bi-people', media: 'bi-images',
};

type LoadState = 'loading' | 'ready' | 'notfound' | 'error';

/** A paginated list that loads one page at a time. */
interface PagedList<T> { items: T[]; page: number; hasMore: boolean; loading: boolean; loaded: boolean }
const emptyList = <T>(): PagedList<T> => ({ items: [], page: 0, hasMore: true, loading: false, loaded: false });

/**
 * Dedicated public profile page (`/profile/:userId`). Works for any member and for yourself
 * (Edit goes to the existing `/user/profile` form). Everything is fetched by the id in the URL,
 * and all state is reset when the id changes, so navigating profile → profile never shows stale data.
 * Privacy is enforced by the API (explicit allow-list, block pairs → 404); the page only renders it.
 */
@Component({
  selector: 'app-public-profile',
  standalone: true,
  imports: [DatePipe, NgClass, RouterLink, TranslatePipe, ImageUrlPipe, ImageErrorHandlerDirective, PostVideoComponent, ImageViewerComponent],
  templateUrl: './public-profile.component.html',
  styleUrls: ['./public-profile.component.scss'],
})
export class PublicProfileComponent {
  private route = inject(ActivatedRoute);
  protected router = inject(Router);
  private destroyRef = inject(DestroyRef);
  private auth = inject(AuthService);
  private chat = inject(ChatService);
  private users = inject(UserService);
  private posts = inject(PostService);
  private share = inject(ShareService);
  private toast = inject(ToastService);

  readonly tabIds = TAB_IDS;
  readonly tabIcons = TAB_ICONS;
  readonly timeAgo = timeAgo;

  userId = signal<string | null>(null);
  state = signal<LoadState>('loading');
  profile = signal<MemberProfile | null>(null);
  tab = signal<ProfileTabId>('overview');

  postList = signal<PagedList<Post>>(emptyList<Post>());
  mediaList = signal<PagedList<Post>>(emptyList<Post>());
  activityList = signal<PagedList<ProfileActivity>>(emptyList<ProfileActivity>());
  communityList = signal<PagedList<ProfileCommunity>>(emptyList<ProfileCommunity>());

  starting = signal(false);
  menuOpen = signal(false);
  blockBusy = signal(false);
  viewerOpen = signal(false);
  viewerImages = signal<string[]>([]);
  viewerIndex = signal(0);

  private inflight: Subscription[] = [];

  isSelf = computed(() => !!this.profile()?.isSelf);
  location = computed(() => {
    const p = this.profile();
    return [p?.city, p?.state, p?.country].filter(Boolean).join(', ');
  });
  headline = computed(() => {
    const p = this.profile();
    return [p?.occupation, p?.company].filter(Boolean).join(' · ');
  });
  initial = computed(() => (this.profile()?.displayName || this.profile()?.userName || '?').trim().charAt(0).toUpperCase());
  hasEducation = computed(() => {
    const p = this.profile();
    return !!(p?.institution || p?.course || p?.graduationYear);
  });
  hasLinks = computed(() => !!(this.profile()?.website || this.profile()?.linkedinUrl));
  completion = computed(() => (this.isSelf() ? this.auth.currentUser()?.profileCompletion ?? null : null));
  /** First images of the media posts for the Overview teaser. */
  recentPosts = computed(() => this.postList().items.slice(0, 3));
  recentActivity = computed(() => this.activityList().items.slice(0, 5));

  constructor() {
    combineLatest([this.route.paramMap, this.route.queryParamMap])
      .pipe(takeUntilDestroyed(this.destroyRef))
      .subscribe(([params, query]) => {
        const id = params.get('userId');
        const requested = query.get('tab') as ProfileTabId | null;
        const tab: ProfileTabId = requested && TAB_IDS.includes(requested) ? requested : 'overview';
        if (id && id !== this.userId()) this.loadProfile(id);
        this.tab.set(tab);
        if (this.state() === 'ready') this.ensureTabLoaded(tab);
      });
  }

  // ── Loading ───────────────────────────────────────────────────────────
  retry(): void {
    const id = this.userId();
    if (id) this.loadProfile(id);
  }

  private loadProfile(id: string): void {
    this.inflight.forEach((s) => s.unsubscribe());
    this.inflight = [];
    this.userId.set(id);
    this.state.set('loading');
    this.profile.set(null);
    this.postList.set(emptyList<Post>());
    this.mediaList.set(emptyList<Post>());
    this.activityList.set(emptyList<ProfileActivity>());
    this.communityList.set(emptyList<ProfileCommunity>());
    this.menuOpen.set(false);

    this.inflight.push(this.users.getMemberProfile(id).subscribe({
      next: (p) => {
        this.profile.set(p);
        this.state.set('ready');
        // Overview needs a teaser of posts and activity; other tabs load on first visit.
        this.ensureTabLoaded('posts');
        this.ensureTabLoaded('activity');
        this.ensureTabLoaded(this.tab());
      },
      error: (err) => this.state.set(err?.status === 404 || err?.status === 400 ? 'notfound' : 'error'),
    }));
  }

  private ensureTabLoaded(tab: ProfileTabId): void {
    if (tab === 'posts' && !this.postList().loaded) this.loadMorePosts();
    if (tab === 'media' && !this.mediaList().loaded) this.loadMoreMedia();
    if (tab === 'activity' && !this.activityList().loaded) this.loadMoreActivity();
    if (tab === 'communities' && !this.communityList().loaded) this.loadMoreCommunities();
  }

  /** Appends the next page to a list signal; a failed page just stops the spinner (button stays for retry). */
  private page<T>(
    list: ReturnType<typeof signal<PagedList<T>>>,
    fetch: (page: number) => Observable<{ data: T[]; hasMore: boolean }>,
  ): void {
    const id = this.userId();
    const cur = list();
    if (!id || cur.loading || !cur.hasMore) return;
    list.set({ ...cur, loading: true });
    this.inflight.push(fetch(cur.page + 1).subscribe({
      next: (r) => {
        if (this.userId() !== id) return; // navigated to another profile meanwhile
        list.set({ items: [...cur.items, ...r.data], page: cur.page + 1, hasMore: r.hasMore, loading: false, loaded: true });
      },
      error: () => list.set({ ...list(), loading: false, loaded: true }),
    }));
  }

  private asPage<T>(r: { data: T[]; page: number; totalPages: number }) {
    return { data: r.data, hasMore: r.page < r.totalPages };
  }

  loadMorePosts(): void {
    const id = this.userId();
    if (!id) return;
    this.page(this.postList, (p) => this.fetchPosts(id, p, false));
  }

  loadMoreMedia(): void {
    const id = this.userId();
    if (!id) return;
    this.page(this.mediaList, (p) => this.fetchPosts(id, p, true));
  }

  private fetchPosts(id: string, page: number, mediaOnly: boolean) {
    const params: Record<string, unknown> = { userId: id, page, limit: mediaOnly ? 18 : 10 };
    if (mediaOnly) params['hasMedia'] = 'true';
    return this.posts.getPosts(undefined, params).pipe(map((r) => this.asPage(r)));
  }

  loadMoreActivity(): void {
    const id = this.userId();
    if (!id) return;
    this.page(this.activityList, (p) => this.users.getMemberActivity(id, p));
  }

  loadMoreCommunities(): void {
    const id = this.userId();
    if (!id) return;
    this.page(this.communityList, (p) => this.users.getMemberCommunities(id, p).pipe(map((r) => this.asPage(r))));
  }

  // ── Tabs ──────────────────────────────────────────────────────────────
  selectTab(tab: ProfileTabId): void {
    this.router.navigate([], { relativeTo: this.route, queryParams: { tab: tab === 'overview' ? null : tab }, queryParamsHandling: 'merge' });
  }

  onTabKey(event: KeyboardEvent, index: number): void {
    const dir = event.key === 'ArrowRight' ? 1 : event.key === 'ArrowLeft' ? -1 : 0;
    if (!dir) return;
    event.preventDefault();
    const next = TAB_IDS[(index + dir + TAB_IDS.length) % TAB_IDS.length];
    this.selectTab(next);
    queueMicrotask(() => document.getElementById(`pp-tab-${next}`)?.focus());
  }

  // ── Actions ───────────────────────────────────────────────────────────
  message(): void {
    const p = this.profile();
    if (!p || this.starting()) return;
    this.starting.set(true);
    this.chat.startConversation(p.id, 'direct').subscribe({
      next: (conv) => { this.starting.set(false); this.router.navigate(['/user/messages', conv.id]); },
      error: (err) => {
        this.starting.set(false);
        this.toast.error(err?.error?.code === 'CHAT_DISABLED' ? 'messages.chatDisabled' : 'messages.startFailed');
      },
    });
  }

  async shareProfile(): Promise<void> {
    const p = this.profile();
    if (!p) return;
    const url = `${window.location.origin}/profile/${p.id}`;
    if (!(await this.share.shareNative(url, p.displayName))) this.share.copyLink(url);
    this.menuOpen.set(false);
  }

  toggleBlock(): void {
    const p = this.profile();
    if (!p || p.isSelf || this.blockBusy()) return;
    const blocking = !p.isBlockedByMe;
    this.blockBusy.set(true);
    const call = blocking ? this.users.blockMember(p.id) : this.users.unblockMember(p.id);
    call.subscribe({
      next: () => {
        this.blockBusy.set(false);
        this.menuOpen.set(false);
        if (blocking) {
          // A blocked profile is hidden from both sides, so leave it instead of showing stale data.
          this.toast.success('profile.public.blocked');
          this.router.navigate(['/user/messages']);
        } else {
          this.profile.set({ ...p, isBlockedByMe: false });
          this.toast.success('profile.public.unblocked');
        }
      },
      error: () => { this.blockBusy.set(false); this.toast.error('profile.public.actionFailed'); },
    });
  }

  toggleLike(post: Post): void {
    const was = !!post.isLiked;
    const apply = (liked: boolean) => {
      const bump = (s: ReturnType<typeof signal<PagedList<Post>>>) =>
        s.update((l) => ({
          ...l,
          items: l.items.map((p) => p.id !== post.id ? p : {
            ...p, isLiked: liked,
            _count: { comments: p._count?.comments ?? 0, likes: Math.max(0, (p._count?.likes ?? 0) + (liked ? 1 : -1)) },
          }),
        }));
      bump(this.postList);
      bump(this.mediaList);
    };
    apply(!was);
    (was ? this.posts.unlikePost(post.id) : this.posts.likePost(post.id)).subscribe({ error: () => apply(was) });
  }

  openViewer(images: string[], index: number): void {
    this.viewerImages.set(images);
    this.viewerIndex.set(index);
    this.viewerOpen.set(true);
  }

  postThumb(p: Post): string | null {
    return p.images?.[0] ?? null;
  }

  websiteHref(url: string): string {
    return /^https?:\/\//i.test(url) ? url : `https://${url}`;
  }

  websiteLabel(url: string): string {
    return url.replace(/^https?:\/\//i, '').replace(/\/$/, '');
  }
}


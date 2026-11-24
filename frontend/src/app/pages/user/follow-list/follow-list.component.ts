import { Component, DestroyRef, inject, signal, computed } from '@angular/core';
import { ActivatedRoute, Router, RouterLink } from '@angular/router';
import { takeUntilDestroyed } from '@angular/core/rxjs-interop';
import { TranslatePipe } from '@ngx-translate/core';
import { Subject, combineLatest, debounceTime, distinctUntilChanged } from 'rxjs';
import { AuthService } from '../../../core/services/auth.service';
import { UserService, FollowActionResult } from '../../../core/services/user.service';
import { ToastService } from '../../../core/services/toast.service';
import { FollowListItem } from '../../../core/models';
import { ImageUrlPipe } from '../../../shared/pipes/image-url.pipe';
import { ProfileLinkDirective } from '../../../shared/directives/profile-link.directive';

export type FollowListMode = 'followers' | 'following' | 'requests';

/**
 * Dedicated page for a member's Followers / Following lists, and (own profile
 * only) incoming follow Requests — `/profile/:userId/followers|following|requests`.
 * Which mode is active comes from the route's static `data.followMode`, set per
 * route in app.routes.ts, so switching tabs is a real navigation (back button works).
 */
@Component({
  selector: 'app-follow-list',
  standalone: true,
  imports: [RouterLink, TranslatePipe, ImageUrlPipe, ProfileLinkDirective],
  templateUrl: './follow-list.component.html',
  styleUrls: ['./follow-list.component.scss'],
})
export class FollowListComponent {
  private route = inject(ActivatedRoute);
  private router = inject(Router);
  private destroyRef = inject(DestroyRef);
  private auth = inject(AuthService);
  private users = inject(UserService);
  private toast = inject(ToastService);

  readonly modes: FollowListMode[] = ['followers', 'following'];

  userId = signal<string | null>(null);
  mode = signal<FollowListMode>('followers');
  items = signal<FollowListItem[]>([]);
  loading = signal(true);
  loadingMore = signal(false);
  hasMore = signal(false);
  total = signal(0);
  query = signal('');
  /** Per row id: which action is in flight, so only that row's button spins. */
  rowBusy = signal<Record<string, 'follow' | 'unfollow' | 'accept' | 'reject' | 'remove'>>({});

  private page = 0;
  private query$ = new Subject<string>();

  isOwn = computed(() => this.userId() === this.auth.currentUser()?.id);
  initial = (name: string) => (name.trim()[0] ?? '?').toUpperCase();

  constructor() {
    combineLatest([this.route.paramMap, this.route.data])
      .pipe(takeUntilDestroyed(this.destroyRef))
      .subscribe(([params, data]) => {
        const id = params.get('userId');
        const mode = (data['followMode'] as FollowListMode) ?? 'followers';
        if (!id) return;
        this.userId.set(id);
        this.mode.set(mode);
        this.query.set('');
        this.load();
      });

    this.query$.pipe(debounceTime(300), distinctUntilChanged(), takeUntilDestroyed(this.destroyRef))
      .subscribe(() => this.load());
  }

  onQuery(value: string): void {
    this.query.set(value);
    this.query$.next(value);
  }

  titleKey(): string {
    return `profile.public.follow.${this.mode() === 'requests' ? 'requestsTitle' : this.mode()}`;
  }

  private fetchPage(page: number) {
    const id = this.userId()!;
    const q = this.query().trim() || undefined;
    if (this.mode() === 'followers') return this.users.getFollowers(id, page, 20, q);
    if (this.mode() === 'following') return this.users.getFollowing(id, page, 20, q);
    return this.users.getFollowRequests(page, 20);
  }

  load(): void {
    this.page = 0;
    this.loading.set(true);
    this.items.set([]);
    this.fetchPage(1).subscribe({
      next: (r) => {
        this.items.set(r.data);
        this.total.set(r.total);
        this.hasMore.set(r.page < r.totalPages);
        this.page = 1;
        this.loading.set(false);
      },
      error: () => { this.loading.set(false); },
    });
  }

  loadMore(): void {
    if (this.loadingMore() || !this.hasMore()) return;
    this.loadingMore.set(true);
    this.fetchPage(this.page + 1).subscribe({
      next: (r) => {
        this.items.update((items) => [...items, ...r.data]);
        this.hasMore.set(r.page < r.totalPages);
        this.page += 1;
        this.loadingMore.set(false);
      },
      error: () => { this.loadingMore.set(false); },
    });
  }

  private setBusy(id: string, value: 'follow' | 'unfollow' | 'accept' | 'reject' | 'remove' | null): void {
    this.rowBusy.update((s) => {
      const next = { ...s };
      if (value) next[id] = value; else delete next[id];
      return next;
    });
  }

  private patchFollowing(id: string, isFollowing: boolean): void {
    this.items.update((items) => items.map((it) => (it.id === id ? { ...it, isFollowing } : it)));
  }

  toggleFollow(item: FollowListItem): void {
    if (this.rowBusy()[item.id]) return;
    const willFollow = !item.isFollowing;
    this.setBusy(item.id, willFollow ? 'follow' : 'unfollow');
    const call = willFollow ? this.users.followMember(item.id) : this.users.unfollowMember(item.id);
    call.subscribe({
      next: (r: FollowActionResult) => { this.setBusy(item.id, null); this.patchFollowing(item.id, r.followStatus === 'ACCEPTED'); },
      error: () => { this.setBusy(item.id, null); this.toast.error('profile.public.actionFailed'); },
    });
  }

  /** Owner removes someone who follows them — only shown on your own Followers page. */
  removeFollower(item: FollowListItem): void {
    if (this.rowBusy()[item.id]) return;
    this.setBusy(item.id, 'remove');
    this.users.removeFollower(item.id).subscribe({
      next: () => { this.setBusy(item.id, null); this.items.update((items) => items.filter((it) => it.id !== item.id)); this.total.update((t) => Math.max(0, t - 1)); },
      error: () => { this.setBusy(item.id, null); this.toast.error('profile.public.actionFailed'); },
    });
  }

  acceptRequest(item: FollowListItem): void {
    if (this.rowBusy()[item.id]) return;
    this.setBusy(item.id, 'accept');
    this.users.acceptFollowRequest(item.id).subscribe({
      next: () => { this.setBusy(item.id, null); this.items.update((items) => items.filter((it) => it.id !== item.id)); this.total.update((t) => Math.max(0, t - 1)); this.toast.success('profile.public.follow.accepted'); },
      error: () => { this.setBusy(item.id, null); this.toast.error('profile.public.actionFailed'); },
    });
  }

  rejectRequest(item: FollowListItem): void {
    if (this.rowBusy()[item.id]) return;
    this.setBusy(item.id, 'reject');
    this.users.rejectFollowRequest(item.id).subscribe({
      next: () => { this.setBusy(item.id, null); this.items.update((items) => items.filter((it) => it.id !== item.id)); this.total.update((t) => Math.max(0, t - 1)); },
      error: () => { this.setBusy(item.id, null); this.toast.error('profile.public.actionFailed'); },
    });
  }

  goBack(): void {
    const id = this.userId();
    if (id) this.router.navigate(['/profile', id]);
  }
}

import { ChangeDetectionStrategy, Component, DestroyRef, computed, effect, inject, signal } from '@angular/core';
import { CommonModule } from '@angular/common';
import { FormsModule } from '@angular/forms';
import { ActivatedRoute, Router, RouterLink } from '@angular/router';
import { takeUntilDestroyed } from '@angular/core/rxjs-interop';
import { TranslatePipe } from '@ngx-translate/core';
import { Subject, of } from 'rxjs';
import { catchError, debounceTime, distinctUntilChanged, finalize, switchMap, tap } from 'rxjs/operators';
import { ChatService } from '../../../core/services/chat.service';
import { LayoutService } from '../../../core/services/layout.service';
import { UserService } from '../../../core/services/user.service';
import { ToastService } from '../../../core/services/toast.service';
import { ChatConversation, ChatMessage, MemberPreview, MemberProfile, MemberSuggestion } from '../../../core/models';
import { ChatThreadComponent } from '../../../shared/components/chat-thread/chat-thread.component';
import { ChatSettingsComponent } from '../../../shared/components/chat-settings/chat-settings.component';
import { ImageUrlPipe } from '../../../shared/pipes/image-url.pipe';

type Filter = 'all' | 'unread' | 'online' | 'requests';
const SUGGEST_PAGE = 6;
const SUGGEST_EXPANDED = 18;
/** Filters only see loaded pages, so keep pulling pages until a filter shows at least this many rows. */
const FILTER_MIN_ROWS = 12;

/**
 * Messages hub (`/user/messages[/:conversationId]`): conversation list with search, filters and
 * people discovery on the left, the open conversation in the centre, and a details panel on the right.
 * Conversations, presence and realtime all come from the shared ChatService.
 */
@Component({
  selector: 'app-messages',
  standalone: true,
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [CommonModule, FormsModule, RouterLink, TranslatePipe, ImageUrlPipe, ChatThreadComponent, ChatSettingsComponent],
  templateUrl: './messages.component.html',
  styleUrls: ['./messages.component.scss'],
})
export class MessagesComponent {
  private route = inject(ActivatedRoute);
  private router = inject(Router);
  private userService = inject(UserService);
  private toast = inject(ToastService);
  private destroyRef = inject(DestroyRef);
  private layout = inject(LayoutService);
  chat = inject(ChatService);

  /**
   * Where this page lives, so it navigates within its own shell: the member
   * route leaves it unset, while the admin console passes `/admin/messages`
   * via route data (same page, two mount points).
   */
  private base: string = this.route.snapshot.data['base'] ?? '/user/messages';

  conversationId = signal<string | null>(this.route.snapshot.paramMap.get('conversationId'));
  /** Chat settings panel (`?settings=1`, so it can be linked to and closed with Back). */
  settingsOpen = signal(this.route.snapshot.queryParamMap.get('settings') === '1');
  /** A conversation opened from search / suggestions that is still empty, so not in the inbox list yet. */
  private extraConversation = signal<ChatConversation | null>(null);

  filter = signal<Filter>('all');
  query = signal('');
  loadingList = signal(true);

  // People search
  searching = signal(false);
  searchResults = signal<MemberPreview[]>([]);
  searchFailed = signal(false);
  private search$ = new Subject<string>();

  // Suggestions
  suggestions = signal<MemberSuggestion[]>([]);
  suggestionsLoading = signal(false);
  suggestionsExpanded = signal(false);
  private suggestionOffset = 0;

  // Details panel
  infoOpen = signal(typeof window === 'undefined' || window.innerWidth >= 1200);
  profile = signal<MemberProfile | null>(null);
  media = signal<ChatMessage[]>([]);
  startingWith = signal<string | null>(null);

  active = computed<ChatConversation | null>(() => {
    const id = this.conversationId();
    if (!id) return null;
    return this.chat.conversations().find((c) => c.id === id)
      ?? this.chat.requests().find((c) => c.id === id)
      ?? (this.extraConversation()?.id === id ? this.extraConversation() : null);
  });

  /** Only changes when the chat partner does, so list updates (unread, previews) don't reset the details panel. */
  private activeUserId = computed(() => this.active()?.otherUser.id ?? null);

  searchMode = computed(() => this.query().trim().length >= 2);

  filtered = computed(() => {
    const q = this.query().trim().toLowerCase();
    const f = this.filter();
    return (f === 'requests' ? this.chat.requests() : this.chat.conversations()).filter((c) => {
      if (f === 'unread' && c.unreadCount === 0) return false;
      if (f === 'online' && !this.chat.isOnline(c.otherUser.id)) return false;
      return !q || (c.otherUser.displayName ?? '').toLowerCase().includes(q) || (c.lastMessagePreview ?? '').toLowerCase().includes(q);
    });
  });

  onlineNow = computed(() => this.chat.conversations().filter((c) => this.chat.isOnline(c.otherUser.id)));
  /** Collapsed shows the first page only, even after the longer list has been fetched. */
  shownSuggestions = computed(() => (this.suggestionsExpanded() ? this.suggestions() : this.suggestions().slice(0, SUGGEST_PAGE)));

  constructor() {
    this.route.paramMap.pipe(takeUntilDestroyed()).subscribe((p) => this.conversationId.set(p.get('conversationId')));
    this.route.queryParamMap.pipe(takeUntilDestroyed()).subscribe((q) => this.settingsOpen.set(q.get('settings') === '1'));

    this.chat.listConversations().pipe(finalize(() => this.loadingList.set(false))).subscribe({ error: () => {} });
    this.chat.refreshUnread().subscribe({ error: () => {} });
    this.loadSuggestions(true);

    // Unread / Online are client-side filters over the loaded pages: fetch more until they have enough to show.
    effect(() => {
      if (this.filter() === 'all' || this.filter() === 'requests' || this.searchMode() || this.loadingList()) return;
      if (this.filtered().length < FILTER_MIN_ROWS && this.chat.hasMoreConversations()) this.chat.loadMoreConversations();
    });

    // On phones an open conversation takes over the screen, so the shell hides
    // its header and tab bar for as long as one is open. This route uses a
    // single matcher for both `/user/messages` and `/user/messages/:id`, so
    // going back to the inbox never destroys this component — the effect, not
    // the teardown below, is what restores the chrome in that case.
    effect(() => this.layout.hideMobileNav.set(!!this.conversationId()));
    this.destroyRef.onDestroy(() => this.layout.hideMobileNav.set(false));

    // A conversation that is not in the list yet (just started, no messages) is fetched on demand.
    effect(() => {
      const id = this.conversationId();
      if (!id || this.loadingList() || this.active()) return;
      this.chat.getConversation(id).subscribe({
        next: (c) => this.extraConversation.set(c),
        error: () => this.router.navigate([this.base], { replaceUrl: true }),
      });
    });

    // Details panel follows the open conversation.
    effect(() => {
      const other = this.activeUserId();
      this.media.set([]);
      this.profile.set(null);
      if (!other) return;
      this.userService.getMemberProfile(other).subscribe({ next: (p) => this.profile.set(p), error: () => {} });
    });

    // Debounced people search: only runs for 2+ characters, and the latest query wins.
    this.search$.pipe(
      debounceTime(300),
      distinctUntilChanged(),
      tap((q) => { if (q.length < 2) { this.searchResults.set([]); this.searching.set(false); } }),
      switchMap((q) => {
        if (q.length < 2) return of(null);
        this.searching.set(true);
        this.searchFailed.set(false);
        return this.userService.searchMembers(q, 1, 12).pipe(catchError(() => { this.searchFailed.set(true); return of(null); }));
      }),
      takeUntilDestroyed(this.destroyRef),
    ).subscribe((res) => {
      if (res) this.searchResults.set(res.data);
      this.searching.set(false);
    });
  }

  onQuery(value: string): void {
    this.query.set(value);
    this.search$.next(value.trim());
  }

  clearQuery(): void {
    this.onQuery('');
  }

  /** "New message" focuses the search box, where people can be found by name or username. */
  newMessage(input: HTMLInputElement): void {
    this.router.navigate([this.base]);
    input.focus();
  }

  openConversation(id: string): void {
    this.router.navigate([this.base, id]);
  }

  closeConversation(): void {
    this.router.navigate([this.base]);
  }

  openSettings(): void {
    this.router.navigate([this.base], { queryParams: { settings: 1 } });
  }

  closeSettings(): void {
    this.router.navigate([this.base]);
  }

  /** "Message requests" in settings: back to the inbox, filtered to requests. */
  showRequests(): void {
    this.filter.set('requests');
    this.clearQuery();
    this.closeSettings();
  }

  /** Opens the existing one-to-one conversation with `userId`, or creates it (the backend never duplicates a pair). */
  startWith(userId: string): void {
    if (this.startingWith()) return;
    const existing = this.chat.conversations().find((c) => c.otherUser.id === userId);
    if (existing) { this.finishStart(existing); return; }
    this.startingWith.set(userId);
    this.chat.startConversation(userId, 'direct').pipe(finalize(() => this.startingWith.set(null))).subscribe({
      next: (conv) => this.finishStart(conv),
      error: () => this.toast.error('messages.startFailed'),
    });
  }

  private finishStart(conv: ChatConversation): void {
    if (!this.chat.conversations().some((c) => c.id === conv.id)) this.extraConversation.set(conv);
    this.suggestions.update((l) => l.filter((s) => s.id !== conv.otherUser.id));
    this.clearQuery();
    this.openConversation(conv.id);
  }

  /** Infinite scroll for the inbox: ask for the next page when the list is scrolled near its end. */
  onListScroll(el: HTMLElement): void {
    if (this.searchMode() || this.filter() !== 'all') return;
    if (el.scrollHeight - el.scrollTop - el.clientHeight < 240) this.chat.loadMoreConversations();
  }

  toggleSuggestions(): void {
    const expand = !this.suggestionsExpanded();
    this.suggestionsExpanded.set(expand);
    // The first load only fetched a short page; fetch the longer one when it is actually wanted.
    if (expand && this.suggestions().length <= SUGGEST_PAGE) this.loadSuggestions();
  }

  loadSuggestions(reset = false): void {
    if (reset) this.suggestionOffset = 0;
    const size = this.suggestionsExpanded() ? SUGGEST_EXPANDED : SUGGEST_PAGE;
    this.suggestionsLoading.set(true);
    this.userService.getMemberSuggestions(size, this.suggestionOffset)
      .pipe(finalize(() => this.suggestionsLoading.set(false)))
      .subscribe({
        next: (list) => {
          // Past the end: wrap around to the best matches again.
          if (list.length === 0 && this.suggestionOffset > 0) { this.loadSuggestions(true); return; }
          this.suggestions.set(list);
        },
        error: () => this.suggestions.set([]),
      });
  }

  refreshSuggestions(): void {
    this.suggestionOffset += this.suggestionsExpanded() ? SUGGEST_EXPANDED : SUGGEST_PAGE;
    this.loadSuggestions();
  }

  placeOf(p: MemberProfile): string {
    return [p.city, p.country].filter(Boolean).join(', ');
  }

  initial(name: string | null | undefined): string {
    return (name || '?').charAt(0).toUpperCase();
  }

  /** Short list time: clock time today, weekday this week, otherwise the date. */
  stamp(iso: string | null): string {
    if (!iso) return '';
    const d = new Date(iso);
    const now = new Date();
    if (d.toDateString() === now.toDateString()) return d.toLocaleTimeString([], { hour: 'numeric', minute: '2-digit' });
    const days = (now.getTime() - d.getTime()) / 86_400_000;
    if (days < 7) return d.toLocaleDateString([], { weekday: 'short' });
    return d.toLocaleDateString([], { month: 'short', day: 'numeric' });
  }
}

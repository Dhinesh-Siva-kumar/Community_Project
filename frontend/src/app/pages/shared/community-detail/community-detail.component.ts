import { ApplicationRef, ChangeDetectionStrategy, Component, ComponentRef, DestroyRef, ElementRef, EnvironmentInjector, HostListener, OnDestroy, OnInit, ViewChild, computed, createComponent, effect, inject, signal } from '@angular/core';
import { EmojiPickerComponent } from '../../../shared/components/emoji-picker/emoji-picker.component';
import { insertAtCursor } from '../../../shared/utils/insert-at-cursor';
import { CommonModule } from '@angular/common';
import { ActivatedRoute, Router, RouterLink } from '@angular/router';
import { ReactiveFormsModule, FormBuilder, FormGroup, Validators } from '@angular/forms';
import { Observable } from 'rxjs';
import { takeUntilDestroyed } from '@angular/core/rxjs-interop';
import { CommunityRealtimeService } from '../../../core/services/community-realtime.service';
import { FeatureFlagsService } from '../../../core/services/feature-flags.service';
import { CommunityChatService } from '../../../core/services/community-chat.service';
import { CommunityChatComponent } from '../../../shared/components/community-chat/community-chat.component';
import { finalize } from 'rxjs/operators';
import { CommunityService } from '../../../core/services/community.service';
import { PostService } from '../../../core/services/post.service';
import { AuthService } from '../../../core/services/auth.service';
import { UserService } from '../../../core/services/user.service';
import { ToastService } from '../../../core/services/toast.service';
import { LanguageService } from '../../../core/services/language.service';
import { TranslationService } from '../../../core/services/translation.service';
import { WritingService } from '../../../core/services/writing.service';
import { InlineSpinnerComponent } from '../../../shared/components/inline-spinner/inline-spinner.component';
import { Community, CommunityChatState, CommunityMember, Post, Comment, PostType, ReportReason } from '../../../core/models';
import { ReportService } from '../../../core/services/report.service';
import { ReportModalComponent } from '../../../shared/components/report-modal/report-modal.component';
import { AnimateOnScrollDirective } from '../../../shared/directives/animate-on-scroll.directive';
import { ProfileLinkDirective } from '../../../shared/directives/profile-link.directive';
import { ImageErrorHandlerDirective } from '../../../shared/directives/image-error-handler.directive';
import { ImageUrlPipe } from '../../../shared/pipes/image-url.pipe';
import { FileUploadComponent } from '../../../shared/components/file-upload/file-upload.component';
import { VideoUploadComponent } from '../../../shared/components/video-upload/video-upload.component';
import { PostVideoComponent } from '../../../shared/components/post-video/post-video.component';
import { DeletePostModalComponent } from '../../../shared/components/delete-post-modal/delete-post-modal.component';
import { CommunityFormModalComponent } from '../../../shared/components/community-form-modal/community-form-modal.component';
import { CommunityDeleteModalComponent } from '../../../shared/components/community-delete-modal/community-delete-modal.component';
import { CommunityJoinModalComponent } from '../../../shared/components/community-join-modal/community-join-modal.component';
import { CommunityLeaveModalComponent } from '../../../shared/components/community-leave-modal/community-leave-modal.component';
import { ScrollLockDirective } from '../../../shared/directives/scroll-lock.directive';
import { ShareModalComponent } from '../../../shared/components/share-modal/share-modal.component';
import { GuestPreviewBannerComponent } from '../../../shared/components/guest-preview-banner/guest-preview-banner.component';
import { ShareService } from '../../../core/services/share.service';
import { TranslatePipe, TranslateService } from '@ngx-translate/core';
import { RelativeTimeService } from '../../../core/services/relative-time.service';
import { getCategoryIcon } from '../../../shared/utils/category-icons';

type TabType = 'posts' | 'myposts' | 'help' | 'emergency' | 'enquire' | 'members' | 'about' | 'chat';

@Component({
  selector: 'app-community-detail',
  standalone: true,
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [CommonModule, RouterLink, ReactiveFormsModule, AnimateOnScrollDirective, ImageErrorHandlerDirective, ImageUrlPipe, FileUploadComponent, VideoUploadComponent, PostVideoComponent, CommunityFormModalComponent, CommunityDeleteModalComponent, CommunityJoinModalComponent, CommunityLeaveModalComponent, ScrollLockDirective, TranslatePipe, InlineSpinnerComponent, ShareModalComponent, ReportModalComponent, GuestPreviewBannerComponent, ProfileLinkDirective, EmojiPickerComponent, CommunityChatComponent],
  templateUrl: './community-detail.component.html',
  styleUrls: ['./community-detail.component.scss'],
})
export class CommunityDetailComponent implements OnInit, OnDestroy {
  private translate = inject(TranslateService);
  private relativeTime  = inject(RelativeTimeService);
  private route = inject(ActivatedRoute);
  private router = inject(Router);
  private communityService = inject(CommunityService);
  private postService = inject(PostService);
  private realtime = inject(CommunityRealtimeService);
  private communityChat = inject(CommunityChatService);
  private flags = inject(FeatureFlagsService);
  private destroyRef = inject(DestroyRef);
  /** Community whose live room this page currently holds. */
  private joinedCommunityId: string | null = null;
  authService = inject(AuthService);
  private toast = inject(ToastService);
  private reportService = inject(ReportService);
  private userService = inject(UserService);
  protected shareSvc = inject(ShareService);
  private fb = inject(FormBuilder);
  private appRef = inject(ApplicationRef);
  private environmentInjector = inject(EnvironmentInjector);
  language = inject(LanguageService);
  private translationService = inject(TranslationService);
  private writingService = inject(WritingService);

  protected categoryIcon(name?: string | null): string {
    return getCategoryIcon(name);
  }

  // Signals
  community = signal<Community | null>(null);
  members = signal<CommunityMember[]>([]);
  posts = signal<Post[]>([]);
  loading = signal(true);
  loadingPosts = signal(false);
  activeTab = signal<TabType>('posts');
  pendingTab = signal<TabType | null>(null);
  communityId = signal<string>('');
  tabTransition = signal(false);
  private tabSwitchTimeoutId: ReturnType<typeof setTimeout> | null = null;
  private tabSwitchToken = 0;

  /** Ticks periodically so relative timestamps stay live under OnPush. */
  clockTick = signal(0);
  private clockTickIntervalId: ReturnType<typeof setInterval> | null = null;

  // Post creation
  submittingPost = signal(false);
  selectedPostImages = signal<File[]>([]);
  selectedPostVideo = signal<File | null>(null);
  postImageResetCounter = signal(0);

  // Fix grammar (post composer)
  fixingPostGrammar = signal(false);
  postGrammarUndo = signal<string | null>(null);
  postGrammarError = signal<string | null>(null);
  postGrammarNoChange = signal(false);
  postVideoResetCounter = signal(0);
  selectedPostType = signal<PostType>('GENERAL');

  // My Posts (this community) — surfaces the caller's own pending/rejected/
  // approved posts, since the main feed below only ever shows APPROVED ones.
  myPostsInCommunity = signal<Post[]>([]);
  loadingMyPosts = signal(false);
  // Tracks whether the list has been fetched for the current community, so an
  // author with genuinely zero posts isn't re-fetched every time they open the
  // tab (an empty list is a real answer, not a "not loaded yet").
  myPostsLoaded = signal(false);
  myPostsFilterType = signal<'ALL' | PostType>('ALL');

  // Post interactions
  expandedComments = signal<Set<string>>(new Set());
  loadingComments = signal<Set<string>>(new Set());
  postComments = signal<Map<string, Comment[]>>(new Map());
  expandedPostContent = signal<Set<string>>(new Set());
  submittingComment = signal<string | null>(null);
  // Two-step delete: the first click arms the comment (swapping the trash icon
  // for confirm/cancel), the second one actually deletes it — a stray tap on a
  // 20px icon shouldn't destroy someone's comment.
  pendingDeleteCommentId = signal<string | null>(null);
  deletingCommentId = signal<string | null>(null);
  likingPost = signal<string | null>(null);
  savingPost = signal<string | null>(null);

  // ── Dynamic content translation (Tamil) ────────────────────
  isTranslatingPosts = signal(false);
  isTranslatingComments = signal(false);
  isTranslatingDescription = signal(false);
  isTranslatingRules = signal(false);
  private translatedPostContent = signal<Map<string, string>>(new Map());
  private translatedCommentContent = signal<Map<string, string>>(new Map());
  private translatedDescription = signal<string | null>(null);
  private translatedCommunityReason = signal<string | null>(null);
  private translatedRules = signal<Map<number, string>>(new Map());

  constructor() {
    effect(() => {
      const version = this.language.languageVersion();
      const isTamil = this.language.isTamil();
      const posts = [...this.posts(), ...this.myPostsInCommunity()];
      if (!isTamil || posts.length === 0) {
        this.translatedPostContent.set(new Map());
        return;
      }
      this.translateVisiblePosts(posts, version);
    });

    effect(() => {
      const version = this.language.languageVersion();
      const isTamil = this.language.isTamil();
      const comments = Array.from(this.postComments().values()).flat();
      if (!isTamil || comments.length === 0) {
        this.translatedCommentContent.set(new Map());
        return;
      }
      this.translateVisibleComments(comments, version);
    });

    effect(() => {
      const version = this.language.languageVersion();
      const isTamil = this.language.isTamil();
      const description = this.community()?.description;
      if (!isTamil || !description) {
        this.translatedDescription.set(null);
        return;
      }
      this.translateDescription(description, version);
    });

    effect(() => {
      const version = this.language.languageVersion();
      const isTamil = this.language.isTamil();
      const reason = this.community()?.rejectionReason;
      if (!isTamil || !reason) {
        this.translatedCommunityReason.set(null);
        return;
      }
      this.translationService.translateFields({ reason }, 'ta')
        .subscribe((translated) => {
          if (this.language.languageVersion() !== version) return;
          this.translatedCommunityReason.set(translated['reason'] ?? reason);
        });
    });

    effect(() => {
      const version = this.language.languageVersion();
      const isTamil = this.language.isTamil();
      const rules = this.community()?.rules ?? [];
      if (!isTamil || rules.length === 0) {
        this.translatedRules.set(new Map());
        return;
      }
      const fields: Record<string, string> = {};
      rules.forEach((rule, index) => { if (rule) fields[String(index)] = rule; });
      if (Object.keys(fields).length === 0) return;

      this.isTranslatingRules.set(true);
      this.translationService.translateFields(fields, 'ta')
        .pipe(finalize(() => this.isTranslatingRules.set(false)))
        .subscribe((translated) => {
          if (this.language.languageVersion() !== version) return;
          const map = new Map<number, string>();
          for (const [key, value] of Object.entries(translated)) map.set(Number(key), value);
          this.translatedRules.set(map);
        });
    });
  }

  /** Read path templates use instead of a raw `rules[index]`. */
  displayRule(rule: string, index: number): string {
    return this.translatedRules().get(index) ?? rule;
  }

  private translateVisiblePosts(posts: Post[], requestVersion: number): void {
    const fields: Record<string, string> = {};
    for (const post of posts) {
      if (post.content) fields[post.id] = post.content;
      if (post.rejectionReason) fields[`${post.id}:reason`] = post.rejectionReason;
    }
    if (Object.keys(fields).length === 0) return;

    this.isTranslatingPosts.set(true);
    this.translationService.translateFields(fields, 'ta')
      .pipe(finalize(() => this.isTranslatingPosts.set(false)))
      .subscribe((translated) => {
        if (this.language.languageVersion() !== requestVersion) return;
        this.translatedPostContent.set(new Map(Object.entries(translated)));
      });
  }

  /** Read path templates use instead of `post.rejectionReason` directly. */
  displayPostRejectionReason(post: Post): string | undefined {
    return this.translatedPostContent().get(`${post.id}:reason`) ?? post.rejectionReason ?? undefined;
  }

  private translateVisibleComments(comments: Comment[], requestVersion: number): void {
    const fields: Record<string, string> = {};
    for (const comment of comments) {
      if (comment.content) fields[comment.id] = comment.content;
    }
    if (Object.keys(fields).length === 0) return;

    this.isTranslatingComments.set(true);
    this.translationService.translateFields(fields, 'ta')
      .pipe(finalize(() => this.isTranslatingComments.set(false)))
      .subscribe((translated) => {
        if (this.language.languageVersion() !== requestVersion) return;
        this.translatedCommentContent.set(new Map(Object.entries(translated)));
      });
  }

  private translateDescription(description: string, requestVersion: number): void {
    this.isTranslatingDescription.set(true);
    this.translationService.translateFields({ description }, 'ta')
      .pipe(finalize(() => this.isTranslatingDescription.set(false)))
      .subscribe((translated) => {
        if (this.language.languageVersion() !== requestVersion) return;
        this.translatedDescription.set(translated['description'] ?? description);
      });
  }

  /** Read path templates use instead of `post.content` directly. */
  displayPostContent(post: Post): string {
    return this.translatedPostContent().get(post.id) ?? post.content ?? '';
  }

  /** Read path templates use instead of `comment.content` directly. */
  displayCommentContent(comment: Comment): string {
    return this.translatedCommentContent().get(comment.id) ?? comment.content;
  }

  /** Read path templates use instead of `community()!.description` directly. */
  displayCommunityDescription(): string | undefined {
    return this.translatedDescription() ?? this.community()?.description ?? undefined;
  }

  /** Read path templates use instead of `community()!.rejectionReason` directly. */
  displayCommunityRejectionReason(): string | undefined {
    return this.translatedCommunityReason() ?? this.community()?.rejectionReason ?? undefined;
  }

  // Join / Leave — the confirmation popups live in app-community-join-modal
  // / app-community-leave-modal; this component only opens/closes them and
  // applies the result.
  joinModalOpen  = signal(false);
  leaveModalOpen = signal(false);

  // Add/Edit/Delete — the form lives in app-community-form-modal, the
  // confirm popup in app-community-delete-modal; this component only opens/
  // closes them and applies the result.
  deleteModalOpen        = signal(false);
  editCommunityModalOpen = signal(false);

  // Post options menu (three-dot)
  postMenuOpenId = signal<string | null>(null);

  // Report modal — shared between "Report Post" and "Report User"
  reportModalOpen = signal(false);
  reportTarget = signal<{ type: 'POST' | 'USER'; id: string } | null>(null);
  reportSubmitting = signal(false);

  // Overflow ("More") menu for tabs that don't fit in the tab bar
  moreTabsMenuOpen = signal(false);

  // Image lightbox preview
  lightboxOpen = signal(false);
  lightboxImages = signal<string[]>([]);
  activeImageIndex = signal(0);

  // Share modal
  shareModalOpen = signal(false);
  shareTargetPost = signal<Post | null>(null);

  // Shared-post deep link (opened via a share link's #post-<id> fragment)
  highlightedPostId = signal<string | null>(null);
  private pendingSharedPostId: string | null = null;

  // Edit post modal
  editingPost          = signal<Post | null>(null);
  editModalOpen        = signal(false);
  savingEdit           = signal(false);
  selectedEditType     = signal<PostType>('GENERAL');
  editExistingImages   = signal<string[]>([]);
  editImages           = signal<File[]>([]);
  editImageResetCounter = signal(0);
  // Existing video path kept separately from a newly picked file: sending
  // the path back unchanged is what tells the API to keep it, while null
  // clears it.
  editExistingVideo    = signal<string | null>(null);
  editVideo            = signal<File | null>(null);
  editVideoResetCounter = signal(0);

  // Delete post modal
  deletePostTarget    = signal<Post | null>(null);
  deletePostModalOpen = signal(false);
  deletingPost        = signal(false);

  // Pagination — posts
  currentPage = signal(1);
  totalPages  = signal(1);
  loadingMore = signal(false);

  // Pagination — members
  loadingMembers     = signal(false);
  membersError       = signal(false);
  membersPage        = signal(1);
  membersTotalPages  = signal(1);
  loadingMoreMembers = signal(false);

  // Forms
  readonly postContentMinLength = 3;
  readonly postContentMaxLength = 2000;

  @ViewChild('postBox') postBox?: ElementRef<HTMLTextAreaElement>;
  postEmojiOpen = signal(false);

  /** Inserts a picked emoji into the post box at the caret (never past the 2000 limit). */
  addPostEmoji(emoji: string): void {
    const el = this.postBox?.nativeElement;
    const control = this.postForm.get('content');
    const r = insertAtCursor(String(control?.value ?? ''), emoji, el?.selectionStart, el?.selectionEnd, this.postContentMaxLength);
    if (!r || !control) return;
    control.setValue(r.value);
    control.markAsDirty();
    setTimeout(() => {
      el?.focus();
      el?.setSelectionRange(r.caret, r.caret);
    });
  }
  fixPostGrammar(): void {
    const control = this.postForm.get('content');
    const text = String(control?.value ?? '').trim();
    if (!text || !control || this.fixingPostGrammar()) return;
    this.postGrammarError.set(null);
    this.postGrammarNoChange.set(false);
    this.fixingPostGrammar.set(true);
    this.writingService.fixGrammar(text).subscribe({
      next: ({ corrected, changed }) => {
        this.fixingPostGrammar.set(false);
        if (changed) {
          this.postGrammarUndo.set(String(control.value ?? ''));
          control.setValue(corrected);
          control.markAsDirty();
        } else {
          this.postGrammarNoChange.set(true);
        }
      },
      error: () => {
        this.fixingPostGrammar.set(false);
        this.postGrammarError.set('shared.writing.unavailable');
      },
    });
  }

  undoPostGrammar(): void {
    const previous = this.postGrammarUndo();
    if (previous === null) return;
    this.postForm.get('content')?.setValue(previous);
    this.postGrammarUndo.set(null);
  }

  readonly postContentPreviewLimit = 220;

  postForm: FormGroup = this.fb.group({
    content: ['', [Validators.required, Validators.minLength(this.postContentMinLength), Validators.maxLength(this.postContentMaxLength)]],
  });

  // Mobile compose FAB + popup (mobile-only UX; desktop keeps the inline
  // sidebar card and never sets this true).
  mobileComposeOpen = signal(false);
  editPostForm: FormGroup = this.fb.group({
    content: ['', [Validators.required, Validators.minLength(this.postContentMinLength), Validators.maxLength(this.postContentMaxLength)]],
  });
  commentForms: Map<string, FormGroup> = new Map();
  private deletePostModalRef: ComponentRef<DeletePostModalComponent> | null = null;
  private deletePostModalHost: HTMLElement | null = null;

  // ── Computed ──────────────────────────────────────────────
  currentUser    = computed(() => this.authService.currentUser());
  currentUserId  = computed(() => this.currentUser()?.id ?? '');

  isAdmin = computed(() => this.router.url.startsWith('/admin'));

  communityModes = computed(() => this.community()?.community_modes ?? ['ENQUIRE']);
  showHelpTab = computed(() => this.communityModes().includes('HELP'));
  showEmergencyTab = computed(() => this.communityModes().includes('EMERGENCY'));
  showEnquireTab = computed(() => this.communityModes().includes('ENQUIRE'));

  // `is_joined` comes from the API and is the authoritative answer; the
  // members list is only a fallback, since it's paginated (20 at a time) and
  // the caller can easily sit on a page that hasn't been fetched. The creator
  // is enrolled as a member when the community is created, so they need no
  // special case here.
  isMember = computed(() => {
    const uid = this.currentUserId();
    if (!uid) return false;
    if (this.community()?.is_joined) return true;
    return this.members().some((m) => m.user?.id === uid);
  });

  // Official read-only community (e.g. Tamilya): every user is a permanent
  // member, but only admins can post, like or comment.
  isReadOnlyCommunity = computed(() => !!this.community()?.is_readonly);

  // ── Community group chat ──
  // Server-decided: members (and admins) of a normal community. The owner still sees the tab while chat is off,
  // so they can turn it back on.
  chatState = signal<CommunityChatState | null>(null);
  chatUnread = signal(0);
  showChatTab = computed(() => {
    const st = this.chatState();
    return this.flags.chatEnabled() && !!st && (st.available || (st.reason === 'DISABLED' && st.isModerator));
  });
  private chatJoinedId: string | null = null;

  // In a read-only community a regular user has no composer, so the right-hand
  // sidebar shows a compact About card instead of sitting empty.
  showAboutSidebar = computed(() => this.isReadOnlyCommunity() && !this.isAdmin());

  backRoute = computed(() => this.isAdmin() ? '/admin/community' : '/user/community');

  // The tab button should light up the instant it's clicked, even while the
  // 150ms fade transition (and `activeTab` itself) hasn't switched over yet.
  displayTab = computed(() => this.pendingTab() ?? this.activeTab());

  // Highlights the "More" tab button when one of its overflow items is active
  isMoreTabActive = computed(() => this.displayTab() === 'members' || this.displayTab() === 'about');

  filteredPosts = computed(() => {
    const tab = this.activeTab();
    // Rejected/needs-info posts are only ever relevant to their owner
    // (surfaced under "My Posts" with the rejection reason + resubmit
    // action) — admins browsing the community feed don't need
    // already-rejected or needs-info posts cluttering it.
    const allPosts = this.posts().filter((p) => p.status !== 'REJECTED' && p.status !== 'NEEDS_INFO');
    switch (tab) {
      case 'help':      return allPosts.filter((p) => p.type === 'HELP');
      case 'emergency': return allPosts.filter((p) => p.type === 'EMERGENCY');
      case 'enquire':   return allPosts.filter((p) => p.type === 'ENQUIRY');
      default:          return allPosts;
    }
  });

  memberCount    = computed(() => this.community()?._count?.members ?? 0);
  postCount      = computed(() => this.community()?._count?.posts ?? 0);
  helpCount      = computed(() => this.posts().filter((p) => p.type === 'HELP' && p.status !== 'REJECTED' && p.status !== 'NEEDS_INFO').length);
  emergencyCount = computed(() => this.posts().filter((p) => p.type === 'EMERGENCY' && p.status !== 'REJECTED' && p.status !== 'NEEDS_INFO').length);
  enquiryCount   = computed(() => this.posts().filter((p) => p.type === 'ENQUIRY' && p.status !== 'REJECTED' && p.status !== 'NEEDS_INFO').length);

  filteredMyPosts = computed(() => {
    const type = this.myPostsFilterType();
    const posts = this.myPostsInCommunity();
    return type === 'ALL' ? posts : posts.filter((p) => p.type === type);
  });

  communityCreatorId = computed(() => {
    const c = this.community();
    return c?.createdBy?.id || c?.createdById || '';
  });

  isOwnerOfCommunity = computed(() => {
    const uid = this.currentUserId();
    return !!uid && uid === this.communityCreatorId();
  });

  communityAuthor = computed(() => {
    const c = this.community();
    if (!c) return null;

    if (c.createdBy) {
      return c.createdBy;
    }

    const creatorId = c.createdById;
    if (!creatorId) return null;

    const creatorMember = this.members().find((member) => member.user?.id === creatorId);
    if (creatorMember?.user) {
      return {
        id: creatorMember.user.id,
        userName: creatorMember.user.userName,
        displayName: creatorMember.user.displayName,
      };
    }

    return { id: creatorId, userName: '', displayName: 'Community Admin' };
  });

  displayMembers = computed(() => {
    const list = this.members();
    const creatorId = this.communityCreatorId();
    if (!creatorId || list.length < 2) return list;

    const creatorIndex = list.findIndex((member) => member.user?.id === creatorId);
    if (creatorIndex <= 0) return list;

    const next = [...list];
    const [creator] = next.splice(creatorIndex, 1);
    next.unshift(creator);
    return next;
  });

  daysActive = computed(() => {
    const c = this.community();
    if (!c) return 0;
    const dateStr = c.created_at ?? c.createdAt;
    return Math.floor((Date.now() - new Date(dateStr).getTime()) / (1000 * 60 * 60 * 24));
  });

  ngOnInit(): void {
    this.initForms();

    // Under OnPush, this component only re-renders when something it owns
    // actually changes — so relative timestamps ("5m ago") would otherwise
    // freeze until an unrelated interaction happens to trigger a re-render.
    // Ticking this signal periodically keeps them live.
    if (typeof window !== 'undefined') {
      this.clockTickIntervalId = window.setInterval(() => this.clockTick.update((n) => n + 1), 60_000);
    }

    this.setupRealtime();

    this.route.params.subscribe((params) => {
      const id = params['id'];
      if (id) {
        this.communityId.set(id);
        this.joinRealtimeCommunity(id);
        this.resetChat();
        // Read the fragment fresh on every navigation (not just the first),
        // so opening a shared link for a different community still works
        // if Angular reuses this component instance (e.g. same-route nav).
        this.pendingSharedPostId = this.parseSharedPostId(this.route.snapshot.fragment);
        this.loadCommunity();
        this.loadPosts();

        // "My Posts" tab badge and the member list are both account-scoped —
        // nothing to load for a guest (the Members tab and "My Posts" tab
        // stay hidden for them — see template).
        if (!this.authService.isAuthenticated()) return;

        // The "My Posts" tab badge reads this list, so it has to be fetched
        // with the page instead of lazily on first tab click — otherwise the
        // count only appears once the user has already opened the tab. Reset
        // first so navigating to another community can't show the previous
        // one's posts. Admins don't get the tab, so they don't get the call.
        this.myPostsInCommunity.set([]);
        this.myPostsLoaded.set(false);
        if (!this.isAdmin()) this.loadMyPostsInCommunity();
        this.membersPage.set(1);
        this.loadMembers();
        this.loadChatState();
      }
    });
  }

  private parseSharedPostId(fragment: string | null): string | null {
    if (!fragment) return null;
    const match = /^post-(.+)$/.exec(fragment);
    return match ? match[1] : null;
  }

  initForms(): void {
    this.postForm = this.fb.group({
      content: ['', [Validators.required, Validators.minLength(this.postContentMinLength), Validators.maxLength(this.postContentMaxLength)]],
    });
    this.editPostForm = this.fb.group({
      content: ['', [Validators.required, Validators.minLength(this.postContentMinLength), Validators.maxLength(this.postContentMaxLength)]],
    });
  }

  ngOnDestroy(): void {
    if (this.tabSwitchTimeoutId !== null) {
      clearTimeout(this.tabSwitchTimeoutId);
    }
    if (this.clockTickIntervalId !== null) {
      clearInterval(this.clockTickIntervalId);
    }
    this.leaveRealtime();
    this.resetChat();
    this.destroyDeletePostModal();
  }

  // ── Live updates (Socket.IO /community) ─────────────────────

  private joinRealtimeCommunity(id: string): void {
    if (!this.authService.isAuthenticated() || this.joinedCommunityId === id) return;
    this.leaveRealtime();
    this.joinedCommunityId = id;
    this.realtime.joinCommunity(id);
  }

  private leaveRealtime(): void {
    if (this.joinedCommunityId) this.realtime.leaveCommunity(this.joinedCommunityId);
    this.joinedCommunityId = null;
    this.expandedComments().forEach((postId) => this.realtime.leavePost(postId));
  }

  private patchPostCounts(postId: string, patch: { likes?: number; comments?: number }): void {
    this.posts.update((posts) => posts.map((p) => p.id === postId
      ? { ...p, _count: { comments: patch.comments ?? p._count?.comments ?? 0, likes: patch.likes ?? p._count?.likes ?? 0 } }
      : p));
  }

  private setupRealtime(): void {
    const rt = this.realtime;
    const mine = () => this.authService.currentUser()?.id;
    const here = (communityId: string) => communityId === this.communityId();

    rt.postCreated$.pipe(takeUntilDestroyed(this.destroyRef)).subscribe(({ post }) => {
      if (!here(post.communityId)) return;
      this.posts.update((list) => (list.some((p) => p.id === post.id) ? list : [post, ...list]));
    });
    rt.postUpdated$.pipe(takeUntilDestroyed(this.destroyRef)).subscribe(({ post }) => {
      if (!here(post.communityId)) return;
      // Keep this viewer's own like/save state; the broadcast is viewer-neutral.
      this.posts.update((list) => list.map((p) => p.id === post.id ? { ...post, isLiked: p.isLiked, isSaved: p.isSaved } : p));
    });
    rt.postRemoved$.pipe(takeUntilDestroyed(this.destroyRef)).subscribe(({ id, communityId }) => {
      if (!here(communityId)) return;
      this.posts.update((list) => list.filter((p) => p.id !== id));
    });
    rt.postLikes$.pipe(takeUntilDestroyed(this.destroyRef)).subscribe(({ postId, likeCount, actorId }) => {
      // The actor's own toggleLike is already optimistic; don't fight it.
      if (actorId === mine()) return;
      this.patchPostCounts(postId, { likes: likeCount });
    });
    rt.postComments$.pipe(takeUntilDestroyed(this.destroyRef)).subscribe(({ postId, commentCount }) =>
      this.patchPostCounts(postId, { comments: commentCount }));
    rt.commentCreated$.pipe(takeUntilDestroyed(this.destroyRef)).subscribe(({ comment, commentCount, actorId }) => {
      if (actorId === mine()) return; // submitComment already added it
      this.patchPostCounts(comment.postId, { comments: commentCount });
      if (!this.postComments().has(comment.postId)) return;
      this.postComments.update((map) => {
        const list = map.get(comment.postId) ?? [];
        if (list.some((c) => c.id === comment.id)) return map;
        const m = new Map(map);
        m.set(comment.postId, [comment, ...list]);
        return m;
      });
    });
    rt.commentDeleted$.pipe(takeUntilDestroyed(this.destroyRef)).subscribe(({ commentId, postId, commentCount }) => {
      this.patchPostCounts(postId, { comments: commentCount });
      this.postComments.update((map) => {
        const list = map.get(postId);
        if (!list || !list.some((c) => c.id === commentId)) return map;
        const m = new Map(map);
        m.set(postId, list.filter((c) => c.id !== commentId));
        return m;
      });
    });
    // Group chat: count what arrives while another tab is open; react to the room being closed.
    this.communityChat.message$.pipe(takeUntilDestroyed(this.destroyRef)).subscribe((m) => {
      if (!here(m.communityId) || m.senderId === mine()) return;
      if (this.activeTab() !== 'chat' || (typeof document !== 'undefined' && document.visibilityState !== 'visible')) {
        this.chatUnread.update((n) => n + 1);
      }
    });
    this.communityChat.closed$.pipe(takeUntilDestroyed(this.destroyRef)).subscribe((e) => {
      if (!here(e.communityId)) return;
      this.chatJoinedId = null;
      this.chatState.update((st) => st ? { ...st, available: false, chatEnabled: e.reason === 'banned' ? st.chatEnabled : false, reason: e.reason === 'banned' ? 'BANNED' : 'DISABLED' } : st);
      this.toast.error(e.reason === 'banned' ? 'communityChat.banned' : 'communityChat.closed');
    });
    // Anything missed while offline: reload the first page and the open comment threads.
    rt.reconnected$.pipe(takeUntilDestroyed(this.destroyRef)).subscribe(() => {
      if (!this.communityId()) return;
      this.currentPage.set(1);
      this.loadPosts();
      this.expandedComments().forEach((postId) => this.loadComments(postId));
    });
  }

  // ── Community group chat ──────────────────────────────────

  private resetChat(): void {
    if (this.chatJoinedId) this.communityChat.leave(this.chatJoinedId);
    this.chatJoinedId = null;
    this.chatState.set(null);
    this.chatUnread.set(0);
  }

  /** Asks the server whether this user has a chat here (membership, read-only, switched off) and joins its live room. */
  loadChatState(): void {
    const id = this.communityId();
    if (!id || !this.authService.isAuthenticated() || !this.flags.chatEnabled()) return;
    this.communityChat.getState(id).subscribe({
      next: (state) => {
        if (id !== this.communityId()) return;
        this.chatState.set(state);
        this.chatUnread.set(state.unread);
        if (state.available && this.chatJoinedId !== id) {
          this.chatJoinedId = id;
          void this.communityChat.join(id);
        } else if (!state.available && this.chatJoinedId === id) {
          this.communityChat.leave(id);
          this.chatJoinedId = null;
        }
        // A mention notification links here with ?tab=chat.
        if (state.available && this.route.snapshot.queryParamMap.get('tab') === 'chat' && this.activeTab() !== 'chat') this.setTab('chat');
      },
      error: () => this.chatState.set(null),
    });
  }

  onChatStateChange(patch: Partial<CommunityChatState>): void {
    this.chatState.update((st) => st ? { ...st, ...patch } : st);
  }

  /** The owner turns a switched-off chat back on. */
  turnChatOn(): void {
    this.communityChat.setChatEnabled(this.communityId(), true).subscribe({
      next: () => { this.toast.success('communityChat.turnedOn'); this.loadChatState(); },
      error: () => this.toast.error('messages.updateFailed'),
    });
  }

  getCommentForm(postId: string): FormGroup {
    if (!this.commentForms.has(postId)) {
      this.commentForms.set(
        postId,
        this.fb.group({
          content: ['', [Validators.required, Validators.minLength(1), Validators.maxLength(300)]],
        })
      );
    }
    return this.commentForms.get(postId)!;
  }

  // ── Data Loading ──────────────────────────────────────────

  loadCommunity(): void {
    this.loading.set(true);
    this.communityService.getCommunity(this.communityId()).subscribe({
      next: (community) => { this.community.set(community); this.loading.set(false); },
      error: () => { this.toast.error('shared.communityDetail.toast.failedLoadCommunity'); this.loading.set(false); },
    });
  }

  loadPosts(append = false): void {
    if (!append) { this.loadingPosts.set(true); } else { this.loadingMore.set(true); }

    const params: Record<string, any> = { page: this.currentPage(), limit: 10 };

    this.postService.getPosts(this.communityId(), params).subscribe({
      next: (response) => {
        if (append) {
          this.posts.update((current) => {
            const seen = new Set(current.map((p) => p.id));
            return [...current, ...response.data.filter((p) => !seen.has(p.id))];
          });
        } else {
          this.posts.set(response.data);
        }
        this.totalPages.set(response.totalPages);
        this.loadingPosts.set(false);
        this.loadingMore.set(false);

        if (!append) {
          this.resolveSharedPostDeepLink();
        }
      },
      error: () => {
        this.toast.error('shared.communityDetail.toast.failedLoadPosts');
        this.loadingPosts.set(false);
        this.loadingMore.set(false);
      },
    });
  }

  private resolveSharedPostDeepLink(): void {
    const postId = this.pendingSharedPostId;
    if (!postId) return;
    this.pendingSharedPostId = null;

    if (this.posts().some((p) => p.id === postId)) {
      this.highlightSharedPost(postId);
      return;
    }

    const requestedForCommunityId = this.communityId();
    this.postService.getPost(postId).subscribe({
      next: (post) => {
        // Bail if the user navigated to a different community while this was in flight.
        if (this.communityId() !== requestedForCommunityId) return;
        this.posts.update((list) => (list.some((p) => p.id === post.id) ? list : [post, ...list]));
        this.highlightSharedPost(postId);
      },
      error: () => this.toast.error('shared.communityDetail.toast.postNoLongerAvailable'),
    });
  }

  private highlightSharedPost(postId: string): void {
    this.highlightedPostId.set(postId);
    this.scheduleSharedPostScroll(postId);
    setTimeout(() => {
      if (this.highlightedPostId() === postId) {
        this.highlightedPostId.set(null);
      }
    }, 2500);
  }

  private scheduleSharedPostScroll(postId: string): void {
    if (typeof window === 'undefined') return;
    window.requestAnimationFrame(() => {
      window.requestAnimationFrame(() => this.scrollToSharedPost(postId));
    });
  }

  private scrollToSharedPost(postId: string, attempt = 0): void {
    if (typeof window === 'undefined' || typeof document === 'undefined') return;

    const target = document.querySelector<HTMLElement>(`[data-post-id="${postId}"]`);
    if (!target) {
      if (attempt < 6) {
        window.setTimeout(() => this.scrollToSharedPost(postId, attempt + 1), 16);
      }
      return;
    }

    const prefersReducedMotion = window.matchMedia('(prefers-reduced-motion: reduce)').matches;
    target.scrollIntoView({ behavior: prefersReducedMotion ? 'auto' : 'smooth', block: 'center' });
  }

  loadMembers(append = false): void {
    if (!append) {
      this.loadingMembers.set(true);
      this.membersError.set(false);
    } else {
      this.loadingMoreMembers.set(true);
    }

    this.communityService.getMembers(this.communityId(), this.membersPage(), 20).subscribe({
      next: (response) => {
        if (append) {
          this.members.update((current) => [...current, ...response.data]);
        } else {
          this.members.set(response.data);
        }
        this.membersTotalPages.set(response.totalPages);
        this.loadingMembers.set(false);
        this.loadingMoreMembers.set(false);
      },
      error: () => {
        this.membersError.set(true);
        this.loadingMembers.set(false);
        this.loadingMoreMembers.set(false);
      },
    });
  }

  loadMoreMembers(): void {
    if (this.membersPage() >= this.membersTotalPages() || this.loadingMoreMembers()) return;
    this.membersPage.update((p) => p + 1);
    this.loadMembers(true);
  }

  loadMore(): void {
    if (this.currentPage() < this.totalPages()) {
      this.currentPage.update((p) => p + 1);
      this.loadPosts(true);
    }
  }

  // ── Tab Navigation ────────────────────────────────────────

  setTab(tab: TabType): void {
    if (this.activeTab() === tab) return;

    // Cancel any switch that's still pending so rapid clicks can't leave
    // `tabTransition` cleared early or scroll to a tab that's no longer current.
    if (this.tabSwitchTimeoutId !== null) {
      clearTimeout(this.tabSwitchTimeoutId);
    }

    const token = ++this.tabSwitchToken;
    this.pendingTab.set(tab);
    this.tabTransition.set(true);

    this.tabSwitchTimeoutId = setTimeout(() => {
      this.tabSwitchTimeoutId = null;
      if (token !== this.tabSwitchToken) return;

      this.activeTab.set(tab);
      if (tab === 'chat') this.chatUnread.set(0);
      if (tab === 'myposts' && !this.myPostsLoaded() && !this.loadingMyPosts()) {
        this.loadMyPostsInCommunity();
      }
      switch (tab) {
        case 'help':      this.selectedPostType.set('HELP');      break;
        case 'emergency': this.selectedPostType.set('EMERGENCY'); break;
        case 'enquire':   this.selectedPostType.set('ENQUIRY');   break;
        default:          this.selectedPostType.set('GENERAL');   break;
      }
      this.tabTransition.set(false);
      this.pendingTab.set(null);
      this.scheduleTabPanelScroll(tab, token);
    }, 150);
  }

  private scheduleTabPanelScroll(tab: TabType, token: number): void {
    if (typeof window === 'undefined') return;
    window.requestAnimationFrame(() => {
      window.requestAnimationFrame(() => this.scrollToTabPanelStart(tab, token));
    });
  }

  private scrollToTabPanelStart(tab: TabType, token: number, attempt = 0): void {
    if (token !== this.tabSwitchToken) return;
    if (typeof window === 'undefined' || typeof document === 'undefined') return;

    const panel = document.querySelector<HTMLElement>(`[data-tab-panel="${tab}"] .cd-tab-panel-start`);
    if (!panel) {
      if (attempt < 6) {
        window.setTimeout(() => this.scrollToTabPanelStart(tab, token, attempt + 1), 16);
      }
      return;
    }

    const panelTop = panel.getBoundingClientRect().top;
    const stickyTabs = document.querySelector<HTMLElement>(`[data-tab-panel="${tab}"] .cd-tabs-sticky`);
    const tabsWrap = stickyTabs?.querySelector<HTMLElement>('.cd-tabs-wrap');
    const stickyTop = stickyTabs ? (parseFloat(window.getComputedStyle(stickyTabs).top) || 0) : 0;
    const stickyPadTop = stickyTabs ? (parseFloat(window.getComputedStyle(stickyTabs).paddingTop) || 0) : 0;
    const tabsHeight = (tabsWrap?.offsetHeight ?? stickyTabs?.offsetHeight ?? 0) + stickyPadTop;
    const breathingSpace = 10;
    const desiredPanelTop = stickyTop + tabsHeight + breathingSpace;
    const targetTop = Math.max(0, window.scrollY + panelTop - desiredPanelTop);

    if (Math.abs(window.scrollY - targetTop) <= 2) return;

    const prefersReducedMotion = window.matchMedia('(prefers-reduced-motion: reduce)').matches;
    window.scrollTo({
      top: targetTop,
      behavior: prefersReducedMotion ? 'auto' : 'smooth',
    });
  }

  // ── Post Creation ─────────────────────────────────────────

  setPostType(type: PostType): void { this.selectedPostType.set(type); }

  openMobileCompose(): void { this.mobileComposeOpen.set(true); }
  closeMobileCompose(): void { this.mobileComposeOpen.set(false); }

  onPostImagesChange(files: File[]): void {
    this.selectedPostImages.set(files);
  }

  onPostVideoChange(file: File | null): void {
    this.selectedPostVideo.set(file);
  }

  /**
   * A post carries images or a video, never both (the backend rejects the
   * combination), so each picker hides once the other has a selection.
   */
  readonly canPickPostImages = computed(() => this.selectedPostVideo() === null);
  readonly canPickPostVideo  = computed(() => this.selectedPostImages().length === 0);

  readonly canPickEditImages = computed(
    () => this.editVideo() === null && !this.editExistingVideo(),
  );
  readonly canPickEditVideo = computed(
    () => this.editImages().length === 0 && this.editExistingImages().length === 0,
  );

  onEditVideoChange(file: File | null): void {
    this.editVideo.set(file);
  }

  removeEditExistingVideo(): void {
    this.editExistingVideo.set(null);
  }

  submitPost(): void {
    if (this.postForm.invalid) { this.postForm.markAllAsTouched(); return; }

    this.submittingPost.set(true);
    const content = this.postForm.get('content')!.value;
    const type    = this.selectedPostType();
    const images  = this.selectedPostImages();
    const video   = this.selectedPostVideo();

    this.postService.createPost(this.communityId(), { content, type }, images.length > 0 ? images : undefined, video).subscribe({
      next: (post) => {
        const successMsg = this.isAdmin() ? 'Post published successfully!' : 'Post submitted! It will appear after approval.';
        this.toast.success(successMsg);
        this.postForm.reset();
        this.selectedPostImages.set([]);
        this.selectedPostVideo.set(null);
        this.postImageResetCounter.update((n) => n + 1);
        this.postVideoResetCounter.update((n) => n + 1);
        this.postGrammarUndo.set(null);
        this.postGrammarError.set(null);
        this.postGrammarNoChange.set(false);
        this.submittingPost.set(false);
        if (post.status === 'APPROVED') {
          this.posts.update((current) => (current.some((p) => p.id === post.id) ? current : [post, ...current]));
        }
        this.myPostsInCommunity.update((current) => [post, ...current]);
        this.mobileComposeOpen.set(false);
      },
      error: () => { this.toast.error('shared.communityDetail.toast.failedCreatePost'); this.submittingPost.set(false); },
    });
  }

  // ── My Posts (this community) ────────────────────────────────
  setMyPostsFilterType(type: 'ALL' | PostType): void {
    this.myPostsFilterType.set(type);
  }

  loadMyPostsInCommunity(): void {
    this.loadingMyPosts.set(true);
    this.postService.getMyPosts({ communityId: this.communityId(), page: 1, limit: 50 }).subscribe({
      next: (r) => { this.myPostsInCommunity.set(r.data); this.myPostsLoaded.set(true); this.loadingMyPosts.set(false); },
      error: () => this.loadingMyPosts.set(false),
    });
  }

  // ── Post Interactions ─────────────────────────────────────

  openImagePreview(images: string[], startIndex = 0): void {
    if (!images?.length) return;
    this.lightboxImages.set(images);
    this.activeImageIndex.set(Math.max(0, Math.min(startIndex, images.length - 1)));
    this.lightboxOpen.set(true);
  }

  closeImagePreview(): void {
    this.lightboxOpen.set(false);
    this.lightboxImages.set([]);
    this.activeImageIndex.set(0);
  }

  nextPreviewImage(): void {
    const images = this.lightboxImages();
    if (!images.length) return;
    this.activeImageIndex.update((current) => (current + 1) % images.length);
  }

  prevPreviewImage(): void {
    const images = this.lightboxImages();
    if (!images.length) return;
    this.activeImageIndex.update((current) => (current - 1 + images.length) % images.length);
  }

  getActivePreviewImage(): string | null {
    const images = this.lightboxImages();
    const index = this.activeImageIndex();
    if (!images.length || index < 0 || index >= images.length) return null;
    return images[index] ?? null;
  }

  toggleLike(post: Post): void {
    if (!this.requireEngagement()) return;
    if (this.likingPost() === post.id) return;

    this.likingPost.set(post.id);
    const currentlyLiked = !!post.isLiked;
    const action$ = currentlyLiked ? this.postService.unlikePost(post.id) : this.postService.likePost(post.id);
    const likeDelta = currentlyLiked ? -1 : 1;

    this.posts.update((posts) =>
      posts.map((p) =>
        p.id === post.id
          ? {
              ...p,
              isLiked: !currentlyLiked,
              _count: {
                ...p._count!,
                likes: Math.max(0, (p._count?.likes ?? 0) + likeDelta),
                comments: p._count?.comments ?? 0,
              },
            }
          : p
      )
    );

    action$.subscribe({
      next: () => {
        this.likingPost.set(null);
      },
      error: () => {
        this.posts.update((posts) =>
          posts.map((p) =>
            p.id === post.id
              ? {
                  ...p,
                  isLiked: currentlyLiked,
                  _count: {
                    ...p._count!,
                    likes: Math.max(0, (p._count?.likes ?? 0) - likeDelta),
                    comments: p._count?.comments ?? 0,
                  },
                }
              : p
          )
        );
        this.toast.error('shared.communityDetail.toast.failedUpdateLike');
        this.likingPost.set(null);
      },
    });
  }

  toggleSavePost(post: Post, event: MouseEvent): void {
    event.stopPropagation();
    if (!this.requireMembership()) return;
    if (this.savingPost() === post.id) return;

    this.savingPost.set(post.id);
    const wasSaved = !!post.isSaved;
    const action$ = wasSaved ? this.postService.unsavePost(post.id) : this.postService.savePost(post.id);

    this.posts.update((posts) => posts.map((p) => (p.id === post.id ? { ...p, isSaved: !wasSaved } : p)));

    action$.subscribe({
      next: () => this.savingPost.set(null),
      error: () => {
        this.posts.update((posts) => posts.map((p) => (p.id === post.id ? { ...p, isSaved: wasSaved } : p)));
        this.toast.error(wasSaved ? 'shared.communityDetail.toast.failedUnsavePost' : 'shared.communityDetail.toast.failedSavePost');
        this.savingPost.set(null);
      },
    });
  }

  isCommentByPostAuthor(post: Post, comment: Comment): boolean {
    return post.userId === comment.userId;
  }

  toggleComments(postId: string): void {
    this.expandedComments.update((set) => {
      const newSet = new Set(set);
      if (newSet.has(postId)) {
        newSet.delete(postId);
        this.realtime.leavePost(postId);
      } else {
        newSet.add(postId);
        this.realtime.joinPost(postId);
        if (!this.postComments().has(postId)) { this.loadComments(postId); }
      }
      return newSet;
    });
  }

  isCommentsExpanded(postId: string): boolean { return this.expandedComments().has(postId); }

  loadComments(postId: string): void {
    this.loadingComments.update((set) => { const s = new Set(set); s.add(postId); return s; });
    this.postService.getComments(postId).subscribe({
      next: (comments) => {
        this.postComments.update((map) => { const m = new Map(map); m.set(postId, comments); return m; });
        this.loadingComments.update((set) => { const s = new Set(set); s.delete(postId); return s; });
      },
      error: () => {
        this.loadingComments.update((set) => { const s = new Set(set); s.delete(postId); return s; });
      },
    });
  }

  getComments(postId: string): Comment[] { return this.postComments().get(postId) ?? []; }
  isLoadingComments(postId: string): boolean { return this.loadingComments().has(postId); }

  submitComment(postId: string): void {
    if (!this.requireEngagement()) return;
    const form = this.getCommentForm(postId);
    if (form.invalid) return;

    this.submittingComment.set(postId);
    const content = form.get('content')!.value;

    this.postService.addComment(postId, content).subscribe({
      next: (comment) => {
        this.postComments.update((map) => {
          const m = new Map(map);
          const existing = m.get(postId) ?? [];
          m.set(postId, existing.some((c) => c.id === comment.id) ? existing : [comment, ...existing]);
          return m;
        });
        this.posts.update((posts) =>
          posts.map((p) =>
            p.id === postId
              ? { ...p, _count: { ...p._count!, comments: (p._count?.comments ?? 0) + 1, likes: p._count?.likes ?? 0 } }
              : p
          )
        );
        form.reset();
        setTimeout(() => {
          const container = document.querySelector<HTMLElement>(`.comment-list-scroll[data-post-id="${postId}"]`);
          if (container) {
            container.scrollTo({ top: 0, behavior: 'smooth' });
          }
        }, 0);
        this.submittingComment.set(null);
      },
      error: () => { this.toast.error('shared.communityDetail.toast.failedAddComment'); this.submittingComment.set(null); },
    });
  }

  requestDeleteComment(commentId: string): void {
    this.pendingDeleteCommentId.set(commentId);
  }

  cancelDeleteComment(): void {
    this.pendingDeleteCommentId.set(null);
  }

  confirmDeleteComment(postId: string, comment: Comment): void {
    if (!this.canDeleteComment(comment)) return;

    this.deletingCommentId.set(comment.id);
    this.postService.deleteComment(comment.id).subscribe({
      next: () => {
        // The live `comment:deleted` event may already have removed it and set the count.
        const alreadyGone = !(this.postComments().get(postId) ?? []).some((c) => c.id === comment.id);
        this.postComments.update((map) => {
          const m = new Map(map);
          m.set(postId, (m.get(postId) ?? []).filter((c) => c.id !== comment.id));
          return m;
        });
        if (!alreadyGone) {
          this.posts.update((posts) =>
            posts.map((p) =>
              p.id === postId
                ? { ...p, _count: { comments: Math.max(0, (p._count?.comments ?? 1) - 1), likes: p._count?.likes ?? 0 } }
                : p
            )
          );
        }
        this.deletingCommentId.set(null);
        this.pendingDeleteCommentId.set(null);
        this.toast.success('shared.communityDetail.toast.commentDeleted');
      },
      error: () => {
        this.deletingCommentId.set(null);
        this.pendingDeleteCommentId.set(null);
        this.toast.error('shared.communityDetail.toast.failedDeleteComment');
      },
    });
  }

  /** One Share popup (Copy Link / WhatsApp / Other apps) serves both the
   * community itself and any individual post — `shareKind` picks which
   * target the modal's inputs are built from. */
  shareKind = signal<'post' | 'community'>('post');

  shareCommunity(event: Event): void {
    event.stopPropagation();
    this.shareKind.set('community');
    this.shareModalOpen.set(true);
  }

  sharePost(post: Post): void {
    this.shareKind.set('post');
    this.shareTargetPost.set(post);
    this.shareModalOpen.set(true);
  }

  closeShareModal(): void {
    this.shareModalOpen.set(false);
    this.shareTargetPost.set(null);
  }

  getCommunityShareUrl(): string {
    const community = this.community();
    return community ? this.shareSvc.getShareUrl('community', community.id) : '';
  }

  getPostShareUrl(postId: string): string {
    return this.shareSvc.getShareUrl('post', postId);
  }

  getShareText(post: Post): string {
    const compact = this.getCompactPostContent(post);
    if (!compact) return `${this.community()?.name ?? 'Community'} shared a post`;

    const previewLimit = 220;
    if (compact.length <= previewLimit) {
      return compact;
    }
    return `${compact.slice(0, previewLimit - 1).trimEnd()}...`;
  }

  private getCompactPostContent(post: Post): string {
    return (post.content || '').replace(/\s+/g, ' ').trim();
  }

  // ── Post Options Menu ─────────────────────────────────────

  @HostListener('document:click')
  onDocumentClick(): void {
    this.postMenuOpenId.set(null);
    this.moreTabsMenuOpen.set(false);
  }

  toggleMoreTabsMenu(event: MouseEvent): void {
    event.stopPropagation();
    this.moreTabsMenuOpen.update((v) => !v);
  }

  closeMoreTabsMenu(): void {
    this.moreTabsMenuOpen.set(false);
  }

  @HostListener('document:keydown.escape', ['$event'])
  onEscapeKey(event: KeyboardEvent): void {
    if (this.lightboxOpen()) {
      event.preventDefault();
      this.closeImagePreview();
      return;
    }
    if (this.shareModalOpen()) {
      event.preventDefault();
      this.closeShareModal();
      return;
    }
    if (this.deletePostModalOpen()) {
      event.preventDefault();
      this.closeDeletePostModal();
    }
  }

  @HostListener('document:keydown.arrowright', ['$event'])
  onArrowRightKey(event: KeyboardEvent): void {
    if (!this.lightboxOpen()) return;
    event.preventDefault();
    this.nextPreviewImage();
  }

  @HostListener('document:keydown.arrowleft', ['$event'])
  onArrowLeftKey(event: KeyboardEvent): void {
    if (!this.lightboxOpen()) return;
    event.preventDefault();
    this.prevPreviewImage();
  }

  togglePostMenu(postId: string, event: MouseEvent): void {
    event.stopPropagation();
    this.postMenuOpenId.update((id) => (id === postId ? null : postId));
  }

  canManagePost(post: Post): boolean {
    return this.isAdmin() || post.userId === this.currentUserId();
  }

  // Mirrors the backend rule in posts.service.deleteComment(): an admin can
  // remove any comment, everyone else only their own. The two id sources are
  // both needed — the comments list returns the author under `user`, while a
  // freshly posted comment comes back with a flat `userId`.
  canDeleteComment(comment: Comment): boolean {
    if (this.isAdmin()) return true;
    const uid = this.currentUserId();
    return !!uid && (comment.user?.id === uid || comment.userId === uid);
  }

  reportPost(post: Post): void {
    this.postMenuOpenId.set(null);
    this.reportTarget.set({ type: 'POST', id: post.id });
    this.reportModalOpen.set(true);
  }

  reportUser(userId: string | undefined, event: Event): void {
    event.stopPropagation();
    if (!userId) return;
    this.postMenuOpenId.set(null);
    this.reportTarget.set({ type: 'USER', id: userId });
    this.reportModalOpen.set(true);
  }

  /** Hides the author's posts and comments for this user (UGC store requirement). */
  blockAuthor(post: Post, event: Event): void {
    event.stopPropagation();
    const authorId = post.user?.id;
    this.postMenuOpenId.set(null);
    if (!authorId || !confirm(this.translate.instant('shared.block.confirm'))) return;
    this.userService.blockMember(authorId).subscribe({
      next: () => {
        this.posts.update((list) => list.filter((p) => p.user?.id !== authorId));
        this.toast.success('shared.block.blocked');
      },
      error: () => this.toast.error('shared.block.failed'),
    });
  }

  closeReportModal(): void {
    this.reportModalOpen.set(false);
    this.reportTarget.set(null);
  }

  submitReport(payload: { reason: ReportReason; details?: string }): void {
    const target = this.reportTarget();
    if (!target) return;
    this.reportSubmitting.set(true);
    const request: Observable<unknown> = target.type === 'POST'
      ? this.postService.reportPost(target.id, payload.reason, payload.details)
      : this.reportService.createReport('USER', target.id, payload.reason, payload.details);
    request.subscribe({
      next: () => {
        this.toast.success('shared.communityDetail.toast.postReportedOurTeamWill');
        this.reportSubmitting.set(false);
        this.closeReportModal();
      },
      error: () => {
        this.toast.error('shared.communityDetail.toast.failedReportPost');
        this.reportSubmitting.set(false);
      },
    });
  }

  // ── Edit Post ─────────────────────────────────────────────

  openEditPostModal(post: Post): void {
    this.postMenuOpenId.set(null);
    this.editingPost.set(post);
    this.selectedEditType.set(post.type);
    this.editPostForm.setValue({ content: post.content });
    this.editExistingImages.set([...(post.images ?? [])]);
    this.editImages.set([]);
    this.editImageResetCounter.update((n) => n + 1);
    this.editExistingVideo.set(post.video ?? null);
    this.editVideo.set(null);
    this.editVideoResetCounter.update((n) => n + 1);
    this.editModalOpen.set(true);
  }

  closeEditModal(): void {
    this.editModalOpen.set(false);
    this.editingPost.set(null);
    this.editExistingImages.set([]);
    this.editExistingVideo.set(null);
    this.editVideo.set(null);
    this.editPostForm.reset();
  }

  setEditPostType(type: PostType): void { this.selectedEditType.set(type); }

  onEditImagesChange(files: File[]): void { this.editImages.set(files); }

  removeEditExistingImage(index: number): void {
    this.editExistingImages.update((images) => images.filter((_, i) => i !== index));
  }

  saveEditPost(): void {
    if (this.editPostForm.invalid) { this.editPostForm.markAllAsTouched(); return; }
    const post = this.editingPost();
    if (!post) return;

    this.savingEdit.set(true);
    const content = this.editPostForm.get('content')!.value as string;
    const type    = this.selectedEditType();
    const retainedImages = this.editExistingImages();
    const images  = this.editImages();
    const video   = this.editVideo();
    // An empty string is how a multipart body says "clear it"; when a new
    // file is attached the API ignores this and stores the upload instead.
    const retainedVideo = this.editExistingVideo() ?? '';

    this.postService.updatePost(post.id, { content, type, images: retainedImages, video: retainedVideo }, images.length > 0 ? images : undefined, video).subscribe({
      next: (updated) => {
        this.posts.update((current) => current.map((p) => (p.id === updated.id ? { ...p, ...updated } : p)));
        this.myPostsInCommunity.update((current) => current.map((p) => (p.id === updated.id ? { ...p, ...updated } : p)));
        const resubmitted = (post.status === 'REJECTED' || post.status === 'NEEDS_INFO') && updated.status === 'PENDING';
        this.toast.success(resubmitted ? 'Post updated and resubmitted for approval!' : 'Post updated successfully!');
        this.savingEdit.set(false);
        this.closeEditModal();
      },
      error: () => { this.toast.error('shared.communityDetail.toast.failedUpdatePost'); this.savingEdit.set(false); },
    });
  }

  // ── Delete Post ───────────────────────────────────────────

  openDeletePostModal(post: Post): void {
    this.postMenuOpenId.set(null);
    this.deletePostTarget.set(post);
    this.deletingPost.set(false);
    this.deletePostModalOpen.set(true);
    this.renderDeletePostModal();
  }

  closeDeletePostModal(): void {
    this.deletePostModalOpen.set(false);
    this.deletePostTarget.set(null);
    this.deletingPost.set(false);
    this.destroyDeletePostModal();
  }

  confirmDeletePost(): void {
    const post = this.deletePostTarget();
    if (!post) return;

    this.deletingPost.set(true);
    this.updateDeletePostModalInputs();
    this.postService.deletePost(post.id).subscribe({
      next: () => {
        this.posts.update((current) => current.filter((p) => p.id !== post.id));
        this.community.update((current) => {
          if (!current) return current;
          const currentMembers = current._count?.members ?? 0;
          const currentPosts = current._count?.posts ?? 0;
          return {
            ...current,
            _count: {
              members: currentMembers,
              posts: Math.max(0, currentPosts - 1),
            },
          };
        });
        this.toast.success('shared.communityDetail.toast.postDeletedSuccessfully');
        this.deletingPost.set(false);
        this.closeDeletePostModal();
      },
      error: () => {
        this.toast.error('shared.communityDetail.toast.failedDeletePost');
        this.deletingPost.set(false);
        this.updateDeletePostModalInputs();
      },
    });
  }

  // ── Admin Actions ─────────────────────────────────────────

  openDeleteModal():  void { this.deleteModalOpen.set(true); }
  closeDeleteModal(): void { this.deleteModalOpen.set(false); }

  openEditCommunityModal(): void {
    this.editCommunityModalOpen.set(true);
  }

  closeEditCommunityModal(): void {
    this.editCommunityModalOpen.set(false);
  }

  onCommunitySaved(updated: Community): void {
    this.community.set(updated);
  }

  openJoinModal(): void {
    if (!this.authService.isAuthenticated()) {
      this.router.navigate(['/auth/register'], { queryParams: { returnUrl: this.router.url } });
      return;
    }
    this.joinModalOpen.set(true);
  }

  closeJoinModal(): void {
    this.joinModalOpen.set(false);
  }

  onCommunityJoined(): void {
    this.membersPage.set(1);
    this.loadMembers();
    this.community.update((c) =>
      c ? { ...c, is_joined: true, _count: { ...c._count!, members: (c._count?.members ?? 0) + 1 } } : c
    );
    this.loadChatState();
  }

  openLeaveModal(): void {
    this.leaveModalOpen.set(true);
  }

  closeLeaveModal(): void {
    this.leaveModalOpen.set(false);
  }

  onCommunityLeft(): void {
    this.membersPage.set(1);
    this.loadMembers();
    this.community.update((c) =>
      c ? { ...c, is_joined: false, _count: { ...c._count!, members: Math.max(0, (c._count?.members ?? 0) - 1) } } : c
    );
    this.resetChat();
    if (this.activeTab() === 'chat') this.setTab('posts');
    this.loadChatState();
  }

  onCommunityDeleted(): void {
    this.router.navigate([this.backRoute()]);
  }

  getDeletePostPreview(): string | null {
    const content = this.deletePostTarget()?.content;
    if (!content) return null;
    return `${content.slice(0, 120)}${content.length > 120 ? '...' : ''}`;
  }

  private renderDeletePostModal(): void {
    if (!this.deletePostModalOpen()) return;

    if (!this.deletePostModalRef) {
      const host = document.createElement('div');
      document.body.appendChild(host);

      const ref = createComponent(DeletePostModalComponent, {
        environmentInjector: this.environmentInjector,
        hostElement: host,
      });

      ref.instance.cancel.subscribe(() => this.closeDeletePostModal());
      ref.instance.confirm.subscribe(() => this.confirmDeletePost());

      this.appRef.attachView(ref.hostView);

      this.deletePostModalRef = ref;
      this.deletePostModalHost = host;
    }

    this.updateDeletePostModalInputs();
  }

  private updateDeletePostModalInputs(): void {
    if (!this.deletePostModalRef) return;
    this.deletePostModalRef.instance.open = this.deletePostModalOpen();
    this.deletePostModalRef.instance.deleting = this.deletingPost();
    this.deletePostModalRef.instance.previewContent = this.getDeletePostPreview();
    this.deletePostModalRef.changeDetectorRef.detectChanges();
  }

  private destroyDeletePostModal(): void {
    if (!this.deletePostModalRef) return;

    this.appRef.detachView(this.deletePostModalRef.hostView);
    this.deletePostModalRef.destroy();
    this.deletePostModalRef = null;

    if (this.deletePostModalHost) {
      this.deletePostModalHost.remove();
      this.deletePostModalHost = null;
    }
  }

  getCommunityStatus(): { label: string; cls: string } {
    const c = this.community();
    if (!c) return { label: 'shared.communityDetail.status.unknown', cls: '' };
    const active = c.is_active ?? c.isActive;
    return active
      ? { label: 'shared.communityDetail.status.active',   cls: 'cd-status-active'   }
      : { label: 'shared.communityDetail.status.inactive', cls: 'cd-status-inactive' };
  }

  getApprovalStatus(): { label: string; cls: string; icon: string } | null {
    const c = this.community();
    if (!c) return null;
    if (c.status === 'PENDING')  return { label: 'shared.communityDetail.status.pending', cls: 'cd-status-pending',  icon: 'bi-hourglass-split' };
    if (c.status === 'REJECTED') return { label: 'shared.communityDetail.status.rejected', cls: 'cd-status-rejected', icon: 'bi-x-circle-fill' };
    if (c.status === 'NEEDS_INFO') return { label: 'shared.communityDetail.status.needsInfo', cls: 'cd-status-needs-info', icon: 'bi-question-circle-fill' };
    return null;
  }

  canPostInCommunity(): boolean {
    return this.community()?.status === 'APPROVED' && this.canEngage();
  }

  // Gates the mobile-only compose FAB. Keyed off `activeTab()` (the
  // committed tab), not `displayTab()` (the instant-highlight tab during
  // the 150ms switch transition) — `selectedPostType()`, which drives the
  // FAB's color, only updates inside the same delayed commit as
  // `activeTab` (see setTab()), so keying visibility off `activeTab()`
  // keeps visibility and color changing in the same tick.
  showComposeFab = computed(() => {
    const tab = this.activeTab();
    const composable = tab === 'posts' || tab === 'help' || tab === 'emergency' || tab === 'enquire';
    return composable && this.canPostInCommunity();
  });

  // Reuses the same i18n keys already used for each tab's compose-card
  // label (askHelp / requestEmergencyAssistance / raiseEnquiry).
  composeModalTitleKey = computed(() => {
    switch (this.selectedPostType()) {
      case 'HELP':      return 'shared.communityDetail.askHelp';
      case 'EMERGENCY': return 'shared.communityDetail.requestEmergencyAssistance';
      case 'ENQUIRY':   return 'shared.communityDetail.raiseEnquiry';
      default:          return 'shared.communityDetail.shareSomethingCommunity';
    }
  });

  // Read-only mode for non-members: browsing a community is open, but posting,
  // liking and commenting all require joining first (the backend enforces the
  // same rule — see assertCommunityMember in posts.service.ts). The admin view
  // is exempt so the console can still moderate any community.
  canInteract(): boolean {
    return this.isAdmin() || this.isMember();
  }

  // Guard shared by the interaction handlers, so a stale view (or a fiddled
  // DOM) can't fire a request the server will only reject.
  private requireMembership(): boolean {
    if (this.canInteract()) return true;
    this.toast.info('shared.communityDetail.toast.joinToInteract');
    return false;
  }

  // Posting, liking and commenting — on top of membership, a read-only
  // community limits these to admins (backend: assertCommunityMember).
  // Saving a post stays a plain membership check, since it changes nothing
  // inside the community.
  canEngage(): boolean {
    return this.isAdmin() || (this.canInteract() && !this.isReadOnlyCommunity());
  }

  private requireEngagement(): boolean {
    if (!this.requireMembership()) return false;
    if (this.canEngage()) return true;
    this.toast.info('shared.communityDetail.toast.readOnly');
    return false;
  }

  getVisibilityInfo(): { label: string; icon: string; cls: string } {
    const c = this.community();
    if (!c) return { label: 'shared.communityDetail.visibilityLabel.default', icon: 'bi-eye',        cls: 'cd-vis--default' };
    if (c.is_private) return { label: 'shared.communityDetail.visibilityLabel.private', icon: 'bi-lock-fill', cls: 'cd-vis--private' };
    if (c.is_global)  return { label: 'shared.communityDetail.visibilityLabel.global',  icon: 'bi-globe2',    cls: 'cd-vis--global'  };
    return { label: 'shared.communityDetail.visibilityLabel.default', icon: 'bi-eye', cls: 'cd-vis--default' };
  }

  // ── Utility ───────────────────────────────────────────────

  shouldTruncatePost(content: string | undefined | null): boolean {
    return (content?.length ?? 0) > this.postContentPreviewLimit;
  }

  isPostExpanded(postId: string): boolean {
    return this.expandedPostContent().has(postId);
  }

  togglePostExpanded(postId: string): void {
    this.expandedPostContent.update((current) => {
      const next = new Set(current);
      if (next.has(postId)) {
        next.delete(postId);
      } else {
        next.add(postId);
      }
      return next;
    });
  }

  getPostPreview(content: string | undefined | null): string {
    const text = content ?? '';
    if (!this.shouldTruncatePost(text)) return text;
    return `${text.slice(0, this.postContentPreviewLimit).trimEnd()}...`;
  }

  getPostTypeBadge(type: PostType): { label: string; class: string; icon: string } {
    switch (type) {
      case 'EMERGENCY': return { label: 'shared.communityDetail.postTypeBadge.emergency', class: 'bg-danger',   icon: 'bi-exclamation-triangle-fill' };
      case 'HELP':      return { label: 'shared.communityDetail.postTypeBadge.help',      class: 'bg-warning text-dark',   icon: 'bi-life-preserver'            };
      case 'ENQUIRY':   return { label: 'shared.communityDetail.postTypeBadge.enquiry',   class: 'bg-enquire',             icon: 'bi-question-circle-fill'      };
      default:          return { label: 'shared.communityDetail.postTypeBadge.general',   class: 'bg-primary',             icon: 'bi-chat-dots-fill'            };
    }
  }

  getTimeAgo(dateStr: string): string {
    // Reading this signal makes the calling template expression re-evaluate
    // as clockTick ticks, so "5m ago" keeps advancing under OnPush.
    this.clockTick();
    return this.relativeTime.format(dateStr);
  }

  formatDate(dateStr: string): string {
    return new Date(dateStr).toLocaleDateString('en-US', { year: 'numeric', month: 'long', day: 'numeric' });
  }

  getUserInitials(user?: { displayName?: string; userName?: string } | null): string {
    if (!user) return '?';
    return (user.displayName || user.userName || '').charAt(0).toUpperCase() || '?';
  }

  getUserFullName(user?: { displayName?: string; userName?: string } | null): string {
    if (!user) return this.translate.instant('shared.communityDetail.unknownUser');
    return user.displayName || user.userName || 'Unknown User';
  }

  isCommunityCreator(member: CommunityMember): boolean {
    const creatorId = this.communityCreatorId();
    return !!creatorId && member.user?.id === creatorId;
  }
}

import { Injectable, inject, signal } from '@angular/core';
import { HttpClient, HttpEvent, HttpEventType } from '@angular/common/http';
import { Observable, Subscription, of, timer } from 'rxjs';
import { catchError, filter, map, shareReplay, tap } from 'rxjs/operators';
import { environment } from '../../../environments/environment';
import { ApiService } from './api.service';
import { AuthService } from './auth.service';
import {
  CursorPage,
  MyReelsResponse,
  PaginatedResponse,
  Reel,
  ReelAdminStats,
  ReelCategory,
  ReelComment,
  ReelConfig,
  ReelExplore,
  ReelTrack,
  ReelTrackLicenceType,
  ReelFeedTab,
  ReelStatus,
  ReelUpdate,
  ReelUploadOptions,
  ReelVisibility,
} from '../models';

/** Upload progress, then the created (still PROCESSING) reel. */
export type ReelUploadEvent = { kind: 'progress'; percent: number } | { kind: 'done'; reel: Reel };

export type ReelUploadStatus = 'uploading' | 'processing' | 'done' | 'error';

/** State of the one background upload a member can have in flight at a time. */
export interface ActiveReelUpload {
  status: ReelUploadStatus;
  percent: number;
  reel: Reel | null;
  errorKey: string | null;
}

export interface AdminReelsParams {
  id?: string;
  status?: ReelStatus;
  visibility?: ReelVisibility;
  categoryId?: number;
  search?: string;
  featured?: boolean;
  reported?: boolean;
  dateFrom?: string;
  dateTo?: string;
  page?: number;
  limit?: number;
}

const SESSION_KEY = 'reels.session';

@Injectable({ providedIn: 'root' })
export class ReelService {
  private api = inject(ApiService);
  private http = inject(HttpClient);
  private auth = inject(AuthService);

  constructor() {
    // Both of these are per-user: without this, logging out and back in as
    // someone else in the same tab would leak the previous member's pending
    // review badge and — worse — their in-progress/failed upload banner.
    // Reset on every auth change (not just logout) so there is no window
    // where a stale value from the last identity could be shown.
    this.auth.authStateChanges$.subscribe(() => {
      this.pendingCount.set(0);
      this.dismissActiveUpload();
    });
  }

  /**
   * Server-side feature flag + limits. Null until loaded; `enabled` false (or
   * an unreachable server) means every Reels entry point stays hidden.
   */
  readonly config = signal<ReelConfig | null>(null);
  private config$?: Observable<ReelConfig | null>;

  loadConfig(): Observable<ReelConfig | null> {
    this.config$ ??= this.api.get<ReelConfig>('/reels/config').pipe(
      catchError(() => of(null)),
      tap((config) => this.config.set(config)),
      shareReplay(1),
    );
    return this.config$;
  }

  /**
   * Reels waiting for admin review. Shared state (not fetched per component)
   * so the admin sidebar badge drops the moment the moderation page clears
   * the queue, instead of waiting for the next navigation.
   */
  readonly pendingCount = signal(0);

  refreshPendingCount(): void {
    this.getPendingCount()
      .pipe(catchError(() => of(null)))
      .subscribe((res) => {
        if (res) this.pendingCount.set(res.count);
      });
  }

  // ── Feeds / discovery ────────────────────────────────────────────────────
  getFeed(tab: ReelFeedTab, cursor?: string | null, categoryId?: number | null, limit = 10): Observable<CursorPage<Reel>> {
    return this.api.get<CursorPage<Reel>>('/reels/feed', { tab, cursor, categoryId, limit });
  }

  getExplore(): Observable<ReelExplore> {
    return this.api.get<ReelExplore>('/reels/explore');
  }

  search(params: {
    q?: string;
    hashtag?: string;
    categoryId?: number | null;
    userId?: string;
    cursor?: string | null;
    limit?: number;
  }): Observable<CursorPage<Reel>> {
    return this.api.get<CursorPage<Reel>>('/reels/search', params);
  }

  getCategories(includeInactive = false): Observable<ReelCategory[]> {
    return this.api.get<ReelCategory[]>('/reels/categories', includeInactive ? { all: 'true' } : {});
  }

  getReel(id: string): Observable<Reel> {
    return this.api.get<Reel>(`/reels/${id}`);
  }

  getMine(params: { status?: ReelStatus; page?: number; limit?: number } = {}): Observable<MyReelsResponse> {
    return this.api.get<MyReelsResponse>('/reels/me', params);
  }

  getSaved(params: { page?: number; limit?: number } = {}): Observable<PaginatedResponse<Reel>> {
    return this.api.get<PaginatedResponse<Reel>>('/reels/me/saved', params);
  }

  // ── Create ───────────────────────────────────────────────────────────────
  /**
   * Sends the source video with the trim/mute/cover choices. Emits upload
   * progress (ApiService has no progress-reporting call, hence HttpClient
   * here), then the new reel once the server has queued it for processing.
   */
  upload(file: File, options: ReelUploadOptions): Observable<ReelUploadEvent> {
    const form = new FormData();
    form.append('trimStartMs', String(Math.round(options.trimStartMs)));
    form.append('trimEndMs', String(Math.round(options.trimEndMs)));
    form.append('muted', String(options.muted));
    form.append('coverTimeMs', String(Math.round(options.coverTimeMs)));
    form.append('coverFocusX', String(Math.round(options.coverFocusX ?? 50)));
    form.append('coverFocusY', String(Math.round(options.coverFocusY ?? 50)));
    if (options.trackId) {
      form.append('trackId', options.trackId);
      form.append('trackStartMs', String(Math.round(options.trackStartMs ?? 0)));
      form.append('originalVolume', String(Math.round(options.originalVolume ?? 100)));
      form.append('musicVolume', String(Math.round(options.musicVolume ?? 70)));
    } else {
      form.append('originalVolume', String(Math.round(options.originalVolume ?? 100)));
    }
    // Publish details — collected up front, there is no later "finish" step.
    if (options.caption) form.append('caption', options.caption);
    for (const tag of options.hashtags ?? []) form.append('hashtags[]', tag);
    if (options.categoryId != null) form.append('categoryId', String(options.categoryId));
    if (options.location) form.append('location', options.location);
    form.append('visibility', options.visibility);
    form.append('rightsConfirmed', 'true');
    // The file goes last so the text fields are parsed before the stream.
    form.append('video', file, file.name);

    return this.http
      .post<Reel>(`${environment.apiUrl}/reels/uploads`, form, { reportProgress: true, observe: 'events' })
      .pipe(
        map((event: HttpEvent<Reel>): ReelUploadEvent | null => {
          if (event.type === HttpEventType.UploadProgress) {
            return { kind: 'progress', percent: event.total ? Math.round((event.loaded / event.total) * 100) : 0 };
          }
          if (event.type === HttpEventType.Response && event.body) return { kind: 'done', reel: event.body };
          return null;
        }),
        filter((event): event is ReelUploadEvent => event !== null),
      );
  }

  // ── Background upload (Instagram-style) ─────────────────────────────────
  /**
   * Publish kicks the upload off here instead of in the create component, so
   * it keeps running (and this state keeps updating) after the member is
   * redirected away to the Reels feed. There is only ever one at a time.
   */
  readonly activeUpload = signal<ActiveReelUpload | null>(null);
  private activeUploadSub?: Subscription;
  private activePollSub?: Subscription;
  private lastUpload?: { file: File; options: ReelUploadOptions };

  startBackgroundUpload(file: File, options: ReelUploadOptions): void {
    this.activeUploadSub?.unsubscribe();
    this.activePollSub?.unsubscribe();
    this.lastUpload = { file, options };
    this.activeUpload.set({ status: 'uploading', percent: 0, reel: null, errorKey: null });

    this.activeUploadSub = this.upload(file, options).subscribe({
      next: (event) => {
        if (event.kind === 'progress') {
          this.activeUpload.update((u) => (u ? { ...u, percent: event.percent } : u));
          return;
        }
        const status: ReelUploadStatus = event.reel.status === 'PROCESSING' ? 'processing' : 'done';
        this.activeUpload.set({ status, percent: 100, reel: event.reel, errorKey: null });
        if (status === 'processing') this.pollActiveUpload(event.reel.id);
      },
      error: (err) => {
        this.activeUpload.update((u) => (u ? { ...u, status: 'error', errorKey: this.uploadErrorKey(err) } : u));
      },
    });
  }

  /** Checks every 3s until the server has finished (or given up on) the video. */
  private pollActiveUpload(reelId: string): void {
    this.activePollSub?.unsubscribe();
    this.activePollSub = timer(2000, 3000).subscribe(() => {
      this.getReel(reelId).subscribe({
        next: (reel) => {
          if (this.activeUpload()?.reel?.id !== reelId) return;
          this.activeUpload.set({ status: reel.status === 'PROCESSING' ? 'processing' : 'done', percent: 100, reel, errorKey: null });
          if (reel.status !== 'PROCESSING') this.activePollSub?.unsubscribe();
        },
        // A dropped poll is retried on the next tick.
        error: () => undefined,
      });
    });
  }

  retryActiveUpload(): void {
    if (this.lastUpload) this.startBackgroundUpload(this.lastUpload.file, this.lastUpload.options);
  }

  dismissActiveUpload(): void {
    this.activeUploadSub?.unsubscribe();
    this.activePollSub?.unsubscribe();
    this.activeUpload.set(null);
  }

  private uploadErrorKey(err: { status?: number; error?: { code?: string } }): string {
    switch (err?.error?.code) {
      case 'REEL_DAILY_LIMIT':
        return 'user.reels.create.error.dailyLimit';
      case 'REEL_CATEGORY_REQUIRED':
        return 'user.reels.create.details.categoryRequired';
      case 'REELS_PUBLISHING_DISABLED':
      case 'REELS_PROCESSING_UNAVAILABLE':
        return 'user.reels.create.error.unavailable';
      case 'UPLOAD_LIMIT_FILE_SIZE':
        return 'user.reels.create.error.sizeGeneric';
      case 'UPLOAD_INVALID_TYPE':
        return 'user.reels.create.error.type';
      default:
        if (err?.status === 413) return 'user.reels.create.error.sizeGeneric';
        // reelUploadLimiter (10 uploads / 10 min) answers 429 with a plain
        // message and no `code`, so it would otherwise fall through to the
        // misleading "check your connection" copy below.
        if (err?.status === 429) return 'errors.http.429';
        return 'user.reels.create.error.upload';
    }
  }

  /** The result card's supporting line once a background upload lands. */
  activeUploadMessage(reel: Reel): string {
    if (reel.status === 'PROCESSING') return 'user.reels.toast.publishWhenReady';
    if (reel.status === 'PENDING') return 'user.reels.toast.pendingReview';
    return reel.visibility === 'PRIVATE' ? 'user.reels.toast.publishedPrivate' : 'user.reels.toast.published';
  }

  retry(id: string): Observable<Reel> {
    return this.api.post<Reel>(`/reels/${id}/retry`);
  }

  update(id: string, data: ReelUpdate): Observable<Reel> {
    return this.api.patch<Reel>(`/reels/${id}`, data);
  }

  publish(id: string): Observable<Reel> {
    return this.api.post<Reel>(`/reels/${id}/publish`, { rightsConfirmed: true });
  }

  remove(id: string, reason?: string): Observable<{ message: string }> {
    return this.api.delete<{ message: string }>(`/reels/${id}`, reason ? { reason } : undefined);
  }

  // ── Engagement ───────────────────────────────────────────────────────────
  like(id: string): Observable<{ likeCount: number }> {
    return this.api.post<{ likeCount: number }>(`/reels/${id}/like`);
  }

  unlike(id: string): Observable<{ likeCount: number }> {
    return this.api.delete<{ likeCount: number }>(`/reels/${id}/like`);
  }

  save(id: string): Observable<{ message: string }> {
    return this.api.post<{ message: string }>(`/reels/${id}/save`);
  }

  unsave(id: string): Observable<{ message: string }> {
    return this.api.delete<{ message: string }>(`/reels/${id}/save`);
  }

  getComments(id: string, cursor?: string | null, limit = 20): Observable<CursorPage<ReelComment> & { total: number }> {
    return this.api.get<CursorPage<ReelComment> & { total: number }>(`/reels/${id}/comments`, { cursor, limit });
  }

  addComment(id: string, content: string): Observable<ReelComment & { commentCount: number }> {
    return this.api.post<ReelComment & { commentCount: number }>(`/reels/${id}/comments`, { content });
  }

  deleteComment(commentId: string): Observable<{ commentCount: number }> {
    return this.api.delete<{ commentCount: number }>(`/reels/comments/${commentId}`);
  }

  /** Fire-and-forget: a lost view report must never disturb playback. */
  recordView(id: string, watchMs: number, completed: boolean): void {
    this.api
      .post(`/reels/${id}/view`, { watchMs: Math.round(watchMs), completed, sessionId: this.sessionId() })
      .pipe(catchError(() => of(null)))
      .subscribe();
  }

  /**
   * Same as `recordView`, but for the `pagehide` moment: an in-flight
   * HttpClient request is aborted when the tab actually closes, so this
   * goes around Angular entirely with a `keepalive` fetch, which the browser
   * guarantees to finish even after the page is gone.
   */
  recordViewOnUnload(id: string, watchMs: number, completed: boolean): void {
    const token = localStorage.getItem('accessToken');
    void fetch(`${environment.apiUrl}/reels/${id}/view`, {
      method: 'POST',
      keepalive: true,
      headers: {
        'Content-Type': 'application/json',
        ...(token ? { Authorization: `Bearer ${token}` } : {}),
      },
      body: JSON.stringify({ watchMs: Math.round(watchMs), completed, sessionId: this.sessionId() }),
    }).catch(() => undefined);
  }

  recordShare(id: string): void {
    this.api
      .post(`/reels/${id}/share`)
      .pipe(catchError(() => of(null)))
      .subscribe();
  }

  /**
   * Random per-browser id so a guest's repeat views are not counted twice.
   * It identifies nothing but this browser's reels session.
   */
  private sessionId(): string {
    try {
      let id = localStorage.getItem(SESSION_KEY);
      if (!id) {
        id = crypto.randomUUID().replace(/-/g, '');
        localStorage.setItem(SESSION_KEY, id);
      }
      return id;
    } catch {
      return 'anonymous-session';
    }
  }

  // ── Admin ────────────────────────────────────────────────────────────────
  adminList(params: AdminReelsParams = {}): Observable<PaginatedResponse<Reel>> {
    return this.api.get<PaginatedResponse<Reel>>('/reels/admin', params);
  }

  adminStats(): Observable<ReelAdminStats> {
    return this.api.get<ReelAdminStats>('/reels/admin/stats');
  }

  getPendingCount(): Observable<{ count: number }> {
    return this.api.get<{ count: number }>('/reels/pending-count');
  }

  approve(id: string): Observable<Reel> {
    return this.api.put<Reel>(`/reels/${id}/approve`);
  }

  reject(id: string, reason?: string): Observable<Reel> {
    return this.api.put<Reel>(`/reels/${id}/reject`, { reason });
  }

  hide(id: string, reason: string): Observable<Reel> {
    return this.api.put<Reel>(`/reels/${id}/hide`, { reason });
  }

  unhide(id: string): Observable<Reel> {
    return this.api.put<Reel>(`/reels/${id}/unhide`);
  }

  setFeatured(id: string, featured: boolean): Observable<Reel> {
    return this.api.put<Reel>(`/reels/${id}/feature`, { featured });
  }

  // ── Music library ────────────────────────────────────────────────────────
  getTracks(all = false): Observable<ReelTrack[]> {
    return this.api.get<ReelTrack[]>(`/reels/tracks${all ? '?all=1' : ''}`);
  }

  createTrack(
    file: File,
    data: { title: string; artist: string; mood?: string; credit?: string; source: string; licenceType: ReelTrackLicenceType },
  ): Observable<ReelTrack> {
    const form = new FormData();
    form.append('title', data.title);
    form.append('artist', data.artist);
    if (data.mood) form.append('mood', data.mood);
    if (data.credit) form.append('credit', data.credit);
    form.append('source', data.source);
    form.append('licenceType', data.licenceType);
    form.append('audio', file, file.name);
    return this.http.post<ReelTrack>(`${environment.apiUrl}/reels/tracks`, form);
  }

  updateTrack(
    id: string,
    data: Partial<{
      title: string;
      artist: string;
      mood: string | null;
      credit: string | null;
      source: string;
      licenceType: ReelTrackLicenceType;
      isActive: boolean;
    }>,
  ): Observable<ReelTrack> {
    return this.api.patch<ReelTrack>(`/reels/tracks/${id}`, data);
  }

  removeTrack(id: string): Observable<{ message: string }> {
    return this.api.delete<{ message: string }>(`/reels/tracks/${id}`);
  }

  createCategory(data: { name: string }): Observable<ReelCategory> {
    return this.api.post<ReelCategory>('/reels/categories', data);
  }

  updateCategory(id: number, data: Partial<{ name: string; isActive: boolean; sortOrder: number }>): Observable<ReelCategory> {
    return this.api.put<ReelCategory>(`/reels/categories/${id}`, data);
  }
}

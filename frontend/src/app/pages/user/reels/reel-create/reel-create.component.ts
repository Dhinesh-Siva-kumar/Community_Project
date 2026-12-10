import { Component, ElementRef, OnDestroy, OnInit, ViewChild, computed, inject, signal } from '@angular/core';
import { FormsModule } from '@angular/forms';
import { ActivatedRoute, Router, RouterLink } from '@angular/router';
import { TranslatePipe, TranslateService } from '@ngx-translate/core';
import { Subscription, timer } from 'rxjs';
import { Reel, ReelCategory, ReelTrack, ReelVisibility } from '../../../../core/models';
import { ReelService } from '../../../../core/services/reel.service';
import { LayoutService } from '../../../../core/services/layout.service';
import { ToastService } from '../../../../core/services/toast.service';
import { ImageUrlPipe } from '../../../../shared/pipes/image-url.pipe';
import { ReelFitMode, reelFitMode } from '../../../../shared/utils/reel-fit';
import { SearchableSelectComponent, SelectOption } from '../../../../shared/components/searchable-select/searchable-select.component';

type Step = 'pick' | 'edit' | 'details';

const MIN_CLIP_SEC = 1;
/** Mirrors the backend's REEL_MIN_WIDTH/REEL_MIN_HEIGHT (reels.constants.ts) — fail fast client-side too. */
const MIN_SIDE_PX = 480;
/** Thumbnails across the trim filmstrip / the cover strip. */
const TRIM_FRAMES = 12;
const COVER_FRAMES = 8;
const FRAME_W = 72;
const FRAME_H = 128;
type EditTab = 'trim' | 'cover' | 'music';
type DragKind = 'start' | 'end' | 'window' | 'cover';
const HASHTAG = /^[\p{L}\p{M}\p{N}_]+$/u;
// Browsers leave `file.type` empty for some containers (notably .mov on
// Windows), so the extension is accepted as a fallback. The server inspects
// the real content with ffprobe either way.
const EXTENSIONS = /\.(mp4|m4v|mov|webm)$/i;

/**
 * Create a reel, or edit the details of an existing one (`?id=<reelId>`).
 *
 *   pick → edit (trim · mute · cover) → details (caption · tags · visibility · rights) → publish
 *
 * There is no draft resting state for a new upload, and — Instagram-style —
 * this page doesn't stick around to show the result either: "Publish" hands
 * the file and every collected field to `ReelService.startBackgroundUpload()`
 * (which keeps running, and auto-publishes the reel once ffmpeg finishes,
 * independently of this component) and immediately navigates to the Reels
 * feed, where `ReelUploadBannerComponent` shows the live progress/result.
 *
 * Editing an existing reel (`?id=`, `editing()` true — e.g. finishing a
 * legacy draft, or resubmitting a rejected one) skips straight to `details`,
 * which already has its reel, and keeps the old two-action Save-draft /
 * Publish form and inline status — it never redirects.
 *
 * The editor only *describes* the cut: the original file is uploaded together
 * with trim start/end, the mute choice and the cover time, and the server does
 * the real work with ffmpeg. That keeps this page light and gives web and
 * mobile identical results.
 */
@Component({
  selector: 'app-reel-create',
  standalone: true,
  imports: [FormsModule, RouterLink, TranslatePipe, ImageUrlPipe, SearchableSelectComponent],
  templateUrl: './reel-create.component.html',
  styleUrls: ['./reel-create.component.scss'],
})
export class ReelCreateComponent implements OnInit, OnDestroy {
  private reelService = inject(ReelService);
  private layout = inject(LayoutService);
  private toast = inject(ToastService);
  private route = inject(ActivatedRoute);
  private router = inject(Router);
  private translate = inject(TranslateService);

  @ViewChild('preview') private preview?: ElementRef<HTMLVideoElement>;
  /** Hidden <audio> that plays the chosen track in sync with the preview video. */
  @ViewChild('mix') private mix?: ElementRef<HTMLAudioElement>;

  /** `/user/reels` normally; `/admin/reels/watch` when the admin console reuses this page (see app.routes.ts). */
  base = (this.route.snapshot.data['base'] as string | undefined) ?? '/user/reels';

  config = this.reelService.config;
  isMobile = this.layout.isMobile;
  step = signal<Step>('pick');
  /** True when editing an already-uploaded reel (no pick/edit steps). */
  editing = signal(false);
  pageLoading = signal(true);

  // ── Source + edit decisions ──────────────────────────────────────────────
  file = signal<File | null>(null);
  previewUrl = signal<string | null>(null);
  sourceDuration = signal(0);
  trimStart = signal(0);
  trimEnd = signal(0);
  coverTime = signal(0);
  muted = signal(false);
  sourceWidth = signal(0);
  sourceHeight = signal(0);
  /** Percentage (0-100) of the frame kept centered where object-fit: cover crops it. 50/50 = center. */
  coverFocusX = signal(50);
  coverFocusY = signal(50);
  editTab = signal<EditTab>('trim');
  /** Filmstrip thumbnails (data URLs); null while a frame is still being cut. */
  frames = signal<(string | null)[]>([]);
  coverFrames = signal<(string | null)[]>([]);
  playing = signal(false);
  playhead = signal(0);

  // ── Music ────────────────────────────────────────────────────────────────
  tracks = signal<ReelTrack[]>([]);
  tracksState = signal<'idle' | 'loading' | 'ready' | 'error'>('idle');
  trackQuery = signal('');
  selectedTrack = signal<ReelTrack | null>(null);
  /** Where in the track the music begins (seconds). */
  trackStart = signal(0);
  originalVolume = signal(100);
  musicVolume = signal(70);
  /** Track currently being auditioned from the list. */
  listeningId = signal<string | null>(null);
  private listenAudio: HTMLAudioElement | null = null;
  visibleTracks = computed(() => {
    const q = this.trackQuery().trim().toLowerCase();
    const list = this.tracks();
    return q ? list.filter((t) => `${t.title} ${t.artist} ${t.mood ?? ''}`.toLowerCase().includes(q)) : list;
  });
  pickError = signal<string | null>(null);
  pickErrorParams = signal<Record<string, unknown>>({});
  reading = signal(false);

  maxDuration = computed(() => this.config()?.maxDurationSec ?? 90);
  clipLength = computed(() => Math.max(0, this.trimEnd() - this.trimStart()));
  needsTrim = computed(() => this.sourceDuration() > this.maxDuration() + 0.05);

  /** Local source dims decide cover (crop to fill) vs. contain (whole frame, no crop). */
  fitMode = computed<ReelFitMode>(() => reelFitMode(this.sourceWidth(), this.sourceHeight()));

  /**
   * Which axis the 9:16 player box crops: object-fit: cover only ever has
   * slack along ONE axis (the other is scaled to fit exactly), so there is
   * nothing to reposition when the source is already close to 9:16 — or,
   * now, when the player shows the whole frame (contain) instead of cropping.
   */
  cropAxis = computed<'x' | 'y' | null>(() => {
    const w = this.sourceWidth();
    const h = this.sourceHeight();
    if (!w || !h || this.fitMode() === 'contain') return null;
    const diff = w / h - 9 / 16;
    if (Math.abs(diff) < 0.02) return null;
    return diff > 0 ? 'x' : 'y';
  });
  /** The slider always edits whichever axis currently has crop slack. */
  focusValue = computed(() => (this.cropAxis() === 'y' ? this.coverFocusY() : this.coverFocusX()));
  objectPosition = computed(() => (this.fitMode() === 'cover' ? `${this.coverFocusX()}% ${this.coverFocusY()}%` : null));

  /** Same rule, applied to an already-processed reel's own width/height (editing an existing reel). */
  processedFitMode(reel: Reel | null | undefined): ReelFitMode {
    return reelFitMode(reel?.width ?? null, reel?.height ?? null);
  }

  // ── Upload / processing (editing() flow only — a new upload backgrounds
  // itself via ReelService and this component never sees it again) ─────────
  reel = signal<Reel | null>(null);

  // ── Details ──────────────────────────────────────────────────────────────
  categories = signal<ReelCategory[]>([]);
  categoryOptions = computed<SelectOption[]>(() => [
    { value: '', label: this.translate.instant('user.reels.create.details.noCategory') },
    ...this.categories().map((c) => ({ value: c.id, label: c.name })),
  ]);
  caption = signal('');
  hashtags = signal<string[]>([]);
  tagDraft = signal('');
  tagError = signal(false);
  categoryId = signal<number | null>(null);
  location = signal('');
  visibility = signal<ReelVisibility>('PUBLIC');
  rightsConfirmed = signal(false);
  submitting = signal<'draft' | 'publish' | null>(null);
  triedPublish = signal(false);

  captionMax = computed(() => this.config()?.captionMaxLength ?? 2200);
  maxHashtags = computed(() => this.config()?.maxHashtags ?? 15);
  status = computed(() => this.reel()?.status ?? null);
  /** Publish makes sense for a new upload, a draft, or a rejected reel being resubmitted. */
  canPublish = computed(() => {
    const status = this.status();
    return !this.editing() || status === 'DRAFT' || status === 'REJECTED' || status === 'PROCESSING';
  });
  /** Only meaningful for the editing() flow's PATCH+publish round trip. */
  busyPublishing = computed(() => this.submitting() === 'publish');
  publishDisabled = computed(() => !this.reel() || !!this.submitting() || this.status() === 'FAILED');
  /** The server refuses a public reel without a category; private reels don't need one. */
  categoryMissing = computed(() => this.visibility() === 'PUBLIC' && this.categoryId() === null);

  private frameTokens: Record<'trim' | 'cover', number> = { trim: 0, cover: 0 };
  private coverRangeKey = '';
  private drag: { kind: DragKind; pointerId: number; x0: number; width: number; start0: number; end0: number; cover0: number } | null = null;
  private pollSub?: Subscription;

  ngOnInit(): void {
    this.reelService.loadConfig().subscribe((config) => {
      if (!config?.enabled) {
        this.router.navigate(['/home']);
        return;
      }
      this.reelService.getCategories().subscribe({ next: (list) => this.categories.set(list), error: () => this.categories.set([]) });

      const editId = this.route.snapshot.queryParamMap.get('id');
      if (!editId) {
        this.pageLoading.set(false);
        return;
      }
      this.reelService.getReel(editId).subscribe({
        next: (reel) => {
          if (!reel.isOwner) {
            this.router.navigate([this.base]);
            return;
          }
          this.editing.set(true);
          this.applyReel(reel);
          this.step.set('details');
          this.pageLoading.set(false);
          if (reel.status === 'PROCESSING') this.pollStatus(reel.id);
        },
        error: () => {
          this.toast.error('user.reels.toast.notAvailable');
          this.router.navigate(['/user/profile'], { queryParams: { tab: 'reels' } });
        },
      });
    });
  }

  ngOnDestroy(): void {
    this.pollSub?.unsubscribe();
    // Stops any thumbnail extraction still running.
    this.frameTokens.trim += 1;
    this.frameTokens.cover += 1;
    this.stopListening();
    this.revokePreview();
  }

  private applyReel(reel: Reel): void {
    this.reel.set(reel);
    this.caption.set(reel.caption ?? '');
    this.hashtags.set([...reel.hashtags]);
    this.categoryId.set(reel.category?.id ?? null);
    this.location.set(reel.location ?? '');
    this.visibility.set(reel.visibility);
  }

  // ── Step 1: pick ─────────────────────────────────────────────────────────

  async onFileChosen(event: Event): Promise<void> {
    const input = event.target as HTMLInputElement;
    const file = input.files?.[0] ?? null;
    // Reset so choosing the same file again still fires `change`.
    input.value = '';
    if (!file) return;

    this.pickError.set(null);
    const config = this.config();
    const typeOk = file.type ? !!config?.acceptedMimeTypes.includes(file.type) : EXTENSIONS.test(file.name);
    if (!typeOk) return this.failPick('user.reels.create.error.type');
    if (config && file.size > config.maxUploadBytes) {
      return this.failPick('user.reels.create.error.size', { size: Math.round(config.maxUploadBytes / (1024 * 1024)) });
    }

    this.reading.set(true);
    const url = URL.createObjectURL(file);
    try {
      const { duration, width, height } = await this.readMetadata(url);
      if (duration < MIN_CLIP_SEC) {
        URL.revokeObjectURL(url);
        return this.failPick('user.reels.create.error.tooShort');
      }
      if (Math.min(width, height) < MIN_SIDE_PX) {
        URL.revokeObjectURL(url);
        return this.failPick('user.reels.create.error.tooLowRes');
      }
      this.revokePreview();
      this.file.set(file);
      this.previewUrl.set(url);
      this.sourceDuration.set(duration);
      this.sourceWidth.set(width);
      this.sourceHeight.set(height);
      this.coverFocusX.set(50);
      this.coverFocusY.set(50);
      this.trimStart.set(0);
      this.trimEnd.set(Math.min(duration, this.maxDuration()));
      this.coverTime.set(0);
      this.muted.set(false);
      this.selectedTrack.set(null);
      this.trackStart.set(0);
      this.originalVolume.set(100);
      this.musicVolume.set(70);
      this.editTab.set('trim');
      this.coverRangeKey = '';
      this.coverFrames.set([]);
      this.step.set('edit');
      void this.extractFrames('trim', 0, duration, TRIM_FRAMES);
    } catch {
      URL.revokeObjectURL(url);
      this.failPick('user.reels.create.error.unreadable');
    } finally {
      this.reading.set(false);
    }
  }

  private failPick(key: string, params: Record<string, unknown> = {}): void {
    this.reading.set(false);
    this.pickErrorParams.set(params);
    this.pickError.set(key);
  }

  /** Lets the browser parse the container; rejects when it cannot. */
  private readMetadata(url: string): Promise<{ duration: number; width: number; height: number }> {
    return new Promise((resolve, reject) => {
      const probe = document.createElement('video');
      probe.preload = 'metadata';
      probe.onloadedmetadata = () =>
        Number.isFinite(probe.duration) && probe.duration > 0
          ? resolve({ duration: probe.duration, width: probe.videoWidth, height: probe.videoHeight })
          : reject(new Error('Unknown duration'));
      probe.onerror = () => reject(new Error('Metadata unreadable'));
      probe.src = url;
    });
  }

  private revokePreview(): void {
    const url = this.previewUrl();
    if (url) URL.revokeObjectURL(url);
    this.previewUrl.set(null);
  }

  // ── Step 2: edit (filmstrip trim + cover picker) ─────────────────────────

  private round(value: number): number {
    return Math.round(value * 10) / 10;
  }

  private clamp(value: number, min: number, max: number): number {
    return Math.min(Math.max(value, min), Math.max(min, max));
  }

  /** Position of a point in time along the whole source, 0–100. */
  pct(time: number): number {
    const total = this.sourceDuration();
    return total > 0 ? (time / total) * 100 : 0;
  }

  /** Position of the cover marker along the *selected clip*, 0–100. */
  coverPct(): number {
    const length = this.clipLength();
    return length > 0 ? ((this.coverTime() - this.trimStart()) / length) * 100 : 0;
  }

  /** Width of the cover marker as a share of the strip (one frame wide). */
  coverMarkerWidth(): number {
    return 100 / COVER_FRAMES;
  }

  coverMarkerLeft(): number {
    const w = this.coverMarkerWidth();
    return this.clamp(this.coverPct() - w / 2, 0, 100 - w);
  }

  selectTab(tab: EditTab): void {
    if (tab === this.editTab()) return;
    this.editTab.set(tab);
    this.pausePreview();
    this.stopListening();
    if (tab === 'music') {
      this.loadTracks();
      this.seek(this.trimStart());
    } else if (tab === 'cover') {
      this.seek(this.coverTime());
      // Cover frames cover only the chosen clip; rebuild them only if it changed.
      const key = `${this.trimStart()}-${this.trimEnd()}`;
      const url = this.previewUrl();
      if (url && key !== this.coverRangeKey) {
        this.coverRangeKey = key;
        void this.extractFrames('cover', this.trimStart(), this.trimEnd(), COVER_FRAMES);
      }
    } else {
      this.seek(this.trimStart());
    }
  }

  // Setters used by both dragging and the keyboard. Each clamps *its own*
  // handle against the 1s minimum, the 90s maximum and the file bounds, so a
  // handle stops at its limit instead of shoving the other one along.
  setStart(value: number): void {
    const end = this.trimEnd();
    const start = this.round(this.clamp(value, Math.max(0, end - this.maxDuration()), end - MIN_CLIP_SEC));
    this.trimStart.set(start);
    this.clampCover();
    this.seek(start);
  }

  setEnd(value: number): void {
    const start = this.trimStart();
    const end = this.round(this.clamp(value, start + MIN_CLIP_SEC, Math.min(this.sourceDuration(), start + this.maxDuration())));
    this.trimEnd.set(end);
    this.clampCover();
    this.seek(Math.max(start, end - 0.5));
  }

  moveWindow(start: number): void {
    const length = this.clipLength();
    const next = this.round(this.clamp(start, 0, this.sourceDuration() - length));
    this.trimStart.set(next);
    this.trimEnd.set(this.round(next + length));
    this.clampCover();
    this.seek(next);
  }

  setCover(value: number): void {
    this.coverTime.set(this.round(this.clamp(value, this.trimStart(), this.trimEnd() - 0.1)));
    this.seek(this.coverTime());
  }

  /** The reposition slider only ever touches the axis that actually has crop slack. */
  onFocusSlider(event: Event): void {
    const value = this.clamp(Number((event.target as HTMLInputElement).value), 0, 100);
    if (this.cropAxis() === 'y') this.coverFocusY.set(value);
    else if (this.cropAxis() === 'x') this.coverFocusX.set(value);
  }

  /** Accepts "1:23.4", "1:23", "23.4" or "83"; null when it is not a time. */
  parseTime(text: string): number | null {
    const match = /^\s*(?:(\d{1,3}):)?(\d{1,5}(?:[.,]\d{0,2})?)\s*$/.exec(text);
    if (!match) return null;
    const seconds = parseFloat(match[2].replace(',', '.'));
    const value = (match[1] ? parseInt(match[1], 10) * 60 : 0) + seconds;
    return Number.isFinite(value) ? value : null;
  }

  /** Applies a typed time; the field snaps to the nearest allowed value (or back, if unreadable). */
  commitTime(kind: 'start' | 'end' | 'cover' | 'music', event: Event): void {
    const input = event.target as HTMLInputElement;
    const parsed = this.parseTime(input.value);
    if (parsed !== null) {
      this.pausePreview();
      if (kind === 'start') this.setStart(parsed);
      else if (kind === 'end') this.setEnd(parsed);
      else if (kind === 'music') this.setTrackStart(parsed);
      else this.setCover(parsed);
    }
    const now =
      kind === 'start' ? this.trimStart() : kind === 'end' ? this.trimEnd() : kind === 'music' ? this.trackStart() : this.coverTime();
    input.value = this.clockTenths(now);
  }

  /** ± buttons next to the time fields. */
  nudge(kind: 'start' | 'end' | 'cover' | 'music', delta: number): void {
    this.pausePreview();
    if (kind === 'start') this.setStart(this.trimStart() + delta);
    else if (kind === 'end') this.setEnd(this.trimEnd() + delta);
    else if (kind === 'music') this.setTrackStart(this.trackStart() + delta);
    else this.setCover(this.coverTime() + delta);
  }

  private clampCover(): void {
    this.coverTime.update((t) => this.clamp(t, this.trimStart(), this.trimEnd() - 0.1));
  }

  // ── Music ────────────────────────────────────────────────────────────────

  loadTracks(): void {
    if (this.tracksState() === 'loading' || this.tracksState() === 'ready') return;
    this.tracksState.set('loading');
    this.reelService.getTracks().subscribe({
      next: (list) => {
        this.tracks.set(list);
        this.tracksState.set('ready');
      },
      error: () => this.tracksState.set('error'),
    });
  }

  retryTracks(): void {
    this.tracksState.set('idle');
    this.loadTracks();
  }

  /** Whole-seconds label for a track length: 2:05 */
  trackLength(track: ReelTrack): string {
    return this.clock(track.durationMs / 1000);
  }

  chooseTrack(track: ReelTrack): void {
    this.stopListening();
    this.selectedTrack.set(track);
    this.trackStart.set(0);
    this.syncMix(true);
  }

  clearTrack(): void {
    this.stopListening();
    this.selectedTrack.set(null);
    this.trackStart.set(0);
    this.mix?.nativeElement.pause();
  }

  /** Latest the music may start: leave at least a second of track. */
  private maxTrackStart(): number {
    const track = this.selectedTrack();
    return track ? Math.max(0, this.round(track.durationMs / 1000 - 1)) : 0;
  }

  setTrackStart(value: number): void {
    this.trackStart.set(this.round(this.clamp(value, 0, this.maxTrackStart())));
    this.seek(this.trimStart());
    this.syncMix(true);
  }

  onTrackStartSlider(event: Event): void {
    this.setTrackStart(Number((event.target as HTMLInputElement).value));
  }

  onOriginalVolume(event: Event): void {
    this.originalVolume.set(Number((event.target as HTMLInputElement).value));
    this.applyVolumes();
  }

  onMusicVolume(event: Event): void {
    this.musicVolume.set(Number((event.target as HTMLInputElement).value));
    this.applyVolumes();
  }

  private applyVolumes(): void {
    const video = this.preview?.nativeElement;
    if (video) video.volume = this.originalVolume() / 100;
    const mix = this.mix?.nativeElement;
    if (mix) mix.volume = this.musicVolume() / 100;
  }

  /** Auditions a track from the start; tapping it again stops it. */
  toggleListen(track: ReelTrack): void {
    if (this.listeningId() === track.id) {
      this.stopListening();
      return;
    }
    this.stopListening();
    this.pausePreview();
    const audio = new Audio(this.trackUrl(track));
    audio.onended = () => this.listeningId.set(null);
    audio.onerror = () => this.listeningId.set(null);
    this.listenAudio = audio;
    this.listeningId.set(track.id);
    audio.play().catch(() => this.listeningId.set(null));
  }

  private stopListening(): void {
    if (this.listenAudio) {
      this.listenAudio.pause();
      this.listenAudio.removeAttribute('src');
      this.listenAudio = null;
    }
    this.listeningId.set(null);
  }

  trackUrl(track: ReelTrack): string {
    return new ImageUrlPipe().transform(track.url) ?? '';
  }

  /**
   * Keeps the hidden music element lined up with the preview video: the same
   * position the server will use (track start + time into the clip, looping
   * when the track is shorter than the clip).
   */
  private syncMix(force = false): void {
    const video = this.preview?.nativeElement;
    const mix = this.mix?.nativeElement;
    const track = this.selectedTrack();
    if (!video || !mix || !track) return;
    mix.volume = this.musicVolume() / 100;
    const total = track.durationMs / 1000;
    const wanted = (this.trackStart() + Math.max(0, video.currentTime - this.trimStart())) % total;
    if (force || Math.abs(mix.currentTime - wanted) > 0.35) {
      try {
        mix.currentTime = wanted;
      } catch {
        // metadata not loaded yet — the next timeupdate retries
      }
    }
    if (video.paused) mix.pause();
    else if (mix.paused) mix.play().catch(() => undefined);
  }

  onVideoPlay(): void {
    // The video can start playing while a track is still being auditioned
    // (e.g. tapping the preview itself, not just the editor's own Play
    // button) — without this, that audition and the video's own sound (or
    // the synced mix track) would play over each other.
    this.stopListening();
    this.playing.set(true);
    this.applyVolumes();
    this.syncMix(true);
  }

  onVideoPause(): void {
    this.playing.set(false);
    this.mix?.nativeElement.pause();
  }

  // ── Pointer dragging ─────────────────────────────────────────────────────

  startDrag(kind: DragKind, event: PointerEvent, track: HTMLElement): void {
    if (event.button > 0) return;
    event.preventDefault();
    // A handle sits inside the selection window; only the handle should react.
    event.stopPropagation();
    this.pausePreview();
    const rect = track.getBoundingClientRect();
    this.drag = {
      kind,
      pointerId: event.pointerId,
      x0: event.clientX,
      width: rect.width,
      start0: this.trimStart(),
      end0: this.trimEnd(),
      cover0: this.coverTime(),
    };
    // Capturing keeps the drag alive when the finger/mouse leaves the handle.
    (event.currentTarget as HTMLElement).setPointerCapture?.(event.pointerId);

    // Tapping the cover strip jumps the marker to that spot, then drags from there.
    if (kind === 'cover') {
      const x = event.clientX - rect.left;
      const time = this.trimStart() + (x / rect.width) * this.clipLength();
      this.setCover(time);
      this.drag.x0 = event.clientX;
      this.drag.cover0 = this.coverTime();
    }
  }

  onDragMove(event: PointerEvent): void {
    const d = this.drag;
    if (!d || event.pointerId !== d.pointerId || d.width <= 0) return;
    const delta = (event.clientX - d.x0) / d.width;
    if (d.kind === 'cover') {
      this.setCover(d.cover0 + delta * this.clipLength());
      return;
    }
    const dt = delta * this.sourceDuration();
    if (d.kind === 'start') this.setStart(d.start0 + dt);
    else if (d.kind === 'end') this.setEnd(d.end0 + dt);
    else this.moveWindow(d.start0 + dt);
  }

  endDrag(event: PointerEvent): void {
    if (this.drag && event.pointerId === this.drag.pointerId) this.drag = null;
  }

  /** Arrow keys nudge a handle by 0.1s (1s with Shift) — the slider keyboard pattern. */
  onHandleKey(kind: DragKind, event: KeyboardEvent): void {
    const step = event.shiftKey ? 1 : 0.1;
    let dir = 0;
    if (event.key === 'ArrowLeft' || event.key === 'ArrowDown') dir = -1;
    else if (event.key === 'ArrowRight' || event.key === 'ArrowUp') dir = 1;
    else return;
    event.preventDefault();
    this.pausePreview();
    if (kind === 'start') this.setStart(this.trimStart() + dir * step);
    else if (kind === 'end') this.setEnd(this.trimEnd() + dir * step);
    else if (kind === 'window') this.moveWindow(this.trimStart() + dir * step);
    else this.setCover(this.coverTime() + dir * step);
  }

  // ── Preview playback ─────────────────────────────────────────────────────

  private seek(time: number): void {
    const video = this.preview?.nativeElement;
    if (!video) return;
    video.currentTime = time;
    this.playhead.set(time);
  }

  private pausePreview(): void {
    this.preview?.nativeElement.pause();
  }

  /** Plays the clip from its start once the video is ready (sound allowed if the browser permits). */
  onPreviewReady(): void {
    this.seek(this.trimStart());
    this.preview?.nativeElement.play().catch(() => this.playing.set(false));
  }

  togglePlay(): void {
    const video = this.preview?.nativeElement;
    if (!video) return;
    if (!video.paused) {
      video.pause();
      return;
    }
    // On the cover tab the preview is a still of the chosen frame; playing it
    // would move away from it, so jump back to the clip start first.
    if (video.currentTime < this.trimStart() || video.currentTime >= this.trimEnd() - 0.05) video.currentTime = this.trimStart();
    video.play().catch(() => this.playing.set(false));
  }

  /** The preview only ever plays the selected clip, looping inside it. */
  onPreviewTime(): void {
    const video = this.preview?.nativeElement;
    if (!video) return;
    if (video.currentTime >= this.trimEnd() || video.currentTime < this.trimStart() - 0.2) {
      video.currentTime = this.trimStart();
    }
    this.playhead.set(video.currentTime);
    this.syncMix();
  }

  toggleMuted(): void {
    this.muted.update((m) => !m);
  }

  // ── Thumbnails ───────────────────────────────────────────────────────────

  /**
   * Cuts `count` evenly spaced thumbnails out of [from, to] using a second,
   * hidden <video> (so the visible preview is never disturbed) and a canvas.
   * A newer request for the same strip cancels an older one.
   */
  private async extractFrames(kind: 'trim' | 'cover', from: number, to: number, count: number): Promise<void> {
    const url = this.previewUrl();
    const target = kind === 'trim' ? this.frames : this.coverFrames;
    const token = ++this.frameTokens[kind];
    if (!url) return;
    target.set(Array<string | null>(count).fill(null));

    const video = document.createElement('video');
    video.muted = true;
    video.playsInline = true;
    video.preload = 'auto';
    try {
      await new Promise<void>((resolve, reject) => {
        video.onloadeddata = () => resolve();
        video.onerror = () => reject(new Error('frames unavailable'));
        video.src = url;
      });

      const canvas = document.createElement('canvas');
      canvas.width = FRAME_W;
      canvas.height = FRAME_H;
      const ctx = canvas.getContext('2d');
      if (!ctx) return;
      const span = Math.max(0.1, to - from);
      const vw = video.videoWidth || FRAME_W;
      const vh = video.videoHeight || FRAME_H;
      // "contain" fit, so the strip shows the real, uncropped frame being cut —
      // matching how the published reel displays a non-9:16 source.
      const scale = Math.min(FRAME_W / vw, FRAME_H / vh);
      const dw = vw * scale;
      const dh = vh * scale;

      for (let i = 0; i < count; i += 1) {
        if (token !== this.frameTokens[kind]) return;
        const time = Math.min(from + (span * (i + 0.5)) / count, Math.max(0, (video.duration || to) - 0.05));
        await this.seekVideo(video, time);
        if (token !== this.frameTokens[kind]) return;
        ctx.drawImage(video, (FRAME_W - dw) / 2, (FRAME_H - dh) / 2, dw, dh);
        const data = canvas.toDataURL('image/jpeg', 0.6);
        target.update((list) => {
          const next = [...list];
          next[i] = data;
          return next;
        });
      }
    } catch {
      // Thumbnails are decoration: without them the strip is a plain bar and
      // the handles still work, so a failure here must never block the editor.
    } finally {
      video.removeAttribute('src');
      video.load();
    }
  }

  private seekVideo(video: HTMLVideoElement, time: number): Promise<void> {
    return new Promise<void>((resolve) => {
      const done = () => {
        video.onseeked = null;
        clearTimeout(timer);
        resolve();
      };
      // A seek that never reports back must not stall the rest of the strip.
      const timer = setTimeout(done, 4000);
      video.onseeked = done;
      video.currentTime = time;
    });
  }

  /** "1:23.4" — tenths matter when you are choosing a cut point. */
  clockTenths(secondsValue: number): string {
    const value = Math.max(0, secondsValue);
    const minutes = Math.floor(value / 60);
    return `${minutes}:${(value - minutes * 60).toFixed(1).padStart(4, '0')}`;
  }

  backToPick(): void {
    this.stopListening();
    this.frameTokens.trim += 1;
    this.frameTokens.cover += 1;
    this.frames.set([]);
    this.coverFrames.set([]);
    this.playing.set(false);
    this.revokePreview();
    this.file.set(null);
    this.step.set('pick');
  }

  /** True while the original file is still in this tab, so trim/cover can be redone. */
  canReedit = computed(() => !this.editing() && !!this.file() && !!this.previewUrl() && this.submitting() === null);

  /** Back from the details step to the trim/cover editor; caption, tags etc. are kept. */
  backToEdit(): void {
    if (!this.canReedit()) return;
    this.editTab.set('trim');
    this.coverRangeKey = '';
    this.coverFrames.set([]);
    this.step.set('edit');
  }

  /** Leaves the editor for the details step; nothing is sent to the server yet. */
  continueToDetails(): void {
    if (this.clipLength() > this.maxDuration() + 0.05 || this.clipLength() < MIN_CLIP_SEC) return;
    // If the video was already paused (e.g. from auditioning a track with
    // Listen), pausePreview()'s .pause() call is a no-op and fires no event,
    // so the audition audio — not tied to the video at all — would otherwise
    // keep playing straight through into the details step.
    this.stopListening();
    this.pausePreview();
    this.step.set('details');
  }

  /**
   * Validates the details collected in this step and, if they check out,
   * hands the file and details to `ReelService` to upload and auto-publish
   * in the background, then leaves for the Reels feed right away — the
   * banner there picks up the progress/result from here on.
   */
  publishNew(): void {
    this.commitTag();
    this.triedPublish.set(true);
    if (this.tagError() || this.categoryMissing() || !this.rightsConfirmed()) return;
    const file = this.file();
    if (!file) return;
    this.reelService.startBackgroundUpload(file, {
      trimStartMs: this.trimStart() * 1000,
      trimEndMs: this.trimEnd() * 1000,
      muted: this.muted(),
      coverTimeMs: this.coverTime() * 1000,
      coverFocusX: this.coverFocusX(),
      coverFocusY: this.coverFocusY(),
      trackId: this.selectedTrack()?.id ?? null,
      trackStartMs: this.trackStart() * 1000,
      originalVolume: this.originalVolume(),
      musicVolume: this.musicVolume(),
      caption: this.caption().trim(),
      hashtags: this.hashtags(),
      categoryId: this.categoryId(),
      location: this.location().trim() || null,
      visibility: this.visibility(),
      rightsConfirmed: true,
    });
    this.router.navigate([this.base]);
  }

  // ── Processing status (editing() flow only) ───────────────────────────────

  /** Checks every 3s until the server has finished (or given up on) the video. */
  private pollStatus(reelId: string): void {
    this.pollSub?.unsubscribe();
    this.pollSub = timer(2000, 3000).subscribe(() => {
      this.reelService.getReel(reelId).subscribe({
        next: (reel) => {
          this.reel.set(reel);
          if (reel.status !== 'PROCESSING') this.pollSub?.unsubscribe();
        },
        // A dropped poll is retried by the next tick.
        error: () => undefined,
      });
    });
  }

  retryProcessing(): void {
    const reel = this.reel();
    if (!reel) return;
    this.reelService.retry(reel.id).subscribe({
      next: (updated) => {
        this.reel.set(updated);
        this.pollStatus(updated.id);
      },
      error: () => this.toast.error('user.reels.create.error.retry'),
    });
  }

  startOver(): void {
    this.pollSub?.unsubscribe();
    const failed = this.reel();
    // A reel that never became playable is just clutter in "My reels".
    if (failed && failed.status === 'FAILED') this.reelService.remove(failed.id).subscribe({ error: () => undefined });
    this.reel.set(null);
    this.backToPick();
  }

  // ── Hashtags ─────────────────────────────────────────────────────────────

  onTagKey(event: KeyboardEvent): void {
    if (event.key === 'Enter' || event.key === ',' || event.key === ' ') {
      event.preventDefault();
      this.commitTag();
    } else if (event.key === 'Backspace' && !this.tagDraft() && this.hashtags().length) {
      this.hashtags.update((tags) => tags.slice(0, -1));
    }
  }

  commitTag(): void {
    const tag = this.tagDraft().trim().replace(/^#+/, '');
    this.tagError.set(false);
    if (!tag) {
      this.tagDraft.set('');
      return;
    }
    if (!HASHTAG.test(tag) || tag.length > 50) {
      this.tagError.set(true);
      return;
    }
    const exists = this.hashtags().some((t) => t.toLowerCase() === tag.toLowerCase());
    if (!exists && this.hashtags().length < this.maxHashtags()) this.hashtags.update((tags) => [...tags, tag]);
    this.tagDraft.set('');
  }

  removeTag(tag: string): void {
    this.hashtags.update((tags) => tags.filter((t) => t !== tag));
  }

  // ── Save / publish ───────────────────────────────────────────────────────

  private details() {
    return {
      caption: this.caption().trim(),
      hashtags: this.hashtags(),
      categoryId: this.categoryId(),
      location: this.location().trim() || null,
      visibility: this.visibility(),
    };
  }

  saveDraft(): void {
    this.commitTag();
    const reel = this.reel();
    if (!reel || this.submitting() || this.tagError()) return;
    if (this.categoryMissing()) {
      this.triedPublish.set(true);
      return;
    }
    this.submitting.set('draft');
    this.reelService.update(reel.id, this.details()).subscribe({
      next: (updated) => {
        this.submitting.set(null);
        this.toast.success(
          updated.status === 'PENDING' && reel.status === 'APPROVED' ? 'user.reels.toast.resubmitted' : 'user.reels.toast.draftSaved',
        );
        this.goToMyReels();
      },
      error: () => {
        this.submitting.set(null);
        this.toast.error('user.reels.toast.saveFailed');
      },
    });
  }

  publish(): void {
    this.commitTag();
    this.triedPublish.set(true);
    const reel = this.reel();
    if (!reel || this.submitting() || this.tagError() || this.categoryMissing() || !this.rightsConfirmed()) return;

    this.submitting.set('publish');
    this.reelService.update(reel.id, this.details()).subscribe({
      next: () =>
        this.reelService.publish(reel.id).subscribe({
          next: (published) => {
            this.submitting.set(null);
            this.toast.success(this.publishedToast(published));
            this.goToMyReels();
          },
          error: () => {
            this.submitting.set(null);
            this.toast.error('user.reels.toast.publishFailed');
          },
        }),
      error: () => {
        this.submitting.set(null);
        this.toast.error('user.reels.toast.saveFailed');
      },
    });
  }

  /** Also used as the result card's supporting line for a brand-new upload. */
  publishedToast(reel: Reel): string {
    if (reel.status === 'PROCESSING') return 'user.reels.toast.publishWhenReady';
    if (reel.status === 'PENDING') return 'user.reels.toast.pendingReview';
    return reel.visibility === 'PRIVATE' ? 'user.reels.toast.publishedPrivate' : 'user.reels.toast.published';
  }

  goToMyReels(): void {
    this.router.navigate(['/user/profile'], { queryParams: { tab: 'reels' } });
  }

  // ── Template helpers ─────────────────────────────────────────────────────

  onCategory(value: string | number): void {
    this.categoryId.set(value ? Number(value) : null);
  }

  /** 83.4 → "1:23" */
  clock(secondsValue: number): string {
    const total = Math.max(0, Math.floor(secondsValue));
    return `${Math.floor(total / 60)}:${String(total % 60).padStart(2, '0')}`;
  }

  processingErrorKey(code: string | null): string {
    switch (code) {
      case 'REEL_TOO_LONG':
        return 'user.reels.create.error.tooLong';
      case 'REEL_TOO_SHORT':
        return 'user.reels.create.error.tooShort';
      case 'REEL_INVALID_MEDIA':
        return 'user.reels.create.error.invalidMedia';
      case 'REEL_TOO_LOW_RES':
        return 'user.reels.create.error.tooLowRes';
      default:
        return 'user.reels.create.error.processing';
    }
  }
}

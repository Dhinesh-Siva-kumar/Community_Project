import { Component, OnDestroy, OnInit, computed, inject, signal } from '@angular/core';
import { FormsModule } from '@angular/forms';
import { TranslatePipe, TranslateService } from '@ngx-translate/core';
import { ReelTrack, ReelTrackLicenceType } from '../../../core/models';
import { ReelService } from '../../../core/services/reel.service';
import { ToastService } from '../../../core/services/toast.service';
import { ImageUrlPipe } from '../../../shared/pipes/image-url.pipe';
import { LocalizedDatePipe } from '../../../shared/pipes/localized-date.pipe';
import { SearchableSelectComponent, SelectOption } from '../../../shared/components/searchable-select/searchable-select.component';

type TrackFilter = 'all' | 'active' | 'inactive' | 'needsLicence';
type TrackSort = 'title' | 'newest' | 'length';

export const REEL_TRACK_LICENCE_TYPES: ReelTrackLicenceType[] = ['ORIGINAL', 'ROYALTY_FREE', 'CC_BY', 'PURCHASED'];

/** Mirrors the server's REEL_TRACK_ARTIST_PLACEHOLDERS (reels.constants.ts). */
const ARTIST_PLACEHOLDERS = ['unknown', 'n/a', 'na', 'none', '-', 'tbd', 'test', 'artist', 'various'];

interface TrackDraft {
  id: string;
  title: string;
  artist: string;
  mood: string;
  credit: string;
  source: string;
  licenceType: ReelTrackLicenceType | '';
}

/**
 * Admin music library for reels (the "Music library" view of /admin/reels):
 * the licensed tracks members can put under a reel. Upload, preview, edit,
 * switch on/off and remove. Removing a track never changes published reels —
 * their audio is already mixed in.
 */
@Component({
  selector: 'app-admin-reel-music',
  standalone: true,
  imports: [FormsModule, TranslatePipe, LocalizedDatePipe, SearchableSelectComponent],
  templateUrl: './admin-reel-music.component.html',
  styleUrls: ['./admin-reel-music.component.scss'],
})
export class AdminReelMusicComponent implements OnInit, OnDestroy {
  private reelService = inject(ReelService);
  private toast = inject(ToastService);
  private translate = inject(TranslateService);
  private readonly urlPipe = new ImageUrlPipe();

  readonly skeletons = [1, 2, 3, 4, 5];

  tracks = signal<ReelTrack[]>([]);
  loading = signal(true);
  loadFailed = signal(false);

  // Filters
  query = signal('');
  filter = signal<TrackFilter>('all');
  mood = signal<string | null>(null);
  sort = signal<TrackSort>('title');

  // Add form (open by default on wide screens, folded on phones)
  formOpen = signal(typeof window === 'undefined' || window.matchMedia('(min-width: 1100px)').matches);
  file = signal<File | null>(null);
  title = signal('');
  artist = signal('');
  moodInput = signal('');
  credit = signal('');
  source = signal('');
  licenceType = signal<ReelTrackLicenceType | ''>('');
  saving = signal(false);

  readonly licenceTypeOptions = REEL_TRACK_LICENCE_TYPES;
  licenceTypeSelectOptions = computed<SelectOption[]>(() => [
    { value: '', label: '—' },
    ...this.licenceTypeOptions.map((lt) => ({ value: lt, label: this.translate.instant('admin.reels.music.licenceTypes.' + lt) })),
  ]);
  sortSelectOptions = computed<SelectOption[]>(() => [
    { value: 'title', label: this.translate.instant('admin.reels.music.sort.title') },
    { value: 'newest', label: this.translate.instant('admin.reels.music.sort.newest') },
    { value: 'length', label: this.translate.instant('admin.reels.music.sort.length') },
  ]);

  // Row state
  editing = signal<TrackDraft | null>(null);
  confirmRemove = signal<string | null>(null);
  busy = signal<string | null>(null);

  // Single shared preview player: one track plays at a time.
  previewId = signal<string | null>(null);
  previewTime = signal(0);
  previewDuration = signal(0);
  private preview?: HTMLAudioElement;

  readonly activeCount = computed(() => this.tracks().filter((t) => t.isActive).length);
  readonly inactiveCount = computed(() => this.tracks().length - this.activeCount());
  readonly totalMs = computed(() => this.tracks().reduce((sum, t) => sum + (t.durationMs || 0), 0));
  readonly needsLicenceCount = computed(() => this.tracks().filter((t) => t.needsLicenceInfo).length);

  /** Moods in use, most common first, with how many tracks carry each. */
  readonly moods = computed(() => {
    const counts = new Map<string, number>();
    for (const t of this.tracks()) {
      const m = t.mood?.trim();
      if (m) counts.set(m, (counts.get(m) ?? 0) + 1);
    }
    return [...counts.entries()].sort((a, b) => b[1] - a[1] || a[0].localeCompare(b[0])).map(([name, count]) => ({ name, count }));
  });

  readonly visible = computed(() => {
    const q = this.query().trim().toLowerCase();
    const filter = this.filter();
    const mood = this.mood();
    const list = this.tracks().filter((t) => {
      if (filter === 'active' && !t.isActive) return false;
      if (filter === 'inactive' && t.isActive) return false;
      if (filter === 'needsLicence' && !t.needsLicenceInfo) return false;
      if (mood && t.mood?.trim() !== mood) return false;
      if (!q) return true;
      return [t.title, t.artist, t.mood ?? ''].some((v) => v.toLowerCase().includes(q));
    });
    const sort = this.sort();
    return [...list].sort((a, b) => {
      if (sort === 'length') return b.durationMs - a.durationMs;
      if (sort === 'newest') return (b.createdAt ?? '').localeCompare(a.createdAt ?? '');
      return a.title.localeCompare(b.title);
    });
  });

  readonly hasFilters = computed(() => !!this.query().trim() || this.filter() !== 'all' || !!this.mood());

  ngOnInit(): void {
    this.load();
  }

  ngOnDestroy(): void {
    this.stopPreview();
  }

  load(): void {
    this.loading.set(true);
    this.loadFailed.set(false);
    this.reelService.getTracks(true).subscribe({
      next: (list) => {
        this.tracks.set(list);
        this.loading.set(false);
        if (!list.length) this.formOpen.set(true);
      },
      error: () => {
        this.loading.set(false);
        this.loadFailed.set(true);
      },
    });
  }

  clearFilters(): void {
    this.query.set('');
    this.filter.set('all');
    this.mood.set(null);
  }

  toggleMood(name: string): void {
    this.mood.set(this.mood() === name ? null : name);
  }

  // ── Add ──────────────────────────────────────────────────────────────────

  onFile(event: Event): void {
    const input = event.target as HTMLInputElement;
    const file = input.files?.[0] ?? null;
    this.file.set(file);
    // Pre-fill the title from the file name so a quick upload needs one click less.
    if (file && !this.title()) this.title.set(file.name.replace(/\.[^.]+$/, '').replace(/[_-]+/g, ' ').trim());
    input.value = '';
  }

  resetForm(): void {
    this.file.set(null);
    this.title.set('');
    this.artist.set('');
    this.moodInput.set('');
    this.credit.set('');
    this.source.set('');
    this.licenceType.set('');
  }

  isPlaceholderArtist(artist: string): boolean {
    return ARTIST_PLACEHOLDERS.includes(artist.trim().toLowerCase());
  }

  /** Create requires source + licence type; CC BY also requires a credit. */
  canAdd(): boolean {
    const licenceType = this.licenceType();
    return (
      !!this.file() &&
      !!this.title().trim() &&
      !!this.artist().trim() &&
      !this.isPlaceholderArtist(this.artist()) &&
      !!this.source().trim() &&
      !!licenceType &&
      (licenceType !== 'CC_BY' || !!this.credit().trim())
    );
  }

  add(): void {
    const file = this.file();
    const title = this.title().trim();
    const artist = this.artist().trim();
    const licenceType = this.licenceType();
    if (!file || !title || !artist || !licenceType || this.saving() || !this.canAdd()) return;
    this.saving.set(true);
    this.reelService
      .createTrack(file, {
        title,
        artist,
        mood: this.moodInput().trim() || undefined,
        credit: this.credit().trim() || undefined,
        source: this.source().trim(),
        licenceType,
      })
      .subscribe({
        next: (track) => {
          this.saving.set(false);
          this.resetForm();
          this.toast.success('admin.reels.music.added');
          // Show the new track first so the admin can check it straight away.
          if (track?.id) this.tracks.update((list) => [track, ...list.filter((t) => t.id !== track.id)]);
          else this.load();
        },
        error: () => {
          this.saving.set(false);
          this.toast.error('admin.reels.music.addFailed');
        },
      });
  }

  // ── Row actions ──────────────────────────────────────────────────────────

  private patch(id: string, changes: Partial<ReelTrack>): void {
    this.tracks.update((list) => list.map((t) => (t.id === id ? { ...t, ...changes } : t)));
  }

  toggleActive(track: ReelTrack): void {
    if (this.busy()) return;
    const isActive = !track.isActive;
    this.busy.set(track.id);
    this.patch(track.id, { isActive });
    this.reelService.updateTrack(track.id, { isActive }).subscribe({
      next: () => this.busy.set(null),
      error: () => {
        this.patch(track.id, { isActive: !isActive });
        this.busy.set(null);
        this.toast.error('admin.reels.toast.failed');
      },
    });
  }

  startEdit(track: ReelTrack): void {
    this.confirmRemove.set(null);
    this.editing.set({
      id: track.id,
      title: track.title,
      artist: track.artist,
      mood: track.mood ?? '',
      credit: track.credit ?? '',
      source: track.source ?? '',
      licenceType: track.licenceType ?? '',
    });
  }

  editField(field: keyof Omit<TrackDraft, 'id'>, value: string): void {
    this.editing.update((d) => (d ? { ...d, [field]: value } : d));
  }

  /** On edit, the final row must end up with both source and licence type (CC BY also needs a credit). */
  canSaveEdit(): boolean {
    const draft = this.editing();
    if (!draft) return false;
    return (
      !!draft.title.trim() &&
      !!draft.artist.trim() &&
      !this.isPlaceholderArtist(draft.artist) &&
      !!draft.source.trim() &&
      !!draft.licenceType &&
      (draft.licenceType !== 'CC_BY' || !!draft.credit.trim())
    );
  }

  saveEdit(): void {
    const draft = this.editing();
    if (!draft || this.busy() || !this.canSaveEdit()) return;
    const changes = {
      title: draft.title.trim(),
      artist: draft.artist.trim(),
      mood: draft.mood.trim() || null,
      credit: draft.credit.trim() || null,
      source: draft.source.trim(),
      licenceType: draft.licenceType as ReelTrackLicenceType,
    };
    this.busy.set(draft.id);
    this.reelService.updateTrack(draft.id, changes).subscribe({
      next: () => {
        this.patch(draft.id, changes);
        this.busy.set(null);
        this.editing.set(null);
        this.toast.success('admin.reels.music.updated');
      },
      error: () => {
        this.busy.set(null);
        this.toast.error('admin.reels.toast.failed');
      },
    });
  }

  askRemove(track: ReelTrack): void {
    this.editing.set(null);
    this.confirmRemove.set(track.id);
  }

  remove(track: ReelTrack): void {
    if (this.busy()) return;
    this.busy.set(track.id);
    if (this.previewId() === track.id) this.stopPreview();
    this.reelService.removeTrack(track.id).subscribe({
      next: () => {
        this.tracks.update((list) => list.filter((t) => t.id !== track.id));
        this.busy.set(null);
        this.confirmRemove.set(null);
        this.toast.success('admin.reels.music.removed');
      },
      error: () => {
        this.busy.set(null);
        this.toast.error('admin.reels.toast.failed');
      },
    });
  }

  // ── Preview ──────────────────────────────────────────────────────────────

  togglePreview(track: ReelTrack): void {
    const src = this.urlPipe.transform(track.url);
    if (!src) return;
    if (this.previewId() === track.id && this.preview) {
      const audio = this.preview;
      if (audio.paused) void audio.play().catch(() => this.stopPreview());
      else audio.pause();
      this.previewTime.set(audio.currentTime); // refresh the play/pause icon
      return;
    }
    this.stopPreview();
    const audio = new Audio(src);
    audio.preload = 'auto';
    audio.ontimeupdate = () => this.previewTime.set(audio.currentTime);
    audio.onloadedmetadata = () => this.previewDuration.set(Number.isFinite(audio.duration) ? audio.duration : track.durationMs / 1000);
    audio.onended = () => this.stopPreview();
    audio.onerror = () => {
      this.stopPreview();
      this.toast.error('admin.reels.music.playFailed');
    };
    this.preview = audio;
    this.previewId.set(track.id);
    this.previewTime.set(0);
    this.previewDuration.set(track.durationMs / 1000);
    void audio.play().catch(() => this.stopPreview());
  }

  isPlaying(id: string): boolean {
    this.previewTime(); // re-evaluate as playback advances
    return this.previewId() === id && !!this.preview && !this.preview.paused;
  }

  seek(seconds: number | string): void {
    const value = Number(seconds);
    if (!this.preview || !Number.isFinite(value)) return;
    this.preview.currentTime = value;
    this.previewTime.set(value);
  }

  stopPreview(): void {
    if (this.preview) {
      this.preview.onended = this.preview.onerror = this.preview.ontimeupdate = null;
      this.preview.pause();
      this.preview.removeAttribute('src');
      this.preview.load();
    }
    this.preview = undefined;
    this.previewId.set(null);
    this.previewTime.set(0);
  }

  progress(track: ReelTrack): number {
    const total = this.previewDuration() || track.durationMs / 1000;
    return total ? Math.min(100, (this.previewTime() / total) * 100) : 0;
  }

  clock(ms: number): string {
    const total = Math.round(ms / 1000);
    return `${Math.floor(total / 60)}:${String(total % 60).padStart(2, '0')}`;
  }

  /** "1 h 12 min" / "38 min" for the library's total length. */
  length(ms: number): string {
    const minutes = Math.round(ms / 60000);
    const h = Math.floor(minutes / 60);
    return h ? `${h} h ${minutes % 60} min` : `${minutes} min`;
  }
}

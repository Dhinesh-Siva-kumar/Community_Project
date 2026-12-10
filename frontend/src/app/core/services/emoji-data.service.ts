import { Injectable, inject, signal } from '@angular/core';
import { HttpBackend, HttpClient } from '@angular/common/http';
import { EmojiGroup, EmojiItem } from '../../shared/utils/emoji-search';

interface EmojiFile { v: number; groups: EmojiGroup[] }

const RECENTS_KEY = 'emoji.recents';
const SKIN_KEY = 'emoji.skin';
const MAX_RECENTS = 32;

/**
 * The emoji dataset (`/assets/emoji/emoji.json`, built by tools/build-emoji-data.mjs), the recently used
 * list and the chosen skin tone. The file is fetched the first time a picker opens, never with the app bundle.
 */
@Injectable({ providedIn: 'root' })
export class EmojiDataService {
  // HttpBackend skips the interceptors: this is a static asset, no auth token or error toast needed.
  private http = new HttpClient(inject(HttpBackend));

  readonly groups = signal<EmojiGroup[] | null>(null);
  readonly failed = signal(false);
  /** Most recent first. */
  readonly recents = signal<string[]>(this.readRecents());
  /** 0 = default (yellow), 1..5 = light to dark. */
  readonly skin = signal<number>(this.readSkin());

  private loading = false;

  /** Starts the download once; safe to call every time a picker opens. */
  load(): void {
    if (this.groups() || this.loading) return;
    this.loading = true;
    this.failed.set(false);
    this.http.get<EmojiFile>('/assets/emoji/emoji.json').subscribe({
      next: (file) => { this.groups.set(file.groups); this.loading = false; },
      error: () => { this.failed.set(true); this.loading = false; },
    });
  }

  /** The emoji to insert for `item` with the chosen skin tone (tone-less emojis are unchanged). */
  withSkin(item: EmojiItem): string {
    const tone = this.skin();
    return tone > 0 && item.s?.length === 5 ? item.s[tone - 1] : item.e;
  }

  setSkin(tone: number): void {
    this.skin.set(tone);
    this.write(SKIN_KEY, String(tone));
  }

  addRecent(emoji: string): void {
    const next = [emoji, ...this.recents().filter((e) => e !== emoji)].slice(0, MAX_RECENTS);
    this.recents.set(next);
    this.write(RECENTS_KEY, JSON.stringify(next));
  }

  clearRecents(): void {
    this.recents.set([]);
    this.write(RECENTS_KEY, '[]');
  }

  private readRecents(): string[] {
    try {
      const raw = JSON.parse(localStorage.getItem(RECENTS_KEY) ?? '[]');
      return Array.isArray(raw) ? raw.filter((e) => typeof e === 'string').slice(0, MAX_RECENTS) : [];
    } catch {
      return [];
    }
  }

  private readSkin(): number {
    try {
      const n = Number(localStorage.getItem(SKIN_KEY));
      return Number.isInteger(n) && n >= 0 && n <= 5 ? n : 0;
    } catch {
      return 0;
    }
  }

  private write(key: string, value: string): void {
    try { localStorage.setItem(key, value); } catch { /* private mode / blocked storage: keep it in memory only */ }
  }
}

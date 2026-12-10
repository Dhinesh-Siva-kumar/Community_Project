import {
  ChangeDetectionStrategy, Component, ElementRef, HostListener, OnInit, ViewChild, computed, inject, output, signal,
} from '@angular/core';
import { FormsModule } from '@angular/forms';
import { TranslatePipe } from '@ngx-translate/core';
import { EmojiDataService } from '../../../core/services/emoji-data.service';
import { EmojiItem, searchEmojis } from '../../utils/emoji-search';
import { AutofocusDirective } from '../../directives/autofocus.directive';

/** Tab icons (Bootstrap Icons) for the standard emoji categories, in picker order. */
const GROUP_ICONS: Record<string, string> = {
  people: 'bi-emoji-smile',
  animals: 'bi-flower1',
  food: 'bi-cup-hot',
  travel: 'bi-airplane',
  activities: 'bi-trophy',
  objects: 'bi-lightbulb',
  symbols: 'bi-heart',
  flags: 'bi-flag',
};

/** Swatches for the skin-tone chooser; 0 is the default yellow. */
const TONE_COLORS = ['#fcc21b', '#f7d7c4', '#d8b094', '#bb9167', '#8d5524', '#5c3a1e'];

/**
 * WhatsApp-style emoji picker: search, category tabs, recently used, skin tones.
 * It only emits what was picked (`pick`); the host inserts it into its own input
 * (see `insertAtCursor`) and decides when to show it. Closes on Escape or an outside click.
 */
@Component({
  selector: 'app-emoji-picker',
  standalone: true,
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [FormsModule, TranslatePipe, AutofocusDirective],
  templateUrl: './emoji-picker.component.html',
  styleUrls: ['./emoji-picker.component.scss'],
})
export class EmojiPickerComponent implements OnInit {
  readonly data = inject(EmojiDataService);
  private host = inject<ElementRef<HTMLElement>>(ElementRef);

  pick = output<string>();
  closed = output<void>();

  @ViewChild('body') body?: ElementRef<HTMLElement>;

  query = signal('');
  active = signal('people');
  skinOpen = signal(false);
  readonly tones = TONE_COLORS;

  /** Matches for the search box, or null when it is empty. */
  results = computed<EmojiItem[] | null>(() => {
    const groups = this.data.groups();
    const q = this.query().trim();
    return groups && q ? searchEmojis(groups, q) : null;
  });

  tabs = computed(() => {
    const tabs = (this.data.groups() ?? []).map((g) => ({ id: g.id, icon: GROUP_ICONS[g.id] ?? 'bi-emoji-smile' }));
    return this.data.recents().length ? [{ id: 'recent', icon: 'bi-clock-history' }, ...tabs] : tabs;
  });

  ngOnInit(): void {
    this.data.load();
    if (this.data.recents().length) this.active.set('recent');
  }

  choose(item: EmojiItem): void {
    this.emit(this.data.withSkin(item));
  }

  chooseRecent(emoji: string): void {
    this.emit(emoji);
  }

  private emit(emoji: string): void {
    this.data.addRecent(emoji);
    this.pick.emit(emoji);
  }

  setTone(tone: number): void {
    this.data.setSkin(tone);
    this.skinOpen.set(false);
  }

  scrollTo(id: string): void {
    this.query.set('');
    this.active.set(id);
    // Wait a tick so the sections exist again after a search was cleared.
    setTimeout(() => {
      const body = this.body?.nativeElement;
      const section = body?.querySelector<HTMLElement>(`[data-group="${id}"]`);
      if (body && section) body.scrollTo({ top: section.offsetTop - body.offsetTop, behavior: 'smooth' });
    });
  }

  /** Highlights the tab of the section currently at the top. */
  onScroll(): void {
    const body = this.body?.nativeElement;
    if (!body) return;
    const top = body.scrollTop + 8;
    let current = this.tabs()[0]?.id ?? 'people';
    body.querySelectorAll<HTMLElement>('[data-group]').forEach((el) => {
      if (el.offsetTop - body.offsetTop <= top) current = el.dataset['group'] ?? current;
    });
    if (current !== this.active()) this.active.set(current);
  }

  clearRecents(): void {
    this.data.clearRecents();
    this.active.set('people');
  }

  @HostListener('document:keydown.escape')
  onEscape(): void {
    this.closed.emit();
  }

  @HostListener('document:click', ['$event'])
  onDocumentClick(event: Event): void {
    if (!this.host.nativeElement.contains(event.target as Node)) this.closed.emit();
  }
}

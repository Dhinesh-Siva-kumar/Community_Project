import { Component, OnInit, computed, inject, output, signal } from '@angular/core';
import { CdkDrag, CdkDragDrop, CdkDragHandle, CdkDragPlaceholder, CdkDropList, moveItemInArray } from '@angular/cdk/drag-drop';
import { FormsModule } from '@angular/forms';
import { TranslatePipe } from '@ngx-translate/core';
import { forkJoin } from 'rxjs';
import { ReelCategory } from '../../../core/models';
import { ReelService } from '../../../core/services/reel.service';
import { ToastService } from '../../../core/services/toast.service';

/**
 * Admin reel categories (the "Categories" view of /admin/reels): add, rename,
 * reorder (drag or arrows) and show/hide the categories members pick from when
 * they publish. Emits `changed` so the moderation view can refresh its filter.
 */
@Component({
  selector: 'app-admin-reel-categories',
  standalone: true,
  imports: [FormsModule, TranslatePipe, CdkDropList, CdkDrag, CdkDragHandle, CdkDragPlaceholder],
  templateUrl: './admin-reel-categories.component.html',
  styleUrls: ['./admin-reel-categories.component.scss'],
})
export class AdminReelCategoriesComponent implements OnInit {
  private reelService = inject(ReelService);
  private toast = inject(ToastService);

  readonly changed = output<void>();
  readonly skeletons = [1, 2, 3, 4, 5, 6];

  categories = signal<ReelCategory[]>([]);
  loading = signal(true);
  loadFailed = signal(false);

  newName = signal('');
  saving = signal(false);
  renaming = signal<{ id: number; name: string } | null>(null);
  busy = signal<number | null>(null);
  reordering = signal(false);

  readonly activeCount = computed(() => this.categories().filter((c) => c.isActive).length);
  readonly reelTotal = computed(() => this.categories().reduce((sum, c) => sum + (c.reelCount ?? 0), 0));
  readonly maxReels = computed(() => Math.max(1, ...this.categories().map((c) => c.reelCount ?? 0)));
  readonly topCategory = computed(() => {
    const top = [...this.categories()].sort((a, b) => (b.reelCount ?? 0) - (a.reelCount ?? 0))[0];
    return top && (top.reelCount ?? 0) > 0 ? top : null;
  });
  /** What members see in the publish form: active categories, in order. */
  readonly memberView = computed(() => this.categories().filter((c) => c.isActive));

  ngOnInit(): void {
    this.load();
  }

  load(): void {
    this.loading.set(true);
    this.loadFailed.set(false);
    this.reelService.getCategories(true).subscribe({
      next: (list) => {
        this.categories.set(list);
        this.loading.set(false);
      },
      error: () => {
        this.loading.set(false);
        this.loadFailed.set(true);
      },
    });
  }

  share(category: ReelCategory): number {
    return Math.round(((category.reelCount ?? 0) / this.maxReels()) * 100);
  }

  add(): void {
    const name = this.newName().trim();
    if (!name || this.saving()) return;
    this.saving.set(true);
    this.reelService.createCategory({ name }).subscribe({
      next: () => {
        this.newName.set('');
        this.saving.set(false);
        this.toast.success('admin.reels.categories.added');
        this.load();
        this.changed.emit();
      },
      error: (err) => {
        this.toast.error(err?.status === 409 ? 'admin.reels.categories.exists' : 'admin.reels.toast.failed');
        this.saving.set(false);
      },
    });
  }

  startRename(category: ReelCategory): void {
    this.renaming.set({ id: category.id, name: category.name });
  }

  onRenameInput(value: string): void {
    this.renaming.update((r) => (r ? { ...r, name: value } : r));
  }

  saveRename(): void {
    const renaming = this.renaming();
    const name = renaming?.name.trim();
    if (!renaming || !name) return;
    this.reelService.updateCategory(renaming.id, { name }).subscribe({
      next: () => {
        this.categories.update((list) => list.map((c) => (c.id === renaming.id ? { ...c, name } : c)));
        this.renaming.set(null);
        this.changed.emit();
      },
      error: (err) => this.toast.error(err?.status === 409 ? 'admin.reels.categories.exists' : 'admin.reels.toast.failed'),
    });
  }

  toggle(category: ReelCategory): void {
    if (this.busy() !== null) return;
    const isActive = !category.isActive;
    const patch = (value: boolean) =>
      this.categories.update((list) => list.map((c) => (c.id === category.id ? { ...c, isActive: value } : c)));
    this.busy.set(category.id);
    patch(isActive);
    this.reelService.updateCategory(category.id, { isActive }).subscribe({
      next: () => {
        this.busy.set(null);
        this.changed.emit();
      },
      error: () => {
        patch(!isActive);
        this.busy.set(null);
        this.toast.error('admin.reels.toast.failed');
      },
    });
  }

  /** Keyboard-friendly alternative to dragging: swap with a neighbour. */
  move(index: number, direction: -1 | 1): void {
    this.reorder(index, index + direction);
  }

  drop(event: CdkDragDrop<ReelCategory[]>): void {
    this.reorder(event.previousIndex, event.currentIndex);
  }

  /**
   * Moves a category and saves the new order. Positions are rewritten as
   * 10, 20, 30… and only the categories whose position changed are sent.
   */
  private reorder(from: number, to: number): void {
    const current = this.categories();
    if (from === to || to < 0 || to >= current.length || this.reordering()) return;
    const list = [...current];
    moveItemInArray(list, from, to);
    const next = list.map((c, i) => ({ ...c, sortOrder: (i + 1) * 10 }));
    const changed = next.filter((c) => current.find((o) => o.id === c.id)?.sortOrder !== c.sortOrder);
    this.categories.set(next);
    if (!changed.length) return;
    this.reordering.set(true);
    forkJoin(changed.map((c) => this.reelService.updateCategory(c.id, { sortOrder: c.sortOrder }))).subscribe({
      next: () => {
        this.reordering.set(false);
        this.changed.emit();
      },
      error: () => {
        this.reordering.set(false);
        this.toast.error('admin.reels.toast.failed');
        this.load();
      },
    });
  }
}

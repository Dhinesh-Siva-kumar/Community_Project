import { Component, computed, input, output } from '@angular/core';
import { TranslatePipe } from '@ngx-translate/core';

/** Pagination footer shared by the Student Module's list tabs. */
@Component({
  selector: 'app-sm-pager',
  standalone: true,
  imports: [TranslatePipe],
  template: `
    @if (total() > 0) {
      <div class="sm-pager">
        <span class="sm-pager__info">
          {{ 'admin.students.showing' | translate: { from: from(), to: to(), total: total() } }}
        </span>
        @if (totalPages() > 1) {
          <div class="sm-pager__pages">
            <button type="button" class="sm-pager__btn" [disabled]="page() === 1" (click)="pageChange.emit(page() - 1)"
              [attr.aria-label]="'common.previous' | translate"><i class="bi bi-chevron-left"></i></button>
            @for (p of pages(); track p) {
              <button type="button" class="sm-pager__btn" [class.active]="p === page()" (click)="pageChange.emit(p)">{{ p }}</button>
            }
            <button type="button" class="sm-pager__btn" [disabled]="page() === totalPages()" (click)="pageChange.emit(page() + 1)"
              [attr.aria-label]="'common.next' | translate"><i class="bi bi-chevron-right"></i></button>
          </div>
        }
      </div>
    }
  `,
})
export class SmPagerComponent {
  page = input.required<number>();
  pageSize = input.required<number>();
  total = input.required<number>();
  totalPages = input.required<number>();
  pageChange = output<number>();

  from = computed(() => (this.total() === 0 ? 0 : (this.page() - 1) * this.pageSize() + 1));
  to = computed(() => Math.min(this.page() * this.pageSize(), this.total()));

  pages = computed(() => {
    const total = this.totalPages(), current = this.page(), maxVis = 5;
    let start = Math.max(1, current - Math.floor(maxVis / 2));
    const end = Math.min(total, start + maxVis - 1);
    start = Math.max(1, end - maxVis + 1);
    return Array.from({ length: end - start + 1 }, (_, i) => start + i);
  });
}

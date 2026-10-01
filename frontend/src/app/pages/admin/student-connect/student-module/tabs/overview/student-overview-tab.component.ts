import { Component, OnInit, computed, inject, output, signal } from '@angular/core';
import { DecimalPipe } from '@angular/common';
import { RouterLink } from '@angular/router';
import { TranslatePipe } from '@ngx-translate/core';
import { AdminStudentService } from '../../../../../../core/services/admin-student.service';
import { AdminStudentStats } from '../../../../../../core/models';
import { InlineSpinnerComponent } from '../../../../../../shared/components/inline-spinner/inline-spinner.component';

interface StatCard {
  key: keyof AdminStudentStats;
  label: string;
  icon: string;
  tone: 'blue' | 'green' | 'amber' | 'purple' | 'rose' | 'sky' | 'gray';
}

const STAT_CARDS: StatCard[] = [
  { key: 'total',           label: 'admin.students.stats.total',           icon: 'bi-mortarboard-fill',   tone: 'blue' },
  { key: 'verified',        label: 'admin.students.stats.verified',        icon: 'bi-patch-check-fill',   tone: 'green' },
  { key: 'pending',         label: 'admin.students.stats.pending',         icon: 'bi-hourglass-split',    tone: 'amber' },
  { key: 'needsInfo',       label: 'admin.students.stats.needsInfo',       icon: 'bi-question-circle',    tone: 'purple' },
  { key: 'mentors',         label: 'admin.students.stats.mentors',         icon: 'bi-award-fill',         tone: 'sky' },
  { key: 'pendingMentors',  label: 'admin.students.stats.pendingMentors',  icon: 'bi-award',              tone: 'amber' },
  { key: 'connections',     label: 'admin.students.stats.connections',     icon: 'bi-link-45deg',         tone: 'blue' },
  { key: 'pendingRequests', label: 'admin.students.stats.pendingRequests', icon: 'bi-envelope-paper',     tone: 'gray' },
  { key: 'inactive',        label: 'admin.students.stats.inactive',        icon: 'bi-slash-circle',       tone: 'gray' },
  { key: 'openReports',     label: 'admin.students.stats.openReports',     icon: 'bi-flag-fill',          tone: 'rose' },
];

@Component({
  selector: 'app-student-overview-tab',
  standalone: true,
  imports: [TranslatePipe, RouterLink, DecimalPipe, InlineSpinnerComponent],
  templateUrl: './student-overview-tab.component.html',
})
export class StudentOverviewTabComponent implements OnInit {
  private adminStudentService = inject(AdminStudentService);

  /** Asks the Student Module shell to switch tabs. */
  navigate = output<'directory' | 'reports'>();

  stats = signal<AdminStudentStats | null>(null);
  loading = signal(true);
  loadFailed = signal(false);

  readonly cards = STAT_CARDS;

  /** Chat threads only exist under the In-App Chat model. */
  chatCard = computed<StatCard | null>(() =>
    this.stats()?.chatEnabled
      ? { key: 'chatThreads', label: 'admin.students.stats.chatThreads', icon: 'bi-chat-dots-fill', tone: 'purple' }
      : null,
  );

  verifiedPct = computed(() => {
    const s = this.stats();
    return s && s.total ? Math.round((s.verified / s.total) * 100) : 0;
  });

  maxCountry = computed(() => Math.max(1, ...(this.stats()?.topCountries ?? []).map((c) => c.count)));
  maxLevel = computed(() => Math.max(1, ...(this.stats()?.studyLevels ?? []).map((c) => c.count)));

  ngOnInit(): void {
    this.load();
  }

  load(): void {
    this.loading.set(true);
    this.loadFailed.set(false);
    this.adminStudentService.getStats().subscribe({
      next: (s) => { this.stats.set(s); this.loading.set(false); },
      error: () => { this.loading.set(false); this.loadFailed.set(true); },
    });
  }

  value(card: StatCard): number {
    return Number(this.stats()?.[card.key] ?? 0);
  }

  pct(count: number, max: number): number {
    return Math.round((count / max) * 100);
  }
}

import { Component, OnInit, OnDestroy, EventEmitter, Output, inject, input, signal, computed } from '@angular/core';
import { CommonModule } from '@angular/common';
import { FormsModule } from '@angular/forms';
import { TranslatePipe, TranslateService } from '@ngx-translate/core';
import { Subject, debounceTime, distinctUntilChanged } from 'rxjs';
import { StudentConnectService } from '../../../../core/services/student-connect.service';
import { MasterDataService, MasterUniversity } from '../../../../core/services/master-data.service';
import { ToastService } from '../../../../core/services/toast.service';
import { AvailabilityStatus, GraduateStatus, MatchLevel, StudentDirectoryEntry, StudyLevel } from '../../../../core/models';
import { StudentCardComponent } from '../student-card/student-card.component';
import { SearchableSelectComponent, SelectOption } from '../../../../shared/components/searchable-select/searchable-select.component';

const STUDY_LEVELS: StudyLevel[] = ["Bachelor's", "Master's", 'PhD', 'Diploma'];
const LANGUAGE_OPTIONS = ['Tamil', 'English', 'German', 'French'];
const AVAILABILITY_OPTIONS: AvailabilityStatus[] = ['available', 'busy', 'unavailable'];
const GRADUATE_OPTIONS: GraduateStatus[] = ['current_student', 'graduate'];
const PAGE_SIZE = 12;

interface ActiveFilterChip {
  key: 'studyLevel' | 'language' | 'verifiedOnly' | 'mentorOnly' | 'mentoringType'
    | 'graduateStatus' | 'guidanceArea' | 'availability';
  label: string;
}

interface ResultGroup {
  /** Null = no journey target selected, so no section header is shown. */
  level: MatchLevel | null;
  items: StudentDirectoryEntry[];
}

/**
 * Discover screen — the study-abroad journey: Country → Region → City →
 * University → Course, then "who has real experience there?". The catalogue
 * selects come from the admin-managed master data, so a university/course is
 * selectable even when no student or mentor is attached to it yet. Journey
 * selections RANK results (same course → university → city → country); they
 * never hide broader relevant students. Secondary filters live in the drawer
 * (Jobs/Business filter-panel pattern, own `sc-` prefix).
 */
@Component({
  selector: 'app-student-discover',
  standalone: true,
  imports: [CommonModule, FormsModule, TranslatePipe, StudentCardComponent, SearchableSelectComponent],
  templateUrl: './discover.component.html',
  styleUrls: ['./discover.component.scss'],
})
export class StudentDiscoverComponent implements OnInit, OnDestroy {
  private studentConnectService = inject(StudentConnectService);
  private masterData = inject(MasterDataService);
  private toast = inject(ToastService);
  private translate = inject(TranslateService);

  @Output() viewProfile = new EventEmitter<string>();

  /** The viewer's own study country — powers the "Students in my country" quick filter. */
  myCountryId = input<number | null>(null);
  myCountryName = input<string | null>(null);

  /** Placeholder cards shown while the first page loads (reserves layout, no jump). */
  readonly skeletons = [1, 2, 3, 4, 5, 6];

  readonly studyLevels = STUDY_LEVELS;
  readonly languageOptions = LANGUAGE_OPTIONS;
  readonly availabilityOptions = AVAILABILITY_OPTIONS;
  readonly graduateOptions = GRADUATE_OPTIONS;
  readonly groupIcon: Record<MatchLevel, string> = {
    course: 'bi-award-fill', university: 'bi-mortarboard-fill', city: 'bi-geo-alt-fill',
    country: 'bi-globe', other: 'bi-people-fill',
  };
  readonly paidSelectable = this.studentConnectService.paidMentoringSelectable;
  /** Guidance areas grouped by category, from the server config. */
  readonly guidanceGroups = this.studentConnectService.guidanceAreaGroups;

  searchQuery = signal('');
  // ── Journey (catalogue-driven) ──
  countryId = signal<number | null>(null);
  regionId = signal<number | null>(null);
  cityId = signal<number | null>(null);
  universityId = signal<number | null>(null);
  courseId = signal<number | null>(null);
  // ── Secondary filters ──
  studyLevel = signal<StudyLevel | ''>('');
  graduateStatus = signal<GraduateStatus | ''>('');
  language = signal('');
  guidanceArea = signal('');
  availability = signal<AvailabilityStatus | ''>('');
  mentoringType = signal<'free' | 'paid' | ''>('');
  verifiedOnly = signal(false);
  mentorOnly = signal(false);

  showAdvancedFilters = signal(false);
  results = signal<StudentDirectoryEntry[]>([]);
  loading = signal(false);
  page = signal(1);
  totalPages = signal(1);
  total = signal(0);
  /** Verified-mentor counts for the selected university / course (null = not selected). */
  summary = signal<{ mentorsAtUniversity: number | null; mentorsForCourse: number | null } | null>(null);
  /** First page of the current query is loading — show skeletons instead of stale cards. */
  firstLoad = computed(() => this.loading() && this.page() <= 1 && this.results().length === 0);

  isMyCountry = computed(() => !!this.myCountryId() && this.countryId() === this.myCountryId());
  journeyActive = computed(() => !!(this.countryId() || this.regionId() || this.cityId() || this.universityId() || this.courseId()));
  hasAnyFilter = computed(() => this.activeFilterChips().length > 0 || this.journeyActive() || !!this.searchQuery().trim());
  /** Section headers only make sense when a city/university/course was picked. */
  showGroupHeaders = computed(() => !!(this.cityId() || this.universityId() || this.courseId()));

  countries = signal<SelectOption[]>([]);
  regions = signal<SelectOption[]>([]);
  cities = signal<SelectOption[]>([]);
  universities = signal<SelectOption[]>([]);
  courses = signal<SelectOption[]>([]);
  private universityRows = signal<MasterUniversity[]>([]);

  selectedUniversityName = computed(() => this.universities().find((u) => u.value === this.universityId())?.label ?? '');
  selectedCourseName = computed(() => this.courses().find((c) => c.value === this.courseId())?.label ?? '');

  /** Truthful mentor availability message for the selected university/course. */
  mentorNotice = computed<{ kind: 'none' | 'some'; scope: 'course' | 'university'; count: number } | null>(() => {
    const s = this.summary();
    if (!s) return null;
    if (this.courseId() && s.mentorsForCourse !== null) {
      return { kind: s.mentorsForCourse > 0 ? 'some' : 'none', scope: 'course', count: s.mentorsForCourse };
    }
    if (this.universityId() && s.mentorsAtUniversity !== null) {
      return { kind: s.mentorsAtUniversity > 0 ? 'some' : 'none', scope: 'university', count: s.mentorsAtUniversity };
    }
    return null;
  });

  groups = computed<ResultGroup[]>(() => {
    const items = this.results();
    if (!this.showGroupHeaders()) return [{ level: null, items }];
    const out: ResultGroup[] = [];
    for (const item of items) {
      const level = item.matchLevel ?? 'other';
      const last = out[out.length - 1];
      if (last && last.level === level) last.items.push(item);
      else out.push({ level, items: [item] });
    }
    return out;
  });

  private searchInput$ = new Subject<string>();

  activeFilterChips = computed<ActiveFilterChip[]>(() => {
    const chips: ActiveFilterChip[] = [];
    const t = (k: string) => this.translate.instant(k);
    if (this.studyLevel()) chips.push({ key: 'studyLevel', label: this.studyLevel() as string });
    if (this.graduateStatus()) chips.push({ key: 'graduateStatus', label: t('user.studentConnect.graduateStatus.' + this.graduateStatus()) });
    if (this.language()) chips.push({ key: 'language', label: this.language() });
    if (this.guidanceArea()) chips.push({ key: 'guidanceArea', label: t('user.studentConnect.guidanceArea.' + this.guidanceArea()) });
    if (this.availability()) chips.push({ key: 'availability', label: t('user.studentConnect.availability.' + this.availability()) });
    if (this.verifiedOnly()) chips.push({ key: 'verifiedOnly', label: t('user.studentConnect.discover.verifiedOnly') });
    if (this.mentorOnly()) chips.push({ key: 'mentorOnly', label: t('user.studentConnect.discover.verifiedMentorsOnly') });
    if (this.mentoringType()) chips.push({ key: 'mentoringType', label: t('user.studentConnect.discover.' + (this.mentoringType() === 'free' ? 'freeGuidance' : 'paidGuidance')) });
    return chips;
  });

  ngOnInit(): void {
    this.masterData.getCountries().subscribe({
      next: (list) => this.countries.set(list.map((c: any) => ({ value: c.id, label: c.name }))),
      error: () => {},
    });

    this.searchInput$.pipe(debounceTime(300), distinctUntilChanged()).subscribe(() => this.loadResults(1));

    this.loadResults(1);
  }

  ngOnDestroy(): void {
    this.searchInput$.complete();
  }

  onSearchInput(value: string): void {
    this.searchQuery.set(value);
    this.searchInput$.next(value);
  }

  // ── Journey cascade: each step resets everything below it ──
  private toId(v: number | string | null): number | null {
    return v ? Number(v) : null;
  }

  private resetBelowCountry(): void {
    this.regionId.set(null); this.cityId.set(null); this.universityId.set(null); this.courseId.set(null);
    this.regions.set([]); this.cities.set([]); this.universities.set([]); this.courses.set([]);
    this.universityRows.set([]);
    this.summary.set(null);
  }

  onCountryChange(id: number | string | null): void {
    this.countryId.set(this.toId(id));
    this.resetBelowCountry();
    const country = this.countryId();
    if (country) {
      this.masterData.getStates(country).subscribe({
        next: (list) => this.regions.set(list.map((s) => ({ value: s.id, label: s.name }))),
        error: () => {},
      });
      this.loadUniversities();
    }
    this.loadResults(1);
  }

  onRegionChange(id: number | string | null): void {
    this.regionId.set(this.toId(id));
    this.cityId.set(null); this.universityId.set(null); this.courseId.set(null);
    this.cities.set([]); this.courses.set([]);
    this.summary.set(null);
    const region = this.regionId();
    if (region) {
      this.masterData.getCities(region).subscribe({
        next: (list) => this.cities.set(list.map((c) => ({ value: c.id, label: c.name }))),
        error: () => {},
      });
    }
    this.loadUniversities();
    this.loadResults(1);
  }

  onCityChange(id: number | string | null): void {
    this.cityId.set(this.toId(id));
    this.universityId.set(null); this.courseId.set(null);
    this.courses.set([]);
    this.summary.set(null);
    this.loadUniversities();
    this.loadResults(1);
  }

  onUniversityChange(id: number | string | null): void {
    this.universityId.set(this.toId(id));
    this.courseId.set(null);
    this.courses.set([]);
    this.loadCourses();
    this.loadResults(1);
  }

  onCourseChange(id: number | string | null): void {
    this.courseId.set(this.toId(id));
    this.loadResults(1);
  }

  private loadUniversities(): void {
    const country = this.countryId();
    if (!country) return;
    this.masterData.getUniversities(country, this.regionId() ?? undefined, this.cityId() ?? undefined).subscribe({
      next: (list) => {
        this.universityRows.set(list);
        this.universities.set(list.map((u) => ({ value: u.id, label: u.name })));
      },
      error: () => {},
    });
  }

  private loadCourses(): void {
    const university = this.universityId();
    if (!university) return;
    this.masterData.getCourses({ universityId: university, studyLevel: this.studyLevel() || undefined }).subscribe({
      next: (list) => this.courses.set(list.map((c) => ({ value: c.id, label: c.name }))),
      error: () => {},
    });
  }

  setStudyLevel(level: StudyLevel | ''): void {
    this.studyLevel.set(level);
    // The course list may be narrowed by level (admin-managed links).
    if (this.universityId()) { this.courseId.set(null); this.loadCourses(); }
    this.loadResults(1);
  }

  setGraduateStatus(v: GraduateStatus | ''): void { this.graduateStatus.set(v); this.loadResults(1); }
  setLanguage(lang: string): void { this.language.set(lang); this.loadResults(1); }
  setGuidanceArea(key: string): void { this.guidanceArea.set(key); this.loadResults(1); }
  setAvailability(v: AvailabilityStatus | ''): void { this.availability.set(v); this.loadResults(1); }
  setMentoringType(v: 'free' | 'paid' | ''): void { this.mentoringType.set(v); this.loadResults(1); }

  toggleVerifiedOnly(): void {
    this.verifiedOnly.update((v) => !v);
    this.loadResults(1);
  }

  toggleMentorOnly(): void {
    this.mentorOnly.update((v) => !v);
    this.loadResults(1);
  }

  toggleFreeGuidance(): void {
    this.setMentoringType(this.mentoringType() === 'free' ? '' : 'free');
  }

  toggleMyCountry(): void {
    const mine = this.myCountryId();
    if (!mine) return;
    this.onCountryChange(this.countryId() === mine ? null : mine);
  }

  /** Empty-state reset: clears the search box as well as every filter. */
  resetAll(): void {
    this.searchQuery.set('');
    this.clearAllFilters();
  }

  toggleAdvancedFilters(): void {
    this.showAdvancedFilters.update((v) => !v);
  }

  closeAdvancedFilters(): void {
    this.showAdvancedFilters.set(false);
  }

  removeFilter(key: ActiveFilterChip['key']): void {
    switch (key) {
      case 'studyLevel': this.studyLevel.set(''); break;
      case 'graduateStatus': this.graduateStatus.set(''); break;
      case 'language': this.language.set(''); break;
      case 'guidanceArea': this.guidanceArea.set(''); break;
      case 'availability': this.availability.set(''); break;
      case 'verifiedOnly': this.verifiedOnly.set(false); break;
      case 'mentorOnly': this.mentorOnly.set(false); break;
      case 'mentoringType': this.mentoringType.set(''); break;
    }
    this.loadResults(1);
  }

  clearAllFilters(): void {
    this.countryId.set(null);
    this.resetBelowCountry();
    this.studyLevel.set('');
    this.graduateStatus.set('');
    this.language.set('');
    this.guidanceArea.set('');
    this.availability.set('');
    this.mentoringType.set('');
    this.verifiedOnly.set(false);
    this.mentorOnly.set(false);
    this.loadResults(1);
  }

  loadResults(page: number): void {
    this.loading.set(true);
    if (page === 1) { this.page.set(1); this.results.set([]); }
    this.studentConnectService.search({
      q: this.searchQuery() || undefined,
      countryId: this.countryId() ?? undefined,
      regionId: this.regionId() ?? undefined,
      cityId: this.cityId() ?? undefined,
      universityId: this.universityId() ?? undefined,
      courseId: this.courseId() ?? undefined,
      studyLevel: (this.studyLevel() as StudyLevel) || undefined,
      graduateStatus: this.graduateStatus() || undefined,
      language: this.language() || undefined,
      guidanceArea: this.guidanceArea() || undefined,
      availability: this.availability() || undefined,
      mentoringType: this.mentoringType() || undefined,
      verifiedOnly: this.verifiedOnly() || undefined,
      mentorOnly: this.mentorOnly() || undefined,
      page,
      limit: PAGE_SIZE,
    }).subscribe({
      next: (res) => {
        this.results.set(page === 1 ? res.data : [...this.results(), ...res.data]);
        this.page.set(res.page);
        this.totalPages.set(res.totalPages);
        this.total.set(res.total);
        if (page === 1) this.summary.set(res.summary ?? null);
        this.loading.set(false);
      },
      error: () => {
        this.loading.set(false);
        this.toast.error('user.studentConnect.discover.loadFailed');
      },
    });
  }

  loadMore(): void {
    if (this.page() < this.totalPages() && !this.loading()) {
      this.loadResults(this.page() + 1);
    }
  }

  onViewProfile(userId: string): void {
    this.viewProfile.emit(userId);
  }

  onToggleSave(userId: string): void {
    this.studentConnectService.toggleSaved(userId).subscribe({
      next: (res) => {
        this.results.update((list) => list.map((p) => p.userId === userId ? { ...p, isSaved: res.saved } : p));
      },
      error: () => this.toast.error('user.studentConnect.discover.saveFailed'),
    });
  }
}

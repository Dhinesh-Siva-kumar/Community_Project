import { Component, OnDestroy, OnInit, computed, inject, signal } from '@angular/core';
import { FormsModule } from '@angular/forms';
import { TranslatePipe, TranslateService } from '@ngx-translate/core';
import { AdminStudentService } from '../../../../../../core/services/admin-student.service';
import { MasterDataService } from '../../../../../../core/services/master-data.service';
import { ToastService } from '../../../../../../core/services/toast.service';
import { AdminCourse, AdminUniversity, AdminUniversityCourse, StudyLevel } from '../../../../../../core/models';
import { SearchableSelectComponent, SelectOption } from '../../../../../../shared/components/searchable-select/searchable-select.component';
import { InlineSpinnerComponent } from '../../../../../../shared/components/inline-spinner/inline-spinner.component';
import { ScrollLockDirective } from '../../../../../../shared/directives/scroll-lock.directive';
import { SmPagerComponent } from '../../sm-pager.component';

type Section = 'universities' | 'courses';

interface UniversityForm {
  id: number | null;
  name: string;
  countryId: number | null;
  regionId: number | null;
  cityId: number | null;
}

interface CourseForm {
  id: number | null;
  name: string;
}

/**
 * Universities & Courses — the catalog behind the student registration
 * wizard's pickers. Universities in use by a student profile can't be
 * deleted (the server answers 409); courses can, since profiles store the
 * course name as free text.
 */
@Component({
  selector: 'app-student-master-data-tab',
  standalone: true,
  imports: [FormsModule, TranslatePipe, SearchableSelectComponent, InlineSpinnerComponent, ScrollLockDirective, SmPagerComponent],
  templateUrl: './student-master-data-tab.component.html',
})
export class StudentMasterDataTabComponent implements OnInit, OnDestroy {
  private adminStudentService = inject(AdminStudentService);
  private masterDataService = inject(MasterDataService);
  private toast = inject(ToastService);
  private translate = inject(TranslateService);

  section = signal<Section>('universities');
  readonly pageSize = 20;
  private searchDebounce: ReturnType<typeof setTimeout> | null = null;

  countryOptions = signal<SelectOption[]>([]);

  // ── Universities ──
  universities = signal<AdminUniversity[]>([]);
  uniLoading = signal(true);
  uniSearch = signal('');
  uniCountryId = signal<number | null>(null);
  uniPage = signal(1);
  uniTotal = signal(0);
  uniTotalPages = signal(1);

  uniForm = signal<UniversityForm | null>(null);
  regionOptions = signal<SelectOption[]>([]);
  cityOptions = signal<SelectOption[]>([]);

  // ── Courses ──
  courses = signal<AdminCourse[]>([]);
  courseLoading = signal(true);
  courseSearch = signal('');
  coursePage = signal(1);
  courseTotal = signal(0);
  courseTotalPages = signal(1);

  courseForm = signal<CourseForm | null>(null);

  // ── University ↔ Course links (what a student can pick at a university, and at which level) ──
  readonly studyLevels: StudyLevel[] = ["Bachelor's", "Master's", 'PhD', 'Diploma'];
  linkTarget = signal<AdminUniversity | null>(null);
  links = signal<AdminUniversityCourse[]>([]);
  linksLoading = signal(false);
  linkCourseOptions = signal<SelectOption[]>([]);
  linkCourseId = signal<number | null>(null);
  linkLevel = signal<StudyLevel | ''>('');
  studyLevelOptions = computed<SelectOption[]>(() => [
    { value: '', label: this.translate.instant('admin.students.masterData.anyLevel') },
    ...this.studyLevels.map((lv) => ({ value: lv, label: lv })),
  ]);

  // ── Shared ──
  saving = signal(false);
  deleteTarget = signal<{ kind: Section; id: number; name: string; studentCount: number } | null>(null);

  ngOnInit(): void {
    this.masterDataService.getCountries().subscribe({
      next: (list) => this.countryOptions.set(list.map((c: { id: number; name: string }) => ({ value: c.id, label: c.name }))),
      error: () => {},
    });
    this.loadUniversities();
    this.loadCourses();
  }

  ngOnDestroy(): void {
    if (this.searchDebounce) clearTimeout(this.searchDebounce);
  }

  setSection(s: Section): void {
    this.section.set(s);
  }

  onSearchInput(value: string): void {
    if (this.section() === 'universities') this.uniSearch.set(value); else this.courseSearch.set(value);
    if (this.searchDebounce) clearTimeout(this.searchDebounce);
    this.searchDebounce = setTimeout(() => {
      if (this.section() === 'universities') { this.uniPage.set(1); this.loadUniversities(); }
      else { this.coursePage.set(1); this.loadCourses(); }
    }, 350);
  }

  // ── Universities ──
  loadUniversities(): void {
    this.uniLoading.set(true);
    this.adminStudentService.listUniversities({
      page: this.uniPage(), limit: this.pageSize,
      search: this.uniSearch() || undefined, countryId: this.uniCountryId(),
    }).subscribe({
      next: (res) => {
        this.universities.set(res.data);
        this.uniTotal.set(res.total);
        this.uniTotalPages.set(Math.max(1, res.totalPages));
        this.uniLoading.set(false);
      },
      error: () => this.uniLoading.set(false),
    });
  }

  onUniCountryFilter(countryId: number | null): void {
    this.uniCountryId.set(countryId);
    this.uniPage.set(1);
    this.loadUniversities();
  }

  goToUniPage(p: number): void {
    if (p < 1 || p > this.uniTotalPages() || p === this.uniPage()) return;
    this.uniPage.set(p);
    this.loadUniversities();
  }

  openUniForm(u?: AdminUniversity): void {
    this.uniForm.set(u
      ? { id: u.id, name: u.name, countryId: u.countryId, regionId: u.regionId, cityId: u.cityId }
      : { id: null, name: '', countryId: this.uniCountryId(), regionId: null, cityId: null });
    this.regionOptions.set([]);
    this.cityOptions.set([]);
    const f = this.uniForm()!;
    if (f.countryId) this.loadRegions(f.countryId);
    if (f.regionId) this.loadCities(f.regionId);
  }

  patchUniForm(patch: Partial<UniversityForm>): void {
    const f = this.uniForm();
    if (!f) return;
    const next = { ...f, ...patch };
    if ('countryId' in patch && patch.countryId !== f.countryId) {
      next.regionId = null;
      next.cityId = null;
      this.regionOptions.set([]);
      this.cityOptions.set([]);
      if (next.countryId) this.loadRegions(next.countryId);
    }
    if ('regionId' in patch && patch.regionId !== f.regionId) {
      next.cityId = null;
      this.cityOptions.set([]);
      if (next.regionId) this.loadCities(next.regionId);
    }
    this.uniForm.set(next);
  }

  private loadRegions(countryId: number): void {
    this.masterDataService.getStates(countryId).subscribe({
      next: (list) => this.regionOptions.set([
        { value: '', label: 'admin.students.masterData.none' },
        ...list.map((s) => ({ value: s.id, label: s.name })),
      ]),
      error: () => {},
    });
  }

  private loadCities(regionId: number): void {
    this.masterDataService.getCities(regionId).subscribe({
      next: (list) => this.cityOptions.set([
        { value: '', label: 'admin.students.masterData.none' },
        ...list.map((c) => ({ value: c.id, label: c.name })),
      ]),
      error: () => {},
    });
  }

  saveUniversity(): void {
    const f = this.uniForm();
    if (!f || !f.name.trim() || !f.countryId) return;
    const body = { name: f.name.trim(), countryId: f.countryId, regionId: f.regionId, cityId: f.cityId };
    this.saving.set(true);
    const req = f.id ? this.adminStudentService.updateUniversity(f.id, body) : this.adminStudentService.createUniversity(body);
    req.subscribe({
      next: () => {
        this.toast.success(f.id ? 'admin.students.toast.universityUpdated' : 'admin.students.toast.universityCreated');
        this.saving.set(false);
        this.uniForm.set(null);
        this.loadUniversities();
      },
      error: () => this.saving.set(false),
    });
  }

  // ── Courses ──
  loadCourses(): void {
    this.courseLoading.set(true);
    this.adminStudentService.listCourses({
      page: this.coursePage(), limit: this.pageSize, search: this.courseSearch() || undefined,
    }).subscribe({
      next: (res) => {
        this.courses.set(res.data);
        this.courseTotal.set(res.total);
        this.courseTotalPages.set(Math.max(1, res.totalPages));
        this.courseLoading.set(false);
      },
      error: () => this.courseLoading.set(false),
    });
  }

  goToCoursePage(p: number): void {
    if (p < 1 || p > this.courseTotalPages() || p === this.coursePage()) return;
    this.coursePage.set(p);
    this.loadCourses();
  }

  openCourseForm(c?: AdminCourse): void {
    this.courseForm.set(c ? { id: c.id, name: c.name } : { id: null, name: '' });
  }

  saveCourse(): void {
    const f = this.courseForm();
    if (!f || !f.name.trim()) return;
    this.saving.set(true);
    const req = f.id ? this.adminStudentService.updateCourse(f.id, f.name.trim()) : this.adminStudentService.createCourse(f.name.trim());
    req.subscribe({
      next: () => {
        this.toast.success(f.id ? 'admin.students.toast.courseUpdated' : 'admin.students.toast.courseCreated');
        this.saving.set(false);
        this.courseForm.set(null);
        this.loadCourses();
      },
      error: () => this.saving.set(false),
    });
  }

  // ── University ↔ Course links ──
  openLinks(u: AdminUniversity): void {
    this.linkTarget.set(u);
    this.linkCourseId.set(null);
    this.linkLevel.set('');
    this.links.set([]);
    this.loadLinks(u.id);
    if (this.linkCourseOptions().length === 0) {
      this.masterDataService.getCourses().subscribe({
        next: (list) => this.linkCourseOptions.set(list.map((c) => ({ value: c.id, label: c.name }))),
        error: () => {},
      });
    }
  }

  closeLinks(): void {
    this.linkTarget.set(null);
    this.loadUniversities();
  }

  private loadLinks(universityId: number): void {
    this.linksLoading.set(true);
    this.adminStudentService.listUniversityCourses(universityId).subscribe({
      next: (res) => { this.links.set(res.data); this.linksLoading.set(false); },
      error: () => this.linksLoading.set(false),
    });
  }

  addLink(): void {
    const u = this.linkTarget();
    const courseId = this.linkCourseId();
    if (!u || !courseId || this.saving()) return;
    this.saving.set(true);
    this.adminStudentService.linkUniversityCourse(u.id, courseId, this.linkLevel() || null).subscribe({
      next: () => {
        this.saving.set(false);
        this.linkCourseId.set(null);
        this.toast.success('admin.students.toast.courseLinked');
        this.loadLinks(u.id);
      },
      error: () => this.saving.set(false),
    });
  }

  removeLink(link: AdminUniversityCourse): void {
    const u = this.linkTarget();
    if (!u || this.saving()) return;
    this.saving.set(true);
    this.adminStudentService.unlinkUniversityCourse(link.id).subscribe({
      next: () => { this.saving.set(false); this.toast.success('admin.students.toast.courseUnlinked'); this.loadLinks(u.id); },
      error: () => this.saving.set(false),
    });
  }

  // ── Delete (both kinds) ──
  requestDelete(kind: Section, item: AdminUniversity | AdminCourse): void {
    this.deleteTarget.set({ kind, id: item.id, name: item.name, studentCount: item.studentCount });
  }

  confirmDelete(): void {
    const t = this.deleteTarget();
    if (!t) return;
    this.saving.set(true);
    const req = t.kind === 'universities'
      ? this.adminStudentService.deleteUniversity(t.id)
      : this.adminStudentService.deleteCourse(t.id);
    req.subscribe({
      next: () => {
        this.toast.success(t.kind === 'universities' ? 'admin.students.toast.universityDeleted' : 'admin.students.toast.courseDeleted');
        this.saving.set(false);
        this.deleteTarget.set(null);
        if (t.kind === 'universities') this.loadUniversities(); else this.loadCourses();
      },
      error: () => this.saving.set(false),
    });
  }
}

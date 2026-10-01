import {
  Component, ElementRef, OnInit, computed, effect, inject, input, output, signal, untracked,
} from '@angular/core';
import { FormsModule } from '@angular/forms';
import { TranslatePipe } from '@ngx-translate/core';
import { SearchableSelectComponent, SelectOption } from '../../../../shared/components/searchable-select/searchable-select.component';
import { InlineSpinnerComponent } from '../../../../shared/components/inline-spinner/inline-spinner.component';
import { ImageUrlPipe } from '../../../../shared/pipes/image-url.pipe';
import { ImageErrorHandlerDirective } from '../../../../shared/directives/image-error-handler.directive';
import { StudentConnectLandingComponent } from '../landing/student-connect-landing.component';
import { MasterDataService, MasterCourse } from '../../../../core/services/master-data.service';
import {
  RegisterStudentProfilePayload, StudentConnectService, UpdateStudentProfilePayload,
} from '../../../../core/services/student-connect.service';
import { ApiService } from '../../../../core/services/api.service';
import { AuthService } from '../../../../core/services/auth.service';
import { ToastService } from '../../../../core/services/toast.service';
import { GraduateStatus, StudentProfile, StudentVerificationDocument, StudyLevel } from '../../../../core/models';

// ── Option catalogs ────────────────────────────────────────────────────────
const STUDY_LEVELS: StudyLevel[] = ["Bachelor's", "Master's", 'PhD', 'Diploma'];

/** Year options that actually fit each level (a PhD student isn't in "3rd year of 3"). */
const YEARS_BY_LEVEL: Record<StudyLevel, string[]> = {
  "Bachelor's": ['1st year', '2nd year', '3rd year', '4th year', 'Final year'],
  "Master's": ['1st year', '2nd year', 'Final year'],
  PhD: ['1st year', '2nd year', '3rd year', '4th year+', 'Writing up'],
  Diploma: ['1st year', '2nd year', 'Final year'],
};

const SUGGESTED_LANGUAGES = ['Tamil', 'English', 'German', 'French', 'Hindi', 'Malayalam', 'Telugu', 'Sinhala'];
const HELP_OPTIONS = [
  'University Life', 'Accommodation', 'Course Experience', 'Cultural Adjustment',
  'Visa & Admissions', 'Banking', 'Part-time Work', 'Scholarships',
];

const MAX_LANGUAGES = 10;
/** yearOfStudy stored for prospective students (the field is required server-side). */
export const PLANNING_YEAR = 'Planning';
export const INTRO_MIN = 30;
export const INTRO_MAX = 500;
const DOC_MAX_BYTES = 10 * 1024 * 1024;
const DOC_TYPES = ['application/pdf', 'image/jpeg', 'image/png', 'image/webp'];
const PHOTO_TYPES = ['image/jpeg', 'image/png', 'image/webp'];

const TOTAL_STEPS = 4;
type Step = 1 | 2 | 3 | 4;
type Stage = 'intro' | 'form' | 'success';

/** Everything the form holds — one plain object so it can be saved as a draft. */
interface StudentForm {
  photoUrl: string | null;
  firstName: string;
  countryId: number | null;
  regionId: number | null;
  cityId: number | null;
  cityFreeText: string;
  /** "My city isn't listed" — type it instead of picking. */
  cityManual: boolean;
  universityId: number | null;
  universityFreeText: string;
  /** "Can't find my university" — type it instead of picking. */
  universityManual: boolean;
  course: string;
  /** Set when the typed course matches the admin catalogue; null = unlisted free text. */
  courseId: number | null;
  graduateStatus: GraduateStatus;
  studyLevel: StudyLevel | null;
  yearOfStudy: string;
  languages: string[];
  shortIntro: string;
  previousCountryId: number | null;
  academicBackground: string;
  areasOfHelp: string[];
  verificationDocument: string | null;
  verificationDocumentMeta: StudentVerificationDocument | null;
  confirmed: boolean;
}

const EMPTY_FORM: StudentForm = {
  photoUrl: null, firstName: '', countryId: null, regionId: null, cityId: null, cityFreeText: '', cityManual: false,
  universityId: null, universityFreeText: '', universityManual: false, course: '', courseId: null, graduateStatus: 'prospective', studyLevel: null, yearOfStudy: '',
  languages: [], shortIntro: '', previousCountryId: null, academicBackground: '', areasOfHelp: [],
  verificationDocument: null, verificationDocumentMeta: null, confirmed: false,
};

type FieldKey = 'firstName' | 'countryId' | 'city' | 'university' | 'course' | 'studyLevel' | 'yearOfStudy'
  | 'languages' | 'shortIntro' | 'confirmed';

/** Which step each validated field lives on — drives the per-step error sets. */
const FIELD_STEP: Record<FieldKey, Step> = {
  firstName: 1, countryId: 1, city: 1,
  university: 2, course: 2, studyLevel: 2, yearOfStudy: 2,
  languages: 3, shortIntro: 3,
  confirmed: 4,
};

const DRAFT_PREFIX = 'student-connect:registration-draft:';

/**
 * Student Connect registration (STUDENT_CONNECT_SPEC.md §5.1), redesigned:
 *
 *  intro → About you → Education → Your profile → Verify & submit → success
 *
 * - Prefills from the member's account (name, country, and course/institution
 *   when they said they're a student) and autosaves a draft per user, so a
 *   refresh or a detour never loses what they typed.
 * - Location and university use the master data where it exists, with a
 *   "not listed" escape hatch to free text; course suggests the admin-managed
 *   course catalog but accepts anything.
 * - Next is never silently disabled: pressing it reveals inline errors and
 *   focuses the first invalid field.
 * - Optional proof of student status (private, admin-only) speeds up review.
 *
 * The same component is reused by My Profile in `mode="edit"` (no intro,
 * no draft, no success screen; every step reachable; saves via PATCH).
 */
@Component({
  selector: 'app-student-registration-wizard',
  standalone: true,
  imports: [FormsModule, TranslatePipe, SearchableSelectComponent, InlineSpinnerComponent, ImageUrlPipe, ImageErrorHandlerDirective, StudentConnectLandingComponent],
  templateUrl: './registration-wizard.component.html',
  styleUrls: ['./registration-wizard.component.scss'],
})
export class StudentRegistrationWizardComponent implements OnInit {
  private masterData = inject(MasterDataService);
  private studentConnectService = inject(StudentConnectService);
  private api = inject(ApiService);
  private authService = inject(AuthService);
  private toast = inject(ToastService);
  private host = inject(ElementRef<HTMLElement>);

  mode = input<'create' | 'edit'>('create');
  /** Edit mode: the profile being edited. */
  profile = input<StudentProfile | null>(null);
  /** Edit mode: open directly on this step (e.g. "add a document" → step 4). */
  startStep = input<number>(1);

  /** Create mode: the user finished and pressed "Start exploring". */
  registered = output<void>();
  /** Edit mode: saved successfully. */
  saved = output<StudentProfile>();
  cancelled = output<void>();

  readonly totalSteps = TOTAL_STEPS;
  readonly steps: Step[] = [1, 2, 3, 4];
  readonly studyLevels = STUDY_LEVELS;
  readonly helpOptions = HELP_OPTIONS;
  readonly introMin = INTRO_MIN;
  readonly introMax = INTRO_MAX;
  readonly maxLanguages = MAX_LANGUAGES;

  stage = signal<Stage>('intro');
  step = signal<Step>(1);
  /** Furthest step reached — completed steps stay clickable in the stepper. */
  maxReached = signal<Step>(1);
  /** Steps whose errors should be visible (after a Next/submit attempt). */
  private revealed = signal<Set<Step>>(new Set());

  form = signal<StudentForm>({ ...EMPTY_FORM });
  restoredDraft = signal(false);

  submitting = signal(false);
  uploadingPhoto = signal(false);
  uploadingDocument = signal(false);
  documentError = signal<string | null>(null);
  customLanguage = signal('');

  // Master data
  countries = signal<SelectOption[]>([]);
  regions = signal<SelectOption[]>([]);
  cities = signal<SelectOption[]>([]);
  universities = signal<SelectOption[]>([]);
  /** Courses offered at the chosen university (admin-linked), else the full catalogue. */
  courseCatalogue = signal<MasterCourse[]>([]);
  courseSuggestions = computed(() => this.courseCatalogue().map((c) => c.name));
  loadingRegions = signal(false);
  loadingCities = signal(false);
  loadingUniversities = signal(false);

  isEdit = computed(() => this.mode() === 'edit');

  /** Pending + an admin note = the student is resubmitting. */
  needsInfoReason = computed(() => {
    const p = this.profile();
    return p && p.verificationStatus === 'pending' && p.lastRejectionReason ? p.lastRejectionReason : null;
  });

  isProspective = computed(() => this.form().graduateStatus === 'prospective');

  yearOptions = computed(() => {
    const level = this.form().studyLevel;
    return level ? YEARS_BY_LEVEL[level] : [];
  });

  languageOptions = computed(() => {
    const chosen = this.form().languages;
    return [...SUGGESTED_LANGUAGES, ...chosen.filter((l) => !SUGGESTED_LANGUAGES.includes(l))];
  });

  introLength = computed(() => this.form().shortIntro.trim().length);

  /** Current validation errors, keyed by field → i18n message key. */
  errors = computed<Partial<Record<FieldKey, string>>>(() => {
    const f = this.form();
    const e: Partial<Record<FieldKey, string>> = {};
    const reg = 'user.studentConnect.registration.errors.';
    if (!f.firstName.trim()) e.firstName = reg + 'firstName';
    if (!f.countryId) e.countryId = reg + 'country';
    if (f.cityManual && f.cityFreeText.trim().length > 150) e.city = reg + 'tooLong';
    if (f.universityManual || !this.universities().length) {
      if (f.universityFreeText.trim().length > 200) e.university = reg + 'tooLong';
    }
    if (!f.course.trim()) e.course = reg + 'course';
    if (!f.studyLevel) e.studyLevel = reg + 'studyLevel';
    if (!f.yearOfStudy && f.graduateStatus !== 'prospective') e.yearOfStudy = reg + 'yearOfStudy';
    if (!f.languages.length) e.languages = reg + 'languages';
    const intro = f.shortIntro.trim().length;
    if (intro < INTRO_MIN) e.shortIntro = reg + 'introShort';
    else if (intro > INTRO_MAX) e.shortIntro = reg + 'introLong';
    if (!this.isEdit() && !f.confirmed) e.confirmed = reg + 'confirm';
    return e;
  });

  stepValid(step: Step): boolean {
    const e = this.errors();
    return !(Object.keys(e) as FieldKey[]).some((k) => FIELD_STEP[k] === step);
  }

  /** The error to show for a field — only once its step has been "revealed". */
  err(field: FieldKey): string | null {
    if (!this.revealed().has(FIELD_STEP[field])) return null;
    return this.errors()[field] ?? null;
  }

  // Display helpers for the review step
  countryName = computed(() => this.labelOf(this.countries(), this.form().countryId));
  locationLabel = computed(() => {
    const f = this.form();
    const city = f.cityManual || !this.cities().length ? f.cityFreeText.trim() : this.labelOf(this.cities(), f.cityId);
    return [city, this.labelOf(this.regions(), f.regionId), this.countryName()].filter(Boolean).join(', ');
  });
  universityLabel = computed(() => {
    const f = this.form();
    return this.usingUniversityList() ? this.labelOf(this.universities(), f.universityId) : f.universityFreeText.trim();
  });
  previousCountryLabel = computed(() => this.labelOf(this.countries(), this.form().previousCountryId));

  usingUniversityList = computed(() => !this.form().universityManual && this.universities().length > 0);
  usingCityList = computed(() => !this.form().cityManual && this.cities().length > 0);

  private draftKey = computed(() => `${DRAFT_PREFIX}${this.authService.currentUser()?.id ?? 'anon'}`);

  constructor() {
    // Autosave the draft (create mode only) — survives refreshes and detours.
    effect(() => {
      const f = this.form();
      if (this.isEdit() || this.stage() !== 'form') return;
      try {
        localStorage.setItem(untracked(() => this.draftKey()), JSON.stringify({ form: f, step: untracked(() => this.maxReached()) }));
      } catch { /* storage unavailable — drafts are a convenience */ }
    });
  }

  ngOnInit(): void {
    this.masterData.getCountries().subscribe({
      next: (list) => this.countries.set(list.map((c: { id: number; name: string }) => ({ value: c.id, label: c.name }))),
      error: () => {},
    });
    this.loadCourses();

    if (this.isEdit()) {
      this.stage.set('form');
      this.maxReached.set(4);
      this.step.set(Math.min(Math.max(this.startStep(), 1), TOTAL_STEPS) as Step);
      const p = this.profile();
      if (p) this.hydrateFromProfile(p);
      return;
    }

    if (this.restoreDraft()) {
      this.stage.set('form');
      return;
    }
    this.prefillFromAccount();
  }

  // ── Stage / step navigation ─────────────────────────────────────────────
  start(): void {
    this.stage.set('form');
    this.scrollTop();
  }

  goToStep(target: Step): void {
    if (target > this.maxReached() && !this.isEdit()) return;
    this.step.set(target);
    this.scrollTop();
  }

  next(): void {
    const current = this.step();
    this.reveal(current);
    if (!this.stepValid(current)) {
      this.focusFirstError();
      return;
    }
    if (current < TOTAL_STEPS) {
      const nextStep = (current + 1) as Step;
      this.step.set(nextStep);
      if (nextStep > this.maxReached()) this.maxReached.set(nextStep);
      this.scrollTop();
    }
  }

  back(): void {
    if (this.step() > 1) {
      this.step.set((this.step() - 1) as Step);
      this.scrollTop();
    } else if (this.isEdit()) {
      this.cancelled.emit();
    } else {
      this.stage.set('intro');
    }
  }

  startOver(): void {
    this.clearDraft();
    this.form.set({ ...EMPTY_FORM });
    this.regions.set([]);
    this.cities.set([]);
    this.universities.set([]);
    this.revealed.set(new Set());
    this.step.set(1);
    this.maxReached.set(1);
    this.restoredDraft.set(false);
    this.prefillFromAccount();
  }

  // ── Field updates ───────────────────────────────────────────────────────
  patch(p: Partial<StudentForm>): void {
    this.form.update((f) => ({ ...f, ...p }));
  }

  onCountryChange(value: number | string | null): void {
    const countryId = value ? Number(value) : null;
    if (countryId === this.form().countryId) return;
    this.patch({ countryId, regionId: null, cityId: null, universityId: null });
    this.regions.set([]);
    this.cities.set([]);
    this.universities.set([]);
    if (countryId) {
      this.loadRegions(countryId);
      this.loadUniversities(countryId);
    }
  }

  onRegionChange(value: number | string | null): void {
    const regionId = value ? Number(value) : null;
    if (regionId === this.form().regionId) return;
    this.patch({ regionId, cityId: null });
    this.cities.set([]);
    if (regionId) this.loadCities(regionId);
  }

  onCityChange(value: number | string | null): void {
    this.patch({ cityId: value ? Number(value) : null });
  }

  setCityManual(manual: boolean): void {
    this.patch({ cityManual: manual, cityId: manual ? null : this.form().cityId });
  }

  onPreviousCountryChange(value: number | string | null): void {
    this.patch({ previousCountryId: value ? Number(value) : null });
  }

  onUniversityChange(value: number | string | null): void {
    const universityId = value ? Number(value) : null;
    this.patch({ universityId });
    this.loadCourses(universityId);
  }

  setUniversityManual(manual: boolean): void {
    this.patch({ universityManual: manual, universityId: manual ? null : this.form().universityId });
    if (manual) this.loadCourses();
  }

  /** Typing a course never blocks anything; an exact catalogue match links it. */
  onCourseInput(value: string): void {
    const match = this.courseCatalogue().find((c) => c.name.toLowerCase() === value.trim().toLowerCase());
    this.patch({ course: value, courseId: match?.id ?? null });
  }

  setGraduateStatus(status: GraduateStatus): void {
    // A prospective student has no year of study yet; the server stores a neutral marker.
    const yearOfStudy = status === 'prospective' ? PLANNING_YEAR
      : this.form().yearOfStudy === PLANNING_YEAR ? '' : this.form().yearOfStudy;
    this.patch({ graduateStatus: status, yearOfStudy });
  }

  setStudyLevel(level: StudyLevel): void {
    if (this.isProspective()) { this.patch({ studyLevel: level }); return; }
    const keepYear = YEARS_BY_LEVEL[level].includes(this.form().yearOfStudy);
    this.patch({ studyLevel: level, yearOfStudy: keepYear ? this.form().yearOfStudy : '' });
  }

  toggleLanguage(lang: string): void {
    const list = this.form().languages;
    if (list.includes(lang)) {
      this.patch({ languages: list.filter((l) => l !== lang) });
    } else if (list.length < MAX_LANGUAGES) {
      this.patch({ languages: [...list, lang] });
    }
  }

  addCustomLanguage(): void {
    const raw = this.customLanguage().trim().replace(/\s+/g, ' ');
    if (!raw) return;
    const name = raw.charAt(0).toUpperCase() + raw.slice(1);
    const list = this.form().languages;
    const exists = list.some((l) => l.toLowerCase() === name.toLowerCase());
    if (!exists && list.length < MAX_LANGUAGES && name.length <= 40) {
      this.patch({ languages: [...list, name] });
    }
    this.customLanguage.set('');
  }

  toggleHelp(item: string): void {
    const list = this.form().areasOfHelp;
    this.patch({ areasOfHelp: list.includes(item) ? list.filter((h) => h !== item) : [...list, item] });
  }

  // ── Uploads ─────────────────────────────────────────────────────────────
  onPhotoSelected(event: Event): void {
    const inputEl = event.target as HTMLInputElement;
    const file = inputEl.files?.[0];
    inputEl.value = '';
    if (!file) return;
    if (!PHOTO_TYPES.includes(file.type)) {
      this.toast.error('user.studentConnect.registration.photoWrongType');
      return;
    }
    this.uploadingPhoto.set(true);
    this.api.postWithFile<{ path: string }>('/upload', { folder: 'student-connect' }, [{ field: 'file', file }]).subscribe({
      next: (res) => { this.patch({ photoUrl: res.path }); this.uploadingPhoto.set(false); },
      // The error interceptor already shows the server's reason.
      error: () => this.uploadingPhoto.set(false),
    });
  }

  removePhoto(): void {
    this.patch({ photoUrl: null });
  }

  onDocumentSelected(event: Event): void {
    const inputEl = event.target as HTMLInputElement;
    const file = inputEl.files?.[0];
    inputEl.value = '';
    if (file) this.uploadDocument(file);
  }

  onDocumentDrop(event: DragEvent): void {
    event.preventDefault();
    const file = event.dataTransfer?.files?.[0];
    if (file) this.uploadDocument(file);
  }

  private uploadDocument(file: File): void {
    this.documentError.set(null);
    if (!DOC_TYPES.includes(file.type)) {
      this.documentError.set('user.studentConnect.registration.verify.wrongType');
      return;
    }
    if (file.size > DOC_MAX_BYTES) {
      this.documentError.set('user.studentConnect.registration.verify.tooLarge');
      return;
    }
    this.uploadingDocument.set(true);
    this.studentConnectService.uploadVerificationDocument(file).subscribe({
      next: (res) => {
        this.patch({ verificationDocument: res.document, verificationDocumentMeta: { name: res.name, mimeType: res.mimeType } });
        this.uploadingDocument.set(false);
      },
      error: () => this.uploadingDocument.set(false),
    });
  }

  removeDocument(): void {
    this.patch({ verificationDocument: null, verificationDocumentMeta: null });
  }

  viewSavedDocument(): void {
    const p = this.profile();
    if (p) this.studentConnectService.openVerificationDocument(p.userId);
  }

  /** In edit mode the document shown may be the already-saved one (no new reference yet). */
  documentIsSaved = computed(() => {
    const f = this.form();
    return this.isEdit() && !!f.verificationDocumentMeta && !f.verificationDocument;
  });

  // ── Submit ──────────────────────────────────────────────────────────────
  submit(): void {
    if (this.submitting()) return;
    for (const s of this.steps) this.reveal(s);
    const firstInvalid = this.steps.find((s) => !this.stepValid(s));
    if (firstInvalid) {
      this.step.set(firstInvalid);
      this.focusFirstError();
      return;
    }

    this.submitting.set(true);
    if (this.isEdit()) {
      this.studentConnectService.updateMyProfile(this.buildUpdatePayload()).subscribe({
        next: (p) => {
          this.submitting.set(false);
          this.toast.success(this.needsInfoReason()
            ? 'user.studentConnect.registration.toastResubmitted'
            : 'user.studentConnect.registration.toastSaved');
          this.saved.emit(p);
        },
        error: () => this.submitting.set(false),
      });
      return;
    }

    this.studentConnectService.registerProfile(this.buildCreatePayload()).subscribe({
      next: () => {
        this.submitting.set(false);
        this.clearDraft();
        this.stage.set('success');
        this.scrollTop();
      },
      error: () => this.submitting.set(false),
    });
  }

  finish(): void {
    this.registered.emit();
  }

  private buildCreatePayload(): RegisterStudentProfilePayload {
    const f = this.form();
    const listCity = this.usingCityList();
    const listUni = this.usingUniversityList();
    return {
      firstName: f.firstName.trim(),
      photoUrl: f.photoUrl ?? undefined,
      countryId: f.countryId!,
      regionId: f.regionId ?? undefined,
      cityId: listCity ? (f.cityId ?? undefined) : undefined,
      cityFreeText: listCity ? undefined : (f.cityFreeText.trim() || undefined),
      universityId: listUni ? (f.universityId ?? undefined) : undefined,
      universityFreeText: listUni ? undefined : (f.universityFreeText.trim() || undefined),
      course: f.course.trim(),
      courseId: f.courseId ?? undefined,
      graduateStatus: f.graduateStatus,
      studyLevel: f.studyLevel!,
      yearOfStudy: f.graduateStatus === 'prospective' ? PLANNING_YEAR : f.yearOfStudy,
      languages: f.languages,
      shortIntro: f.shortIntro.trim(),
      previousCountryId: f.previousCountryId ?? undefined,
      academicBackground: f.academicBackground.trim() || undefined,
      areasOfHelp: f.areasOfHelp,
      verificationDocument: f.verificationDocument ?? undefined,
    };
  }

  private buildUpdatePayload(): UpdateStudentProfilePayload {
    const f = this.form();
    const listCity = this.usingCityList();
    const listUni = this.usingUniversityList();
    const payload: UpdateStudentProfilePayload = {
      firstName: f.firstName.trim(),
      photoUrl: f.photoUrl,
      countryId: f.countryId!,
      regionId: f.regionId,
      cityId: listCity ? f.cityId : null,
      cityFreeText: listCity ? null : (f.cityFreeText.trim() || null),
      universityId: listUni ? f.universityId : null,
      universityFreeText: listUni ? null : (f.universityFreeText.trim() || null),
      course: f.course.trim(),
      courseId: f.courseId,
      graduateStatus: f.graduateStatus,
      studyLevel: f.studyLevel!,
      yearOfStudy: f.graduateStatus === 'prospective' ? PLANNING_YEAR : f.yearOfStudy,
      languages: f.languages,
      shortIntro: f.shortIntro.trim(),
      previousCountryId: f.previousCountryId,
      academicBackground: f.academicBackground.trim(),
      areasOfHelp: f.areasOfHelp,
    };
    // Only touch the document when the student changed it (new upload or removed).
    if (f.verificationDocument) payload.verificationDocument = f.verificationDocument;
    else if (!f.verificationDocumentMeta && this.profile()?.verificationDocument) payload.verificationDocument = null;
    return payload;
  }

  // ── Prefill / hydrate / drafts ──────────────────────────────────────────
  private prefillFromAccount(): void {
    const user = this.authService.currentUser();
    if (!user) return;
    const firstName = (user.displayName ?? '').trim().split(/\s+/)[0] ?? '';
    const isStudent = user.occupationType === 'STUDENT';
    this.patch({
      firstName,
      graduateStatus: isStudent ? 'current_student' : 'prospective',
      yearOfStudy: isStudent ? '' : PLANNING_YEAR,
      course: isStudent ? (user.course ?? '') : '',
      universityFreeText: isStudent ? (user.institution ?? '') : '',
    });
    if (user.countryId) this.onCountryChange(user.countryId);
  }

  private hydrateFromProfile(p: StudentProfile): void {
    this.form.set({
      photoUrl: p.photoUrl ?? null,
      firstName: p.firstName,
      countryId: p.countryId,
      regionId: p.regionId ?? null,
      cityId: p.cityId ?? null,
      cityFreeText: p.cityFreeText ?? '',
      cityManual: !p.cityId && !!p.cityFreeText,
      universityId: p.universityId ?? null,
      universityFreeText: p.universityFreeText ?? '',
      universityManual: !p.universityId && !!p.universityFreeText,
      course: p.course,
      courseId: p.courseId ?? null,
      graduateStatus: p.graduateStatus ?? 'current_student',
      studyLevel: p.studyLevel,
      yearOfStudy: p.yearOfStudy,
      languages: [...p.languages],
      shortIntro: p.shortIntro,
      previousCountryId: p.previousCountryId ?? null,
      academicBackground: p.academicBackground ?? '',
      areasOfHelp: [...p.areasOfHelp],
      verificationDocument: null,
      verificationDocumentMeta: p.verificationDocument ?? null,
      confirmed: true,
    });
    this.loadRegions(p.countryId);
    this.loadUniversities(p.countryId);
    this.loadCourses(p.universityId ?? null);
    if (p.regionId) this.loadCities(p.regionId);
  }

  private restoreDraft(): boolean {
    try {
      const raw = localStorage.getItem(this.draftKey());
      if (!raw) return false;
      const draft = JSON.parse(raw) as { form?: Partial<StudentForm>; step?: number };
      if (!draft.form) return false;
      const form = { ...EMPTY_FORM, ...draft.form };
      this.form.set(form);
      const reached = Math.min(Math.max(Number(draft.step) || 1, 1), TOTAL_STEPS) as Step;
      this.maxReached.set(reached);
      this.step.set(reached);
      if (form.countryId) {
        this.loadRegions(form.countryId);
        this.loadUniversities(form.countryId);
      }
      if (form.universityId) this.loadCourses(form.universityId);
      if (form.regionId) this.loadCities(form.regionId);
      this.restoredDraft.set(true);
      return true;
    } catch {
      return false;
    }
  }

  private clearDraft(): void {
    try { localStorage.removeItem(this.draftKey()); } catch { /* ignore */ }
  }

  // ── Master data loaders ─────────────────────────────────────────────────
  private loadRegions(countryId: number): void {
    this.loadingRegions.set(true);
    this.masterData.getStates(countryId).subscribe({
      next: (list) => {
        this.loadingRegions.set(false);
        if (this.form().countryId !== countryId) return;
        this.regions.set(list.map((s) => ({ value: s.id, label: s.name })));
      },
      error: () => this.loadingRegions.set(false),
    });
  }

  private loadCities(regionId: number): void {
    this.loadingCities.set(true);
    this.masterData.getCities(regionId).subscribe({
      next: (list) => {
        this.loadingCities.set(false);
        if (this.form().regionId !== regionId) return;
        this.cities.set(list.map((c) => ({ value: c.id, label: c.name })));
      },
      error: () => this.loadingCities.set(false),
    });
  }

  /** Full catalogue, or — once a listed university is chosen — the courses admin linked to it. */
  private loadCourses(universityId?: number | null): void {
    this.masterData.getCourses(universityId ? { universityId } : {}).subscribe({
      next: (list) => this.courseCatalogue.set(list),
      error: () => {},
    });
  }

  private loadUniversities(countryId: number): void {
    this.loadingUniversities.set(true);
    this.masterData.getUniversities(countryId).subscribe({
      next: (list) => {
        this.loadingUniversities.set(false);
        if (this.form().countryId !== countryId) return;
        this.universities.set(list.map((u) => ({ value: u.id, label: u.name })));
        // A typed name (prefill / draft) that matches a listed university → select it.
        const f = this.form();
        if (!f.universityId && f.universityFreeText.trim()) {
          const match = list.find((u) => u.name.toLowerCase() === f.universityFreeText.trim().toLowerCase());
          if (match) this.patch({ universityId: match.id, universityManual: false });
          else if (!f.universityManual && list.length) this.patch({ universityManual: true });
        }
      },
      error: () => this.loadingUniversities.set(false),
    });
  }

  // ── Utils ───────────────────────────────────────────────────────────────
  private labelOf(options: SelectOption[], value: number | null): string {
    if (value == null) return '';
    return options.find((o) => o.value === value)?.label ?? '';
  }

  private reveal(step: Step): void {
    this.revealed.update((set) => new Set(set).add(step));
  }

  private focusFirstError(): void {
    setTimeout(() => {
      const el = (this.host.nativeElement as HTMLElement).querySelector('[data-invalid="true"]') as HTMLElement | null;
      if (!el) return;
      el.scrollIntoView({ behavior: 'smooth', block: 'center' });
      const focusable = el.matches('input, textarea, button') ? el : el.querySelector('input, textarea, button') as HTMLElement | null;
      focusable?.focus({ preventScroll: true });
    });
  }

  private scrollTop(): void {
    setTimeout(() => (this.host.nativeElement as HTMLElement).scrollIntoView({ behavior: 'smooth', block: 'start' }));
  }

  stepName(n: number): string {
    return `user.studentConnect.registration.step${n}.name`;
  }

  isImageDoc(meta: StudentVerificationDocument | null): boolean {
    return !!meta && meta.mimeType.startsWith('image/');
  }
}

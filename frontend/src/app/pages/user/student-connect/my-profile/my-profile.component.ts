import { Component, OnInit, computed, inject, output, signal } from '@angular/core';
import { TranslatePipe } from '@ngx-translate/core';
import { StudentConnectService } from '../../../../core/services/student-connect.service';
import { ToastService } from '../../../../core/services/toast.service';
import { StudentProfile, MentoringType } from '../../../../core/models';
import { ImageUrlPipe } from '../../../../shared/pipes/image-url.pipe';
import { ImageErrorHandlerDirective } from '../../../../shared/directives/image-error-handler.directive';
import { StudentRegistrationWizardComponent } from '../registration/registration-wizard.component';

const HELP_OPTIONS = [
  'University Life', 'Accommodation', 'Course Experience', 'Cultural Adjustment',
  'Visa & Admissions', 'Banking', 'Part-time Work', 'Scholarships',
];

export type StudentVerificationState = 'verified' | 'needs_info' | 'in_review';

/** Where the student stands in verification — shared with the module shell's banner. */
export function verificationState(p: StudentProfile): StudentVerificationState {
  if (p.verificationStatus === 'verified') return 'verified';
  return p.lastRejectionReason ? 'needs_info' : 'in_review';
}

/**
 * My Profile tab (STUDENT_CONNECT_SPEC.md §5.4): verification status tracker,
 * a summary of the student's own profile with an Edit flow (the registration
 * wizard in edit mode — the resubmission path when an admin asked for more
 * info), the private verification document, and mentoring settings.
 */
@Component({
  selector: 'app-student-my-profile',
  standalone: true,
  imports: [TranslatePipe, ImageUrlPipe, ImageErrorHandlerDirective, StudentRegistrationWizardComponent],
  templateUrl: './my-profile.component.html',
  styleUrls: ['./my-profile.component.scss'],
})
export class StudentMyProfileComponent implements OnInit {
  private studentConnectService = inject(StudentConnectService);
  private toast = inject(ToastService);

  /** Lets the shell keep its status banner in sync after edits. */
  profileChange = output<StudentProfile>();

  chatEnabled = this.studentConnectService.chatEnabled;
  readonly helpOptions = HELP_OPTIONS;

  profile = signal<StudentProfile | null>(null);
  loading = signal(true);
  savingMentorAvailable = signal(false);

  editing = signal(false);
  editStartStep = signal(1);

  state = computed<StudentVerificationState | null>(() => {
    const p = this.profile();
    return p ? verificationState(p) : null;
  });

  locationLabel = computed(() => {
    const p = this.profile();
    if (!p) return '';
    return [p.cityName ?? p.cityFreeText, p.regionName, p.countryName].filter(Boolean).join(', ');
  });

  ngOnInit(): void {
    this.load();
  }

  private load(): void {
    this.loading.set(true);
    this.studentConnectService.getMyProfile().subscribe({
      next: (p) => { this.setProfile(p); this.loading.set(false); },
      error: () => { this.loading.set(false); },
    });
  }

  private setProfile(p: StudentProfile): void {
    this.profile.set(p);
    this.profileChange.emit(p);
  }

  // ── Edit ──
  startEdit(step = 1): void {
    this.editStartStep.set(step);
    this.editing.set(true);
  }

  onSaved(p: StudentProfile): void {
    this.setProfile(p);
    this.editing.set(false);
  }

  viewDocument(): void {
    const p = this.profile();
    if (p) this.studentConnectService.openVerificationDocument(p.userId);
  }

  // ── Mentoring settings (saved instantly) ──
  toggleMentorAvailable(): void {
    const current = this.profile();
    if (!current || this.savingMentorAvailable()) return;
    const next = !current.mentorAvailable;
    this.savingMentorAvailable.set(true);
    this.studentConnectService.updateMyProfile({ mentorAvailable: next }).subscribe({
      next: (p) => { this.setProfile(p); this.savingMentorAvailable.set(false); },
      error: () => this.savingMentorAvailable.set(false),
    });
  }

  toggleHelp(item: string): void {
    const current = this.profile();
    if (!current) return;
    const list = current.areasOfHelp.includes(item)
      ? current.areasOfHelp.filter((h) => h !== item)
      : [...current.areasOfHelp, item];
    this.profile.set({ ...current, areasOfHelp: list });
    this.studentConnectService.updateMyProfile({ areasOfHelp: list }).subscribe({
      next: (p) => this.setProfile(p),
      error: () => this.profile.set(current),
    });
  }

  selectMentoringType(type: MentoringType): void {
    if (type !== 'free_chat' && !this.chatEnabled()) return;
    const current = this.profile();
    if (!current || current.mentoringType === type) return;
    this.profile.set({ ...current, mentoringType: type });
    this.studentConnectService.updateMyProfile({ mentoringType: type }).subscribe({
      next: (p) => this.setProfile(p),
      error: () => { this.profile.set(current); this.toast.error('user.studentConnect.myProfile.updateFailed'); },
    });
  }

  isImageDoc(mime: string | undefined): boolean {
    return !!mime && mime.startsWith('image/');
  }
}

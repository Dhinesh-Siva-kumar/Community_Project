import { Component, OnInit, computed, inject, output, signal } from '@angular/core';
import { TranslatePipe } from '@ngx-translate/core';
import { StudentConnectService } from '../../../../core/services/student-connect.service';
import { ToastService } from '../../../../core/services/toast.service';
import { StudentProfile, MentoringType, AvailabilityStatus } from '../../../../core/models';
import { ImageUrlPipe } from '../../../../shared/pipes/image-url.pipe';
import { ImageErrorHandlerDirective } from '../../../../shared/directives/image-error-handler.directive';
import { StudentRegistrationWizardComponent } from '../registration/registration-wizard.component';

const AVAILABILITY_OPTIONS: AvailabilityStatus[] = ['available', 'busy', 'unavailable'];

export type StudentVerificationState = 'verified' | 'needs_info' | 'in_review' | 'prospective';

/** Where the student stands in verification — shared with the module shell's banner. */
export function verificationState(p: StudentProfile): StudentVerificationState {
  if (p.verificationStatus === 'verified') return 'verified';
  if (p.graduateStatus === 'prospective') return 'prospective';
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
  readonly guidanceGroups = this.studentConnectService.guidanceAreaGroups;
  readonly availabilityOptions = AVAILABILITY_OPTIONS;

  profile = signal<StudentProfile | null>(null);
  loading = signal(true);
  savingMentor = signal(false);

  // Mentor form draft (used by apply / save settings)
  draftAreas = signal<string[]>([]);
  draftAvailability = signal<AvailabilityStatus>('available');
  draftType = signal<MentoringType>('free_chat');
  draftBio = signal('');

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
    this.syncDraft(p);
    this.profileChange.emit(p);
  }

  private syncDraft(p: StudentProfile): void {
    this.draftAreas.set([...(p.guidanceAreas ?? [])]);
    this.draftAvailability.set(p.availabilityStatus ?? 'available');
    this.draftType.set(p.mentoringType ?? 'free_chat');
    this.draftBio.set(p.mentorBio ?? '');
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

  // ── Student Mentor: apply → admin review → verified ──
  /** May apply: verified student who isn't already a mentor / under review. */
  canApply = computed(() => {
    const p = this.profile();
    return !!p && p.verificationStatus === 'verified' && (p.mentorStatus === 'none' || p.mentorStatus === 'rejected');
  });

  toggleArea(key: string): void {
    this.draftAreas.update((list) => list.includes(key) ? list.filter((k) => k !== key) : [...list, key]);
  }

  selectType(type: MentoringType): void {
    if (type !== 'free_chat' && !this.chatEnabled()) return;
    this.draftType.set(type);
  }

  apply(): void {
    if (this.savingMentor() || this.draftAreas().length === 0) return;
    this.savingMentor.set(true);
    this.studentConnectService.applyForMentor({
      guidanceAreas: this.draftAreas(),
      mentoringType: this.draftType(),
      availabilityStatus: this.draftAvailability(),
      mentorBio: this.draftBio().trim() || undefined,
    }).subscribe({
      next: (p) => { this.setProfile(p); this.savingMentor.set(false); this.toast.success('user.studentConnect.mentor.toastApplied'); },
      error: () => this.savingMentor.set(false),
    });
  }

  saveMentorSettings(): void {
    if (this.savingMentor() || this.draftAreas().length === 0) return;
    this.savingMentor.set(true);
    this.studentConnectService.updateMentorSettings({
      guidanceAreas: this.draftAreas(),
      mentoringType: this.draftType(),
      availabilityStatus: this.draftAvailability(),
      mentorBio: this.draftBio().trim() || null,
    }).subscribe({
      next: (p) => { this.setProfile(p); this.savingMentor.set(false); this.toast.success('user.studentConnect.mentor.toastSaved'); },
      error: () => { this.savingMentor.set(false); this.toast.error('user.studentConnect.myProfile.updateFailed'); },
    });
  }

  /** Pause / resume mentoring. Resuming an approved mentor needs no new review. */
  setMentorActive(active: boolean): void {
    if (this.savingMentor()) return;
    this.savingMentor.set(true);
    this.studentConnectService.updateMentorSettings({ active }).subscribe({
      next: (p) => { this.setProfile(p); this.savingMentor.set(false); },
      error: () => { this.savingMentor.set(false); this.toast.error('user.studentConnect.myProfile.updateFailed'); },
    });
  }

  isImageDoc(mime: string | undefined): boolean {
    return !!mime && mime.startsWith('image/');
  }
}

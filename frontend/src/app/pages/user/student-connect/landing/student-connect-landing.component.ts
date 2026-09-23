import { Component, OnInit, computed, inject, input, output, signal } from '@angular/core';
import { DecimalPipe } from '@angular/common';
import { Router, RouterLink } from '@angular/router';
import { TranslatePipe } from '@ngx-translate/core';
import { StudentConnectService } from '../../../../core/services/student-connect.service';
import { StudentConnectShowcase, StudentDirectoryEntry } from '../../../../core/models';
import { ImageUrlPipe } from '../../../../shared/pipes/image-url.pipe';
import { ImageErrorHandlerDirective } from '../../../../shared/directives/image-error-handler.directive';

/** Below this, headline numbers read as "nobody's here" — show early-adopter copy instead. */
const SOCIAL_PROOF_MIN_STUDENTS = 10;
/** Fewer real profiles than this and the "already here" preview looks empty — hide it. */
const PREVIEW_MIN = 3;

/**
 * Student Connect landing — the conversion surface for anyone who isn't a
 * registered student yet:
 *
 *  - `guest`: signed-out visitors. Aggregate social proof only (the public
 *    showcase endpoint returns counts, never people), CTAs to sign up / in.
 *  - `join`:  signed-in members without a student profile (the registration
 *    wizard's intro). Adds a preview of real students already on the
 *    platform (members-only search) and a single "get started" CTA.
 */
@Component({
  selector: 'app-student-connect-landing',
  standalone: true,
  imports: [DecimalPipe, RouterLink, TranslatePipe, ImageUrlPipe, ImageErrorHandlerDirective],
  templateUrl: './student-connect-landing.component.html',
  styleUrls: ['./student-connect-landing.component.scss'],
})
export class StudentConnectLandingComponent implements OnInit {
  private studentConnectService = inject(StudentConnectService);
  router = inject(Router);

  mode = input<'guest' | 'join'>('join');
  /** join mode: the member pressed "Get started". */
  start = output<void>();

  showcase = signal<StudentConnectShowcase | null>(null);
  preview = signal<StudentDirectoryEntry[]>([]);

  showNumbers = computed(() => (this.showcase()?.students ?? 0) >= SOCIAL_PROOF_MIN_STUDENTS);
  showPreview = computed(() => this.mode() === 'join' && this.preview().length >= PREVIEW_MIN);

  ngOnInit(): void {
    this.studentConnectService.getShowcase().subscribe({
      next: (s) => this.showcase.set(s),
      error: () => {},
    });

    if (this.mode() === 'join') {
      // Verified students first — they're the most convincing proof.
      this.studentConnectService.search({ verifiedOnly: true, limit: 6 }).subscribe({
        next: (res) => {
          if (res.data.length >= PREVIEW_MIN) {
            this.preview.set(res.data);
            return;
          }
          this.studentConnectService.search({ limit: 6 }).subscribe({
            next: (all) => this.preview.set(all.data),
            error: () => {},
          });
        },
        error: () => {},
      });
    }
  }

  onStart(): void {
    this.start.emit();
  }

  initial(p: StudentDirectoryEntry): string {
    return (p.firstName || '?').charAt(0).toUpperCase();
  }
}

import { Component, Input, Output, EventEmitter } from '@angular/core';
import { TranslatePipe } from '@ngx-translate/core';
import { StudentDirectoryEntry } from '../../../../core/models';
import { ImageUrlPipe } from '../../../../shared/pipes/image-url.pipe';
import { ImageErrorHandlerDirective } from '../../../../shared/directives/image-error-handler.directive';

const MAX_HELP_TAGS = 2;
const MAX_LANGUAGES_SHOWN = 3;

/**
 * Student directory card (STUDENT_CONNECT_SPEC.md §5.2). Verification is
 * encoded by shape as well as color — a solid ring + tick for verified, a
 * dashed ring + "Pending" label otherwise — so it never relies on color alone.
 * The whole card is the "view profile" target (keyboard-reachable); save is
 * its own 44px button.
 */
@Component({
  selector: 'app-student-card',
  standalone: true,
  imports: [TranslatePipe, ImageUrlPipe, ImageErrorHandlerDirective],
  templateUrl: './student-card.component.html',
  styleUrls: ['./student-card.component.scss'],
})
export class StudentCardComponent {
  @Input({ required: true }) profile!: StudentDirectoryEntry;

  @Output() viewProfile = new EventEmitter<string>();
  @Output() toggleSave = new EventEmitter<string>();

  get verified(): boolean {
    return this.profile.verificationStatus === 'verified';
  }

  get initial(): string {
    return (this.profile.firstName || '?').charAt(0).toUpperCase();
  }

  get locationLabel(): string {
    const city = this.profile.cityName ?? this.profile.cityFreeText;
    const country = this.profile.countryName;
    return [city, country].filter(Boolean).join(', ');
  }

  get languagesLabel(): string {
    const langs = this.profile.languages;
    const shown = langs.slice(0, MAX_LANGUAGES_SHOWN).join(' · ');
    return langs.length > MAX_LANGUAGES_SHOWN ? `${shown} +${langs.length - MAX_LANGUAGES_SHOWN}` : shown;
  }

  get helpTags(): string[] {
    return this.profile.areasOfHelp.slice(0, MAX_HELP_TAGS);
  }

  get moreHelp(): number {
    return Math.max(0, this.profile.areasOfHelp.length - MAX_HELP_TAGS);
  }

  onView(): void {
    this.viewProfile.emit(this.profile.userId);
  }

  onSave(event: Event): void {
    event.stopPropagation();
    this.toggleSave.emit(this.profile.userId);
  }
}

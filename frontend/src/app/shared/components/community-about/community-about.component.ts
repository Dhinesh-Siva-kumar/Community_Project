import { ChangeDetectionStrategy, Component, input } from '@angular/core';
import { RouterLink } from '@angular/router';
import { TranslatePipe } from '@ngx-translate/core';

import { Community } from '../../../core/models';
import { AnimateOnScrollDirective } from '../../directives/animate-on-scroll.directive';
import { InlineSpinnerComponent } from '../inline-spinner/inline-spinner.component';
import { getCategoryIcon } from '../../utils/category-icons';
import { communityApprovalInfo, communityStatusInfo, communityVisibilityInfo } from '../../utils/community-info';

export interface CommunityAboutStats {
  members: number;
  posts: number;
  help: number;
  emergency: number;
  enquiry: number;
  daysActive: number;
}

/**
 * The community "About" tab: stat cards, information card and (admin only)
 * owner card. Presentational: the parent supplies the community, the counters
 * and the already-translated description/rules/rejection reason.
 */
@Component({
  selector: 'app-community-about',
  standalone: true,
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [RouterLink, TranslatePipe, AnimateOnScrollDirective, InlineSpinnerComponent],
  templateUrl: './community-about.component.html',
  styleUrls: ['./community-about.component.scss'],
})
export class CommunityAboutComponent {
  community = input.required<Community>();
  stats = input.required<CommunityAboutStats>();
  /** Rules in display order (translated when the UI is Tamil). */
  displayRules = input<string[]>([]);
  description = input<string | undefined>();
  rejectionReason = input<string | undefined>();
  isAdmin = input(false);
  isOwner = input(false);
  isReadOnly = input(false);
  isTamil = input(false);
  isTranslatingDescription = input(false);
  isTranslatingRules = input(false);
  showHelp = input(false);
  showEmergency = input(false);
  showEnquire = input(false);

  getCommunityStatus() { return communityStatusInfo(this.community()); }
  getApprovalStatus() { return communityApprovalInfo(this.community()); }
  getVisibilityInfo() { return communityVisibilityInfo(this.community()); }
  categoryIcon(name?: string | null): string { return getCategoryIcon(name); }

  formatDate(dateStr: string): string {
    return new Date(dateStr).toLocaleDateString('en-US', { year: 'numeric', month: 'long', day: 'numeric' });
  }

  getUserInitials(user?: { displayName?: string; userName?: string } | null): string {
    if (!user) return '?';
    return (user.displayName || user.userName || '').charAt(0).toUpperCase() || '?';
  }
}

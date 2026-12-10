import { ChangeDetectionStrategy, Component, inject, input, output } from '@angular/core';
import { TranslatePipe, TranslateService } from '@ngx-translate/core';

import { CommunityMember } from '../../../core/models';
import { RelativeTimeService } from '../../../core/services/relative-time.service';
import { ImageErrorHandlerDirective } from '../../directives/image-error-handler.directive';
import { ProfileLinkDirective } from '../../directives/profile-link.directive';
import { ImageUrlPipe } from '../../pipes/image-url.pipe';

/**
 * The community "Members" tab card: loading skeleton, error/empty states, the
 * member list (creator pinned first by the parent) and "Load more".
 * Presentational: the parent owns loading and pagination state.
 */
@Component({
  selector: 'app-community-members',
  standalone: true,
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [TranslatePipe, ProfileLinkDirective, ImageErrorHandlerDirective, ImageUrlPipe],
  templateUrl: './community-members.component.html',
  styleUrls: ['./community-members.component.scss'],
})
export class CommunityMembersComponent {
  private translate = inject(TranslateService);
  private relativeTime = inject(RelativeTimeService);

  /** All loaded members (used for the empty state). */
  members = input.required<CommunityMember[]>();
  /** Members in display order (creator first). */
  displayMembers = input.required<CommunityMember[]>();
  creatorId = input<string>('');
  loading = input(false);
  error = input(false);
  page = input(1);
  totalPages = input(1);
  loadingMore = input(false);
  /** Parent's minute ticker: reading it re-renders "5m ago" under OnPush. */
  clock = input(0);

  retry = output<void>();
  loadMore = output<void>();

  getTimeAgo(dateStr: string): string {
    this.clock();
    return this.relativeTime.format(dateStr);
  }

  getUserInitials(user?: { displayName?: string; userName?: string } | null): string {
    if (!user) return '?';
    return (user.displayName || user.userName || '').charAt(0).toUpperCase() || '?';
  }

  getUserFullName(user?: { displayName?: string; userName?: string } | null): string {
    if (!user) return this.translate.instant('shared.communityDetail.unknownUser');
    return user.displayName || user.userName || 'Unknown User';
  }

  isCommunityCreator(member: CommunityMember): boolean {
    const creatorId = this.creatorId();
    return !!creatorId && member.user?.id === creatorId;
  }
}

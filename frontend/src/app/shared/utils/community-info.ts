import type { Community } from '../../core/models';

export interface CommunityStatusInfo { label: string; cls: string }
export interface CommunityApprovalInfo { label: string; cls: string; icon: string }
export interface CommunityVisibilityInfo { label: string; icon: string; cls: string }

/** Active/inactive pill shown on an approved community. */
export function communityStatusInfo(c: Community | null | undefined): CommunityStatusInfo {
  if (!c) return { label: 'shared.communityDetail.status.unknown', cls: '' };
  const active = c.is_active ?? c.isActive;
  return active
    ? { label: 'shared.communityDetail.status.active',   cls: 'cd-status-active'   }
    : { label: 'shared.communityDetail.status.inactive', cls: 'cd-status-inactive' };
}

/** Approval state for a community that is not approved yet; null once approved. */
export function communityApprovalInfo(c: Community | null | undefined): CommunityApprovalInfo | null {
  if (!c) return null;
  if (c.status === 'PENDING')    return { label: 'shared.communityDetail.status.pending',   cls: 'cd-status-pending',    icon: 'bi-hourglass-split' };
  if (c.status === 'REJECTED')   return { label: 'shared.communityDetail.status.rejected',  cls: 'cd-status-rejected',   icon: 'bi-x-circle-fill' };
  if (c.status === 'NEEDS_INFO') return { label: 'shared.communityDetail.status.needsInfo', cls: 'cd-status-needs-info', icon: 'bi-question-circle-fill' };
  return null;
}

export function communityVisibilityInfo(c: Community | null | undefined): CommunityVisibilityInfo {
  if (!c) return { label: 'shared.communityDetail.visibilityLabel.default', icon: 'bi-eye', cls: 'cd-vis--default' };
  if (c.is_private) return { label: 'shared.communityDetail.visibilityLabel.private', icon: 'bi-lock-fill', cls: 'cd-vis--private' };
  if (c.is_global)  return { label: 'shared.communityDetail.visibilityLabel.global',  icon: 'bi-globe2',    cls: 'cd-vis--global'  };
  return { label: 'shared.communityDetail.visibilityLabel.default', icon: 'bi-eye', cls: 'cd-vis--default' };
}

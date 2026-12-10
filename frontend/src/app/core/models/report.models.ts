import type { ReportReason } from './student.models';

export type ReportTargetType = 'USER' | 'POST' | 'BUSINESS' | 'JOB' | 'COMMUNITY' | 'EVENT' | 'REEL' | 'REEL_COMMENT' | 'CHAT_MESSAGE' | 'COMMUNITY_CHAT_MESSAGE';
export type ReportStatus = 'PENDING' | 'REVIEWED' | 'DISMISSED';

export interface Report {
  id: string;
  targetType: ReportTargetType;
  targetId: string;
  targetLabel: string | null;
  reason: ReportReason;
  details: string | null;
  status: ReportStatus;
  createdAt: string;
  resolvedAt: string | null;
  resolvedByName: string | null;
  adminNote: string | null;
  reporter: { id: string; displayName: string | null; userName: string | null };
}

/** GET /api/users/blocks — a member the signed-in user has blocked. */
export interface BlockedMember {
  id: string;
  userName: string;
  displayName: string;
  avatar: string | null;
  blockedAt: string;
}

// ---------------------------------------------------------------------------
// Reels — short vertical videos (backend: /api/reels)
// ---------------------------------------------------------------------------

// Kept in sync with NotificationType in backend/src/modules/notifications/notifications.service.ts
export type NotificationType =
  | 'POST_APPROVED' | 'POST_REJECTED' | 'POST_PENDING'
  | 'NEW_COMMENT' | 'NEW_LIKE' | 'COMMUNITY_POST'
  | 'USER_BLOCKED' | 'USER_UNBLOCKED' | 'TRUST_GRANTED'
  | 'EVENT_CREATED' | 'JOB_POSTED'
  | 'COMMUNITY_PENDING' | 'COMMUNITY_APPROVED' | 'COMMUNITY_REJECTED'
  | 'BUSINESS_PENDING' | 'BUSINESS_APPROVED' | 'BUSINESS_REJECTED'
  | 'JOB_PENDING' | 'JOB_APPROVED' | 'JOB_REJECTED' | 'JOB_INTEREST'
  | 'EVENT_PENDING' | 'EVENT_APPROVED' | 'EVENT_REJECTED'
  | 'POST_NEEDS_INFO' | 'COMMUNITY_NEEDS_INFO' | 'BUSINESS_NEEDS_INFO' | 'JOB_NEEDS_INFO' | 'EVENT_NEEDS_INFO'
  // Phase 2: account/moderation transparency
  | 'TRUST_REVOKED' | 'ACCOUNT_DEACTIVATED' | 'PASSWORD_RESET_BY_ADMIN'
  | 'POST_REMOVED' | 'COMMUNITY_REMOVED' | 'BUSINESS_REMOVED' | 'EVENT_REMOVED' | 'JOB_REMOVED'
  // Phase 3: engagement
  | 'COMMUNITY_MEMBER_JOINED'
  // Phase 4
  | 'WELCOME'
  // Student Connect & Mentor
  | 'STUDENT_CONNECTION_REQUEST' | 'STUDENT_CONNECTION_ACCEPTED'
  | 'STUDENT_VERIFICATION_APPROVED' | 'STUDENT_VERIFICATION_REJECTED' | 'STUDENT_CHAT_MESSAGE'
  | 'STUDENT_MENTOR_APPROVED' | 'STUDENT_MENTOR_REJECTED'
  // One-to-one chat
  | 'CHAT_MESSAGE'
  // Community group chat: someone @mentioned you
  | 'COMMUNITY_CHAT_MENTION';

export const ALL_NOTIFICATION_TYPES: NotificationType[] = [
  'POST_APPROVED', 'POST_REJECTED', 'POST_PENDING',
  'NEW_COMMENT', 'NEW_LIKE', 'COMMUNITY_POST',
  'USER_BLOCKED', 'USER_UNBLOCKED', 'TRUST_GRANTED',
  'EVENT_CREATED', 'JOB_POSTED',
  'COMMUNITY_PENDING', 'COMMUNITY_APPROVED', 'COMMUNITY_REJECTED',
  'BUSINESS_PENDING', 'BUSINESS_APPROVED', 'BUSINESS_REJECTED',
  'JOB_PENDING', 'JOB_APPROVED', 'JOB_REJECTED', 'JOB_INTEREST',
  'EVENT_PENDING', 'EVENT_APPROVED', 'EVENT_REJECTED',
  'POST_NEEDS_INFO', 'COMMUNITY_NEEDS_INFO', 'BUSINESS_NEEDS_INFO', 'JOB_NEEDS_INFO', 'EVENT_NEEDS_INFO',
  'TRUST_REVOKED', 'ACCOUNT_DEACTIVATED', 'PASSWORD_RESET_BY_ADMIN',
  'POST_REMOVED', 'COMMUNITY_REMOVED', 'BUSINESS_REMOVED', 'EVENT_REMOVED', 'JOB_REMOVED',
  'COMMUNITY_MEMBER_JOINED', 'WELCOME',
  'STUDENT_CONNECTION_REQUEST', 'STUDENT_CONNECTION_ACCEPTED',
  'STUDENT_VERIFICATION_APPROVED', 'STUDENT_VERIFICATION_REJECTED', 'STUDENT_CHAT_MESSAGE',
  'STUDENT_MENTOR_APPROVED', 'STUDENT_MENTOR_REJECTED',
  'CHAT_MESSAGE', 'COMMUNITY_CHAT_MENTION',
];

export interface NotificationPreferences {
  mutedTypes: NotificationType[];
  emailDigestEnabled: boolean;
}

export interface Notification {
  id: string;
  type: NotificationType;
  message: string;
  isRead: boolean;
  /** Repeat-event aggregation count (likes/comments) — see notifications.service.ts create(). */
  count?: number;
  /**
   * Interpolation values for the `notification.<TYPE>` catalog entry, so the
   * text renders in the reader's language. Absent on rows written before the
   * params column existed — those fall back to the stored English `message`.
   */
  params?: Record<string, unknown>;
  relatedEntityId?: string;
  userId: string;
  createdAt: string;
}

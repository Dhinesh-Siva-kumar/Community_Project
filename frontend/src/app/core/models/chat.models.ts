import type { MemberPreview } from './profile.models';

/** One-to-one chat (generic module, /api/chat). */
export interface ChatConversation {
  id: string;
  contextType: string | null;
  otherUser: { id: string; displayName: string | null; avatar: string | null; online?: boolean; lastActiveAt?: string | null; chatAllowed?: boolean };
  lastMessagePreview: string | null;
  lastMessageAt: string | null;
  unreadCount: number;
  /** Push is silenced for this conversation (this user only). */
  muted?: boolean;
  /** Message-request state: PENDING until the recipient accepts (or replies); DECLINED refuses the sender. */
  requestStatus?: 'PENDING' | 'ACCEPTED' | 'DECLINED';
  /** True when this user sent the request (so it is waiting on the other member). */
  requestedByMe?: boolean;
}

/** `image` is public and re-encoded; `video` and `file` are private, streamed through a short-lived tokenised URL. */
export interface ChatAttachment {
  url: string;
  type: 'image' | 'video' | 'file';
  name: string | null;
  size?: number | null;
  mime?: string | null;
  /** Preview frame of a video as a data URI (only when the server could extract one). */
  thumbnail?: string | null;
}

export interface ChatMessage {
  id: string;
  conversationId: string;
  senderId: string;
  text: string;
  createdAt: string;
  deliveredAt: string | null;
  readAt: string | null;
  editedAt?: string | null;
  deletedAt?: string | null;
  clientId?: string | null;
  attachment?: ChatAttachment | null;
  /** A reel sent from its Share menu. `available` is false once it is no longer public. */
  sharedReel?: SharedReelCard | null;
  /** Set when this message was created by forwarding another one; no sender/conversation attribution is exposed. */
  forwardedFrom?: { id: string } | null;
}

export interface SharedReelCard {
  id: string;
  available: boolean;
  caption?: string | null;
  coverUrl?: string | null;
  durationMs?: number | null;
  aspectRatio?: number | null;
  user?: { id: string; userName: string | null; displayName: string | null; avatar: string | null };
}

/** One message of a community's group chat (`/api/community-chat`). */
export interface CommunityChatMessage {
  id: string;
  communityId: string;
  senderId: string;
  sender: { id: string; displayName: string | null; avatar: string | null };
  text: string;
  createdAt: string;
  replyToId?: string | null;
  /** Snippet of the message this one answers (blank text once that message was deleted). */
  replyTo?: { id: string; senderId: string; senderName: string | null; text: string; attachmentType: string | null; deleted: boolean } | null;
  mentionIds: string[];
  /** The @mentioned members with their names, for highlighting. */
  mentions?: Array<{ id: string; displayName: string | null }>;
  attachment?: ChatAttachment | null;
  sharedReel?: SharedReelCard | null;
  editedAt?: string | null;
  deletedAt?: string | null;
  /** Removed by the community owner/an admin rather than the sender. */
  deletedByModerator?: boolean;
  /** How many other members have read up to this message (only filled for the viewer's own messages). */
  seenCount: number;
  clientId?: string | null;
}

/** GET /community-chat/communities/:id/state: drives the Chat tab. */
export interface CommunityChatState {
  available: boolean;
  reason: 'NOT_AVAILABLE' | 'NOT_MEMBER' | 'BANNED' | 'DISABLED' | null;
  chatEnabled: boolean;
  isModerator: boolean;
  muted: boolean;
  unread: number;
  mentions: number;
}

export interface CommunityChatMentionable { id: string; displayName: string | null; userName: string; avatar: string | null }
export interface CommunityChatSeen { id: string; displayName: string | null; avatar: string | null; seenAt: string }

/** One row of GET /users/members/suggestions. */
export interface MemberSuggestion extends Pick<MemberPreview, 'id' | 'displayName' | 'userName' | 'avatar' | 'occupation'> {
  sharedCommunities: number;
  online: boolean;
}

/** Admin moderation view of a Student Connect conversation. */
export interface StudentChatMessage {
  id: string;
  threadId: string;
  senderUserId: string;
  text: string;
  createdAt: string;
  readAt?: string | null;
}

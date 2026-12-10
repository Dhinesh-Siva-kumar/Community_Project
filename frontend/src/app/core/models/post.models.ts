import type { Community } from './community.models';
import type { User } from './user.models';

export type PostType = 'GENERAL' | 'HELP' | 'EMERGENCY' | 'ENQUIRY';
export type PostStatus = 'PENDING' | 'APPROVED' | 'REJECTED' | 'NEEDS_INFO';

export interface Post {
  id: string;
  content: string;
  images: string[];
  /** Mutually exclusive with `images` — a post carries one or the other. */
  video?: string | null;
  type: PostType;
  status: PostStatus;
  rejectionReason?: string | null;
  communityId: string;
  userId: string;
  community?: Community;
  user?: User;
  comments?: Comment[];
  likes?: Like[];
  _count?: {
    comments: number;
    likes: number;
  };
  isLiked?: boolean;
  isSaved?: boolean;
  createdAt: string;
  updatedAt: string;
}

export interface Comment {
  id: string;
  content: string;
  postId: string;
  userId: string;
  user?: User;
  createdAt: string;
  updatedAt: string;
}

export interface Like {
  id: string;
  postId: string;
  userId: string;
  user?: User;
  createdAt: string;
}

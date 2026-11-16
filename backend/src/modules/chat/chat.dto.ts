import { z } from 'zod';

// 'direct' = member-to-member chat started from a profile; the others come from a feature.
export const CHAT_CONTEXT_TYPES = ['direct', 'student_connect'] as const;

export const StartConversationDto = z.object({
  otherUserId: z.string().uuid(),
  contextType: z.enum(CHAT_CONTEXT_TYPES).default('direct'),
});

// Text may be empty when an attachment is present; the service enforces "one or the other".
export const SendMessageDto = z.object({
  text: z.string().trim().max(2000).default(''),
  attachment: z.object({
    url: z.string().startsWith('/uploads/').max(500),
    name: z.string().trim().max(200).optional(),
    type: z.enum(['image']).default('image'),
  }).optional(),
  // A reel sent from its Share menu. The card is built from the reel itself on read.
  reelId: z.string().uuid().optional(),
});

export const EditMessageDto = z.object({
  text: z.string().trim().min(1).max(2000),
});
export const MessageIdDto = z.string().uuid();

export const ListMessagesQueryDto = z.object({
  before: z.string().datetime({ offset: true }).optional(),
  limit: z.coerce.number().int().min(1).max(100).default(30),
});

export const ListConversationsQueryDto = z.object({
  before: z.string().datetime({ offset: true }).optional(),
  limit: z.coerce.number().int().min(1).max(100).default(30),
});

export const RegisterDeviceDto = z.object({
  token: z.string().trim().min(10).max(512),
  platform: z.enum(['android', 'ios']),
});

export const UnregisterDeviceDto = z.object({
  token: z.string().trim().min(10).max(512),
});

export const ConversationIdDto = z.string().uuid();

export type SendMessageDtoType = z.infer<typeof SendMessageDto>;
export type StartConversationDtoType = z.infer<typeof StartConversationDto>;
export type ListConversationsQueryDtoType = z.infer<typeof ListConversationsQueryDto>;
export type ListMessagesQueryDtoType = z.infer<typeof ListMessagesQueryDto>;
export type RegisterDeviceDtoType = z.infer<typeof RegisterDeviceDto>;

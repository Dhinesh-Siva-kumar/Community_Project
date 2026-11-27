import { z } from 'zod';

// 'direct' = member-to-member chat started from a profile; the others come from a feature.
export const CHAT_CONTEXT_TYPES = ['direct', 'student_connect'] as const;

// Postgres uuids are lowercase and the pair CHECK compares them as uuids; normalise so
// uppercase input can't break the ordering or slip past the self-chat guard.
const uuid = (): z.ZodType<string> => z.string().uuid().transform((s) => s.toLowerCase());

export const StartConversationDto = z.object({
  otherUserId: uuid(),
  contextType: z.enum(CHAT_CONTEXT_TYPES).default('direct'),
});

// Text may be empty when an attachment is present; the service enforces "one or the other".
export const SendMessageDto = z.object({
  text: z.string().trim().max(2000).default(''),
  // Photos reference a public /uploads path; videos and documents reference a private `chat-private/<file>`
  // returned by POST /chat/uploads (the service re-checks ownership and rebuilds size/mime from that upload).
  // `type` defaults to 'image' so older clients that omit it keep working.
  attachment: z.preprocess(
    (v) => (v && typeof v === 'object' && !('type' in v) ? { ...(v as object), type: 'image' } : v),
    z.discriminatedUnion('type', [
      z.object({
        type: z.literal('image'),
        url: z.string().startsWith('/uploads/').max(500),
        name: z.string().trim().max(200).optional(),
      }),
      z.object({
        type: z.enum(['video', 'file']),
        url: z.string().startsWith('chat-private/').max(200),
        name: z.string().trim().max(200).optional(),
      }),
    ]),
  ).optional(),
  // A reel sent from its Share menu. The card is built from the reel itself on read.
  reelId: uuid().optional(),
  // Client-generated key making a retried send idempotent.
  clientId: z.string().trim().min(8).max(64).optional(),
});

export const EditMessageDto = z.object({
  text: z.string().trim().min(1).max(2000),
});
export const MessageIdDto = uuid();

export const ListMessagesQueryDto = z.object({
  before: z.string().datetime({ offset: true }).optional(),
  // Preferred cursors: a message id, compared as (created_at, id) so equal timestamps are never skipped.
  // `beforeId` pages older; `afterId` returns messages newer than it (oldest first) for resync after a reconnect.
  beforeId: uuid().optional(),
  afterId: uuid().optional(),
  limit: z.coerce.number().int().min(1).max(100).default(30),
});

export const ListConversationsQueryDto = z.object({
  // 'inbox' = accepted chats + requests I sent; 'requests' = incoming pending requests.
  box: z.enum(['inbox', 'requests']).default('inbox'),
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

export const ConversationIdDto = uuid();

export const MuteConversationDto = z.object({ muted: z.boolean() });

// Forwarding to several conversations at once (e.g. a multi-select picker); capped like a share-sheet, not a broadcast.
export const ForwardMessageDto = z.object({
  conversationIds: z.array(uuid()).min(1).max(5),
  clientId: z.string().trim().min(8).max(64).optional(),
});

export type SendMessageDtoType = z.infer<typeof SendMessageDto>;
export type ForwardMessageDtoType = z.infer<typeof ForwardMessageDto>;
export type StartConversationDtoType = z.infer<typeof StartConversationDto>;
export type ListConversationsQueryDtoType = z.infer<typeof ListConversationsQueryDto>;
export type ListMessagesQueryDtoType = z.infer<typeof ListMessagesQueryDto>;
export type RegisterDeviceDtoType = z.infer<typeof RegisterDeviceDto>;

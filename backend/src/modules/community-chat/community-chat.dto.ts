import { z } from 'zod';
import { SendMessageDto } from '../chat/chat.dto';

// Postgres uuids are lowercase; normalise so uppercase input can't slip past equality checks.
const uuid = (): z.ZodType<string> => z.string().uuid().transform((s) => s.toLowerCase());

export const CommunityIdDto = uuid();
export const MessageIdDto = uuid();

/** Same text/attachment/reel/clientId rules as a 1:1 message, plus a reply target and @mentions. */
export const SendCommunityMessageDto = SendMessageDto.extend({
  replyToId: uuid().optional(),
  mentionIds: z.array(uuid()).max(20).default([]),
});

export const EditCommunityMessageDto = z.object({
  text: z.string().trim().min(1).max(2000),
  mentionIds: z.array(uuid()).max(20).default([]),
});

export const ListCommunityMessagesQueryDto = z.object({
  beforeId: uuid().optional(),
  afterId: uuid().optional(),
  limit: z.coerce.number().int().min(1).max(100).default(30),
});

export const MuteDto = z.object({ muted: z.boolean() });
export const ChatSettingsDto = z.object({ chatEnabled: z.boolean() });

export const MentionableQueryDto = z.object({
  q: z.string().trim().max(50).default(''),
  limit: z.coerce.number().int().min(1).max(20).default(8),
});

export const SeenQueryDto = z.object({
  limit: z.coerce.number().int().min(1).max(100).default(50),
});

export type SendCommunityMessageDtoType = z.infer<typeof SendCommunityMessageDto>;
export type ListCommunityMessagesQueryDtoType = z.infer<typeof ListCommunityMessagesQueryDto>;

import { Request, Response, NextFunction } from 'express';
import * as chatService from './chat.service';
import { AppError } from '../../middleware/errorHandler';
import { recordUpload } from '../../services/upload-ownership.service';
import {
  CHAT_MIME_RULES,
  CHAT_PRIVATE_PREFIX,
  CHAT_MEDIA_TOKEN_TTL_SECONDS,
  chatRef,
  chatMaxBytes,
  deleteChatFile,
  generateVideoThumbnail,
  verifyChatFileContent,
  verifyChatMediaToken,
} from '../../services/chat-storage.service';
import { storage } from '../../services/storage';
import { env } from '../../config/env';
import {
  StartConversationDto,
  SendMessageDto,
  EditMessageDto,
  MessageIdDto,
  ListMessagesQueryDto,
  ListConversationsQueryDto,
  RegisterDeviceDto,
  UnregisterDeviceDto,
  ConversationIdDto,
  MuteConversationDto,
  ForwardMessageDto,
} from './chat.dto';

/** Multipart file names arrive latin1-decoded, so a Tamil/accented name would be garbled; re-read the bytes as UTF-8. */
function decodeUploadName(name: string): string {
  const utf8 = Buffer.from(name, 'latin1').toString('utf8');
  return utf8.includes('�') ? name : utf8;
}

const convId = (req: Request): string => ConversationIdDto.parse(req.params['id']);

/** Always answers, even with chat switched off: this is how the clients learn whether to show chat at all. */
export function getConfig(_req: Request, res: Response): void {
  res.json({ enabled: env.CHAT_ENABLED });
}

export async function listConversations(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    res.json(await chatService.listConversations(req.user!.sub, ListConversationsQueryDto.parse(req.query)));
  } catch (err) { next(err); }
}

export async function startConversation(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const body = StartConversationDto.parse(req.body);
    res.json(await chatService.getOrCreateConversation(req.user!.sub, body.otherUserId, body.contextType));
  } catch (err) { next(err); }
}

export async function getConversation(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    res.json(await chatService.getConversation(req.user!.sub, convId(req)));
  } catch (err) { next(err); }
}

export async function listMessages(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const query = ListMessagesQueryDto.parse(req.query);
    res.json(await chatService.listMessages(req.user!.sub, convId(req), query));
  } catch (err) { next(err); }
}

export async function sendMessage(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const body = SendMessageDto.parse(req.body);
    res.status(201).json(await chatService.sendMessage(req.user!.sub, convId(req), body.text, body.attachment, body.reelId, body.clientId));
  } catch (err) { next(err); }
}

export async function forwardMessage(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const messageId = MessageIdDto.parse(req.params['id']);
    const body = ForwardMessageDto.parse(req.body);
    res.json(await chatService.forwardMessage(req.user!.sub, messageId, body.conversationIds, body.clientId));
  } catch (err) { next(err); }
}

export async function editMessage(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const body = EditMessageDto.parse(req.body);
    const messageId = MessageIdDto.parse(req.params['messageId']);
    res.json(await chatService.editMessage(req.user!.sub, convId(req), messageId, body.text));
  } catch (err) { next(err); }
}

export async function deleteMessage(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const messageId = MessageIdDto.parse(req.params['messageId']);
    res.json(await chatService.deleteMessage(req.user!.sub, convId(req), messageId));
  } catch (err) { next(err); }
}

export async function markRead(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    res.json(await chatService.markRead(req.user!.sub, convId(req)));
  } catch (err) { next(err); }
}

export async function getUnreadCount(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    res.json(await chatService.getUnreadCount(req.user!.sub));
  } catch (err) { next(err); }
}

export async function registerDevice(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    res.json(await chatService.registerDevice(req.user!.sub, RegisterDeviceDto.parse(req.body)));
  } catch (err) { next(err); }
}

export async function unregisterDevice(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const body = UnregisterDeviceDto.parse(req.body);
    res.json(await chatService.unregisterDevice(req.user!.sub, body.token));
  } catch (err) { next(err); }
}

export async function setMuted(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    res.json(await chatService.setMuted(req.user!.sub, convId(req), MuteConversationDto.parse(req.body).muted));
  } catch (err) { next(err); }
}

export async function acceptRequest(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    res.json(await chatService.acceptRequest(req.user!.sub, convId(req)));
  } catch (err) { next(err); }
}

export async function declineRequest(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    res.json(await chatService.declineRequest(req.user!.sub, convId(req)));
  } catch (err) { next(err); }
}

export async function blockFromChat(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    res.json(await chatService.blockFromChat(req.user!.sub, convId(req)));
  } catch (err) { next(err); }
}

export async function unblockFromChat(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    res.json(await chatService.unblockFromChat(req.user!.sub, convId(req)));
  } catch (err) { next(err); }
}

export async function hideConversation(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    res.json(await chatService.hideConversation(req.user!.sub, convId(req)));
  } catch (err) { next(err); }
}

/**
 * POST /chat/uploads — a video or document for a chat message. Multer has already streamed it to the
 * private chat directory; here we enforce the per-kind size cap and check the real bytes.
 */
export async function uploadAttachment(req: Request, res: Response, next: NextFunction): Promise<void> {
  const file = req.file;
  try {
    if (!file) throw new AppError(400, 'No file uploaded', 'UPLOAD_NO_FILE');
    const rule = CHAT_MIME_RULES[file.mimetype];
    if (!rule) throw new AppError(400, 'File type not allowed', 'UPLOAD_INVALID_TYPE');
    if (file.size > chatMaxBytes(rule.kind)) {
      throw new AppError(413, 'File is too large', 'UPLOAD_TOO_LARGE');
    }
    if (!(await verifyChatFileContent(file.path, file.mimetype))) {
      throw new AppError(400, 'File content does not match its type', 'UPLOAD_INVALID_TYPE');
    }
    if (rule.kind === 'video') await generateVideoThumbnail(file.filename);
    await storage.commitFile(chatRef(file.filename));
    const ref = `${CHAT_PRIVATE_PREFIX}${file.filename}`;
    await recordUpload(ref, req.user!.sub);
    res.status(201).json({
      url: ref,
      type: rule.kind,
      name: decodeUploadName(file.originalname).slice(0, 200),
      size: file.size,
      mime: file.mimetype,
    });
  } catch (err) {
    if (file?.path) deleteChatFile(`${CHAT_PRIVATE_PREFIX}${file.filename}`);
    next(err);
  }
}

/** GET /chat/messages/:messageId/attachment — a fresh link for an attachment (the 6 h token in the message may have expired). */
export async function refreshAttachmentUrl(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    res.json(await chatService.refreshAttachmentUrl(req.user!.sub, MessageIdDto.parse(req.params['messageId'])));
  } catch (err) { next(err); }
}

/** GET /chat/attachments/:messageId?token= — token-gated (a <video>/<a> cannot send a Bearer header). */
export async function streamAttachment(req: Request, res: Response): Promise<void> {
  const notFound = (): void => { res.status(404).json({ message: 'Not found' }); };
  try {
    const messageId = MessageIdDto.parse(req.params['messageId']);
    if (!verifyChatMediaToken(req.query['token'], messageId)) return notFound();
    const att = await chatService.getAttachmentFile(messageId);
    if (!att) return notFound();
    const inline = att.kind === 'video' || att.mime === 'application/pdf';
    // RFC 5987 filename*, with a plain-ASCII fallback.
    const ascii = att.name.replace(/[^\x20-\x7e]/g, '_').replace(/["\\]/g, '_');
    await storage.send(res, chatRef(att.file), {
      contentType: att.mime,
      contentDisposition: `${inline ? 'inline' : 'attachment'}; filename="${ascii}"; filename*=UTF-8''${encodeURIComponent(att.name)}`,
      cacheControl: 'private, max-age=300',
      headers: {
        'X-Content-Type-Options': 'nosniff',
        'Content-Security-Policy': "default-src 'none'; media-src 'self'; style-src 'unsafe-inline'; sandbox",
      },
      expiresInSeconds: CHAT_MEDIA_TOKEN_TTL_SECONDS,
    });
  } catch {
    if (!res.headersSent) notFound();
  }
}

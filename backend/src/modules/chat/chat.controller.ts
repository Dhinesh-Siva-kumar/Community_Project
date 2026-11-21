import { Request, Response, NextFunction } from 'express';
import * as chatService from './chat.service';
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
} from './chat.dto';

const convId = (req: Request): string => ConversationIdDto.parse(req.params['id']);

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

import { Request, Response, NextFunction } from 'express';
import { z } from 'zod';
import * as service from './community-chat.service';
import {
  CommunityIdDto, MessageIdDto, SendCommunityMessageDto, EditCommunityMessageDto, ListCommunityMessagesQueryDto,
  MuteDto, ChatSettingsDto, MentionableQueryDto, SeenQueryDto,
} from './community-chat.dto';

const actor = (req: Request): service.Actor => ({ id: req.user!.sub, role: req.user!.role });
const communityId = (req: Request): string => CommunityIdDto.parse(req.params['id']);
const UserIdDto = z.string().uuid().transform((s) => s.toLowerCase());

export async function getState(req: Request, res: Response, next: NextFunction): Promise<void> {
  try { res.json(await service.getRoomState(actor(req), communityId(req))); } catch (err) { next(err); }
}

export async function listMessages(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    res.json(await service.listMessages(actor(req), communityId(req), ListCommunityMessagesQueryDto.parse(req.query)));
  } catch (err) { next(err); }
}

export async function sendMessage(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    res.status(201).json(await service.sendMessage(actor(req), communityId(req), SendCommunityMessageDto.parse(req.body)));
  } catch (err) { next(err); }
}

export async function editMessage(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const body = EditCommunityMessageDto.parse(req.body);
    res.json(await service.editMessage(actor(req), communityId(req), MessageIdDto.parse(req.params['messageId']), body.text, body.mentionIds));
  } catch (err) { next(err); }
}

export async function deleteMessage(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    res.json(await service.deleteMessage(actor(req), communityId(req), MessageIdDto.parse(req.params['messageId'])));
  } catch (err) { next(err); }
}

export async function markRead(req: Request, res: Response, next: NextFunction): Promise<void> {
  try { res.json(await service.markRead(actor(req), communityId(req))); } catch (err) { next(err); }
}

export async function seenBy(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const { limit } = SeenQueryDto.parse(req.query);
    res.json(await service.seenBy(actor(req), communityId(req), MessageIdDto.parse(req.params['messageId']), limit));
  } catch (err) { next(err); }
}

export async function getUnreadCount(req: Request, res: Response, next: NextFunction): Promise<void> {
  try { res.json(await service.getUnreadCount(req.user!.sub)); } catch (err) { next(err); }
}

export async function setMuted(req: Request, res: Response, next: NextFunction): Promise<void> {
  try { res.json(await service.setMuted(actor(req), communityId(req), MuteDto.parse(req.body).muted)); } catch (err) { next(err); }
}

export async function setSettings(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    res.json(await service.setChatEnabled(actor(req), communityId(req), ChatSettingsDto.parse(req.body).chatEnabled));
  } catch (err) { next(err); }
}

export async function banMember(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    res.json(await service.banMember(actor(req), communityId(req), UserIdDto.parse(req.params['userId'])));
  } catch (err) { next(err); }
}

export async function unbanMember(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    res.json(await service.unbanMember(actor(req), communityId(req), UserIdDto.parse(req.params['userId'])));
  } catch (err) { next(err); }
}

export async function mentionable(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const q = MentionableQueryDto.parse(req.query);
    res.json(await service.mentionable(actor(req), communityId(req), q.q, q.limit));
  } catch (err) { next(err); }
}

export async function refreshAttachmentUrl(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    res.json(await service.refreshAttachmentUrl(actor(req), MessageIdDto.parse(req.params['messageId'])));
  } catch (err) { next(err); }
}

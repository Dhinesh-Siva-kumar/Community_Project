import { Router } from 'express';
import { authenticate } from '../../middleware/authenticate';
import { chatMessageLimiter } from '../../middleware/rateLimiter';
import * as ctrl from './community-chat.controller';

// Photos use POST /api/upload (folder `chat`); videos/documents use POST /api/chat/uploads and are streamed by
// GET /api/chat/attachments/:messageId?token= (message ids are uuids, so that route serves both chat kinds).
const router = Router();
router.use(authenticate);

router.get('/unread-count', ctrl.getUnreadCount);
router.get('/messages/:messageId/attachment', ctrl.refreshAttachmentUrl);

router.get('/communities/:id/state', ctrl.getState);
router.get('/communities/:id/messages', ctrl.listMessages);
router.post('/communities/:id/messages', chatMessageLimiter, ctrl.sendMessage);
router.patch('/communities/:id/messages/:messageId', chatMessageLimiter, ctrl.editMessage);
router.delete('/communities/:id/messages/:messageId', ctrl.deleteMessage);
router.get('/communities/:id/messages/:messageId/seen', ctrl.seenBy);
router.post('/communities/:id/read', ctrl.markRead);
router.put('/communities/:id/mute', ctrl.setMuted);
router.put('/communities/:id/settings', ctrl.setSettings);
router.get('/communities/:id/mentionable', ctrl.mentionable);
router.post('/communities/:id/members/:userId/chat-ban', ctrl.banMember);
router.delete('/communities/:id/members/:userId/chat-ban', ctrl.unbanMember);

export default router;

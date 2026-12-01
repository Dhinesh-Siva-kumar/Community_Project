import { Router, Request, Response, NextFunction } from 'express';
import { env } from '../../config/env';
import { AppError } from '../../middleware/errorHandler';
import { authenticate } from '../../middleware/authenticate';
import { uploadChatAttachment } from '../../config/multer';
import { chatMessageLimiter, chatStartLimiter, uploadLimiter } from '../../middleware/rateLimiter';
import * as ctrl from './chat.controller';

const router = Router();

// Always answers, even with chat off: this is how the clients learn whether to show chat at all.
router.get('/config', ctrl.getConfig);

// Feature flag. With CHAT_ENABLED unset the whole module is indistinguishable from one that does not exist.
router.use((_req: Request, _res: Response, next: NextFunction) => {
  if (env.CHAT_ENABLED) return next();
  next(new AppError(404, 'Not found', 'CHAT_DISABLED'));
});

// Token-gated stream for private videos/documents: <video>/<a> can't send a Bearer header, so it sits before authenticate.
router.get('/attachments/:messageId', ctrl.streamAttachment);

router.use(authenticate);

router.get('/messages/:messageId/attachment', ctrl.refreshAttachmentUrl);
router.post('/uploads', uploadLimiter, uploadChatAttachment.single('file'), ctrl.uploadAttachment);

router.post('/messages/:id/forward', chatMessageLimiter, ctrl.forwardMessage);

router.get('/conversations', ctrl.listConversations);
router.post('/conversations', chatStartLimiter, ctrl.startConversation);
router.get('/conversations/:id', ctrl.getConversation);
router.get('/conversations/:id/messages', ctrl.listMessages);
router.post('/conversations/:id/messages', chatMessageLimiter, ctrl.sendMessage);
router.patch('/conversations/:id/messages/:messageId', chatMessageLimiter, ctrl.editMessage);
router.delete('/conversations/:id/messages/:messageId', ctrl.deleteMessage);
router.post('/conversations/:id/read', ctrl.markRead);
router.put('/conversations/:id/mute', ctrl.setMuted);
router.post('/conversations/:id/accept', ctrl.acceptRequest);
router.post('/conversations/:id/decline', ctrl.declineRequest);
router.post('/conversations/:id/block', ctrl.blockFromChat);
router.delete('/conversations/:id/block', ctrl.unblockFromChat);
router.delete('/conversations/:id', ctrl.hideConversation);
router.get('/unread-count', ctrl.getUnreadCount);

router.post('/devices', ctrl.registerDevice);
router.delete('/devices', ctrl.unregisterDevice);

export default router;

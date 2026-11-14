import { Router, Request, Response, NextFunction } from 'express';
import { env } from '../../config/env';
import { AppError } from '../../middleware/errorHandler';
import { authenticate } from '../../middleware/authenticate';
import { optionalAuthenticate } from '../../middleware/optionalAuthenticate';
import { authorize } from '../../middleware/authorize';
import {
  reelCommentLimiter,
  reelEngagementLimiter,
  reelUploadLimiter,
  reelViewLimiter,
} from '../../middleware/rateLimiter';
import { uploadReelSource, uploadReelTrack } from '../../config/multer';
import * as ctrl from './reels.controller';
import * as tracks from './reels.tracks';

const router = Router();
const admin = [authenticate, authorize('ADMIN', 'SUPER_ADMIN')];

// Always answers, even with the feature off: this is how the clients learn
// whether to show Reels at all (same idea as GET /api/student-connect/config).
router.get('/config', ctrl.getConfig);

// Feature flag. With REELS_ENABLED unset the whole module is indistinguishable
// from one that does not exist.
router.use((_req: Request, _res: Response, next: NextFunction) => {
  if (env.REELS_ENABLED) return next();
  next(new AppError(404, 'Not found', 'REELS_DISABLED'));
});

// ── Fixed paths — must stay above '/:id', or it swallows them ───────────────
router.get('/categories', optionalAuthenticate, ctrl.listCategories);
router.get('/feed', optionalAuthenticate, ctrl.feed);
router.get('/explore', optionalAuthenticate, ctrl.explore);
router.get('/search', optionalAuthenticate, ctrl.search);
router.get('/tracks', authenticate, tracks.list);
router.post('/tracks', ...admin, uploadReelTrack.single('audio'), tracks.create);
router.patch('/tracks/:trackId', ...admin, tracks.update);
router.delete('/tracks/:trackId', ...admin, tracks.remove);
router.get('/me', authenticate, ctrl.findMine);
router.get('/me/saved', authenticate, ctrl.findSaved);

// Order matters: auth → rate limit → quota/availability → only then parse the file.
router.post(
  '/uploads',
  authenticate,
  reelUploadLimiter,
  ctrl.assertCanUpload,
  uploadReelSource.single('video'),
  ctrl.upload,
);

// Admin
router.get('/admin', ...admin, ctrl.adminList);
router.get('/admin/stats', ...admin, ctrl.adminStats);
router.get('/pending', ...admin, ctrl.findPending);
router.get('/pending-count', ...admin, ctrl.getPendingCount);
router.post('/categories', ...admin, ctrl.createCategory);
router.put('/categories/:categoryId', ...admin, ctrl.updateCategory);

router.delete('/comments/:commentId', authenticate, ctrl.deleteComment);

// ── Per-reel ────────────────────────────────────────────────────────────────
router.get('/:id', optionalAuthenticate, ctrl.findOne);
router.patch('/:id', authenticate, reelEngagementLimiter, ctrl.update);
router.delete('/:id', authenticate, ctrl.remove);
router.post('/:id/publish', authenticate, reelEngagementLimiter, ctrl.publish);
router.post('/:id/retry', authenticate, reelUploadLimiter, ctrl.retry);

// Signed-token access to media that is not in the public folder.
router.get('/:id/media', ctrl.streamVideo);
router.get('/:id/cover', ctrl.streamCover);

router.post('/:id/like', authenticate, reelEngagementLimiter, ctrl.like);
router.delete('/:id/like', authenticate, reelEngagementLimiter, ctrl.unlike);
router.post('/:id/save', authenticate, reelEngagementLimiter, ctrl.save);
router.delete('/:id/save', authenticate, reelEngagementLimiter, ctrl.unsave);
router.get('/:id/comments', optionalAuthenticate, ctrl.getComments);
router.post('/:id/comments', authenticate, reelCommentLimiter, ctrl.addComment);
router.post('/:id/view', optionalAuthenticate, reelViewLimiter, ctrl.recordView);
router.post('/:id/share', optionalAuthenticate, reelEngagementLimiter, ctrl.recordShare);

router.put('/:id/approve', ...admin, ctrl.approve);
router.put('/:id/reject', ...admin, ctrl.reject);
router.put('/:id/hide', ...admin, ctrl.hide);
router.put('/:id/unhide', ...admin, ctrl.unhide);
router.put('/:id/feature', ...admin, ctrl.setFeatured);

export default router;

import { Router } from 'express';
import * as ctrl from './share.controller';

const router = Router();

router.get('/post/:id', ctrl.postSharePage);
router.get('/job/:id', ctrl.jobSharePage);
router.get('/business/:id', ctrl.businessSharePage);
router.get('/community/:id', ctrl.communitySharePage);
router.get('/event/:id', ctrl.eventSharePage);
router.get('/reel/:id', ctrl.reelSharePage);

export default router;

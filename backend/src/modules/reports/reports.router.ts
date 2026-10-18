import { reportLimiter } from '../../middleware/rateLimiter';
import { Router } from 'express';
import { authenticate } from '../../middleware/authenticate';
import { authorize } from '../../middleware/authorize';
import * as ctrl from './reports.controller';

const router = Router();
router.use(authenticate);

router.post('/', reportLimiter, ctrl.create);
router.get('/pending-count', authorize('ADMIN'), ctrl.getPendingCount);
router.get('/', authorize('ADMIN'), ctrl.list);
router.patch('/:id', authorize('ADMIN'), ctrl.resolve);

export default router;

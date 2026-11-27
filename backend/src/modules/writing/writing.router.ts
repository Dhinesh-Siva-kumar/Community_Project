import { Router } from 'express';
import { authenticate } from '../../middleware/authenticate';
import { writingLimiter } from '../../middleware/rateLimiter';
import * as ctrl from './writing.controller';

const router = Router();

router.post('/grammar', authenticate, writingLimiter, ctrl.grammar);

export default router;

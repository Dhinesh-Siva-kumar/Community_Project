import { Router } from 'express';
import { contactLimiter } from '../../middleware/rateLimiter';
import * as ctrl from './contact.controller';

// Public contact form — no authenticate, same pattern as discovery.router.ts.
const router = Router();

router.post('/', contactLimiter, ctrl.create);

export default router;

import { Router } from 'express';
import { authenticate } from '../../middleware/authenticate';
import { authorize } from '../../middleware/authorize';
import * as auditController from './audit.controller';

const router = Router();

// The full audit trail (every actor, IPs, devices) is Super Admin only.
// Admins still see one user's history through GET /api/users/audit-logs?userId=.
router.use(authenticate);
router.use(authorize('SUPER_ADMIN'));

router.get('/', auditController.getAuditLogs);
router.get('/facets', auditController.getFacets);
router.get('/export', auditController.exportAuditLogs);

export default router;

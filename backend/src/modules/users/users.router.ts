import { Router } from 'express';
import { authenticate } from '../../middleware/authenticate';
import { authorize } from '../../middleware/authorize';
import { uploadProfile } from '../../config/multer';
import * as usersController from './users.controller';

const router = Router();

router.use(authenticate);

// ── Self-service ─────────────────────────────────────────────────────────────
router.get('/profile',  usersController.getProfile);
router.put('/profile',  uploadProfile.single('avatar'), usersController.updateProfile);
router.put('/chat-settings', usersController.setChatSettings);
router.get('/dashboard', usersController.getDashboard);
// Permanent self-deletion (Play / App Store requirement). Must stay above '/:id'.
router.delete('/me',    usersController.deleteOwnAccount);

// ── Member blocking (self-service; hides a member's posts/comments) ─────────
router.get('/blocks',             usersController.listBlockedMembers);
router.post('/blocks/:userId',    usersController.blockMember);
router.delete('/blocks/:userId',  usersController.unblockMember);

// ── Members directory — any logged-in user searching other users by name +
// location; deliberately NOT authorize('ADMIN') and NOT the same projection
// as GET '/' below (see usersService.searchMembers). ───────────────────────
router.get('/members', usersController.searchMembers);
router.get('/members/suggestions', usersController.getMemberSuggestions);
router.get('/members/:id', usersController.getMember);
router.get('/members/:id/communities', usersController.getMemberCommunities);
router.get('/members/:id/activity', usersController.getMemberActivity);

// ── Admin — listing & audit ───────────────────────────────────────────────────
router.get('/charts',       authorize('ADMIN', 'SUPER_ADMIN'), usersController.getCharts);
router.get('/',             authorize('ADMIN', 'SUPER_ADMIN'), usersController.getUsers);
router.get('/audit-logs',   authorize('ADMIN', 'SUPER_ADMIN'), usersController.getAuditLogs);
router.post('/broadcast',   authorize('ADMIN', 'SUPER_ADMIN'), usersController.broadcastNotification);

// ── Admin — per-user CRUD (must come after named routes) ─────────────────────
router.get('/:id',                    authorize('ADMIN', 'SUPER_ADMIN'), usersController.getUserById);
router.post('/',                      authorize('ADMIN', 'SUPER_ADMIN'), usersController.adminCreateUser);
router.delete('/:id',                 authorize('ADMIN', 'SUPER_ADMIN'), usersController.softDeleteUser);
router.post('/:id/reset-password',    authorize('ADMIN', 'SUPER_ADMIN'), usersController.adminResetPassword);
router.put('/:id/role',               authorize('SUPER_ADMIN'),          usersController.changeUserRole);
router.put('/:id/block',              authorize('ADMIN', 'SUPER_ADMIN'), usersController.blockUser);
router.put('/:id/unblock',            authorize('ADMIN', 'SUPER_ADMIN'), usersController.unblockUser);
router.put('/:id/trust',              authorize('ADMIN', 'SUPER_ADMIN'), usersController.trustUser);
router.put('/:id/untrust',            authorize('ADMIN', 'SUPER_ADMIN'), usersController.untrustUser);

export default router;

import { Router } from 'express';
import { authenticate } from '../../middleware/authenticate';
import { authorize } from '../../middleware/authorize';
import { uploadProfile } from '../../config/multer';
import { credentialLimiter, followLimiter } from '../../middleware/rateLimiter';
import * as usersController from './users.controller';

const router = Router();

router.use(authenticate);

// ── Self-service ─────────────────────────────────────────────────────────────
router.get('/profile',  usersController.getProfile);
router.put('/profile',  uploadProfile.single('avatar'), usersController.updateProfile);
router.put('/chat-settings', usersController.setChatSettings);
router.put('/privacy', usersController.setPrivacySettings);
// Failed attempts are counted per IP so the current password can't be brute-forced.
router.put('/password', credentialLimiter, usersController.changePassword);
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
router.get('/members/:id/followers', usersController.getFollowers);
router.get('/members/:id/following', usersController.getFollowing);

// ── Follows (self-service; see modules/users/users.service.ts) ──────────────
router.get('/follow-requests',                    usersController.getFollowRequests);
router.post('/follow-requests/:userId/accept',    usersController.acceptFollowRequest);
router.post('/follow-requests/:userId/reject',    usersController.rejectFollowRequest);
router.post('/members/:userId/follow',    followLimiter, usersController.followMember);
router.delete('/members/:userId/follow',  usersController.unfollowMember);
router.delete('/followers/:userId',       usersController.removeFollower);

// ── Admin — listing & audit ───────────────────────────────────────────────────
router.get('/charts',       authorize('ADMIN', 'SUPER_ADMIN'), usersController.getCharts);
router.get('/',             authorize('ADMIN', 'SUPER_ADMIN'), usersController.getUsers);
// Admins: one user's history only (?userId=); the full trail is checked as Super Admin in the service.
router.get('/audit-logs',   authorize('ADMIN', 'SUPER_ADMIN'), usersController.getAuditLogs);
// User data export (emails/phones of every account) is Super Admin only and audited.
router.get('/export',       authorize('SUPER_ADMIN'),          usersController.exportUsers);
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

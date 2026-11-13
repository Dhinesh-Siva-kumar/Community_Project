import { Router } from 'express';
import { authenticate } from '../../middleware/authenticate';
import { authorize } from '../../middleware/authorize';
import { studentConnectionRequestLimiter, studentChatMessageLimiter } from '../../middleware/rateLimiter';
import { uploadVerificationDocument } from '../../config/multer';
import * as ctrl from './student-connect.controller';

const router = Router();

// GET /api/student-connect/config — public, no auth. The frontend's single
// source of truth for which concept (Contact Sharing vs In-App Chat) is
// live; must be reachable before authenticate() so a guest/unregistered
// visitor's shell can still render the right tab strip.
router.get('/config', ctrl.getConfig);
// GET /api/student-connect/showcase — public landing social proof: aggregate counts plus
// the newest 4 students' initial + photo (no names or other details).
router.get('/showcase', ctrl.getShowcase);

router.use(authenticate);

router.get('/me', ctrl.getMe);
router.post('/register', ctrl.register);
router.patch('/me', ctrl.updateMe);

// Student Mentor — applying never grants the badge; admin approval does.
router.post('/mentor/apply', ctrl.applyForMentor);
router.patch('/mentor/me', ctrl.updateMentorSettings);

// Optional proof of student status — private storage, owner/admin download only.
router.post('/verification-document', uploadVerificationDocument.single('file'), ctrl.uploadVerificationDocument);
router.get('/verification-document/:userId', ctrl.downloadVerificationDocument);

router.get('/search', ctrl.search);
router.get('/profile/:userId', ctrl.getProfile);

router.post('/connections/requests', studentConnectionRequestLimiter, ctrl.createConnectionRequest);
router.get('/connections/requests', ctrl.listConnectionRequests);
router.post('/connections/requests/:id/accept', ctrl.acceptConnectionRequest);
router.post('/connections/requests/:id/decline', ctrl.declineConnectionRequest);
router.get('/connections', ctrl.listConnections);

router.post('/saved/:userId', ctrl.toggleSaved);
router.get('/saved', ctrl.listSaved);

router.post('/reports', ctrl.createReport);
router.post('/block/:userId', ctrl.blockUser);

// Chat — Model B only; behaves as 404 under Contact Sharing
// (see student-connect.service.ts's assertChatModelEnabled()).
router.get('/chat/threads', ctrl.listChatThreads);
router.get('/chat/threads/:id/messages', ctrl.listChatMessages);
router.post('/chat/threads/:id/messages', studentChatMessageLimiter, ctrl.sendChatMessage);
router.post('/chat/threads/:id/read', ctrl.markThreadRead);

// Admin — same router, inline authorize('ADMIN', 'SUPER_ADMIN'), matching every other
// module's convention (no separate /api/admin namespace in this repo).
router.get('/verification-queue', authorize('ADMIN', 'SUPER_ADMIN'), ctrl.listVerificationQueue);
router.get('/verification-queue-count', authorize('ADMIN', 'SUPER_ADMIN'), ctrl.getVerificationQueueCount);
router.post('/verification-queue/:userId/approve', authorize('ADMIN', 'SUPER_ADMIN'), ctrl.approveVerification);
router.post('/verification-queue/:userId/reject', authorize('ADMIN', 'SUPER_ADMIN'), ctrl.rejectVerification);
// "Reject" never creates a rejected state (spec §4) — it's a request for
// more info; this alias is the name the Approval page uses.
router.post('/verification-queue/:userId/request-info', authorize('ADMIN', 'SUPER_ADMIN'), ctrl.rejectVerification);
router.post('/verification-queue/:userId/approve-mentor', authorize('ADMIN', 'SUPER_ADMIN'), ctrl.approveMentor);
router.post('/verification-queue/:userId/reject-mentor', authorize('ADMIN', 'SUPER_ADMIN'), ctrl.rejectMentor);
router.post('/admin/profiles/:userId/revoke-mentor', authorize('ADMIN', 'SUPER_ADMIN'), ctrl.adminRevokeMentor);
router.get('/chat-threads/:id/messages/moderation', authorize('ADMIN', 'SUPER_ADMIN'), ctrl.getThreadForModeration);

// Admin — Student Module (overview / directory / reports)
router.get('/admin/stats', authorize('ADMIN', 'SUPER_ADMIN'), ctrl.getAdminStats);
router.get('/admin/profiles', authorize('ADMIN', 'SUPER_ADMIN'), ctrl.adminListStudents);
router.get('/admin/profiles/:userId', authorize('ADMIN', 'SUPER_ADMIN'), ctrl.adminGetStudent);
router.patch('/admin/profiles/:userId/status', authorize('ADMIN', 'SUPER_ADMIN'), ctrl.adminSetStudentActive);
router.post('/admin/profiles/:userId/revoke-verification', authorize('ADMIN', 'SUPER_ADMIN'), ctrl.adminRevokeVerification);
router.get('/admin/reports', authorize('ADMIN', 'SUPER_ADMIN'), ctrl.adminListReports);
router.patch('/admin/reports/:id', authorize('ADMIN', 'SUPER_ADMIN'), ctrl.adminResolveReport);

export default router;

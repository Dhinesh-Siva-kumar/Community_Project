import { Request, Response, NextFunction } from 'express';
import * as studentConnectService from './student-connect.service';
import {
  RegisterStudentProfileDto,
  UpdateStudentProfileDto,
  ApplyMentorDto,
  UpdateMentorSettingsDto,
  SearchStudentsQueryDto,
  CreateConnectionRequestDto,
  RejectVerificationDto,
  CreateStudentReportDto,
  SendChatMessageDto,
  ListChatMessagesQueryDto,
  VerificationQueueQueryDto,
  AdminListStudentsQueryDto,
  AdminSetStudentActiveDto,
  AdminRevokeVerificationDto,
  AdminListReportsQueryDto,
  AdminResolveReportDto,
} from './student-connect.dto';

export async function getConfig(_req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    res.json(studentConnectService.getConfig());
  } catch (err) { next(err); }
}

export async function getMe(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const result = await studentConnectService.getMyProfile(req.user!.sub);
    res.json(result);
  } catch (err) { next(err); }
}

export async function register(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const body = RegisterStudentProfileDto.parse(req.body);
    const result = await studentConnectService.registerProfile(req.user!.sub, body);
    res.status(201).json(result);
  } catch (err) { next(err); }
}

export async function updateMe(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const body = UpdateStudentProfileDto.parse(req.body);
    const result = await studentConnectService.updateMyProfile(req.user!.sub, body);
    res.json(result);
  } catch (err) { next(err); }
}

export async function search(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const query = SearchStudentsQueryDto.parse(req.query);
    const result = await studentConnectService.searchStudents(req.user!.sub, query);
    res.json(result);
  } catch (err) { next(err); }
}

export async function getProfile(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const result = await studentConnectService.getPublicProfile(req.user!.sub, req.params['userId'] as string);
    res.json(result);
  } catch (err) { next(err); }
}

export async function createConnectionRequest(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const body = CreateConnectionRequestDto.parse(req.body);
    const result = await studentConnectService.createConnectionRequest(req.user!.sub, body);
    res.status(201).json(result);
  } catch (err) { next(err); }
}

export async function listConnectionRequests(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const result = await studentConnectService.listConnectionRequests(req.user!.sub);
    res.json(result);
  } catch (err) { next(err); }
}

export async function acceptConnectionRequest(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const result = await studentConnectService.acceptConnectionRequest(req.user!.sub, req.params['id'] as string);
    res.json(result);
  } catch (err) { next(err); }
}

export async function declineConnectionRequest(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const result = await studentConnectService.declineConnectionRequest(req.user!.sub, req.params['id'] as string);
    res.json(result);
  } catch (err) { next(err); }
}

export async function listConnections(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const result = await studentConnectService.listConnections(req.user!.sub);
    res.json(result);
  } catch (err) { next(err); }
}

export async function toggleSaved(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const result = await studentConnectService.toggleSavedProfile(req.user!.sub, req.params['userId'] as string);
    res.json(result);
  } catch (err) { next(err); }
}

export async function listSaved(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const result = await studentConnectService.listSavedProfiles(req.user!.sub);
    res.json(result);
  } catch (err) { next(err); }
}

export async function createReport(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const body = CreateStudentReportDto.parse(req.body);
    const result = await studentConnectService.createReport(req.user!.sub, body);
    res.status(201).json(result);
  } catch (err) { next(err); }
}

export async function blockUser(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const result = await studentConnectService.blockUser(req.user!.sub, req.params['userId'] as string);
    res.json(result);
  } catch (err) { next(err); }
}

export async function listChatThreads(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const result = await studentConnectService.listChatThreads(req.user!.sub);
    res.json(result);
  } catch (err) { next(err); }
}

export async function listChatMessages(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const query = ListChatMessagesQueryDto.parse(req.query);
    const result = await studentConnectService.listChatMessages(req.user!.sub, req.params['id'] as string, query);
    res.json(result);
  } catch (err) { next(err); }
}

export async function sendChatMessage(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const body = SendChatMessageDto.parse(req.body);
    const result = await studentConnectService.sendChatMessage(req.user!.sub, req.params['id'] as string, body.text);
    res.status(201).json(result);
  } catch (err) { next(err); }
}

export async function markThreadRead(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const result = await studentConnectService.markThreadRead(req.user!.sub, req.params['id'] as string);
    res.json(result);
  } catch (err) { next(err); }
}

export async function listVerificationQueue(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const query = VerificationQueueQueryDto.parse(req.query);
    const result = await studentConnectService.listVerificationQueue(query);
    res.json(result);
  } catch (err) { next(err); }
}

export async function getVerificationQueueCount(_req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const result = await studentConnectService.getVerificationQueueCount();
    res.json(result);
  } catch (err) { next(err); }
}

export async function approveVerification(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const result = await studentConnectService.approveVerification(req.params['userId'] as string, req.user!.sub);
    res.json(result);
  } catch (err) { next(err); }
}

export async function rejectVerification(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const body = RejectVerificationDto.parse(req.body);
    const result = await studentConnectService.rejectVerification(req.params['userId'] as string, req.user!.sub, body.reason);
    res.json(result);
  } catch (err) { next(err); }
}

export async function applyForMentor(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const body = ApplyMentorDto.parse(req.body);
    res.status(201).json(await studentConnectService.applyForMentor(req.user!.sub, body));
  } catch (err) { next(err); }
}

export async function updateMentorSettings(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const body = UpdateMentorSettingsDto.parse(req.body);
    res.json(await studentConnectService.updateMentorSettings(req.user!.sub, body));
  } catch (err) { next(err); }
}

export async function approveMentor(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    res.json(await studentConnectService.approveMentor(req.params['userId'] as string, req.user!.sub));
  } catch (err) { next(err); }
}

export async function rejectMentor(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const body = RejectVerificationDto.parse(req.body);
    res.json(await studentConnectService.rejectMentor(req.params['userId'] as string, req.user!.sub, body.reason));
  } catch (err) { next(err); }
}

export async function adminRevokeMentor(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const body = AdminRevokeVerificationDto.parse(req.body);
    res.json(await studentConnectService.adminRevokeMentor(req.params['userId'] as string, req.user!.sub, body.reason));
  } catch (err) { next(err); }
}

export async function getThreadForModeration(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const result = await studentConnectService.getThreadForModeration(req.user!.sub, req.params['id'] as string);
    res.json(result);
  } catch (err) { next(err); }
}

// ── Admin — Student Module ──
export async function getAdminStats(_req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const result = await studentConnectService.getAdminStats();
    res.json(result);
  } catch (err) { next(err); }
}

export async function adminListStudents(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const query = AdminListStudentsQueryDto.parse(req.query);
    const result = await studentConnectService.adminListStudents(query);
    res.json(result);
  } catch (err) { next(err); }
}

export async function adminGetStudent(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const result = await studentConnectService.adminGetStudent(req.params['userId'] as string);
    res.json(result);
  } catch (err) { next(err); }
}

export async function adminSetStudentActive(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const body = AdminSetStudentActiveDto.parse(req.body);
    const result = await studentConnectService.adminSetStudentActive(req.params['userId'] as string, req.user!.sub, body.isActive);
    res.json(result);
  } catch (err) { next(err); }
}

export async function adminRevokeVerification(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const body = AdminRevokeVerificationDto.parse(req.body);
    const result = await studentConnectService.adminRevokeVerification(req.params['userId'] as string, req.user!.sub, body.reason);
    res.json(result);
  } catch (err) { next(err); }
}

export async function adminListReports(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const query = AdminListReportsQueryDto.parse(req.query);
    const result = await studentConnectService.adminListReports(query);
    res.json(result);
  } catch (err) { next(err); }
}

export async function adminResolveReport(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const body = AdminResolveReportDto.parse(req.body);
    const result = await studentConnectService.adminResolveReport(req.params['id'] as string, req.user!.sub, body);
    res.json(result);
  } catch (err) { next(err); }
}

// ── Verification document (private) ──
export async function uploadVerificationDocument(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const result = await studentConnectService.uploadVerificationDocument(req.user!.sub, req.file);
    res.status(201).json(result);
  } catch (err) { next(err); }
}

export async function downloadVerificationDocument(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const doc = await studentConnectService.getVerificationDocumentFile(req.user!, req.params['userId'] as string);
    res.setHeader('Content-Type', doc.mimeType);
    res.setHeader('Content-Disposition', `inline; filename*=UTF-8''${encodeURIComponent(doc.name)}`);
    res.setHeader('X-Content-Type-Options', 'nosniff');
    res.setHeader('Cache-Control', 'private, no-store');
    res.sendFile(doc.absPath, (err) => { if (err) next(err); });
  } catch (err) { next(err); }
}

export async function getShowcase(_req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    res.json(await studentConnectService.getShowcase());
  } catch (err) { next(err); }
}

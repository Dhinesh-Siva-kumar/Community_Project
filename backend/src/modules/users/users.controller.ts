import { paramId } from '../../common/dto/params';
import { Request, Response, NextFunction } from 'express';
import { z } from 'zod';
import {
  UpdateUserDto, ListUsersQueryDto, SearchMembersQueryDto,
  AdminCreateUserDto, AdminResetPasswordDto, ChangeUserRoleDto,
  AuditLogQueryDto, ExportUsersQueryDto, BroadcastNotificationDto, ChartDataQueryDto, DeleteAccountDto, MemberIdParamDto,
  ChatSettingsDto, PrivacySettingsDto, FollowListQueryDto, ChangePasswordDto,
} from './users.dto';
import * as usersService from './users.service';
import { sendCsv } from '../../common/csv';
import { FileValidationService } from '../../services/file-validation.service';
import { saveBufferToFile } from '../../services/upload-storage.service';

export async function getProfile(req: Request, res: Response, next: NextFunction): Promise<void> {
  try { res.json(await usersService.getProfile(req.user!.sub)); } catch (e) { next(e); }
}

export async function updateProfile(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const rawBody = { ...req.body };

    // Validate avatar file if present, then write the validated buffer to
    // disk ourselves — uploadProfile uses memory storage, so nothing is
    // saved until validation passes (same pattern as business/events/jobs).
    if (req.file) {
      const validation = await FileValidationService.validateMulterFile(req.file);
      if (!validation.valid) {
        res.status(400).json({
          message: 'Avatar validation failed',
          error: validation.error,
        });
        return;
      }
      const filename = await saveBufferToFile(req.file.buffer, req.file.originalname, 'profiles');
      rawBody['avatar'] = `/uploads/${filename}`;
    }

    res.json(await usersService.updateProfile(req.user!.sub, UpdateUserDto.parse(rawBody)));
  } catch (e) { next(e); }
}

export async function setChatSettings(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    res.json(await usersService.updateChatSettings(req.user!.sub, ChatSettingsDto.parse(req.body)));
  } catch (e) { next(e); }
}

export async function setPrivacySettings(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const { isPrivate } = PrivacySettingsDto.parse(req.body);
    res.json(await usersService.setPrivateAccount(req.user!.sub, isPrivate));
  } catch (e) { next(e); }
}

export async function changePassword(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    res.json(await usersService.changeOwnPassword(req.user!.sub, ChangePasswordDto.parse(req.body)));
  } catch (e) { next(e); }
}

// ── Follows ────────────────────────────────────────────────────────────────
export async function followMember(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const { userId } = MemberIdParamDto.parse(req.params);
    res.json(await usersService.followUser(req.user!.sub, userId));
  } catch (e) { next(e); }
}

export async function unfollowMember(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const { userId } = MemberIdParamDto.parse(req.params);
    res.json(await usersService.unfollowUser(req.user!.sub, userId));
  } catch (e) { next(e); }
}

export async function removeFollower(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const { userId } = MemberIdParamDto.parse(req.params);
    res.json(await usersService.removeFollower(req.user!.sub, userId));
  } catch (e) { next(e); }
}

export async function getFollowers(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const { page, limit, search } = FollowListQueryDto.parse(req.query);
    res.json(await usersService.getFollowers(z.string().uuid().parse(req.params['id']), viewer(req), page, limit, search));
  } catch (e) { next(e); }
}

export async function getFollowing(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const { page, limit, search } = FollowListQueryDto.parse(req.query);
    res.json(await usersService.getFollowing(z.string().uuid().parse(req.params['id']), viewer(req), page, limit, search));
  } catch (e) { next(e); }
}

export async function getFollowRequests(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const { page, limit } = FollowListQueryDto.parse(req.query);
    res.json(await usersService.getFollowRequests(req.user!.sub, page, limit));
  } catch (e) { next(e); }
}

export async function acceptFollowRequest(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const { userId } = MemberIdParamDto.parse(req.params);
    res.json(await usersService.acceptFollowRequest(req.user!.sub, userId));
  } catch (e) { next(e); }
}

export async function rejectFollowRequest(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const { userId } = MemberIdParamDto.parse(req.params);
    res.json(await usersService.rejectFollowRequest(req.user!.sub, userId));
  } catch (e) { next(e); }
}

export async function deleteOwnAccount(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    DeleteAccountDto.parse(req.body);
    res.json(await usersService.deleteOwnAccount(req.user!.sub));
  } catch (e) { next(e); }
}

export async function listBlockedMembers(req: Request, res: Response, next: NextFunction): Promise<void> {
  try { res.json(await usersService.listBlockedMembers(req.user!.sub)); } catch (e) { next(e); }
}

export async function blockMember(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const { userId } = MemberIdParamDto.parse(req.params);
    res.json(await usersService.blockMember(req.user!.sub, userId));
  } catch (e) { next(e); }
}

export async function unblockMember(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const { userId } = MemberIdParamDto.parse(req.params);
    res.json(await usersService.unblockMember(req.user!.sub, userId));
  } catch (e) { next(e); }
}

export async function getUsers(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const query = ListUsersQueryDto.parse(req.query);
    res.json(await usersService.getUsers(query));
  } catch (e) { next(e); }
}

export async function searchMembers(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const query = SearchMembersQueryDto.parse(req.query);
    res.json(await usersService.searchMembers({ ...query, excludeUserId: req.user!.sub }));
  } catch (e) { next(e); }
}

export async function getMemberSuggestions(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const { limit, offset } = z.object({
      limit: z.coerce.number().int().min(1).max(30).default(8),
      offset: z.coerce.number().int().min(0).max(500).default(0),
    }).parse(req.query);
    res.json(await usersService.getMemberSuggestions(req.user!.sub, limit, offset));
  } catch (e) { next(e); }
}

export async function getMember(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    res.json(await usersService.getMember(z.string().uuid().parse(req.params['id']), viewer(req)));
  } catch (e) { next(e); }
}

const viewer = (req: Request) => ({ id: req.user!.sub, role: req.user!.role });
const PageQuery = z.object({
  page: z.coerce.number().int().min(1).max(50).default(1),
  limit: z.coerce.number().int().min(1).max(50).default(12),
});

export async function getMemberCommunities(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const { page, limit } = PageQuery.parse(req.query);
    res.json(await usersService.getMemberCommunities(z.string().uuid().parse(req.params['id']), viewer(req), page, limit));
  } catch (e) { next(e); }
}

export async function getMemberActivity(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const { page, limit } = PageQuery.parse(req.query);
    res.json(await usersService.getMemberActivity(z.string().uuid().parse(req.params['id']), viewer(req), page, limit));
  } catch (e) { next(e); }
}

export async function getDashboard(req: Request, res: Response, next: NextFunction): Promise<void> {
  try { res.json(await usersService.getDashboardStats(req.user!.sub, req.user!.role)); } catch (e) { next(e); }
}

export async function getUserById(req: Request, res: Response, next: NextFunction): Promise<void> {
  try { res.json(await usersService.getUserById(paramId(req))); } catch (e) { next(e); }
}

export async function adminCreateUser(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const dto = AdminCreateUserDto.parse(req.body);
    res.status(201).json(await usersService.adminCreateUser(req.user!.sub, dto, req.user!.role));
  } catch (e) { next(e); }
}

export async function softDeleteUser(req: Request, res: Response, next: NextFunction): Promise<void> {
  try { res.json(await usersService.softDeleteUser(req.user!.sub, paramId(req), req.user!.role)); } catch (e) { next(e); }
}

export async function adminResetPassword(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const dto = AdminResetPasswordDto.parse(req.body);
    res.json(await usersService.adminResetPassword(req.user!.sub, paramId(req), dto, req.user!.role));
  } catch (e) { next(e); }
}

export async function changeUserRole(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const dto = ChangeUserRoleDto.parse(req.body);
    res.json(await usersService.changeUserRole(req.user!.sub, paramId(req), dto, req.user!.role));
  } catch (e) { next(e); }
}

export async function getAuditLogs(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const { page, limit, action, userId, scope } = AuditLogQueryDto.parse(req.query);
    res.json(await usersService.getAuditLogs(req.user!.role, { page, limit, action, userId, scope }));
  } catch (e) { next(e); }
}

export async function broadcastNotification(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const dto = BroadcastNotificationDto.parse(req.body);
    res.json(await usersService.broadcastNotification(req.user!.sub, dto));
  } catch (e) { next(e); }
}

export async function exportUsers(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const query = ExportUsersQueryDto.parse(req.query);
    sendCsv(res, 'users', await usersService.exportUsers(req.user!.sub, query));
  } catch (e) { next(e); }
}

export async function blockUser(req: Request, res: Response, next: NextFunction): Promise<void> {
  try { res.json(await usersService.blockUser(paramId(req), req.user!.sub, req.user!.role)); } catch (e) { next(e); }
}

export async function unblockUser(req: Request, res: Response, next: NextFunction): Promise<void> {
  try { res.json(await usersService.unblockUser(paramId(req), req.user!.sub, req.user!.role)); } catch (e) { next(e); }
}

export async function trustUser(req: Request, res: Response, next: NextFunction): Promise<void> {
  try { res.json(await usersService.trustUser(paramId(req), req.user!.sub)); } catch (e) { next(e); }
}

export async function untrustUser(req: Request, res: Response, next: NextFunction): Promise<void> {
  try { res.json(await usersService.untrustUser(paramId(req), req.user!.sub)); } catch (e) { next(e); }
}

export async function getCharts(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const { from, to } = ChartDataQueryDto.parse(req.query);
    res.json(await usersService.getChartData(from, to));
  } catch (e) { next(e); }
}
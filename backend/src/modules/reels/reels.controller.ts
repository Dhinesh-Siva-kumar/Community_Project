import { paramId } from '../../common/dto/params';
import { Request, Response, NextFunction } from 'express';
import { AppError } from '../../middleware/errorHandler';
import { isAdminRole } from '../../common/roles';
import { deleteReelSource, verifyReelMediaToken, MEDIA_TOKEN_TTL_SECONDS } from '../../services/reel-storage.service';
import { storage, ObjectNotFoundError } from '../../services/storage';
import * as reelsService from './reels.service';
import { kickReelWorker } from './reels.processing';
import {
  AddReelCommentDto,
  AdminListReelsQueryDto,
  CommentsQueryDto,
  CreateReelCategoryDto,
  FeatureReelDto,
  FeedQueryDto,
  ModerationReasonDto,
  MyReelsQueryDto,
  PaginationQueryDto,
  PublishReelDto,
  RecordViewDto,
  RequiredModerationReasonDto,
  SearchReelsQueryDto,
  UpdateReelCategoryDto,
  UpdateReelDto,
  UploadReelDto,
} from './reels.dto';

const viewerOf = (req: Request): reelsService.Viewer => ({ id: req.user?.sub, isAdmin: isAdminRole(req.user?.role) });
const idOf = (req: Request): string => paramId(req);

// ── Config / reference data ─────────────────────────────────────────────────

export function getConfig(_req: Request, res: Response, next: NextFunction): void {
  try {
    res.json(reelsService.getConfig());
  } catch (err) { next(err); }
}

export async function listCategories(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const includeInactive = isAdminRole(req.user?.role) && req.query['all'] === 'true';
    res.json(await reelsService.listCategories(includeInactive));
  } catch (err) { next(err); }
}

// ── Upload ──────────────────────────────────────────────────────────────────

/** Runs BEFORE multer, so a member over quota never gets to send 100MB first. */
export async function assertCanUpload(req: Request, _res: Response, next: NextFunction): Promise<void> {
  try {
    await reelsService.assertCanUpload(req.user!.sub, isAdminRole(req.user!.role));
    next();
  } catch (err) { next(err); }
}

export async function upload(req: Request, res: Response, next: NextFunction): Promise<void> {
  const file = req.file;
  try {
    if (!file) throw new AppError(400, 'A video file is required', 'REEL_VIDEO_REQUIRED');
    const edit = UploadReelDto.parse(req.body ?? {});
    const result = await reelsService.createFromUpload(req.user!.sub, file.filename, file.size, edit, kickReelWorker);
    // 202: accepted for processing — the reel is not playable yet.
    res.status(202).json(result);
  } catch (err) {
    // multer has already written the file; do not leave an orphan behind.
    if (file) deleteReelSource(file.filename);
    next(err);
  }
}

export async function retry(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    res.status(202).json(await reelsService.retryProcessing(idOf(req), viewerOf(req), kickReelWorker));
  } catch (err) { next(err); }
}

// ── Media (non-public reels; public ones are reached through /uploads) ──────

function streamMedia(kind: 'video' | 'cover') {
  return async (req: Request, res: Response, next: NextFunction): Promise<void> => {
    try {
      const reelId = idOf(req);
      if (!verifyReelMediaToken(req.query['token'], reelId)) {
        throw new AppError(404, 'Reel not found', 'REEL_NOT_FOUND');
      }
      const ref = await reelsService.getMediaFile(reelId, kind);
      // Served from disk (honouring Range requests) or redirected to a signed bucket link.
      await storage.send(res, ref, {
        cacheControl: 'private, max-age=300',
        headers: { 'X-Content-Type-Options': 'nosniff' },
        expiresInSeconds: MEDIA_TOKEN_TTL_SECONDS,
      });
    } catch (err) {
      next(err instanceof ObjectNotFoundError ? new AppError(404, 'Reel not found', 'REEL_NOT_FOUND') : err);
    }
  };
}

export const streamVideo = streamMedia('video');
export const streamCover = streamMedia('cover');

// ── Feeds / discovery ───────────────────────────────────────────────────────

export async function feed(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    res.json(await reelsService.feed(FeedQueryDto.parse(req.query), viewerOf(req)));
  } catch (err) { next(err); }
}

export async function explore(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    res.json(await reelsService.explore(viewerOf(req)));
  } catch (err) { next(err); }
}

export async function search(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    res.json(await reelsService.search(SearchReelsQueryDto.parse(req.query), viewerOf(req)));
  } catch (err) { next(err); }
}

export async function findMine(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    res.json(await reelsService.findMine(req.user!.sub, MyReelsQueryDto.parse(req.query)));
  } catch (err) { next(err); }
}

export async function findSaved(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const { page, limit } = PaginationQueryDto.parse(req.query);
    res.json(await reelsService.findSaved(req.user!.sub, page, limit));
  } catch (err) { next(err); }
}

// ── Lifecycle ───────────────────────────────────────────────────────────────

export async function findOne(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    res.json(await reelsService.findOne(idOf(req), viewerOf(req)));
  } catch (err) { next(err); }
}

export async function update(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    res.json(await reelsService.update(idOf(req), viewerOf(req), UpdateReelDto.parse(req.body ?? {})));
  } catch (err) { next(err); }
}

export async function publish(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    PublishReelDto.parse(req.body ?? {});
    res.json(await reelsService.publish(idOf(req), viewerOf(req)));
  } catch (err) { next(err); }
}

export async function remove(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const { reason } = ModerationReasonDto.parse(req.body ?? {});
    res.json(await reelsService.remove(idOf(req), viewerOf(req), reason));
  } catch (err) { next(err); }
}

// ── Engagement ──────────────────────────────────────────────────────────────

export async function like(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    res.json(await reelsService.like(idOf(req), viewerOf(req)));
  } catch (err) { next(err); }
}

export async function unlike(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    res.json(await reelsService.unlike(idOf(req), viewerOf(req)));
  } catch (err) { next(err); }
}

export async function save(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    res.json(await reelsService.save(idOf(req), viewerOf(req)));
  } catch (err) { next(err); }
}

export async function unsave(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    res.json(await reelsService.unsave(idOf(req), viewerOf(req)));
  } catch (err) { next(err); }
}

export async function getComments(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const { cursor, limit } = CommentsQueryDto.parse(req.query);
    res.json(await reelsService.getComments(idOf(req), viewerOf(req), limit, cursor));
  } catch (err) { next(err); }
}

export async function addComment(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const { content } = AddReelCommentDto.parse(req.body ?? {});
    res.status(201).json(await reelsService.addComment(idOf(req), viewerOf(req), content));
  } catch (err) { next(err); }
}

export async function deleteComment(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    res.json(await reelsService.deleteComment(req.params['commentId'] as string, viewerOf(req)));
  } catch (err) { next(err); }
}

export async function recordView(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    res.json(await reelsService.recordView(idOf(req), viewerOf(req), RecordViewDto.parse(req.body ?? {})));
  } catch (err) { next(err); }
}

export async function recordShare(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    res.json(await reelsService.recordShare(idOf(req), viewerOf(req)));
  } catch (err) { next(err); }
}

// ── Admin ───────────────────────────────────────────────────────────────────

export async function adminList(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    res.json(await reelsService.adminList(AdminListReelsQueryDto.parse(req.query), req.user!.sub));
  } catch (err) { next(err); }
}

export async function findPending(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const query = AdminListReelsQueryDto.parse({ ...req.query, status: 'PENDING' });
    res.json(await reelsService.adminList(query, req.user!.sub));
  } catch (err) { next(err); }
}

export async function getPendingCount(_req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    res.json(await reelsService.countPending());
  } catch (err) { next(err); }
}

export async function adminStats(_req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    res.json(await reelsService.adminStats());
  } catch (err) { next(err); }
}

export async function approve(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    res.json(await reelsService.approve(idOf(req), req.user!.sub));
  } catch (err) { next(err); }
}

export async function reject(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const { reason } = ModerationReasonDto.parse(req.body ?? {});
    res.json(await reelsService.reject(idOf(req), req.user!.sub, reason));
  } catch (err) { next(err); }
}

export async function hide(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const { reason } = RequiredModerationReasonDto.parse(req.body ?? {});
    res.json(await reelsService.hide(idOf(req), req.user!.sub, reason));
  } catch (err) { next(err); }
}

export async function unhide(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    res.json(await reelsService.unhide(idOf(req), req.user!.sub));
  } catch (err) { next(err); }
}

export async function setFeatured(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const { featured } = FeatureReelDto.parse(req.body ?? {});
    res.json(await reelsService.setFeatured(idOf(req), req.user!.sub, featured));
  } catch (err) { next(err); }
}

export async function createCategory(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    res.status(201).json(await reelsService.createCategory(CreateReelCategoryDto.parse(req.body ?? {}), req.user!.sub));
  } catch (err) { next(err); }
}

export async function updateCategory(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const categoryId = Number(req.params['categoryId']);
    if (!Number.isInteger(categoryId) || categoryId <= 0) throw new AppError(404, 'Category not found', 'REEL_CATEGORY_NOT_FOUND');
    res.json(await reelsService.updateCategory(categoryId, UpdateReelCategoryDto.parse(req.body ?? {}), req.user!.sub));
  } catch (err) { next(err); }
}

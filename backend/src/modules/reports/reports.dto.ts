import { z } from 'zod';

export const REPORT_TARGET_TYPES = ['USER', 'POST', 'BUSINESS', 'JOB', 'COMMUNITY', 'EVENT', 'REEL', 'REEL_COMMENT', 'CHAT_MESSAGE', 'COMMUNITY_CHAT_MESSAGE'] as const;
// COPYRIGHT is the takedown route for reels: creators confirm they hold the
// rights when publishing, and anyone can flag a video or its audio that is not theirs.
export const REPORT_REASONS = ['SPAM', 'FAKE_SCAM', 'INAPPROPRIATE_CONTENT', 'HARASSMENT', 'COPYRIGHT', 'OTHER'] as const;
export const REPORT_STATUSES = ['PENDING', 'REVIEWED', 'DISMISSED'] as const;

export const CreateReportDto = z.object({
  targetType: z.enum(REPORT_TARGET_TYPES),
  targetId: z.string().uuid(),
  reason: z.enum(REPORT_REASONS),
  details: z.string().trim().max(500).optional(),
}).superRefine((d, ctx) => {
  // "Other" says nothing on its own, so the reporter must describe the problem.
  if (d.reason === 'OTHER' && !d.details) {
    ctx.addIssue({ code: z.ZodIssueCode.custom, path: ['details'], message: 'Please describe the problem when choosing "Other"' });
  }
});

export const AdminListReportsQueryDto = z.object({
  page: z.coerce.number().int().min(1).default(1),
  limit: z.coerce.number().int().min(1).max(100).default(20),
  status: z.enum(REPORT_STATUSES).optional(),
  targetType: z.enum(REPORT_TARGET_TYPES).optional(),
  targetId: z.string().uuid().optional(),
  reason: z.enum(REPORT_REASONS).optional(),
  search: z.string().trim().optional(),
});

export const AdminResolveReportDto = z.object({
  status: z.enum(['REVIEWED', 'DISMISSED']),
  adminNote: z.string().trim().max(1000).optional(),
  blockTarget: z.boolean().optional().default(false),
});

export type CreateReportDtoType = z.infer<typeof CreateReportDto>;
export type AdminListReportsQueryDtoType = z.infer<typeof AdminListReportsQueryDto>;
export type AdminResolveReportDtoType = z.infer<typeof AdminResolveReportDto>;

import { z } from 'zod';

// ─────────────────────────────────────────────────────────────
// Helpers (each module defines its own, per repo convention)
// ─────────────────────────────────────────────────────────────
const optionalInt = z.coerce.number().int().min(0).optional();
const optionalBool = z.coerce.boolean().optional();

export const STUDY_LEVELS = ["Bachelor's", "Master's", 'PhD', 'Diploma'] as const;
export const MENTORING_TYPES = ['free_chat', 'paid_chat', 'paid_call'] as const;
export const REPORT_REASONS = ['spam', 'harassment', 'misleading', 'fake_profile', 'other'] as const;

// ─────────────────────────────────────────────────────────────
// RegisterStudentProfileDto — the 4-step registration wizard's payload
// (STUDENT_CONNECT_SPEC.md §5.1). UpdateStudentProfileDto is always
// derived via .partial(), matching UpdateJobDto = CreateJobDto.partial().
// ─────────────────────────────────────────────────────────────
/** Generated name of a file stored by uploadVerificationDocument() — never a
 * path, so a client can't point the profile at an arbitrary file. */
export const VERIFICATION_DOCUMENT_RE = /^[0-9a-f-]{36}\.(pdf|jpg|png|webp)$/;

export const RegisterStudentProfileDto = z.object({
  firstName: z.string().trim().min(1, 'First name is required').max(100),
  photoUrl: z.string().max(500).optional(),

  countryId: z.coerce.number().int().positive(),
  regionId: z.coerce.number().int().positive().optional(),
  cityId: z.coerce.number().int().positive().optional(),
  cityFreeText: z.string().trim().max(150).optional(),

  universityId: z.coerce.number().int().positive().optional(),
  universityFreeText: z.string().trim().max(200).optional(),
  course: z.string().trim().min(1, 'Course is required').max(150),
  studyLevel: z.enum(STUDY_LEVELS),
  yearOfStudy: z.string().trim().min(1, 'Year of study is required').max(30),

  languages: z.array(z.string().trim().min(1).max(40)).min(1, 'At least one language is required').max(10),
  shortIntro: z.string().trim().min(1, 'A short introduction is required').max(500),

  previousCountryId: z.coerce.number().int().positive().optional(),
  academicBackground: z.string().trim().max(1000).optional(),
  areasOfHelp: z.array(z.string().trim().min(1).max(60)).max(12).optional().default([]),

  verificationDocument: z.string().regex(VERIFICATION_DOCUMENT_RE, 'Invalid document reference').optional(),
});

// Location/university fields accept null on update so a student can clear a
// previously chosen value (e.g. switch from a listed university to free text).
export const UpdateStudentProfileDto = RegisterStudentProfileDto.partial().extend({
  regionId: z.coerce.number().int().positive().nullable().optional(),
  cityId: z.coerce.number().int().positive().nullable().optional(),
  cityFreeText: z.string().trim().max(150).nullable().optional(),
  universityId: z.coerce.number().int().positive().nullable().optional(),
  universityFreeText: z.string().trim().max(200).nullable().optional(),
  previousCountryId: z.coerce.number().int().positive().nullable().optional(),
  photoUrl: z.string().max(500).nullable().optional(),
  verificationDocument: z.string().regex(VERIFICATION_DOCUMENT_RE, 'Invalid document reference').nullable().optional(),
  mentorAvailable: optionalBool,
  mentoringType: z.enum(MENTORING_TYPES).optional(),
});

// ─────────────────────────────────────────────────────────────
// Discover search — field-for-field match with STUDENT_CONNECT_SPEC.md §8.5
// ─────────────────────────────────────────────────────────────
export const SearchStudentsQueryDto = z.object({
  q: z.string().trim().optional(),
  countryId: z.coerce.number().int().positive().optional(),
  studyLevel: z.enum(STUDY_LEVELS).optional(),
  language: z.string().trim().optional(),
  verifiedOnly: optionalBool,
  mentorOnly: optionalBool,
  freeOnly: optionalBool,
  page: z.coerce.number().int().min(1).default(1),
  limit: z.coerce.number().int().min(1).max(100).default(20),
});

export const CreateConnectionRequestDto = z.object({
  toUserId: z.string().uuid(),
  message: z.string().trim().min(1).max(1000),
});

export const RejectVerificationDto = z.object({
  reason: z.string().trim().min(1, 'Please describe why more information is needed').max(500),
});

export const CreateStudentReportDto = z.object({
  targetUserId: z.string().uuid(),
  reason: z.enum(REPORT_REASONS),
  messageId: z.string().uuid().optional(),
});

export const SendChatMessageDto = z.object({
  text: z.string().trim().min(1).max(2000),
});

export const ListChatMessagesQueryDto = z.object({
  before: z.string().optional(),
  limit: optionalInt.default(30),
});

// ─────────────────────────────────────────────────────────────
// Admin — verification queue (Approval page "Student Verification" tab).
// Same query contract as every other pending list (see ListPendingJobsQueryDto)
// so the Approval page can drive it with its shared filters/sort.
// ─────────────────────────────────────────────────────────────
export const VerificationQueueQueryDto = z.object({
  page:     z.coerce.number().int().min(1).default(1),
  limit:    z.coerce.number().int().min(1).max(100).default(20),
  search:   z.string().trim().optional(),
  country:  z.string().trim().optional(),
  dateFrom: z.string().regex(/^\d{4}-\d{2}-\d{2}$/, 'dateFrom must be YYYY-MM-DD').optional(),
  dateTo:   z.string().regex(/^\d{4}-\d{2}-\d{2}$/, 'dateTo must be YYYY-MM-DD').optional(),
  sortBy:   z.enum(['joined', 'name', 'submitter', 'country']).default('joined'),
  sortDir:  z.enum(['asc', 'desc']).default('desc'),
});

// ─────────────────────────────────────────────────────────────
// Admin — Student Module (directory / reports)
// ─────────────────────────────────────────────────────────────
export const ADMIN_STUDENT_STATUSES = ['verified', 'pending', 'needs_info'] as const;
export const REPORT_STATUSES = ['open', 'reviewed', 'dismissed'] as const;

export const AdminListStudentsQueryDto = z.object({
  page:       z.coerce.number().int().min(1).default(1),
  limit:      z.coerce.number().int().min(1).max(100).default(20),
  search:     z.string().trim().optional(),
  status:     z.enum(ADMIN_STUDENT_STATUSES).optional(),
  active:     z.enum(['true', 'false']).optional(),
  countryId:  z.coerce.number().int().positive().optional(),
  studyLevel: z.enum(STUDY_LEVELS).optional(),
  mentorOnly: z.enum(['true', 'false']).optional(),
  sortBy:     z.enum(['joined', 'name', 'country', 'status']).default('joined'),
  sortDir:    z.enum(['asc', 'desc']).default('desc'),
});

export const AdminSetStudentActiveDto = z.object({
  isActive: z.boolean(),
});

export const AdminRevokeVerificationDto = z.object({
  reason: z.string().trim().min(1, 'Please give a reason').max(500),
});

export const AdminListReportsQueryDto = z.object({
  page:    z.coerce.number().int().min(1).default(1),
  limit:   z.coerce.number().int().min(1).max(100).default(20),
  search:  z.string().trim().optional(),
  status:  z.enum(REPORT_STATUSES).optional(),
  reason:  z.enum(REPORT_REASONS).optional(),
  sortDir: z.enum(['asc', 'desc']).default('desc'),
});

export const AdminResolveReportDto = z.object({
  status:           z.enum(['reviewed', 'dismissed']),
  adminNote:        z.string().trim().max(1000).optional(),
  deactivateTarget: z.boolean().optional().default(false),
});

export type RegisterStudentProfileDtoType = z.infer<typeof RegisterStudentProfileDto>;
export type UpdateStudentProfileDtoType = z.infer<typeof UpdateStudentProfileDto>;
export type SearchStudentsQueryDtoType = z.infer<typeof SearchStudentsQueryDto>;
export type CreateConnectionRequestDtoType = z.infer<typeof CreateConnectionRequestDto>;
export type RejectVerificationDtoType = z.infer<typeof RejectVerificationDto>;
export type CreateStudentReportDtoType = z.infer<typeof CreateStudentReportDto>;
export type SendChatMessageDtoType = z.infer<typeof SendChatMessageDto>;
export type ListChatMessagesQueryDtoType = z.infer<typeof ListChatMessagesQueryDto>;
export type VerificationQueueQueryDtoType = z.infer<typeof VerificationQueueQueryDto>;
export type AdminListStudentsQueryDtoType = z.infer<typeof AdminListStudentsQueryDto>;
export type AdminListReportsQueryDtoType = z.infer<typeof AdminListReportsQueryDto>;
export type AdminResolveReportDtoType = z.infer<typeof AdminResolveReportDto>;

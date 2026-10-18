import { httpUrl, optionalHttpUrl } from '../../common/dto/url';
import { z } from 'zod';

// ─────────────────────────────────────────────────────────────
// Helpers
// ─────────────────────────────────────────────────────────────
const optionalEmail = z.string().email().optional().or(z.literal(''));
const optionalUrl   = optionalHttpUrl(500);
const optionalInt   = z.coerce.number().int().min(0).optional();
// z.coerce.boolean() runs `Boolean(value)`, so a literal string "false"
// (which multipart/form-data always sends — FormData has no real boolean
// type) coerces to `true`. Multer/busboy route text fields through
// `append-field`, which produces a *string*, never a JS boolean, whenever a
// job is submitted with a logo/image attached (multipart) — so unchecking a
// toggle like Referral Available silently flipped back to true. This only
// treats the false-ish strings multipart/JSON can actually send as false.
const optionalBool = z.preprocess((v) => {
  if (typeof v === 'string') {
    if (['false', '0', ''].includes(v.toLowerCase())) return false;
    if (['true', '1'].includes(v.toLowerCase())) return true;
  }
  return v;
}, z.boolean().optional());
// Same multipart quirk as above, for array fields: `append-field` (used by
// multer to parse multipart text fields) stores a *lone* repeated-key field
// as a bare scalar and only promotes it to an array from the second
// occurrence onward. A job submitted with a logo/image attached (which
// forces multipart instead of JSON) and exactly one skill tag or one
// working day therefore arrived here as a plain string, failing
// z.array(z.string()) with "Expected array, received string" even though
// the field was filled in correctly.
const stringArray = z.preprocess(
  (v) => (typeof v === 'string' ? [v] : v),
  z.array(z.string()).optional(),
);

// ─────────────────────────────────────────────────────────────
// CreateJobDto
// ─────────────────────────────────────────────────────────────
export const CreateJobDto = z.object({
  // ── Existing fields (kept for backward compatibility) ────────
  title:         z.string().min(1, 'Job title is required'),
  specification: z.string().optional(),
  // The general/summary description — required before a job can be
  // published; Responsibilities/Qualifications/Requirements/Benefits below
  // stay optional.
  description:   z.string().min(1, 'Job description is required'),
  images:        z.array(z.string()).optional(),
  location:      z.string().optional(),
  pincode:       z.string().optional(),
  country:       z.string().optional(),
  contactInfo:   z.string().optional(),
  salary:        z.string().optional(),
  jobType:       z.string().optional(),
  timing:        z.string().optional(),

  // ── Company ──────────────────────────────────────────────────
  companyName:    z.string().optional(),
  companyLogo:    z.string().optional(),
  companyWebsite: optionalUrl,

  // ── Location ─────────────────────────────────────────────────
  city:        z.string().optional(),
  state:       z.string().optional(),
  fullAddress: z.string().optional(),
  isRemote:    optionalBool,
  workMode:    z.enum(['Remote', 'Hybrid', 'On-site']).optional(),
  // Country-aware address hierarchy — optional so existing callers that
  // only send the free-text city/state/country above keep working
  // unchanged. The Angular form already collected these; the backend
  // simply had nowhere to put them until this field existed.
  countryId: z.coerce.number().int().positive().optional(),
  stateId:   z.coerce.number().int().positive().optional(),
  cityId:    z.coerce.number().int().positive().optional(),

  // Visibility scope. Deliberately .optional() and NOT .default('COUNTRY'):
  // UpdateJobDto below is CreateJobDto.partial(), which does not strip a
  // ZodDefault — an update that omitted this field would parse to
  // 'COUNTRY', clear the service's `!== undefined` guard and silently
  // demote a WORLDWIDE job. create() applies the default instead, exactly
  // as the business module's visibilityType already does.
  visibilityType: z.enum(['COUNTRY', 'WORLDWIDE']).optional(),

  // ── Role ─────────────────────────────────────────────────────
  expMin:    optionalInt,
  expMax:    optionalInt,
  education: z.string().optional(),
  openings:  z.coerce.number().int().min(1).optional(),
  shiftType: z.enum(['Day', 'Night', 'Rotational', 'Flexible']).optional(),
  // Kept as separate attributes rather than folded into jobType/Employment
  // Type — see 20240049_add_job_visa_referral.ts.
  visaSponsorship:   z.enum(['Available', 'Not Available', 'Not Specified']).optional(),
  referralAvailable: optionalBool,
  // '' explicitly clears a previously-set deadline (distinct from omitting
  // the field entirely, which a partial update leaves untouched).
  applicationDeadline: z.string().optional(),

  // ── Salary ───────────────────────────────────────────────────
  salaryMin:      optionalInt,
  salaryMax:      optionalInt,
  salaryType:     z.enum(['Fixed', 'Hourly', 'Monthly', 'Annual', 'Negotiable']).optional(),
  salaryCurrency: z.string().optional(),
  salaryHidden:   optionalBool,

  // ── Schedule ─────────────────────────────────────────────────
  workStartTime: z.string().optional(),
  workEndTime:   z.string().optional(),
  workingDays:   stringArray,

  // ── Contact ──────────────────────────────────────────────────
  contactPerson:  z.string().optional(),
  contactEmail:   optionalEmail,
  contactPhone:   z.string().optional(),
  applicationUrl: optionalUrl,

  // ── Content ──────────────────────────────────────────────────
  skills: stringArray,
  // Note: description is declared above in the legacy fields block —
  // it now serves as the general/summary job description field.
  responsibilities: z.string().optional(),
  qualifications:   z.string().optional(),
  requirements:     z.string().optional(),
  benefits:         z.string().optional(),
});

export const UpdateJobDto = CreateJobDto.partial();

// ─────────────────────────────────────────────────────────────
// ListJobsQueryDto — extended with all filter/sort params
// ─────────────────────────────────────────────────────────────
export const ListJobsQueryDto = z.object({
  // ── Pagination ───────────────────────────────────────────────
  page:  z.coerce.number().int().min(1).default(1),
  limit: z.coerce.number().int().min(1).max(100).default(20),

  // ── Existing ─────────────────────────────────────────────────
  pincode: z.string().optional(),
  search:  z.string().optional(),

  // ── Location filters ─────────────────────────────────────────
  country: z.string().optional(),
  state:   z.string().optional(),
  city:    z.string().optional(),
  // Id-based, from the geography master data — independent of the
  // free-text `country` ILIKE above. Comma-separated master_countries ids.
  countryIds: z.string().optional(),
  stateId:    z.coerce.number().int().positive().optional(),
  cityId:     z.coerce.number().int().positive().optional(),

  // ── Visibility scope ─────────────────────────────────────────
  visibilityType: z.enum(['COUNTRY', 'WORLDWIDE']).optional(),

  // ── Role filters ─────────────────────────────────────────────
  // Singular exact-match, kept for existing callers. jobTypes/workModes
  // below are the multi-select CSV form (mirrors business's categoryIds).
  jobType:   z.string().optional(),
  workMode:  z.string().optional(),
  shiftType: z.string().optional(),
  education: z.string().optional(),
  jobTypes:  z.string().optional(),
  workModes: z.string().optional(),
  visaSponsorship:   z.enum(['Available', 'Not Available', 'Not Specified']).optional(),
  referralAvailable: z.coerce.boolean().optional(),
  // Free-text, matched against any of the job's stored skills
  // (case-insensitive substring) — not restricted to an exact tag match,
  // so searching "react" also finds a job tagged "React.js".
  skills:    z.string().optional(),

  // ── Recruiter / poster (admin) ────────────────────────────────
  postedBy: z.string().optional(),

  // ── Experience range ─────────────────────────────────────────
  expMin: z.coerce.number().int().min(0).optional(),
  expMax: z.coerce.number().int().min(0).optional(),

  // ── Salary range & visibility ────────────────────────────────
  salaryMin:    z.coerce.number().int().min(0).optional(),
  salaryMax:    z.coerce.number().int().min(0).optional(),
  salaryHidden: z.coerce.boolean().optional(),

  // ── Date range (N days ago, or explicit from/to) ─────────────
  postedWithin: z.coerce.number().int().min(1).optional(),
  dateFrom: z.string().regex(/^\d{4}-\d{2}-\d{2}$/, 'dateFrom must be YYYY-MM-DD').optional(),
  dateTo:   z.string().regex(/^\d{4}-\d{2}-\d{2}$/, 'dateTo must be YYYY-MM-DD').optional(),

  // ── Status (admin only — public job listing always shows active) ──
  status: z.enum(['active', 'inactive']).optional(),
  // Moderation status — distinct from `status` above (which means active/inactive).
  // Accepts a single value or a comma-separated list (e.g. the user-side
  // "Pending Approval" tab needs both PENDING and NEEDS_INFO submissions).
  approvalStatus: z.string().optional()
    .transform((v) => (v ? v.split(',').map((s) => s.trim()) : undefined))
    .pipe(z.array(z.enum(['PENDING', 'APPROVED', 'REJECTED', 'NEEDS_INFO'])).optional()),

  // ── Sorting ──────────────────────────────────────────────────
  sortBy: z.enum([
    'newest', 'oldest',
    'salary_high', 'salary_low',
    'company_az',
    'title_az', 'title_za',
    'location_az', 'location_za',
    'type_az', 'type_za',
    'status_active', 'status_inactive',
    'approval_az', 'approval_za',
  ]).optional(),
});

export const ListPendingJobsQueryDto = z.object({
  page:     z.coerce.number().int().min(1).default(1),
  limit:    z.coerce.number().int().min(1).max(100).default(20),
  search:   z.string().optional(),
  country:  z.string().optional(),
  dateFrom: z.string().regex(/^\d{4}-\d{2}-\d{2}$/, 'dateFrom must be YYYY-MM-DD').optional(),
  dateTo:   z.string().regex(/^\d{4}-\d{2}-\d{2}$/, 'dateTo must be YYYY-MM-DD').optional(),
  sortBy:   z.enum(['joined', 'name', 'submitter', 'country']).default('joined'),
  sortDir:  z.enum(['asc', 'desc']).default('desc'),
});

export const RejectJobDto = z.object({
  reason: z.string().trim().max(500).optional(),
});

export const RequestMoreInfoJobDto = z.object({
  reason: z.string({ required_error: 'Please describe what information is needed' })
    .trim()
    .min(1, 'Please describe what information is needed')
    .max(500),
});

export type CreateJobDtoType     = z.infer<typeof CreateJobDto>;
export type UpdateJobDtoType     = z.infer<typeof UpdateJobDto>;
export type ListJobsQueryDtoType = z.infer<typeof ListJobsQueryDto>;
export type ListPendingJobsQueryDtoType = z.infer<typeof ListPendingJobsQueryDto>;
export type RejectJobDtoType     = z.infer<typeof RejectJobDto>;
export type RequestMoreInfoJobDtoType = z.infer<typeof RequestMoreInfoJobDto>;

import { z } from 'zod';

// YYYY-MM-DD (read as a UTC day) or a full ISO instant (the web client sends
// the admin's local-day bounds so the filter matches the times it displays).
const dateOrInstant = z.string().refine(
  (v) => /^\d{4}-\d{2}-\d{2}$/.test(v) || !Number.isNaN(Date.parse(v)),
  'Must be YYYY-MM-DD or an ISO date-time',
);

const filters = {
  action:   z.string().optional(),
  resource: z.string().optional(),
  actorId:  z.string().uuid().optional(),
  dateFrom: dateOrInstant.optional(),
  dateTo:   dateOrInstant.optional(),
  q:        z.string().trim().max(100).optional(),
  scope:    z.enum(['all', 'admin']).default('all'),
};

export const AuditLogQueryDto = z.object({
  page:  z.coerce.number().int().min(1).default(1),
  limit: z.coerce.number().int().min(1).max(100).default(20),
  ...filters,
});

export const AuditLogExportQueryDto = z.object(filters);

export type AuditLogQueryDtoType = z.infer<typeof AuditLogQueryDto>;
export type AuditLogExportQueryDtoType = z.infer<typeof AuditLogExportQueryDto>;

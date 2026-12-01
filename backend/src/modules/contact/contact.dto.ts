import { z } from 'zod';

export const CONTACT_SUBJECTS = ['general', 'question', 'feedback', 'partnership', 'other'] as const;

// `honeypot` is a hidden form field real users never fill in — a bot that
// fills every field will trip it. Rejected at the DTO layer so it never
// reaches the service/DB.
export const ContactDto = z.object({
  firstName: z.string().trim().min(1).max(60),
  lastName: z.string().trim().min(1).max(60),
  email: z.string().trim().email(),
  subject: z.enum(CONTACT_SUBJECTS),
  message: z.string().trim().min(10).max(2000),
  honeypot: z.string().max(0).optional(),
});

export type ContactDtoType = z.infer<typeof ContactDto>;

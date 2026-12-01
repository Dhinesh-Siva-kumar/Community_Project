import { z } from 'zod';

/**
 * The one password policy for every place a password is set: registration,
 * self-service reset and admin reset. Tamil is unicameral (no case
 * distinction), so a Tamil letter satisfies both the uppercase and the
 * lowercase check on its own.
 */
export const strongPassword = () =>
  z.string()
    .min(8,  'Password must be at least 8 characters')
    .max(64, 'Password must not exceed 64 characters')
    .regex(/[A-Z஀-௿]/, 'Password must contain at least one uppercase letter')
    .regex(/[a-z஀-௿]/, 'Password must contain at least one lowercase letter')
    .regex(/[0-9]/, 'Password must contain at least one number')
    .regex(/[^A-Za-z0-9஀-௿]/, 'Password must contain at least one special character');

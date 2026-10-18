import { z } from 'zod';

/**
 * Server-side URL validation for user-supplied links (website, maps link,
 * social profile, ...). Only http(s) is accepted: `javascript:`, `data:` and
 * similar schemes would otherwise reach the frontend as clickable links.
 * Accepts '' so optional form fields can be cleared.
 */
export const httpUrl = (max = 500) =>
  z
    .string()
    .trim()
    .max(max)
    .refine((v) => {
      try {
        const u = new URL(v);
        return u.protocol === 'http:' || u.protocol === 'https:';
      } catch {
        return false;
      }
    }, 'Must be a valid http(s) URL');

export const optionalHttpUrl = (max = 500) => httpUrl(max).optional().or(z.literal(''));

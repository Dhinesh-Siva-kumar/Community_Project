/**
 * Profile completion — the single definition of which fields make a profile
 * "complete". The percentage is always derived from the same list that the
 * user's own Profile page checklist and the Admin User Details breakdown
 * show, so everyone sees exactly why a profile is 0%, 50% or 100%.
 *
 * It is computed from the live user row on every read (not trusted from the
 * stored `users.profile_completion` column), because that column used to be
 * recalculated only when a user edited their profile — so anyone who never
 * opened the profile editor showed 0% even with a phone, country and city on
 * file from registration. The column is still kept up to date on writes for
 * any direct DB consumers.
 */

/**
 * Only fields a user can actually fill in on their Profile page (Display
 * Name — there are no separate first/last name fields — photo, location,
 * bio and contact details). Each counts equally.
 */
export const PROFILE_COMPLETION_FIELDS = [
  'name', 'avatar', 'country', 'state', 'city', 'bio', 'phone', 'email',
] as const;

export type ProfileCompletionField = (typeof PROFILE_COMPLETION_FIELDS)[number];

export interface ProfileCompletionItem {
  field: ProfileCompletionField;
  complete: boolean;
}

/** Just the columns the calculation reads — any fuller user row satisfies it. */
export interface ProfileCompletionSource {
  display_name?: string | null;
  avatar?: string | null;
  country_id?: number | null;
  country?: string | null;
  state_id?: number | null;
  state?: string | null;
  city_id?: number | null;
  location?: string | null;
  bio?: string | null;
  phone_no?: string | null;
  email?: string | null;
}

function hasText(v: unknown): boolean {
  return typeof v === 'string' && v.trim().length > 0;
}

export function getProfileCompletionBreakdown(user: ProfileCompletionSource): ProfileCompletionItem[] {
  const checks: Record<ProfileCompletionField, boolean> = {
    name:    hasText(user.display_name),
    avatar:  hasText(user.avatar),
    // Id-based geography is authoritative; the text mirrors cover older rows.
    country: user.country_id != null || hasText(user.country),
    state:   user.state_id != null || hasText(user.state),
    city:    user.city_id != null || hasText(user.location),
    bio:     hasText(user.bio),
    phone:   hasText(user.phone_no),
    email:   hasText(user.email),
  };
  return PROFILE_COMPLETION_FIELDS.map((field) => ({ field, complete: checks[field] }));
}

export function calculateProfileCompletion(user: ProfileCompletionSource): number {
  const items = getProfileCompletionBreakdown(user);
  const done = items.filter((i) => i.complete).length;
  return Math.round((done / items.length) * 100);
}

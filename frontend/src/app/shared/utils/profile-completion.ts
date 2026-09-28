import { ProfileCompletionField, ProfileCompletionItem } from '../../core/models';

/**
 * Icon + label for each profile-completion field. The field list and each
 * field's complete/incomplete state come from the backend
 * (users/profile-completion.ts) — the same list drives the percentage — so
 * the user's Profile checklist and Admin → User Details always agree.
 */
export const PROFILE_COMPLETION_META: Record<ProfileCompletionField, { icon: string; label: string }> = {
  name:    { icon: 'bi-person',    label: 'profileCompletion.fields.name' },
  avatar:  { icon: 'bi-camera',    label: 'profileCompletion.fields.avatar' },
  country: { icon: 'bi-globe2',    label: 'profileCompletion.fields.country' },
  state:   { icon: 'bi-map',       label: 'profileCompletion.fields.state' },
  city:    { icon: 'bi-geo-alt',   label: 'profileCompletion.fields.city' },
  bio:     { icon: 'bi-card-text', label: 'profileCompletion.fields.bio' },
  phone:   { icon: 'bi-telephone', label: 'profileCompletion.fields.phone' },
  email:   { icon: 'bi-envelope',  label: 'profileCompletion.fields.email' },
};

export interface ProfileCompletionView extends ProfileCompletionItem {
  icon: string;
  label: string;
  /** Alias of `complete` for the Profile page's { label, done } checklist. */
  done: boolean;
}

/** Decorates the backend breakdown with icon/label; unknown fields are skipped. */
export function toProfileCompletionView(items: ProfileCompletionItem[] | undefined | null): ProfileCompletionView[] {
  return (items ?? [])
    .filter((i) => i.field in PROFILE_COMPLETION_META)
    .map((i) => ({ ...i, ...PROFILE_COMPLETION_META[i.field], done: i.complete }));
}

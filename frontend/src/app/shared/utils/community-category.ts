import { SelectOption } from '../components/searchable-select/searchable-select.component';

/**
 * "Non Categories" — a community for everything, not tied to any category
 * (e.g. a general Private/Global community). It's a pseudo-option in the
 * Category picker: stored as an empty category list plus an explicit
 * `no_category` flag to the API, and no category is shown anywhere in the UI.
 *
 * 0 is never a real interest_id (ids are positive), so it's safe as a sentinel.
 */
export const NO_CATEGORY_ID = 0;

export function noCategoryOption(label: string): SelectOption {
  return { value: NO_CATEGORY_ID, label, icon: 'bi-grid-3x3-gap' };
}

/**
 * Keeps "Non Categories" exclusive: picking it replaces any real categories,
 * and picking a real category while it's selected drops it.
 */
export function normalizeCategorySelection(prev: readonly (number | string)[], next: readonly (number | string)[]): number[] {
  const ids = next.map(Number);
  const hasNone = ids.includes(NO_CATEGORY_ID);
  if (!hasNone) return ids;
  const hadNone = prev.map(Number).includes(NO_CATEGORY_ID);
  return hadNone ? ids.filter((id) => id !== NO_CATEGORY_ID) : [NO_CATEGORY_ID];
}

export function isNoCategorySelection(ids: readonly (number | string)[] | null | undefined): boolean {
  return !!ids && ids.length === 1 && Number(ids[0]) === NO_CATEGORY_ID;
}

/** Form selection → API fields. */
export function toCategoryPayload(ids: readonly (number | string)[] | null | undefined): { interest_ids: number[]; no_category: boolean } {
  if (isNoCategorySelection(ids)) return { interest_ids: [], no_category: true };
  return { interest_ids: (ids ?? []).map(Number).filter((id) => id > 0), no_category: false };
}

/** Stored community → form selection. An Individual community with no category is a "Non Categories" one. */
export function fromStoredCategories(interestIds: number[] | null | undefined, communityType: string | null | undefined): number[] {
  if (communityType === 'HUB') return [];
  const ids = (interestIds ?? []).filter((id) => id > 0);
  return ids.length ? ids : [NO_CATEGORY_ID];
}

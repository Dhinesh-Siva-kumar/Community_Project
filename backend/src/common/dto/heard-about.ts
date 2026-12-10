/** Answers to "How did you hear about Tamilya" (stored as the code in users.heard_about). */
export const HEARD_ABOUT_OPTIONS = [
  'namakkal_to_london',
  'instagram',
  'facebook',
  'youtube',
  'whatsapp',
  'friend_family',
  'influencer',
  'other',
] as const;

export type HeardAbout = (typeof HEARD_ABOUT_OPTIONS)[number];

/** English labels, used for the CSV export. The web app shows translated labels. */
export const HEARD_ABOUT_LABELS: Record<HeardAbout, string> = {
  namakkal_to_london: 'Namakkal to London',
  instagram: 'Instagram',
  facebook: 'Facebook',
  youtube: 'YouTube',
  whatsapp: 'WhatsApp',
  friend_family: 'Friend / Family',
  influencer: 'Influencer / Content Creator',
  other: 'Other',
};

export function heardAboutLabel(code: string | null | undefined): string {
  return code ? (HEARD_ABOUT_LABELS as Record<string, string>)[code] ?? code : '';
}

/** Answers to "How did you hear about Tamilya". Codes match backend common/dto/heard-about.ts. */
export const HEARD_ABOUT_OPTIONS = [
  { value: 'namakkal_to_london', labelKey: 'heardAbout.namakkal_to_london' },
  { value: 'instagram', labelKey: 'heardAbout.instagram' },
  { value: 'facebook', labelKey: 'heardAbout.facebook' },
  { value: 'youtube', labelKey: 'heardAbout.youtube' },
  { value: 'whatsapp', labelKey: 'heardAbout.whatsapp' },
  { value: 'friend_family', labelKey: 'heardAbout.friend_family' },
  { value: 'influencer', labelKey: 'heardAbout.influencer' },
  { value: 'other', labelKey: 'heardAbout.other' },
] as const;

export type HeardAboutCode = (typeof HEARD_ABOUT_OPTIONS)[number]['value'];

export function heardAboutLabelKey(code: string | null | undefined): string | null {
  return HEARD_ABOUT_OPTIONS.find((o) => o.value === code)?.labelKey ?? null;
}

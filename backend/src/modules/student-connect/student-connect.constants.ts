// Mentor guidance areas, grouped by category. Adding an area later = add a
// key here (+ its i18n label on the frontend); no schema change is needed
// because student_profiles.guidance_areas is a plain text[].
export const GUIDANCE_AREA_GROUPS = {
  university_course: ['choosing_university', 'choosing_course', 'entry_requirements'],
  application_admission: ['application_process', 'required_documents', 'admission_process'],
  visa_preparation: ['visa_preparation', 'pre_departure'],
  accommodation_travel: ['accommodation', 'travel_arrival', 'transport'],
  student_life: ['student_life', 'part_time_work', 'local_community'],
} as const;

export const GUIDANCE_AREAS: readonly string[] = Object.values(GUIDANCE_AREA_GROUPS).flat();

// 'prospective' = planning to study abroad (no study experience yet): has a profile so mentors can
// see who is asking, but is never listed in discovery, never verified, never a mentor.
export const GRADUATE_STATUSES = ['prospective', 'current_student', 'graduate'] as const;
export const EXPERIENCED_STATUSES = ['current_student', 'graduate'] as const;
export const MENTOR_STATUSES = ['none', 'pending', 'verified', 'rejected', 'inactive'] as const;
export const AVAILABILITY_STATUSES = ['available', 'busy', 'unavailable'] as const;

export type MatchLevel = 'course' | 'university' | 'city' | 'country' | 'other';

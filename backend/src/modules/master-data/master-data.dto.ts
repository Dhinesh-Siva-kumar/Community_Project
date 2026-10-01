import { z } from 'zod';

// ─────────────────────────────────────────────────────────────
// Admin — Universities & Courses (Student Module ▸ Master Data tab).
// The public GET endpoints in master-data.router.ts take no DTO.
// ─────────────────────────────────────────────────────────────
export const AdminListUniversitiesQueryDto = z.object({
  page:      z.coerce.number().int().min(1).default(1),
  limit:     z.coerce.number().int().min(1).max(100).default(20),
  search:    z.string().trim().optional(),
  countryId: z.coerce.number().int().positive().optional(),
});

export const CreateUniversityDto = z.object({
  name:      z.string().trim().min(1, 'Name is required').max(200),
  countryId: z.coerce.number().int().positive(),
  regionId:  z.coerce.number().int().positive().nullable().optional(),
  cityId:    z.coerce.number().int().positive().nullable().optional(),
});

export const UpdateUniversityDto = CreateUniversityDto.partial();

export const AdminListCoursesQueryDto = z.object({
  page:   z.coerce.number().int().min(1).default(1),
  limit:  z.coerce.number().int().min(1).max(100).default(20),
  search: z.string().trim().optional(),
});

export const CreateCourseDto = z.object({
  name: z.string().trim().min(1, 'Name is required').max(200),
});

export const UpdateCourseDto = CreateCourseDto;

export const LinkUniversityCourseDto = z.object({
  courseId:   z.coerce.number().int().positive(),
  studyLevel: z.enum(["Bachelor's", "Master's", 'PhD', 'Diploma']).nullable().optional(),
});

export type LinkUniversityCourseDtoType = z.infer<typeof LinkUniversityCourseDto>;
export type AdminListUniversitiesQueryDtoType = z.infer<typeof AdminListUniversitiesQueryDto>;
export type CreateUniversityDtoType = z.infer<typeof CreateUniversityDto>;
export type UpdateUniversityDtoType = z.infer<typeof UpdateUniversityDto>;
export type AdminListCoursesQueryDtoType = z.infer<typeof AdminListCoursesQueryDto>;
export type CreateCourseDtoType = z.infer<typeof CreateCourseDto>;

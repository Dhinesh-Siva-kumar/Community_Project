import db from '../../config/db';
import { AppError } from '../../middleware/errorHandler';
import { logAudit } from '../../services/audit.service';
import type {
  AdminListUniversitiesQueryDtoType,
  CreateUniversityDtoType,
  UpdateUniversityDtoType,
  AdminListCoursesQueryDtoType,
  CreateCourseDtoType,
  LinkUniversityCourseDtoType,
} from './master-data.dto';
import { escapeLike } from '../../common/like';

function isoToFlagEmoji(iso2: string): string {
  return [...iso2.toUpperCase()]
    .map((c) => String.fromCodePoint(127397 + c.charCodeAt(0)))
    .join('');
}

export async function getCountries() {
  try {
    const rows = await db('master_countries')
      .orderBy('name', 'asc')
      .select('id', 'name', 'iso2', 'dial_code', 'flag_emoji');

    return {
      success: true,
      count: rows.length,
      data: (rows as Array<Record<string, unknown>>).map((r) => ({
        id: r['id'],
        name: r['name'],
        iso2: r['iso2'],
        dial_code: r['dial_code'],
        flag_emoji: (r['flag_emoji'] as string | null) ?? isoToFlagEmoji(r['iso2'] as string),
      })),
    };
  } catch (err) {
    console.error('[MasterData] Error fetching countries:', err);
    throw new Error('Error fetching country data');
  }
}

export async function getStates(countryId: number) {
  try {
    const rows = await db('master_states')
      .where({ country_id: countryId })
      .orderBy('name', 'asc')
      .select('id', 'name', 'country_id');

    return {
      success: true,
      count: rows.length,
      data: (rows as Array<Record<string, unknown>>).map((r) => ({
        id: r['id'],
        name: r['name'],
        countryId: r['country_id'],
      })),
    };
  } catch (err) {
    console.error('[MasterData] Error fetching states:', err);
    throw new Error('Error fetching state data');
  }
}

export async function getCities(stateId: number) {
  try {
    const rows = await db('master_cities')
      .where({ state_id: stateId })
      .orderBy('name', 'asc')
      .select('id', 'name', 'state_id');

    return {
      success: true,
      count: rows.length,
      data: (rows as Array<Record<string, unknown>>).map((r) => ({
        id: r['id'],
        name: r['name'],
        stateId: r['state_id'],
      })),
    };
  } catch (err) {
    console.error('[MasterData] Error fetching cities:', err);
    throw new Error('Error fetching city data');
  }
}

export async function getUniversities(countryId: number, regionId?: number, cityId?: number) {
  try {
    const query = db('master_universities as mu')
      .where({ 'mu.country_id': countryId })
      .orderBy('mu.name', 'asc')
      .select(
        'mu.id', 'mu.name', 'mu.country_id', 'mu.region_id', 'mu.city_id',
        // Real counts only — lets the UI say truthfully "no verified mentor yet".
        db('student_profiles').count('*')
          .whereRaw('student_profiles.university_id = mu.id')
          .andWhere({ mentor_status: 'verified', is_active: true }).as('mentor_count'),
        db('master_university_courses').count('*')
          .whereRaw('master_university_courses.university_id = mu.id').as('course_count'),
      );
    if (regionId) query.andWhere({ 'mu.region_id': regionId });
    if (cityId) query.andWhere({ 'mu.city_id': cityId });
    const rows = await query;

    return {
      success: true,
      count: rows.length,
      data: (rows as Array<Record<string, unknown>>).map((r) => ({
        id: r['id'],
        name: r['name'],
        countryId: r['country_id'],
        regionId: r['region_id'],
        cityId: r['city_id'],
        mentorCount: Number(r['mentor_count'] ?? 0),
        courseCount: Number(r['course_count'] ?? 0),
      })),
    };
  } catch (err) {
    console.error('[MasterData] Error fetching universities:', err);
    throw new Error('Error fetching university data');
  }
}

/**
 * Without `universityId` this is the full flat list (unchanged). With it, the
 * courses admin linked to that university (optionally narrowed to a study
 * level). A university with no links yet falls back to the full list
 * (`linked: false`) so picking a university never dead-ends.
 */
export async function getCourses(universityId?: number, studyLevel?: string) {
  try {
    if (universityId) {
      const linkedQuery = db('master_university_courses as muc')
        .join('master_courses as mc', 'muc.course_id', 'mc.id')
        .where('muc.university_id', universityId)
        .groupBy('mc.id', 'mc.name')
        .orderBy('mc.name', 'asc')
        .select('mc.id', 'mc.name', db.raw('array_remove(array_agg(DISTINCT muc.study_level), NULL) as study_levels'));
      if (studyLevel) {
        // A link with no level applies to every level.
        linkedQuery.where((b) => b.where('muc.study_level', studyLevel).orWhereNull('muc.study_level'));
      }
      const linked = await linkedQuery as Array<Record<string, unknown>>;
      const anyLinks = linked.length > 0 || !!(await db('master_university_courses').where({ university_id: universityId }).first());
      if (anyLinks) {
        return {
          success: true,
          linked: true,
          count: linked.length,
          data: linked.map((r) => ({ id: r['id'], name: r['name'], studyLevels: r['study_levels'] ?? [] })),
        };
      }
    }

    const rows = await db('master_courses').orderBy('name', 'asc').select('id', 'name');

    return {
      success: true,
      linked: false,
      count: rows.length,
      data: (rows as Array<Record<string, unknown>>).map((r) => ({
        id: r['id'],
        name: r['name'],
        studyLevels: [],
      })),
    };
  } catch (err) {
    console.error('[MasterData] Error fetching courses:', err);
    throw new Error('Error fetching course data');
  }
}

export async function getInterests() {
  try {
    const rows = await db('interest_master')
      .where({ is_active: true })
      .orderBy('interest_name', 'asc')
      .select('interest_id', 'interest_name');

    return {
      success: true,
      count: rows.length,
      data: (rows as Array<Record<string, unknown>>).map((r) => ({
        interest_id: r['interest_id'],
        interest_name: r['interest_name'],
      })),
    };
  } catch (err) {
    console.error('[MasterData] Error fetching interests:', err);
    throw new Error('Error fetching interest data');
  }
}

// ============================================================
// Admin — Universities & Courses CRUD (Student Module ▸ Master Data)
// ============================================================
const PG_UNIQUE_VIOLATION = '23505';

function isUniqueViolation(err: unknown): boolean {
  return (err as { code?: string } | null)?.code === PG_UNIQUE_VIOLATION;
}

function mapUniversityRow(r: Record<string, unknown>) {
  return {
    id: r['id'],
    name: r['name'],
    countryId: r['country_id'],
    countryName: r['country_name'] ?? null,
    regionId: r['region_id'],
    regionName: r['region_name'] ?? null,
    cityId: r['city_id'],
    cityName: r['city_name'] ?? null,
    studentCount: Number(r['student_count'] ?? 0),
    courseCount: Number(r['course_count'] ?? 0),
    createdAt: r['created_at'],
    updatedAt: r['updated_at'],
  };
}

export async function adminListUniversities(query: AdminListUniversitiesQueryDtoType) {
  const { page, limit, search, countryId } = query;
  const offset = (page - 1) * limit;

  const base = () => {
    const qb = db('master_universities as mu');
    if (search) qb.whereILike('mu.name', `%${escapeLike(search)}%`);
    if (countryId) qb.where('mu.country_id', countryId);
    return qb;
  };

  const [rows, countRows] = await Promise.all([
    base()
      .leftJoin('master_countries as c', 'mu.country_id', 'c.id')
      .leftJoin('master_states as s', 'mu.region_id', 's.id')
      .leftJoin('master_cities as ct', 'mu.city_id', 'ct.id')
      .select(
        'mu.*', 'c.name as country_name', 's.name as region_name', 'ct.name as city_name',
        db('student_profiles').count('*').whereRaw('student_profiles.university_id = mu.id').as('student_count'),
        db('master_university_courses').count('*').whereRaw('master_university_courses.university_id = mu.id').as('course_count'),
      )
      .orderBy('mu.name', 'asc')
      .limit(limit)
      .offset(offset),
    base().count({ total: '*' }),
  ]);
  const total = Number((countRows[0] as { total: string | number } | undefined)?.total ?? 0);

  return {
    data: (rows as Array<Record<string, unknown>>).map(mapUniversityRow),
    total,
    page,
    limit,
    totalPages: Math.ceil(total / limit),
  };
}

export async function adminCreateUniversity(adminId: string, dto: CreateUniversityDtoType) {
  try {
    const [row] = await db('master_universities')
      .insert({
        name: dto.name,
        country_id: dto.countryId,
        region_id: dto.regionId ?? null,
        city_id: dto.cityId ?? null,
      })
      .returning('*');
    await logAudit(adminId, 'MASTER_UNIVERSITY_CREATED', { name: dto.name }, 'master_universities', String(row['id']));
    return mapUniversityRow(row as Record<string, unknown>);
  } catch (err) {
    if (isUniqueViolation(err)) throw new AppError(409, 'A university with this name already exists in this country', 'UNIVERSITY_EXISTS');
    throw err;
  }
}

export async function adminUpdateUniversity(adminId: string, id: number, dto: UpdateUniversityDtoType) {
  const existing = await db('master_universities').where({ id }).first();
  if (!existing) throw new AppError(404, 'University not found', 'UNIVERSITY_NOT_FOUND');

  const updates: Record<string, unknown> = { updated_at: db.fn.now() };
  if (dto.name !== undefined) updates['name'] = dto.name;
  if (dto.countryId !== undefined) updates['country_id'] = dto.countryId;
  if (dto.regionId !== undefined) updates['region_id'] = dto.regionId;
  if (dto.cityId !== undefined) updates['city_id'] = dto.cityId;

  try {
    const [row] = await db('master_universities').where({ id }).update(updates).returning('*');
    await logAudit(adminId, 'MASTER_UNIVERSITY_UPDATED', { fields: Object.keys(dto) }, 'master_universities', String(id));
    return mapUniversityRow(row as Record<string, unknown>);
  } catch (err) {
    if (isUniqueViolation(err)) throw new AppError(409, 'A university with this name already exists in this country', 'UNIVERSITY_EXISTS');
    throw err;
  }
}

/** Blocked while any student profile references it — the FK would silently
 * null those students' university otherwise. */
export async function adminDeleteUniversity(adminId: string, id: number) {
  const existing = await db('master_universities').where({ id }).first();
  if (!existing) throw new AppError(404, 'University not found', 'UNIVERSITY_NOT_FOUND');

  const [{ total }] = await db('student_profiles').where({ university_id: id }).count({ total: '*' });
  if (Number(total) > 0) {
    throw new AppError(409, `This university is used by ${total} student profile(s) and cannot be deleted`, 'UNIVERSITY_IN_USE');
  }

  await db('master_universities').where({ id }).delete();
  await logAudit(adminId, 'MASTER_UNIVERSITY_DELETED', { name: existing['name'] }, 'master_universities', String(id));
  return { message: 'University deleted' };
}

// ── University ↔ Course links (Country → … → University → Course → Level) ──
export async function adminListUniversityCourses(universityId: number) {
  const university = await db('master_universities').where({ id: universityId }).first();
  if (!university) throw new AppError(404, 'University not found', 'UNIVERSITY_NOT_FOUND');
  const rows = await db('master_university_courses as muc')
    .join('master_courses as mc', 'muc.course_id', 'mc.id')
    .where('muc.university_id', universityId)
    .orderBy('mc.name', 'asc')
    .select('muc.id', 'muc.course_id', 'mc.name as course_name', 'muc.study_level');
  return {
    data: (rows as Array<Record<string, unknown>>).map((r) => ({
      id: r['id'], courseId: r['course_id'], courseName: r['course_name'], studyLevel: r['study_level'],
    })),
  };
}

export async function adminLinkUniversityCourse(adminId: string, universityId: number, dto: LinkUniversityCourseDtoType) {
  const [university, course] = await Promise.all([
    db('master_universities').where({ id: universityId }).first(),
    db('master_courses').where({ id: dto.courseId }).first(),
  ]);
  if (!university) throw new AppError(404, 'University not found', 'UNIVERSITY_NOT_FOUND');
  if (!course) throw new AppError(404, 'Course not found', 'COURSE_NOT_FOUND');
  try {
    const [row] = await db('master_university_courses')
      .insert({ university_id: universityId, course_id: dto.courseId, study_level: dto.studyLevel ?? null })
      .returning('*');
    await logAudit(adminId, 'MASTER_UNIVERSITY_COURSE_LINKED',
      { universityId, courseId: dto.courseId, studyLevel: dto.studyLevel ?? null }, 'master_university_courses', String(row['id']));
    return { id: row['id'], courseId: row['course_id'], courseName: course['name'], studyLevel: row['study_level'] };
  } catch (err) {
    if (isUniqueViolation(err)) throw new AppError(409, 'This course is already linked at this study level', 'UNIVERSITY_COURSE_EXISTS');
    throw err;
  }
}

export async function adminUnlinkUniversityCourse(adminId: string, linkId: number) {
  const existing = await db('master_university_courses').where({ id: linkId }).first();
  if (!existing) throw new AppError(404, 'Link not found', 'UNIVERSITY_COURSE_NOT_FOUND');
  await db('master_university_courses').where({ id: linkId }).delete();
  await logAudit(adminId, 'MASTER_UNIVERSITY_COURSE_UNLINKED',
    { universityId: existing['university_id'], courseId: existing['course_id'] }, 'master_university_courses', String(linkId));
  return { message: 'Course unlinked' };
}

export async function adminListCourses(query: AdminListCoursesQueryDtoType) {
  const { page, limit, search } = query;
  const offset = (page - 1) * limit;

  const base = () => {
    const qb = db('master_courses as mc');
    if (search) qb.whereILike('mc.name', `%${escapeLike(search)}%`);
    return qb;
  };

  const [rows, countRows] = await Promise.all([
    base()
      .select(
        'mc.*',
        db('student_profiles').count('*').whereRaw('student_profiles.course = mc.name').as('student_count'),
      )
      .orderBy('mc.name', 'asc')
      .limit(limit)
      .offset(offset),
    base().count({ total: '*' }),
  ]);
  const total = Number((countRows[0] as { total: string | number } | undefined)?.total ?? 0);

  return {
    data: (rows as Array<Record<string, unknown>>).map((r) => ({
      id: r['id'],
      name: r['name'],
      studentCount: Number(r['student_count'] ?? 0),
      createdAt: r['created_at'],
      updatedAt: r['updated_at'],
    })),
    total,
    page,
    limit,
    totalPages: Math.ceil(total / limit),
  };
}

export async function adminCreateCourse(adminId: string, dto: CreateCourseDtoType) {
  try {
    const [row] = await db('master_courses').insert({ name: dto.name }).returning('*');
    await logAudit(adminId, 'MASTER_COURSE_CREATED', { name: dto.name }, 'master_courses', String(row['id']));
    return { id: row['id'], name: row['name'], studentCount: 0 };
  } catch (err) {
    if (isUniqueViolation(err)) throw new AppError(409, 'A course with this name already exists', 'COURSE_EXISTS');
    throw err;
  }
}

export async function adminUpdateCourse(adminId: string, id: number, dto: CreateCourseDtoType) {
  const existing = await db('master_courses').where({ id }).first();
  if (!existing) throw new AppError(404, 'Course not found', 'COURSE_NOT_FOUND');
  try {
    const [row] = await db('master_courses').where({ id }).update({ name: dto.name, updated_at: db.fn.now() }).returning('*');
    await logAudit(adminId, 'MASTER_COURSE_UPDATED', { from: existing['name'], to: dto.name }, 'master_courses', String(id));
    return { id: row['id'], name: row['name'] };
  } catch (err) {
    if (isUniqueViolation(err)) throw new AppError(409, 'A course with this name already exists', 'COURSE_EXISTS');
    throw err;
  }
}

/** Student profiles store the course as free text (not an FK), so deleting
 * a course only removes it from the registration picker. */
export async function adminDeleteCourse(adminId: string, id: number) {
  const existing = await db('master_courses').where({ id }).first();
  if (!existing) throw new AppError(404, 'Course not found', 'COURSE_NOT_FOUND');
  await db('master_courses').where({ id }).delete();
  await logAudit(adminId, 'MASTER_COURSE_DELETED', { name: existing['name'] }, 'master_courses', String(id));
  return { message: 'Course deleted' };
}

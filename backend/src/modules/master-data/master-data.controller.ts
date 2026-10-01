import { Request, Response, NextFunction } from 'express';
import * as masterDataService from './master-data.service';
import {
  AdminListUniversitiesQueryDto,
  CreateUniversityDto,
  UpdateUniversityDto,
  AdminListCoursesQueryDto,
  CreateCourseDto,
  UpdateCourseDto,
  LinkUniversityCourseDto,
} from './master-data.dto';

// Admin-only handlers (Student Module ▸ Master Data). The public lookup
// endpoints stay inline in master-data.router.ts.

function idParam(req: Request): number {
  return Number(req.params['id']);
}

export async function adminListUniversities(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const query = AdminListUniversitiesQueryDto.parse(req.query);
    res.json(await masterDataService.adminListUniversities(query));
  } catch (err) { next(err); }
}

export async function adminCreateUniversity(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const body = CreateUniversityDto.parse(req.body);
    res.status(201).json(await masterDataService.adminCreateUniversity(req.user!.sub, body));
  } catch (err) { next(err); }
}

export async function adminUpdateUniversity(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const body = UpdateUniversityDto.parse(req.body);
    res.json(await masterDataService.adminUpdateUniversity(req.user!.sub, idParam(req), body));
  } catch (err) { next(err); }
}

export async function adminDeleteUniversity(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    res.json(await masterDataService.adminDeleteUniversity(req.user!.sub, idParam(req)));
  } catch (err) { next(err); }
}

export async function adminListUniversityCourses(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    res.json(await masterDataService.adminListUniversityCourses(idParam(req)));
  } catch (err) { next(err); }
}

export async function adminLinkUniversityCourse(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const body = LinkUniversityCourseDto.parse(req.body);
    res.status(201).json(await masterDataService.adminLinkUniversityCourse(req.user!.sub, idParam(req), body));
  } catch (err) { next(err); }
}

export async function adminUnlinkUniversityCourse(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    res.json(await masterDataService.adminUnlinkUniversityCourse(req.user!.sub, idParam(req)));
  } catch (err) { next(err); }
}

export async function adminListCourses(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const query = AdminListCoursesQueryDto.parse(req.query);
    res.json(await masterDataService.adminListCourses(query));
  } catch (err) { next(err); }
}

export async function adminCreateCourse(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const body = CreateCourseDto.parse(req.body);
    res.status(201).json(await masterDataService.adminCreateCourse(req.user!.sub, body));
  } catch (err) { next(err); }
}

export async function adminUpdateCourse(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const body = UpdateCourseDto.parse(req.body);
    res.json(await masterDataService.adminUpdateCourse(req.user!.sub, idParam(req), body));
  } catch (err) { next(err); }
}

export async function adminDeleteCourse(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    res.json(await masterDataService.adminDeleteCourse(req.user!.sub, idParam(req)));
  } catch (err) { next(err); }
}

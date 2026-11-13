import { Router } from 'express';
import { Request, Response, NextFunction } from 'express';
import * as masterDataService from './master-data.service';
import * as ctrl from './master-data.controller';
import { authenticate } from '../../middleware/authenticate';
import { authorize } from '../../middleware/authorize';

const router = Router();

// GET /api/master-data/countries — public, no auth
router.get('/countries', async (_req: Request, res: Response, next: NextFunction) => {
  try {
    const result = await masterDataService.getCountries();
    res.json(result);
  } catch (err) {
    next(err);
  }
});

// GET /api/master-data/states?countryId=1 — public, no auth
router.get('/states', async (req: Request, res: Response, next: NextFunction) => {
  try {
    const countryId = Number(req.query['countryId']);
    if (!countryId || isNaN(countryId)) {
      res.status(400).json({ success: false, message: 'countryId query param is required' });
      return;
    }
    const result = await masterDataService.getStates(countryId);
    res.json(result);
  } catch (err) {
    next(err);
  }
});

// GET /api/master-data/cities?stateId=5 — public, no auth
router.get('/cities', async (req: Request, res: Response, next: NextFunction) => {
  try {
    const stateId = Number(req.query['stateId']);
    if (!stateId || isNaN(stateId)) {
      res.status(400).json({ success: false, message: 'stateId query param is required' });
      return;
    }
    const result = await masterDataService.getCities(stateId);
    res.json(result);
  } catch (err) {
    next(err);
  }
});

// GET /api/master-data/universities?countryId=1&regionId=5 — public, no auth
router.get('/universities', async (req: Request, res: Response, next: NextFunction) => {
  try {
    const countryId = Number(req.query['countryId']);
    if (!countryId || isNaN(countryId)) {
      res.status(400).json({ success: false, message: 'countryId query param is required' });
      return;
    }
    const regionIdRaw = req.query['regionId'];
    const regionId = regionIdRaw ? Number(regionIdRaw) : undefined;
    const cityIdRaw = req.query['cityId'];
    const cityId = cityIdRaw ? Number(cityIdRaw) : undefined;
    const result = await masterDataService.getUniversities(countryId, regionId, cityId);
    res.json(result);
  } catch (err) {
    next(err);
  }
});

// GET /api/master-data/courses — public, no auth
router.get('/courses', async (req: Request, res: Response, next: NextFunction) => {
  try {
    const universityId = Number(req.query['universityId']) || undefined;
    const studyLevel = typeof req.query['studyLevel'] === 'string' ? req.query['studyLevel'] : undefined;
    const result = await masterDataService.getCourses(universityId, studyLevel);
    res.json(result);
  } catch (err) {
    next(err);
  }
});

// GET /api/master-data/interests — public, no auth
router.get('/interests', async (_req: Request, res: Response, next: NextFunction) => {
  try {
    const result = await masterDataService.getInterests();
    res.json(result);
  } catch (err) {
    next(err);
  }
});

// Admin — Universities & Courses CRUD (Student Module ▸ Master Data).
// Per-route auth since every other route in this file is public.
const admin = [authenticate, authorize('ADMIN', 'SUPER_ADMIN')];
router.get('/admin/universities', ...admin, ctrl.adminListUniversities);
router.post('/admin/universities', ...admin, ctrl.adminCreateUniversity);
router.patch('/admin/universities/:id', ...admin, ctrl.adminUpdateUniversity);
router.delete('/admin/universities/:id', ...admin, ctrl.adminDeleteUniversity);
router.get('/admin/universities/:id/courses', ...admin, ctrl.adminListUniversityCourses);
router.post('/admin/universities/:id/courses', ...admin, ctrl.adminLinkUniversityCourse);
router.delete('/admin/university-courses/:id', ...admin, ctrl.adminUnlinkUniversityCourse);
router.get('/admin/courses', ...admin, ctrl.adminListCourses);
router.post('/admin/courses', ...admin, ctrl.adminCreateCourse);
router.patch('/admin/courses/:id', ...admin, ctrl.adminUpdateCourse);
router.delete('/admin/courses/:id', ...admin, ctrl.adminDeleteCourse);

export default router;

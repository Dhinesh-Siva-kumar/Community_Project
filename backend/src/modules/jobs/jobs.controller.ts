import { Request, Response, NextFunction } from 'express';
import { CreateJobDto, UpdateJobDto, ListJobsQueryDto, ListPendingJobsQueryDto, RejectJobDto, RequestMoreInfoJobDto } from './jobs.dto';
import * as jobsService from './jobs.service';
import { FileValidationService } from '../../services/file-validation.service';
import { saveBufferToFile } from '../../services/upload-storage.service';
import { isAdminRole } from '../../common/roles';

export async function create(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const files = (req.files as { [fieldname: string]: Express.Multer.File[] } | undefined) ?? {};
    const logoFiles = files['logo'] ?? [];
    const imageFiles = files['images'] ?? [];

    // Validate logo file if present
    if (logoFiles.length > 0) {
      const logoValidation = await FileValidationService.validateMulterFile(logoFiles[0]);
      if (!logoValidation.valid) {
        res.status(400).json({
          message: 'Logo validation failed',
          error: logoValidation.error,
        });
        return;
      }
    }

    // Validate gallery images if present
    if (imageFiles.length > 0) {
      const imagesValidation = await FileValidationService.validateMulterFiles(imageFiles);
      if (!imagesValidation.valid) {
        res.status(400).json({
          message: 'Image validation failed',
          errors: imagesValidation.invalidFiles,
        });
        return;
      }
    }

    const rawBody = { ...req.body };

    // Save and extract company logo (single file under 'logo' field)
    if (logoFiles.length) {
      const logoFilename = await saveBufferToFile(logoFiles[0].buffer, logoFiles[0].originalname, 'jobs');
      rawBody['companyLogo'] = `/uploads/${logoFilename}`;
    }

    // Save and extract job gallery images (multiple files under 'images' field)
    if (imageFiles.length) {
      const imageFilenames = await Promise.all(
        imageFiles.map((f) => saveBufferToFile(f.buffer, f.originalname, 'jobs'))
      );
      rawBody['images'] = imageFilenames.map((f) => `/uploads/${f}`);
    }

    const body = CreateJobDto.parse(rawBody);
    const result = await jobsService.create(body, req.user!.sub);
    res.status(201).json(result);
  } catch (err) { next(err); }
}

export async function findAll(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const query = ListJobsQueryDto.parse(req.query);
    const skipActiveFilter = isAdminRole(req.user?.role);
    const result = await jobsService.findAll({ ...query, skipActiveFilter, viewerId: req.user?.sub });
    res.json(result);
  } catch (err) { next(err); }
}

export async function findMine(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const query = ListJobsQueryDto.parse(req.query);
    const result = await jobsService.findAll({ ...query, userId: req.user!.sub, skipActiveFilter: true });
    res.json(result);
  } catch (err) { next(err); }
}

export async function getSavedJobs(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const query = ListJobsQueryDto.parse(req.query);
    const result = await jobsService.findAll({ ...query, savedByUserId: req.user!.sub, viewerId: req.user!.sub });
    res.json(result);
  } catch (err) { next(err); }
}

export async function saveJob(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const result = await jobsService.saveJob(req.params['id'] as string, req.user!.sub);
    res.json(result);
  } catch (err) { next(err); }
}

export async function unsaveJob(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const result = await jobsService.unsaveJob(req.params['id'] as string, req.user!.sub);
    res.json(result);
  } catch (err) { next(err); }
}

export async function expressInterest(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const result = await jobsService.expressInterest(req.params['id'] as string, req.user!.sub);
    res.json(result);
  } catch (err) { next(err); }
}

export async function withdrawInterest(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const result = await jobsService.withdrawInterest(req.params['id'] as string, req.user!.sub);
    res.json(result);
  } catch (err) { next(err); }
}

export async function findPending(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const query = ListPendingJobsQueryDto.parse(req.query);
    const result = await jobsService.findPendingOnly(query);
    res.json(result);
  } catch (err) { next(err); }
}

export async function getPendingCount(_req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const result = await jobsService.countPending();
    res.json(result);
  } catch (err) { next(err); }
}

export async function approve(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const result = await jobsService.approve(req.params['id'] as string, req.user!.sub);
    res.json(result);
  } catch (err) { next(err); }
}

export async function reject(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const { reason } = RejectJobDto.parse(req.body ?? {});
    const result = await jobsService.reject(req.params['id'] as string, req.user!.sub, reason);
    res.json(result);
  } catch (err) { next(err); }
}

export async function requestMoreInfo(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const { reason } = RequestMoreInfoJobDto.parse(req.body ?? {});
    const result = await jobsService.requestMoreInfo(req.params['id'] as string, req.user!.sub, reason);
    res.json(result);
  } catch (err) { next(err); }
}

export async function findOne(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const result = await jobsService.findOne(req.params['id'] as string, req.user?.sub, req.user?.role);
    res.json(result);
  } catch (err) { next(err); }
}

export async function update(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const files = (req.files as { [fieldname: string]: Express.Multer.File[] } | undefined) ?? {};
    const logoFiles = files['logo'] ?? [];
    const imageFiles = files['images'] ?? [];

    // Validate logo file if present
    if (logoFiles.length > 0) {
      const logoValidation = await FileValidationService.validateMulterFile(logoFiles[0]);
      if (!logoValidation.valid) {
        res.status(400).json({
          message: 'Logo validation failed',
          error: logoValidation.error,
        });
        return;
      }
    }

    // Validate gallery images if present
    if (imageFiles.length > 0) {
      const imagesValidation = await FileValidationService.validateMulterFiles(imageFiles);
      if (!imagesValidation.valid) {
        res.status(400).json({
          message: 'Image validation failed',
          errors: imagesValidation.invalidFiles,
        });
        return;
      }
    }

    const rawBody = { ...req.body };

    // Save and extract company logo if provided
    if (logoFiles.length) {
      const logoFilename = await saveBufferToFile(logoFiles[0].buffer, logoFiles[0].originalname, 'jobs');
      rawBody['companyLogo'] = `/uploads/${logoFilename}`;
    }

    // Save and extract gallery images if provided
    if (imageFiles.length) {
      const imageFilenames = await Promise.all(
        imageFiles.map((f) => saveBufferToFile(f.buffer, f.originalname, 'jobs'))
      );
      rawBody['images'] = imageFilenames.map((f) => `/uploads/${f}`);
    }

    const body = UpdateJobDto.parse(rawBody);
    const result = await jobsService.update(req.params['id'] as string, body, req.user!.sub);
    res.json(result);
  } catch (err) { next(err); }
}

export async function deleteJob(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const result = await jobsService.deleteJob(req.params['id'] as string, req.user!.sub);
    res.json(result);
  } catch (err) { next(err); }
}

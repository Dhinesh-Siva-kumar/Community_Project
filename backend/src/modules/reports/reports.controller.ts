import { paramId } from '../../common/dto/params';
import { Request, Response, NextFunction } from 'express';
import { CreateReportDto, AdminListReportsQueryDto, AdminResolveReportDto } from './reports.dto';
import * as reportsService from './reports.service';

export async function create(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const dto = CreateReportDto.parse(req.body);
    const report = await reportsService.createReport(req.user!.sub, dto);
    res.status(201).json(report);
  } catch (err) { next(err); }
}

export async function getPendingCount(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const result = await reportsService.countPending();
    res.json(result);
  } catch (err) { next(err); }
}

export async function list(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const query = AdminListReportsQueryDto.parse(req.query);
    const result = await reportsService.adminListReports(query);
    res.json(result);
  } catch (err) { next(err); }
}

export async function resolve(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const dto = AdminResolveReportDto.parse(req.body);
    const result = await reportsService.adminResolveReport(paramId(req), req.user!.sub, dto, req.user!.role);
    res.json(result);
  } catch (err) { next(err); }
}

import { Request, Response, NextFunction } from 'express';
import { ContactDto } from './contact.dto';
import * as contactService from './contact.service';

export async function create(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    const dto = ContactDto.parse(req.body);
    const result = await contactService.create(dto, {
      ip: req.ip,
      userAgent: req.get('user-agent'),
    });
    res.status(201).json(result);
  } catch (err) { next(err); }
}

import { Request, Response, NextFunction } from 'express';
import { AppError } from '../../middleware/errorHandler';
import { env } from '../../config/env';
import { GrammarDto } from './writing.dto';
import * as writingService from './writing.service';

export async function grammar(req: Request, res: Response, next: NextFunction): Promise<void> {
  try {
    if (!env.OPENAI_API_KEY) {
      throw new AppError(503, 'Grammar check is not configured', 'WRITING_UNAVAILABLE');
    }
    const { text } = GrammarDto.parse(req.body);
    res.json(await writingService.fixGrammar(text));
  } catch (err) { next(err); }
}

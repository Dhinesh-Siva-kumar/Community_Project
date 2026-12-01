import { z } from 'zod';

export const GrammarDto = z.object({
  text: z.string().trim().min(1).max(1000),
});

export type GrammarDtoType = z.infer<typeof GrammarDto>;

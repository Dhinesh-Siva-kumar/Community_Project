import { AppError } from '../../middleware/errorHandler';
import { generateText } from '../../services/openai.service';

function buildPrompt(text: string): string {
  return [
    'Correct the grammar and spelling of the following text. Keep the same language and meaning.',
    'Do not rephrase, shorten, expand, or change the tone. Return ONLY the corrected text, with no commentary, no quotes, and no markdown.',
    'If the text is already correct, return it unchanged.',
    '',
    'Text:',
    text,
  ].join('\n');
}

/** Returns the corrected text and whether it actually changed. Throws 502 if the AI call fails outright. */
export async function fixGrammar(text: string): Promise<{ corrected: string; changed: boolean }> {
  const raw = await generateText(buildPrompt(text));
  if (raw === null) throw new AppError(502, 'Grammar check failed, please try again', 'WRITING_FAILED');
  const corrected = raw.trim();
  return { corrected, changed: corrected !== text.trim() };
}

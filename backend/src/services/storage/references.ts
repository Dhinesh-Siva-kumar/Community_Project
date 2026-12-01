import type { Knex } from 'knex';
import { publicRefFromPath } from './keys';
import type { ObjectRef } from './types';

/** Every database column that names a stored file, so a migration can be checked against what the app uses. */

export interface FileReference {
  /** `table.column` */
  source: string;
  ref: ObjectRef;
}

type Row = Record<string, unknown>;

/** Columns holding public `/uploads/...` paths or private `chat-private/<file>` references. */
const PATH_COLUMNS: Array<[table: string, column: string]> = [
  ['users', 'avatar'],
  ['communities', 'image'],
  ['posts', 'images'],
  ['posts', 'video'],
  ['businesses', 'logo'],
  ['businesses', 'images'],
  ['businesses', 'menu_images'],
  ['businesses', 'card_images'],
  ['jobs', 'images'],
  ['jobs', 'company_logo'],
  ['events', 'images'],
  ['student_profiles', 'photo_url'],
  ['chat_messages', 'attachment_url'],
  ['community_chat_messages', 'attachment_url'],
];

/** External URLs and empty values name nothing of ours and yield null. */
function refFromValue(value: unknown): ObjectRef | null {
  if (typeof value !== 'string') return null;
  if (value.startsWith('chat-private/')) {
    return { scope: 'private', key: `chat/${value.slice('chat-private/'.length)}` };
  }
  return publicRefFromPath(value);
}

/**
 * `upload_ownership` is left out on purpose: its rows outlive deleted files, and the
 * files it still has are covered by the disk-to-bucket comparison.
 */
export async function collectFileReferences(db: Knex): Promise<FileReference[]> {
  const found: FileReference[] = [];

  for (const [table, column] of PATH_COLUMNS) {
    const rows = (await db(table).whereNotNull(column).select(column)) as Row[];
    for (const row of rows) {
      const value = row[column];
      for (const item of Array.isArray(value) ? value : [value]) {
        const ref = refFromValue(item);
        if (ref) found.push({ source: `${table}.${column}`, ref });
      }
    }
  }

  const documents = (await db('student_profiles')
    .whereNotNull('verification_document')
    .select('user_id', 'verification_document')) as Row[];
  for (const row of documents) {
    const key = `student-verification/${row['user_id'] as string}/${row['verification_document'] as string}`;
    found.push({ source: 'student_profiles.verification_document', ref: { scope: 'private', key } });
  }

  const reels = (await db('reels').select('source_file', 'video_file', 'cover_file', 'is_public_media')) as Row[];
  for (const reel of reels) {
    if (reel['source_file']) {
      found.push({ source: 'reels.source_file', ref: { scope: 'private', key: `reels/source/${reel['source_file'] as string}` } });
    }
    for (const column of ['video_file', 'cover_file'] as const) {
      const file = reel[column] as string | null;
      if (!file) continue;
      const ref: ObjectRef = reel['is_public_media']
        ? { scope: 'public', key: `reels/${file}` }
        : { scope: 'private', key: `reels/media/${file}` };
      found.push({ source: `reels.${column}`, ref });
    }
  }

  const tracks = (await db('reel_tracks').select('file_name')) as Row[];
  for (const track of tracks) {
    found.push({ source: 'reel_tracks.file_name', ref: { scope: 'public', key: `reel-tracks/${track['file_name'] as string}` } });
  }

  return found;
}

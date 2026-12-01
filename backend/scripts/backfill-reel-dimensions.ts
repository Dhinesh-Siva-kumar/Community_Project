import 'dotenv/config';
import db from '../src/config/db';
import { mediaRef } from '../src/services/reel-storage.service';
import { storage, ObjectNotFoundError } from '../src/services/storage';
import { probe } from '../src/modules/reels/reels.processing';

/**
 * Backfills reels.width/height/source_width/source_height/aspect_ratio for
 * rows created before those columns existed, by re-probing the already
 * processed video file (the same probe() the transcode worker uses, so
 * rotation handling matches).
 *
 * Run with: npm run backfill:reel-dimensions -- [--confirm]
 *
 * Without --confirm it is a dry run: prints what would change and exits
 * untouched. Safe to re-run — only rows still missing width/height/aspect are
 * considered, and a missing file is skipped (reported), not an error.
 */

interface ReelRow {
  id: string;
  video_file: string | null;
  is_public_media: boolean;
}

async function main(): Promise<void> {
  const confirm = process.argv.includes('--confirm');

  const reels: ReelRow[] = await db('reels')
    .whereNull('deleted_at')
    .whereNotNull('video_file')
    .where((qb) => qb.whereNull('width').orWhereNull('height').orWhereNull('aspect_ratio'))
    .select('id', 'video_file', 'is_public_media');

  console.log(`Found ${reels.length} reel(s) missing dimension data.`);

  let updated = 0;
  let missingFile = 0;
  let probeFailed = 0;

  for (const reel of reels) {
    const ref = mediaRef(reel.video_file as string, !!reel.is_public_media);

    try {
      const info = await storage.withLocalFile(ref, probe);
      const aspectRatio = info.height > 0 ? info.width / info.height : null;
      console.log(`  ${reel.id}: ${info.width}x${info.height} (aspect ${aspectRatio?.toFixed(4) ?? 'n/a'})`);

      if (confirm) {
        await db('reels')
          .where({ id: reel.id })
          .update({ width: info.width, height: info.height, aspect_ratio: aspectRatio, updated_at: db.fn.now() });
      }
      updated++;
    } catch (err) {
      if (err instanceof ObjectNotFoundError) {
        console.warn(`  [skip] ${reel.id}: file not found (${ref.scope}/${ref.key})`);
        missingFile++;
        continue;
      }
      console.warn(`  [skip] ${reel.id}: probe failed (${err instanceof Error ? err.message : String(err)})`);
      probeFailed++;
    }
  }

  console.log(
    `\n${confirm ? 'Updated' : 'Would update'} ${updated} reel(s); ` +
    `${missingFile} missing file(s), ${probeFailed} probe failure(s).`,
  );
  if (!confirm) console.log('Dry run only — re-run with --confirm to write changes.');
}

main()
  .then(() => process.exit(0))
  .catch((err) => {
    console.error('Reel dimension backfill failed:', err);
    process.exit(1);
  });

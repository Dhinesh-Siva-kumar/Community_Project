import { Knex } from 'knex';

/**
 * `width`/`height` already describe the processed output. These record the
 * pre-transcode source shape (now that the original upload is kept — see
 * reels.processing.ts) and denormalise the processed aspect ratio so feeds and
 * the shared-reel chat card can branch on it without a division or a
 * two-column null check.
 */
export async function up(knex: Knex): Promise<void> {
  if (!(await knex.schema.hasColumn('reels', 'source_width'))) {
    await knex.schema.alterTable('reels', (t) => {
      t.integer('source_width').nullable();
      t.integer('source_height').nullable();
      t.decimal('aspect_ratio', 6, 4).nullable();
    });
  }
}

export async function down(knex: Knex): Promise<void> {
  if (await knex.schema.hasColumn('reels', 'source_width')) {
    await knex.schema.alterTable('reels', (t) => {
      t.dropColumn('source_width');
      t.dropColumn('source_height');
      t.dropColumn('aspect_ratio');
    });
  }
}

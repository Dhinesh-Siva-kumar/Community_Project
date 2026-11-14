import { Knex } from 'knex';

/**
 * Licence credit for a track (e.g. Creative Commons "By Attribution" tracks
 * require the author, source and licence to be shown). Copied onto the reel
 * like title/artist, so the credit survives the track being removed.
 */
export async function up(knex: Knex): Promise<void> {
  if (!(await knex.schema.hasColumn('reel_tracks', 'credit'))) {
    await knex.schema.alterTable('reel_tracks', (t) => {
      t.string('credit', 400).nullable();
    });
  }
  if (!(await knex.schema.hasColumn('reels', 'track_credit'))) {
    await knex.schema.alterTable('reels', (t) => {
      t.string('track_credit', 400).nullable();
    });
  }
}

export async function down(knex: Knex): Promise<void> {
  if (await knex.schema.hasColumn('reels', 'track_credit')) {
    await knex.schema.alterTable('reels', (t) => t.dropColumn('track_credit'));
  }
  if (await knex.schema.hasColumn('reel_tracks', 'credit')) {
    await knex.schema.alterTable('reel_tracks', (t) => t.dropColumn('credit'));
  }
}

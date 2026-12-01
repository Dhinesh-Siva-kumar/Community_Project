import { Knex } from 'knex';

/**
 * Where a track came from and under what licence it may be used. Both are
 * nullable for existing rows — they show up as "Needs licence info" in the
 * admin UI (reels.tracks.ts::format) until an admin fills them in via an edit.
 */
export async function up(knex: Knex): Promise<void> {
  if (!(await knex.schema.hasColumn('reel_tracks', 'source'))) {
    await knex.schema.alterTable('reel_tracks', (t) => {
      t.string('source', 200).nullable();
    });
  }
  if (!(await knex.schema.hasColumn('reel_tracks', 'licence_type'))) {
    await knex.schema.alterTable('reel_tracks', (t) => {
      t.string('licence_type', 20).nullable();
    });
    await knex.raw(`
      ALTER TABLE reel_tracks
      ADD CONSTRAINT reel_tracks_licence_type_check
      CHECK (licence_type IS NULL OR licence_type IN ('ORIGINAL', 'ROYALTY_FREE', 'CC_BY', 'PURCHASED'))
    `);
  }
}

export async function down(knex: Knex): Promise<void> {
  if (await knex.schema.hasColumn('reel_tracks', 'licence_type')) {
    await knex.raw('ALTER TABLE reel_tracks DROP CONSTRAINT IF EXISTS reel_tracks_licence_type_check');
    await knex.schema.alterTable('reel_tracks', (t) => t.dropColumn('licence_type'));
  }
  if (await knex.schema.hasColumn('reel_tracks', 'source')) {
    await knex.schema.alterTable('reel_tracks', (t) => t.dropColumn('source'));
  }
}

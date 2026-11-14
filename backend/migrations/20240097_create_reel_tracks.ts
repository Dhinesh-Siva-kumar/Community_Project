import { Knex } from 'knex';

/**
 * Background music for reels.
 *
 * `reel_tracks` is an admin-curated, licensed / royalty-free library; members
 * can only pick from it (there is no member audio upload). The chosen track is
 * mixed into the video by the processing worker, so the published MP4 already
 * contains the music — the columns on `reels` only remember what was chosen
 * (and let the feed show "♪ title · artist"). Title/artist are copied onto the
 * reel so renaming or removing a track later never changes a published reel.
 */
export async function up(knex: Knex): Promise<void> {
  if (!(await knex.schema.hasTable('reel_tracks'))) {
    await knex.schema.createTable('reel_tracks', (t) => {
      t.uuid('id').primary().defaultTo(knex.raw('gen_random_uuid()'));
      t.string('title', 120).notNullable();
      t.string('artist', 120).notNullable();
      t.string('mood', 40).nullable();
      t.integer('duration_ms').notNullable();
      t.string('file_name', 80).notNullable();
      t.boolean('is_active').notNullable().defaultTo(true);
      t.uuid('created_by').nullable().references('id').inTable('users').onDelete('SET NULL');
      t.timestamp('deleted_at').nullable();
      t.timestamps(true, true);
      t.index(['is_active', 'deleted_at']);
    });
  }

  if (!(await knex.schema.hasColumn('reels', 'track_id'))) {
    await knex.schema.alterTable('reels', (t) => {
      t.uuid('track_id').nullable().references('id').inTable('reel_tracks').onDelete('SET NULL');
      t.string('track_title', 120).nullable();
      t.string('track_artist', 120).nullable();
      t.integer('track_start_ms').notNullable().defaultTo(0);
      t.smallint('original_volume').notNullable().defaultTo(100);
      t.smallint('music_volume').notNullable().defaultTo(70);
    });
  }
}

export async function down(knex: Knex): Promise<void> {
  if (await knex.schema.hasColumn('reels', 'track_id')) {
    await knex.schema.alterTable('reels', (t) => {
      t.dropColumn('track_id');
      t.dropColumn('track_title');
      t.dropColumn('track_artist');
      t.dropColumn('track_start_ms');
      t.dropColumn('original_volume');
      t.dropColumn('music_volume');
    });
  }
  await knex.schema.dropTableIfExists('reel_tracks');
}

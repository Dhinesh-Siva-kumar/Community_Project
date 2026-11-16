import { Knex } from 'knex';

/**
 * Reels — short vertical videos (max 90s) with their own engagement tables.
 *
 * Lifecycle (`reel_status`):
 *   PROCESSING → the uploaded source is queued/being transcoded by ffmpeg
 *   FAILED     → processing gave up (see reel_processing_jobs.error_code)
 *   DRAFT      → processed and playable by its owner, not yet published
 *   PENDING    → published as PUBLIC, waiting for admin approval
 *   APPROVED   → live (PUBLIC ones are in the feeds; PRIVATE ones owner-only)
 *   REJECTED   → admin rejected it (rejection_reason)
 *   HIDDEN     → admin took an approved reel down without deleting it
 *
 * Media files are stored by FILENAME only. `is_public_media` says where they
 * currently live: the public `/uploads/reels/` folder (only while the reel is
 * APPROVED + PUBLIC) or the private reels directory outside the static root.
 *
 * Counters are denormalised on purpose — feed ranking sorts on them, and
 * recounting six tables per feed row would not scale the way the posts
 * module's COUNT(*)-per-read does.
 */
export async function up(knex: Knex): Promise<void> {
  await knex.raw(`
    DO $$ BEGIN
      CREATE TYPE reel_status AS ENUM ('PROCESSING', 'FAILED', 'DRAFT', 'PENDING', 'APPROVED', 'REJECTED', 'HIDDEN');
    EXCEPTION WHEN duplicate_object THEN NULL; END $$;
  `);
  await knex.raw(`
    DO $$ BEGIN
      CREATE TYPE reel_visibility AS ENUM ('PUBLIC', 'PRIVATE');
    EXCEPTION WHEN duplicate_object THEN NULL; END $$;
  `);
  await knex.raw(`
    DO $$ BEGIN
      CREATE TYPE reel_job_status AS ENUM ('QUEUED', 'RUNNING', 'DONE', 'FAILED');
    EXCEPTION WHEN duplicate_object THEN NULL; END $$;
  `);

  if (!(await knex.schema.hasTable('reel_categories'))) {
    await knex.schema.createTable('reel_categories', (t) => {
      t.increments('id').primary();
      t.string('name', 80).notNullable();
      t.string('slug', 80).notNullable().unique();
      t.boolean('is_active').notNullable().defaultTo(true);
      t.integer('sort_order').notNullable().defaultTo(0);
      t.timestamps(true, true);
    });
  }

  if (!(await knex.schema.hasTable('reels'))) {
    await knex.schema.createTable('reels', (t) => {
      t.uuid('id').primary().defaultTo(knex.raw('gen_random_uuid()'));
      t.uuid('user_id').notNullable().references('id').inTable('users').onDelete('CASCADE');
      t.text('caption').notNullable().defaultTo('');
      t.integer('category_id').nullable().references('id').inTable('reel_categories').onDelete('SET NULL');
      t.string('location', 160).nullable();
      t.specificType('visibility', 'reel_visibility').notNullable().defaultTo('PUBLIC');
      t.specificType('status', 'reel_status').notNullable().defaultTo('PROCESSING');
      t.text('rejection_reason').nullable();

      // Media (filenames only — see the note above).
      t.text('source_file').nullable();
      t.text('video_file').nullable();
      t.text('cover_file').nullable();
      t.boolean('is_public_media').notNullable().defaultTo(false);
      t.integer('duration_ms').nullable();
      t.integer('width').nullable();
      t.integer('height').nullable();
      t.bigInteger('size_bytes').nullable();
      t.boolean('is_muted').notNullable().defaultTo(false);

      t.boolean('is_featured').notNullable().defaultTo(false);
      // Set when the owner pressed Publish while the video was still being
      // processed; the worker then publishes it as soon as it is ready.
      t.boolean('publish_when_ready').notNullable().defaultTo(false);

      t.integer('like_count').notNullable().defaultTo(0);
      t.integer('comment_count').notNullable().defaultTo(0);
      t.integer('save_count').notNullable().defaultTo(0);
      t.integer('view_count').notNullable().defaultTo(0);
      t.integer('share_count').notNullable().defaultTo(0);
      t.integer('completed_count').notNullable().defaultTo(0);
      t.bigInteger('watch_ms_total').notNullable().defaultTo(0);

      t.timestamp('published_at', { useTz: true }).nullable();
      t.timestamp('deleted_at', { useTz: true }).nullable();
      t.timestamps(true, true);

      t.index(['status', 'visibility', 'published_at'], 'reels_feed_idx');
      t.index(['category_id']);
      t.index(['user_id', 'created_at']);
    });
  }

  if (!(await knex.schema.hasTable('reel_likes'))) {
    await knex.schema.createTable('reel_likes', (t) => {
      t.uuid('id').primary().defaultTo(knex.raw('gen_random_uuid()'));
      t.uuid('reel_id').notNullable().references('id').inTable('reels').onDelete('CASCADE');
      t.uuid('user_id').notNullable().references('id').inTable('users').onDelete('CASCADE');
      t.timestamp('created_at', { useTz: true }).notNullable().defaultTo(knex.fn.now());
      t.unique(['reel_id', 'user_id']);
      t.index(['user_id']);
    });
  }

  if (!(await knex.schema.hasTable('reel_saves'))) {
    await knex.schema.createTable('reel_saves', (t) => {
      t.uuid('id').primary().defaultTo(knex.raw('gen_random_uuid()'));
      t.uuid('reel_id').notNullable().references('id').inTable('reels').onDelete('CASCADE');
      t.uuid('user_id').notNullable().references('id').inTable('users').onDelete('CASCADE');
      t.timestamp('created_at', { useTz: true }).notNullable().defaultTo(knex.fn.now());
      t.unique(['reel_id', 'user_id']);
      t.index(['user_id', 'created_at']);
    });
  }

  if (!(await knex.schema.hasTable('reel_comments'))) {
    await knex.schema.createTable('reel_comments', (t) => {
      t.uuid('id').primary().defaultTo(knex.raw('gen_random_uuid()'));
      t.uuid('reel_id').notNullable().references('id').inTable('reels').onDelete('CASCADE');
      t.uuid('user_id').notNullable().references('id').inTable('users').onDelete('CASCADE');
      // Reserved for threaded replies; the first release only writes top-level comments.
      t.uuid('parent_id').nullable().references('id').inTable('reel_comments').onDelete('CASCADE');
      t.text('content').notNullable();
      t.timestamp('deleted_at', { useTz: true }).nullable();
      t.timestamps(true, true);
      t.index(['reel_id', 'created_at']);
    });
  }

  if (!(await knex.schema.hasTable('reel_hashtags'))) {
    await knex.schema.createTable('reel_hashtags', (t) => {
      t.uuid('id').primary().defaultTo(knex.raw('gen_random_uuid()'));
      t.string('tag', 60).notNullable();
      t.string('normalized_tag', 60).notNullable().unique();
      t.timestamp('created_at', { useTz: true }).notNullable().defaultTo(knex.fn.now());
    });
  }

  if (!(await knex.schema.hasTable('reel_hashtag_map'))) {
    await knex.schema.createTable('reel_hashtag_map', (t) => {
      t.uuid('reel_id').notNullable().references('id').inTable('reels').onDelete('CASCADE');
      t.uuid('hashtag_id').notNullable().references('id').inTable('reel_hashtags').onDelete('CASCADE');
      t.primary(['reel_id', 'hashtag_id']);
      t.index(['hashtag_id']);
    });
  }

  if (!(await knex.schema.hasTable('reel_views'))) {
    await knex.schema.createTable('reel_views', (t) => {
      t.uuid('id').primary().defaultTo(knex.raw('gen_random_uuid()'));
      t.uuid('reel_id').notNullable().references('id').inTable('reels').onDelete('CASCADE');
      t.uuid('user_id').nullable().references('id').inTable('users').onDelete('SET NULL');
      // Guests have no user id; the client sends an opaque per-browser id instead.
      t.string('session_id', 64).nullable();
      t.integer('watch_ms').notNullable().defaultTo(0);
      t.boolean('completed').notNullable().defaultTo(false);
      t.timestamp('created_at', { useTz: true }).notNullable().defaultTo(knex.fn.now());
      t.index(['reel_id', 'user_id', 'created_at']);
      t.index(['reel_id', 'session_id', 'created_at']);
      t.index(['user_id', 'created_at']);
    });
  }

  if (!(await knex.schema.hasTable('reel_processing_jobs'))) {
    await knex.schema.createTable('reel_processing_jobs', (t) => {
      t.uuid('id').primary().defaultTo(knex.raw('gen_random_uuid()'));
      t.uuid('reel_id').notNullable().references('id').inTable('reels').onDelete('CASCADE');
      t.specificType('status', 'reel_job_status').notNullable().defaultTo('QUEUED');
      t.integer('attempts').notNullable().defaultTo(0);
      t.string('error_code', 60).nullable();
      t.text('error_detail').nullable();
      // Edit decisions made in the client: trimStartMs, trimEndMs, muted, coverTimeMs.
      t.jsonb('params').notNullable().defaultTo('{}');
      t.timestamp('locked_at', { useTz: true }).nullable();
      t.timestamp('started_at', { useTz: true }).nullable();
      t.timestamp('finished_at', { useTz: true }).nullable();
      t.timestamps(true, true);
      t.index(['status', 'created_at']);
      t.index(['reel_id']);
    });
  }
}

export async function down(knex: Knex): Promise<void> {
  await knex.schema.dropTableIfExists('reel_processing_jobs');
  await knex.schema.dropTableIfExists('reel_views');
  await knex.schema.dropTableIfExists('reel_hashtag_map');
  await knex.schema.dropTableIfExists('reel_hashtags');
  await knex.schema.dropTableIfExists('reel_comments');
  await knex.schema.dropTableIfExists('reel_saves');
  await knex.schema.dropTableIfExists('reel_likes');
  await knex.schema.dropTableIfExists('reels');
  await knex.schema.dropTableIfExists('reel_categories');
  await knex.raw('DROP TYPE IF EXISTS reel_job_status');
  await knex.raw('DROP TYPE IF EXISTS reel_visibility');
  await knex.raw('DROP TYPE IF EXISTS reel_status');
}

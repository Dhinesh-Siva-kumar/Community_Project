import { Knex } from 'knex';

/**
 * Where to keep the frame centered when a reel's source aspect ratio doesn't
 * match the player's 9:16 box (object-fit: cover crops the rest away). A
 * percentage along whichever axis has slack; 50/50 is the previous, implicit
 * center-crop behaviour, so existing reels render exactly as before.
 */
export async function up(knex: Knex): Promise<void> {
  if (!(await knex.schema.hasColumn('reels', 'cover_focus_x'))) {
    await knex.schema.alterTable('reels', (t) => {
      t.smallint('cover_focus_x').notNullable().defaultTo(50);
      t.smallint('cover_focus_y').notNullable().defaultTo(50);
    });
  }
}

export async function down(knex: Knex): Promise<void> {
  if (await knex.schema.hasColumn('reels', 'cover_focus_x')) {
    await knex.schema.alterTable('reels', (t) => {
      t.dropColumn('cover_focus_x');
      t.dropColumn('cover_focus_y');
    });
  }
}

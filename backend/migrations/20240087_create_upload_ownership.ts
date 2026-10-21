import { Knex } from 'knex';

/**
 * upload_ownership — records which user stored each file under /uploads, so a
 * client can only attach files it uploaded itself (or ones already on the
 * record being edited) and cannot point a record at, then delete, someone
 * else's file. Rows are written by saveBufferToFile(); files uploaded before
 * this migration have no row and are only accepted where already referenced.
 */
export async function up(knex: Knex): Promise<void> {
  if (await knex.schema.hasTable('upload_ownership')) return;
  await knex.schema.createTable('upload_ownership', (t) => {
    t.text('path').primary();
    t.uuid('user_id').notNullable().references('id').inTable('users').onDelete('CASCADE');
    t.timestamp('created_at', { useTz: true }).notNullable().defaultTo(knex.fn.now());
    t.index(['user_id']);
  });
}

export async function down(knex: Knex): Promise<void> {
  await knex.schema.dropTableIfExists('upload_ownership');
}

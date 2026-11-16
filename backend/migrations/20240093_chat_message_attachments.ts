import { Knex } from 'knex';

/** Chat messages may carry one image attachment (uploaded through /api/upload, folder `chat`). */
export async function up(knex: Knex): Promise<void> {
  await knex.schema.alterTable('chat_messages', (t) => {
    t.text('attachment_url').nullable();
    t.string('attachment_type', 20).nullable();
    t.text('attachment_name').nullable();
  });
}

export async function down(knex: Knex): Promise<void> {
  await knex.schema.alterTable('chat_messages', (t) => {
    t.dropColumn('attachment_url');
    t.dropColumn('attachment_type');
    t.dropColumn('attachment_name');
  });
}

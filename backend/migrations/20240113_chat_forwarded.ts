import { Knex } from 'knex';

/** chat_messages.forwarded_from_id: set on a message created by Forward, pointing at the original. */
export async function up(knex: Knex): Promise<void> {
  if (!(await knex.schema.hasColumn('chat_messages', 'forwarded_from_id'))) {
    await knex.schema.alterTable('chat_messages', (t) => {
      t.uuid('forwarded_from_id').nullable().references('id').inTable('chat_messages').onDelete('SET NULL');
    });
  }
}

export async function down(knex: Knex): Promise<void> {
  if (await knex.schema.hasColumn('chat_messages', 'forwarded_from_id')) {
    await knex.schema.alterTable('chat_messages', (t) => t.dropColumn('forwarded_from_id'));
  }
}

import { Knex } from 'knex';

/**
 * Preview frame of a chat video, stored with the message as a small `data:image/jpeg;base64,...` URI
 * (about 10 KB at 320 px). Inline on purpose: it never expires like the tokenised stream link does.
 */
export async function up(knex: Knex): Promise<void> {
  await knex.schema.alterTable('chat_messages', (t) => {
    t.text('attachment_thumb').nullable();
  });
}

export async function down(knex: Knex): Promise<void> {
  await knex.schema.alterTable('chat_messages', (t) => {
    t.dropColumn('attachment_thumb');
  });
}

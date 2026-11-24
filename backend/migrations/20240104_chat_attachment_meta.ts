import { Knex } from 'knex';

/**
 * Chat videos and documents: size and MIME type of the attachment. The file itself is stored
 * privately (attachment_url = `chat-private/<file>`) and attachment_type becomes image|video|file.
 */
export async function up(knex: Knex): Promise<void> {
  await knex.schema.alterTable('chat_messages', (t) => {
    t.bigInteger('attachment_size').nullable();
    t.string('attachment_mime', 100).nullable();
  });
}

export async function down(knex: Knex): Promise<void> {
  await knex.schema.alterTable('chat_messages', (t) => {
    t.dropColumn('attachment_size');
    t.dropColumn('attachment_mime');
  });
}

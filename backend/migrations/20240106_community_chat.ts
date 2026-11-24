import { Knex } from 'knex';

/**
 * Community group chat (one room per community):
 *  - communities.chat_enabled: owner/admin switch for the room.
 *  - community_chat_messages: the messages (same attachment columns as chat_messages, plus reply + mentions).
 *  - community_chat_members: per-member state (read cursor for unread/seen-by, mute, chat ban). Rows are created lazily;
 *    a member without a row is treated as "read since joined_at".
 */
export async function up(knex: Knex): Promise<void> {
  if (!(await knex.schema.hasColumn('communities', 'chat_enabled'))) {
    await knex.schema.alterTable('communities', (t) => {
      t.boolean('chat_enabled').notNullable().defaultTo(true);
    });
  }

  if (!(await knex.schema.hasTable('community_chat_messages'))) {
    await knex.schema.createTable('community_chat_messages', (t) => {
      t.uuid('id').primary().defaultTo(knex.raw('gen_random_uuid()'));
      t.uuid('community_id').notNullable().references('id').inTable('communities').onDelete('CASCADE');
      t.uuid('sender_id').notNullable().references('id').inTable('users').onDelete('CASCADE');
      t.text('body').notNullable().defaultTo('');
      t.uuid('reply_to_id').nullable().references('id').inTable('community_chat_messages').onDelete('SET NULL');
      t.specificType('mentions', 'uuid[]').notNullable().defaultTo(knex.raw("'{}'::uuid[]"));
      t.text('attachment_url').nullable();
      t.string('attachment_type', 20).nullable();
      t.text('attachment_name').nullable();
      t.bigInteger('attachment_size').nullable();
      t.string('attachment_mime', 100).nullable();
      t.text('attachment_thumb').nullable();
      t.uuid('shared_reel_id').nullable().references('id').inTable('reels').onDelete('SET NULL');
      t.string('client_message_id', 64).nullable();
      t.timestamp('edited_at', { useTz: true }).nullable();
      t.timestamp('deleted_at', { useTz: true }).nullable();
      t.uuid('deleted_by_id').nullable().references('id').inTable('users').onDelete('SET NULL');
      t.timestamp('created_at', { useTz: true }).notNullable().defaultTo(knex.fn.now());
      t.index(['community_id', 'created_at', 'id'], 'community_chat_messages_room_idx');
    });
    await knex.raw(
      `CREATE UNIQUE INDEX community_chat_messages_client_uniq
         ON community_chat_messages (community_id, sender_id, client_message_id)
         WHERE client_message_id IS NOT NULL`,
    );
  }

  if (!(await knex.schema.hasTable('community_chat_members'))) {
    await knex.schema.createTable('community_chat_members', (t) => {
      t.uuid('community_id').notNullable().references('id').inTable('communities').onDelete('CASCADE');
      t.uuid('user_id').notNullable().references('id').inTable('users').onDelete('CASCADE');
      t.timestamp('last_read_at', { useTz: true }).nullable();
      t.uuid('last_read_message_id').nullable();
      t.boolean('muted').notNullable().defaultTo(false);
      t.timestamp('chat_banned_at', { useTz: true }).nullable();
      t.uuid('chat_banned_by').nullable().references('id').inTable('users').onDelete('SET NULL');
      t.timestamp('updated_at', { useTz: true }).notNullable().defaultTo(knex.fn.now());
      t.primary(['community_id', 'user_id']);
      t.index(['user_id']);
    });
  }
}

export async function down(knex: Knex): Promise<void> {
  await knex.schema.dropTableIfExists('community_chat_members');
  await knex.schema.dropTableIfExists('community_chat_messages');
  if (await knex.schema.hasColumn('communities', 'chat_enabled')) {
    await knex.schema.alterTable('communities', (t) => t.dropColumn('chat_enabled'));
  }
}

import { Knex } from 'knex';

export async function up(knex: Knex): Promise<void> {
  if (await knex.schema.hasTable('contact_messages')) return;

  await knex.schema.createTable('contact_messages', (table) => {
    table.uuid('id').primary().defaultTo(knex.raw('gen_random_uuid()'));
    table.string('first_name', 60).notNullable();
    table.string('last_name', 60).notNullable();
    table.string('email', 255).notNullable();
    table.string('subject', 30).notNullable();
    table.text('message').notNullable();
    table.string('ip', 64);
    table.string('user_agent', 512);
    table.string('status', 20).notNullable().defaultTo('new');
    table.timestamp('created_at').defaultTo(knex.fn.now());
  });
}

export async function down(knex: Knex): Promise<void> {
  await knex.schema.dropTableIfExists('contact_messages');
}

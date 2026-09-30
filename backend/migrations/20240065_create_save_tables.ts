import { Knex } from 'knex';

const TABLES: Array<{ name: string; fk: string; refTable: string }> = [
  { name: 'job_saves', fk: 'job_id', refTable: 'jobs' },
  { name: 'business_saves', fk: 'business_id', refTable: 'businesses' },
  { name: 'event_saves', fk: 'event_id', refTable: 'events' },
];

export async function up(knex: Knex): Promise<void> {
  for (const t of TABLES) {
    if (!(await knex.schema.hasTable(t.name))) {
      await knex.schema.createTable(t.name, (table) => {
        table.uuid('id').primary().defaultTo(knex.raw('gen_random_uuid()'));
        table.uuid(t.fk).notNullable().references('id').inTable(t.refTable).onDelete('CASCADE');
        table.uuid('user_id').notNullable().references('id').inTable('users').onDelete('CASCADE');
        table.timestamp('created_at').defaultTo(knex.fn.now());
        table.unique([t.fk, 'user_id']);
      });
    }
  }
}

export async function down(knex: Knex): Promise<void> {
  for (const t of TABLES) {
    await knex.schema.dropTableIfExists(t.name);
  }
}

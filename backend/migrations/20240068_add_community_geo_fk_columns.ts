import { Knex } from 'knex';

/**
 * Adds nullable state_id/city_id FKs to communities so it can be filtered
 * by the same Country -> State -> City hierarchy Business already uses
 * (communities.country_id already exists, added in
 * 20240003_add_community_fields.ts). Mirrors
 * 20240018_add_business_geo_fk_columns.ts's state_id/city_id columns.
 */
export async function up(knex: Knex): Promise<void> {
  if (!(await knex.schema.hasColumn('communities', 'state_id'))) {
    await knex.schema.alterTable('communities', (t) => {
      t.integer('state_id').nullable()
        .references('id').inTable('master_states').onDelete('SET NULL');
      t.index('state_id');
    });
  }
  if (!(await knex.schema.hasColumn('communities', 'city_id'))) {
    await knex.schema.alterTable('communities', (t) => {
      t.integer('city_id').nullable()
        .references('id').inTable('master_cities').onDelete('SET NULL');
      t.index('city_id');
    });
  }
}

export async function down(knex: Knex): Promise<void> {
  if (await knex.schema.hasColumn('communities', 'city_id')) {
    await knex.schema.alterTable('communities', (t) => t.dropColumn('city_id'));
  }
  if (await knex.schema.hasColumn('communities', 'state_id')) {
    await knex.schema.alterTable('communities', (t) => t.dropColumn('state_id'));
  }
}

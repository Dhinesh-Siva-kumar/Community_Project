import { Knex } from 'knex';

/**
 * Starter categories for Reels. Idempotent: existing slugs are left alone, so
 * an admin's later rename / reorder / deactivation survives every re-seed
 * (scripts/deploy.sh runs `npm run seed` on each deploy).
 */
const reelCategories = [
  { name: 'Tamil Culture', slug: 'tamil-culture' },
  { name: 'Entertainment', slug: 'entertainment' },
  { name: 'Food', slug: 'food' },
  { name: 'Education', slug: 'education' },
  { name: 'Community', slug: 'community' },
  { name: 'Travel', slug: 'travel' },
  { name: 'Technology', slug: 'technology' },
  { name: 'Lifestyle', slug: 'lifestyle' },
];

export async function seed(knex: Knex): Promise<void> {
  if (!(await knex.schema.hasTable('reel_categories'))) return;

  console.log('Seeding reel_categories...');
  for (const [index, category] of reelCategories.entries()) {
    await knex('reel_categories')
      .insert({ ...category, sort_order: index + 1 })
      .onConflict('slug')
      .ignore();
  }
  console.log(`Seeded ${reelCategories.length} reel categories.`);
}

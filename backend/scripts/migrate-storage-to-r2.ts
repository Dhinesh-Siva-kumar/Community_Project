import 'dotenv/config';
import * as fs from 'fs';
import db from '../src/config/db';
import { env } from '../src/config/env';
import { PRIVATE_BASE, UPLOADS_BASE, R2Driver, r2ConfigFromEnv } from '../src/services/storage';
import { listLocalFiles, migrate, verify } from '../src/services/storage/migration';
import { collectFileReferences } from '../src/services/storage/references';

/**
 * Moves the files on this machine into Cloudflare R2 (the database is not changed).
 *
 *   npm run storage:migrate                          dry run: what would be uploaded
 *   npm run storage:migrate -- --confirm             upload (repeatable, copies only what changed)
 *   npm run storage:migrate -- --confirm --prune     also remove bucket objects deleted on disk since
 *   npm run storage:migrate -- --verify              compare disk, buckets and database; changes nothing
 *
 * Run it from backend/ on the machine that holds the files, with the R2_* settings in
 * .env. STORAGE_DRIVER stays 'local' until the final pass is done; --prune refuses to
 * run once it is 'r2', because by then the bucket holds uploads the disk never had.
 * A full report is written to storage-migration-report.json.
 */

const REPORT_FILE = 'storage-migration-report.json';
const SHOWN = 20;
const KNOWN_FLAGS = ['--confirm', '--prune', '--verify'];

function show(title: string, items: string[]): void {
  if (!items.length) return;
  console.log(`\n${title} (${items.length}):`);
  for (const item of items.slice(0, SHOWN)) console.log(`  ${item}`);
  if (items.length > SHOWN) console.log(`  ... and ${items.length - SHOWN} more in ${REPORT_FILE}`);
}

const megabytes = (bytes: number): string => `${(bytes / 1024 / 1024).toFixed(1)} MB`;

async function runVerify(driver: R2Driver): Promise<boolean> {
  const files = await verify(driver);
  const onDisk = new Set((await listLocalFiles()).map((f) => `${f.ref.scope}/${f.ref.key}`));
  const references = await collectFileReferences(db);

  const inBucket = new Set<string>();
  for (const scope of ['public', 'private'] as const) {
    for (const entry of await driver.list(scope, '')) inBucket.add(`${scope}/${entry.key}`);
  }
  const notStored = references.filter((r) => !inBucket.has(`${r.ref.scope}/${r.ref.key}`));
  const describe = (r: (typeof references)[number]) => `${r.source} -> ${r.ref.scope}/${r.ref.key}`;
  const notMigrated = notStored.filter((r) => onDisk.has(`${r.ref.scope}/${r.ref.key}`)).map(describe);
  const alreadyBroken = notStored.filter((r) => !onDisk.has(`${r.ref.scope}/${r.ref.key}`)).map(describe);

  const live = env.STORAGE_DRIVER === 'r2';
  console.log(`\nChecked ${files.files} local file(s) and ${references.length} database reference(s).`);
  show('On disk but missing from the bucket', files.missing);
  show('Different in the bucket', files.different);
  show(live ? 'Only in the bucket (expected for uploads since the switch)' : 'Only in the bucket (run with --prune)', files.extra);
  show('Used by the database, on disk, but NOT in the bucket', notMigrated);
  show('Used by the database but missing from disk too (already broken before the migration)', alreadyBroken);
  fs.writeFileSync(REPORT_FILE, JSON.stringify({ mode: 'verify', ...files, notMigrated, alreadyBroken }, null, 2));

  // Once the app runs on R2 the disk is an old copy: only what the database uses matters.
  if (live) return notStored.length === alreadyBroken.length;
  return !files.missing.length && !files.different.length && !files.extra.length && !notMigrated.length;
}

async function runMigration(driver: R2Driver, confirm: boolean, prune: boolean): Promise<boolean> {
  const result = await migrate(driver, { confirm, prune, log: (line) => console.log(line) });
  console.log(`\n${result.files} local file(s), ${megabytes(result.bytes)}.`);
  console.log(`${confirm ? 'Uploaded' : 'Would upload'}: ${result.uploaded.length}; already up to date: ${result.unchanged}.`);
  show(confirm ? 'Removed from the bucket' : 'Would remove from the bucket', result.pruned);
  show('FAILED', result.failed.map((f) => `${f.object}: ${f.error}`));
  fs.writeFileSync(REPORT_FILE, JSON.stringify({ mode: 'migrate', confirm, prune, ...result }, null, 2));
  if (!confirm) console.log('\nDry run only — re-run with --confirm to write to the buckets.');
  return result.failed.length === 0;
}

async function main(): Promise<boolean> {
  const args = process.argv.slice(2);
  const unknown = args.filter((a) => !KNOWN_FLAGS.includes(a));
  if (unknown.length) throw new Error(`Unknown argument(s): ${unknown.join(' ')}. Use ${KNOWN_FLAGS.join(', ')}.`);

  const confirm = args.includes('--confirm');
  const prune = args.includes('--prune');
  if (prune && env.STORAGE_DRIVER === 'r2') {
    throw new Error('--prune is only allowed while STORAGE_DRIVER=local: it would delete files uploaded since the switch.');
  }
  if (!fs.existsSync(UPLOADS_BASE)) throw new Error(`Upload folder not found: ${UPLOADS_BASE} (check UPLOADS_PATH)`);

  const config = r2ConfigFromEnv();
  const driver = new R2Driver(config);
  console.log(`Public : ${UPLOADS_BASE} -> bucket ${config.publicBucket}`);
  console.log(`Private: ${PRIVATE_BASE} -> bucket ${config.privateBucket}`);
  // A dry run and --verify must not write anything, so they only test that listing works.
  await driver.check({ write: confirm && !args.includes('--verify') });

  return args.includes('--verify') ? runVerify(driver) : runMigration(driver, confirm, prune);
}

main()
  .then((ok) => process.exit(ok ? 0 : 1))
  .catch((err) => {
    console.error('Storage migration failed:', err instanceof Error ? err.message : err);
    process.exit(1);
  });

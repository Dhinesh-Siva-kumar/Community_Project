// Environment for the DB-backed reels tests. Same safety rule as
// setup-env-integration.ts: the database name is forced to a throwaway one and
// the run aborts unless it ends in "_test".
//
// Uploads go under a private temp root of their own so the reels private
// directory (a sibling of the uploads folder) is isolated too.
import os from 'os';
import path from 'path';
import fs from 'fs';
import dotenv from 'dotenv';

dotenv.config({ path: path.resolve(__dirname, '../.env') });

const dbName = process.env['TEST_DB_NAME'] ?? 'tamilya_security_test';
if (!/_test$/.test(dbName)) {
  throw new Error(`Refusing to run reels tests against "${dbName}": database name must end in _test`);
}

export const TEST_ROOT = fs.mkdtempSync(path.join(os.tmpdir(), 'tamilya-reels-'));

Object.assign(process.env, {
  NODE_ENV: 'test',
  CHAT_ENABLED: 'true', // chat is off by default; the tests exercise it
  DB_NAME: dbName,
  JWT_SECRET: 'a'.repeat(40),
  JWT_REFRESH_SECRET: 'b'.repeat(40),
  OTP_TOKEN_SECRET: 'c'.repeat(40),
  UPLOADS_PATH: path.join(TEST_ROOT, 'uploads'),
  STORAGE_DRIVER: 'local', // whatever .env says: these tests must never reach a real bucket
  REELS_ENABLED: 'true',
  REELS_PUBLISHING_ENABLED: 'true',
  REEL_DAILY_UPLOAD_LIMIT: '50',
});
delete process.env['DB_SSL_REJECT_UNAUTHORIZED'];

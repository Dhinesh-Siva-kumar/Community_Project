// Environment for DB-backed tests. Connection details come from backend/.env, but the
// database name is forced to a dedicated throwaway one and the run aborts unless that
// name ends in "_test", so these tests can never touch real data.
import os from 'os';
import path from 'path';
import fs from 'fs';
import dotenv from 'dotenv';

dotenv.config({ path: path.resolve(__dirname, '../.env') });

const dbName = process.env['TEST_DB_NAME'] ?? 'tamilya_security_test';
if (!/_test$/.test(dbName)) {
  throw new Error(`Refusing to run integration tests against "${dbName}": database name must end in _test`);
}

const uploads = fs.mkdtempSync(path.join(os.tmpdir(), 'tamilya-int-uploads-'));
Object.assign(process.env, {
  NODE_ENV: 'test',
  CHAT_ENABLED: 'true', // chat is off by default; the tests exercise it
  DB_NAME: dbName,
  JWT_SECRET: 'a'.repeat(40),
  JWT_REFRESH_SECRET: 'b'.repeat(40),
  OTP_TOKEN_SECRET: 'c'.repeat(40),
  UPLOADS_PATH: uploads,
  STORAGE_DRIVER: 'local', // whatever .env says: these tests must never reach a real bucket
});
delete process.env['DB_SSL_REJECT_UNAUTHORIZED'];

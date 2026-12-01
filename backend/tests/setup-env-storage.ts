// Environment for the storage tests: everything on disk lives under one throwaway root
// (uploads/, private-uploads/ and tmp-uploads/ side by side). No database is opened and
// no real bucket is contacted.
import os from 'os';
import path from 'path';
import fs from 'fs';

export const TEST_ROOT = fs.mkdtempSync(path.join(os.tmpdir(), 'tamilya-storage-'));

Object.assign(process.env, {
  NODE_ENV: 'test',
  CHAT_ENABLED: 'true', // chat is off by default; the tests exercise it
  DB_HOST: 'localhost',
  DB_NAME: 'test',
  DB_USER: 'test',
  DB_PASSWORD: 'test',
  JWT_SECRET: 'a'.repeat(40),
  JWT_REFRESH_SECRET: 'b'.repeat(40),
  OTP_TOKEN_SECRET: 'c'.repeat(40),
  UPLOADS_PATH: path.join(TEST_ROOT, 'uploads'),
  STORAGE_DRIVER: 'local',
});

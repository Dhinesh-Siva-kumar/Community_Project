// Minimal valid environment so config/env.ts parses; no real DB connection is opened.
import os from 'os';
import path from 'path';
import fs from 'fs';

const uploads = fs.mkdtempSync(path.join(os.tmpdir(), 'tamilya-test-uploads-'));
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
  OTP_MAX_ATTEMPTS: '3',
  OTP_RESEND_COOLDOWN_SECONDS: '0',
  UPLOADS_PATH: uploads,
  STORAGE_DRIVER: 'local', // never a real bucket from a test run
});

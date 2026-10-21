import type { Knex } from 'knex';
import * as dotenv from 'dotenv';
dotenv.config();

const base: Knex.Config = {
  client: 'pg',
  connection: {
    host: process.env['DB_HOST'] || 'localhost',
    port: Number(process.env['DB_PORT'] || 5432),
    database: process.env['DB_NAME'] || 'community_db',
    user: process.env['DB_USER'] || 'postgres',
    password: process.env['DB_PASSWORD'] || '',
  },
  migrations: {
    directory: './migrations',
    extension: 'ts',
  },
  seeds: {
    directory: './seeds',
    extension: 'ts',
  },
};

const config: { [key: string]: Knex.Config } = {
  development: {
    ...base,
    pool: { min: 2, max: 10 },
  },
  production: {
    ...base,
    pool: { min: 2, max: 10 },
    connection: {
      ...(base.connection as object),
      // Certificate verification is on by default. Set
      // DB_SSL_REJECT_UNAUTHORIZED=false only for a DB with a self-signed cert.
      ssl: { rejectUnauthorized: process.env['DB_SSL_REJECT_UNAUTHORIZED'] !== 'false' },
    },
  },
};

export default config;

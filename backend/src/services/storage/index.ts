import { env } from '../../config/env';
import { LocalDriver } from './local.driver';
import { R2Config, R2Driver } from './r2.driver';
import type { StorageDriver } from './types';

export * from './types';
export * from './paths';
export * from './keys';
export { LocalDriver } from './local.driver';
export { R2Driver } from './r2.driver';
export type { R2Config } from './r2.driver';

const originOf = (url: string): string | null => {
  try {
    return new URL(url).origin;
  } catch {
    return null;
  }
};

/** The R2 settings from the environment; throws naming whatever is missing. */
export function r2ConfigFromEnv(): R2Config {
  const required = {
    R2_ACCESS_KEY_ID: env.R2_ACCESS_KEY_ID,
    R2_SECRET_ACCESS_KEY: env.R2_SECRET_ACCESS_KEY,
    R2_PUBLIC_BUCKET: env.R2_PUBLIC_BUCKET,
    R2_PRIVATE_BUCKET: env.R2_PRIVATE_BUCKET,
    MEDIA_PUBLIC_URL: env.MEDIA_PUBLIC_URL,
  };
  const missing = Object.entries(required).filter(([, value]) => !value).map(([name]) => name);
  const endpoint =
    env.R2_ENDPOINT ?? (env.R2_ACCOUNT_ID ? `https://${env.R2_ACCOUNT_ID}.r2.cloudflarestorage.com` : undefined);
  if (!endpoint) missing.unshift('R2_ACCOUNT_ID');
  if (missing.length) throw new Error(`Missing R2 settings: ${missing.join(', ')}`);
  if (env.R2_PUBLIC_BUCKET === env.R2_PRIVATE_BUCKET) {
    throw new Error('R2_PUBLIC_BUCKET and R2_PRIVATE_BUCKET must be two different buckets');
  }

  return {
    endpoint: endpoint as string,
    accessKeyId: env.R2_ACCESS_KEY_ID as string,
    secretAccessKey: env.R2_SECRET_ACCESS_KEY as string,
    publicBucket: env.R2_PUBLIC_BUCKET as string,
    privateBucket: env.R2_PRIVATE_BUCKET as string,
    publicUrl: (env.MEDIA_PUBLIC_URL as string).replace(/\/+$/, ''),
    zoneId: env.CLOUDFLARE_ZONE_ID,
    purgeToken: env.CLOUDFLARE_PURGE_TOKEN,
    purgeOrigins: [
      ...new Set([env.FRONTEND_URL, ...env.CORS_ORIGIN].map(originOf).filter((o): o is string => !!o)),
    ],
  };
}

function createDriver(): StorageDriver {
  if (env.STORAGE_DRIVER !== 'r2') return new LocalDriver();
  try {
    return new R2Driver(r2ConfigFromEnv());
  } catch (err) {
    console.error(`[Config] ${(err as Error).message}`);
    process.exit(1);
  }
}

/** Where every uploaded file is stored, chosen by STORAGE_DRIVER. */
export const storage: StorageDriver = createDriver();

import { AsyncLocalStorage } from 'async_hooks';

const storage = new AsyncLocalStorage<{ userId: string }>();

/** Runs `fn` with the authenticated user bound, so deep helpers (e.g. upload bookkeeping) can read it without threading it through every call. */
export function runWithUser<T>(userId: string, fn: () => T): T {
  return storage.run({ userId }, fn);
}

export function currentUserId(): string | undefined {
  return storage.getStore()?.userId;
}

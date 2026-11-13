import { Request, Response, NextFunction } from 'express';
import jwt from 'jsonwebtoken';
import { env } from '../config/env';
import { AppError } from './errorHandler';
import db from '../config/db';
import { runWithUser } from '../services/user-context';

// Throttled "last active" touch — updated at most once every 5 minutes per
// user so every authenticated request doesn't turn into a write. Fire-and-
// forget: never blocks or fails the request it rides along with.
function touchLastActive(userId: string): void {
  db('users')
    .where({ id: userId })
    .andWhere(function () {
      this.whereNull('last_active_at').orWhereRaw("last_active_at < NOW() - INTERVAL '5 minutes'");
    })
    .update({ last_active_at: db.fn.now() })
    .catch(() => { /* best-effort only */ });
}

export interface JwtPayload {
  sub: string;
  userName: string;
  role: string;
  roleLevel: number;
  iat?: number;
  exp?: number;
}

interface AccountState {
  role: string;
  roleLevel: number;
  isBlocked: boolean;
  isActive: boolean;
  checkedAt: number;
}

// A JWT stays cryptographically valid after a user is blocked, deactivated or
// demoted, so the live account state is re-checked. The short cache bounds the
// extra DB load while keeping revocation effective within seconds.
const ACCOUNT_STATE_TTL_MS = 15_000;
const accountStateCache = new Map<string, AccountState>();

/** Drop the cached state so a block/role change takes effect immediately. */
export function invalidateAccountState(userId: string): void {
  accountStateCache.delete(userId);
}

export async function loadAccountState(userId: string): Promise<AccountState | null> {
  const cached = accountStateCache.get(userId);
  if (cached && Date.now() - cached.checkedAt < ACCOUNT_STATE_TTL_MS) return cached;

  const row = await db('users')
    .where({ id: userId })
    .select('role', 'role_level', 'is_blocked', 'is_active')
    .first() as { role: string; role_level: number; is_blocked: boolean; is_active: boolean } | undefined;
  if (!row) {
    accountStateCache.delete(userId);
    return null;
  }

  const state: AccountState = {
    role: row.role,
    roleLevel:
      row.role === 'SUPER_ADMIN' ? Math.max(row.role_level ?? 1, 200)
      : row.role === 'ADMIN'     ? Math.max(row.role_level ?? 1, 100)
      : row.role_level ?? 1,
    isBlocked: !!row.is_blocked,
    isActive: row.is_active !== false,
    checkedAt: Date.now(),
  };
  if (accountStateCache.size > 10_000) accountStateCache.clear();
  accountStateCache.set(userId, state);
  return state;
}

export async function authenticate(
  req: Request,
  _res: Response,
  next: NextFunction,
): Promise<void> {
  const authHeader = req.headers['authorization'];

  if (!authHeader || !authHeader.startsWith('Bearer ')) {
    return next(new AppError(401, 'Authorization header missing or malformed', 'AUTHORIZATION_HEADER_MISSING_MALFORMED'));
  }

  const token = authHeader.slice(7);

  let decoded: JwtPayload;
  try {
    decoded = jwt.verify(token, env.JWT_SECRET, { algorithms: ['HS256'] }) as JwtPayload;
  } catch (err) {
    if (err instanceof jwt.TokenExpiredError) {
      return next(new AppError(401, 'Token expired', 'TOKEN_EXPIRED'));
    }
    return next(new AppError(401, 'Invalid token', 'INVALID_TOKEN'));
  }

  try {
    // Fail closed: if the account state can't be loaded, the request is rejected.
    const state = await loadAccountState(decoded.sub);
    if (!state) return next(new AppError(401, 'Invalid token', 'INVALID_TOKEN'));
    if (state.isBlocked) return next(new AppError(403, 'Your account has been blocked', 'ACCOUNT_HAS_BEEN_BLOCKED'));
    if (!state.isActive) return next(new AppError(403, 'Your account is deactivated', 'ACCOUNT_DEACTIVATED'));

    // Role comes from the database, not from the (possibly stale) token claim.
    req.user = {
      sub: decoded.sub,
      userName: decoded.userName,
      role: state.role,
      roleLevel: state.roleLevel,
    };
    touchLastActive(decoded.sub);
    runWithUser(decoded.sub, () => next());
  } catch (err) {
    next(err);
  }
}

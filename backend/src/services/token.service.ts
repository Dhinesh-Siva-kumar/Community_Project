import crypto from 'crypto';
import jwt from 'jsonwebtoken';
import { env } from '../config/env';

export interface JwtPayload {
  sub: string;
  userName: string;
  role: string;
  roleLevel: number;
}

// Pin the algorithm so a token can never select a weaker one.
const ALGORITHMS: jwt.Algorithm[] = ['HS256'];

export function generateAccessToken(payload: JwtPayload): string {
  return jwt.sign(payload, env.JWT_SECRET, {
    algorithm: 'HS256',
    expiresIn: env.JWT_ACCESS_EXPIRES_IN as jwt.SignOptions['expiresIn'],
  });
}

export function verifyAccessToken(token: string): JwtPayload {
  return jwt.verify(token, env.JWT_SECRET, { algorithms: ALGORITHMS }) as JwtPayload;
}

export function generateRefreshToken(payload: JwtPayload): string {
  return jwt.sign(payload, env.JWT_REFRESH_SECRET, {
    algorithm: 'HS256',
    expiresIn: env.JWT_REFRESH_EXPIRES_IN as jwt.SignOptions['expiresIn'],
  });
}

export function verifyRefreshToken(token: string): JwtPayload {
  return jwt.verify(token, env.JWT_REFRESH_SECRET, { algorithms: ALGORITHMS }) as JwtPayload;
}

export function generateTokenPair(payload: JwtPayload): {
  accessToken: string;
  refreshToken: string;
} {
  return {
    accessToken: generateAccessToken(payload),
    refreshToken: generateRefreshToken(payload),
  };
}

/** SHA-256 hex digest — what is stored in users.refresh_token instead of the raw JWT. */
export function hashRefreshToken(token: string): string {
  return crypto.createHash('sha256').update(token).digest('hex');
}

/**
 * Constant-time check of a presented refresh token against the stored value.
 * Also accepts a legacy plaintext value so sessions issued before hashing was
 * introduced keep working until their next rotation.
 */
export function refreshTokenMatches(stored: string | null, presented: string): boolean {
  if (!stored) return false;
  const safeEqual = (a: string, b: string): boolean => {
    const ab = Buffer.from(a);
    const bb = Buffer.from(b);
    return ab.length === bb.length && crypto.timingSafeEqual(ab, bb);
  };
  return safeEqual(stored, hashRefreshToken(presented)) || safeEqual(stored, presented);
}

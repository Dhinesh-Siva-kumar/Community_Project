import type { Knex } from 'knex';
import { z } from 'zod';
import db from '../config/db';

/**
 * Usernames and emails are matched case-insensitively (no unique index: existing
 * case-variant duplicates in production prevent one). Every lookup by either
 * must go through these helpers so "Jeevitha" and "jeevitha" are the same
 * account everywhere: registration, login, availability checks, admin create.
 */
export function whereUserName<T extends Knex.QueryBuilder>(qb: T, userName: string, column = 'user_name'): T {
  return qb.whereRaw(`LOWER(${column}) = LOWER(?)`, [userName.trim()]) as T;
}

export function whereEmail<T extends Knex.QueryBuilder>(qb: T, email: string, column = 'email'): T {
  return qb.whereRaw(`LOWER(${column}) = LOWER(?)`, [email.trim()]) as T;
}

/** Matches either a username or an email (login, forgot-password, lookup). */
export function whereIdentifier<T extends Knex.QueryBuilder>(qb: T, identifier: string): T {
  const v = identifier.trim();
  return qb.where((b) => {
    b.whereRaw('LOWER(user_name) = LOWER(?)', [v]).orWhereRaw('LOWER(email) = LOWER(?)', [v]);
  }) as T;
}

/** Username rule shared by registration, Google sign-up, admin create and profile edit. */
export const USERNAME_RE = /^[a-zA-Z0-9_஀-௿]+$/;
export const usernameSchema = () =>
  z.string()
    .trim()
    .min(3, 'Username must be at least 3 characters')
    .max(20, 'Username must not exceed 20 characters')
    .regex(USERNAME_RE, 'Username may only contain letters, numbers and underscores');

/** Display name (falling back to username, then `fallback`) used in notification and push texts. */
export async function getActorName(userId: string, fallback = 'Someone'): Promise<string> {
  const row = (await db('users').where({ id: userId }).select('display_name', 'user_name').first()) as
    | { display_name: string | null; user_name: string }
    | undefined;
  return row?.display_name || row?.user_name || fallback;
}

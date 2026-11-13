/**
 * True for any role with admin-level privileges (ADMIN or SUPER_ADMIN).
 * SUPER_ADMIN is additive over ADMIN everywhere in the app except the
 * handful of role-tier invariants in users.service.ts, so most "is this an
 * admin?" checks across modules should use this instead of `=== 'ADMIN'`.
 */
export function isAdminRole(role: string | null | undefined): boolean {
  return role === 'ADMIN' || role === 'SUPER_ADMIN';
}

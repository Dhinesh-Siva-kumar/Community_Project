/**
 * True for any role with admin rights (ADMIN or SUPER_ADMIN). Mirrors the
 * backend's `isAdminRole` (common/roles.ts): use it instead of `=== 'ADMIN'`
 * so a Super Admin is never treated as a member.
 */
export function isAdminRole(role: string | null | undefined): boolean {
  return role === 'ADMIN' || role === 'SUPER_ADMIN';
}

/**
 * Super Admin only areas: the full Audit Log and user data export (backend
 * enforces the same: audit.router.ts, GET /api/users/export).
 */
export function isSuperAdmin(role: string | null | undefined): boolean {
  return role === 'SUPER_ADMIN';
}

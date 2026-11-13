import { inject } from '@angular/core';
import { CanActivateFn, Router } from '@angular/router';
import { AuthService } from '../services/auth.service';

/**
 * Generic role-list guard — checks the matched route's own `data.roles`
 * array. Must be set as `canActivate` directly on the route it protects,
 * not inferred from an ancestor route having already passed its own guard —
 * Angular only re-runs `canActivate` for segments where it's registered.
 */
export const roleGuard: CanActivateFn = (route, state) => {
  const authService = inject(AuthService);
  const router = inject(Router);

  if (!authService.isLoggedIn()) {
    router.navigate(['/auth/login'], { queryParams: { returnUrl: state.url } });
    return false;
  }

  const allowedRoles = (route.data?.['roles'] as string[] | undefined) ?? [];
  const role = authService.currentUser()?.role;

  if (allowedRoles.length === 0 || (role && allowedRoles.includes(role))) {
    return true;
  }

  router.navigate(['/admin/dashboard']);
  return false;
};

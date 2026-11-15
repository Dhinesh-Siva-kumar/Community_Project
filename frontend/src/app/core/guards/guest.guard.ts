import { inject } from '@angular/core';
import { CanActivateFn, Router } from '@angular/router';
import { AuthService } from '../services/auth.service';
import { isAdminRole } from '../../shared/utils/roles';

export const guestGuard: CanActivateFn = () => {
  const authService = inject(AuthService);
  const router = inject(Router);

  if (!authService.isLoggedIn()) {
    return true;
  }

  const user = authService.currentUser();

  if (isAdminRole(user?.role)) {
    router.navigate(['/admin/dashboard']);
  } else {
    router.navigate(['/home']);
  }

  return false;
};

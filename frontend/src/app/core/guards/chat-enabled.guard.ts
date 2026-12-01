import { inject } from '@angular/core';
import { CanActivateFn, Router } from '@angular/router';
import { FeatureFlagsService } from '../services/feature-flags.service';

/** Messages pages exist only while chat is switched on; otherwise they redirect home (nothing is removed). */
export const chatEnabledGuard: CanActivateFn = () => {
  if (inject(FeatureFlagsService).chatEnabled()) return true;
  return inject(Router).parseUrl('/');
};

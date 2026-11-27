import { inject } from '@angular/core';
import { CanActivateFn, Router } from '@angular/router';
import { AuthService } from '../services/auth.service';

/** A shared/public reel or profile link an admin followed gets routed to its admin equivalent instead of a dead-end dashboard bounce. */
const REEL_LINK = /^\/user\/reels\/([^/?]+)/;
const PROFILE_LINK = /^\/profile\/([^/?]+)/;

/**
 * Guards the /user subtree's browse pages (jobs, events, business,
 * community). Unlike userGuard, a guest is allowed to navigate here — the
 * page itself renders a "you're not registered/logged in" gate instead of
 * its real content for a guest (see GuestGateComponent). The only thing
 * this still blocks is an ADMIN account wandering into the user-facing area.
 */
export const noAdminGuard: CanActivateFn = (_route, state) => {
  const authService = inject(AuthService);
  const router = inject(Router);

  const role = authService.currentUser()?.role;
  if (authService.isLoggedIn() && (role === 'ADMIN' || role === 'SUPER_ADMIN')) {
    const reelMatch = REEL_LINK.exec(state.url);
    // 'create'/'explore' aren't reel ids — a shared link is always a real one.
    const reelId = reelMatch && reelMatch[1] !== 'create' && reelMatch[1] !== 'explore' ? reelMatch[1] : null;
    const profileMatch = PROFILE_LINK.exec(state.url);
    if (reelId) {
      // Same player as the member page (the console's copy of the feed).
      router.navigate(['/admin/reels/watch', reelId]);
    } else if (profileMatch) {
      router.navigate(['/admin/user-management'], { queryParams: { userId: profileMatch[1] } });
    } else {
      router.navigate(['/admin/dashboard']);
    }
    return false;
  }

  return true;
};

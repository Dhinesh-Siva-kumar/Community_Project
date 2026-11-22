import { Component, inject } from '@angular/core';
import { ActivatedRoute, Router } from '@angular/router';
import { AuthService } from '../../../core/services/auth.service';

/**
 * `/user/profile` now just redirects to the merged profile page at
 * `/profile/:userId` (see public-profile.component.ts) — viewing your own id
 * there unlocks the management tabs (Businesses/Jobs/Events/Saved/Settings)
 * and inline edit-in-place that used to live on this separate page.
 * Query params (e.g. `?tab=posts`) carry over so every existing deep link
 * (nav menu, notifications, dashboard, reel-create) keeps working unchanged.
 */
@Component({
  selector: 'app-user-profile-redirect',
  standalone: true,
  template: '',
})
export class UserProfileComponent {
  constructor() {
    const auth = inject(AuthService);
    const route = inject(ActivatedRoute);
    const router = inject(Router);
    const id = auth.currentUser()?.id;
    router.navigate(id ? ['/profile', id] : ['/landing'], {
      queryParams: route.snapshot.queryParams,
      replaceUrl: true,
    });
  }
}

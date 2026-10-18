import { Component, computed, inject } from '@angular/core';
import { toSignal } from '@angular/core/rxjs-interop';
import { ActivatedRoute, RouterLink } from '@angular/router';
import { map } from 'rxjs';

export type LegalPage = 'privacy' | 'terms' | 'account-deletion';

/**
 * Public Privacy Policy, Terms of Use and Account Deletion pages. Their URLs
 * (/privacy, /terms, /account-deletion) are what the Google Play and App Store
 * listings link to, so they must stay reachable without login.
 */
@Component({
  selector: 'app-legal-page',
  standalone: true,
  imports: [RouterLink],
  templateUrl: './legal-page.component.html',
  styleUrl: './legal-page.component.scss',
})
export class LegalPageComponent {
  private readonly route = inject(ActivatedRoute);

  readonly appName = 'Tamilya';
  readonly contactEmail = 'hello@tamilya.uk';
  readonly lastUpdated = '17 October 2026';

  readonly page = toSignal(
    this.route.data.pipe(map((d) => (d['page'] as LegalPage) ?? 'privacy')),
    { initialValue: 'privacy' as LegalPage },
  );

  readonly title = computed(() => ({
    privacy: 'Privacy Policy',
    terms: 'Terms of Use',
    'account-deletion': 'Delete your account',
  })[this.page()]);
}

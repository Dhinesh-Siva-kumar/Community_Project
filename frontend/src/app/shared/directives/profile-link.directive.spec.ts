import { Component, signal } from '@angular/core';
import { TestBed } from '@angular/core/testing';
import { Router } from '@angular/router';
import { AuthService } from '../../core/services/auth.service';
import { ProfileLinkDirective } from './profile-link.directive';

@Component({
  standalone: true,
  imports: [ProfileLinkDirective],
  template: `<span id="t" [appProfileLink]="id()">Anbu</span>`,
})
class HostComponent {
  id = signal<string | null>('u-1');
}

describe('ProfileLinkDirective', () => {
  let navigated: string | null;
  let role: string;

  function setup() {
    navigated = null;
    role = 'USER';
    TestBed.configureTestingModule({
      imports: [HostComponent],
      providers: [
        { provide: AuthService, useValue: { currentUser: () => ({ id: 'me', role }) } },
        {
          provide: Router,
          useValue: {
            createUrlTree: (c: string[]) => c.join('/'),
            serializeUrl: (t: string) => t.replace('//', '/'),
            navigateByUrl: (u: string) => { navigated = u; return Promise.resolve(true); },
          },
        },
      ],
    });
    const fixture = TestBed.createComponent(HostComponent);
    fixture.detectChanges();
    return { fixture, el: fixture.nativeElement.querySelector('#t') as HTMLElement };
  }

  it('navigates to /profile/:id on click and exposes link semantics', () => {
    const { el } = setup();
    expect(el.getAttribute('role')).toBe('link');
    expect(el.getAttribute('tabindex')).toBe('0');
    el.click();
    expect(navigated).toBe('/profile/u-1');
  });

  it('does nothing when there is no id', () => {
    const { fixture, el } = setup();
    fixture.componentInstance.id.set(null);
    fixture.detectChanges();
    expect(el.getAttribute('role')).toBeNull();
    el.click();
    expect(navigated).toBeNull();
  });
});

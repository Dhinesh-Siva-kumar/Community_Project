import { Directive, ElementRef, HostListener, Renderer2, inject, input, effect } from '@angular/core';
import { Router } from '@angular/router';
import { AuthService } from '../../core/services/auth.service';
import { isAdminRole } from '../../shared/utils/roles';

/**
 * Makes a user's name / avatar open that user's profile page (`/profile/:userId`).
 *
 *   <span class="name" [appProfileLink]="post.userId">{{ post.user.displayName }}</span>
 *
 * - No-op (no pointer, no navigation) when the id is missing.
 * - Keyboard accessible (Enter / Space) via role="link" + tabindex.
 * - Stops the click from bubbling so it never triggers a parent card's own click handler.
 * - Ctrl/Cmd/middle-click opens the profile in a new tab.
 */
@Directive({ selector: '[appProfileLink]', standalone: true })
export class ProfileLinkDirective {
  appProfileLink = input<string | null | undefined>();

  private router = inject(Router);
  private el = inject<ElementRef<HTMLElement>>(ElementRef);
  private renderer = inject(Renderer2);
  private auth = inject(AuthService);

  /** Admins use the admin console and cannot open member profiles, so links stay inert for them. */
  private get target(): string | null {
    return isAdminRole(this.auth.currentUser()?.role) ? null : this.appProfileLink() ?? null;
  }

  constructor() {
    effect(() => {
      const node = this.el.nativeElement;
      if (this.target) {
        this.renderer.setAttribute(node, 'role', 'link');
        this.renderer.setAttribute(node, 'tabindex', '0');
        this.renderer.setStyle(node, 'cursor', 'pointer');
      } else {
        this.renderer.removeAttribute(node, 'role');
        this.renderer.removeAttribute(node, 'tabindex');
        this.renderer.removeStyle(node, 'cursor');
      }
    });
  }

  @HostListener('click', ['$event'])
  onClick(event: MouseEvent): void {
    const id = this.target;
    if (!id) return;
    event.stopPropagation();
    event.preventDefault();
    const url = this.router.serializeUrl(this.router.createUrlTree(['/profile', id]));
    if (event.ctrlKey || event.metaKey || event.button === 1) {
      window.open(url, '_blank', 'noopener');
      return;
    }
    this.router.navigateByUrl(url);
  }

  @HostListener('keydown.enter', ['$event'])
  @HostListener('keydown.space', ['$event'])
  onKey(event: Event): void {
    event.preventDefault();
    (event.target as HTMLElement | null)?.click?.();
  }
}

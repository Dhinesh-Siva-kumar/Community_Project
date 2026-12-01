import { Injectable, signal, inject } from '@angular/core';
import { toSignal } from '@angular/core/rxjs-interop';
import { BreakpointObserver } from '@angular/cdk/layout';
import { map } from 'rxjs/operators';

/**
 * Cross-page layout coordination that doesn't fit any single feature module.
 * Currently just lets a page (e.g. a right-side filter drawer) ask the app
 * shell to collapse its sidebar for extra width, without the two having a
 * parent/child relationship — they only share the router outlet.
 */
@Injectable({ providedIn: 'root' })
export class LayoutService {
  /** True while any open drawer/panel wants the sidebar minimized. */
  forceSidebarCollapsed = signal(false);

  /**
   * True while a full-bleed page (the Reels feed) is on screen: the shell drops
   * the content padding and, on phones, the top header, so the page can use the
   * whole viewport above the bottom tab bar. The page sets it on init and MUST
   * clear it on destroy.
   */
  immersive = signal(false);

  /**
   * True while an open chat thread owns the phone screen: the shell hides both
   * the top header AND the bottom tab bar, so the conversation runs edge to
   * edge like WhatsApp/Telegram. Distinct from `immersive`, which keeps the tab
   * bar (the Reels feed measures its own height against it). The page sets it
   * and MUST clear it.
   */
  hideMobileNav = signal(false);

  private breakpointObserver = inject(BreakpointObserver);

  /**
   * Single source of truth for "are we in the mobile shell" — matches the
   * $breakpoint-sidebar-max token in assets/styles/_breakpoints.scss so the
   * TS threshold and the SCSS media queries never drift apart. Was
   * previously duplicated per-layout via window.innerWidth + a resize
   * listener (user-layout, admin-layout) — centralized here instead.
   */
  isMobile = toSignal(
    this.breakpointObserver.observe('(max-width: 991.98px)').pipe(map((r) => r.matches)),
    { initialValue: typeof window !== 'undefined' ? window.innerWidth < 992 : false },
  );
}

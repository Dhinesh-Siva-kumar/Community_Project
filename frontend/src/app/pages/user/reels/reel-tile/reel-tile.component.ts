import { ChangeDetectionStrategy, Component, input } from '@angular/core';
import { RouterLink } from '@angular/router';
import { TranslatePipe } from '@ngx-translate/core';
import { Reel } from '../../../../core/models';
import { ImageUrlPipe } from '../../../../shared/pipes/image-url.pipe';

/**
 * One reel as a 9:16 cover tile — used by Explore/Search, "My reels" and
 * "Saved reels". Clicking opens the reel in the feed. With `showStatus`, the
 * owner's lifecycle state (Processing, Pending review, …) is badged on top.
 */
@Component({
  selector: 'app-reel-tile',
  standalone: true,
  imports: [RouterLink, TranslatePipe, ImageUrlPipe],
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `
    <a class="tile" [routerLink]="playable() ? [base(), reel().id] : null" [class.tile--static]="!playable()" [attr.aria-label]="label()">
      @if (reel().coverUrl; as cover) {
        <img class="tile__img" [src]="cover | imageUrl" alt="" loading="lazy" />
      } @else {
        <span class="tile__empty" aria-hidden="true"><i class="bi bi-camera-reels"></i></span>
      }

      @if (showStatus() && (reel().status !== 'APPROVED' || reel().visibility === 'PRIVATE')) {
        <span class="tile__badge" [attr.data-status]="reel().status">
          {{ (reel().status !== 'APPROVED' ? 'user.reels.status.' + reel().status : 'user.reels.visibility.PRIVATE') | translate }}
        </span>
      }
      @if (reel().isFeatured) {
        <span class="tile__star" [attr.aria-label]="'user.reels.featuredLabel' | translate"><i class="bi bi-star-fill" aria-hidden="true"></i></span>
      }

      <span class="tile__meta">
        <span><i class="bi bi-play-fill" aria-hidden="true"></i> {{ compact(reel().counts.views) }}</span>
        <span><i class="bi bi-heart-fill" aria-hidden="true"></i> {{ compact(reel().counts.likes) }}</span>
      </span>
    </a>
  `,
  styles: [
    `
      :host {
        display: block;
      }
      .tile {
        position: relative;
        display: block;
        aspect-ratio: 9 / 16;
        border-radius: 12px;
        background: #1c1917;
        overflow: hidden;
        color: #fff;
        text-decoration: none;
      }
      .tile--static {
        cursor: default;
      }
      .tile:focus-visible {
        outline: 3px solid #fbbf24;
        outline-offset: 2px;
      }
      .tile__img {
        width: 100%;
        height: 100%;
        object-fit: cover;
        display: block;
        transition: transform 0.25s ease;
      }
      .tile:not(.tile--static):hover .tile__img {
        transform: scale(1.04);
      }
      .tile__empty {
        display: grid;
        place-items: center;
        height: 100%;
        font-size: 1.6rem;
        color: rgba(255, 255, 255, 0.45);
      }
      .tile__badge {
        position: absolute;
        top: 8px;
        left: 8px;
        padding: 2px 8px;
        border-radius: 999px;
        background: rgba(255, 255, 255, 0.94);
        color: #1c1917;
        font-size: 0.68rem;
        font-weight: 700;
      }
      .tile__badge[data-status='FAILED'],
      .tile__badge[data-status='REJECTED'],
      .tile__badge[data-status='HIDDEN'] {
        background: #dc2626;
        color: #fff;
      }
      .tile__badge[data-status='PENDING'],
      .tile__badge[data-status='PROCESSING'] {
        background: #fbbf24;
      }
      .tile__star {
        position: absolute;
        top: 8px;
        right: 8px;
        color: #fbbf24;
        filter: drop-shadow(0 1px 2px rgba(0, 0, 0, 0.6));
      }
      .tile__meta {
        position: absolute;
        inset: auto 0 0 0;
        display: flex;
        gap: 10px;
        padding: 18px 8px 6px;
        background: linear-gradient(to top, rgba(0, 0, 0, 0.75), rgba(0, 0, 0, 0));
        font-size: 0.74rem;
        font-weight: 600;
      }
      @media (prefers-reduced-motion: reduce) {
        .tile__img {
          transition: none;
        }
      }
    `,
  ],
})
export class ReelTileComponent {
  readonly reel = input.required<Reel>();
  readonly showStatus = input(false);
  /** `/user/reels` normally; `/admin/reels/watch` when Explore/My reels is reused in the admin console. */
  readonly base = input('/user/reels');

  /** A reel without a processed video (still processing / failed) cannot be opened. */
  playable(): boolean {
    return !!this.reel().videoUrl;
  }

  label(): string {
    const reel = this.reel();
    return reel.caption || reel.user.displayName || reel.user.userName;
  }

  compact(value: number): string {
    if (value >= 1_000_000) return `${(value / 1_000_000).toFixed(1).replace(/\.0$/, '')}M`;
    if (value >= 1_000) return `${(value / 1_000).toFixed(1).replace(/\.0$/, '')}K`;
    return String(value);
  }
}

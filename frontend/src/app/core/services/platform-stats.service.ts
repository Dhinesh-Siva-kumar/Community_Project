import { Injectable, inject, signal } from '@angular/core';
import { DiscoveryService } from './discovery.service';
import { DiscoveryPlatformStats } from '../models';

/**
 * Real platform counts (members, communities, ...) shown on the auth pages'
 * branding panel. Fetched once and cached for the session; stays `null` if the
 * request fails so the templates can fall back to number-free copy.
 */
@Injectable({ providedIn: 'root' })
export class PlatformStatsService {
  private discovery = inject(DiscoveryService);

  readonly stats = signal<DiscoveryPlatformStats | null>(null);
  private requested = false;

  load(): void {
    if (this.requested) return;
    this.requested = true;
    this.discovery.getPlatformStats().subscribe({
      next: (res) => this.stats.set(res.data),
      error: () => { this.requested = false; },
    });
  }
}

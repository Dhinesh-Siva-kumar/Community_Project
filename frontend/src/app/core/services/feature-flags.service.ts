import { Injectable, inject, signal } from '@angular/core';
import { firstValueFrom } from 'rxjs';
import { ApiService } from './api.service';

/**
 * Server-driven feature switches, read once before the app renders (see app.config.ts).
 *
 * Everything starts OFF: if the request fails the feature simply stays hidden. Chat (one-to-one messages and
 * community group chat) is switched by CHAT_ENABLED on the backend (GET /api/chat/config); nothing is removed
 * from the app, the entry points just aren't shown while it is off.
 */
@Injectable({ providedIn: 'root' })
export class FeatureFlagsService {
  private api = inject(ApiService);

  private readonly _chatEnabled = signal(false);
  /** One-to-one chat, community group chat, Messages page, "Message" buttons and sharing into chat. */
  readonly chatEnabled = this._chatEnabled.asReadonly();

  async load(): Promise<void> {
    try {
      const config = await firstValueFrom(this.api.get<{ enabled?: boolean }>('/chat/config'));
      this._chatEnabled.set(config?.enabled === true);
    } catch {
      this._chatEnabled.set(false);
    }
  }
}

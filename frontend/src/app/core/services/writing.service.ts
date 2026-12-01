import { Injectable, inject } from '@angular/core';
import { Observable } from 'rxjs';
import { ApiService } from './api.service';

export interface GrammarResult {
  corrected: string;
  changed: boolean;
}

/** "Fix grammar" (`/api/writing/grammar`): corrects spelling/grammar only, same language and meaning. */
@Injectable({ providedIn: 'root' })
export class WritingService {
  private api = inject(ApiService);

  fixGrammar(text: string): Observable<GrammarResult> {
    return this.api.post<GrammarResult>('/writing/grammar', { text });
  }
}

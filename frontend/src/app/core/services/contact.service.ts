import { Injectable, inject } from '@angular/core';
import { Observable } from 'rxjs';
import { ApiService } from './api.service';

export interface ContactPayload {
  firstName: string;
  lastName: string;
  email: string;
  subject: string;
  message: string;
}

export interface ContactResponse {
  id: string;
  status: string;
  createdAt: string;
}

/** Calls the public `/contact` endpoint backing the landing page's contact form. */
@Injectable({ providedIn: 'root' })
export class ContactService {
  private api = inject(ApiService);

  submit(payload: ContactPayload): Observable<ContactResponse> {
    return this.api.post<ContactResponse>('/contact', payload);
  }
}

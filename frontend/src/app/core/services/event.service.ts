import { Injectable, inject } from '@angular/core';
import { Observable, map } from 'rxjs';
import { ApiService } from './api.service';
import { ApprovalStatus, Event, EventCategory, VisibilityType, PaginatedResponse } from '../models';
import { FORM_DATA_FIELD_NAMES } from '../constants/upload.constants';

export interface MyEventsQueryParams {
  page?:  number;
  limit?: number;
  search?: string;
  approvalStatus?: ApprovalStatus | ApprovalStatus[];
}

export interface PendingEventsQueryParams {
  page?:     number;
  limit?:    number;
  search?:   string;
  country?:  string;
  dateFrom?: string;
  dateTo?:   string;
  sortBy?:   'joined' | 'name';
  sortDir?:  'asc' | 'desc';
}

export interface EventsQueryParams {
  pincode?:     string;
  /** Used only with sortBy='near' — events matching this pincode sort first; does not filter results. */
  nearPincode?: string;
  eventMode?:   'Offline' | 'Online' | 'Hybrid';
  page?:        number;
  limit?:       number;
  search?:      string;
  country?:     string;
  stateId?:     number;
  cityId?:      number;
  eventCategory?: string;
  status?:      'upcoming' | 'completed';
  dateFrom?:    string;
  dateTo?:      string;
  /** Filters on event_date (when the event happens), unlike dateFrom/dateTo which filter created_at. */
  eventDateFrom?: string;
  eventDateTo?:   string;
  sortBy?:      'name' | 'eventDate' | 'joined' | 'near' | 'category' | 'mode' | 'location' | 'status';
  sortDir?:     'asc' | 'desc';
  /** Opt-in filter ("show me only Worldwide events"), independent of the automatic country/worldwide access gate. */
  visibilityType?: VisibilityType;
}

@Injectable({ providedIn: 'root' })
export class EventService {
  private api = inject(ApiService);

  /** `activeOnly` excludes disabled categories — the Add/Edit Event picker passes true. */
  getCategories(activeOnly = false): Observable<EventCategory[]> {
    return this.api.get<EventCategory[]>('/events/categories', activeOnly ? { activeOnly: 'true' } : {});
  }

  createCategory(data: Partial<EventCategory>): Observable<EventCategory> {
    return this.api.post<EventCategory>('/events/categories', data);
  }

  updateCategory(id: string, data: Partial<EventCategory>): Observable<EventCategory> {
    return this.api.put<EventCategory>(`/events/categories/${id}`, data);
  }

  getEvents(params: EventsQueryParams = {}): Observable<PaginatedResponse<Event>> {
    const clean: Record<string, any> = {};
    Object.entries(params).forEach(([k, v]) => {
      if (v !== null && v !== undefined && v !== '') clean[k] = v;
    });
    return this.api.get<PaginatedResponse<Event>>('/events', clean);
  }

  getEvent(id: string): Observable<Event> {
    return this.api.get<Event>(`/events/${id}`);
  }

  /** Other events the caller is also allowed to see, related to `id` by category/country. */
  getRelatedEvents(id: string, limit?: number): Observable<Event[]> {
    const params: Record<string, any> = limit ? { limit } : {};
    return this.api.get<Event[]>(`/events/${id}/related`, params).pipe(map((res) => res ?? []));
  }

   createEvent(data: Record<string, any>, images?: File[]): Observable<Event> {
     if (images && images.length > 0) {
       const files = images.map((file) => ({ field: FORM_DATA_FIELD_NAMES.IMAGES, file }));
       return this.api.postWithFile<Event>('/events', data, files);
     }
     return this.api.post<Event>('/events', data);
   }

   updateEvent(id: string, data: Record<string, any>, images?: File[]): Observable<Event> {
     if (images && images.length > 0) {
       const files = images.map((file) => ({ field: FORM_DATA_FIELD_NAMES.IMAGES, file }));
       return this.api.putWithFile<Event>(`/events/${id}`, data, files);
     }
     return this.api.put<Event>(`/events/${id}`, data);
   }

  deleteEvent(id: string): Observable<void> {
    return this.api.delete<void>(`/events/${id}`);
  }

  getMyEvents(params: MyEventsQueryParams = {}): Observable<PaginatedResponse<Event>> {
    const clean: Record<string, any> = {};
    Object.entries(params).forEach(([k, v]) => {
      if (v !== null && v !== undefined && v !== '') clean[k] = v;
    });
    return this.api.get<PaginatedResponse<Event>>('/events/mine', clean);
  }

  getSavedEvents(params: EventsQueryParams = {}): Observable<PaginatedResponse<Event>> {
    const clean: Record<string, any> = {};
    Object.entries(params).forEach(([k, v]) => {
      if (v !== null && v !== undefined && v !== '') clean[k] = v;
    });
    return this.api.get<PaginatedResponse<Event>>('/events/saved', clean);
  }

  saveEvent(id: string): Observable<void> {
    return this.api.post<void>(`/events/${id}/save`);
  }

  unsaveEvent(id: string): Observable<void> {
    return this.api.delete<void>(`/events/${id}/save`);
  }

  approveEvent(id: string): Observable<Event> {
    return this.api.put<Event>(`/events/${id}/approve`);
  }

  rejectEvent(id: string, reason?: string): Observable<Event> {
    return this.api.put<Event>(`/events/${id}/reject`, reason ? { reason } : {});
  }

  requestMoreInfoEvent(id: string, reason: string): Observable<Event> {
    return this.api.put<Event>(`/events/${id}/request-more-info`, { reason });
  }

  getPendingEvents(params?: PendingEventsQueryParams): Observable<PaginatedResponse<Event>> {
    const clean: Record<string, any> = {};
    if (params) {
      Object.entries(params).forEach(([k, v]) => {
        if (v !== null && v !== undefined && v !== '') clean[k] = v;
      });
    }
    return this.api.get<PaginatedResponse<Event>>('/events/pending', clean);
  }

  getPendingEventsCount(): Observable<{ count: number }> {
    return this.api.get<{ count: number }>('/events/pending-count');
  }
}

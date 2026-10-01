import { Injectable, inject } from '@angular/core';
import { Observable, map } from 'rxjs';
import { ApiService } from './api.service';

export interface MasterState {
  id: number;
  name: string;
  countryId: number;
}

export interface MasterCity {
  id: number;
  name: string;
  stateId: number;
}

export interface MasterUniversity {
  id: number;
  name: string;
  countryId: number;
  regionId: number | null;
  cityId: number | null;
  /** Real count of verified, active mentors at this university (0 = none yet). */
  mentorCount?: number;
  courseCount?: number;
}

export interface MasterCourse {
  id: number;
  name: string;
  /** Levels the admin linked this course to at the chosen university. */
  studyLevels?: string[];
}

@Injectable({ providedIn: 'root' })
export class MasterDataService {
  private api = inject(ApiService);

  /** Returns all countries from master_countries table */
  getCountries(): Observable<any[]> {
    return this.api.get<{ data: any[] }>('/master-data/countries').pipe(
      map(res => res.data ?? [])
    );
  }

  /** Returns states for a given countryId */
  getStates(countryId: number): Observable<MasterState[]> {
    return this.api.get<{ data: MasterState[] }>('/master-data/states', { countryId }).pipe(
      map(res => res.data ?? [])
    );
  }

  /** Returns cities for a given stateId */
  getCities(stateId: number): Observable<MasterCity[]> {
    return this.api.get<{ data: MasterCity[] }>('/master-data/cities', { stateId }).pipe(
      map(res => res.data ?? [])
    );
  }

  /** Returns universities for a given countryId (optionally narrowed by regionId) */
  getUniversities(countryId: number, regionId?: number, cityId?: number): Observable<MasterUniversity[]> {
    return this.api.get<{ data: MasterUniversity[] }>('/master-data/universities', { countryId, regionId, cityId }).pipe(
      map(res => res.data ?? [])
    );
  }

  /** Full course catalog; with a university, the courses admin linked to it
   * (falls back to the full list server-side when none are linked yet). */
  getCourses(opts: { universityId?: number; studyLevel?: string } = {}): Observable<MasterCourse[]> {
    return this.api.get<{ data: MasterCourse[] }>('/master-data/courses', opts).pipe(
      map(res => res.data ?? [])
    );
  }
}

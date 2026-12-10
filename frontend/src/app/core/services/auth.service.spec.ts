import { TestBed } from '@angular/core/testing';
import { provideHttpClient } from '@angular/common/http';
import { HttpTestingController, provideHttpClientTesting } from '@angular/common/http/testing';

import { AuthService } from './auth.service';
import { environment } from '../../../environments/environment';

const authResponse = {
  accessToken: 'access-1',
  refreshToken: 'refresh-1',
  user: { id: 'u1', userName: 'jeevi', displayName: 'Jeevi', role: 'USER', roleLevel: 1, email: null, country: '', interests: [] },
};

describe('AuthService', () => {
  let service: AuthService;
  let http: HttpTestingController;

  beforeEach(() => {
    localStorage.clear();
    TestBed.configureTestingModule({ providers: [provideHttpClient(), provideHttpClientTesting()] });
    service = TestBed.inject(AuthService);
    http = TestBed.inject(HttpTestingController);
  });

  afterEach(() => {
    http.verify();
    localStorage.clear();
  });

  it('login stores both tokens and exposes the user', () => {
    service.login('jeevi', 'pw').subscribe();
    const req = http.expectOne(`${environment.apiUrl}/auth/login`);
    expect(req.request.body).toEqual({ identifier: 'jeevi', password: 'pw' });
    req.flush(authResponse);

    expect(service.getAccessToken()).toBe('access-1');
    expect(service.getRefreshToken()).toBe('refresh-1');
    expect(service.currentUser()?.userName).toBe('jeevi');
    expect(service.isAuthenticated()).toBeTrue();
  });

  it('checkUsername url-encodes the name', () => {
    let exists: boolean | undefined;
    service.checkUsername('a b').subscribe((r) => (exists = r.exists));
    http.expectOne(`${environment.apiUrl}/auth/check-username/a%20b`).flush({ exists: true });
    expect(exists).toBeTrue();
  });

  it('googleInitiate does not store a session while a username is still needed', () => {
    service.googleInitiate({ credential: 'c' }).subscribe();
    http.expectOne(`${environment.apiUrl}/auth/google/initiate`).flush({ needsUsername: true, suggestedUsername: 'x' });
    expect(service.getAccessToken()).toBeNull();
  });

  it('googleInitiate skips an existing account when existing login is not allowed (register page)', () => {
    service.googleInitiate({ credential: 'c', allowExistingLogin: false }).subscribe();
    http.expectOne(`${environment.apiUrl}/auth/google/initiate`).flush({ ...authResponse, isNewUser: false });
    expect(service.getAccessToken()).toBeNull();
  });

  it('googleInitiate stores the session for an existing account by default', () => {
    service.googleInitiate({ credential: 'c' }).subscribe();
    http.expectOne(`${environment.apiUrl}/auth/google/initiate`).flush({ ...authResponse, isNewUser: false });
    expect(service.getAccessToken()).toBe('access-1');
  });
});

import { Injectable, inject, signal } from '@angular/core';
import { HttpClient, HttpContext } from '@angular/common/http';
import { BehaviorSubject, Observable, tap, catchError, of, switchMap, throwError } from 'rxjs';
import { environment } from '../../../environments/environment';
import { User, AuthResponse, GoogleAuthResponse, GoogleCompleteResponse, UsernameCheckResponse, UserRegister } from '../models';
import { SKIP_AUTH_REDIRECT } from '../interceptors/http-context-tokens';

@Injectable({ providedIn: 'root' })
export class AuthService {
  private http = inject(HttpClient);
  private baseUrl = environment.apiUrl;

  currentUser = signal<User | null>(null);
  isAuthenticated = signal<boolean>(false);

  private authState$ = new BehaviorSubject<User | null>(null);
  authStateChanges$ = this.authState$.asObservable();

  private readonly ACCESS_TOKEN_KEY = 'accessToken';
  private readonly REFRESH_TOKEN_KEY = 'refreshToken';

  constructor() {
    this.loadStoredAuth();
  }

  login(email: string, password: string): Observable<AuthResponse> {
    return this.http.post<AuthResponse>(`${this.baseUrl}/auth/login`, { identifier: email, password }).pipe(
      tap((response) => this.handleAuthResponse(response))
    );
  }

  register(userData: UserRegister): Observable<AuthResponse> {
  return this.http.post<AuthResponse>(`${this.baseUrl}/auth/register`, userData).pipe(
    tap((response) => this.handleAuthResponse(response))
  );
  }

  // NOTE: No backend routes exist for the methods below — commented out until backend is implemented

  getCountries() {
    return this.http.get<any>(`${this.baseUrl}/master-data/countries`);
  }

  getInterests() {
    return this.http.get<any>(`${this.baseUrl}/master-data/interests`);
  }

  checkUsername(username: string): Observable<UsernameCheckResponse> {
    return this.http.get<UsernameCheckResponse>(`${this.baseUrl}/auth/check-username/${encodeURIComponent(username)}`);
  }

  sendOtp(data: { mobile: string }): Observable<any> {
    return this.http.post(`${this.baseUrl}/send-otp`, data);
  }

  verifyOtp(data: { mobile: string; otp: string }): Observable<any> {
    return this.http.post(`${this.baseUrl}/verify-otp`, data);
  }

  adminLogin(identifier: string, password: string): Observable<AuthResponse> {
    return this.http.post<AuthResponse>(`${this.baseUrl}/auth/admin/login`, { identifier, password }).pipe(
      tap((response) => this.handleAuthResponse(response))
    );
  }

  lookupUser(q: string): Observable<{ found: boolean; dialCode?: string; countryName?: string }> {
    return this.http.get<{ found: boolean; dialCode?: string; countryName?: string }>(
      `${this.baseUrl}/auth/lookup-user`, { params: { q } }
    );
  }

  forgotPasswordSendOTP(data: { usernameOrEmail: string; phoneNumber: string }): Observable<{ message: string; devOtp?: string }> {
    return this.http.post<{ message: string; devOtp?: string }>(`${this.baseUrl}/auth/forgot-password/send-otp`, data);
  }

  verifyResetOtp(data: { usernameOrEmail: string; phoneNumber: string; otp: string; newPassword: string }): Observable<{ message: string }> {
    return this.http.post<{ message: string }>(`${this.baseUrl}/auth/reset-password/verify`, data);
  }

  googleInitiate(data: { credential: string; countryId?: number; allowExistingLogin?: boolean }): Observable<GoogleAuthResponse> {
    const { credential, countryId, allowExistingLogin = true } = data;
    return this.http.post<GoogleAuthResponse>(`${this.baseUrl}/auth/google/initiate`, {
      credential,
      ...(countryId != null ? { country_id: countryId } : {}),
    }).pipe(
      tap((response) => {
        if (!response.needsUsername && response.accessToken) {
          // When allowExistingLogin is false (register page), skip storing tokens
          // for an account that already exists — the component will show an error
          // and redirect to /auth/login without authenticating the session.
          const isExistingAccount = response.isNewUser === false;
          if (!isExistingAccount || allowExistingLogin) {
            this.handleAuthResponse(response as AuthResponse);
          }
        }
      })
    );
  }

  googleComplete(data: { credential: string; username: string; countryId?: number }): Observable<GoogleCompleteResponse> {
    const { credential, username, countryId } = data;
    return this.http.post<GoogleCompleteResponse>(`${this.baseUrl}/auth/google/complete`, {
      credential,
      username,
      ...(countryId != null ? { country_id: countryId } : {}),
    }).pipe(
      tap((response) => this.handleAuthResponse(response))
    );
  }

  logout(): void {
    this.revokeSessionOnServer();
    localStorage.removeItem(this.ACCESS_TOKEN_KEY);
    localStorage.removeItem(this.REFRESH_TOKEN_KEY);
    this.clearUserScopedStorage();
    this.currentUser.set(null);
    this.isAuthenticated.set(false);
    this.authState$.next(null);
  }

  /**
   * Best-effort server-side logout so the refresh token is invalidated, not just
   * forgotten by this browser. Uses fetch (not HttpClient) so a stale token
   * cannot trigger the interceptor's refresh/logout loop.
   */
  private revokeSessionOnServer(): void {
    const token = localStorage.getItem(this.ACCESS_TOKEN_KEY);
    if (!token || typeof fetch === 'undefined') return;
    try {
      fetch(`${this.baseUrl}/auth/logout`, {
        method: 'POST',
        headers: { Authorization: `Bearer ${token}` },
        keepalive: true,
      }).catch(() => { /* offline or already expired: nothing more to do */ });
    } catch { /* ignore */ }
  }

  /** Remove everything stored for the signed-in user so the next account on this browser starts clean. */
  private clearUserScopedStorage(): void {
    try {
      localStorage.removeItem('auth_user');
      localStorage.removeItem('tamilya_selected_country_id');
      const userScopedPrefixes = ['welcome_banner_pending_', 'student-connect:registration-draft:'];
      for (const key of Object.keys(localStorage)) {
        if (userScopedPrefixes.some((prefix) => key.startsWith(prefix))) localStorage.removeItem(key);
      }
      sessionStorage.clear();
    } catch { /* storage unavailable */ }
  }

  refreshToken(): Observable<AuthResponse> {
    const refreshToken = localStorage.getItem(this.REFRESH_TOKEN_KEY);
    // No stored refresh token (cleared, never issued, or already logged out
    // elsewhere) — skip the request entirely instead of sending `null`,
    // which the backend rejects with a 400 ("Expected string, received
    // null") rather than the expected 401. Fail straight to logout so the
    // interceptor's catchError redirects to login as it would for a 401.
    if (!refreshToken) {
      this.logout();
      return throwError(() => new Error('No refresh token available'));
    }
    return this.http.post<AuthResponse>(`${this.baseUrl}/auth/refresh`, { refreshToken }).pipe(
      tap((response) => this.handleAuthResponse(response)),
      catchError((error) => {
        this.logout();
        throw error;
      })
    );
  }

  getCurrentUser(): Observable<User> {
    return this.http.get<User>(`${this.baseUrl}/auth/me`, {
      context: new HttpContext().set(SKIP_AUTH_REDIRECT, true),
    }).pipe(
      tap((user) => {
        this.currentUser.set(user);
        this.isAuthenticated.set(true);
        this.authState$.next(user);
      })
    );
  }

  getAccessToken(): string | null {
    return localStorage.getItem(this.ACCESS_TOKEN_KEY);
  }

  getRefreshToken(): string | null {
    return localStorage.getItem(this.REFRESH_TOKEN_KEY);
  }

  isLoggedIn(): boolean {
    return !!this.getAccessToken();
  }

  private handleAuthResponse(response: AuthResponse): void {
    localStorage.setItem(this.ACCESS_TOKEN_KEY, response.accessToken);
    localStorage.setItem(this.REFRESH_TOKEN_KEY, response.refreshToken);
    const user = this.normalizeUser(response.user);
    localStorage.setItem('auth_user', JSON.stringify(user));
    this.currentUser.set(user);
    this.isAuthenticated.set(true);
    this.authState$.next(user);
  }

  private loadStoredAuth(): void {
    if (typeof window === 'undefined') return;

    const token = localStorage.getItem(this.ACCESS_TOKEN_KEY);
    const storedUser = localStorage.getItem('auth_user');

    if (!token) return;

    // Immediately restore from localStorage so UI never sees an empty currentUser on refresh
    if (storedUser) {
      try {
        const raw = JSON.parse(storedUser);
        const user = this.normalizeUser(raw);
        this.currentUser.set(user);
        this.isAuthenticated.set(true);
        this.authState$.next(user);
      } catch {
        // corrupted stored data — clear it
        localStorage.removeItem('auth_user');
      }
    }

    // Validate token with server in background and refresh the user data
    // this.getCurrentUser().pipe( // need to uncommand once user api is ready
    //   catchError(() => {
    //     this.logout();
    //     return of(null);
    //   })
    // ).subscribe();
  }

  /**
   * Normalises a raw user object that may have either the old snake_case keys
   * (stored in localStorage from a previous session) or the new camelCase keys
   * returned by the fixed backend.  Always returns a fully-typed User.
   */
  private normalizeUser(raw: any): User {
    return {
      id:                  raw.id,
      email:               raw.email ?? null,
      userName:            raw.userName  || raw.user_name  || '',
      displayName:         raw.displayName || raw.display_name || '',
      roleLevel:           raw.roleLevel  ?? raw.role_level  ?? 1,
      phoneNo:             raw.phoneNo    || raw.phone_no,
      whatsappNo:          raw.whatsappNo || raw.whatsapp_no,
      avatar:              raw.avatar     || undefined,
      role:                raw.role       || 'USER',
      countryId:           raw.countryId  ?? raw.country_id,
      country:             raw.country    || '',
      location:            raw.location   || undefined,
      pincode:             raw.pincode    || undefined,
      interests:           raw.interests  || [],
      professionalCategory: raw.professionalCategory || raw.professional_category || undefined,
      bio:                 raw.bio        || undefined,
      isTrusted:           raw.isTrusted  ?? raw.is_trusted  ?? false,
      isBlocked:           raw.isBlocked  ?? raw.is_blocked  ?? false,
      isActive:            raw.isActive   ?? raw.is_active   ?? true,
      profileCompletion:   raw.profileCompletion ?? raw.profile_completion ?? 0,
      profileCompletionBreakdown: raw.profileCompletionBreakdown ?? undefined,
      createdAt:           raw.createdAt  || raw.created_at  || '',
      updatedAt:           raw.updatedAt  || raw.updated_at  || '',
    };
  }
}

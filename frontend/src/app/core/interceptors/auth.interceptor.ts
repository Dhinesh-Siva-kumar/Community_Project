import { inject } from '@angular/core';
import { HttpInterceptorFn, HttpErrorResponse, HttpRequest, HttpHandlerFn } from '@angular/common/http';
import { Router } from '@angular/router';
import { catchError, switchMap, throwError, BehaviorSubject, filter, take } from 'rxjs';
import { AuthService } from '../services/auth.service';
import { SKIP_AUTH_REDIRECT } from './http-context-tokens';
import { environment } from '../../../environments/environment';

const AUTH_ENDPOINTS = [
  '/auth/login',
  '/auth/register',
  '/auth/refresh',
  '/auth/admin/login',
  '/auth/google/initiate',
  '/auth/google/complete',
];

let isRefreshing = false;
const refreshToken$ = new BehaviorSubject<string | null>(null);

function shouldSkipToken(url: string): boolean {
  return AUTH_ENDPOINTS.some((endpoint) => url.includes(endpoint));
}

// The bearer token is only ever sent to our own API, never to third-party URLs.
function isOwnApiUrl(url: string): boolean {
  return url.startsWith(environment.apiUrl);
}

export const authInterceptor: HttpInterceptorFn = (req, next) => {
  const authService = inject(AuthService);
  const router = inject(Router);

  if (shouldSkipToken(req.url) || !isOwnApiUrl(req.url)) {
    return next(req);
  }

  const token = authService.getAccessToken();
  const authReq = token ? addToken(req, token) : req;

  return next(authReq).pipe(
    catchError((error: HttpErrorResponse) => {
      if (error.status === 401 && !shouldSkipToken(req.url)) {
        return handle401Error(req, next, authService, router);
      }
      return throwError(() => error);
    })
  );
};

function addToken(req: HttpRequest<unknown>, token: string): HttpRequest<unknown> {
  return req.clone({
    setHeaders: {
      Authorization: `Bearer ${token}`,
    },
  });
}

function handle401Error(
  req: HttpRequest<unknown>,
  next: HttpHandlerFn,
  authService: AuthService,
  router: Router
) {
  if (!isRefreshing) {
    isRefreshing = true;
    refreshToken$.next(null);

    return authService.refreshToken().pipe(
      switchMap((response) => {
        isRefreshing = false;
        refreshToken$.next(response.accessToken);
        return next(addToken(req, response.accessToken));
      }),
      catchError((error) => {
        isRefreshing = false;
        authService.logout();
        if (!req.context.get(SKIP_AUTH_REDIRECT)) {
          router.navigate(['/auth/login']);
        }
        return throwError(() => error);
      })
    );
  }

  return refreshToken$.pipe(
    filter((token) => token !== null),
    take(1),
    switchMap((token) => next(addToken(req, token!)))
  );
}

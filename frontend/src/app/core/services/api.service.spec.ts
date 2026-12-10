import { TestBed } from '@angular/core/testing';
import { provideHttpClient } from '@angular/common/http';
import { HttpTestingController, provideHttpClientTesting } from '@angular/common/http/testing';

import { ApiService } from './api.service';
import { environment } from '../../../environments/environment';

describe('ApiService', () => {
  let api: ApiService;
  let http: HttpTestingController;

  beforeEach(() => {
    TestBed.configureTestingModule({ providers: [provideHttpClient(), provideHttpClientTesting()] });
    api = TestBed.inject(ApiService);
    http = TestBed.inject(HttpTestingController);
  });

  afterEach(() => http.verify());

  it('sends query params but drops null, undefined and empty ones', () => {
    api.get('/posts', { page: 2, q: '', a: null, b: undefined, flag: false }).subscribe();
    const req = http.expectOne((r) => r.url === `${environment.apiUrl}/posts`);
    expect(req.request.params.get('page')).toBe('2');
    expect(req.request.params.get('flag')).toBe('false');
    expect(req.request.params.has('q')).toBeFalse();
    expect(req.request.params.has('a')).toBeFalse();
    expect(req.request.params.has('b')).toBeFalse();
    req.flush([]);
  });

  it('posts a JSON body and deletes with an optional body', () => {
    api.post('/x', { a: 1 }).subscribe();
    const post = http.expectOne(`${environment.apiUrl}/x`);
    expect(post.request.method).toBe('POST');
    expect(post.request.body).toEqual({ a: 1 });
    post.flush({});

    api.delete('/x', { id: 1 }).subscribe();
    const del = http.expectOne(`${environment.apiUrl}/x`);
    expect(del.request.method).toBe('DELETE');
    expect(del.request.body).toEqual({ id: 1 });
    del.flush({});
  });

  it('postWithFile builds multipart data, repeating array fields and skipping nulls', () => {
    const file = new File(['x'], 'a.png');
    api.postWithFile('/up', { tags: ['a', 'b'], skip: null, name: 'n' }, [{ field: 'image', file }]).subscribe();
    const req = http.expectOne(`${environment.apiUrl}/up`);
    const body = req.request.body as FormData;
    expect(body.getAll('tags')).toEqual(['a', 'b']);
    expect(body.has('skip')).toBeFalse();
    expect(body.get('name')).toBe('n');
    expect((body.get('image') as File).name).toBe('a.png');
    req.flush({});
  });
});

import { TestBed } from '@angular/core/testing';
import { TranslateService } from '@ngx-translate/core';

import { ToastService } from './toast.service';

describe('ToastService', () => {
  let service: ToastService;

  beforeEach(() => {
    TestBed.configureTestingModule({
      providers: [{ provide: TranslateService, useValue: { instant: (key: string) => `t:${key}` } }],
    });
    service = TestBed.inject(ToastService);
  });

  it('adds a translated toast of the given type and removes it by id', () => {
    service.success('a.key');
    expect(service.toasts().length).toBe(1);
    expect(service.toasts()[0]).toEqual(jasmine.objectContaining({ message: 't:a.key', type: 'success' }));
    service.remove(service.toasts()[0].id);
    expect(service.toasts().length).toBe(0);
  });

  it('errorFrom prefers the server message and otherwise uses the fallback', () => {
    service.errorFrom({ error: { message: 'Server says no' } }, 'fallback');
    service.errorFrom({ error: { message: '' } }, 'fallback');
    service.errorFrom(null, 'fallback');
    expect(service.toasts().map((t) => t.message)).toEqual(['t:Server says no', 't:fallback', 't:fallback']);
    expect(service.toasts().every((t) => t.type === 'error')).toBeTrue();
  });
});

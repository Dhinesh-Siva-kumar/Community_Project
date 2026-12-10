import './setup-env';
import test from 'node:test';
import assert from 'node:assert/strict';
import type { Request } from 'express';

import { paramId, queryFlag } from '../src/common/dto/params';
import { AppError } from '../src/middleware/errorHandler';

const req = (params: Record<string, unknown> = {}, query: Record<string, unknown> = {}) =>
  ({ params, query }) as unknown as Request;

test('paramId returns the route parameter', () => {
  assert.equal(paramId(req({ id: 'abc' })), 'abc');
  assert.equal(paramId(req({ userId: 'u1' }), 'userId'), 'u1');
});

test('paramId rejects a missing or empty parameter with a 400 AppError', () => {
  for (const r of [req({}), req({ id: '' })]) {
    assert.throws(() => paramId(r), (err) => err instanceof AppError && err.statusCode === 400 && err.code === 'INVALID_PARAM');
  }
});

test('queryFlag is true only for the string "true"', () => {
  assert.equal(queryFlag(req({}, { activeOnly: 'true' }), 'activeOnly'), true);
  assert.equal(queryFlag(req({}, { activeOnly: 'false' }), 'activeOnly'), false);
  assert.equal(queryFlag(req({}, { activeOnly: '1' }), 'activeOnly'), false);
  assert.equal(queryFlag(req(), 'activeOnly'), false);
});

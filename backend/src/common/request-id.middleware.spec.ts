import { resolveRequestId } from './request-id.middleware';

describe('resolveRequestId', () => {
  it('reuses a valid id sent by the app', () => {
    expect(resolveRequestId('3f2b9c1e-7d4a-4e8b-9a61-2c5d8e0f1a23')).toBe(
      '3f2b9c1e-7d4a-4e8b-9a61-2c5d8e0f1a23',
    );
  });

  it('creates a new id when none is sent', () => {
    expect(resolveRequestId(undefined)).toMatch(/^[0-9a-f-]{36}$/);
  });

  it('replaces an id that could inject fake log lines', () => {
    const malicious = 'abc\n{"level":"error"}';
    const id = resolveRequestId(malicious);
    expect(id).not.toBe(malicious);
    expect(id).toMatch(/^[0-9a-f-]{36}$/);
  });
});

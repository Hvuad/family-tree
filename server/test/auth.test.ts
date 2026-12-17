import { describe, expect, it } from 'vitest';

import { call, signUp, useCleanDb } from './helpers.js';

useCleanDb();

describe('auth', () => {
  it('sign-up returns a bearer token that works for /api/me', async () => {
    const u = await signUp('Ton');
    const me = await u.req('GET', '/api/me');
    expect(me.status).toBe(200);
    expect(me.json).toMatchObject({ name: 'Ton', email: 'ton@example.com' });
  });

  it('sign-in with email and password', async () => {
    await signUp('Fon');
    const bad = await call('POST', '/api/auth/sign-in/email', { email: 'fon@example.com', password: 'wrong-password' });
    expect(bad.status).toBe(401);
    const ok = await call('POST', '/api/auth/sign-in/email', { email: 'fon@example.com', password: 'password123' });
    expect(ok.status).toBe(200);
    const token = ok.headers.get('set-auth-token')!;
    expect((await call('GET', '/api/me', undefined, token)).json.email).toBe('fon@example.com');
  });

  it('rejects short passwords and duplicate emails', async () => {
    expect((await call('POST', '/api/auth/sign-up/email', { name: 'x', email: 'x@example.com', password: 'short' })).status).toBe(400);
    await signUp('Dup');
    expect((await call('POST', '/api/auth/sign-up/email', { name: 'Dup', email: 'dup@example.com', password: 'password123' })).status).toBe(422);
  });

  it('protected routes need a session; sign-out ends it', async () => {
    expect((await call('GET', '/api/me')).status).toBe(401);
    expect((await call('GET', '/api/families')).status).toBe(401);
    expect((await call('GET', '/api/me', undefined, 'not-a-token')).status).toBe(401);
    const u = await signUp('Out');
    expect((await u.req('POST', '/api/auth/sign-out', {})).status).toBe(200);
    expect((await u.req('GET', '/api/me')).status).toBe(401);
  });

  it('CORS allows configured origins and exposes the token header', async () => {
    const { app } = await import('./helpers.js');
    const res = await app.request('/api/health', { headers: { origin: 'http://localhost:5555' } });
    expect(res.headers.get('access-control-allow-origin')).toBe('http://localhost:5555');
    expect(res.headers.get('access-control-expose-headers')).toContain('set-auth-token');
    const evil = await app.request('/api/health', { headers: { origin: 'https://evil.example' } });
    expect(evil.headers.get('access-control-allow-origin')).toBeNull();
  });
});

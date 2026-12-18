import { describe, expect, it } from 'vitest';

import { createApp } from '../src/app.js';
import { memoryMailer } from '../src/mail.js';
import { call as callNoMail, db, useCleanDb } from './helpers.js';

useCleanDb();

// The same database, but an app that sends (captured) email.
const mails = memoryMailer();
const { app } = createApp({
  db,
  secret: 'test-secret-test-secret-test-secret-0123',
  baseURL: 'http://localhost:8787',
  corsOrigins: ['http://localhost:*'],
  rateLimit: false,
  mailer: mails,
});

async function call(method: string, path: string, body?: unknown, token?: string) {
  const headers: Record<string, string> = {};
  if (body !== undefined) headers['content-type'] = 'application/json';
  if (token) headers.authorization = `Bearer ${token}`;
  const res = await app.request(path, { method, headers, body: body === undefined ? undefined : JSON.stringify(body), redirect: 'manual' });
  const text = await res.text();
  let json: any = null;
  try {
    json = text ? JSON.parse(text) : null;
  } catch {
    json = text;
  }
  return { status: res.status, json, headers: res.headers };
}

/** The link in the latest mail to [to], as a path on this server. */
function lastLink(to: string) {
  const m = [...mails.sent].reverse().find((x) => x.to === to);
  if (!m) throw new Error(`no mail to ${to}`);
  const url = /https?:\/\/[^\s]+/.exec(m.text)![0];
  const u = new URL(url);
  return { mail: m, path: u.pathname + u.search };
}

const signIn = (email: string, password: string) => call('POST', '/api/auth/sign-in/email', { email, password });

describe('email confirmation', () => {
  it('the config endpoint says what the sign-in screen offers', async () => {
    expect((await call('GET', '/api/config')).json).toEqual({ emailVerification: true, passwordReset: true });
    expect((await callNoMail('GET', '/api/config')).json).toEqual({ emailVerification: false, passwordReset: false });
  });

  it('sign-up sends a link; no session until it is opened', async () => {
    const r = await call('POST', '/api/auth/sign-up/email', { name: 'Mali', email: 'mali@example.com', password: 'password123', callbackURL: '/?verified=1' });
    expect(r.status).toBe(200);
    expect(r.headers.get('set-auth-token')).toBeNull();

    const { mail, path } = lastLink('mali@example.com');
    expect(mail.subject).toContain('Confirm your email');
    expect(mail.html).toContain('Mali');
    expect(path).toMatch(/^\/api\/auth\/verify-email\?token=/);

    // Signing in first is refused and sends a fresh link.
    const before = mails.sent.length;
    const early = await signIn('mali@example.com', 'password123');
    expect(early.status).toBe(403);
    expect(early.json.code).toBe('EMAIL_NOT_VERIFIED');
    expect(mails.sent.length).toBe(before + 1);

    // Opening the link confirms the address and goes back to the app.
    const v = await call('GET', path);
    expect(v.status).toBe(302);
    expect(v.headers.get('location')).toBe('/?verified=1');

    const ok = await signIn('mali@example.com', 'password123');
    expect(ok.status).toBe(200);
    const token = ok.headers.get('set-auth-token')!;
    expect((await call('GET', '/api/me', undefined, token)).json.email).toBe('mali@example.com');
  });

  it('signing up through an invite: confirm anywhere, the first sign-in joins', async () => {
    const owner = await call('POST', '/api/auth/sign-up/email', { name: 'Ton', email: 'ton@example.com', password: 'password123' });
    expect(owner.status).toBe(200);
    await call('GET', lastLink('ton@example.com').path);
    const ton = (await signIn('ton@example.com', 'password123')).headers.get('set-auth-token')!;
    const fam = (await call('POST', '/api/families', { name: 'ตั้งสกุล' }, ton)).json;
    await call('PUT', `/api/families/${fam.id}`, { baseVersion: 0, meId: 'ton', people: [
      { id: 'ton', name: 'Ton', fullName: '', gender: 'male', seq: 0 },
      { id: 'mali', name: 'มะลิ', fullName: '', gender: 'female', seq: 1 },
    ] }, ton);
    const invite = (await call('POST', `/api/families/${fam.id}/invites`, { personId: 'mali', role: 'editor' }, ton)).json.token;

    const callbackURL = `/?verified=1&invite=${invite}`;
    await call('POST', '/api/auth/sign-up/email', { name: 'Mali', email: 'mali2@example.com', password: 'password123', callbackURL, invite });
    const v = await call('GET', lastLink('mali2@example.com').path);
    expect(v.headers.get('location')).toBe(callbackURL);

    const mali = (await signIn('mali2@example.com', 'password123')).headers.get('set-auth-token')!;
    expect((await call('POST', '/api/invites/claim', undefined, mali)).json.joined).toMatchObject({ id: fam.id, meId: 'mali' });
  });

  it('a bad link is refused', async () => {
    const v = await call('GET', '/api/auth/verify-email?token=nope&callbackURL=/');
    expect(v.status).toBe(302);
    expect(v.headers.get('location')).toContain('error=');
  });

  it('a failing mail server does not break sign-up', async () => {
    const broken = createApp({
      db,
      secret: 'test-secret-test-secret-test-secret-0123',
      baseURL: 'http://localhost:8787',
      corsOrigins: [],
      rateLimit: false,
      mailer: async () => {
        throw new Error('smtp down');
      },
    }).app;
    const res = await broken.request('/api/auth/sign-up/email', {
      method: 'POST',
      headers: { 'content-type': 'application/json' },
      body: JSON.stringify({ name: 'Down', email: 'down@example.com', password: 'password123' }),
    });
    expect(res.status).toBe(200);
  });
});

describe('forgot password', () => {
  async function verifiedUser(name: string, email: string, password: string) {
    await call('POST', '/api/auth/sign-up/email', { name, email, password });
    await call('GET', lastLink(email).path);
    const r = await signIn(email, password);
    expect(r.status).toBe(200);
    return r.headers.get('set-auth-token')!;
  }

  it('a reset link sets a new password and signs out every device', async () => {
    const oldToken = await verifiedUser('Nok', 'nok@example.com', 'password123');

    const req = await call('POST', '/api/auth/request-password-reset', { email: 'nok@example.com', redirectTo: '/reset-password' });
    expect(req.status).toBe(200);
    const { mail, path } = lastLink('nok@example.com');
    expect(mail.subject).toContain('Reset your password');
    expect(path).toMatch(/^\/api\/auth\/reset-password\/[^?]+\?callbackURL=/);

    // The link lands on the web app's reset page with the token.
    const land = await call('GET', path);
    expect(land.status).toBe(302);
    const loc = new URL(land.headers.get('location')!, 'http://localhost:8787');
    expect(loc.pathname).toBe('/reset-password');
    const token = loc.searchParams.get('token')!;
    expect(token).toBeTruthy();

    expect((await call('POST', '/api/auth/reset-password', { newPassword: 'short', token })).status).toBe(400);
    expect((await call('POST', '/api/auth/reset-password', { newPassword: 'new-password-1', token })).status).toBe(200);
    // Used once only.
    expect((await call('POST', '/api/auth/reset-password', { newPassword: 'new-password-2', token })).status).toBe(400);

    expect((await call('GET', '/api/me', undefined, oldToken)).status).toBe(401);
    expect((await signIn('nok@example.com', 'password123')).status).toBe(401);
    expect((await signIn('nok@example.com', 'new-password-1')).status).toBe(200);
  });

  it('an unknown address gets the same answer and no mail', async () => {
    const before = mails.sent.length;
    const r = await call('POST', '/api/auth/request-password-reset', { email: 'nobody@example.com', redirectTo: '/reset-password' });
    expect(r.status).toBe(200);
    expect(mails.sent.length).toBe(before);
  });
});

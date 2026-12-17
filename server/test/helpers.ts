import 'dotenv/config';

import { sql } from 'drizzle-orm';
import { afterAll, beforeEach } from 'vitest';

import { createApp } from '../src/app.js';
import { createDb } from '../src/db/client.js';

const { db, pool } = createDb(process.env.TEST_DATABASE_URL!);
export { db };
export const { app } = createApp({
  db,
  secret: 'test-secret-test-secret-test-secret-0123',
  baseURL: 'http://localhost:8787',
  corsOrigins: ['http://localhost:*'],
  rateLimit: false,
});

const TABLES = ['family_invite', 'family_revision', 'family_photo', 'person', 'family_member', 'family', 'progress', 'glossary_term', 'session', 'account', 'verification', 'user'];

export function useCleanDb() {
  beforeEach(async () => {
    await db.execute(sql`SET FOREIGN_KEY_CHECKS = 0`);
    for (const t of TABLES) await db.execute(sql.raw(`TRUNCATE TABLE \`${t}\``));
    await db.execute(sql`SET FOREIGN_KEY_CHECKS = 1`);
  });
  afterAll(async () => {
    await pool.end();
  });
}

export interface Client {
  token: string;
  id: string;
  email: string;
  req: (method: string, path: string, body?: unknown) => Promise<{ status: number; json: any; headers: Headers }>;
}

export async function call(method: string, path: string, body?: unknown, token?: string) {
  const headers: Record<string, string> = {};
  if (body !== undefined) headers['content-type'] = 'application/json';
  if (token) headers.authorization = `Bearer ${token}`;
  const res = await app.request(path, { method, headers, body: body === undefined ? undefined : JSON.stringify(body) });
  const text = await res.text();
  return { status: res.status, json: text ? JSON.parse(text) : null, headers: res.headers };
}

/** Signs up a user and returns a client that sends their bearer token. */
export async function signUp(name: string, email = `${name.toLowerCase()}@example.com`, password = 'password123'): Promise<Client> {
  const r = await call('POST', '/api/auth/sign-up/email', { name, email, password });
  if (r.status !== 200) throw new Error(`sign-up failed ${r.status} ${JSON.stringify(r.json)}`);
  const token = r.headers.get('set-auth-token');
  if (!token) throw new Error('no set-auth-token header');
  return { token, id: r.json.user.id, email, req: (m, p, b) => call(m, p, b, token) };
}

export const person = (id: string, name: string, extra: Record<string, unknown> = {}) => ({
  id,
  name,
  fullName: '',
  gender: 'male',
  birthYear: null,
  alive: true,
  fatherId: null,
  motherId: null,
  spouseIds: [],
  photo: null,
  seq: 0,
  ...extra,
});

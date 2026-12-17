import { betterAuth } from 'better-auth';
import { drizzleAdapter } from 'better-auth/adapters/drizzle';
import { bearer } from 'better-auth/plugins/bearer';

import type { DB } from './db/client.js';
import * as schema from './db/schema.js';

export interface AuthOptions {
  db: DB;
  secret: string;
  baseURL: string;
  trustedOrigins: string[];
  /** Off in tests so sign-ups are not throttled. */
  rateLimit?: boolean;
}

/**
 * Email + password sign-in. The bearer plugin lets the Flutter app use the
 * session token in an `Authorization: Bearer …` header instead of cookies;
 * sign-in/sign-up responses carry it in the `set-auth-token` header.
 */
export function createAuth(o: AuthOptions) {
  return betterAuth({
    secret: o.secret,
    baseURL: o.baseURL,
    basePath: '/api/auth',
    trustedOrigins: o.trustedOrigins,
    database: drizzleAdapter(o.db, {
      provider: 'mysql',
      schema: { user: schema.user, session: schema.session, account: schema.account, verification: schema.verification },
    }),
    emailAndPassword: { enabled: true, minPasswordLength: 8, autoSignIn: true },
    session: { expiresIn: 60 * 60 * 24 * 30, updateAge: 60 * 60 * 24 },
    rateLimit: { enabled: o.rateLimit ?? true },
    // The app puts the socket's IP in this header (see app.ts).
    advanced: { ipAddress: { ipAddressHeaders: ['x-family-client-ip'] } },
    plugins: [bearer()],
  });
}

export type Auth = ReturnType<typeof createAuth>;

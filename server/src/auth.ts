import { betterAuth } from 'better-auth';
import { drizzleAdapter } from 'better-auth/adapters/drizzle';
import { bearer } from 'better-auth/plugins/bearer';

import type { DB } from './db/client.js';
import * as schema from './db/schema.js';
import { type Mailer, resetPasswordMail, verifyEmailMail } from './mail.js';

export interface AuthOptions {
  db: DB;
  secret: string;
  baseURL: string;
  trustedOrigins: string[];
  /** Off in tests so sign-ups are not throttled. */
  rateLimit?: boolean;
  /**
   * Sends confirmation and password-reset emails. Without one, new accounts
   * need no confirmation and "forgot password" is off.
   */
  mailer?: Mailer | null;
  /** Sign-up carried an `invite` token (an invite link being followed). */
  onSignUpInvite?: (userId: string, token: string) => Promise<void>;
}

/** Mail goes out in the background: a slow SMTP server must not hold up the
 * response, nor reveal through timing whether an address has an account. */
function sendLater(mailer: Mailer, mail: Parameters<Mailer>[0]) {
  mailer(mail).catch((e: unknown) => console.error(`mail to ${mail.to} failed:`, e instanceof Error ? e.message : e));
}

/**
 * Email + password sign-in. The bearer plugin lets the Flutter app use the
 * session token in an `Authorization: Bearer …` header instead of cookies;
 * sign-in/sign-up responses carry it in the `set-auth-token` header.
 */
export function createAuth(o: AuthOptions) {
  const mailer = o.mailer ?? null;
  return betterAuth({
    secret: o.secret,
    baseURL: o.baseURL,
    basePath: '/api/auth',
    trustedOrigins: o.trustedOrigins,
    database: drizzleAdapter(o.db, {
      provider: 'mysql',
      schema: { user: schema.user, session: schema.session, account: schema.account, verification: schema.verification },
    }),
    emailAndPassword: {
      enabled: true,
      minPasswordLength: 8,
      // With mail: sign-up sends a confirmation link and gives no session
      // until the address is confirmed.
      requireEmailVerification: !!mailer,
      autoSignIn: !mailer,
      ...(mailer && {
        sendResetPassword: async ({ user, url }) => sendLater(mailer, resetPasswordMail(user.email, user.name, url)),
        resetPasswordTokenExpiresIn: 60 * 60,
        // A new password signs out every device.
        revokeSessionsOnPasswordReset: true,
      }),
    },
    ...(mailer && {
      emailVerification: {
        sendOnSignUp: true,
        // Signing in before confirming sends a fresh link.
        sendOnSignIn: true,
        autoSignInAfterVerification: false,
        expiresIn: 60 * 60 * 24,
        sendVerificationEmail: async ({ user, url }) => sendLater(mailer, verifyEmailMail(user.email, user.name, url)),
      },
    }),
    databaseHooks: {
      user: {
        create: {
          // Runs after the sign-up transaction; a bad link must not fail sign-up.
          after: async (u, ctx) => {
            const invite = (ctx?.body as { invite?: unknown } | undefined)?.invite;
            if (typeof invite !== 'string' || !invite || !o.onSignUpInvite) return;
            await o.onSignUpInvite(u.id, invite).catch((e: unknown) => console.error('reserving invite failed:', e));
          },
        },
      },
    },
    session: { expiresIn: 60 * 60 * 24 * 30, updateAge: 60 * 60 * 24 },
    rateLimit: { enabled: o.rateLimit ?? true },
    // The app puts the socket's IP in this header (see app.ts).
    advanced: { ipAddress: { ipAddressHeaders: ['x-family-client-ip'] } },
    plugins: [bearer()],
  });
}

export type Auth = ReturnType<typeof createAuth>;

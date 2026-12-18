import { Hono, type Context } from 'hono';
import { serveStatic } from '@hono/node-server/serve-static';
import { bodyLimit } from 'hono/body-limit';
import { cors } from 'hono/cors';
import { secureHeaders } from 'hono/secure-headers';

import { createAuth } from './auth.js';
import type { Mailer } from './mail.js';
import type { DB } from './db/client.js';
import type { AppEnv } from './env.js';
import { Families, HttpError } from './families.js';
import { familiesRoutes, invitesRoutes } from './routes/families.js';
import { glossaryRoutes } from './routes/glossary.js';
import { progressRoutes } from './routes/progress.js';
import { requireUser } from './routes/util.js';

export interface AppConfig {
  db: DB;
  secret: string;
  baseURL: string;
  /** e.g. ["http://localhost:*"]; "*" wildcards allowed in the port or subdomain. */
  corsOrigins: string[];
  rateLimit?: boolean;
  /** The caller's IP from the socket (used for auth rate limiting). */
  clientIp?: (c: Context) => string | undefined;
  /** Folder with the Flutter web build to serve at "/" (optional). */
  webDir?: string;
  /** Confirmation and password-reset emails (optional). */
  mailer?: Mailer | null;
}

/** Set by this server only; any value sent by a client is replaced. */
export const CLIENT_IP_HEADER = 'x-family-client-ip';

const wildcard = (pattern: string) => new RegExp('^' + pattern.split('*').map((s) => s.replace(/[.+?^${}()|[\]\\/]/g, '\\$&')).join('[^/]*') + '$');

export function createApp(cfg: AppConfig) {
  const auth = createAuth({ db: cfg.db, secret: cfg.secret, baseURL: cfg.baseURL, trustedOrigins: cfg.corsOrigins, rateLimit: cfg.rateLimit, mailer: cfg.mailer,
    onSignUpInvite: (userId, token) => new Families(cfg.db).reserveInvite(token, userId) });
  const allowed = cfg.corsOrigins.map(wildcard);

  const app = new Hono<AppEnv>();
  app.use(secureHeaders());
  app.use(
    '/api/*',
    cors({
      origin: (o) => (allowed.some((r) => r.test(o)) ? o : null),
      allowHeaders: ['Content-Type', 'Authorization'],
      allowMethods: ['GET', 'POST', 'PUT', 'PATCH', 'DELETE', 'OPTIONS'],
      exposeHeaders: ['set-auth-token'],
      credentials: true,
      maxAge: 600,
    }),
  );
  // Photos are base64 in the family JSON: allow big bodies for saves only.
  const big = bodyLimit({ maxSize: 64 * 1024 * 1024 });
  const small = bodyLimit({ maxSize: 256 * 1024 });
  app.use('/api/*', (c, next) => (c.req.method === 'PUT' && /^\/api\/families\/\d+$/.test(c.req.path) ? big : small)(c, next));

  app.get('/api/health', (c) => c.json({ ok: true }));
  // What the sign-in screen should offer.
  app.get('/api/config', (c) => c.json({ emailVerification: !!cfg.mailer, passwordReset: !!cfg.mailer }));
  app.on(['GET', 'POST'], '/api/auth/*', (c) => {
    const headers = new Headers(c.req.raw.headers);
    headers.delete(CLIENT_IP_HEADER);
    const ip = cfg.clientIp?.(c);
    if (ip) headers.set(CLIENT_IP_HEADER, ip);
    return auth.handler(new Request(c.req.raw, { headers }));
  });

  // Attach the signed-in user (bearer token or cookie) for the routes below.
  app.use('/api/*', async (c, next) => {
    const s = await auth.api.getSession({ headers: c.req.raw.headers });
    if (s) {
      c.set('user', s.user);
      c.set('session', s.session);
    }
    await next();
  });

  app.get('/api/me', requireUser, (c) => {
    const u = c.get('user');
    return c.json({ id: u.id, name: u.name, email: u.email });
  });
  app.use('/api/families/*', requireUser);
  app.use('/api/families', requireUser);
  app.use('/api/progress', requireUser);
  app.route('/api/families', familiesRoutes(cfg.db));
  app.route('/api/progress', progressRoutes(cfg.db));
  app.route('/api/glossary', glossaryRoutes(cfg.db));
  app.route('/api/invites', invitesRoutes(cfg.db));

  // The Flutter web build (uploaded by scripts/deploy-web.sh). Unknown
  // non-API paths get index.html so the app's own routes work on reload.
  if (cfg.webDir) {
    const root = cfg.webDir;
    const noCache = async (c: Context, next: () => Promise<void>) => {
      await next();
      c.header('Cache-Control', 'no-cache');
    };
    app.use('*', async (c, next) => (c.req.path.startsWith('/api/') ? next() : noCache(c, next)));
    app.get('*', serveStatic({ root }));
    app.get('*', async (c, next) => (c.req.path.startsWith('/api/') ? next() : serveStatic({ root, path: 'index.html' })(c, next)));
  }

  app.notFound((c) => c.json({ error: 'not_found' }, 404));
  app.onError((err, c) => {
    if (err instanceof HttpError) return c.json({ error: err.code, ...err.extra }, err.status);
    console.error(err);
    return c.json({ error: 'server_error' }, 500);
  });
  return { app, auth };
}

import 'dotenv/config';
import { existsSync } from 'node:fs';
import { fileURLToPath } from 'node:url';

import { serve } from '@hono/node-server';
import { migrate } from 'drizzle-orm/mysql2/migrator';
import { getConnInfo } from '@hono/node-server/conninfo';

import { createApp } from './app.js';
import { smtpMailerFromEnv } from './mail.js';
import { createDb } from './db/client.js';

const need = (k: string) => {
  const v = process.env[k];
  if (!v) throw new Error(`${k} is not set (see .env.example)`);
  return v;
};

const secret = need('BETTER_AUTH_SECRET');
if (secret.length < 32 || secret === 'change-me') throw new Error('BETTER_AUTH_SECRET must be at least 32 random characters');

// `--test`: the test database on port 8798 (for the Flutter sync tests).
const testMode = process.argv.includes('--test');
const { db, pool } = createDb(need(testMode ? 'TEST_DATABASE_URL' : 'DATABASE_URL'));

// In production, apply pending migrations before serving (the bundle ships
// ./drizzle next to server.mjs). Set MIGRATE_ON_START=false to skip.
if (process.env.NODE_ENV === 'production' && process.env.MIGRATE_ON_START !== 'false') {
  const here = new URL('./drizzle', import.meta.url);
  const folder = existsSync(here) ? here : new URL('../drizzle', import.meta.url);
  await migrate(db, { migrationsFolder: fileURLToPath(folder) });
  console.log('migrations up to date');
}
const { app } = createApp({
  db,
  secret,
  baseURL: need('BETTER_AUTH_URL'),
  clientIp: (c) => getConnInfo(c).remote.address,
  webDir: webDir(),
  mailer: mailer(),
  // The Flutter sync tests sign up many accounts in a few seconds.
  rateLimit: !testMode,
  corsOrigins: (process.env.CORS_ORIGINS ?? '').split(',').map((s) => s.trim()).filter(Boolean),
});

// Under Passenger, PORT may not be a number (it intercepts listen() anyway).
/** SMTP from SMTP_* (never in --test mode: the Flutter sync tests sign up
 * many throwaway accounts and need no email confirmation). */
function mailer() {
  const m = testMode ? null : smtpMailerFromEnv();
  console.log(m ? `mail via ${process.env.SMTP_HOST} as ${process.env.SMTP_USER}` : 'no SMTP_HOST/SMTP_USER: email confirmation and password reset are off');
  return m;
}

/**
 * WEB_DIR, or else ../../../tree-web from the bundle (next to the app folder
 * on the host: <subscription>/tree-web), when it has an index.html.
 */
function webDir() {
  const dir = process.env.WEB_DIR ?? fileURLToPath(new URL('../../../tree-web/', import.meta.url));
  if (!existsSync(`${dir}/index.html`)) {
    console.log(`no web UI at ${dir} (API only)`);
    return undefined;
  }
  console.log(`serving web UI from ${dir}`);
  return dir;
}

const port = testMode ? 8798 : Number(process.env.PORT) || 8787;
// Under Passenger (Plesk) the host decides where we listen; locally stay on loopback.
const hostname = process.env.HOST ?? (process.env.PASSENGER_APP_ENV || process.env.NODE_ENV === 'production' ? '0.0.0.0' : '127.0.0.1');
const server = serve({ fetch: app.fetch, port, hostname }, (i) =>
  console.log(`family-tree server on http://${i.address}:${i.port}`),
);

const stop = () => {
  server.close();
  void pool.end().then(() => process.exit(0));
};
process.on('SIGINT', stop);
process.on('SIGTERM', stop);

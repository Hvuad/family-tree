import 'dotenv/config';
import { serve } from '@hono/node-server';
import { getConnInfo } from '@hono/node-server/conninfo';

import { createApp } from './app.js';
import { createDb } from './db/client.js';

const need = (k: string) => {
  const v = process.env[k];
  if (!v) throw new Error(`${k} is not set (see .env.example)`);
  return v;
};

const secret = need('BETTER_AUTH_SECRET');
if (secret.length < 32 || secret === 'change-me') throw new Error('BETTER_AUTH_SECRET must be at least 32 random characters');

const { db, pool } = createDb(need('DATABASE_URL'));
const { app } = createApp({
  db,
  secret,
  baseURL: need('BETTER_AUTH_URL'),
  clientIp: (c) => getConnInfo(c).remote.address,
  corsOrigins: (process.env.CORS_ORIGINS ?? '').split(',').map((s) => s.trim()).filter(Boolean),
});

const port = Number(process.env.PORT ?? 8787);
const server = serve({ fetch: app.fetch, port, hostname: process.env.HOST ?? '127.0.0.1' }, (i) =>
  console.log(`family-tree server on http://${i.address}:${i.port}`),
);

const stop = () => {
  server.close();
  void pool.end().then(() => process.exit(0));
};
process.on('SIGINT', stop);
process.on('SIGTERM', stop);

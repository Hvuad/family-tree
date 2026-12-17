import 'dotenv/config';

import { runMigrations } from '../src/db/migrate.js';

export default async function setup() {
  const url = process.env.TEST_DATABASE_URL;
  if (!url) throw new Error('TEST_DATABASE_URL is not set (start the db with `pnpm db:up`)');
  await runMigrations(url);
}

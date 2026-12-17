// Entry for the bundled `node migrate.mjs` (deploy/): applies ./drizzle next to it.
import 'dotenv/config';
import { migrate } from 'drizzle-orm/mysql2/migrator';

import { createDb } from './client.js';

const url = process.env.DATABASE_URL;
if (!url) throw new Error('DATABASE_URL is not set');
const { db, pool } = createDb(url);
await migrate(db, { migrationsFolder: new URL('./drizzle', import.meta.url).pathname });
await pool.end();
console.log('migrations applied');

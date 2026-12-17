import { drizzle } from 'drizzle-orm/mysql2';
import mysql from 'mysql2/promise';

import * as schema from './schema.js';

export type DB = ReturnType<typeof createDb>['db'];

export function createDb(url: string) {
  const pool = mysql.createPool({ uri: url, connectionLimit: 10, charset: 'utf8mb4', timezone: 'Z' });
  const db = drizzle({ client: pool, schema, mode: 'default', casing: 'camelCase' });
  return { db, pool };
}

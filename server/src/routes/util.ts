import type { Context, MiddlewareHandler } from 'hono';
import type { z } from 'zod';

import type { AppEnv } from '../env.js';

/** Parses and validates the JSON body; returns a 400 Response on failure. */
export async function parseJson<T extends z.ZodType>(c: Context<AppEnv>, schema: T): Promise<z.infer<T> | Response> {
  let raw: unknown;
  try {
    raw = await c.req.json();
  } catch {
    return c.json({ error: 'invalid_json' }, 400);
  }
  const r = schema.safeParse(raw);
  if (!r.success) {
    return c.json({ error: 'invalid', issues: r.error.issues.slice(0, 20).map((i) => ({ path: i.path.join('.'), message: i.message })) }, 400);
  }
  return r.data;
}

export const requireUser: MiddlewareHandler<AppEnv> = async (c, next) => {
  if (!c.get('user')) return c.json({ error: 'unauthorized' }, 401);
  await next();
};

import { eq } from 'drizzle-orm';
import { Hono } from 'hono';

import type { DB } from '../db/client.js';
import { progress } from '../db/schema.js';
import type { AppEnv } from '../env.js';
import { progressSchema, type ProgressJson } from '../validation.js';
import { parseJson } from './util.js';

const empty: ProgressJson = { points: 0, bestStreak: 0, hainanCorrect: 0, addedPeople: 0, stars: {}, badges: [], cards: [] };

/** Combines two saves without losing anything: highest counters, all badges and cards, best stars. */
export function mergeProgress(a: ProgressJson, b: ProgressJson): ProgressJson {
  const stars = { ...a.stars };
  for (const [k, v] of Object.entries(b.stars)) stars[k] = Math.max(stars[k] ?? 0, v);
  return {
    points: Math.max(a.points, b.points),
    bestStreak: Math.max(a.bestStreak, b.bestStreak),
    hainanCorrect: Math.max(a.hainanCorrect, b.hainanCorrect),
    addedPeople: Math.max(a.addedPeople, b.addedPeople),
    stars,
    badges: [...new Set([...a.badges, ...b.badges])].sort(),
    cards: [...new Set([...a.cards, ...b.cards])].sort(),
  };
}

async function load(db: DB, userId: string): Promise<ProgressJson> {
  const [r] = await db.select().from(progress).where(eq(progress.userId, userId));
  if (!r) return empty;
  const { userId: _u, updatedAt: _t, ...rest } = r;
  return rest;
}

/**
 * GET /api/progress → progress
 * PUT /api/progress progress → merged with the stored copy; returns the merge.
 */
export function progressRoutes(db: DB) {
  return new Hono<AppEnv>()
    .get('/', async (c) => c.json(await load(db, c.get('user').id)))
    .put('/', async (c) => {
      const body = await parseJson(c, progressSchema);
      if (body instanceof Response) return body;
      const userId = c.get('user').id;
      const merged = await db.transaction(async (tx) => {
        const [r] = await tx.select().from(progress).where(eq(progress.userId, userId)).for('update');
        const m = mergeProgress(r ? { ...r } : empty, body);
        await tx
          .insert(progress)
          .values({ userId, ...m })
          .onDuplicateKeyUpdate({ set: m });
        return m;
      });
      return c.json(merged);
    });
}

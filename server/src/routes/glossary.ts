import { asc, eq } from 'drizzle-orm';
import { Hono } from 'hono';

import type { DB } from '../db/client.js';
import { glossaryTerm } from '../db/schema.js';
import type { AppEnv } from '../env.js';
import { glossaryCreateSchema, glossaryUpdateSchema } from '../validation.js';
import { parseJson, requireUser } from './util.js';

type Row = typeof glossaryTerm.$inferSelect;
const toJson = (r: Row) => ({
  key: r.key,
  category: r.category,
  relation: r.relation,
  english: r.english,
  thai: r.thai,
  hanzi: r.hanzi,
  teochew: r.teochew,
  hainan: r.hainan,
  note: r.note,
  createdBy: r.createdBy,
  updatedAt: r.updatedAt.toISOString(),
});

/**
 * Custom kinship terms.
 * GET    /api/glossary         public list
 * GET    /api/glossary/:key    public
 * POST   /api/glossary         signed in; 409 if the key exists
 * PATCH  /api/glossary/:key    signed in; only the creator
 * DELETE /api/glossary/:key    signed in; only the creator
 */
export function glossaryRoutes(db: DB) {
  const find = async (key: string) => (await db.select().from(glossaryTerm).where(eq(glossaryTerm.key, key)))[0];
  return new Hono<AppEnv>()
    .get('/', async (c) => c.json((await db.select().from(glossaryTerm).orderBy(asc(glossaryTerm.key))).map(toJson)))
    .get('/:key', async (c) => {
      const r = await find(c.req.param('key'));
      return r ? c.json(toJson(r)) : c.json({ error: 'not_found' }, 404);
    })
    .post('/', requireUser, async (c) => {
      const body = await parseJson(c, glossaryCreateSchema);
      if (body instanceof Response) return body;
      if (await find(body.key)) return c.json({ error: 'exists' }, 409);
      await db.insert(glossaryTerm).values({ ...body, createdBy: c.get('user').id });
      return c.json(toJson((await find(body.key))!), 201);
    })
    .patch('/:key', requireUser, async (c) => {
      const r = await find(c.req.param('key'));
      if (!r) return c.json({ error: 'not_found' }, 404);
      if (r.createdBy !== c.get('user').id) return c.json({ error: 'forbidden' }, 403);
      const body = await parseJson(c, glossaryUpdateSchema);
      if (body instanceof Response) return body;
      await db.update(glossaryTerm).set(body).where(eq(glossaryTerm.id, r.id));
      return c.json(toJson((await find(r.key))!));
    })
    .delete('/:key', requireUser, async (c) => {
      const r = await find(c.req.param('key'));
      if (!r) return c.json({ error: 'not_found' }, 404);
      if (r.createdBy !== c.get('user').id) return c.json({ error: 'forbidden' }, 403);
      await db.delete(glossaryTerm).where(eq(glossaryTerm.id, r.id));
      return c.body(null, 204);
    });
}

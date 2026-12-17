import { Hono } from 'hono';
import { z } from 'zod';

import type { DB } from '../db/client.js';
import { Families } from '../families.js';
import type { AppEnv } from '../env.js';
import { familyPutSchema } from '../validation.js';
import { parseJson } from './util.js';

const nameSchema = z.object({ name: z.string().trim().min(1).max(120) });
const revertSchema = z.object({ version: z.number().int().min(1), baseVersion: z.number().int().min(0) });
const memberSchema = z.object({ email: z.string().trim().email().max(255), role: z.enum(['editor', 'viewer']).default('editor') });
const roleSchema = z.object({ role: z.enum(['editor', 'viewer']) });

const int = (v: string | undefined) => {
  const n = Number(v);
  return Number.isInteger(n) && n > 0 ? n : null;
};

/**
 * All routes need a signed-in user.
 *
 * GET    /api/families                          families I belong to
 * POST   /api/families {name}                   create (I'm the owner)
 * GET    /api/families/:id                      { id, name, version, role, meId, people[] }
 * PUT    /api/families/:id {baseVersion, meId, people[]}   save (owner/editor); 409 on conflict
 * PATCH  /api/families/:id {name}               rename
 * DELETE /api/families/:id                      owner only
 * GET    /api/families/:id/history?limit&before versions, newest first, with who and what changed
 * GET    /api/families/:id/history/:version     the tree at that version
 * POST   /api/families/:id/revert {version, baseVersion}   restore as a new version
 * GET    /api/families/:id/members
 * POST   /api/families/:id/members {email, role}           owner shares
 * PATCH  /api/families/:id/members/:userId {role}          owner
 * DELETE /api/families/:id/members/:userId                 owner removes, or member leaves
 */
export function familiesRoutes(db: DB) {
  const svc = new Families(db);
  const app = new Hono<AppEnv>();

  app.use('/:id/*', async (c, next) => {
    if (int(c.req.param('id')) == null) return c.json({ error: 'not_found' }, 404);
    await next();
  });
  const fid = (c: { req: { param: (k: 'id') => string } }) => int(c.req.param('id'))!;
  const uid = (c: { get: (k: 'user') => { id: string } }) => c.get('user').id;

  app.get('/', async (c) => c.json(await svc.list(uid(c))));
  app.post('/', async (c) => {
    const b = await parseJson(c, nameSchema);
    if (b instanceof Response) return b;
    return c.json(await svc.create(uid(c), b.name), 201);
  });

  app.get('/:id', async (c) => {
    const id = int(c.req.param('id'));
    if (id == null) return c.json({ error: 'not_found' }, 404);
    return c.json(await svc.get(id, uid(c)));
  });
  app.put('/:id', async (c) => {
    const id = int(c.req.param('id'));
    if (id == null) return c.json({ error: 'not_found' }, 404);
    const b = await parseJson(c, familyPutSchema);
    if (b instanceof Response) return b;
    return c.json(await svc.save(id, uid(c), b));
  });
  app.patch('/:id', async (c) => {
    const id = int(c.req.param('id'));
    if (id == null) return c.json({ error: 'not_found' }, 404);
    const b = await parseJson(c, nameSchema);
    if (b instanceof Response) return b;
    await svc.rename(id, uid(c), b.name);
    return c.json({ ok: true });
  });
  app.delete('/:id', async (c) => {
    const id = int(c.req.param('id'));
    if (id == null) return c.json({ error: 'not_found' }, 404);
    await svc.remove(id, uid(c));
    return c.body(null, 204);
  });

  app.get('/:id/history', async (c) => {
    const limit = Math.min(int(c.req.query('limit')) ?? 50, 200);
    const before = int(c.req.query('before')) ?? undefined;
    return c.json(await svc.history(fid(c), uid(c), { limit, before }));
  });
  app.get('/:id/history/:version', async (c) => {
    const v = int(c.req.param('version'));
    if (v == null) return c.json({ error: 'not_found' }, 404);
    return c.json(await svc.revision(fid(c), uid(c), v));
  });
  app.post('/:id/revert', async (c) => {
    const b = await parseJson(c, revertSchema);
    if (b instanceof Response) return b;
    return c.json(await svc.revert(fid(c), uid(c), b.version, b.baseVersion));
  });

  app.get('/:id/members', async (c) => c.json(await svc.members(fid(c), uid(c))));
  app.post('/:id/members', async (c) => {
    const b = await parseJson(c, memberSchema);
    if (b instanceof Response) return b;
    await svc.addMember(fid(c), uid(c), b.email, b.role);
    return c.json(await svc.members(fid(c), uid(c)), 201);
  });
  app.patch('/:id/members/:userId', async (c) => {
    const b = await parseJson(c, roleSchema);
    if (b instanceof Response) return b;
    await svc.setRole(fid(c), uid(c), c.req.param('userId'), b.role);
    return c.json(await svc.members(fid(c), uid(c)));
  });
  app.delete('/:id/members/:userId', async (c) => {
    await svc.removeMember(fid(c), uid(c), c.req.param('userId'));
    return c.body(null, 204);
  });
  return app;
}

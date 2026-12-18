import { sql } from 'drizzle-orm';
import { describe, expect, it } from 'vitest';

import { diffPeople } from '../src/families.js';
import { call, db, person, signUp, useCleanDb, type Client } from './helpers.js';

useCleanDb();

async function newFamily(u: Client, name = 'ตั้งสกุล') {
  const r = await u.req('POST', '/api/families', { name });
  expect(r.status).toBe(201);
  return r.json.id as number;
}

const tiny = Buffer.from('fake-png-bytes').toString('base64');

describe('families: save and load', () => {
  it('round-trips the same JSON the app sends', async () => {
    const u = await signUp('Ton');
    const id = await newFamily(u);
    const people = [
      person('me', 'ต้น', { fullName: 'ธนากร ตั้งสกุล', birthYear: 1995, fatherId: 'dad', spouseIds: ['wife'], seq: 0 }),
      person('dad', 'พ่อ', { birthYear: 1965, alive: false, seq: 1 }),
      person('wife', 'ฝน', { gender: 'female', spouseIds: ['me'], photo: tiny, seq: 2 }),
    ];
    const put = await u.req('PUT', `/api/families/${id}`, { baseVersion: 0, meId: 'me', people });
    expect(put.status).toBe(200);
    expect(put.json.version).toBe(1);

    const got = await u.req('GET', `/api/families/${id}`);
    expect(got.json).toMatchObject({ id, name: 'ตั้งสกุล', version: 1, role: 'owner', meId: 'me' });
    expect(got.json.people).toEqual(people);
  });

  it('rejects a stale baseVersion with 409 and the latest version', async () => {
    const u = await signUp('Ton');
    const id = await newFamily(u);
    await u.req('PUT', `/api/families/${id}`, { baseVersion: 0, meId: null, people: [person('a', 'A')] });
    const stale = await u.req('PUT', `/api/families/${id}`, { baseVersion: 0, meId: null, people: [person('b', 'B')] });
    expect(stale.status).toBe(409);
    expect(stale.json).toEqual({ error: 'conflict', version: 1 });
  });

  it('validates references, duplicates and sizes', async () => {
    const u = await signUp('Ton');
    const id = await newFamily(u);
    const bad = async (people: unknown[], meId: string | null = null) =>
      (await u.req('PUT', `/api/families/${id}`, { baseVersion: 0, meId, people })).status;
    expect(await bad([person('a', 'A', { fatherId: 'ghost' })])).toBe(400);
    expect(await bad([person('a', 'A', { spouseIds: ['a'] })])).toBe(400);
    expect(await bad([person('a', 'A'), person('a', 'B')])).toBe(400);
    expect(await bad([person('a', 'A')], 'ghost')).toBe(400);
    expect(await bad([person('a', 'A', { gender: 'other' })])).toBe(400);
    expect(await bad([person('a', 'A', { photo: 'not base64!' })])).toBe(400);
  });

  it('an unchanged save does not create a version', async () => {
    const u = await signUp('Ton');
    const id = await newFamily(u);
    const body = { baseVersion: 0, meId: 'a', people: [person('a', 'A')] };
    await u.req('PUT', `/api/families/${id}`, body);
    const again = await u.req('PUT', `/api/families/${id}`, { ...body, baseVersion: 1 });
    expect(again.json).toMatchObject({ version: 1, unchanged: true });
    expect((await u.req('GET', `/api/families/${id}/history`)).json).toHaveLength(1);
  });

  it("other users can't see a family they are not in", async () => {
    const a = await signUp('A');
    const b = await signUp('B');
    const id = await newFamily(a);
    expect((await b.req('GET', `/api/families/${id}`)).status).toBe(404);
    expect((await b.req('PUT', `/api/families/${id}`, { baseVersion: 0, meId: null, people: [] })).status).toBe(404);
    expect((await b.req('GET', `/api/families/${id}/history`)).status).toBe(404);
    expect((await b.req('GET', '/api/families')).json).toEqual([]);
  });
});

describe('history and revert', () => {
  it('records who changed what in every version', async () => {
    const owner = await signUp('Ton');
    const cousin = await signUp('Keng');
    const id = await newFamily(owner);
    await owner.req('POST', `/api/families/${id}/members`, { email: cousin.email, role: 'editor' });

    await owner.req('PUT', `/api/families/${id}`, { baseVersion: 0, meId: 'me', people: [person('me', 'ต้น'), person('dad', 'พ่อ')] });
    await cousin.req('PUT', `/api/families/${id}`, {
      baseVersion: 1,
      meId: 'keng',
      people: [person('me', 'ต้น', { birthYear: 1995 }), person('keng', 'เก่ง', { photo: tiny })],
    });

    const h = await owner.req('GET', `/api/families/${id}/history`);
    expect(h.status).toBe(200);
    expect(h.json.map((r: any) => [r.version, r.by.name, r.action])).toEqual([
      [2, 'Keng', 'save'],
      [1, 'Ton', 'save'],
    ]);
    expect(h.json[0].changes).toEqual({
      added: [{ id: 'keng', name: 'เก่ง' }],
      removed: [{ id: 'dad', name: 'พ่อ' }],
      changed: [{ id: 'me', name: 'ต้น', fields: ['birthYear'] }],
    });
    expect(h.json[1].changes.added).toHaveLength(2);
    expect(h.json[0].peopleCount).toBe(2);

    // Each member keeps their own "me".
    expect((await owner.req('GET', `/api/families/${id}`)).json.meId).toBe('me');
    expect((await cousin.req('GET', `/api/families/${id}`)).json.meId).toBe('keng');
  });

  it('shows an old version and reverts to it as a new version', async () => {
    const u = await signUp('Ton');
    const id = await newFamily(u);
    const v1 = [person('me', 'ต้น', { photo: tiny }), person('dad', 'พ่อ')];
    await u.req('PUT', `/api/families/${id}`, { baseVersion: 0, meId: 'me', people: v1 });
    await u.req('PUT', `/api/families/${id}`, { baseVersion: 1, meId: 'me', people: [person('me', 'ต้นนน')] });

    const old = await u.req('GET', `/api/families/${id}/history/1`);
    expect(old.json.people).toEqual(v1); // photo still there

    const r = await u.req('POST', `/api/families/${id}/revert`, { version: 1, baseVersion: 2 });
    expect(r.status).toBe(200);
    expect(r.json.version).toBe(3);
    expect(r.json.changes).toEqual({
      added: [{ id: 'dad', name: 'พ่อ' }],
      removed: [],
      changed: [{ id: 'me', name: 'ต้น', fields: ['name', 'photo'] }],
    });
    expect((await u.req('GET', `/api/families/${id}`)).json.people).toEqual(v1);

    const h = (await u.req('GET', `/api/families/${id}/history`)).json;
    expect(h[0]).toMatchObject({ version: 3, action: 'revert', revertedFrom: 1 });
    expect(h).toHaveLength(3); // nothing was deleted

    // A revert can be reverted.
    const back = await u.req('POST', `/api/families/${id}/revert`, { version: 2, baseVersion: 3 });
    expect(back.json.version).toBe(4);
    expect((await u.req('GET', `/api/families/${id}`)).json.people.map((p: any) => p.name)).toEqual(['ต้นนน']);
  });

  it('revert checks the version and permissions', async () => {
    const owner = await signUp('Ton');
    const viewer = await signUp('View');
    const id = await newFamily(owner);
    await owner.req('POST', `/api/families/${id}/members`, { email: viewer.email, role: 'viewer' });
    await owner.req('PUT', `/api/families/${id}`, { baseVersion: 0, meId: null, people: [person('a', 'A')] });
    await owner.req('PUT', `/api/families/${id}`, { baseVersion: 1, meId: null, people: [person('a', 'B')] });

    expect((await owner.req('POST', `/api/families/${id}/revert`, { version: 1, baseVersion: 1 })).status).toBe(409);
    expect((await owner.req('POST', `/api/families/${id}/revert`, { version: 9, baseVersion: 2 })).status).toBe(404);
    expect((await viewer.req('POST', `/api/families/${id}/revert`, { version: 1, baseVersion: 2 })).status).toBe(403);
    expect((await viewer.req('PUT', `/api/families/${id}`, { baseVersion: 2, meId: null, people: [] })).status).toBe(403);
    // Viewers can read history.
    expect((await viewer.req('GET', `/api/families/${id}/history`)).json).toHaveLength(2);
  });

  it('pages through history', async () => {
    const u = await signUp('Ton');
    const id = await newFamily(u);
    for (let v = 0; v < 5; v++) {
      await u.req('PUT', `/api/families/${id}`, { baseVersion: v, meId: null, people: [person('a', `A${v}`)] });
    }
    const page1 = (await u.req('GET', `/api/families/${id}/history?limit=2`)).json;
    expect(page1.map((r: any) => r.version)).toEqual([5, 4]);
    const page2 = (await u.req('GET', `/api/families/${id}/history?limit=2&before=4`)).json;
    expect(page2.map((r: any) => r.version)).toEqual([3, 2]);
  });

  it('diffPeople ignores spouse order', () => {
    const p = (spouseIds: string[]) => ({ ...person('a', 'A', { spouseIds }), photoHash: null }) as any;
    expect(diffPeople([p(['x', 'y'])], [p(['y', 'x'])])).toEqual({ added: [], removed: [], changed: [] });
  });
});

describe('members', () => {
  it('owner shares, changes roles and removes; members can leave', async () => {
    const owner = await signUp('Ton');
    const b = await signUp('B');
    const c = await signUp('C');
    const id = await newFamily(owner);

    expect((await owner.req('POST', `/api/families/${id}/members`, { email: 'nobody@example.com' })).status).toBe(404);
    const added = await owner.req('POST', `/api/families/${id}/members`, { email: 'B@example.com', role: 'viewer' });
    expect(added.status).toBe(201);
    expect(added.json.map((m: any) => [m.name, m.role])).toEqual([
      ['Ton', 'owner'],
      ['B', 'viewer'],
    ]);
    expect((await owner.req('POST', `/api/families/${id}/members`, { email: b.email })).status).toBe(409);
    expect((await b.req('POST', `/api/families/${id}/members`, { email: c.email })).status).toBe(403);

    expect((await b.req('GET', '/api/families')).json).toMatchObject([{ id, role: 'viewer', ownerName: 'Ton' }]);
    await owner.req('PATCH', `/api/families/${id}/members/${b.id}`, { role: 'editor' });
    expect((await b.req('GET', `/api/families/${id}`)).json.role).toBe('editor');
    expect((await owner.req('PATCH', `/api/families/${id}/members/${owner.id}`, { role: 'viewer' })).status).toBe(400);

    expect((await b.req('DELETE', `/api/families/${id}/members/${b.id}`)).status).toBe(204);
    expect((await b.req('GET', `/api/families/${id}`)).status).toBe(404);
    expect((await owner.req('DELETE', `/api/families/${id}/members/${owner.id}`)).status).toBe(400);
  });

  it('only the owner can delete the family', async () => {
    const owner = await signUp('Ton');
    const b = await signUp('B');
    const id = await newFamily(owner);
    await owner.req('POST', `/api/families/${id}/members`, { email: b.email, role: 'editor' });
    expect((await b.req('DELETE', `/api/families/${id}`)).status).toBe(403);
    expect((await owner.req('DELETE', `/api/families/${id}`)).status).toBe(204);
    expect((await b.req('GET', '/api/families')).json).toEqual([]);
  });
});

describe('invite links', () => {
  async function familyWithMali(owner: Client) {
    const id = await newFamily(owner);
    const r = await owner.req('PUT', `/api/families/${id}`, {
      baseVersion: 0,
      meId: 'ton',
      people: [person('ton', 'Ton'), person('mali', 'มะลิ')],
    });
    expect(r.status).toBe(200);
    return id;
  }

  it('the owner links a person; whoever opens it joins as that person, once', async () => {
    const owner = await signUp('Ton');
    const mali = await signUp('Mali');
    const other = await signUp('Other');
    const id = await familyWithMali(owner);

    expect((await owner.req('POST', `/api/families/${id}/invites`, { personId: 'nobody' })).status).toBe(404);
    const made = await owner.req('POST', `/api/families/${id}/invites`, { personId: 'mali', role: 'editor' });
    expect(made.status).toBe(201);
    const token = made.json.token as string;
    expect(token.length).toBeGreaterThan(30);

    // Anyone with the link can see what it is for, before signing in.
    const preview = await call('GET', `/api/invites/${token}`);
    expect(preview.json).toEqual({ familyName: 'ตั้งสกุล', personName: 'มะลิ', invitedBy: 'Ton', role: 'editor', status: 'ok' });
    expect((await call('GET', '/api/invites/not-a-token')).status).toBe(404);

    // Accepting needs an account.
    expect((await call('POST', `/api/invites/${token}/accept`)).status).toBe(401);
    // The owner can't accept their own link (it would change their "me").
    expect((await owner.req('POST', `/api/invites/${token}/accept`)).status).toBe(409);

    const joined = await mali.req('POST', `/api/invites/${token}/accept`);
    expect(joined.status).toBe(200);
    expect(joined.json).toMatchObject({ id, role: 'editor', meId: 'mali' });
    const seen = await mali.req('GET', `/api/families/${id}`);
    expect(seen.json).toMatchObject({ role: 'editor', meId: 'mali' });
    // The owner's own "me" is unchanged.
    expect((await owner.req('GET', `/api/families/${id}`)).json.meId).toBe('ton');

    // Opening it again is harmless for Mali; nobody else can use it.
    expect((await mali.req('POST', `/api/invites/${token}/accept`)).status).toBe(200);
    expect((await other.req('POST', `/api/invites/${token}/accept`)).status).toBe(410);
    expect((await call('GET', `/api/invites/${token}`)).json.status).toBe('used');
  });

  it('only the owner makes links; viewers join as viewers; a member only gets a new "me"', async () => {
    const owner = await signUp('Ton');
    const b = await signUp('B');
    const id = await familyWithMali(owner);
    await owner.req('POST', `/api/families/${id}/members`, { email: b.email, role: 'editor' });
    expect((await b.req('POST', `/api/families/${id}/invites`, { personId: 'mali' })).status).toBe(403);

    const t = (await owner.req('POST', `/api/families/${id}/invites`, { personId: 'mali', role: 'viewer' })).json.token;
    const r = await b.req('POST', `/api/invites/${t}/accept`);
    expect(r.json).toMatchObject({ role: 'editor', meId: 'mali' }); // keeps the role B had

    const c = await signUp('C');
    const t2 = (await owner.req('POST', `/api/families/${id}/invites`, { personId: 'ton', role: 'viewer' })).json.token;
    expect((await c.req('POST', `/api/invites/${t2}/accept`)).json).toMatchObject({ role: 'viewer', meId: 'ton' });
  });

  it('signing up through a link joins on the first sign-in, from any device', async () => {
    const owner = await signUp('Ton');
    const id = await familyWithMali(owner);
    const token = (await owner.req('POST', `/api/families/${id}/invites`, { personId: 'mali', role: 'editor' })).json.token;
    const expired = (await owner.req('POST', `/api/families/${id}/invites`, { personId: 'ton', role: 'viewer' })).json.token;
    await db.execute(sql`UPDATE family_invite SET expiresAt = NOW(3) - INTERVAL 1 MINUTE WHERE role = 'viewer'`);

    // The sign-up carries the link; a bad token doesn't stop the sign-up.
    const up = await call('POST', '/api/auth/sign-up/email', { name: 'Mali', email: 'mali@example.com', password: 'password123', invite: token });
    expect(up.status).toBe(200);
    expect((await call('POST', '/api/auth/sign-up/email', { name: 'X', email: 'x@example.com', password: 'password123', invite: 'nope' })).status).toBe(200);
    await call('POST', '/api/auth/sign-up/email', { name: 'Y', email: 'y@example.com', password: 'password123', invite: expired });

    // Signs in later (another browser, the app): nothing remembered on the device.
    const signIn = await call('POST', '/api/auth/sign-in/email', { email: 'mali@example.com', password: 'password123' });
    const mali = signIn.headers.get('set-auth-token')!;
    expect((await call('POST', '/api/invites/claim')).status).toBe(401);
    const claimed = await call('POST', '/api/invites/claim', undefined, mali);
    expect(claimed.json.joined).toMatchObject({ id, role: 'editor', meId: 'mali' });
    expect((await call('GET', '/api/families', undefined, mali)).json).toEqual([expect.objectContaining({ id, role: 'editor' })]);
    expect((await call('GET', `/api/invites/${token}`)).json.status).toBe('used');

    // Only once, and only for that account.
    expect((await call('POST', '/api/invites/claim', undefined, mali)).json.joined).toBeNull();
    const other = await signUp('Other');
    expect((await other.req('POST', '/api/invites/claim')).json.joined).toBeNull();
    const y = (await call('POST', '/api/auth/sign-in/email', { email: 'y@example.com', password: 'password123' })).headers.get('set-auth-token')!;
    expect((await call('POST', '/api/invites/claim', undefined, y)).json.joined, 'expired links are not joined').toBeNull();
  });

  it('links expire after a week', async () => {
    const owner = await signUp('Ton');
    const b = await signUp('B');
    const id = await familyWithMali(owner);
    const t = (await owner.req('POST', `/api/families/${id}/invites`, { personId: 'mali' })).json.token;
    await db.execute(sql`UPDATE family_invite SET expiresAt = NOW(3) - INTERVAL 1 MINUTE`);
    expect((await call('GET', `/api/invites/${t}`)).json.status).toBe('expired');
    expect((await b.req('POST', `/api/invites/${t}/accept`)).status).toBe(410);
  });
});

import { describe, expect, it } from 'vitest';

import { mergeProgress } from '../src/routes/progress.js';
import { call, signUp, useCleanDb } from './helpers.js';

useCleanDb();

describe('progress', () => {
  it('merges saves from two devices without losing anything', async () => {
    const u = await signUp('Ton');
    expect((await u.req('GET', '/api/progress')).json.points).toBe(0);
    await u.req('PUT', '/api/progress', { points: 120, bestStreak: 5, stars: { '0': 3, '1': 1 }, badges: ['firstPerson'], cards: ['F'] });
    const merged = await u.req('PUT', '/api/progress', { points: 80, bestStreak: 9, stars: { '1': 2, '2': 1 }, badges: ['streak5'], cards: ['M'] });
    expect(merged.json).toEqual({
      points: 120,
      bestStreak: 9,
      hainanCorrect: 0,
      addedPeople: 0,
      stars: { '0': 3, '1': 2, '2': 1 },
      badges: ['firstPerson', 'streak5'],
      cards: ['F', 'M'],
    });
    expect((await u.req('GET', '/api/progress')).json).toEqual(merged.json);
  });

  it('validates stars', async () => {
    const u = await signUp('Ton');
    expect((await u.req('PUT', '/api/progress', { stars: { '0': 9 } })).status).toBe(400);
    expect(mergeProgress({ points: 1, bestStreak: 0, hainanCorrect: 0, addedPeople: 0, stars: {}, badges: [], cards: [] }, { points: 0, bestStreak: 0, hainanCorrect: 2, addedPeople: 0, stars: {}, badges: [], cards: [] })).toMatchObject({ points: 1, hainanCorrect: 2 });
  });
});

describe('glossary', () => {
  const term = { key: 'custom.F.F.yB.W', category: 'paternal', relation: 'ภรรยาของน้องชายปู่', thai: 'ย่าน้อย', hanzi: '叔婆', teochew: 'เจ็กผ่อ' };

  it('public read, signed-in create, creator-only update and delete', async () => {
    expect((await call('POST', '/api/glossary', term)).status).toBe(401);
    const a = await signUp('A');
    const b = await signUp('B');
    const created = await a.req('POST', '/api/glossary', term);
    expect(created.status).toBe(201);
    expect(created.json).toMatchObject({ ...term, hainan: '', english: '', createdBy: a.id });
    expect((await a.req('POST', '/api/glossary', term)).status).toBe(409);

    expect((await call('GET', '/api/glossary')).json).toHaveLength(1);
    expect((await call('GET', `/api/glossary/${term.key}`)).json.thai).toBe('ย่าน้อย');

    expect((await b.req('PATCH', `/api/glossary/${term.key}`, { hainan: 'จิบผ่อ' })).status).toBe(403);
    const upd = await a.req('PATCH', `/api/glossary/${term.key}`, { hainan: 'จิบผ่อ' });
    expect(upd.json.hainan).toBe('จิบผ่อ');
    expect((await a.req('PATCH', `/api/glossary/${term.key}`, {})).status).toBe(400);

    expect((await b.req('DELETE', `/api/glossary/${term.key}`)).status).toBe(403);
    expect((await a.req('DELETE', `/api/glossary/${term.key}`)).status).toBe(204);
    expect((await call('GET', `/api/glossary/${term.key}`)).status).toBe(404);
  });

  it('validates keys and required fields', async () => {
    const a = await signUp('A');
    expect((await a.req('POST', '/api/glossary', { ...term, key: 'bad key!' })).status).toBe(400);
    expect((await a.req('POST', '/api/glossary', { ...term, thai: '' })).status).toBe(400);
    expect((await a.req('POST', '/api/glossary', 'nope')).status).toBe(400);
  });
});

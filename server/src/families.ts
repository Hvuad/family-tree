import { createHash, randomBytes } from 'node:crypto';

import { and, desc, eq, gt, inArray, isNull, lt, sql } from 'drizzle-orm';

import type { DB } from './db/client.js';
import {
  family,
  familyInvite,
  familyMember,
  familyPhoto,
  familyRevision,
  person,
  user,
  type RevisionChanges,
  type SnapshotPerson,
} from './db/schema.js';
import type { PersonJson } from './validation.js';

export type Role = 'owner' | 'editor' | 'viewer';

/** Invite links work for a week. */
const INVITE_DAYS = 7;
const hashToken = (t: string) => createHash('sha256').update(t).digest('hex');
type Tx = Parameters<Parameters<DB['transaction']>[0]>[0];

export class HttpError extends Error {
  constructor(
    readonly status: 400 | 403 | 404 | 409 | 410,
    readonly code: string,
    readonly extra: Record<string, unknown> = {},
  ) {
    super(code);
  }
}

const sha256 = (b: Buffer) => createHash('sha256').update(b).digest('hex');
const displayName = (p: { name: string; fullName: string }) => (p.name.trim() ? p.name : p.fullName);

/** Fields compared between versions (seq is only creation order). */
const FIELDS = ['name', 'fullName', 'gender', 'birthYear', 'alive', 'fatherId', 'motherId', 'spouseIds', 'photoHash'] as const;

export function diffPeople(before: SnapshotPerson[], after: SnapshotPerson[]): RevisionChanges {
  const old = new Map(before.map((p) => [p.id, p]));
  const now = new Map(after.map((p) => [p.id, p]));
  const changes: RevisionChanges = { added: [], removed: [], changed: [] };
  for (const p of after) {
    const o = old.get(p.id);
    if (!o) {
      changes.added.push({ id: p.id, name: displayName(p) });
      continue;
    }
    const fields = FIELDS.filter((f) =>
      f === 'spouseIds' ? [...o.spouseIds].sort().join() !== [...p.spouseIds].sort().join() : o[f] !== p[f],
    ).map((f) => (f === 'photoHash' ? 'photo' : f));
    if (fields.length) changes.changed.push({ id: p.id, name: displayName(p), fields });
  }
  for (const o of before) if (!now.has(o.id)) changes.removed.push({ id: o.id, name: displayName(o) });
  return changes;
}

const isEmpty = (c: RevisionChanges) => !c.added.length && !c.removed.length && !c.changed.length;

function rowToSnapshot(r: typeof person.$inferSelect): SnapshotPerson {
  const { familyId: _f, ...p } = r;
  return p;
}

export class Families {
  constructor(private readonly db: DB) {}

  /** The caller's role in a family; throws 404 when they are not a member. */
  async role(familyId: number, userId: string, tx: DB | Tx = this.db): Promise<Role> {
    const [m] = await tx
      .select({ role: familyMember.role })
      .from(familyMember)
      .where(and(eq(familyMember.familyId, familyId), eq(familyMember.userId, userId)));
    if (!m) throw new HttpError(404, 'not_found');
    return m.role;
  }

  private async need(familyId: number, userId: string, roles: Role[], tx: DB | Tx = this.db) {
    const r = await this.role(familyId, userId, tx);
    if (!roles.includes(r)) throw new HttpError(403, 'forbidden', { role: r });
    return r;
  }

  async list(userId: string) {
    return this.db
      .select({
        id: family.id,
        name: family.name,
        version: family.version,
        role: familyMember.role,
        ownerName: user.name,
        updatedAt: family.updatedAt,
      })
      .from(familyMember)
      .innerJoin(family, eq(family.id, familyMember.familyId))
      .innerJoin(user, eq(user.id, family.ownerId))
      .where(eq(familyMember.userId, userId))
      .orderBy(family.id);
  }

  async create(userId: string, name: string) {
    return this.db.transaction(async (tx) => {
      const [r] = await tx.insert(family).values({ ownerId: userId, name }).$returningId();
      await tx.insert(familyMember).values({ familyId: r!.id, userId, role: 'owner' });
      return { id: r!.id, name, version: 0, role: 'owner' as Role };
    });
  }

  private async photos(familyId: number, hashes: (string | null)[], tx: DB | Tx = this.db) {
    const want = [...new Set(hashes.filter((h): h is string => !!h))];
    if (!want.length) return new Map<string, string>();
    const rows = await tx
      .select({ hash: familyPhoto.hash, data: familyPhoto.data })
      .from(familyPhoto)
      .where(and(eq(familyPhoto.familyId, familyId), inArray(familyPhoto.hash, want)));
    return new Map(rows.map((r) => [r.hash, Buffer.from(r.data).toString('base64')]));
  }

  private async toJson(familyId: number, people: SnapshotPerson[], tx: DB | Tx = this.db): Promise<PersonJson[]> {
    const photos = await this.photos(familyId, people.map((p) => p.photoHash), tx);
    return people.map(({ photoHash, ...p }) => ({ ...p, photo: photoHash ? (photos.get(photoHash) ?? null) : null }));
  }

  async get(familyId: number, userId: string) {
    const role = await this.role(familyId, userId);
    const [f] = await this.db.select().from(family).where(eq(family.id, familyId));
    const [m] = await this.db
      .select({ meId: familyMember.meId })
      .from(familyMember)
      .where(and(eq(familyMember.familyId, familyId), eq(familyMember.userId, userId)));
    const rows = await this.db.select().from(person).where(eq(person.familyId, familyId)).orderBy(person.seq);
    const people = await this.toJson(familyId, rows.map(rowToSnapshot));
    const meId = m?.meId && people.some((p) => p.id === m.meId) ? m.meId : null;
    return { id: f!.id, name: f!.name, version: f!.version, role, meId, people, updatedAt: f!.updatedAt.toISOString() };
  }

  /**
   * Replaces the people with [snapshot] as a new version and records a revision.
   * Must run inside a transaction that holds the family row lock.
   */
  private async write(
    tx: Tx,
    familyId: number,
    userId: string,
    current: number,
    snapshot: SnapshotPerson[],
    action: 'save' | 'revert',
    revertedFrom: number | null,
  ) {
    const before = (await tx.select().from(person).where(eq(person.familyId, familyId))).map(rowToSnapshot);
    const changes = diffPeople(before, snapshot);
    if (isEmpty(changes)) return { version: current, changes, unchanged: true };

    const version = current + 1;
    await tx.delete(person).where(eq(person.familyId, familyId));
    for (let i = 0; i < snapshot.length; i += 100) {
      await tx.insert(person).values(snapshot.slice(i, i + 100).map((p) => ({ ...p, familyId })));
    }
    await tx.update(family).set({ version }).where(eq(family.id, familyId));
    await tx.insert(familyRevision).values({
      familyId,
      version,
      userId,
      action,
      revertedFrom,
      changes,
      peopleCount: snapshot.length,
      snapshot,
    });
    return { version, changes, unchanged: false };
  }

  private async lock(tx: Tx, familyId: number, baseVersion: number) {
    const [f] = await tx.select({ version: family.version }).from(family).where(eq(family.id, familyId)).for('update');
    if (!f) throw new HttpError(404, 'not_found');
    if (f.version !== baseVersion) throw new HttpError(409, 'conflict', { version: f.version });
    return f.version;
  }

  /** Saves the whole tree. 409 when [baseVersion] is not the latest. */
  async save(familyId: number, userId: string, body: { baseVersion: number; meId: string | null; people: PersonJson[] }) {
    await this.need(familyId, userId, ['owner', 'editor']);
    const result = await this.db.transaction(async (tx) => {
      const current = await this.lock(tx, familyId, body.baseVersion);
      const snapshot: SnapshotPerson[] = [];
      for (const { photo, ...p } of body.people) {
        let photoHash: string | null = null;
        if (photo) {
          const bytes = Buffer.from(photo, 'base64');
          photoHash = sha256(bytes);
          await tx.insert(familyPhoto).values({ familyId, hash: photoHash, data: bytes }).onDuplicateKeyUpdate({ set: { hash: sql`hash` } });
        }
        snapshot.push({ ...p, photoHash });
      }
      return this.write(tx, familyId, userId, current, snapshot, 'save', null);
    });
    await this.setMe(familyId, userId, body.meId);
    return result;
  }

  /** "Me" is per member: each person sharing the tree sees it from their own place. */
  async setMe(familyId: number, userId: string, meId: string | null) {
    await this.db
      .update(familyMember)
      .set({ meId })
      .where(and(eq(familyMember.familyId, familyId), eq(familyMember.userId, userId)));
  }

  /** Newest first. [before] pages back from a version. */
  async history(familyId: number, userId: string, opts: { limit: number; before?: number }) {
    await this.role(familyId, userId);
    const rows = await this.db
      .select({
        version: familyRevision.version,
        action: familyRevision.action,
        revertedFrom: familyRevision.revertedFrom,
        changes: familyRevision.changes,
        peopleCount: familyRevision.peopleCount,
        createdAt: familyRevision.createdAt,
        userId: familyRevision.userId,
        userName: user.name,
        userEmail: user.email,
      })
      .from(familyRevision)
      .leftJoin(user, eq(user.id, familyRevision.userId))
      .where(
        and(eq(familyRevision.familyId, familyId), opts.before != null ? lt(familyRevision.version, opts.before) : undefined),
      )
      .orderBy(desc(familyRevision.version))
      .limit(opts.limit);
    return rows.map(({ userId: id, userName, userEmail, createdAt, ...r }) => ({
      ...r,
      createdAt: createdAt.toISOString(),
      by: id ? { id, name: userName, email: userEmail } : null,
    }));
  }

  /** The whole tree as it was at [version] (photos included). */
  async revision(familyId: number, userId: string, version: number) {
    await this.role(familyId, userId);
    const [r] = await this.db
      .select()
      .from(familyRevision)
      .where(and(eq(familyRevision.familyId, familyId), eq(familyRevision.version, version)));
    if (!r) throw new HttpError(404, 'not_found');
    return { version: r.version, createdAt: r.createdAt.toISOString(), people: await this.toJson(familyId, r.snapshot) };
  }

  /**
   * Restores [version] as a new version. Nothing is deleted, so a revert can
   * itself be reverted.
   */
  async revert(familyId: number, userId: string, version: number, baseVersion: number) {
    await this.need(familyId, userId, ['owner', 'editor']);
    return this.db.transaction(async (tx) => {
      const current = await this.lock(tx, familyId, baseVersion);
      const [r] = await tx
        .select({ snapshot: familyRevision.snapshot })
        .from(familyRevision)
        .where(and(eq(familyRevision.familyId, familyId), eq(familyRevision.version, version)));
      if (!r) throw new HttpError(404, 'not_found');
      return this.write(tx, familyId, userId, current, r.snapshot, 'revert', version);
    });
  }

  async rename(familyId: number, userId: string, name: string) {
    await this.need(familyId, userId, ['owner', 'editor']);
    await this.db.update(family).set({ name }).where(eq(family.id, familyId));
  }

  async remove(familyId: number, userId: string) {
    await this.need(familyId, userId, ['owner']);
    await this.db.delete(family).where(eq(family.id, familyId));
  }

  // ---------------------------------------------------------------- members

  async members(familyId: number, userId: string) {
    await this.role(familyId, userId);
    return this.db
      .select({ userId: familyMember.userId, name: user.name, email: user.email, role: familyMember.role })
      .from(familyMember)
      .innerJoin(user, eq(user.id, familyMember.userId))
      .where(eq(familyMember.familyId, familyId))
      .orderBy(familyMember.createdAt);
  }

  /** Owner shares the family with an existing account. */
  async addMember(familyId: number, userId: string, email: string, role: 'editor' | 'viewer') {
    await this.need(familyId, userId, ['owner']);
    const [u] = await this.db.select({ id: user.id }).from(user).where(eq(user.email, email.toLowerCase()));
    if (!u) throw new HttpError(404, 'user_not_found');
    const existing = await this.db
      .select()
      .from(familyMember)
      .where(and(eq(familyMember.familyId, familyId), eq(familyMember.userId, u.id)));
    if (existing.length) throw new HttpError(409, 'already_member');
    await this.db.insert(familyMember).values({ familyId, userId: u.id, role });
  }

  async setRole(familyId: number, userId: string, memberId: string, role: 'editor' | 'viewer') {
    await this.need(familyId, userId, ['owner']);
    if ((await this.role(familyId, memberId)) === 'owner') throw new HttpError(400, 'cannot_change_owner');
    await this.db
      .update(familyMember)
      .set({ role })
      .where(and(eq(familyMember.familyId, familyId), eq(familyMember.userId, memberId)));
  }

  // ---------------------------------------------------------------- invites

  /** Owner makes a one-time link for [personId]: whoever opens it joins as that person. */
  async createInvite(familyId: number, userId: string, personId: string, role: 'editor' | 'viewer') {
    await this.need(familyId, userId, ['owner']);
    const [p] = await this.db
      .select({ id: person.id })
      .from(person)
      .where(and(eq(person.familyId, familyId), eq(person.id, personId)));
    if (!p) throw new HttpError(404, 'person_not_found');
    const token = randomBytes(32).toString('base64url');
    const expiresAt = new Date(Date.now() + INVITE_DAYS * 86_400_000);
    await this.db.insert(familyInvite).values({ tokenHash: hashToken(token), familyId, personId, role, createdBy: userId, expiresAt });
    return { token, expiresAt: expiresAt.toISOString() };
  }

  /** What a link is for, before signing in: who invites whom to which family. */
  async invite(token: string) {
    const [r] = await this.db
      .select({
        familyName: family.name,
        personId: familyInvite.personId,
        role: familyInvite.role,
        invitedBy: user.name,
        expiresAt: familyInvite.expiresAt,
        usedAt: familyInvite.usedAt,
      })
      .from(familyInvite)
      .innerJoin(family, eq(family.id, familyInvite.familyId))
      .innerJoin(user, eq(user.id, familyInvite.createdBy))
      .where(eq(familyInvite.tokenHash, hashToken(token)));
    if (!r) throw new HttpError(404, 'invite_not_found');
    const [p] = await this.db
      .select({ name: person.name, fullName: person.fullName })
      .from(person)
      .innerJoin(familyInvite, eq(familyInvite.familyId, person.familyId))
      .where(and(eq(familyInvite.tokenHash, hashToken(token)), eq(person.id, r.personId)));
    const status = r.usedAt ? 'used' : r.expiresAt.getTime() < Date.now() ? 'expired' : 'ok';
    return { familyName: r.familyName, personName: p?.name || p?.fullName || '', invitedBy: r.invitedBy, role: r.role, status };
  }

  /**
   * Joins the family as the invited person. Already a member: only "me"
   * changes. The same user opening the link again is fine; anyone else
   * gets 410 once it was used.
   */
  async acceptInvite(token: string, userId: string) {
    return this.acceptByHash(hashToken(token), userId);
  }

  /**
   * Someone signed up through an invite link: remember it on the account, so
   * the first sign-in joins the family wherever it happens (another browser,
   * the phone app). A link already used or expired is ignored.
   */
  async reserveInvite(token: string, userId: string) {
    await this.db
      .update(familyInvite)
      .set({ reservedFor: userId })
      .where(and(eq(familyInvite.tokenHash, hashToken(token)), isNull(familyInvite.usedAt), gt(familyInvite.expiresAt, new Date())));
  }

  /**
   * Joins every family whose invite was reserved for this user at sign-up.
   * Returns the last family joined, or null when there was none.
   */
  async claimInvites(userId: string) {
    const rows = await this.db
      .select({ tokenHash: familyInvite.tokenHash })
      .from(familyInvite)
      .where(and(eq(familyInvite.reservedFor, userId), isNull(familyInvite.usedAt), gt(familyInvite.expiresAt, new Date())))
      .orderBy(familyInvite.createdAt);
    let joined: Awaited<ReturnType<Families['acceptByHash']>> | null = null;
    for (const r of rows) {
      try {
        joined = await this.acceptByHash(r.tokenHash, userId);
      } catch (e) {
        if (!(e instanceof HttpError)) throw e; // e.g. own family: skip it
      }
    }
    return joined;
  }

  private async acceptByHash(tokenHash: string, userId: string) {
    return this.db.transaction(async (tx) => {
      const [inv] = await tx.select().from(familyInvite).where(eq(familyInvite.tokenHash, tokenHash)).for('update');
      if (!inv) throw new HttpError(404, 'invite_not_found');
      if (inv.usedBy && inv.usedBy !== userId) throw new HttpError(410, 'invite_used');
      if (!inv.usedAt && inv.expiresAt.getTime() < Date.now()) throw new HttpError(410, 'invite_expired');
      const [m] = await tx
        .select({ role: familyMember.role })
        .from(familyMember)
        .where(and(eq(familyMember.familyId, inv.familyId), eq(familyMember.userId, userId)));
      if (m?.role === 'owner') throw new HttpError(409, 'own_family');
      if (m) {
        await tx
          .update(familyMember)
          .set({ meId: inv.personId })
          .where(and(eq(familyMember.familyId, inv.familyId), eq(familyMember.userId, userId)));
      } else {
        await tx.insert(familyMember).values({ familyId: inv.familyId, userId, role: inv.role, meId: inv.personId });
      }
      if (!inv.usedAt) {
        await tx.update(familyInvite).set({ usedBy: userId, usedAt: new Date() }).where(eq(familyInvite.tokenHash, inv.tokenHash));
      }
      const [f] = await tx.select({ id: family.id, name: family.name, version: family.version }).from(family).where(eq(family.id, inv.familyId));
      return { id: f!.id, name: f!.name, version: f!.version, role: (m?.role ?? inv.role) as Role, meId: inv.personId };
    });
  }

  /** The owner removes someone, or a member leaves. The owner can't leave. */
  async removeMember(familyId: number, userId: string, memberId: string) {
    const role = await this.role(familyId, userId);
    if (memberId !== userId && role !== 'owner') throw new HttpError(403, 'forbidden');
    if ((await this.role(familyId, memberId)) === 'owner') throw new HttpError(400, 'owner_cannot_leave');
    await this.db
      .delete(familyMember)
      .where(and(eq(familyMember.familyId, familyId), eq(familyMember.userId, memberId)));
  }
}

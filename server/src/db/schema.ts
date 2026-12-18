import { sql } from 'drizzle-orm';
import {
  boolean,
  customType,
  index,
  int,
  json,
  mysqlEnum,
  mysqlTable,
  primaryKey,
  smallint,
  text,
  timestamp,
  uniqueIndex,
  varchar,
} from 'drizzle-orm/mysql-core';

const now = () => timestamp({ fsp: 3 }).notNull().default(sql`CURRENT_TIMESTAMP(3)`);
const updated = () =>
  timestamp({ fsp: 3 })
    .notNull()
    .default(sql`CURRENT_TIMESTAMP(3)`)
    .$onUpdate(() => new Date());

/** MEDIUMBLOB (up to 16 MB) holding a photo's bytes. */
const mediumBlob = customType<{ data: Buffer; driverData: Buffer }>({
  dataType: () => 'mediumblob',
});

// ---------------------------------------------------------------- Better Auth
// Table and column names follow Better Auth's core schema (camelCase fields).

export const user = mysqlTable('user', {
  id: varchar({ length: 36 }).primaryKey(),
  name: varchar({ length: 255 }).notNull(),
  email: varchar({ length: 255 }).notNull().unique(),
  emailVerified: boolean().notNull().default(false),
  image: text(),
  createdAt: now(),
  updatedAt: updated(),
});

export const session = mysqlTable(
  'session',
  {
    id: varchar({ length: 36 }).primaryKey(),
    expiresAt: timestamp({ fsp: 3 }).notNull(),
    token: varchar({ length: 255 }).notNull().unique(),
    createdAt: now(),
    updatedAt: updated(),
    ipAddress: text(),
    userAgent: text(),
    userId: varchar({ length: 36 })
      .notNull()
      .references(() => user.id, { onDelete: 'cascade' }),
  },
  (t) => [index('session_user_idx').on(t.userId)],
);

export const account = mysqlTable(
  'account',
  {
    id: varchar({ length: 36 }).primaryKey(),
    accountId: text().notNull(),
    providerId: text().notNull(),
    userId: varchar({ length: 36 })
      .notNull()
      .references(() => user.id, { onDelete: 'cascade' }),
    accessToken: text(),
    refreshToken: text(),
    idToken: text(),
    accessTokenExpiresAt: timestamp({ fsp: 3 }),
    refreshTokenExpiresAt: timestamp({ fsp: 3 }),
    scope: text(),
    password: text(),
    createdAt: now(),
    updatedAt: updated(),
  },
  (t) => [index('account_user_idx').on(t.userId)],
);

export const verification = mysqlTable(
  'verification',
  {
    id: varchar({ length: 36 }).primaryKey(),
    identifier: varchar({ length: 255 }).notNull(),
    value: text().notNull(),
    expiresAt: timestamp({ fsp: 3 }).notNull(),
    createdAt: now(),
    updatedAt: updated(),
  },
  (t) => [index('verification_identifier_idx').on(t.identifier)],
);

// ---------------------------------------------------------------- app data

/** A family tree. Several users can share one (see [familyMember]). */
export const family = mysqlTable('family', {
  id: int().autoincrement().primaryKey(),
  name: varchar({ length: 120 }).notNull().default(''),
  ownerId: varchar({ length: 36 })
    .notNull()
    .references(() => user.id, { onDelete: 'cascade' }),
  /** Goes up on every save; the client sends the version it edited (conflict check). */
  version: int().notNull().default(0),
  createdAt: now(),
  updatedAt: updated(),
});

/** Who can see or edit a family, and who "me" is for that user. */
export const familyMember = mysqlTable(
  'family_member',
  {
    familyId: int()
      .notNull()
      .references(() => family.id, { onDelete: 'cascade' }),
    userId: varchar({ length: 36 })
      .notNull()
      .references(() => user.id, { onDelete: 'cascade' }),
    role: mysqlEnum(['owner', 'editor', 'viewer']).notNull(),
    meId: varchar({ length: 64 }),
    createdAt: now(),
  },
  (t) => [primaryKey({ columns: [t.familyId, t.userId] }), index('family_member_user_idx').on(t.userId)],
);

/**
 * A link that adds whoever opens it to a family as one person in the tree
 * ("this is you"). Only the SHA-256 of the token is stored. Works once,
 * for a week.
 */
export const familyInvite = mysqlTable(
  'family_invite',
  {
    tokenHash: varchar({ length: 64 }).primaryKey(),
    familyId: int()
      .notNull()
      .references(() => family.id, { onDelete: 'cascade' }),
    personId: varchar({ length: 64 }).notNull(),
    role: mysqlEnum(['editor', 'viewer']).notNull(),
    createdBy: varchar({ length: 36 })
      .notNull()
      .references(() => user.id, { onDelete: 'cascade' }),
    expiresAt: timestamp({ fsp: 3 }).notNull(),
    usedBy: varchar({ length: 36 }).references(() => user.id, { onDelete: 'set null' }),
    usedAt: timestamp({ fsp: 3 }),
    /** Signed up through this link but not signed in yet: joins on first sign-in. */
    reservedFor: varchar({ length: 36 }).references(() => user.id, { onDelete: 'set null' }),
    createdAt: now(),
  },
  (t) => [index('family_invite_family_idx').on(t.familyId)],
);

/** A person in the current version of a family. Ids come from the app. */
export const person = mysqlTable(
  'person',
  {
    familyId: int()
      .notNull()
      .references(() => family.id, { onDelete: 'cascade' }),
    id: varchar({ length: 64 }).notNull(),
    name: varchar({ length: 120 }).notNull().default(''),
    fullName: varchar({ length: 255 }).notNull().default(''),
    gender: mysqlEnum(['male', 'female']).notNull(),
    birthYear: smallint(),
    alive: boolean().notNull().default(true),
    fatherId: varchar({ length: 64 }),
    motherId: varchar({ length: 64 }),
    spouseIds: json().$type<string[]>().notNull(),
    /** sha256 of the photo in [familyPhoto]. */
    photoHash: varchar({ length: 64 }),
    seq: int().notNull().default(0),
  },
  (t) => [primaryKey({ columns: [t.familyId, t.id] })],
);

/**
 * Photo bytes, stored once per family by content hash. Kept while any
 * revision refers to them, so old versions can still be shown and restored.
 */
export const familyPhoto = mysqlTable(
  'family_photo',
  {
    familyId: int()
      .notNull()
      .references(() => family.id, { onDelete: 'cascade' }),
    hash: varchar({ length: 64 }).notNull(),
    data: mediumBlob().notNull(),
    createdAt: now(),
  },
  (t) => [primaryKey({ columns: [t.familyId, t.hash] })],
);

/** A person as stored in a revision snapshot (photo by hash). */
export interface SnapshotPerson {
  id: string;
  name: string;
  fullName: string;
  gender: 'male' | 'female';
  birthYear: number | null;
  alive: boolean;
  fatherId: string | null;
  motherId: string | null;
  spouseIds: string[];
  photoHash: string | null;
  seq: number;
}

/** What one save changed, for the history list. */
export interface RevisionChanges {
  added: { id: string; name: string }[];
  removed: { id: string; name: string }[];
  changed: { id: string; name: string; fields: string[] }[];
}

/**
 * Every saved version of a family: who saved it, what changed, and the full
 * tree so it can be restored. Rows are never changed or deleted by the API.
 */
export const familyRevision = mysqlTable(
  'family_revision',
  {
    id: int().autoincrement().primaryKey(),
    familyId: int()
      .notNull()
      .references(() => family.id, { onDelete: 'cascade' }),
    version: int().notNull(),
    userId: varchar({ length: 36 }).references(() => user.id, { onDelete: 'set null' }),
    action: mysqlEnum(['save', 'revert']).notNull(),
    /** For a revert: the version that was restored. */
    revertedFrom: int(),
    changes: json().$type<RevisionChanges>().notNull(),
    peopleCount: int().notNull(),
    snapshot: json().$type<SnapshotPerson[]>().notNull(),
    createdAt: now(),
  },
  (t) => [uniqueIndex('family_revision_version_idx').on(t.familyId, t.version)],
);

/** Game progress. Saves from several devices are merged, never lost. */
export const progress = mysqlTable('progress', {
  userId: varchar({ length: 36 })
    .primaryKey()
    .references(() => user.id, { onDelete: 'cascade' }),
  points: int().notNull().default(0),
  bestStreak: int().notNull().default(0),
  hainanCorrect: int().notNull().default(0),
  addedPeople: int().notNull().default(0),
  stars: json().$type<Record<string, number>>().notNull(),
  badges: json().$type<string[]>().notNull(),
  cards: json().$type<string[]>().notNull(),
  updatedAt: updated(),
});

/** Kinship terms added by users (or overrides of built-in keys). */
export const glossaryTerm = mysqlTable(
  'glossary_term',
  {
    id: int().autoincrement().primaryKey(),
    key: varchar({ length: 64 }).notNull(),
    category: mysqlEnum(['close', 'paternal', 'maternal', 'inlaw', 'other']).notNull().default('other'),
    relation: varchar({ length: 255 }).notNull(),
    english: varchar({ length: 255 }).notNull().default(''),
    thai: varchar({ length: 120 }).notNull(),
    hanzi: varchar({ length: 120 }).notNull().default(''),
    teochew: varchar({ length: 120 }).notNull().default(''),
    hainan: varchar({ length: 120 }).notNull().default(''),
    note: text(),
    createdBy: varchar({ length: 36 }).references(() => user.id, { onDelete: 'set null' }),
    createdAt: now(),
    updatedAt: updated(),
  },
  (t) => [uniqueIndex('glossary_term_key_idx').on(t.key)],
);

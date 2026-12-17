import { z } from 'zod';

const id = z.string().min(1).max(64);
export const MAX_PEOPLE = 2000;
/** Decoded photo size limit per person. */
export const MAX_PHOTO_BYTES = 2 * 1024 * 1024;

/** Same shape as Person.toJson() in the Flutter app. */
export const personSchema = z.object({
  id,
  name: z.string().max(120).default(''),
  fullName: z.string().max(255).default(''),
  gender: z.enum(['male', 'female']),
  birthYear: z.number().int().min(1000).max(3000).nullable().default(null),
  alive: z.boolean().default(true),
  fatherId: id.nullable().default(null),
  motherId: id.nullable().default(null),
  spouseIds: z.array(id).max(20).default([]),
  photo: z
    .string()
    .base64()
    .refine((s) => (s.length * 3) / 4 <= MAX_PHOTO_BYTES + 3, 'photo is larger than 2 MB')
    .nullable()
    .default(null),
  seq: z.number().int().min(0).default(0),
});
export type PersonJson = z.infer<typeof personSchema>;

/** Same shape as Family.toJson(), plus the version this save is based on.
 * meId is the caller's own place in the tree. */
export const familyPutSchema = z
  .object({
    baseVersion: z.number().int().min(0),
    meId: id.nullable().default(null),
    people: z.array(personSchema).max(MAX_PEOPLE),
  })
  .superRefine((f, ctx) => {
    const ids = new Set<string>();
    for (const p of f.people) {
      if (ids.has(p.id)) ctx.addIssue({ code: 'custom', message: `duplicate person id ${p.id}` });
      ids.add(p.id);
    }
    const known = (v: string | null) => v == null || ids.has(v);
    if (!known(f.meId)) ctx.addIssue({ code: 'custom', path: ['meId'], message: 'meId is not in people' });
    f.people.forEach((p, i) => {
      for (const [field, v] of [['fatherId', p.fatherId], ['motherId', p.motherId]] as const) {
        if (!known(v) || v === p.id) ctx.addIssue({ code: 'custom', path: ['people', i, field], message: `${field} is not a person in this family` });
      }
      for (const s of p.spouseIds) {
        if (!ids.has(s) || s === p.id) ctx.addIssue({ code: 'custom', path: ['people', i, 'spouseIds'], message: `spouse ${s} is not a person in this family` });
      }
    });
  });

export const progressSchema = z.object({
  points: z.number().int().min(0).default(0),
  bestStreak: z.number().int().min(0).default(0),
  hainanCorrect: z.number().int().min(0).default(0),
  addedPeople: z.number().int().min(0).default(0),
  stars: z.record(z.string().regex(/^\d+$/), z.number().int().min(0).max(3)).default({}),
  badges: z.array(z.string().max(64)).max(200).default([]),
  cards: z.array(z.string().max(64)).max(500).default([]),
});
export type ProgressJson = z.infer<typeof progressSchema>;

const termText = z.string().trim().max(120);
const termFields = {
  category: z.enum(['close', 'paternal', 'maternal', 'inlaw', 'other']),
  relation: z.string().trim().min(1).max(255),
  english: z.string().trim().max(255),
  thai: termText.min(1),
  hanzi: termText,
  teochew: termText,
  hainan: termText,
  note: z.string().max(2000).nullable(),
};
export const glossaryCreateSchema = z.object({
  key: z.string().trim().min(1).max(64).regex(/^[A-Za-z0-9._-]+$/, 'letters, digits, ".", "_" or "-" only'),
  ...termFields,
  category: termFields.category.default('other'),
  english: termFields.english.default(''),
  hanzi: termFields.hanzi.default(''),
  teochew: termFields.teochew.default(''),
  hainan: termFields.hainan.default(''),
  note: termFields.note.default(null),
});
/** Only the fields sent are changed (no defaults here). */
export const glossaryUpdateSchema = z
  .object(termFields)
  .partial()
  .strict()
  .refine((v) => Object.keys(v).length > 0, 'nothing to update');

import { multipliers } from './space-wheel-draw.js';

const maxFireInt = 9223372036854775807n;
const retries = 8;
const integer = value => ({ integerValue: String(value) });
export const poolPath = id => 'spaceWheelPools/' + id;

function fail(message, status) {
  throw Object.assign(new Error(message), { status });
}

export async function poolStakeWrite(db, round, entries) {
  const path = poolPath(round.id);
  const doc = await db.read(path);
  if (doc?.fields?.sealed?.booleanValue || (doc && Number(doc.fields.closesAt.integerValue) !== round.closesAt)) {
    fail('انتهى وقت الاختيار. جرّب في الجولة التالية.', 409);
  }
  const fields = { closesAt: integer(round.closesAt) };
  for (const [index, stake] of entries) {
    const key = 'cabin' + index;
    const total = BigInt(doc?.fields?.[key]?.integerValue ?? 0) + BigInt(stake);
    if (total > maxFireInt) fail('بلغت جولة العجلة الحد الأقصى.', 409);
    fields[key] = integer(total);
  }
  return db.write(path, doc, fields);
}

export async function sealSpaceWheelPool(db, id, closesAt, clock = Date.now) {
  if (!Number.isSafeInteger(id) || id < 1 || !Number.isSafeInteger(closesAt) || closesAt > clock()) {
    fail('لم ينته وقت الاختيار.', 409);
  }
  const path = poolPath(id);
  for (let attempt = 0; attempt < retries; attempt++) {
    const doc = await db.read(path);
    if (doc && Number(doc.fields.closesAt.integerValue) !== closesAt) {
      fail('وقت إغلاق الجولة غير مطابق.', 409);
    }
    const totals = multipliers.map((_, index) => doc?.fields?.['cabin' + index]?.integerValue ?? '0');
    if (doc?.fields?.sealed?.booleanValue) return totals;
    try {
      await db.commit([db.write(path, doc, {
        closesAt: integer(closesAt),
        sealed: { booleanValue: true },
      })]);
      return totals;
    } catch (error) {
      if (error.status !== 409 || attempt === retries - 1) throw error;
    }
  }
}
